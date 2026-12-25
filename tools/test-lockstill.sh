#!/bin/bash
# test-lockstill.sh: Mac Lock Screen's "no still picture of the wallpaper" (Blurred Wallpaper is not offered then): one bad look was kept for that wallpaper
# for good, and three misses for the whole SpringBoard run, though the picture came back (after 1.9.5). The real functions of MacLockScreen.x are cut out
# and played (test-lockstill.m), then made-to-fail copies: each must fail. LST_X=<file> LST_H=<file>: the code of 1.9.5 (its rows must fail).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
X=${LST_X:-../macsettings/MacLockScreen.x} H=${LST_H:-../common/MacLockBackdrop.h}
rc=0; OLD=""; [ -n "$LST_X" ] && OLD=-DLST_OLD
fn() { awk -v h="$2" 'index($0, h) == 1 && !/;$/ {f=1} f {print} f && /^[}]/ {exit}' "$1"; }
play() {   # $1 MacLockScreen.x, $2 MacLockBackdrop.h, $3 dir: 0 all pass, 1 a check fails, 2 it does not build
  mkdir -p "$3/tools" "$3/common"; cp test-lockstill.m "$3/tools/" && cp "$2" "$3/common/MacLockBackdrop.h" || return 2
  { /usr/bin/grep '^static BOOL gProbingPosterCap' "$1"; /usr/bin/grep '^static NSString \*gPosterCapAskedAgain' "$1"
    for f in 'static void MLPosterCapAnswer(' 'static void MLProbePosterCap17IfNeeded(void) {' 'static void MLNoStill(' 'static void MLStillShown(void) {' 'static void MLBackdropMake('; do fn "$1" "$f"; done; } > "$3/tools/real.inc"
  clang -fobjc-arc -O1 -Wall -Werror -Wno-unused-function -Wno-unused-variable -Wno-undeclared-selector $OLD -framework Foundation -framework CoreGraphics -framework ImageIO \
    -o "$3/t" "$3/tools/test-lockstill.m" 2> "$3/cc.txt" || { head -8 "$3/cc.txt"; return 2; }
  (cd "$3" && ./t)
}
echo "== the real code"
play "$X" "$H" "$W/real" || { rc=1; echo "FAIL  the real code"; }
[ -n "$LST_X" ] && exit $rc
echo "== made-to-fail copies"
k=0
mtf() {   # $1 name, $2 x or h (the file), $3 old, $4 new
  local f=$X d="$W/m$((++k))"; [ "$2" = h ] && f=$H
  mkdir -p "$d"
  python3 -I - "$f" "$d/copy" "$3" "$4" <<'PY' || { echo "FAIL  not there once: $1"; rc=1; return; }
import sys
src, dst, old, new = sys.argv[1:5]
t = open(src, encoding='utf-8').read()
if t.count(old) != 1: sys.exit('%d times: %s' % (t.count(old), old))
open(dst, 'w', encoding='utf-8').write(t.replace(old, new))
PY
  if [ "$2" = h ]; then play "$X" "$d/copy" "$d/w" > "$d/out"; else play "$d/copy" "$H" "$d/w" > "$d/out"; fi
  case $? in 1) echo "PASS  caught: $1";; 0) echo "FAIL  not caught: $1"; rc=1;; *) head -3 "$d/out"; echo "FAIL  did not build: $1"; rc=1;; esac
}
mtf "a kept no is never asked again (up to 1.9.5)" h 'return !known || (!stillOK && !(askedAgain && [askedAgain isEqualToString:posterKey]));' 'return !known;'
mtf "a kept no is asked again at every Lock Screen" h '(!stillOK && !(askedAgain && [askedAgain isEqualToString:posterKey]))' '!stillOK'
mtf "a kept yes is asked again too" h '(!stillOK && !(askedAgain' '(!(askedAgain'
mtf "a no of the dark is kept" h 'return stillOK || screenIsOn;' 'return YES;'
mtf "a yes of the dark is lost" h 'return stillOK || screenIsOn;' 'return screenIsOn;'
mtf "the picture does not bring Blurred back" x '    gNoStill = NO; gStillRead = gOS' '    gStillRead = gOS'
mtf "Settings is not told" x 'gStillFailures = 0;   // (gStillRead: only 17/18 read it)
    MLWriteState();' 'gStillFailures = 0;'
mtf "written at every picture" x '    if (!gNoStill && (gOS < 17 || gStillRead)) return;
' ''
[ $rc = 0 ] && echo "test-lockstill: all pass" || echo "test-lockstill: FAILED"
exit $rc
