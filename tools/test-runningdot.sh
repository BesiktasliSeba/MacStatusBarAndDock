#!/bin/bash
# Mac test of the Dock's running dot (KT, 1.7.8.1: "the calendar keeps launching in background and i see an open app indicator underneath"): a
# running app has the dot once its process has been on screen, or while the user has a window of it away (dock/RunningDotRule.h,
# test-runningdot.c) -- not when iPadOS started it in the background (prewarm, calaccessd's background launch). Then the wiring as built:
# SpringBoard's process state read only in its known shape, the rule applied to every running app, and what the dot had before kept.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
fails=0
clang -O2 -Wall -Wno-unused-function -o "$W/trd" test-runningdot.c && "$W/trd" || fails=1
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
mkdir -p "$W/m07"; { cat ../statusbar/StatusBar.x; awk '/\/\/ \(from StatusBar\.x: /' ../statusbar/MSBDWindowCore.h; awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/m07/StatusBar.x"; R=../dock/RunningIndicator.m; S="$W/m07/StatusBar.x"; L=../dock/RunningDotRule.h   # (Wave 2 M07: StatusBar.x + the code moved to MSBDWindowCore.x)
fnr() { awk -v s="$1" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$R"; }
fns() { awk -v s="$1" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$S"; }
check "the rule is the header's (the Mac test runs the same code)" \
  "grep -q '^#include \"RunningDotRule.h\"' $R && grep -q '^static inline int MSBDDotSeenPid(int running, int pid, int onScreenNow, int seenPid) {' $L \
   && grep -q '^static inline int MSBDDotShown(int running, int stateKnown, int pid, int seenPid, int windowAway) {' $L"
check "SpringBoard's process state is read only in its known shape: -processState @16@0:8, -pid i16@0:8, -isForeground B16@0:8 (else every running app has the dot)" \
  "fnr 'static BOOL RIProcessState(id app, int *pid, int *foreground) {' | grep -q 'appOK = RIShape(ac, stateSel, \"@16@0:8\");' \
   && fnr 'static BOOL RIProcessState(id app, int *pid, int *foreground) {' | grep -q 'stateOK = RIShape(sc, pidSel, \"i16@0:8\") && RIShape(sc, fgSel, \"B16@0:8\");' \
   && fnr 'static BOOL RIProcessState(id app, int *pid, int *foreground) {' | grep -q 'if (!st) return NO;' \
   && fnr 'static BOOL RIShape(Class c, SEL s, const char \*enc) {' | grep -q 'return e && !strcmp(e, enc);'"
check "every running app goes through the rule: the seen pid remembered or forgotten, the dot only when the rule says so" \
  "fnr 'static NSSet<NSString *> *RIRunningBundleIDs(void) {' | grep -q 'int seen = known ? MSBDDotSeenPid(1, pid, foreground, \[gRISeenPid\[bid\] intValue\]) : 0;' \
   && fnr 'static NSSet<NSString *> *RIRunningBundleIDs(void) {' | grep -q 'if (seen) gRISeenPid\[bid\] = @(seen); else \[gRISeenPid removeObjectForKey:bid\];' \
   && fnr 'static NSSet<NSString *> *RIRunningBundleIDs(void) {' | grep -q 'if (MSBDDotShown(1, known, pid, seen, \[away containsObject:bid\])) \[ids addObject:bid\];' \
   && ! fnr 'static NSSet<NSString *> *RIRunningBundleIDs(void) {' | grep -q 'if (bid.length) \[ids addObject:bid\];'"
check "  ... an app no longer running is forgotten (a later process of it starts unseen)" \
  "fnr 'static NSSet<NSString *> *RIRunningBundleIDs(void) {' | grep -q 'for (NSString \*b in gRISeenPid.allKeys) if (!\[live containsObject:b\]) \[gRISeenPid removeObjectForKey:b\];'"
check "kept as before: windows on screen (the Stage Manager restore set) and our own apps (Activity Monitor), running or not" \
  "fnr 'static NSSet<NSString *> *RIRunningBundleIDs(void) {' | grep -q 'dlsym(RTLD_DEFAULT, \"MSBDAppsWithWindows\")' \
   && fnr 'static NSSet<NSString *> *RIRunningBundleIDs(void) {' | grep -q 'if (shown.count) \[ids unionSet:shown\];' \
   && fnr 'static NSSet<NSString *> *RIRunningBundleIDs(void) {' | grep -q 'dlsym(RTLD_DEFAULT, \"MSBDOwnAppsRunning\")' \
   && fnr 'static NSSet<NSString *> *RIRunningBundleIDs(void) {' | grep -q 'if (own.count) \[ids unionSet:own\];'"
check "the windows away come from MacStatusBar (another desktop's records and full-screen app, the Stage Manager engine's minimized set, the other engines' minimized or hidden windows)" \
  "fnr 'static NSSet<NSString *> *RIRunningBundleIDs(void) {' | grep -q 'withWindowsAway = (NSSet \*(\*)(void))dlsym(RTLD_DEFAULT, \"MSBDAppsWithWindowsAway\");' \
   && fns '__attribute__((visibility(\"default\"))) NSSet<NSString *> *MSBDAppsWithWindowsAway(void) {' | grep -q 'if (b.length && gMSWWinDesk\[k\].integerValue != cur && MSWRecordIsWindowHere(k, appsOnly)) \[out addObject:b\];' \
   && fns '__attribute__((visibility(\"default\"))) NSSet<NSString *> *MSBDAppsWithWindowsAway(void) {' | grep -q 'd.integerValue != cur) \[out addObject:b\];' \
   && fns '__attribute__((visibility(\"default\"))) NSSet<NSString *> *MSBDAppsWithWindowsAway(void) {' | grep -q 'if (DMSMEngine()) for (NSString \*k in DMSMMinimizedSet())' \
   && fns '__attribute__((visibility(\"default\"))) NSSet<NSString *> *MSBDAppsWithWindowsAway(void) {' | grep -q 'if (DMMSWMulti()) {' \
   && fns '__attribute__((visibility(\"default\"))) NSSet<NSString *> *MSBDAppsWithWindowsAway(void) {' | grep -q 'else for (UIView \*st in DMAerialStagesAll()) { if (!(DMStageMinimized(st) || st.hidden)) continue;'"
Q=../statusbar/MSBDForceQuit.x
fnq() { awk -v s="$1" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$Q"; }
check "264: the apps our quit is ending lose their dot (MacStatusBar's MSBDAppsBeingQuit, the rule above), after every other source of the dot" \
  "fnr 'static NSSet<NSString *> *RIRunningBundleIDs(void) {' | grep -q 'beingQuit = (NSSet \*(\*)(void))dlsym(RTLD_DEFAULT, \"MSBDAppsBeingQuit\");' \
   && fnr 'static NSSet<NSString *> *RIRunningBundleIDs(void) {' | awk '/if \(own.count\) \[ids unionSet:own\];/{o=NR} /if \(quitting.count\) \[ids minusSet:quitting\];/{q=NR} END{exit !(o && q > o)}' \
   && grep -q '^#include \"../dock/RunningDotRule.h\"' $Q \
   && fnq '__attribute__((visibility(\"default\"))) NSSet<NSString *> *MSBDAppsBeingQuit(void) {' | grep -q 'if (MSBDQuitHidesDot(1, now - at.doubleValue, gQuitInstancePid\[b\].intValue, DMAppPid(b))) \[out addObject:b\];' \
   && grep -q '^MSBD_EXPORT NSSet<NSString \*> \*MSBDAppsBeingQuit(void);' ../common/CrossPartAPI.h"
check "  ... the Dock reads the dots again at the click and at every app's exit, not at its next 0.75 s poll (MSBDDockDotsRefresh)" \
  "grep -q '^__attribute__((visibility(\"default\"))) void MSBDDockDotsRefresh(void) {' $R \
   && fnr '__attribute__((visibility(\"default\"))) void MSBDDockDotsRefresh(void) {' | grep -q 'if (RIWanted()) RIResyncDock();' \
   && grep -q '^MSBD_EXPORT void MSBDDockDotsRefresh(void);' ../common/CrossPartAPI.h \
   && fnq 'MSBD_WINDOW_CORE_SHARED void DMForceQuitBundle(NSString *bundleID) {' | awk '/gAppQuitAt\[bundleID\] = @\(CACurrentMediaTime\(\)\);/{a=NR} /DMDockDotsRefresh\(\);/{r=NR} END{exit !(a && r == a + 1)}' \
   && awk '/^- \(void\)_didExitWithContext:\(id\)context \{$/{f=1} f{print} f && /^}/{exit}' $Q | grep -q 'dispatch_async(dispatch_get_main_queue(), ^{ DMDockDotsRefresh(); });'"
check "264: the 15/16 dot goes by the rule above, with the platter (or the first view that clips) as its limit; a side Dock and a clipping icon view keep their own bottom" \
  "fnr 'static void RIUpdate(UIView *iconView, NSSet<NSString *> *running) {' | grep -q 'y = MSBDDotTop1516(bottom, h, d, limit, before17);' \
   && fnr 'static void RIUpdate(UIView *iconView, NSSet<NSString *> *running) {' | grep -q 'if (!MSBDDockSideIconTurnSide(iconView) && !iconView.clipsToBounds) limit = RIDotRoomBottom(iconView, bottom);' \
   && fnr 'static void RIUpdate(UIView *iconView, NSSet<NSString *> *running) {' | grep -q 'CGFloat limit = RIDotRoomBottom(iconView, bottom);' \
   && fnr 'static CGFloat RIDotRoomBottom(UIView *iconView, CGFloat bottom) {' | grep -q 'if (!v.clipsToBounds && \[NSStringFromClass(\[v class\]) rangeOfString:@\"Platter\"\].location == NSNotFound) continue;' \
   && grep -q '^static inline double MSBDDotTop1516(double pictureBottom, double pictureH, double d, double limit, int before17) {' $L"
[ $fails = 0 ] && echo "test-runningdot: site checks pass" || { echo "test-runningdot: site checks FAILED"; exit 1; }
