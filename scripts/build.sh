#!/bin/bash
# Usage: build.sh qemu|rpi5
T=${1:?usage: build.sh qemu|rpi5}
export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '/mnt/c' | paste -sd:)
cd ~/buildroot || exit 1
nohup make O=$HOME/e85os/out/$T BR2_EXTERNAL=$HOME/e85os/br2-external-e85os -j10 > $HOME/e85os/out/$T-build.log 2>&1 &
echo "Build started. Watch with:  tail -n 5 ~/e85os/out/$T-build.log"
