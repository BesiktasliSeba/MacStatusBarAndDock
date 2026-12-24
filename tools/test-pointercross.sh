#!/bin/bash
# test-pointercross.sh: the pointer's way between the iPad and an external display on iPadOS 15 (common/PointerCross.h; 1.9.4, 459). The new rule must pass every row;
# 1.9.2's own rules, cut out of statusbar/Ext15Desktop.m (PC_E: that file as it was), must fail every row about the crossing; and copies of the new rule with
# one thing broken must fail. PC_H: another copy of the rule.
cd "$(dirname "$0")" || exit 1
E=${PC_E:-../statusbar/Ext15Desktop.m}; H=${PC_H:-../common/PointerCross.h}
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
fn() { awk -v s="$1" '!f && index($0, s) == 1 { f = 1 } f { print; t = $0; o = gsub(/\{/, "", t); t = $0; c = gsub(/\}/, "", t); d += o - c; if (d <= 0) exit }' "$E"; }
mkdir -p "$W/new"; cp "$H" "$W/new/PointerCross.h"
for f in 'static double gEdgePush = 40, gEdgeWindow = 0.3;' 'typedef struct { double level, last, hardSince; } XEdgePush;' 'static XEdgePush XEdgePushStep(' \
         'static BOOL XEdgePushExits(' 'static XEdgePush gTVPush; static double gEdgeGap = 0.1;' 'static double gEdgeDwell = 0.3;'; do
  fn "$f" > "$W/one"; [ -s "$W/one" ] || { echo "FAIL  not found in $E: $f"; exit 1; }
  cat "$W/one" >> "$W/today.inc"
done
build() { clang -fobjc-arc -O1 -Wall -Wextra -Wno-unused-function -Wno-unused-variable -I"$1" -I"$W" -framework Foundation -framework CoreGraphics -o "$1/t" test-pointercross.m 2> "$1/cc" || { cat "$1/cc"; return 1; }; [ ! -s "$1/cc" ] || { cat "$1/cc"; return 1; }; }
bad=0
build "$W/new" || { echo "FAIL  the rule did not build without warnings"; exit 1; }
"$W/new/t" new || { echo "FAIL  the new rule"; bad=1; }
echo "-- today's rules on the same paths (each must fail)"
"$W/new/t" today > "$W/today.txt"; cat "$W/today.txt"
grep -q '^PASS' "$W/today.txt" && { echo "FAIL  a row about the crossing passes on today's rules: it proves nothing"; bad=1; }
echo "-- made-to-fail copies (each must fail)"
mtf() {   # name, sed expression
  mkdir -p "$W/m"; sed -E "$2" "$H" > "$W/m/PointerCross.h"
  cmp -s "$H" "$W/m/PointerCross.h" && { echo "FAIL  copy '$1' changed nothing"; bad=1; return; }
  build "$W/m" > /dev/null || { echo "FAIL  copy '$1' did not build"; bad=1; return; }
  "$W/m/t" new > "$W/m/out"; local n=$?
  if [ "$n" -gt 0 ]; then echo "ok    $1: $n row(s) fail"; else echo "FAIL  copy '$1' passes"; bad=1; fi
}
mtf "a stored side not looked at"               's/stored >= MSBDCrossAbove \&\& stored <= MSBDCrossRight \? \(int\)stored : MSBDCrossAbove/(int)stored/'
mtf "enters 30 pt inside the TV"            's/MSBDCrossPoint over = \{ 1 - at.on, tx, ty \};/MSBDCrossPoint over = { 1 - at.on, tx, 1 - at.on == MSBDCrossTV ? ty - 30 : ty };/'
mtf "same fraction of the width"            's/MSBDCrossPoint over = \{ 1 - at.on, tx, ty \};/MSBDCrossPoint over = { 1 - at.on, x \/ w * MSBDCrossW(p, 1 - at.on), ty };/'
mtf "the TV always above"                   's/bool level = p->side == MSBDCrossAbove \|\| p->side == MSBDCrossBelow;/bool level = true;/'
mtf "round corners at the shared edge"      's/&& !open\)/)/'
mtf "no round corners at all"               's/if \(r > 0\) \{/if (r < 0) {/'
mtf "an open menu does not shut the way"    's/if \(closed \|\| here <= 0\)/if ((closed \&\& 0) || here <= 0)/'
mtf "the slack is lost"                     's/\{ stay.x = x; stay.y = y; return stay; \}/return stay;/'
mtf "the slack gives back"                  's/^    if \(\(y < 0 \&\& dy > 0\).*$//'
mtf "does not count where iPadOS stops it"  's/if \(ex \|\| ey \|\| corner\) return n;//'
mtf "another glide"                         's/0\.991966/0.995/'
mtf "turning moves the pointer"             's/(MSBDCrossReplan\(.*\{ )return/\1at.x \/= 2; return/'
# (Settings says what is true on an iPad where only the old way over works too: PC_TREE = another tree)
P="${PC_TREE:-..}/statusbar/macstatusbarprefs/MSBRootListController.m"
grep "Arrangement is where the display stands" "$P" | grep -q "If the pointer doesn't go over at that edge, hold it against the iPad's top edge for a moment: the display is above the iPad then, whichever you choose\." \
  && echo "PASS  Settings: the Arrangement text also says the way that works without the new one" || { echo "FAIL  Settings: the Arrangement text promises the chosen edge on every iPad"; bad=1; }
# (the desktop goes away with the pointer on it: the pointer comes to the iPad under the menu bar, both ways over; at a crossing it stays at the edge)
L=$(fn 'static void XLeaveTV(double xFraction) {'); n=0
grep -qF 'if (gOnTV) { gLeaveUnderBar = YES; XLeaveTV(0.5); gLeaveUnderBar = NO; }' <<< "$(fn 'static void XWindowOff(')" && n=$((n + 1))
under=$(sed -nE 's/^    CGFloat under = gLeaveUnderBar \? ([0-9]+) : ([0-9]+);.*/\1 \2/p' <<< "$L"); [ "${under% *}" -gt 37 ] 2> /dev/null && [ "${under#* }" -lt 24 ] && n=$((n + 1))
grep -qF 'XCarryAsk(0, MIN(1, xFraction) * s.width, under);' <<< "$L" && n=$((n + 1))
grep -qF 'XWarpGlobal(XInterfaceToGlobal(CGPointMake(MAX(0, MIN(1, xFraction)) * b.size.width, under)));' <<< "$L" && n=$((n + 1))
[ $n = 4 ] && echo "PASS  Extend off: the pointer comes to the iPad under the menu bar, not on it" || { echo "FAIL  Extend off: the pointer comes to the iPad on the menu bar ($n of 4)"; bad=1; }
[ $bad = 0 ] && echo "PASS  test-pointercross" || echo "FAIL  test-pointercross"
exit $bad
