#!/bin/bash
# FEATURE: desktop-notes
# Mac test: a floating keyboard dragged down to dock on Stage Manager takes the Dock away (see test-kbdockdrag.m). The real code of
# statusbar/MSBDStageManager.x and KeyboardDock.h (KD_TREE: another tree, e.g. the code before); then made-to-fail copies.
cd "$(dirname "$0")" || exit 1
T=${KD_TREE:-..}; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; rc=0
S="$T/statusbar/MSBDStageManager.x"; K="$T/statusbar/KeyboardDock.h"
hook() { awk -v h="$2" 'index($0, h) == 1 { f = 1 } f { print } f && /^}/ { exit }' "$1"; }
run() {   # $1 MSBDStageManager.x, $2 KeyboardDock.h, $3 work dir, $4 quiet
  mkdir -p "$3"; cp "$2" "$3/KeyboardDock.h"
  awk '/^static NSHashTable \*gSMSwitcherKBVCs;/ { print; p = 1; next } /^static void DMSMSyncKeyboardDockLevel\(void\) \{/ { s = 1 } p && (/^%hook SBFullScreenContinuousExposeSwitcherModifier/ || /^\/\/ iPadOS.s own home bar in full screen/) { exit }
       p && !s { print } s && /^}/ { s = 0 }' "$1" > "$3/kbdrag-real.inc"
  { hook "$1" '- (void)_keyboardWillShow:(id)n {' | sed 's/%orig;/[self orig_show:n];/'
    hook "$1" '- (void)_keyboardWillHide:(id)n {' | sed 's/%orig;/[self orig_hide:n];/'
    hook "$1" '- (void)_updateSoftwareKeyboardVisibleWithKeyboardShowing:(BOOL)showing {' | sed 's/%orig(\(.*\));/[self orig_update:(\1)];/'; } > "$3/kbdrag-hooks.inc"
  [ "$(grep -c '\[self orig_' "$3/kbdrag-hooks.inc")" = 3 ] && ! grep -q '%orig' "$3/kbdrag-hooks.inc" || { echo "FAIL  the switcher's three hooks are not where this test looks"; return 99; }
  clang -fobjc-arc -Wall -Wno-unused-function -I"$3" -framework Foundation -framework CoreGraphics -o "$3/t" test-kbdockdrag.m 2> "$3/cc.txt" || { cat "$3/cc.txt"; echo "FAIL  the real code did not build"; return 99; }
  if [ -n "$4" ]; then "$3/t" > /dev/null; else "$3/t"; fi
}
run "$S" "$K" "$W/real" || rc=1
if [ -z "$KD_TREE" ]; then
  mtf() {   # $1 number, $2 what, $3 perl expression, $4 h: KeyboardDock.h instead
    local d="$W/m$1" s="$S" k="$K"; mkdir -p "$d"
    if [ "$4" = h ]; then perl -0pe "$3" "$K" > "$d/k"; k="$d/k"; cmp -s "$k" "$K" && { echo "FAIL  made-to-fail copy \"$2\": nothing changed"; rc=1; return; }
    else perl -0pe "$3" "$S" > "$d/x"; s="$d/x"; cmp -s "$s" "$S" && { echo "FAIL  made-to-fail copy \"$2\": nothing changed"; rc=1; return; }; fi
    run "$s" "$k" "$d/w" q; local n=$?
    if [ $n -gt 0 ] && [ $n -lt 99 ]; then echo "PASS  caught: $2 ($n check(s) fail)"; else echo "FAIL  not caught: $2 ($n)"; rc=1; fi
  }
  mtf 1 "the place refused and never asked for again (the code before)" 's/    if \(DMSMFree\(\) && showing != gSMKeyboardShown\) DMSMKeyboardLookSoon\(showing\);[^\n]*\n//'
  mtf 2 "the record read at once, before UIKit changes it" 's/dispatch_async\(dispatch_get_main_queue\(\), \^\{ DMSMKeyboardLook\(\); \}\);/DMSMKeyboardLook();/'
  mtf 3 "any keyboard on the screen counts (a hardware keyboard's bar)" 's/bool docked = onScreen && MSBDKeyboardNoteDocked\(f, g, screen\);/bool docked = onScreen;/' h
  mtf 4 "a docked keyboard's end never taken back" 's/return fromLook && !docked \? 0 : -1;/return -1;/' h
  mtf 5 "a notice's word taken back by a place" 's/return fromLook && !docked \? 0 : -1;/return !docked ? 0 : -1;/' h
fi
[ $rc = 0 ] && echo "test-kbdockdrag: all pass" || echo "test-kbdockdrag: FAILED"
exit $rc
