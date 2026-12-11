#!/bin/bash
# Mac test of the Stage Manager engine's version-aware self-check and its iPadOS 17 layout wrappers (statusbar/SMEngineAPI.h), with stand-in
# classes carrying the iPadOS 17.0.3 headers' signatures. BOOL is bool here, as on arm64 iOS.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d)
python3 -I m08view.py ../statusbar > "$W/m08view.x" || { echo "FAIL  tools/m08view.py: the Stage Manager module as one text"; exit 1; }
awk '/^\/\/ ==== SECTION: SMEngineAPI\.h ====$/{f=1;next} /^\/\/ ==== END SECTION: SMEngineAPI\.h ====$/{exit} f' "$W/m08view.x" > "$W/SMEngineAPI.h"
clang -fobjc-arc -Wall -Wno-unused-function -U__OBJC_BOOL_IS_BOOL -D__OBJC_BOOL_IS_BOOL=1 -DDEBUG=1 -I"$W" -I../statusbar -framework Foundation -framework CoreGraphics -o "$W/t" test-smlayout17.m
"$W/t"; r=$?
rm -rf "$W"
exit $r
