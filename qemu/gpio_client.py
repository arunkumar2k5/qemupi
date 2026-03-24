#!/usr/bin/env python3
"""
gpio_client.py — runs inside QEMU (ARM Cortex-A53) or on the host

Connects to gpio_server.py running on the Raspberry Pi and sends GPIO commands.
Use this version if Python3 is available in your rootfs.
For minimal BusyBox rootfs, use gpio_client.sh instead.

Usage:
  python3 gpio_client.py on <pin>
  python3 gpio_client.py off <pin>
  python3 gpio_client.py status <pin>

Example:
  python3 gpio_client.py on 17
  python3 gpio_client.py off 17
  python3 gpio_client.py status 17

Configure PI_HOST to match your network:
"""

import socket
import sys

PI_HOST = '192.168.30.124'   # Change to your Pi's IP
PI_PORT = 5555
TIMEOUT = 5


def send_command(command):
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        s.settimeout(TIMEOUT)
        s.connect((PI_HOST, PI_PORT))
        s.sendall((command + '\n').encode('utf-8'))
        response = s.recv(1024).decode('utf-8').strip()
        s.close()
        return response
    except socket.timeout:
        return "ERROR connection timed out"
    except ConnectionRefusedError:
        return "ERROR connection refused — is gpio_server.py running on the Pi?"
    except Exception as e:
        return f"ERROR {str(e)}"


def main():
    if len(sys.argv) < 3:
        print("Usage: python3 gpio_client.py <on|off|status> <pin>")
        print("Example: python3 gpio_client.py on 17")
        sys.exit(1)

    action = sys.argv[1].lower()
    pin = sys.argv[2]

    if action == 'on':
        cmd = f"GPIO_ON {pin}"
    elif action == 'off':
        cmd = f"GPIO_OFF {pin}"
    elif action == 'status':
        cmd = f"GPIO_STATUS {pin}"
    else:
        print(f"Unknown action: {action}. Use on, off, or status.")
        sys.exit(1)

    print(f"Sending to Pi ({PI_HOST}:{PI_PORT}): {cmd}")
    response = send_command(cmd)
    print(f"Response: {response}")

    if response.startswith("ERROR"):
        sys.exit(1)


if __name__ == '__main__':
    main()
