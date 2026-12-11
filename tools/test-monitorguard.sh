#!/bin/bash
# Mac test of the scene monitor guard's owner cleanup (common/MonitorGuard.h, 1.7.3 item 11): test-monitorguard.m with stand-ins for Zetsu's window
# controller, FrontBoard's scene monitor and a scene's layer manager; the KVO crash itself reproduced (and prevented) in a child process.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
mkdir -p "$W/m07"; { cat ../statusbar/StatusBar.x; awk '/\/\/ \(from StatusBar\.x: /' ../statusbar/MSBDWindowCore.h; awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/m07/StatusBar.x"   # (Wave 2 M07: StatusBar.x + the code moved to MSBDWindowCore.x)
clang -fobjc-arc -Wall -Wno-unused-function -framework Foundation -o "$W/t" test-monitorguard.m
"$W/t"
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
{ awk 'index($0, "#include \"BarReveal.h\"") == 1 {exit} index($0, "static void DMAerialLockedNote(UIView *stage) {") == 1 {print "static BOOL DMAerialStageLocked(UIView *stage);"} index($0, "static void DMWindowLayout(NSString *name) {") == 1 {print "static void DMFitFullScreenBackFree(NSString *bundleID);"} {print}' ../statusbar/StatusBar.x; awk '/^\/\/ ==== SECTION: AerialHeld\.h ====$/{f=1} /^\/\/ ==== the trampolines/{exit} f{print}' ../statusbar/MSBDLegacyEngines.x; awk 'index($0, "#include \"BarReveal.h\"") == 1 {f=1} f{print}' ../statusbar/StatusBar.x; } > "$W/StatusBar-m09.x"
mkdir -p "$W/m07"; { cat "$W/StatusBar-m09.x"; [ ! -f "../statusbar/MSBDWindowCore.h" ] || awk '/\/\/ \(from StatusBar\.x: /' "../statusbar/MSBDWindowCore.h"; [ ! -f "$W/m07view.x" ] || awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} index($0, "static void DMAerialLockedNote(UIView *stage) {") == 1 {print "static BOOL DMAerialStageLocked(UIView *stage);   // (Aerial\x27s Lock Stage, read by name: with Aerial 5\x27s drag below)"} index($0, "static void DMWindowLayout(NSString *name) {") == 1 {print "static void DMFitFullScreenBackFree(NSString *bundleID);"} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/m07/StatusBar.x"; S="$W/m07/StatusBar.x"
check "the guard: the owner's cleanup (its own layer manager and the monitored scene's) runs before FrontBoard's invalidate, both before -dealloc" \
  "awk '/^%hook FBSceneMonitor/{f=1} f&&/removed = MSBDMonitorOwnerCleanup\\(\\(id\\)self, \"_manager\", sceneLayers, kMSBDMonitorOwnerKeyPath, &owner\\);/{a=NR} f&&/performSelector:@selector\\(invalidate\\)\\]/{b=NR} f&&/^    %orig;/{c=NR; print (a&&b&&a<b&&b<c) ? \"ok\" : \"no\"; exit}' $S | grep -q ok"
check "Zetsu: a closed window's launch retry stops (its close marks the controller with the time, -setHost: returns -- unless Zetsu reopens it, 1.7.4 item 18), installed only for a tested build with both methods of the types read" \
  "grep -q 'objc_setAssociatedObject(self, kZetsuCtlClosedKey, @(CACurrentMediaTime()), OBJC_ASSOCIATION_RETAIN_NONATOMIC);' $S && grep -q 'NSNumber \\*closedAt = objc_getAssociatedObject(self, kZetsuCtlClosedKey);' $S && grep -q '    if (closedAt) {' $S && grep -q 'strcmp(ce, \"v20@0:8B16\") || strcmp(he, \"v20@0:8f16\")' $S && grep -q '    if (!DMZetsuInstalled()) return;   // (an untested Zetsu build runs on its own)' $S && grep -q '        DMZetsuStopClosedRetry();' $S"
[ $fails = 0 ] && echo "test-monitorguard: site checks pass" || { echo "test-monitorguard: site checks FAILED"; exit 1; }
