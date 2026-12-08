#!/bin/bash
# FEATURE: finder-native
# test-scrollhit.sh: Direct-linked Mac Catalyst test of scroll routing layer-first decision (Wave 1 M11 MSBDNativeWindowFinder.o).
cd "$(dirname "$0")" || exit 1
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
X0=${OS_SB_X:-../statusbar/MSBDInputRouter.x}; M0=${OS_MODULE_M:-../statusbar/MSBDNativeWindowFinder.m}
DECIDE='static BOOL DMNativeScrollIsOurs(UIEvent *event, UIWindow *named) {'
fn() { awk -v h="$2" 'index($0, h) == 1 { f = 1; print; next } f { print } f && /^[}]/ { exit }' "$1"; }

MFLAGS=(-target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -Werror=implicit-function-declaration -DDEBUG=1 -DMSBD_M11_UNIT_TEST=1)
LFLAGS=(-L"$SDK/System/iOSSupport/usr/lib" -framework UIKit -framework Foundation -framework CoreGraphics -framework QuartzCore -framework QuickLook -framework UniformTypeIdentifiers -framework ImageIO -framework AudioToolbox -framework CoreText -framework IOKit)
clang "${MFLAGS[@]}" -O1 -c "$M0" -o "$W/m11_base.o"
clang "${MFLAGS[@]}" -O1 -c MSBDNativeTestStubs.m -o "$W/stubs.o"

cut_sbx() {
  local X=$1 o=$2
  awk -v h="$DECIDE" 'index($0, h) == 1 { f = 1 } f { print } f && index($0, "static id DMScrollWSWindow(id self, SEL _cmd) {") == 1 { s = 1 } s && /^[}]/ { exit }' "$X" > "$o"
  grep -qF "$DECIDE" "$o" && grep -qF 'static id DMScrollWSWindow(id self, SEL _cmd) {' "$o" && grep -qF 'static id (*o_DMScrollWS)(id, SEL);' "$o"
}
build() {
  clang "${MFLAGS[@]}" -O1 -I"$(dirname "$1")" "${LFLAGS[@]}" "$W/m11_base.o" "$W/stubs.o" test-scrollhit.m -o "$2" 2> "$2.cc.txt"
}

sites() {
  local X=$1 M=$2 q=$3 n=0
  if fn "$X" "$DECIDE" | awk '/UIView \*hit = DMNativeLayerHitTest\(layer, @selector\(hitTest:withEvent:\), p, nil\);/ && !a { a = NR }
                              /^    if \(!hit\) return NO;$/ && !b { b = NR } /DMNativeWindowTaking\(sp, layer\.windowLevel\)\) return NO;/ && !c { c = NR }
                              END { exit !(a && b == a + 1 && c > b) }'; then
    [ -n "$q" ] || echo "PASS  StatusBar.x: the decision asks our layer first and stops at its no, before the windows above it are walked"
  else [ -n "$q" ] || echo "FAIL  StatusBar.x: DMNativeScrollIsOurs walks the windows above the layer before the layer's own no"; n=$((n + 1)); fi
  if [ "$(fn "$X" "$DECIDE" | grep -c 'DMNativeWindowTaking(')" = 1 ] && [ "$(fn "$X" "$DECIDE" | grep -c 'DMNativeLayerHitTest(')" = 1 ]; then
    [ -n "$q" ] || echo "PASS  StatusBar.x: each of the two tests once per decision"
  else [ -n "$q" ] || echo "FAIL  StatusBar.x: the decision asks the layer or the windows more than once"; n=$((n + 1)); fi
  if fn "$M" 'static DMNativeWindow *DMNativeWindowAtScreenPoint(CGPoint p) {' | awk '/DMNativeLayerHitTest\(gNativeLayer/ && !a { a = NR } /if \(!hit\) return nil;/ && !b { b = NR }
                                                                                    /DMNativeWindowTaking\(p, gNativeLayer\.windowLevel\)/ && !c { c = NR } END { exit !(a && b > a && c > b) }'; then
    [ -n "$q" ] || echo "PASS  MSBDNativeWindowFinder.m: DMNativeWindowAtScreenPoint asks the layer first, then the windows above it"
  else [ -n "$q" ] || echo "FAIL  MSBDNativeWindowFinder.m: DMNativeWindowAtScreenPoint no longer asks the layer first"; n=$((n + 1)); fi
  return $n
}

run() {
  local X=$1 M=$2 d=$3 q=$4 n=0 s r out
  mkdir -p "$d"
  cut_sbx "$X" "$d/scrollhit-sbx.inc" || { echo "FAIL  $X: decision or hook not found"; return 99; }
  build "$d/scrollhit-sbx.inc" "$d/t" || { [ -n "$q" ] || cat "$d/t.cc.txt"; echo "FAIL  the real code did not build"; return 99; }
  for s in $("$d/t" list); do
    [ -n "$q" ] || echo "-- $s"
    out=$("$d/t" "$s"); r=$?
    [ -n "$q" ] || echo "$out"
    [ $r -ge 128 ] && { [ -n "$q" ] || echo "FAIL  $s ended by signal $((r - 128))"; r=1; }
    n=$((n + r))
  done
  [ -n "$q" ] || echo "-- site checks"
  sites "$X" "$M" "$q"; s=$?
  n=$((n + s)); [ $n -ge 99 ] && n=98
  return $n
}

run "$X0" "$M0" "$W/real"; rc=$?
[ $rc = 0 ] && echo "test-scrollhit: all pass" || echo "test-scrollhit: FAILED ($rc check(s))"
[ -n "$OS_SB_X$OS_MODULE_M" ] && exit $rc

unfix() { perl -0777 -pe '$n = s/\n    \/\/ \(our own windows first,[^\n]*\n    \/\/ [^\n]*\n(    UIView \*hit = DMNativeLayerHitTest\([^\n]*\n    if \(!hit\) return NO;\n)(    CGPoint sp = [^\n]*\n    if \(DMNativeWindowTaking\(sp[^\n]*\n)/\n$2$1/; END { exit($n == 1 ? 0 : 1) }' "$1"; }

echo "-- made-to-fail copies (each must fail)"
k=0
mtf() {
  local d="$W/m$((++k))" c
  mkdir -p "$d"; c="$d/StatusBar.x"
  if [ "$2" = unfix ]; then unfix "$X0" > "$c"; else perl -0777 -pe "$2" "$X0" > "$c"; fi
  cmp -s "$c" "$X0" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
  run "$c" "$M0" "$d/w" q; local n=$?
  if [ $n -gt 0 ] && [ $n -lt 99 ]; then echo "PASS  caught: $1 ($n check(s) fail)"; else echo "FAIL  not caught: $1 ($n)"; rc=1; fi
}
mtf "the windows walked before the layer's test again" unfix
mtf "the layer's no not taken as the answer" 's/(UIView \*hit = DMNativeLayerHitTest\(layer, \@selector\(hitTest:withEvent:\), p, nil\);\n)    if \(!hit\) return NO;\n/$1/'
mtf "the windows above the layer no longer asked" 's/\n    if \(DMNativeWindowTaking\(sp, layer\.windowLevel\)\) return NO;[^\n]*//'
mtf "the decision made at every ask" 's/BOOL known = hid && hid == gDMScrollWSHID && ts == gDMScrollWSTime, ours = gDMScrollWSOurs;/BOOL known = NO, ours = gDMScrollWSOurs;/'

echo "-- the same answer for every scroll: random worlds on this code and on the code before the fix"
REF=$OS_REF_X
if [ -z "$REF" ]; then
  REF="$W/ref/StatusBar.x"; mkdir -p "$W/ref"
  unfix "$X0" > "$REF" || { echo "FAIL  the fix could not be taken out of this copy"; exit 1; }
fi
mkdir -p "$W/new" "$W/old"
cut_sbx "$X0" "$W/new/scrollhit-sbx.inc" && build "$W/new/scrollhit-sbx.inc" "$W/new/t" || { echo "FAIL  this code did not build for the traces"; exit 1; }
cut_sbx "$REF" "$W/old/scrollhit-sbx.inc" && build "$W/old/scrollhit-sbx.inc" "$W/old/t" || { cat "$W/old/t.cc.txt"; echo "FAIL  the code before the fix did not build"; exit 1; }
"$W/new/t" trace 1874 400 > "$W/new/trace.txt" || { echo "FAIL  this code crashed in the random worlds"; exit 1; }
"$W/old/t" trace 1874 400 > "$W/old/trace.txt" || { echo "FAIL  the code before the fix crashed in the random worlds"; exit 1; }
res=$(paste -d'|' "$W/old/trace.txt" "$W/new/trace.txt" | awk -F'|' '
  { split($1, o, " "); split($2, m, " "); lines++
    if (o[1] != m[1] || o[3] != m[3] || o[5] != m[5] || o[7] != m[7]) { bad++; if (!shown++) print "differ: " $1 " / " $2 > "/dev/stderr" }
    if (m[3] == "MIXED" || o[3] == "MIXED") mixed++
    if (m[3] == "ours") ours++
    if (o[7] == 1) { if (o[9] != m[9] || o[11] != m[11]) { bad++; if (!shown++) print "walk differs where the layer hits: " $1 " / " $2 > "/dev/stderr" } }
    else { if (m[9] != 0 || m[11] != "-") { bad++; if (!shown++) print "a walk where the layer says no: " $2 > "/dev/stderr" } if (o[9] > 0) saved++ }
    lo += o[9]; ln += m[9]; ho += (o[11] == "-" ? 0 : split(o[11], x, "+")); hn += (m[11] == "-" ? 0 : split(m[11], y, "+")) }
  END { printf "%d %d %d %d %d %d %d %d %d\n", lines, bad, mixed, ours, saved, lo, ln, ho, hn }')
read -r lines bad mixed ours saved lo ln ho hn <<< "$res"
if [ "$lines" = 8000 ] && [ "$(wc -l < "$W/old/trace.txt" | tr -d " ")" = 8000 ] && [ "$bad" = 0 ] && [ "$mixed" = 0 ] && [ "$ours" -gt 0 ] && [ "$saved" -gt 0 ] && [ "$ln" -lt "$lo" ]; then
  echo "PASS  400 random worlds, $lines scrolls ($ours ours): the same window for every scroll; window lists $lo -> $ln, window hit tests $ho -> $hn"
else echo "FAIL  the random worlds: $lines scrolls, $bad differ, $mixed mixed answers, $ours ours, $saved saved, lists $lo -> $ln"; rc=1; fi
exit $rc
