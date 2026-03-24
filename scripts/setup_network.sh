#!/bin/bash
#
# setup_network.sh — Set up Linux bridge and TAP interface for QEMU
#
# Run this once per boot on the Ubuntu host before launching QEMU.
# This gives the QEMU guest a real presence on your LAN by bridging
# a dedicated physical NIC to a TAP interface.
#
# IMPORTANT: Set QEMU_NIC to your second NIC (NOT your SSH/management NIC).
# Your SSH NIC must remain untouched — bridging the wrong NIC drops your session.
#
# Usage:
#   sudo ./setup_network.sh
#   or: ./setup_network.sh  (requires passwordless sudo for 'ip' — see README)

set -e

# === CONFIGURE THESE ===
QEMU_NIC="enp2s0"    # Second NIC — dedicated to QEMU bridging. NOT your SSH NIC.
BRIDGE="br1"
TAP="tap1"
TAP_USER="${SUDO_USER:-$USER}"
# =======================

echo "[1/5] Cleaning up any previous state..."
sudo ip link delete "$TAP"    2>/dev/null || true
sudo ip link delete "$BRIDGE" 2>/dev/null || true

echo "[2/5] Creating bridge $BRIDGE..."
sudo ip link add "$BRIDGE" type bridge
sudo ip link set "$BRIDGE" up

echo "[3/5] Attaching $QEMU_NIC to bridge (no host IP on this NIC)..."
sudo ip link set "$QEMU_NIC" master "$BRIDGE"
sudo ip link set "$QEMU_NIC" up

echo "[4/5] Creating TAP interface $TAP for user $TAP_USER..."
sudo ip tuntap add dev "$TAP" mode tap user "$TAP_USER"
sudo ip link set "$TAP" master "$BRIDGE"
sudo ip link set "$TAP" up

echo "[5/5] Verifying bridge members..."
bridge link show "$BRIDGE"

echo ""
echo "Network setup complete."
echo "  Bridge:  $BRIDGE"
echo "  Members: $QEMU_NIC  $TAP"
echo ""
echo "Next step: run scripts/launch_qemu.sh"
