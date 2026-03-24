# Architecture

## System Overview

```
┌─────────────────────────────────────────────────────────────────┐
│  Ubuntu Server (x86_64, 192.168.30.9)                          │
│                                                                 │
│  ┌─────────────────────────────────┐   ┌──────────────────┐   │
│  │  QEMU ARM Cortex-A53            │   │  Linux Bridge    │   │
│  │  192.168.30.122 (DHCP)          │   │  br1             │   │
│  │                                 │   │                  │   │
│  │  Kernel: arm64 v6.1.82          │   │  enp2s0 ─────────┼───┼──► LAN
│  │  Rootfs: BusyBox minimal        │   │  tap1   ─────────┘   │
│  │  NIC:    virtio-net-pci         │   │                      │
│  │                                 │   └──────────────────┘   │
│  │  gpio_client.sh (busybox nc)    │                           │
│  └────────────┬────────────────────┘                           │
│               │ TCP port 5555 (via LAN)                        │
│               │                                                │
│  enp3s0 ──► Management / SSH (192.168.30.9) — DO NOT BRIDGE   │
└───────────────┼────────────────────────────────────────────────┘
                │
                │ VLAN 30 (192.168.30.x)
                │
┌───────────────▼────────────────────────────────────────────────┐
│  Raspberry Pi (192.168.30.124)                                  │
│                                                                 │
│  gpio_server.py                                                 │
│    └─ TCP 0.0.0.0:5555                                         │
│    └─ gpiozero → GPIO BCM pins                                 │
│                                                                 │
│  GPIO 17 (Pin 11) ──► 330Ω ──► LED ──► GND                    │
└─────────────────────────────────────────────────────────────────┘
```

---

## Network Layer

### Why two NICs?

The host has two ethernet ports:
- `enp3s0` — keeps the host's own LAN IP (`192.168.30.9`). SSH sessions use this. **Never touch it.**
- `enp2s0` — dedicated to QEMU. Bridged into `br1` with **no IP on the host side**.

If you give both NICs IPs on the same subnet, the kernel routing table fights itself — ARP replies arrive on the wrong interface, the default route flips, and SSH drops. The fix is to keep the host completely off `enp2s0`.

### Bridge + TAP

```
enp2s0 ──┐
          ├── br1 (Linux bridge, no IP)
tap1   ──┘
              │
         QEMU virtio-net-pci
              │
         QEMU eth0 (gets DHCP from your router)
```

This makes QEMU's NIC behave exactly like a physical machine plugged into your switch. DHCP, ARP, ping — all work normally.

### QEMU Serial Console

QEMU's serial port (`ttyAMA0`) is mapped to a Unix socket (`/tmp/qemu-serial.sock`). This lets you send commands to the QEMU shell from the host via Python — no terminal emulator required, scriptable, automation-friendly.

---

## GPIO Control Layer

### Protocol

Plain-text TCP. One command per connection. Response terminated with `\n`.

```
Client (QEMU)              Server (Pi)
    │                           │
    │── "GPIO_ON 17\n" ────────►│
    │                           │── gpiozero: LED(17).on()
    │◄──────────────── "OK\n" ──│
    │                           │
    │── "GPIO_STATUS 17\n" ────►│
    │◄──────── "OK HIGH\n" ─────│
    │                           │
    │── "GPIO_OFF 17\n" ───────►│
    │◄──────────────── "OK\n" ──│
```

### Why plain text?

- Works with `nc` — available in BusyBox, no Python needed in the QEMU rootfs
- Human-readable — easy to debug with `echo "GPIO_ON 17" | nc ...`
- Trivially extensible to SPI and I2C (hex-encoded payloads)

### Port convention

| Protocol | Port |
|---|---|
| GPIO | 5555 |
| SPI (planned) | 5556 |
| I2C (planned) | 5557 |

---

## QEMU Rootfs

The QEMU guest boots from a custom `initramfs.cpio.gz` containing:

```
./
./init                          ← init script (PID 1)
./bin/busybox                   ← statically linked aarch64 BusyBox
./bin/sh → busybox
./bin/nc → busybox              ← used by gpio_client.sh
./bin/ifconfig → busybox
./bin/ping → busybox
./etc/
./usr/share/udhcpc/
./usr/share/udhcpc/default.script  ← udhcpc DHCP hook
./gpio_client.sh                ← GPIO client script
```

BusyBox symlinks **must be relative** (`nc -> busybox`, not absolute paths). Absolute paths break inside the QEMU rootfs where the host filesystem doesn't exist.

The initramfs is rebuilt with:
```bash
cd rootfs
find . | cpio -o -H newc 2>/dev/null | gzip > ../initramfs.cpio.gz
```

Always run `find .` from **inside** the rootfs directory — or cpio will embed paths like `rootfs/init` instead of `./init`, and the kernel won't find `/init` at boot.
