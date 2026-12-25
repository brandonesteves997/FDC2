#!/bin/bash
# Usage: build.sh qemu|rpi5
T=${1:?usage: build.sh qemu|rpi5}
export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '/mnt/c' | paste -sd:)
cd ~/buildroot || exit 1
nohup make O=$HOME/FDC2-data/out/$T BR2_EXTERNAL=$HOME/FDC2-data/br2-external-fdc2os -j10 > $HOME/FDC2-data/out/$T-build.log 2>&1 &
echo "Build started. Watch with:  tail -n 5 ~/FDC2-data/out/$T-build.log"
