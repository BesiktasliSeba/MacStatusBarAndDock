#!/bin/bash
# test-barshown.sh -- the bar shows over a full-screen game also while Automatically Hide has it away (652). TREE=<dir>: another tree, e.g. the code before
# the fix: it must fail.
cd "$(dirname "$0")" || exit 1
S=${TREE:-..}/statusbar/MSBDBarAutoHide.x; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; fails=0
build() { mkdir -p "$2"; awk 'index($0, "static void DMBarRevealShow(NSString *bundle, int by, NSString *why) {") == 1 {f=1} f {print} f && /^}/ {exit}' "$1" > "$2/bs-real.inc"; grep -E '^    if \(!gSBHidden && .*now - gSBRevealedAt > 1\.0' "$1" > "$2/bs-tick.inc"
  [ -s "$2/bs-real.inc" ] && [ "$(wc -l < "$2/bs-tick.inc")" -eq 1 ] || { echo "FAIL  the code was not found"; return 1; }
  clang -fobjc-arc -Wall -Werror -Wno-unused-function -Wno-unused-variable -framework Foundation -framework QuartzCore -I"$2" -o "$2/t" test-barshown.m; }
build "$S" "$W/real" && "$W/real/t" || fails=1
if [ -z "${TREE:-}" ]; then
  mtf() { k=$((k + 1)); local d="$W/m$k"; mkdir -p "$d"; perl -0pe "$2" "$S" > "$d/c.x"; cmp -s "$d/c.x" "$S" && { echo "FAIL  mtf $1: the copy did not change"; fails=1; return; }
    build "$d/c.x" "$d" > "$d/b.txt" 2>&1 || { echo "FAIL  mtf $1: did not build"; head -3 "$d/b.txt"; fails=1; return; }
    if "$d/t" > "$d/o.txt" 2>&1; then echo "FAIL  mtf $1: not caught"; fails=1; else echo "PASS  mtf $1: caught"; fi; }
  mtf "it stays above the edge, as up to 1.9.5.2" 's/    if \(gSBHidden\) DMStatusBarSetHidden\(NO, @"asked for over a full-screen app"\);[^\n]*\n//'
  mtf "it goes again at once, no pointer being at it" 's/if \(!gSBHidden && !gBarRevealApp && /if (!gSBHidden \&\& /'
fi
[ $fails = 0 ] && echo "test-barshown: all pass" || { echo "test-barshown: FAILED"; exit 1; }
