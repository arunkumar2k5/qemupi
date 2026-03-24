#!/bin/bash
#
# session_start.sh — Full session bringup (steps 1-5 in sequence)
#
# Run this at the start of each session to bring the entire lab up:
#   1. Bridge + TAP network setup
#   2. Launch QEMU
#   3. Trigger DHCP in QEMU
#   4. Ping verify
#   5. Start GPIO server on Pi
#
# Usage:
#   ./scripts/session_start.sh
#
# Requires: sshpass, qemu-system-aarch64
# Configure variables below to match your network.

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_DIR="$(dirname "$SCRIPT_DIR")"

# === CONFIGURE THESE ===
QEMU_NIC="enp2s0"
BRIDGE="br1"
TAP="tap1"
TAP_USER="${SUDO_USER:-$USER}"
QEMU_DIR="/home/ak261/Documents/QEMU/qemu-a53-lab/u-boot"
PI_IP="192.168.30.124"
PI_USER="pi"
PI_PASS="raspberry"
PI_SSH_PORT="2222"
# =======================

SSH_OPTS="-p $PI_SSH_PORT -o StrictHostKeyChecking=no"

echo "============================================"
echo "  qemupi — Session Start"
echo "============================================"
echo ""

# Step 1: Network
echo "[STEP 1] Setting up bridge and TAP..."
sudo ip link delete "$TAP"    2>/dev/null || true
sudo ip link delete "$BRIDGE" 2>/dev/null || true
sudo ip link add "$BRIDGE" type bridge
sudo ip link set "$BRIDGE" up
sudo ip link set "$QEMU_NIC" master "$BRIDGE"
sudo ip link set "$QEMU_NIC" up
sudo ip tuntap add dev "$TAP" mode tap user "$TAP_USER"
sudo ip link set "$TAP" master "$BRIDGE"
sudo ip link set "$TAP" up
echo "  Done."

# Step 2: Launch QEMU
echo ""
echo "[STEP 2] Launching QEMU..."
pkill -f qemu-system-aarch64 2>/dev/null || true
sleep 2
rm -f /tmp/qemu-serial.sock /tmp/qemu-stderr.log

cd "$QEMU_DIR"
qemu-system-aarch64 \
  -M virt -cpu cortex-a53 -m 1024 \
  -kernel Image-virt -initrd initramfs.cpio.gz \
  -append "console=ttyAMA0 rdinit=/init" \
  -netdev tap,id=net0,ifname="$TAP",script=no,downscript=no \
  -device virtio-net-pci,netdev=net0 \
  -display none \
  -serial unix:/tmp/qemu-serial.sock,server,nowait \
  > /tmp/qemu-stderr.log 2>&1 &
echo $! > /tmp/qemu.pid
echo "  PID: $(cat /tmp/qemu.pid). Waiting 8s for boot..."
sleep 8

# Step 3: DHCP
echo ""
echo "[STEP 3] Triggering DHCP in QEMU..."
python3 "$SCRIPT_DIR/trigger_dhcp.py"

# Step 4: Verify
echo ""
echo "[STEP 4] Pinging Pi ($PI_IP)..."
if ping -c 2 -W 3 "$PI_IP" > /dev/null 2>&1; then
    echo "  Pi is reachable."
else
    echo "  WARNING: Pi not responding to ping. Check cable/IP."
fi

# Step 5: GPIO server
echo ""
echo "[STEP 5] Starting GPIO server on Pi..."
sshpass -p "$PI_PASS" ssh $SSH_OPTS "$PI_USER@$PI_IP" \
  "ss -tlnp | grep -q 5555 && echo '  Already running.' || (nohup python3 /home/pi/gpio_server.py > /home/pi/gpio_server.log 2>&1 & echo '  Started.')"

echo ""
echo "============================================"
echo "  Lab is up. Happy hacking."
echo ""
echo "  Test GPIO from host:"
echo "    echo 'GPIO_ON 17'  | nc -q 1 $PI_IP 5555"
echo "    echo 'GPIO_OFF 17' | nc -q 1 $PI_IP 5555"
echo ""
echo "  Run blink demo:"
echo "    python3 qemu/blink.py"
echo "============================================"
