#!/bin/bash
# Starts FDC2 Studio (or FDC2 OS, the head unit) on Ubuntu / WSL2, until there is a proper app to click.
#   ./run.sh              FDC2 Studio, drawn by the processor (works everywhere, the usual way)
#   ./run.sh os           FDC2 OS, the head unit, as it runs in the car
#   ./run.sh studio gpu   use the graphics card instead (faster; on WSL it can tint the colours yellow)
# Builds first if it has not been built yet. Close the window (or press Ctrl+C here) to stop.
cd "$(dirname "$0")"
what="${1:-studio}"
mode="${2:-}"
[ "$what" = "gpu" ] && { what="studio"; mode="gpu"; }
if [ "$what" = "os" ] || [ "$what" = "headunit" ]; then app=build/headunit/fdc2-headunit; else app=build/studio/fdc2-studio; fi
if [ ! -x "$app" ]; then
    echo "--- not built yet: building first (a few minutes the first time) ---"
    ./build.sh || exit 1
fi
if [ "$mode" = "gpu" ]; then
    export GALLIUM_DRIVER=d3d12
else
    export GALLIUM_DRIVER=llvmpipe LIBGL_ALWAYS_SOFTWARE=1
fi
exec "./$app"
