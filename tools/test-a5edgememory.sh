#!/bin/bash
# test-a5edgememory.sh: a window at a screen side (the Mac shape's 6 pt margin past it) has Aerial 5's remembered frame set to its place, and a
# window Aerial pulled back is put back with its memory (385: the Calculator at x -6 was remembered at x 0, and every switch slid it 6 pt right
# and back -- "the window shakes when I switch to it"). The rule (statusbar/A5EdgeMemory.h) is run on the Mac (test-a5edgememory.m); then the
# site check on DMAerial5Watch; then made-to-fail copies of the rule (each must fail).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
H=../statusbar/A5EdgeMemory.h L=../statusbar/MSBDLegacyEngines.x
rc=0
[ -f "$H" ] || { echo "FAIL  statusbar/A5EdgeMemory.h is missing"; exit 1; }
clang -O2 -Wall -fobjc-arc -framework Foundation -o "$W/t" test-a5edgememory.m 2> "$W/cc.txt" || { cat "$W/cc.txt"; echo "FAIL  the rule did not build"; exit 1; }
"$W/t" || rc=1

echo "-- site check"
fn() { awk -v h="$2" 'index($0, h) == 1 { f = 1; print; next } f { print } f && /^[}]/ { exit }' "$1"; }
watch=$(fn "$L" 'static void DMAerial5Watch(void) {')
printf '%s\n' "$watch" | grep -qF 'if (nudged) { DMEnforceStageFrame(st, @"Aerial'"'"'s pull back onto the screen"); f0 = st.frame; f0.origin.y -= DMAutoHideShiftOf(st); }' &&
  printf '%s\n' "$watch" | grep -qF '&& MSBDA5EdgeKeepsMemory(want, f0, [UIScreen mainScreen].bounds.size, MAX(gA5Insets.left, gA5Insets.right)))' &&
  printf '%s\n' "$watch" | grep -A1 -F 'MSBDA5EdgeKeepsMemory(want, f0,' | grep -qF 'DMAerial5SyncState(st, want);' &&
  printf '%s\n' "$watch" | grep -qF 'if (!st.hidden && CGAffineTransformIsIdentity(st.transform) && !DMStageMinimized(st) && ![objc_getAssociatedObject(st, kStageClosingKey) boolValue]' &&
  grep -qF '#include "A5EdgeMemory.h"' "$L"
if [ $? = 0 ]; then echo "PASS  DMAerial5Watch: a window Aerial pulled back is put back, then a window at its place past a side (shown, still, not closing) has Aerial's memory set to it"
else echo "FAIL  DMAerial5Watch: the put-back / the memory write is not as tested"; rc=1; fi

echo "-- made-to-fail copies of the rule (each must fail)"
k=0
mtf() {   # $1 what, $2 perl expression on the header
  local c="$W/h$((++k)).h"
  perl -0777 -pe "$2" "$H" > "$c"
  cmp -s "$c" "$H" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
  clang -O2 -w -fobjc-arc -framework Foundation -DA5E_HEADER="\"$c\"" -o "$W/m$k" test-a5edgememory.m 2> /dev/null || { echo "FAIL  made-to-fail copy \"$1\" did not build"; rc=1; return; }
  if "$W/m$k" > /dev/null; then echo "FAIL  not caught: $1"; rc=1; else echo "PASS  caught: $1"; fi
}
mtf "never set (as before 385)" 's/return \(left > 0\.01/return 0 \&\& (left > 0.01/'
mtf "set for any distance past a side" 's/ && left <= margin \+ 0\.5//; s/ && right <= margin \+ 0\.5//'
mtf "set while the window is not at its place" 's/\n    if \(fabs\(frame\.origin\.x[^\n]*\n/\n/'
mtf "set for windows inside the screen too" 's/left > 0\.01 && //'
[ $rc = 0 ] && echo "test-a5edgememory: all pass" || echo "test-a5edgememory: FAILED"
exit $rc
