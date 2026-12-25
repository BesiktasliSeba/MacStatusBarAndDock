#!/bin/bash
# test-pointercarry.sh: the pointer's life in the pointer program on iPadOS 15 (common/PointerCarry.h; 1.9.4, 459), what SpringBoard does when that program
# ends (XCarryWatch, cut out of statusbar/Ext15Carry.h), and copies with one thing broken, which must fail. PC_X=<file>: another Ext15Carry.h.
cd "$(dirname "$0")" || exit 1
D=${PC_D:-../common}; X=${PC_X:-../statusbar/Ext15Carry.h}
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
build() { clang -fobjc-arc -O1 -Wall -Wextra -Wno-missing-field-initializers -Wno-unused-function -I"$1" -framework Foundation -o "$1/t" test-pointercarry.m 2> "$1/cc" && [ ! -s "$1/cc" ] || { cat "$1/cc"; return 1; }; }
watch() { awk '/^static double gCarryFellAt;/ {print} /^static BOOL XCarryWatch\(void\) \{/ {f=1} f {print} f && /^}/ {exit}' "$1"; }
bad=0; mkdir "$W/new" "$W/m"; cp "$D/PointerCross.h" "$D/PointerCarry.h" "$D/CrashReports.h" "$W/new/"; cp "$D/PointerCross.h" "$D/CrashReports.h" "$W/m/"
watch "$X" > "$W/new/watch.inc"; cp "$W/new/watch.inc" "$W/m/"
build "$W/new" || { echo "FAIL  did not build without warnings"; exit 1; }
"$W/new/t" || bad=1
echo "-- made-to-fail copies (each must fail)"
mtf() {
  sed -E "$2" "$D/PointerCarry.h" > "$W/m/PointerCarry.h"
  cmp -s "$D/PointerCarry.h" "$W/m/PointerCarry.h" && { echo "FAIL  copy '$1' changed nothing"; bad=1; return; }
  build "$W/m" > /dev/null || { echo "FAIL  copy '$1' did not build"; bad=1; return; }
  "$W/m/t" > "$W/m/out"; local n=$?
  if [ "$n" -gt 0 ]; then echo "ok    $1: $n row(s) fail"; else echo "FAIL  copy '$1' passes"; bad=1; fi
}
mtf "two orientations mixed up"          's/case 1: \*hx = y; \*hy = h - x; break;/case 1: *hx = w - y; *hy = x; break;/'
mtf "the motion turned once more"        's/int did = 0, moves = mx != 0/if (c->plan.turn == 1) { double k = mx; mx = my; my = -k; } int did = 0, moves = mx != 0/'
mtf "the held place taken for the pointer" 's/c->landing = to.on == MSBDCrossPad; c->parking/c->landing = 0; c->parking/'
mtf "one put, never looked after"        's/if \(t - c->since < 0.02\) return MSBDCarryPut;/if (t - c->since < 0.02) return 0;/; s/\} else did \|= MSBDCarryPut;/}/'
mtf "held where it left"                 's/int there = .*;/int there = 1;/'
mtf "iPadOS's put not waited for"        's/if \(off < 2 \|\| /if (1 || /'
mtf "a hand that stops there sees none"  's/if \(c->landing\) \{ c->landing = 0; return MSBDCarryLanded; \}/if (c->landing) return 0;/'
mtf "held only at the next motion"       's/c->parking = 0; return MSBDCarryHold;/return 0;/'
mtf "the button makes no difference"     's/\(down \&\& !c->plan.heldCrosses\)/(down \&\& 0)/'
mtf "no glide over the border"           's/ \|\| MSBDCrossStep\(p, c->at, wx, wy, shut\).on == MSBDCrossTV//'
mtf "our glide also on the iPad alone"   's/if \(c->at.on == MSBDCrossTV \|\| c->landing \|\| /if (1 || /'
mtf "a finger does not stop the glide"   's/if \(put\) \{ c->gliding = 0; /if (put) { /; s/^    c->gliding = 0;$//'
mtf "the menu is not looked at"          's/c->plan.shutTV : c->plan.shutPad\)/0 : 0)/'
mtf "the old place counts after a turn"   's/if \(turned \&\& was == MSBDCrossPad\) \{/if (turned \&\& 0) {/'
mtf "places in whole points"             's/at\.x \* 16, 16, 2/floor(at.x) * 16, 16, 2/'
mtf "stays held when the display goes"   's/MSBDCarryToPad \| MSBDCarryLanded : lands/0 : lands/'
mtf "still landing when the display goes" 's/: lands \? MSBDCarryLanded : 0;/: 0;/'
mtf "still landing when the iPad turns"  's/return lands \? MSBDCarryLanded : 0; \}/return 0; }/'
mtf "an end counts however long ago the last one was (1.9.5)" 's/return 1 \+ \(falls > 0 .*$/return (void)lastAt, (void)now, (void)lastCrashed, falls + 1;/'
mtf "a crash long ago is no crash"       's/\(lastCrashed \|\| now/((lastCrashed \&\& 0) || now/'
mtf "ends without a report never count"  's/now - lastAt < MSBD_CARRY_APART\)/(now - lastAt < MSBD_CARRY_APART \&\& 0))/'
cp "$D/PointerCarry.h" "$W/m/"
sed 's/gCarryFellAt - 5, gCarryFellAt + 60/0, now/' "$W/new/watch.inc" > "$W/m/watch.inc"
if cmp -s "$W/new/watch.inc" "$W/m/watch.inc"; then echo "FAIL  copy 'any old report counts' changed nothing"; bad=1
elif ! build "$W/m" > /dev/null; then echo "FAIL  copy 'any old report counts' did not build"; bad=1
elif "$W/m/t" > "$W/m/out"; then echo "FAIL  copy 'any old report counts' passes"; bad=1; else echo "ok    any old report counts: caught"; fi
[ $bad = 0 ] && echo "PASS  test-pointercarry (all)" || echo "FAIL  test-pointercarry (all)"
exit $bad
