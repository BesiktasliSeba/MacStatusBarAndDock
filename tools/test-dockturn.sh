#!/bin/bash
# Mac test: an app opening or closing leaves the Dock where it is unless the screen turns (264b, KT 14 Dec, M2 iPadOS 16.6;
# statusbar/DockTurnRule.h, test-dockturn.c), then the site: MSBDWindowCore.x's EngineDockTurn group asks the rule with the layouts' and the
# screen's orientations, makes only the transaction's own Dock-away assertion without the Dock, and is installed at SpringBoard's start
# (MSBDCoreInit.x) with its kill switch, after checking both methods' signatures. 264c (review 268): Stage Manager engine only (B3), not into a
# full-screen layout (B2), never an assertion with a completion (B1).
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
clang -O2 -Wall -Wno-unused-function -o "$W/tdt" test-dockturn.c
"$W/tdt"
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
C=../statusbar/MSBDWindowCore.x
grp() { awk '/^%group EngineDockTurn$/{f=1} f{print} f && /^%end$/ && ++n==3 {exit}' "$C"; }
check "the group asks the rule (the Mac test runs the same code)" \
  "grep -q '^#include \"DockTurnRule.h\"' $C && grp | grep -q 'if (!MSBDDockTurnLeavesDock(DMSMEngine() ? 1 : 0, from, to, active, toFull)) {' \
   && grp | grep -q 'if (!within || !MSBDDockTurnIsTransitionAway(1, progress, ours, completion != nil)) {' \
   && grp | grep -q 'int ours = \[reason isKindOfClass:\[NSString class\]\] && within && \[reason isEqualToString:within\];'"
check "  ... only with the Stage Manager engine on (264c B3: the measured case), else SpringBoard's transition untouched (MilkyWay4, Zetsu, Aerial, none)" \
  "grp | grep -q 'if (!DMSMEngine() || DMTestFlag(\"/tmp/msb-dockturn-off\")) {   // (264c B3' \
   && grp | grep -A6 'if (!DMSMEngine() || DMTestFlag(\"/tmp/msb-dockturn-off\")) {' | grep -v '^#' | grep -v 'DMDockTurnTimeTransaction' | sed -n 2,3p | tr -d ' \\n' | grep -qx '%orig;return;' \
   && ! grp | grep -q 'DMActiveEngine()'"
check "  ... a full-screen window in the new layout's stage keeps SpringBoard's Dock-away (264c B2)" \
  "grp | grep -q 'id stage = DMDockTurnGet(toState, @\"appLayout\");' \
   && grp | grep -q 'if (stage && DMSMIsStage(stage)) { NSDictionary \*map = DMSMStageItemsMap(stage); for (id it in map) if (DMSMAttrsFullScreen(map\[it\])) toFull = 1; }'"
check "  ... an assertion handed a completion is SpringBoard's own (264c B1: never a completion on an assertion without the Dock)" \
  "grp | grep -q 'completion != nil' && grp | grep -q 'its Dock assertion has a completion: SpringBoard'"
check "  ... the layouts' orientations from the transition's context (transitionContext: layoutState, previousLayoutState), the screen's from SpringBoard" \
  "grp | grep -q 'id context = DMDockTurnGet(transition, @\"transitionContext\");' \
   && grp | grep -q 'id toState = DMDockTurnGet(context, @\"layoutState\");' && grp | grep -q 'to = DMDockTurnOrientationOf(toState);' \
   && grp | grep -q 'from = DMDockTurnOrientationOf(DMDockTurnGet(context, @\"previousLayoutState\"));' \
   && grp | grep -q 'NSSelectorFromString(@\"activeInterfaceOrientation\")'"
check "  ... the reason is set only around SpringBoard's own transition code and given back after (nested transitions)" \
  "grp | grep -q 'NSString \*outer = gDockTurnReason;' && grp | grep -q 'gDockTurnReason = NSStringFromClass(object_getClass(self));' && grp | grep -q 'gDockTurnReason = outer;'"
check "the transaction's own Dock-away assertion is made without the Dock (nil controller: added to none, removed from none)" \
  "grp | grep -q 'return %orig(nil, progress, animated, gesture, level, reason, completion);'"
check "  ... read on the main thread only (SpringBoard's transitions); anything else made then is SpringBoard's" \
  "grp | grep -q 'NSString \*within = pthread_main_np() ? gDockTurnReason : nil;' && grp | grep -q 'return %orig;'"
check "  ... the release build carries it (feature marker)" \
  "grp | grep -q 'DM_FEATURE_MARK(\"dock-stays-through-unturned-transition\");'"
check "the group goes in at SpringBoard's start, after both methods' signatures are checked (kill switch /tmp/msb-nodockturn)" \
  "grep -q 'if (!DMTestFlag(\"/tmp/msb-nodockturn\") && !DMCtorSkip(\"dockturn\")) MSBDWin_EngineDockTurnInit();' ../statusbar/MSBDCoreInit.x \
   && grep -q '^MSBD_INTERNAL void MSBDWin_EngineDockTurnInit(void) {' $C \
   && grep -q 'transactionWillBeginLayoutTransition:\")) : NULL;' $C \
   && grep -q 'initWithFloatingDockController:visibleProgress:animated:gesturePossible:atLevel:reason:withCompletion:\")) : NULL;' $C \
   && grep -q '@encode(id), @encode(id), @encode(double), @encode(BOOL), @encode(BOOL), @encode(unsigned long long), @encode(id), @encode(id), NULL)\];' $C \
   && grep -q '    %init(EngineDockTurn);' $C"
check "the start-up call is declared for MSBDCoreInit.x (MSBDCoreInitCore.h, MSBDWindowCore.h)" \
  "grep -q '^MSBD_INTERNAL void MSBDWin_EngineDockTurnInit(void);' ../statusbar/MSBDCoreInitCore.h && grep -q '^MSBD_INTERNAL void MSBDWin_EngineDockTurnInit(void);' ../statusbar/MSBDWindowCore.h"
[ $fails -eq 0 ] && echo "PASS  test-dockturn.sh" || { echo "FAIL  test-dockturn.sh"; exit 1; }
