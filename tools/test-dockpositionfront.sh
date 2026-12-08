#!/bin/bash
# Mac test of a Dock Position change on the Stage Manager engine (test-dockpositionfront.m): the Stage Manager branch of DMDockPositionMoved as built, with stand-ins.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
mkdir -p "$W/m07"; { cat ../statusbar/StatusBar.x; awk '/\/\/ \(from StatusBar\.x: /' ../statusbar/MSBDWindowCore.h; awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' ../statusbar/MSBDWindowCore.x; } > "$W/m07/StatusBar.x"   # (Wave 2 M07: StatusBar.x + the code moved to MSBDWindowCore.x)
awk -v s='static void DMDockPositionMoved(NSDictionary<NSString *, NSString *> *layouts) {' 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' $W/m07/StatusBar.x | awk '/^    if \(DMSMEngine\(\)\) \{/ {f=1} f {print} f && /^    }$/ {exit}' > "$W/dockpositionfront-gen.h"
[ -s "$W/dockpositionfront-gen.h" ]
clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -I"$W" -I../common -framework Foundation -framework CoreGraphics -o "$W/t" test-dockpositionfront.m
"$W/t"
