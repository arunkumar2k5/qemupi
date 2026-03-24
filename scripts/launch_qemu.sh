#!/bin/bash
#
# launch_qemu.sh — Launch QEMU ARM Cortex-A53 guest
#
# Boots a minimal ARM Linux (kernel + initramfs) with:
#   - virtio-net-pci NIC bridged via TAP to your LAN
#   - Serial console exposed as a Unix socket (no display needed)
#
# Must be run from the directory containing Image-virt and initramfs.cpio.gz,
# or set QEMU_DIR below.
#
# Usage:
#   ./scripts/launch_qemu.sh

set -e

# === CONFIGURE THESE ===
QEMU_DIR="/home/ak261/Documents/QEMU/qemu-a53-lab/u-boot"
KERNEL="Image-virt"
INITRD="initramfs.cpio.gz"
TAP="tap1"
SERIAL_SOCK="/tmp/qemu-serial.sock"
LOG="/tmp/qemu-stderr.log"
PID_FILE="/tmp/qemu.pid"
MEM="1024"
# =======================

# Kill any existing QEMU instance to avoid TAP conflicts
if pgrep -f qemu-system-aarch64 > /dev/null; then
    echo "Stopping existing QEMU instance..."
    pkill -f qemu-system-aarch64
    sleep 3
fi

# Clean up stale socket
rm -f "$SERIAL_SOCK" "$LOG"

echo "Launching QEMU ARM Cortex-A53..."
echo "  Kernel:  $QEMU_DIR/$KERNEL"
echo "  Initrd:  $QEMU_DIR/$INITRD"
echo "  TAP:     $TAP"
echo "  Console: $SERIAL_SOCK"
echo "  Log:     $LOG"
echo ""

cd "$QEMU_DIR"

qemu-system-aarch64 \
  -M virt \
  -cpu cortex-a53 \
  -m "$MEM" \
  -kernel "$KERNEL" \
  -initrd "$INITRD" \
  -append "console=ttyAMA0 rdinit=/init" \
  -netdev tap,id=net0,ifname="$TAP",script=no,downscript=no \
  -device virtio-net-pci,netdev=net0 \
  -display none \
  -serial unix:"$SERIAL_SOCK",server,nowait \
  > "$LOG" 2>&1 &

echo $! > "$PID_FILE"
echo "QEMU launched (PID $(cat $PID_FILE))"
echo ""
echo "Waiting 8 seconds for boot..."
sleep 8

echo "QEMU is up. Run: python3 scripts/trigger_dhcp.py"
