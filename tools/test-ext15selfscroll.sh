#!/bin/bash
# test-ext15selfscroll.sh: scrolling a view on an external display (iPadOS 15, appbridge/AppBridge.x) that is no scroll view: a page drawn by an engine of its own.
#   Only a UIScrollView was moved there, so such a page stayed where it was.
# The scroll code is cut out of AppBridge.x (E15SS_A: another copy) and run on the Mac against stand-ins (test-ext15selfscroll.m); then made-to-fail
# copies, each must fail (E15SS_NO_MTF=1: none).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
A0=${E15SS_A:-../appbridge/AppBridge.x}
run() {   # $1 AppBridge.x, $2 dir: builds and runs the cut-out code
  mkdir -p "$2"
  awk '/^static __weak UIScrollView \*gMABScrollView;/ { f = 1 } /^\/\/ TV cursor shape/ { f = 0 } f { print }' "$1" > "$2/one-ss.inc"
  [ "$(wc -l < "$2/one-ss.inc")" -gt 60 ] || { echo "FAIL  the code was not found"; return 99; }
  clang -fobjc-arc -Wall -Wextra -Wno-unused-parameter -Werror=implicit-function-declaration -I"$2" -framework Foundation -framework CoreGraphics -framework QuartzCore -o "$2/t" test-ext15selfscroll.m 2> "$2/cc.txt" \
    || { cat "$2/cc.txt"; echo "FAIL  the code did not build"; return 99; }
  "$2/t"
}
r=0
run "$A0" "$W/real" || r=1
if [ -z "$E15SS_NO_MTF" ]; then
  i=0
  mtf() {   # $1 what, $2 perl edit: the copy must differ, build, and fail
    i=$((i + 1)); local a="$W/A$i.x"; cp "$A0" "$a"; perl -0pi -e "$2" "$a"
    if cmp -s "$a" "$A0"; then echo "FAIL  made to fail: the change did not apply: $1"; r=1; return; fi
    run "$a" "$W/m$i" > "$W/say$i" 2>&1; local c=$?
    [ $c = 99 ] && { echo "FAIL  made to fail: the copy does not build: $1"; r=1; return; }
    if [ $c = 0 ]; then echo "FAIL  made to fail, not caught: $1"; r=1; else echo "PASS  caught: $1"; fi
  }
  mtf "only a scroll view is moved" 's/ else MABPanBy\(dx, dy\);//'
  mtf "a new stroke does not end the last one" 's/(MABScrollEnd\(gMABScrollView\);\n)        MABPanEnd\(\);\n/$1/'
  mtf "the end is not said" 's/ MABPanEnd\(\); gMABScrollLatched = NO;/ gMABScrollLatched = NO;/'
  mtf "a step is told again" 's/gMABPanNew = v \? CGPointMake\(q\.x - o\.x, q\.y - o\.y\) : p;/(void)q; (void)o;/'
  mtf "the time is the recognizer's own, long ago" 's/NSSelectorFromString\(@"scrollTimestamp"\)/NSSelectorFromString(@"noSuchTime")/'
  mtf "a recognizer for fingers is taken" 's/ \|\| \(\(UIPanGestureRecognizer \*\)g\)\.allowedScrollTypesMask == 0//'
  mtf "one that is off is taken" 's/ \|\| !g\.enabled \|\|/ ||/'
  mtf "a page out of its window is told" 's/if \(!g\.view\.window\)/if (!g)/'
  mtf "the place does not go with the scroll" 's/gMABPanAt\.y \+ gMABPanAll\.y/gMABPanAt.y/'
fi
[ $r = 0 ] && echo "ALL PASS" || echo "FAILED"
exit $r
