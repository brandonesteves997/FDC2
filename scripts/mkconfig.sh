#!/bin/bash
# Usage: mkconfig.sh qemu|rpi5
set -e
T=$1
EXT=$HOME/FDC2-data/br2-external-fdc2os
BR=$HOME/buildroot
OUT=$HOME/FDC2-data/out/$T
case "$T" in
  qemu) BASE=qemu_aarch64_virt_defconfig; KFR="common.fragment qemu.fragment";;
  rpi5) BASE=raspberrypi5_defconfig; KFR="common.fragment";;
  *) echo "usage: $0 qemu|rpi5"; exit 1;;
esac
[ -f "$BR/configs/$BASE" ] || { echo "ERROR: $BR/configs/$BASE not found"; exit 1; }
getvar() { grep "^$1=" "$BR/configs/$BASE" | tail -1 | sed -e 's/^[^=]*="\(.*\)"$/\1/' || true; }
DEF=$EXT/configs/fdc2os_${T}_defconfig
mkdir -p "$EXT/configs" "$OUT"
NEWOV="$(getvar BR2_ROOTFS_OVERLAY) \$(BR2_EXTERNAL_FDC2OS_PATH)/board/fdc2os/common/overlay \$(BR2_EXTERNAL_FDC2OS_PATH)/board/fdc2os/$T/overlay"
NEWKF="$(getvar BR2_LINUX_KERNEL_CONFIG_FRAGMENT_FILES)"
for f in $KFR; do NEWKF="$NEWKF \$(BR2_EXTERNAL_FDC2OS_PATH)/board/fdc2os/kernel/$f"; done
{
  grep -v -e '^BR2_ROOTFS_OVERLAY=' -e '^BR2_LINUX_KERNEL_CONFIG_FRAGMENT_FILES=' "$BR/configs/$BASE"
  echo
  echo "# ---- FDC2 OS additions ----"
  cat "$EXT/board/fdc2os/common.defconfig.frag"
  echo "BR2_ROOTFS_OVERLAY=\"$(echo $NEWOV)\""
  echo "BR2_LINUX_KERNEL_CONFIG_FRAGMENT_FILES=\"$(echo $NEWKF)\""
} > "$DEF"
export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '/mnt/c' | paste -sd:)
make -C "$BR" O="$OUT" BR2_EXTERNAL="$EXT" fdc2os_${T}_defconfig
echo
echo "=== CHECK ==="
C=$OUT/.config
chk() { if grep -q "$1" "$C"; then echo "OK      $2"; else echo "MISSING $2"; fi; }
chk '^BR2_PACKAGE_CAN_UTILS=y' "can-utils"
chk '^BR2_PACKAGE_IPROUTE2=y' "iproute2"
chk '^BR2_PACKAGE_SOCAT=y' "socat"
chk '^BR2_PACKAGE_ALSA_UTILS=y' "alsa-utils"
if grep -q '^BR2_TARGET_GENERIC_REMOUNT_ROOTFS_RW=y' "$C"; then echo "MISSING read-only root"; else echo "OK      root stays read-only"; fi
grep -q 'fdc2os/kernel/common.fragment' "$C" && echo "OK      kernel fragment linked" || echo "MISSING kernel fragment"
grep -q 'fdc2os/common/overlay' "$C" && echo "OK      overlay linked" || echo "MISSING overlay"
echo "Configured: $OUT"
