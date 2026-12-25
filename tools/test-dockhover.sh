#!/bin/bash
# Mac test of the Dock's hover (the magnification's pointer, dock/Dock.x dm_hover): the debug line of review 1.8.4 Pass 4's watch item.
cd "$(dirname "$0")" || exit 1
fails=0
D=../dock/Dock.x
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
hov() { awk '/^- \(void\)dm_hover:\(UIHoverGestureRecognizer \*\)gesture \{/,/^}/' "$D"; }
check "a debug line at the hover's Began and at its end: the pointer, the platter's frame and as drawn, UIKit's hit-test there and whether it is in the platter, the Dock presented" \
  "grep -q '^static void DMHoverDebugLine(UIView \*platter, UIGestureRecognizer \*g) {' $D \
   && grep -q '\\[hover\\] %ld t %.3f p %@ frame %@ pres %@ hit %@ inside %d presented %d' $D \
   && hov | grep -q 'if (gesture.state == UIGestureRecognizerStateBegan) DMHoverDebugLine(self, gesture);' \
   && [ \$(hov | grep -c 'DMHoverDebugLine(self, gesture);') = 2 ]"
check "  ... in debug builds only" \
  "awk '/^static void DMHoverDebugLine/{f=1} f&&/^#endif/{print; exit}' $D | grep -q endif && awk 'NR>1 && prev ~ /^#if DEBUG\$/ && /^\/\/ \(debug, review 1.8.4 Pass 4/ {ok=1} {prev=\$0} END{exit !ok}' $D \
   && [ \$(hov | grep -B1 'DMHoverDebugLine(self, gesture);' | grep -c '^#if DEBUG') = 2 ]"
check "  ... a cancelled hover logs who cancelled it, and a Dock settings change logs its steps (debug builds only: nothing in release)" \
  "grep -q 'if (g.state == UIGestureRecognizerStateCancelled) {' $D && grep -q '\\[hover\\] cancelled from:' $D \
   && grep -q '^#define DM_PREFS_STEP(name) DMLog(@\"\\[prefs-step\\] \" name)' $D && grep -q '^#define DM_PREFS_STEP(name) do {} while (0)' $D \
   && [ \$(awk '/^static void DMPrefsChanged\\(/,/^}/' $D | grep -c 'DM_PREFS_STEP(\"') = 6 ]"
# Two displays, a Dock on each (1.9.5.2): the real functions on two stand-ins (test-dockhover2.m); then made-to-fail copies.
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-dockhover.XXXXXX") || exit 1; trap 'rm -rf "${W:?}"' EXIT
two() {   # $1 the source, $2 the program
  awk '/^static const CGFloat k(In|Out|Focus)Tau/{print}' "$1" > "$2.taus"
  awk '/^static void DMDockHoverMovesTo\(/{on=1} on{print} on&&/^}/{exit}' "$1" > "$2.moves"
  awk '/^- \(void\)dm_(hover:\(UIHoverGestureRecognizer \*\)gesture|startLink|stopLink|tick:\(CADisplayLink \*\)link) \{/{on=1} on{print} on&&/^}/{on=0}' "$1" > "$2.hover"
  clang -fobjc-arc -framework Foundation -framework CoreGraphics -Wno-objc-method-access -DTAUS_INC="\"$2.taus\"" -DMOVES_INC="\"$2.moves\"" -DHOVER_INC="\"$2.hover\"" -o "$2" test-dockhover2.m 2> "$2.txt" || { head -8 "$2.txt"; return 3; }
  "$2"
}
two "$D" "$W/new" || fails=1
caught() {
  sed "$2" "$D" > "$W/m.src"; cmp -s "$D" "$W/m.src" && { echo "FAIL  the made-to-fail copy is unchanged: $1"; fails=1; return; }
  local rc=0; two "$W/m.src" "$W/m" > "$W/m.log" || rc=$?
  if [ $rc = 1 ]; then echo "PASS  caught: $1 ($(grep '^FAIL' "$W/m.log" | head -1 | cut -c7-))"; else echo "FAIL  not caught (rc $rc): $1"; fails=1; fi
}
caught "the Dock that was left keeps the wave, as before 1.9.5.2" 's/^            DMDockHoverMovesTo((UIView \*)self);$//'
caught "its clock goes on" 's/^    \[(SBFloatingDockPlatterView \*)was dm_stopLink\];$//'
caught "its end, told late, ends the other one's hover" 's/^            if (gHoverTaken && gHoverTaken != (UIView \*)self) break;.*$//'
[ $fails = 0 ] && echo "test-dockhover: all checks pass" || { echo "test-dockhover: checks FAILED"; exit 1; }
