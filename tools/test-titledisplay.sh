#!/bin/bash
# FEATURE: external-display
# test-titledisplay.sh -- Zoom and Fill by a double tap on a title bar take the desktop the window stands on (652). TREE=<dir>: another tree, e.g. the
# code before the fix: it must fail.
cd "$(dirname "$0")" || exit 1
S=${TREE:-..}/statusbar/MSBDWindowChrome.x; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; fails=0
build() { mkdir -p "$2"; awk 'index($0, "static void DMTitleTapNative(DMNativeWindow *w, NSString *why) {") == 1 {f=1} f {print} f && /^}/ {exit}' "$1" > "$2/td-real.inc"; [ -s "$2/td-real.inc" ] || { echo "FAIL  the function was not found"; return 1; }
  clang -fobjc-arc -Wall -Werror -Wno-unused-function -Wno-unused-variable -DMSBD_EXT15=1 -framework Foundation -framework CoreGraphics -I"$2" -o "$2/t" test-titledisplay.m; }
build "$S" "$W/real" && "$W/real/t" || fails=1
if [ -z "${TREE:-}" ]; then
  mtf() { k=$((k + 1)); local d="$W/m$k"; mkdir -p "$d"; perl -0pe "$2" "$S" > "$d/c.x"; cmp -s "$d/c.x" "$S" && { echo "FAIL  mtf $1: the copy did not change"; fails=1; return; }
    build "$d/c.x" "$d" > "$d/b.txt" 2>&1 || { echo "FAIL  mtf $1: did not build"; head -3 "$d/b.txt"; fails=1; return; }
    if "$d/t" > "$d/o.txt" 2>&1; then echo "FAIL  mtf $1: not caught"; fails=1; elif grep -q '^test-titledisplay: ' "$d/o.txt"; then echo "PASS  mtf $1: caught"; else echo "FAIL  mtf $1: did not run to its end"; fails=1; fi; }
  mtf "the iPad's desktop is taken, as up to 1.9.5.2" 's/DM_DISPDESK \? MSBDDisplayWinScopeIn\(w\) : 0;/0;/'
  mtf "Fill there has no way back, as up to 1.9.5.2" 's/MSBDDisplayWinPlace\(w, there \? @"previous" : @"fill"\);/MSBDDisplayWinPlace(w, @"fill");/'
fi
[ $fails = 0 ] && echo "test-titledisplay: all pass" || { echo "test-titledisplay: FAILED"; exit 1; }
