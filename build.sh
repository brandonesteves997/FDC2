#!/bin/bash
# Builds the head unit and the FDC2 Studio from this folder.
#   ./build.sh          normal build (only changed files)
#   ./build.sh clean    removes old build files first
set -e
cd "$(dirname "$0")"
if [ "$1" = "clean" ]; then rm -rf build; fi
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build -j4
echo "--- built OK ---"
echo "Head unit:    $(pwd)/build/headunit/fdc2-headunit"
echo "FDC2 Studio: $(pwd)/build/studio/fdc2-studio"
