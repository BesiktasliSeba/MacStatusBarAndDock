#!/bin/bash
# test-autohidetick.sh: Automatically Hide and Show the Dock keeps what the user chose when TrollPad is put on or taken off (Stage Manager engine): the real
# sync step of statusbar/MSBDWindowCore.x by the rules of common/DockAutoHide.h (test-autohidetick.m), start by start; broken copies.
# AHT_X / AHT_H=<file>: another MSBDWindowCore.x and DockAutoHide.h, e.g. those of 1.9.5 (the test must fail on them).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
X=${AHT_X:-../statusbar/MSBDWindowCore.x}; H=${AHT_H:-../common/DockAutoHide.h}; rc=0
build() {   # $1 MSBDWindowCore.x, $2 DockAutoHide.h
  mkdir -p "$W/common"; cp "$2" "$W/common/DockAutoHide.h"
  { grep '^static int gDMAutoHideAppleRefused = \|^static BOOL gDMAutoHideSyncing = \|^static int gDMAutoHideTrollPad = ' "$1"
    if grep -q '^static int gDMAutoHideTrollPad = ' "$1"; then echo '#define NEW_START (gDMAutoHideTrollPad = -1)'; else echo '#define NEW_START ((void)0)'; fi
    for f in 'static int DMDockAutoHideStoredInt(CFStringRef key) {' 'static void DMDockAutoHideSyncSM(NSString *why) {'; do awk -v h="$f" 'index($0, h) == 1 {f=1} f {print} f && /^}/ {exit}' "$1"; done; } > "$W/code.inc"
  clang -fobjc-arc -O1 -Wall -Werror -Wno-unused-function -Wno-unused-variable -I"$W" -framework Foundation -o "$W/t" test-autohidetick.m 2> "$W/cc.txt"
}
build "$X" "$H" || { head -20 "$W/cc.txt"; echo "FAIL  test-autohidetick.m does not build"; exit 1; }
"$W/t" || rc=1
[ -z "${AHT_X:-}" ] || exit $rc
echo "== made-to-fail copies"
n=0
bad() {   # $1 what, $2 x or h: the file, $3 sed
  n=$((n + 1)); cp "$X" "$W/bad.x"; cp "$H" "$W/bad.h"; local f="$W/bad.$2" o="$X"; [ "$2" = x ] || o="$H"; sed -E "$3" "$o" > "$f"
  if cmp -s "$o" "$f"; then echo "FAIL  made-to-fail: the line is not there: $1"; rc=1; return; fi
  if ! build "$W/bad.x" "$W/bad.h"; then echo "FAIL  made-to-fail: the copy does not build: $1"; head -5 "$W/cc.txt"; rc=1; return; fi
  if "$W/t" > "$W/bad.txt" 2>&1; then echo "FAIL  made-to-fail: not caught: $1"; rc=1; else echo "PASS  caught: $1 ($(grep -c '^FAIL' "$W/bad.txt"))"; fi
}
bad "TrollPad's answer taken for a change of Apple's tick (1.9.5)" h 's/^(static inline int MSBDAutoHideSyncedNow\(.*\{ return) .*$/\1 (void)then, (void)now, synced; }/'
bad "only its coming counts, not its going" h 's/\(then > 0\) == \(now > 0\) \? synced : -1/then > 0 || now <= 0 ? synced : -1/'
bad "who answered is not remembered: every start with TrollPad is a first one" x 's/^    if \(\(reader > 0\) != \(trollPad > 0\)\) \{$/    if (0) {/'
bad "nothing synced ever counts: a tick moved in Control Center is written back" h 's/\(then > 0\) == \(now > 0\) \? synced : -1/(void)then, (void)now, (void)synced, -1/'
echo "($n made-to-fail copies)"
[ $rc = 0 ] && echo "test-autohidetick: PASS" || echo "test-autohidetick: FAIL"
exit $rc
