#!/bin/sh
#
# gpio_client.sh — runs inside QEMU (ARM Cortex-A53)
# Uses busybox nc to send commands to gpio_server.py on the Raspberry Pi.
#
# Python3 is not available in a minimal BusyBox rootfs, so this uses
# plain shell + nc (netcat). Works with busybox nc.
#
# Usage:
#   sh /gpio_client.sh on <pin>
#   sh /gpio_client.sh off <pin>
#   sh /gpio_client.sh status <pin>
#
# Example:
#   sh /gpio_client.sh on 17
#   sh /gpio_client.sh off 17
#   sh /gpio_client.sh status 17
#
# Configure these to match your network:
PI_HOST="192.168.30.124"
PI_PORT="5555"

if [ $# -lt 2 ]; then
    echo "Usage: $0 <on|off|status> <pin>"
    exit 1
fi

ACTION="$1"
PIN="$2"

case "$ACTION" in
    on)     CMD="GPIO_ON $PIN" ;;
    off)    CMD="GPIO_OFF $PIN" ;;
    status) CMD="GPIO_STATUS $PIN" ;;
    *)
        echo "Unknown action: $ACTION"
        echo "Valid actions: on, off, status"
        exit 1
        ;;
esac

echo "Sending to Pi ($PI_HOST:$PI_PORT): $CMD"
RESPONSE=$(echo "$CMD" | nc -w 3 "$PI_HOST" "$PI_PORT")
echo "Response: $RESPONSE"

case "$RESPONSE" in
    ERROR*) exit 1 ;;
esac
