#!/usr/bin/env python3
"""
blink.py — LED blink demo

Runs on the host (Ubuntu server) or inside QEMU if Python3 is available.
Toggles GPIO 17 on the Raspberry Pi via gpio_server.py over TCP.

Default: 10 cycles, 2 seconds ON, 2 seconds OFF.

Usage:
  python3 blink.py
  python3 blink.py --cycles 20 --on 1 --off 1 --pin 17
"""

import socket
import time
import argparse

PI_HOST = '192.168.30.124'   # Change to your Pi's IP
PI_PORT = 5555


def send_command(cmd):
    s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    s.settimeout(5)
    s.connect((PI_HOST, PI_PORT))
    s.sendall((cmd + '\n').encode())
    response = s.recv(1024).decode().strip()
    s.close()
    return response


def main():
    parser = argparse.ArgumentParser(description='Blink a GPIO pin on the Raspberry Pi from QEMU')
    parser.add_argument('--pin',    type=int,   default=17,  help='GPIO pin number (BCM, default: 17)')
    parser.add_argument('--cycles', type=int,   default=10,  help='Number of blink cycles (default: 10)')
    parser.add_argument('--on',     type=float, default=2.0, help='ON duration in seconds (default: 2.0)')
    parser.add_argument('--off',    type=float, default=2.0, help='OFF duration in seconds (default: 2.0)')
    args = parser.parse_args()

    print(f"Blinking GPIO {args.pin} — {args.cycles} cycles, {args.on}s ON / {args.off}s OFF")
    print(f"Target: {PI_HOST}:{PI_PORT}")
    print("-" * 50)

    for i in range(1, args.cycles + 1):
        print(f"Cycle {i:2d}/{args.cycles} — ON  ", end='', flush=True)
        r = send_command(f"GPIO_ON {args.pin}")
        print(r)
        time.sleep(args.on)

        print(f"Cycle {i:2d}/{args.cycles} — OFF ", end='', flush=True)
        r = send_command(f"GPIO_OFF {args.pin}")
        print(r)
        time.sleep(args.off)

    print("-" * 50)
    print("Done.")


if __name__ == '__main__':
    main()
