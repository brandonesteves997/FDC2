#!/bin/bash
# Estimated build progress bar. Usage: progress.sh [qemu|rpi5]
T=${1:-qemu}
export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '/mnt/c' | paste -sd:)
OUT=$HOME/FDC2-data/out/$T
LOG=$OUT-build.log
echo "Counting packages..."
TOTAL=$(make -s -C ~/buildroot O=$OUT BR2_EXTERNAL=$HOME/FDC2-data/br2-external-fdc2os printvars VARS="PACKAGES HOST_PACKAGES" 2>/dev/null | sed 's/^[A-Z_]*=//' | tr ' ' '\n' | grep -c .)
[ "$TOTAL" -gt 0 ] || TOTAL=100
while true; do
  DONE=$(grep -E '^>>> .* (Extracting|Patching|Configuring|Building|Installing)' "$LOG" | awk '{print $2}' | sort -u | wc -l)
  PCT=$((DONE * 100 / TOTAL)); [ $PCT -gt 99 ] && PCT=99
  FILL=$((PCT / 2))
  BAR=$(printf '%*s' $FILL '' | tr ' ' '#')$(printf '%*s' $((50 - FILL)) '' | tr ' ' '-')
  NOW=$(grep '^>>>' "$LOG" | tail -n 1 | cut -c1-60)
  printf '\r[%s] %3d%%  (%d/%d)  %-60s' "$BAR" "$PCT" "$DONE" "$TOTAL" "$NOW"
  if ! pgrep -f "make O=" >/dev/null; then echo; echo "Build process has stopped."; break; fi
  sleep 5
done
