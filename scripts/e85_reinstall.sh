#!/bin/bash
# E85 OS - re-run only the "install" step of one package, then rebuild the image.
# Usage: e85_reinstall.sh qemu gcc-final
T=${1:?usage: e85_reinstall.sh qemu|rpi5 package-name}
P=${2:?usage: e85_reinstall.sh qemu|rpi5 package-name}
export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '/mnt/c' | paste -sd:)
cd ~/buildroot || exit 1
if pgrep -x make >/dev/null; then echo "ERROR: a build is still running"; exit 1; fi
make O=$HOME/e85os/out/$T BR2_EXTERNAL=$HOME/e85os/br2-external-e85os ${P}-reinstall > $HOME/e85os/out/$T-reinstall.log 2>&1
rc=$?
tail -n 5 $HOME/e85os/out/$T-reinstall.log
[ $rc -eq 0 ] && echo "--- reinstall OK for $P" || echo "--- FAILED (see ~/e85os/out/$T-reinstall.log)"
