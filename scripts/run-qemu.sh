#!/bin/bash
# usage: run-qemu.sh [WIDTHxHEIGHT]  e.g. 1920x720 | 1920x1080 | 2560x1080
RES=${1:-1920x720}; W=${RES%x*}; H=${RES#*x}
IMG=$HOME/FDC2-data/out/qemu/images
DATA=$HOME/FDC2-data/data-qemu.img
[ -f "$IMG/Image" ] || { echo "No image yet - build first: ~/FDC2-data/scripts/build.sh qemu"; exit 1; }
[ -f "$DATA" ] || { truncate -s 256M "$DATA" && mkfs.ext4 -q -F -L fdc2data "$DATA"; }
CANARGS=(); SERARGS=()
if ip link show vcan0 >/dev/null 2>&1; then
  CANARGS=(-object can-bus,id=canbus0 -object can-host-socketcan,id=canhost0,if=vcan0,canbus=canbus0 -device kvaser_pci,canbus=canbus0)
else echo "(vcan0 not found - run sim-up.sh for CAN bridging)"; fi
if [ -e /tmp/ibus_head ]; then
  SERARGS=(-chardev serial,id=ibus,path=/tmp/ibus_head -device pci-serial,chardev=ibus)
else echo "(/tmp/ibus_head not found - run sim-up.sh for I-Bus bridging)"; fi
exec qemu-system-aarch64 -M virt -cpu cortex-a72 -smp 4 -m 2048 \
  -kernel "$IMG/Image" -append "rootwait root=/dev/vda ro console=ttyAMA0" \
  -drive file="$DATA",if=none,format=raw,id=hd1 -device virtio-blk-device,drive=hd1 \
  -drive file="$IMG/rootfs.ext4",if=none,format=raw,id=hd0 -device virtio-blk-device,drive=hd0 \
  -device virtio-gpu-pci,xres=$W,yres=$H -device virtio-keyboard-pci -device virtio-tablet-pci \
  "${CANARGS[@]}" "${SERARGS[@]}" \
  -netdev user,id=net0 -device virtio-net-device,netdev=net0 \
  -serial mon:stdio -display gtk,zoom-to-fit=on
