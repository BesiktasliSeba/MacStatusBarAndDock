#!/bin/bash
# Mac test of the Stage Manager notes while the windows wait for the Dock's room (test-roomwaitnotes.m; 1.8.4.1 item 8): the code as built, cut out of statusbar/StatusBar.x, then the wiring.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
msbd_m08_sb() {
  awk 'FNR==NR { if (/^\/\/ Intra-module forward declarations$/) {p=1; next} if (p && /^$/) {p=0; b=1; next} if (/^\/\/ ===== end Stage Manager module body =====$/) {b=0; next} if (b && /^\/\/ ==== SECTION: ([A-Za-z0-9_]+\.h) ====$/) {s=1; t=$0; sub(/^\/\/ ==== SECTION: /,"",t); sub(/ ====$/,"",t); body = body "#include \"" t "\"\n"; next} if (b && /^\/\/ ==== END SECTION: /) {s=0; next} if (p) proto = proto $0 "\n"; else if (b && !s) body = body $0 "\n"; next }
       /^#import "MSBDStageManager\.h"/ { print; printf "%s", proto; next }
       /^\/\/ ---- Stage Manager engine helpers \(tail\) ----$/ { printf "%s", body; print; next }
       { print }' <(python3 -I m08view.py "$1") "$1/StatusBar.x" > "$2"
}
mkdir -p "$W/sb-m08"; msbd_m08_sb ../statusbar "$W/sb-m08/StatusBar.x"
{ awk 'index($0, "#include \"BarReveal.h\"") == 1 {exit} index($0, "static void DMAerialLockedNote(UIView *stage) {") == 1 {print "static BOOL DMAerialStageLocked(UIView *stage);"} index($0, "static void DMWindowLayout(NSString *name) {") == 1 {print "static void DMFitFullScreenBackFree(NSString *bundleID);"} {print}' "$W/sb-m08/StatusBar.x"; awk '/^\/\/ ==== SECTION: AerialHeld\.h ====$/{f=1} /^\/\/ ==== the trampolines/{exit} f{print}' ../statusbar/MSBDLegacyEngines.x; awk 'index($0, "#include \"BarReveal.h\"") == 1 {f=1} f{print}' "$W/sb-m08/StatusBar.x"; } > "$W/StatusBar-m09.x"
mkdir -p "$W/m07"; { cat "$W/StatusBar-m09.x"; [ ! -f "../statusbar/MSBDWindowCore.h" ] || awk '/\/\/ \(from StatusBar\.x: /' "../statusbar/MSBDWindowCore.h"; [ ! -f "$W/m07view.x" ] || awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} index($0, "static void DMAerialLockedNote(UIView *stage) {") == 1 {print "static BOOL DMAerialStageLocked(UIView *stage);   // (Aerial\x27s Lock Stage, read by name: with Aerial 5\x27s drag below)"} index($0, "static void DMWindowLayout(NSString *name) {") == 1 {print "static void DMFitFullScreenBackFree(NSString *bundleID);"} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/m07/StatusBar.x"; S="$W/m07/StatusBar.x"
fn() { awk -v s="$2" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$1"; }
{ grep -F 'static NSMutableDictionary<NSString *, id> *gSMRoomWaitLayouts;' $S
  fn $S 'static NSDictionary<NSString *, NSString *> *DMSMRoomWaitMerged(NSDictionary<NSString *, NSString *> *notes) {'
  fn $S 'static void DMSMRoomWaitNote(NSDictionary<NSString *, NSValue *> *frames) {'
  fn $S 'static void DMSMRoomWaitLift(void) {'; } > "$W/roomwait-gen.h"
clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -I"$W" -framework Foundation -framework CoreGraphics -o "$W/t" test-roomwaitnotes.m
fails=0; "$W/t" || fails=1
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
watch() { fn $S 'static void DMSMWatchTurn(void) {'; }
check "a note during the wait is kept apart, and nothing else is noted then" "fn $S 'static void DMSMTurnNote(void) {' | grep -qF 'if (DMDockRoomChangedSinceSave()) { DMSMRoomWaitNote(frames); return; }'"
check "a turn takes those with the notes, and ends the wait only after it has placed the windows" "watch | grep -qF '[DMSMRoomWaitMerged(DMSMTurnLayouts()) copy]' && watch | awk '/DMSMApplyPlacesMarkedIn\(allPlaces/{a=NR} /DMSMRoomWaitLift\(\);/{b=NR} END{exit !(a && b > a)}'"
check "the start's own step takes them too" "fn $S 'static void DMDockRoomAfterStartSMTry(int tries) {' | grep -qF 'DMSMRoomWaitMerged(DMSMTurnLayouts())' && fn $S 'static void DMDockRoomAfterStartSMTry(int tries) {' | grep -qF 'DMSMRoomWaitLift();'"
[ $fails = 0 ] && echo "test-roomwaitnotes: all pass" || { echo "test-roomwaitnotes: FAILED"; exit 1; }
