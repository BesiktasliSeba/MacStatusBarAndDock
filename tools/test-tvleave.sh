#!/bin/bash
# FEATURE: tv-desktop
# test-tvleave.sh -- the iPadOS 15 desktop on a display: its Spotlight and a file drag end when the pointer goes back to the iPad (660). The real functions,
# cut out of statusbar/Ext15Desktop.m. TVL_M=<file>: another copy, e.g. 1.9.5's: it must fail there.
cd "$(dirname "$0")" || exit 1
X=${TVL_M:-../statusbar/Ext15Desktop.m}; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; fails=0
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }
one() { grep -F -m1 "$2" "$1"; }
run() {   # $1 a copy of the file, $2 dir: 0 all pass, 1 a row fails, 2 no build
  mkdir -p "$2"; { one "$1" 'static BOOL XPanelTakesKeys(BOOL panel, BOOL spotlight, BOOL pointerThere, BOOL locked) {'; fn "$1" 'static void XPanelKeys(void) {'; fn "$1" 'void XSpotEnd(void) {'; fn "$1" 'static void XClosePanel(NSString *why) {'
    fn "$1" 'static void XFileDragMove(BOOL end) {'; fn "$1" 'static void XPressDrop(void) {'; fn "$1" 'static void XLeaveTV(double xFraction) {'; fn "$1" 'static void hHandleKey(id self, SEL _cmd, id ev) {'; } > "$2/tvleave-real.inc"
  [ "$(grep -c '^}' "$2/tvleave-real.inc")" = 7 ] || { echo "a function is not found"; return 2; }
  clang -fobjc-arc -O1 -Wall -Werror -Wno-unused-function -Wno-unused-variable -Wno-undef -I ../common -I "$2" -framework Foundation -framework CoreGraphics -o "$2/t" test-tvleave.m 2> "$2/cc.txt" || { head -12 "$2/cc.txt"; return 2; }
  "$2/t"
}
run "$X" "$W/real"; case $? in 0) ;; 1) fails=1;; *) echo "FAIL  the test does not build"; exit 1;; esac
fn "$X" 'static void XDragMove(CGPoint translation, BOOL end) {' | sed -n '1,4p' | grep -qF '    if (gFileDrag) { XFileDragMove(end); return; }' && echo "PASS  a file drag's moves and its end go through XFileDragMove" || { echo "FAIL  XDragMove no longer begins with the file drag"; fails=1; }
[ -z "${TVL_M:-}" ] || exit $fails
mtf() {   # $1 name, $2 a perl substitution
  local d="$W/m$((++k))"; mkdir -p "$d"; perl -0pe "$2" "$X" > "$d/copy.m"
  cmp -s "$X" "$d/copy.m" && { echo "FAIL  mtf $1: the copy did not change"; fails=1; return; }
  run "$d/copy.m" "$d/b" > "$d/out.txt"; case $? in 1) echo "PASS  mtf $1: caught ($(grep -c '^FAIL' "$d/out.txt") rows)";; 0) echo "FAIL  mtf $1: not caught"; fails=1;; *) cat "$d/out.txt"; echo "FAIL  mtf $1: no build"; fails=1;; esac
}
k=0
mtf "Spotlight stays open (up to 1.9.5.1)" 's/    if \(\[objc_getAssociatedObject\(gTVPanel, \@selector\(description\)\) isEqual:\@"spotlight"\]\) XClosePanel\(\@"the pointer leaves the display"\);\n//'
mtf "every panel closes" 's/    if \(\[objc_getAssociatedObject\(gTVPanel, \@selector\(description\)\) isEqual:\@"spotlight"\]\) XClosePanel\(\@"the pointer leaves/    XClosePanel(\@"the pointer leaves/'
mtf "a file drag is left as it is (up to 1.9.5.1)" 's/    if \(!begun\) return;[^\n]*\n/    if (!begun || gFileDrag) return;\n/'
mtf "a drag cut short is dropped" 's/gFDProposal >= 2 && !gPressCancelled/gFDProposal >= 2/'
[ $fails = 0 ] && echo "test-tvleave.sh: all checks pass" || { echo "test-tvleave.sh: FAILED"; exit 1; }
