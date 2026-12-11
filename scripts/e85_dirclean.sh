#!/bin/bash
# E85 OS - wipe ONE package's build folder so Buildroot rebuilds just that package.
# Usage: e85_dirclean.sh qemu alsa-lib
T=${1:?usage: e85_dirclean.sh qemu|rpi5 package-name}
P=${2:?usage: e85_dirclean.sh qemu|rpi5 package-name}
export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '/mnt/c' | paste -sd:)
cd ~/buildroot || exit 1
make O=$HOME/e85os/out/$T BR2_EXTERNAL=$HOME/e85os/br2-external-e85os ${P}-dirclean
echo "--- cleaned: $P  (now run ~/e85os/scripts/build.sh $T again)"
