#!/bin/bash
# test-ext15move.sh: iPadOS 15, an app's window between the iPad and an external display (statusbar/Ext15Desktop.m): the app gets its new size first,
# then its new display, both ways. In one update Tips lost its list (22 Dec 2026). The real functions, cut out (E15_M: another copy), run on the
# Mac (test-ext15move.m); then the order in both moves; then made-to-fail copies.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
S0=${E15_M:-../statusbar/Ext15Desktop.m}
fn() { awk -v s="$2" '!f && index($0, s) == 1 { f = 1 } f { print; t = $0; o = gsub(/\{/, "", t); t = $0; c = gsub(/\}/, "", t); d += o - c; if (d <= 0) exit }' "$1"; }
line() { grep -nF -m1 -- "$2" <<< "$1" | cut -d: -f1; }
run() {   # $1 Ext15Desktop.m, $2 folder
  local add back a b bad=0
  mkdir -p "$2"
  { fn "$1" 'static CGRect XSizeStepFrame('; fn "$1" 'static void XSizeStep('; } > "$2/one-move.inc"
  clang -fobjc-arc -Wall -Wextra -Werror -I"$2" -framework Foundation -framework CoreGraphics -o "$2/t" test-ext15move.m 2> "$2/cc" || { echo "FAIL  the real code did not build"; head -5 "$2/cc"; return 99; }
  "$2/t" || bad=1
  add=$(fn "$1" 'static void XTVAdd(NSString *bundle, double scale) {'); back=$(fn "$1" 'static void XTVBack(NSString *bundle) {')
  a=$(line "$add" 'XSizeStep(scene, a.oldFrame, a.oldOrientation, size);'); b=$(line "$add" '@"setDisplayConfiguration:"')
  if [ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$b" ]; then echo "PASS  to the display: the size, then the display"; else echo "FAIL  to the display: the size, then the display"; bad=1; fi
  if grep -qF 'if (a.oldForeground) XSizeStep(' <<< "$add"; then echo "PASS  an app started for the display gets everything at once"; else echo "FAIL  an app started for the display gets everything at once"; bad=1; fi
  a=$(line "$back" 'XSizeStep(a.scene, a.tvFrame, 1,'); b=$(line "$back" '@"setDisplayConfiguration:"')
  if [ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$b" ]; then echo "PASS  back to the iPad: the size, then the display"; else echo "FAIL  back to the iPad: the size, then the display"; bad=1; fi
  return $bad
}
rc=0
run "$S0" "$W/real" || rc=1
if [ -z "$E15_M" ]; then
  echo "-- made-to-fail copies (each must fail)"
  k=0
  mtf() {
    local d="$W/m$((++k))"; mkdir -p "$d"; perl -0777 -pe "$2" "$S0" > "$d/E.m"
    cmp -s "$d/E.m" "$S0" && { echo "FAIL  \"$1\": nothing changed"; rc=1; return; }
    if run "$d/E.m" "$d" > "$d/out" 2>&1; then echo "FAIL  not caught: $1"; rc=1; elif grep -q 'did not build' "$d/out"; then echo "FAIL  \"$1\": did not build"; rc=1; else echo "PASS  caught: $1"; fi
  }
  mtf "everything in one update again" 's/    if \(a\.oldForeground\) XSizeStep\([^\n]*\n//'
  mtf "the way back in one update" 's/    if \(opens == 0\) XSizeStep\([^\n]*\n//'
  mtf "the size of an iPad on its side is not turned" 's/if \(orientation == 3 \|\| orientation == 4\) want/if (orientation == 9) want/'
  mtf "a step although nothing changes" 's/return CGSizeEqualToSize\(from\.size, want\) \? CGRectNull : /return /'
fi
[ $rc = 0 ] && echo "test-ext15move: all pass" || echo "test-ext15move: FAILED"
exit $rc
