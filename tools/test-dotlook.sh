#!/bin/bash
# FEATURE: system-utils
# test-dotlook.sh: the Dock's running dots at rest (dock/RunningIndicator.m RILook, 1.9.5.2): the running apps are read at each look, the Dock's windows
# and icons are gone through only on a change, or every 6 s. The functions are cut out and played on a virtual clock; made-to-fail copies must fail.
cd "$(dirname "$0")" || exit 1
R=../dock/RunningIndicator.m
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-dotlook.XXXXXX") || exit 1
trap 'rm -rf "${W:?}"' EXIT
fails=0
play() {   # $1 the source, $2 the program
  awk '/^static void RILook\(void\) \{/,/^}/' "$1" > "$2.inc"
  local rec; rec=$(awk '/^static void RIResyncDock\(void\) \{/,/^}/' "$1" | grep 'gRIDrawnFor = ')
  [ -n "$rec" ] || { echo "FAIL  the pass does not keep what it was placed for"; return 3; }
  sed "s/^    RECORD\$/$(printf '%s' "$rec" | sed 's/[\/&]/\\&/g')/" test-dotlook.m | sed 's|#include "\.\./|#include "'"$PWD"'/../|' > "$2.m"
  clang -fobjc-arc -framework Foundation -I. -include Foundation/Foundation.h -DLOOK_INC="\"$2.inc\"" -o "$2" "$2.m" 2> "$2.txt" || { head -5 "$2.txt"; return 3; }
  "$2"
}
play "$R" "$W/new" || fails=1
caught() {
  sed "$2" "$R" > "$W/m.src"; cmp -s "$R" "$W/m.src" && { echo "FAIL  the made-to-fail copy is unchanged: $1"; fails=1; return; }
  local rc=0; play "$W/m.src" "$W/m" > "$W/m.log" || rc=$?
  if [ $rc = 1 ]; then echo "PASS  caught: $1 ($(grep '^FAIL' "$W/m.log" | head -1 | cut -c7-))"; else echo "FAIL  not caught (rc $rc): $1"; fails=1; fi
}
caught "every look the whole pass" 's/ \&\& now - gRIPlacedAt < 5.5) {/ \&\& 0) {/'
caught "never the whole pass at rest" 's/ \&\& now - gRIPlacedAt < 5.5) {/) {/'
caught "the running apps not compared" 's/^        if (running == gRIDrawnFor || .*$/        { RIPlanNext(); return; }/'
caught "looks skipped within the settle" 's/^    if (MSBDIdleAtRest(now - gRIChangedAt, MSBD_IDLE_SETTLE) \&\& /    if (/'
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
check "the timer calls the look; the events (an app's end, a Dock Style change, the screen, the switch) still place the dots at once" \
  "grep -q 'dispatch_source_set_event_handler(gRITimer, ^{ RILook(); });' $R && grep -q '^void DMRunningIndicatorResyncAll(void) { RIResyncDock(); }' $R && [ \$(grep -c 'RIResyncDock();' $R) -ge 4 ]"
D=../dock/Dock.x
check "the Dock's hover with Magnify Icons off and nothing to ease out makes no frame clock" \
  "awk '/^- \\(void\\)dm_startLink \\{/{getline; print}' $D | grep -qF 'if (gLink || (!gHoverMagOn && gInfluence <= 0.0)) return;'"
[ $fails = 0 ] && echo "test-dotlook: all pass" || echo "test-dotlook: FAILED"
exit $fails
