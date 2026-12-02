#!/bin/sh
# Rebuild SzramaRom-UI.mpackage from the Lua sources in src/.
set -e
cd "$(dirname "$0")"
python3 ./build.py
