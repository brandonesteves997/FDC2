#!/bin/bash
# FDC2 OS - wipe ONE package's build folder so Buildroot rebuilds just that package.
# Usage: fdc2_dirclean.sh qemu alsa-lib
T=${1:?usage: fdc2_dirclean.sh qemu|rpi5 package-name}
P=${2:?usage: fdc2_dirclean.sh qemu|rpi5 package-name}
export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '/mnt/c' | paste -sd:)
cd ~/buildroot || exit 1
make O=$HOME/FDC2-data/out/$T BR2_EXTERNAL=$HOME/FDC2-data/br2-external-fdc2os ${P}-dirclean
echo "--- cleaned: $P  (now run ~/FDC2-data/scripts/build.sh $T again)"
