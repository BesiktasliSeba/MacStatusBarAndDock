#!/bin/bash
# FEATURE: system-utils
# Mac test of the Command-Tab switcher's selected item (common/CmdTabSelection.h, test-cmdtabselection.c), then the sites: every read of SpringBoard's getter goes through DMCmdTabSelectedItem.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
mkdir -p "$W/m07"; { cat ../statusbar/StatusBar.x; awk '/\/\/ \(from StatusBar\.x: /' ../statusbar/MSBDWindowCore.h; awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/m07/StatusBar.x"   # (Wave 2 M07: StatusBar.x + the code moved to MSBDWindowCore.x)
clang -O2 -Wall -Wno-unused-function -o "$W/t" test-cmdtabselection.c
fails=0; "$W/t" || fails=1
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
S=$W/m07/StatusBar.x; A=../statusbar/MSBDSystemUtilities.m
check "the getter is called in one place only, after the check" "[ \"\$(cat $S $A | grep -cF '@\"selectedApplicationDisplayItem\"')\" = 1 ] && awk '/^static id DMCmdTabSelectedItem\\(/{f=1} f{print} f&&/^}/{exit}' $S | tail -2 | grep -qF 'return DMCall(vc, @\"selectedApplicationDisplayItem\");' && awk '/^static id DMCmdTabSelectedItem\\(/{f=1} f{print} f&&/^}/{exit}' $S | grep -qF 'if (!MSBDCmdTabSelectionReadable('"
check "Command-Tab's launch, its first pick, Command-Q and the engines' launch read through it" "[ \"\$(grep -cF 'DMCmdTabSelectedItem(' $A)\" = 3 ] && grep -qF 'id item = DMCmdTabSelectedItem(vc);' $S"
[ "$fails" = 0 ] && echo "test-cmdtabselection: all pass" || { echo "test-cmdtabselection: FAILED"; exit 1; }
