#!/bin/bash
#
# start_gpio_server.sh — Deploy and start gpio_server.py on the Raspberry Pi
#
# Copies gpio_server.py to the Pi (if needed) and starts it in the background.
# Safe to run multiple times — will not start a second instance if already running.
#
# Usage:
#   ./scripts/start_gpio_server.sh <PI_IP>
#   ./scripts/start_gpio_server.sh 192.168.30.124

set -e

PI_IP="${1:-192.168.30.124}"
PI_USER="pi"
PI_PASS="raspberry"
PI_PORT="2222"
SCRIPT_SRC="$(dirname "$0")/../pi/gpio_server.py"
SCRIPT_DEST="/home/pi/gpio_server.py"
LOG_DEST="/home/pi/gpio_server.log"

SSH_OPTS="-p $PI_PORT -o StrictHostKeyChecking=no"

if ! command -v sshpass &>/dev/null; then
    echo "ERROR: sshpass not found. Install with: sudo apt install sshpass"
    exit 1
fi

echo "Deploying gpio_server.py to $PI_USER@$PI_IP:$PI_PORT..."
sshpass -p "$PI_PASS" scp $SSH_OPTS "$SCRIPT_SRC" "$PI_USER@$PI_IP:$SCRIPT_DEST"

echo "Starting gpio_server.py on Pi (if not already running)..."
sshpass -p "$PI_PASS" ssh $SSH_OPTS "$PI_USER@$PI_IP" \
  "ss -tlnp | grep -q 5555 && echo 'Already running.' || (nohup python3 $SCRIPT_DEST > $LOG_DEST 2>&1 & echo 'Started.')"

echo ""
echo "Verifying port 5555 is listening on Pi..."
sshpass -p "$PI_PASS" ssh $SSH_OPTS "$PI_USER@$PI_IP" "ss -tlnp | grep 5555"

echo ""
echo "GPIO server is ready at $PI_IP:5555"
echo "Test with:"
echo "  echo 'GPIO_ON 17'  | nc -q 1 $PI_IP 5555"
echo "  echo 'GPIO_OFF 17' | nc -q 1 $PI_IP 5555"
