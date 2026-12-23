#!/bin/bash
# test-clockback.sh: the big bar after a Slide Over window is put away (test-clockback.m): the clock balancer's functions as built, cut out of
# statusbar/MSBDBarLook.x, run with stand-ins for UIKit; then the line of the bar's layout the test's own layout follows; then the made-to-fail copy
# (the clock given back with no layout asked, as until 1.9.2). MSBD_TEST_LOOK: another MSBDBarLook.x, e.g. an older build's.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
X=${MSBD_TEST_LOOK:-../statusbar/MSBDBarLook.x}
fn() { awk -v s="$2" 'index($0, s) == 1 && !f {f=1; print; if ($0 ~ /[;}] *(\/\/.*)?$/ && $0 !~ /\{ *(\/\/.*)?$/) exit; next} f {print} f && /^}/ {exit}' "$1"; }
build() {   # $1 MSBDBarLook.x, $2 out dir
  mkdir -p "$2"
  {
    fn "$1" 'MSBD_MENU_BAR_SHARED BOOL DMLabelShown(UIView *v)'
    fn "$1" 'MSBD_MENU_BAR_SHARED CGFloat DMEffectiveAlpha(UIView *v) {'
    # from the balancer's class to its end, then the starter (the debug part between them is not cut)
    awk '/^@interface DMClockBalancer : NSObject$/{f=1} f{print} f&&/^@implementation DMClockBalancer$/{i=1} i&&/^@end$/{exit}' "$1"
    fn "$1" 'MSBD_MENU_BAR_SHARED void DMStartClockBalanceIfNeeded(void) {'
  } > "$2/clockback-gen.h"
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -I"$2" -framework Foundation -framework CoreGraphics -o "$2/t" test-clockback.m 2> "$2/cc" || { cat "$2/cc"; return 99; }
  [ -s "$2/cc" ] && { echo "FAIL  warnings:"; cat "$2/cc"; return 98; }
  return 0
}
rc=0
build "$X" "$W/real" || { echo "FAIL  the sources as built did not build"; exit 1; }
"$W/real/t" || rc=1
if [ "$(grep -c 'CGFloat tw = DMLabelShown(timeLabel) ? ' ../statusbar/MSBDBarLayout.x)" = 1 ]; then echo "PASS  the bar's layout counts the time only while its label shows (what the test's layout follows)"; else echo "FAIL  the bar's layout counts the time another way: this test's Layout() must follow it"; rc=1; fi
if [ -z "${MSBD_TEST_LOOK:-}" ]; then
  grep -v '^    if (!suppressed) \[fg setNeedsLayout\];$' "$X" > "$W/old.x"
  if cmp -s "$X" "$W/old.x"; then echo "FAIL  made to fail (no layout asked when the clock comes back): the line to take out is gone"; rc=1
  elif ! build "$W/old.x" "$W/m" > /dev/null; then echo "FAIL  made to fail (no layout asked when the clock comes back): did not build"; rc=1
  elif "$W/m/t" > "$W/m/out" 2>&1; then echo "FAIL  made to fail (no layout asked when the clock comes back): the test still passes"; rc=1
  else echo "PASS  made to fail (no layout asked when the clock comes back): caught ($(grep -c '^FAIL' "$W/m/out") checks)"; fi
fi
[ $rc = 0 ] && echo "test-clockback: all pass" || echo "test-clockback: FAILED"
exit $rc
