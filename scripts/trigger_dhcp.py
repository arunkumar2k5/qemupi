#!/usr/bin/env python3
"""
trigger_dhcp.py — Trigger DHCP inside the QEMU guest after boot.

Sends a udhcpc command to the QEMU serial console via Unix socket.
Run this after launch_qemu.sh if the guest needs a DHCP lease manually
(e.g., if the cable wasn't plugged in at boot, or for verification).

Usage:
  python3 scripts/trigger_dhcp.py
"""

import socket
import time

SERIAL_SOCK = '/tmp/qemu-serial.sock'
WAIT_SEC = 6


def qemu_cmd(cmd, wait=WAIT_SEC):
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    s.connect(SERIAL_SOCK)
    s.settimeout(2.0)
    s.send((cmd + '\n').encode())
    time.sleep(wait)
    data = b''
    try:
        while True:
            chunk = s.recv(4096)
            if chunk:
                data += chunk
    except socket.timeout:
        pass
    s.close()
    return data.decode('utf-8', errors='replace')


print("Triggering DHCP inside QEMU...")
output = qemu_cmd('busybox udhcpc -i eth0 -s /usr/share/udhcpc/default.script')
print(output)
print("Done. Check the IP above — use it to ping QEMU from your LAN.")
