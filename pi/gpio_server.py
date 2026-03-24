#!/usr/bin/env python3
"""
gpio_server.py — Runs on the Raspberry Pi

Listens on TCP port 5555 for GPIO control commands from QEMU (or any host).
Each client connection is handled in its own thread.
Pin objects are cached — no re-creation overhead per command.

Protocol (plain text, one command per connection):
  GPIO_ON <pin>       → OK
  GPIO_OFF <pin>      → OK
  GPIO_STATUS <pin>   → OK HIGH  |  OK LOW
  (error)             → ERROR <reason>

Usage:
  python3 gpio_server.py

Requirements:
  pip3 install gpiozero lgpio
"""

import socket
import threading
from gpiozero import LED

HOST = '0.0.0.0'
PORT = 5555

# Cache pin objects — avoids re-creation cost and double-open errors
pins = {}


def get_pin(pin_num):
    if pin_num not in pins:
        pins[pin_num] = LED(pin_num)
    return pins[pin_num]


def handle_command(cmd):
    parts = cmd.strip().split()
    if len(parts) < 2:
        return "ERROR invalid command — expected: <COMMAND> <pin>"

    command = parts[0].upper()
    try:
        pin_num = int(parts[1])
    except ValueError:
        return "ERROR pin must be an integer"

    try:
        pin = get_pin(pin_num)

        if command == 'GPIO_ON':
            pin.on()
            return "OK"
        elif command == 'GPIO_OFF':
            pin.off()
            return "OK"
        elif command == 'GPIO_STATUS':
            state = "HIGH" if pin.is_lit else "LOW"
            return f"OK {state}"
        else:
            return f"ERROR unknown command: {command}"

    except Exception as e:
        return f"ERROR {str(e)}"


def handle_client(conn, addr):
    print(f"[+] Connection from {addr[0]}:{addr[1]}")
    try:
        with conn:
            while True:
                data = conn.recv(1024)
                if not data:
                    break
                cmd = data.decode('utf-8', errors='replace').strip()
                if not cmd:
                    continue
                print(f"[>] {addr[0]}: {cmd}")
                response = handle_command(cmd)
                print(f"[<] {response}")
                conn.sendall((response + '\n').encode('utf-8'))
    except Exception as e:
        print(f"[!] Client error: {e}")
    finally:
        print(f"[-] Disconnected: {addr[0]}:{addr[1]}")


def main():
    print(f"GPIO Server starting on {HOST}:{PORT}")
    server = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    server.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    server.bind((HOST, PORT))
    server.listen(5)
    print(f"Listening on port {PORT} — waiting for connections from QEMU...")

    while True:
        conn, addr = server.accept()
        t = threading.Thread(target=handle_client, args=(conn, addr), daemon=True)
        t.start()


if __name__ == '__main__':
    main()
