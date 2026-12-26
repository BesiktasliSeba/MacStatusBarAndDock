#!/bin/bash
# Mac test of 1.8.9.8 task 163 (KT 8 Dec): after a respring the restored windows appear at once, where they were -- no flying in one after another,
# no other shape first. The reveal rules in plain C (common/RestoreReveal.h, test-winrestore.c) and the wiring: the restore (statusbar/MSBDWindowCore.x)
# plans each window's frame before its launch, the engines (statusbar/MSBDLegacyEngines.x) put a restored window there from its first frame and keep
# it invisible, the restore asks for the next app as soon as a window is there and shows them all together; Stage Manager's desktop comes back
# earlier and without SpringBoard's zoom (statusbar/MSBDStageManager.x).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m08view.py ../statusbar > "$W/m08view.x" || { echo "FAIL  tools/m08view.py: the Stage Manager module as one text"; exit 1; }
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
fails=0
clang -std=c11 -O1 -Wall -Werror -o "$W/twr" test-winrestore.c && "$W/twr" || fails=1
C="$W/m07view.x"; L=../statusbar/MSBDLegacyEngines.x; S="$W/m08view.x"; I=../statusbar/MSBDCoreInit.x
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
fn() { awk -v h="$2" '!p && index($0, h) == 1 && /\{ *(\/\/.*)?$/ {p=1} p {print} p && /^}/ {exit}' "$1"; }
check "the restore no longer waits for each app's scene before asking for the next (the stagger is gone)" \
  "! grep -q 'DMRestoreAfterScene' $C && fn $C 'static void DMRestoreStep(' | grep -q 'DMRestoreStep(wins, i + 1, state, 0);   // (the next app at once)'"
check "each window's frame is planned before its launch, its window looked for every 0.1 s" \
  "fn $C 'static void DMRestoreStep(' | grep -q 'gRestorePlan\[bundle\] = \[NSValue valueWithCGRect:f\];' && fn $C 'static void DMRestoreStep(' | grep -q 'waited < 120' \
   && fn $C 'static void DMRestoreStep(' | grep -q '(int64_t)(0.1 \* NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMRestoreStep(wins, i, state, waited + 1); });'"
check "a shown window is veiled and placed at once (no 0.36 s move), its stage remembered for the reveal" \
  "fn $C 'static void DMRestoreStep(' | grep -q '    DMRestoreVeil(stage, bundle);' && fn $C 'static void DMRestoreStep(' | grep -q 'gMoveKeepsOrder = YES; gMoveInstant = YES;' \
   && fn $C 'static void DMRestoreStep(' | grep -q 'setObject:\[NSValue valueWithCGRect:drawnWanted\] forKey:stage\]'"
check "a minimized window is still put away 0.9 s after it appeared, kept invisible, and the reveal waits for it" \
  "fn $C 'static void DMRestoreStep(' | grep -q 'gRestorePending++;' && fn $C 'static void DMRestoreStep(' | grep -q '            gRestorePending--;' \
   && fn $C 'static void DMRestoreStep(' | grep -q '(int64_t)(0.9 \* NSEC_PER_SEC)' && fn $C 'static void DMRestoreStep(' | grep -q 'DMMinimizeWindow(stage); else DMMinimizeStage(stage);'"
check "after the last app: the reveal by the rules (RestoreReveal.h), then DMFinishRestore (order, tiles) at once, and 0.1 s later (the order on screen) every ready window shown in one transaction" \
  "fn $C 'static void DMRestoreStep(' | grep -q 'if (i >= wins.count) { DMRestoreRevealWhenReady(state, 0); return; }' \
   && fn $C 'static void DMRestoreRevealWhenReady(' | grep -q 'MSBDRestoreRevealNow(' \
   && fn $C 'static void DMRestoreReveal(' | grep -q '    DMFinishRestore(state);' && fn $C 'static void DMRestoreReveal(' | grep -q 'gMoveKeepsOrder = YES; gMoveInstant = YES;' \
   && fn $C 'static void DMRestoreReveal(' | grep -q 'dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 \* NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMRestoreShowTogether(waitedOut); });' \
   && fn $C 'static void DMRestoreShowTogether(' | grep -q '\[CATransaction setDisableActions:YES\];' && fn $C 'static void DMRestoreUnveilWhenDrawn(' | grep -q 'MSBDRestoreShowAlone('"
check "the veil holds before every commit (after the other pre-commit passes, before Core Animation's 2000000) and ends with the last veiled window" \
  "fn $C 'static void DMRestoreVeilObserve(' | grep -q 'kCFRunLoopBeforeWaiting | kCFRunLoopExit, true, 1999900,' && fn $C 'static void DMRestoreVeilHold(' | grep -q 'if (!veiled.count) { DMRestoreVeilObserve(NO); return; }'"
check "never veiled: the user's own window, a minimized one, the kill switch, after the restore" \
  "fn $C 'MSBD_INTERNAL void DMRestoreVeil(' | grep -q '!gRestoringWindows || !bundleID.length || !gRestorePlan\[bundleID\] || DMTestFlag(\"/tmp/msb-restore-noveil\")' \
   && fn $C 'MSBD_INTERNAL void DMRestoreVeil(' | grep -q 'if (\[gOpenedBeforeRestore containsObject:bundleID\] || DMRestoreWantsHidden(bundleID)) return;'"
check "a window the user taps while it is brought back is shown at once; the 120 s give-up shows every veiled window" \
  "fn $C 'void DMNoteOpenedBeforeRestore(' | grep -qx '    MSBDRestoreShow(bundleID);' && fn $C 'MSBD_INTERNAL void MSBDRestoreShow(NSString \*bundleID) {' | grep -q 'DMRestoreUnveil(v);' && grep -q 'DMLog(@\"\[restore\] gave up after 120 s\"); DMRestoreUnveilAll(@\"the restore gave up\");' $C"
check "the restore starts from 3.5 s once the engine's hooks and SpringBoard's Dock are in, at 9 s at the latest" \
  "grep -q 'dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.5 \* NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMRestoreWindows(0); });' $I \
   && fn $C 'static void DMRestoreWindows(' | grep -q 'if (DMProcessAge() < 9.0 && !DMRestoreStartReady()) {' \
   && fn $C 'static BOOL DMRestoreStartReady(' | grep -q 'DMEngineHooksIn()' && fn $C 'static BOOL DMRestoreStartReady(' | grep -q 'SBFloatingDockWindow' \
   && fn $L 'MSBD_INTERNAL BOOL DMEngineHooksIn(' | grep -q 'case DMEngineZetsu: return gZetsuHooked;'"
check "instant moves: the same move without its animation on every engine (Zetsu, MilkyWay4, Aerial)" \
  "fn $C 'static void DMAerialMoveStageV(' | grep -q 'DMZetsuMove((UIWindow \*)stage, target, !gMoveInstant, done)' && fn $C 'static void DMAerialMoveStageV(' | grep -q '    if (gMoveInstant) {' \
   && fn $C 'static void DMAerialMoveStageV(' | grep -q '\[UIView performWithoutAnimation:^{'"
check "Zetsu: a restored window is placed at its saved frame and veiled when Zetsu makes it (not at Zetsu's default size first)" \
  "fn $L 'static void DMZetsuAdopt(' | grep -q 'if (gRestoringWindowsFlag() && DMRestorePlannedFrame(bundleID, &planned)) {' && fn $L 'static void DMZetsuAdopt(' | grep -q '        DMZetsuMove(w, planned, NO, nil);' \
   && fn $L 'static void DMZetsuAdopt(' | grep -q '        DMRestoreVeil(w, bundleID);'"
check "Aerial 5: a restored stage is veiled before its own fade-in could start (DMA5HideUntilShown skips a window at 0)" \
  "fn $L 'static void DMAerial5AdoptNewStage(' | grep -B1 -A1 '        DMRestoreVeil(stage, bundle);' | grep -q 'DMA5HideUntilShown(stage)' && fn $L 'static void DMA5HideUntilShown(' | grep -q 'stage.alpha < 0.01'"
check "MilkyWay4: a restored window is veiled in its init and opens at its saved place (DMEnlargeNewWindow takes the plan as a place asked for)" \
  "grep -q 'gRestoringWindowsFlag() && DMRestorePlannedFrame(b, NULL)) DMRestoreVeil(created, b); }' $L && fn $L 'static BOOL DMEnlargeNewWindow(' | grep -q 'DMRestorePlannedFrame(pb, &planned)' \
   && fn $L 'static BOOL DMEnlargeNewWindow(' | grep -q 'CGRect big = pending ? pendingFrame'"
check "ready = its app has drawn (FrontBoard content state 2), Aerial 5's picture in, MilkyWay4's cover gone; away or minimized waits for nothing" \
  "fn $L 'MSBD_INTERNAL BOOL DMRestoreWindowReady(' | grep -q 'if (DMA5SceneContent(bundle) != 2) return NO;' && fn $L 'MSBD_INTERNAL BOOL DMRestoreWindowReady(' | grep -q 'DMA5HasSceneHostView(stage)' \
   && fn $L 'MSBD_INTERNAL BOOL DMRestoreWindowReady(' | grep -q 'kMWVeilViewKey' && fn $L 'MSBD_INTERNAL BOOL DMRestoreWindowReady(' | grep -q 'kMSWAwayKey'"
check "MilkyWay4: ready also needs the app's layer host at the window's size and origin (no host yet = not ready), at most 1.5 s from the first look" \
  "fn $L 'MSBD_INTERNAL BOOL DMRestoreWindowReady(' | grep -q 'BOOL atSize = DMMilkyWayContentAtSize(stage, &geo);' && fn $L 'MSBD_INTERNAL BOOL DMRestoreWindowReady(' | grep -q 'if (!atSize && now - since.doubleValue < 1.5) return NO;' \
   && fn $L 'static BOOL DMMilkyWayContentAtSize(' | grep -q 'BOOL ok = hosts.count > 0;' && fn $L 'static BOOL DMMilkyWayContentAtSize(' | grep -q 'CGRect r = \[h convertRect:h.bounds toView:content\];'"
check "Stage Manager: the desktop comes back from 1 s once SpringBoard is at Home with its stages read (6 s before), without SpringBoard's animation from iPadOS 17 (16 keeps it)" \
  "fn $S 'static void DMSMRestoreDesktopTick(' | grep -q '    if (age < 1.0) return;' && fn $S 'static void DMSMRestoreDesktopTick(' | grep -q 'if (!DMSMRecentStages().count || !DMSMHomeStateOf(DMSMHomeCurrentState(), &env0, &shown0) || env0 != 1) return; }' \
   && [ \"\$(fn $S 'static void DMSMRestoreDesktopTick(' | grep -c 'gSMRequestQuiet = YES;')\" = 2 ] && [ \"\$(fn $S 'static void DMSMRestoreDesktopTick(' | grep -c 'gSMRequestQuiet = NO;')\" = 2 ] \
   && grep -q 'if (wrote && gSMRequestQuiet) DMSMCtxQuiet(ctx);' $S && fn $S 'static void DMSMCtxQuiet(' | grep -q 'DMSMSigOK(ctx, s, DMSMSigVoidBool(), \"setAnimationDisabled:\")' \
   && fn $S 'static void DMSMCtxQuiet(' | grep -q 'operatingSystemVersion.majorVersion < 17) return;'"
check "Stage Manager: the desktop's return is looked at every 0.2 s from the Home Screen's install (at most 12 s), not only from the window watcher's start 8 s after ours" \
  "fn $S 'static void DMSMHomeInstall(' | grep -q 'dispatch_get_main_queue(), ^{ DMSMRestoreEarlyTick(0); });' && fn $S 'static void DMSMRestoreEarlyTick(' | grep -q 'if (gSMRestoreDone || n > 60) return;' \
   && fn $S 'static void DMSMRestoreEarlyTick(' | grep -q 'if (gSMCheckOK) DMSMRestoreDesktopTick();' && grep -q '(int64_t)(8 \* NSEC_PER_SEC)), dispatch_get_main_queue(), ^{' $I"
exit $fails
