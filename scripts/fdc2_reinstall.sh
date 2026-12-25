#!/bin/bash
# FDC2 OS - re-run only the "install" step of one package, then rebuild the image.
# Usage: fdc2_reinstall.sh qemu gcc-final
T=${1:?usage: fdc2_reinstall.sh qemu|rpi5 package-name}
P=${2:?usage: fdc2_reinstall.sh qemu|rpi5 package-name}
export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '/mnt/c' | paste -sd:)
cd ~/buildroot || exit 1
if pgrep -x make >/dev/null; then echo "ERROR: a build is still running"; exit 1; fi
make O=$HOME/FDC2-data/out/$T BR2_EXTERNAL=$HOME/FDC2-data/br2-external-fdc2os ${P}-reinstall > $HOME/FDC2-data/out/$T-reinstall.log 2>&1
rc=$?
tail -n 5 $HOME/FDC2-data/out/$T-reinstall.log
[ $rc -eq 0 ] && echo "--- reinstall OK for $P" || echo "--- FAILED (see ~/FDC2-data/out/$T-reinstall.log)"
