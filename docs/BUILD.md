# Building from Source

This document explains how to build the kernel image and initramfs that QEMU boots from. If you just want to run the project, pre-built binaries can be placed in `u-boot/` — see README.

---

## Prerequisites

```bash
sudo apt install qemu-system-aarch64 gcc-aarch64-linux-gnu build-essential bc libssl-dev flex bison
```

---

## 1. Build the ARM64 Linux Kernel

```bash
# Download kernel source
wget https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-6.1.82.tar.xz
tar xf linux-6.1.82.tar.xz
cd linux-6.1.82

# Configure for QEMU virt machine
make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- defconfig

# Optional: enable virtio-net (should be on by default)
# make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- menuconfig

# Build (use -j$(nproc) to parallelize)
make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- -j$(nproc)

# Output kernel image
ls arch/arm64/boot/Image
```

Copy to QEMU launch dir:
```bash
cp arch/arm64/boot/Image ../u-boot/Image-virt
```

---

## 2. Build BusyBox (aarch64 static binary)

```bash
wget https://busybox.net/downloads/busybox-1.36.1.tar.bz2
tar xf busybox-1.36.1.tar.bz2
cd busybox-1.36.1

make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- defconfig

# Enable static build
sed -i 's/# CONFIG_STATIC is not set/CONFIG_STATIC=y/' .config

make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- -j$(nproc)
```

---

## 3. Assemble the Rootfs

```bash
# Start from the rootfs template in this repo
cp -r qemu/rootfs u-boot/rootfs

# Copy busybox binary
cp busybox-1.36.1/busybox u-boot/rootfs/bin/busybox
chmod +x u-boot/rootfs/bin/busybox

# Create essential BusyBox symlinks (RELATIVE — not absolute)
cd u-boot/rootfs/bin
ln -sfn busybox sh
ln -sfn busybox ash
ln -sfn busybox ls
ln -sfn busybox cat
ln -sfn busybox echo
ln -sfn busybox ping
ln -sfn busybox ifconfig
ln -sfn busybox route
ln -sfn busybox nc         # used by gpio_client.sh
ln -sfn busybox udhcpc
cd -

# Copy GPIO client into rootfs
cp qemu/gpio_client.sh u-boot/rootfs/gpio_client.sh
chmod +x u-boot/rootfs/gpio_client.sh
```

---

## 4. Build the Initramfs

**Always run from inside the rootfs directory:**

```bash
cd u-boot/rootfs
find . | cpio -o -H newc 2>/dev/null | gzip > ../initramfs.cpio.gz
cd ..
```

Verify the paths are correct:
```bash
zcat initramfs.cpio.gz | cpio -t 2>/dev/null | head -10
# First entry should be "."
# You should see: ./init  ./bin/busybox  ./gpio_client.sh  etc.
# NOT: rootfs/init  rootfs/bin/busybox
```

---

## 5. Verify

```bash
ls -lh u-boot/Image-virt u-boot/initramfs.cpio.gz
```

Then follow the Quick Start in the README.

---

## Adding New Tools to the Rootfs

When you need to add a new file or busybox applet:

```bash
# 1. Add the file or symlink
cp my_script.sh u-boot/rootfs/
# OR for busybox tools:
ln -sfn busybox u-boot/rootfs/bin/wget   # RELATIVE

# 2. Rebuild initramfs (from inside rootfs)
cd u-boot/rootfs
find . | cpio -o -H newc 2>/dev/null | gzip > ../initramfs.cpio.gz
cd ..

# 3. Verify it's there
zcat u-boot/initramfs.cpio.gz | cpio -t 2>/dev/null | grep my_script

# 4. Restart QEMU (old instance must die before TAP can be reused)
pkill -f qemu-system-aarch64
sleep 3
./scripts/launch_qemu.sh
```
