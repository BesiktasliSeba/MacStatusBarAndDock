#!/bin/bash
# test-mswleftpic.sh: the picture of the desktop under the open Mac Switcher has no Mac Switcher in it, neither its own window nor the second one
# SpringBoard's root scene window draws (iPadOS 16 to 18), and what is drawn from parts is not kept as the desktop's tile. See test-mswleftpic.m.
# The real functions are cut out of statusbar/MSBDMacSwitcher.m (MSW_M: another copy, e.g. the code before the repair); then the site checks; then
# made-to-fail copies: each takes one part of the repair out and must fail.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
M0=${MSW_M:-../statusbar/MSBDMacSwitcher.m}
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }   # one function of a file, from its first line
SKIP='static NSArray<UIWindow *> *DMMSWPicSkip(UIScreen *s) {'
run() {   # $1 MSBDMacSwitcher.m, $2 work dir, $3 quiet; 0 all pass, 1 a check failed, 99 not built
  local M=$1 d=$2 q=$3 h n
  mkdir -p "$d"
  for h in "$SKIP" 'static UIView *DMMSWScreenWithoutView(void) {' 'static UIView *DMMSWLeftPictureNow(BOOL wasOpen, NSString **src) {'; do
    if [ -n "$(fn "$M" "$h")" ]; then fn "$M" "$h"
    elif [ "$h" = "$SKIP" ]; then echo 'static NSArray<UIWindow *> *DMMSWPicSkip(UIScreen *s) { return gMSWWindow ? @[gMSWWindow] : @[]; }'   # (the code before the repair)
    else echo "FAIL  $M: no function starting \"$h\"" >&2; return 99; fi
  done > "$d/leftpic-real.inc" || return 99
  clang -O1 -fobjc-arc -Wall -Wno-unused-function -Wno-objc-method-access -Werror=implicit-function-declaration -I"$d" -framework Foundation -framework CoreGraphics \
        -o "$d/t" test-mswleftpic.m 2> "$d/cc.txt" || { head -20 "$d/cc.txt"; echo "FAIL  the real code did not build"; return 99; }
  "$d/t" > "$d/out"; n=$?
  [ -n "$q" ] || cat "$d/out"
  /usr/bin/grep -q ' checks, ' "$d/out" || { echo "FAIL  the test ended before its last line"; return 99; }
  FAILS=$(/usr/bin/grep -c '^FAIL' "$d/out")
  return $n
}
rc=0
run "$M0" "$W/real"; [ $? = 0 ] || rc=1
c() { if (eval "$2") >/dev/null 2>&1; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi; }
c "one place asks UIKit for the screen without windows, with the list above" \
  "[ \$(/usr/bin/grep -c 'NSSelectorFromString(@\"_snapshotExcludingWindows:withRect:\")' '$M0') = 1 ] && /usr/bin/grep -qF '@\"_snapshotExcludingWindows:withRect:\"), DMMSWPicSkip(s), s.bounds)' '$M0'"
c "no plain picture of the screen stands in for it at the view's opening" \
  "! /usr/bin/grep -q 'DMMSWScreenWithoutView() *?:' '$M0'"
c "Stage Manager's switch: a picture drawn from parts is not kept as the desktop's tile, an older tile goes with it" \
  "fn '$M0' 'static void DMMSWSMSwitchEnd(NSInteger toId) {' | /usr/bin/grep -qF 'if (old && fromId != toId && [objc_getAssociatedObject(old, kMSWNotKeptKey) boolValue]) [gMSWShots removeObjectForKey:@(fromId)];'"
c "  ... nor as the Home Screen's picture" \
  "[ \$(/usr/bin/grep -c 'gMSWSMHomeShot = gMSWSMSwOld' '$M0') = \$(/usr/bin/grep 'gMSWSMHomeShot = gMSWSMSwOld' '$M0' | /usr/bin/grep -cF '![objc_getAssociatedObject(gMSWSMSwOld, kMSWNotKeptKey) boolValue]') ]"
if [ -z "$MSW_M" ]; then
  echo "-- made-to-fail copies (each must fail)"
  k=0
  mtf() {   # $1 what, $2 perl expression (the whole file at once)
    local d="$W/m$((++k))" n
    mkdir -p "$d"; perl -0777 -pe "$2" "$M0" > "$d/M.m"
    cmp -s "$d/M.m" "$M0" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
    run "$d/M.m" "$d/w" q; n=$?
    if [ $n = 1 ]; then echo "PASS  caught: $1 ($FAILS check(s) fail)"; else echo "FAIL  not caught: $1"; rc=1; fi
  }
  mtf "SpringBoard's root scene window stays in the picture (as 1.9.5: KT's portrait desktop)" 's/DMMSWPicSkip\(s\), s\.bounds/(gMSWWindow ? @[gMSWWindow] : @[]), s.bounds/'
  mtf "the root scene window of every display left out" 's/ && w\.screen == s\) \[skip addObject:w\];/) [skip addObject:w];/'
  mtf "our own window not left out" 's/    if \(gMSWWindow\) \[skip addObject:gMSWWindow\];\n//'
  mtf "the plain picture of the screen when UIKit gives none without the view (as 1.9.5)" 's/pic = DMMSWDeskPicture\(gMSWCur, DMMSWScreen\(\)\.bounds\); if \(pic\) objc_setAssociatedObject\(pic, kMSWNotKeptKey, \@YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC\);/pic = [DMMSWScreen() snapshotViewAfterScreenUpdates:YES];/'
  mtf "a desktop drawn from its parts kept as its tile" 's/ if \(pic\) objc_setAssociatedObject\(pic, kMSWNotKeptKey, \@YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC\); \}\n        return pic;/ }\n        return pic;/'
  mtf "the closed view's picture waits for a drawing" 's/pic = \[DMMSWScreen\(\) snapshotViewAfterScreenUpdates:NO\]; DMMSWSpanEnd/pic = [DMMSWScreen() snapshotViewAfterScreenUpdates:YES]; DMMSWSpanEnd/'
fi
[ $rc = 0 ] && echo "PASS  test-mswleftpic" || echo "FAIL  test-mswleftpic"
exit $rc
