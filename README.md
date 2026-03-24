# qemupi — ARM Cortex-A53 Emulation with Real Raspberry Pi GPIO Control

Control a **physical Raspberry Pi's GPIO pins** from an **emulated ARM Cortex-A53 CPU running inside QEMU** — over a real TCP/IP network.

This project proves that an emulated processor can interact with real-world hardware through a clean, minimal architecture. No graphics, no IDE, no bloat — just a minimal Linux kernel, a BusyBox rootfs, and a TCP socket connecting virtual silicon to real metal.

```
Ubuntu Server (x86)
        │
        ├── QEMU (ARM Cortex-A53, 192.168.30.x)
        │         │
        │         │  TCP port 5555
        │         ▼
        └── Raspberry Pi (192.168.30.x)
                  │
             gpiozero
                  │
             GPIO Pin 17
                  │
              LED / Device
```

---

## Why This Project Exists

QEMU is one of the most powerful tools in an engineer's toolbox — and it has been for over 20 years. This project demonstrates using it not just for emulation in isolation, but as a **development and testing platform that talks to real hardware** — a bridge between the virtual and the physical.

The goal is to share this openly so the embedded development community can build on it, extend it to SPI and I2C, and use it as a foundation for hardware-in-the-loop testing without needing physical boards at every stage.

> "Given enough eyeballs, all bugs are shallow." — Linus Torvalds

---

## What's in This Repo

```
qemupi/
├── README.md
├── LICENSE
├── .gitignore
│
├── pi/
│   └── gpio_server.py          # TCP GPIO server — runs on Raspberry Pi
│
├── qemu/
│   ├── gpio_client.sh          # Shell GPIO client — runs inside QEMU (busybox nc)
│   ├── gpio_client.py          # Python GPIO client — runs inside QEMU (if Python available)
│   ├── blink.py                # Blink demo — runs on host or QEMU
│   └── rootfs/                 # Minimal Linux rootfs (source for initramfs)
│       ├── init                # Init script (mounts proc/sys, starts DHCP, drops to shell)
│       └── usr/share/udhcpc/
│           └── default.script  # udhcpc DHCP hook
│
├── scripts/
│   ├── setup_network.sh        # Set up bridge + TAP (run once per boot on host)
│   ├── launch_qemu.sh          # Launch QEMU in background with serial socket
│   ├── trigger_dhcp.py         # Trigger DHCP inside QEMU after boot
│   ├── start_gpio_server.sh    # Start gpio_server.py on Pi via SSH
│   ├── session_start.sh        # Full session bringup (steps 1-5 in sequence)
│   └── test_gpio.sh            # Quick GPIO smoke test from host
│
└── docs/
    ├── ARCHITECTURE.md         # How all the pieces fit together
    ├── BUILD.md                # How to build the kernel and rootfs from source
    └── TROUBLESHOOTING.md      # Every problem we hit and how we fixed it
```

---

## Hardware Requirements

| Component | Details |
|---|---|
| Host machine | x86 Linux (tested on Ubuntu 22.04) with **2 ethernet ports** |
| Guest CPU | ARM Cortex-A53 (emulated by QEMU) |
| Real hardware | Raspberry Pi (any model with GPIO), on the same LAN |
| Network | All machines on the same subnet (or VLAN) |
| LED test | 1x LED, 1x 330Ω resistor, jumper wires |

> **Two NICs on the host are required.** One (`enp3s0`) stays as your SSH/management interface. The second (`enp2s0`) is dedicated to QEMU bridging — it gets no host IP.

---

## Quick Start

### Step 1 — Prerequisites

```bash
# On host (Ubuntu)
sudo apt install qemu-system-aarch64 sshpass

# On Raspberry Pi
pip3 install gpiozero lgpio
```

### Step 2 — Set up network bridge (run once per boot)

```bash
cd qemupi/scripts
# Edit setup_network.sh and set QEMU_NIC to your second NIC name
./setup_network.sh
```

### Step 3 — Launch QEMU

```bash
./scripts/launch_qemu.sh
sleep 8
python3 ./scripts/trigger_dhcp.py
```

Verify QEMU is on the network:
```bash
ping -c 3 <QEMU_IP>   # check QEMU's DHCP-assigned IP
```

### Step 4 — Start GPIO server on Pi

```bash
PI_IP=192.168.x.x  # your Pi's IP
./scripts/start_gpio_server.sh $PI_IP
```

### Step 5 — Control GPIO from host (smoke test)

```bash
PI_IP=192.168.x.x
echo "GPIO_ON 17"  | nc -q 1 $PI_IP 5555    # LED ON
echo "GPIO_OFF 17" | nc -q 1 $PI_IP 5555    # LED OFF
```

### Step 6 — Control GPIO from inside QEMU

Connect to QEMU serial console, then:
```bash
sh /gpio_client.sh on 17
sh /gpio_client.sh status 17
sh /gpio_client.sh off 17
```

---

## GPIO Protocol

Plain-text TCP on port 5555. One command per connection.

| Command | Response | Action |
|---|---|---|
| `GPIO_ON <pin>` | `OK` | Set pin HIGH |
| `GPIO_OFF <pin>` | `OK` | Set pin LOW |
| `GPIO_STATUS <pin>` | `OK HIGH` or `OK LOW` | Read pin state |
| *(any error)* | `ERROR <reason>` | Something went wrong |

---

## LED Wiring

```
GPIO 17 (Pin 11) ──── 330Ω resistor ──── LED (+) ──── LED (−) ──── GND (Pin 6)
```

---

## Planned Extensions

- [ ] SPI over TCP (port 5556) — `SPI_WRITE`, `SPI_READ`, `SPI_TRANSFER`
- [ ] I2C over TCP (port 5557) — `I2C_WRITE`, `I2C_READ`, `I2C_WRITE_READ`
- [ ] Blink loop script running entirely inside QEMU
- [ ] dropbear SSH server in rootfs (SSH directly into QEMU guest)
- [ ] Multi-board support (multiple Pis, multiple GPIO servers)

---

## Contributing

This project follows the open source spirit — share, improve, grow.

Issues, PRs, and extensions are welcome. If you extend this to SPI/I2C or add support for other boards, please contribute it back.

---

## License

MIT License — see [LICENSE](LICENSE).

---

## Acknowledgements

Built on top of:
- [QEMU](https://www.qemu.org/) — the open source machine emulator
- [Linux Kernel](https://kernel.org/) — arm64, v6.1.82
- [BusyBox](https://busybox.net/) — the Swiss Army knife of embedded Linux
- [gpiozero](https://gpiozero.readthedocs.io/) — Python GPIO library for Raspberry Pi
