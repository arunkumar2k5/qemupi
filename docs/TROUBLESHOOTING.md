# Troubleshooting

Every non-obvious problem encountered while building this project, with root cause and fix. Read this before debugging.

---

## QEMU Issues

### QEMU serial socket returns no output

**Symptom:** Socket connects but reads return 0 bytes. QEMU process is running.

**Root cause:** Multiple QEMU instances were running simultaneously (from previous sessions not properly killed). They fight over the TAP interface; the socket belongs to a different instance than expected.

**Fix:**
```bash
pkill -f qemu-system-aarch64
sleep 3
# Recreate bridge/TAP, then launch a single fresh QEMU
```

**Prevention:** Always `pkill` before launching. Check with:
```bash
ps aux | grep qemu-system | grep -v grep | wc -l
# Should be 0 before launching
```

---

### Initramfs built with wrong path prefix — kernel hangs silently at boot

**Symptom:** QEMU boots but serial produces no output. Kernel hangs silently.

**Root cause:** Initramfs built from the wrong directory:
```bash
# WRONG — produces paths like rootfs/bin/busybox, rootfs/init
find rootfs | cpio -o -H newc | gzip > initramfs.cpio.gz
```
The kernel looks for `/init` at the cpio root. When cpio contains `rootfs/init`, it can't find `/init` and panics silently.

**Fix:** Always build from **inside** the rootfs directory:
```bash
# CORRECT — produces paths like ./bin/busybox, ./init
cd rootfs
find . | cpio -o -H newc 2>/dev/null | gzip > ../initramfs.cpio.gz
```

**Verify:**
```bash
zcat initramfs.cpio.gz | cpio -t 2>/dev/null | head -5
# First line must be "."  (not "rootfs")
```

---

### `nc: not found` inside QEMU

**Symptom:** `nc: not found` inside QEMU even though `nc` is listed in `busybox --list` and appears in `rootfs/bin/`.

**Root cause:** Symlink created with an absolute host path:
```
rootfs/bin/nc -> /home/user/.../rootfs/bin/busybox  ← WRONG
```
Inside QEMU, that absolute path doesn't exist.

**Fix:** Always create BusyBox symlinks with **relative** targets:
```bash
ln -sfn busybox rootfs/bin/nc   # relative — just "busybox"
```

**Verify:**
```bash
ls -la rootfs/bin/nc
# Should show: nc -> busybox   (7 chars, relative)
# NOT:         nc -> /home/...  (absolute)
```

---

### TAP interface "Device or resource busy"

**Symptom:** QEMU fails with `could not configure /dev/net/tun (tap1): Device or resource busy`

**Root cause:** Previous QEMU instance still holds the TAP device.

**Fix:**
```bash
pkill -f qemu-system-aarch64
sleep 3
sudo ip link delete tap1 2>/dev/null || true
sudo ip link delete br1 2>/dev/null || true
# Recreate bridge and TAP fresh
```

---

## Network Issues

### Host loses SSH after bridging enp2s0

**Symptom:** SSH session drops when you run setup_network.sh.

**Root cause:** You bridged `enp3s0` (the SSH NIC) instead of the dedicated QEMU NIC. Or the host had an IP on `enp2s0` in the same subnet as `enp3s0`, causing routing conflicts.

**Fix:**
- In `setup_network.sh`, set `QEMU_NIC` to your second NIC — not your SSH interface
- If the host already has an IP on `enp2s0`, remove it: `sudo ip addr flush dev enp2s0`
- The QEMU NIC must have **no host IP** — the bridge takes it over

---

### QEMU gets no DHCP lease

**Symptom:** `ping <QEMU_IP>` fails. DHCP output shows no IP assigned.

**Causes and fixes:**
1. Cable not plugged in — QEMU's virtual NIC needs the physical `enp2s0` to have link
2. `enp2s0` not actually in bridge — run `bridge link show br1` to verify
3. DHCP server not serving the subnet — check your router
4. Multiple QEMU instances — kill all and restart fresh

---

### Pi ethernet shows NO-CARRIER

**Symptom:** `ip link show eth0` on Pi shows `NO-CARRIER`. `dhclient` hangs forever.

**Root cause:** Bad ethernet cable. Physical layer issue.

**Fix:** Swap to a known-good cable. `NO-CARRIER` = physical link down. Always check the cable before debugging software.

**Indicator of good link:** `LOWER_UP` in `ip link show eth0` output.

---

### Inter-VLAN routing works one-way only

**Symptom:** Pi can ping QEMU but QEMU cannot ping Pi (or vice versa). 100% packet loss in one direction.

**Root cause:** Stateful firewall on OPNsense/pfSense. VLAN A has an outbound allow rule; VLAN B does not. Return traffic for B-initiated connections is allowed (stateful), but A-initiated connections are blocked at the first packet.

**Quickest fix:** Put all machines on the same subnet/VLAN — no inter-VLAN routing needed.

**Proper fix:** Add a firewall rule on the blocked VLAN: Allow Any from source subnet to destination subnet.

---

## GPIO Server Issues

### "Address already in use" on server restart

**Symptom:** `OSError: [Errno 98] Address already in use` when starting `gpio_server.py`.

**Fix:**
```bash
# Kill by port
sudo fuser -k 5555/tcp
sleep 1
# Or by process name
pkill -f gpio_server.py
```

**Prevention:** `SO_REUSEADDR` is already set in the server code, which handles TIME_WAIT sockets. This error means a live process is still holding the port.

---

### SSH password fails non-interactively

**Symptom:** `ssh pi@...` returns `Permission denied` without prompting for a password.

**Root cause:** Non-interactive shell (no TTY). SSH can't prompt for password, sends empty string, fails.

**Fix:** Install and use `sshpass`:
```bash
sudo apt install sshpass
sshpass -p "raspberry" ssh -p 2222 pi@<PI_IP> '<command>'
```

---

## GPIO Client Issues

### `gpio_client.sh` hangs on `nc`

**Symptom:** `sh /gpio_client.sh on 17` hangs indefinitely.

**Root cause:** The `-w 3` timeout on nc is missing, or gpio_server.py is not running on the Pi.

**Fix:**
1. Verify server is running: `ss -tlnp | grep 5555` on the Pi
2. Verify nc in QEMU has the timeout: `RESPONSE=$(echo "$CMD" | nc -w 3 "$PI_HOST" "$PI_PORT")`
3. Verify Pi IP is correct in gpio_client.sh

---

## General Checklist

When something is broken, run through this before debugging deeper:

```bash
# 1. Is QEMU running?
ps aux | grep qemu-system-aarch64 | grep -v grep

# 2. Is the bridge correct?
bridge link show br1

# 3. Can host reach Pi?
ping -c 3 192.168.30.124

# 4. Is GPIO server running on Pi?
sshpass -p "raspberry" ssh -p 2222 pi@192.168.30.124 "ss -tlnp | grep 5555"

# 5. Can host send GPIO commands directly?
echo "GPIO_STATUS 17" | nc -q 1 192.168.30.124 5555

# 6. Can QEMU reach Pi? (run inside QEMU serial)
ping -c 3 192.168.30.124
```
