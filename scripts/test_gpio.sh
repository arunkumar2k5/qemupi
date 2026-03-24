#!/bin/bash
#
# test_gpio.sh — Quick GPIO smoke test from the host
#
# Tests ON, STATUS, and OFF for a given pin against gpio_server.py on the Pi.
#
# Usage:
#   ./scripts/test_gpio.sh <PI_IP> [pin]
#   ./scripts/test_gpio.sh 192.168.30.124 17

PI_IP="${1:-192.168.30.124}"
PIN="${2:-17}"
PORT="5555"

echo "GPIO smoke test — target: $PI_IP:$PORT  pin: $PIN"
echo "------------------------------------------------------"

echo -n "GPIO_ON  $PIN -> "
echo "GPIO_ON $PIN"  | nc -q 1 "$PI_IP" "$PORT"

echo -n "GPIO_STATUS $PIN -> "
echo "GPIO_STATUS $PIN" | nc -q 1 "$PI_IP" "$PORT"

sleep 1

echo -n "GPIO_OFF $PIN -> "
echo "GPIO_OFF $PIN" | nc -q 1 "$PI_IP" "$PORT"

echo -n "GPIO_STATUS $PIN -> "
echo "GPIO_STATUS $PIN" | nc -q 1 "$PI_IP" "$PORT"

echo "------------------------------------------------------"
echo "Test complete. LED should have blinked once."
