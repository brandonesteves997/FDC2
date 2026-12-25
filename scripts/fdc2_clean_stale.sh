#!/bin/bash
# FDC2 OS - remove package folders whose "patched" mark is OLDER than their "extracted"
# mark (Buildroot would patch them twice and stop with "duplicate filename").
# Also removes folders that have patch records but no "patched" mark at all.
# Only touches ~/FDC2-data/out/<target>/build. Removed packages are simply rebuilt.
# Usage: fdc2_clean_stale.sh qemu
T=${1:?usage: fdc2_clean_stale.sh qemu|rpi5}
B=$HOME/FDC2-data/out/$T/build
[ -d "$B" ] || { echo "ERROR: $B not found"; exit 1; }
if pgrep -x make >/dev/null; then echo "ERROR: a build is still running - wait for it to stop"; exit 1; fi
n=0
for d in "$B"/*/; do
  d=${d%/}
  stale=0
  if [ -f "$d/.stamp_extracted" ] && [ -f "$d/.stamp_patched" ] && [ "$d/.stamp_extracted" -nt "$d/.stamp_patched" ]; then stale=1; fi
  if [ -f "$d/.applied_patches_list" ] && [ ! -f "$d/.stamp_patched" ]; then stale=1; fi
  if [ $stale = 1 ]; then
    echo "removing: $(basename "$d")"
    rm -rf "$d"
    n=$((n+1))
  fi
done
echo "--- removed $n folder(s). Now run: ~/FDC2-data/scripts/build.sh $T"
