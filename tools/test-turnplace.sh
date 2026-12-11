#!/bin/bash
# Mac test of one turn rule on every engine, Fit to Window's spread and the saved windows across engines (statusbar/TurnPlace.h, test-turnplace.c;
# 1.7.4 items 4, 5, 7, 11, 14), then the sites in the code as built: each engine's turn, Fit's switch-off, the save and the restore, and the Stage
# Manager engine's minimized windows and title-bar drop (items 1, 13).
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m08view.py ../statusbar > "$W/m08view.x" || { echo "FAIL  tools/m08view.py: the Stage Manager module as one text"; exit 1; }
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
clang -O2 -Wall -Wno-unused-function -framework CoreGraphics -o "$W/ttp" test-turnplace.c
"$W/ttp"
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
msbd_m08_sb() {
  awk 'FNR==NR { if (/^\/\/ Intra-module forward declarations$/) {p=1; next} if (p && /^$/) {p=0; b=1; next} if (/^\/\/ ===== end Stage Manager module body =====$/) {b=0; next} if (b && /^\/\/ ==== SECTION: ([A-Za-z0-9_]+\.h) ====$/) {s=1; t=$0; sub(/^\/\/ ==== SECTION: /,"",t); sub(/ ====$/,"",t); body = body "#include \"" t "\"\n"; next} if (b && /^\/\/ ==== END SECTION: /) {s=0; next} if (p) proto = proto $0 "\n"; else if (b && !s) body = body $0 "\n"; next }
       /^#import "MSBDStageManager\.h"/ { print; printf "%s", proto; next }
       /^\/\/ ---- Stage Manager engine helpers \(tail\) ----$/ { printf "%s", body; print; next }
       { print }' <(python3 -I m08view.py "$1") "$1/StatusBar.x" > "$2"
}
mkdir -p "$W/sb-m08"; msbd_m08_sb ../statusbar "$W/sb-m08/StatusBar.x"
{ awk 'index($0, "#include \"BarReveal.h\"") == 1 {exit} index($0, "static void DMAerialLockedNote(UIView *stage) {") == 1 {print "static BOOL DMAerialStageLocked(UIView *stage);"} index($0, "static void DMWindowLayout(NSString *name) {") == 1 {print "static void DMFitFullScreenBackFree(NSString *bundleID);"} {print}' "$W/sb-m08/StatusBar.x"; awk '/^\/\/ ==== SECTION: AerialHeld\.h ====$/{f=1} /^\/\/ ==== the trampolines/{exit} f{print}' ../statusbar/MSBDLegacyEngines.x; awk 'index($0, "#include \"BarReveal.h\"") == 1 {f=1} f{print}' "$W/sb-m08/StatusBar.x"; } > "$W/StatusBar-m09.x"
awk '/^\/\/ ==== SECTION: SMDesktop\.h ====$/{f=1;next} /^\/\/ ==== END SECTION: SMDesktop\.h ====$/{exit} f' "$W/m08view.x" > "$W/SMDesktop.h"
mkdir -p "$W/m07"; { cat "$W/StatusBar-m09.x"; [ ! -f "../statusbar/MSBDWindowCore.h" ] || awk '/\/\/ \(from StatusBar\.x: /' "../statusbar/MSBDWindowCore.h"; [ ! -f "$W/m07view.x" ] || awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} index($0, "static void DMAerialLockedNote(UIView *stage) {") == 1 {print "static BOOL DMAerialStageLocked(UIView *stage);   // (Aerial\x27s Lock Stage, read by name: with Aerial 5\x27s drag below)"} index($0, "static void DMWindowLayout(NSString *name) {") == 1 {print "static void DMFitFullScreenBackFree(NSString *bundleID);"} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/m07/StatusBar.x"; S="$W/m07/StatusBar.x"
# item 5: Aerial, Zetsu, MilkyWay4
check "item 5: each window's layout is noted while the screen keeps its shape (not while a hand moves it, not while it is not shown), held after a change" \
  "grep -q 'int i = MSBDTurnLayoutIndex(f, t, kMSBDTurnLayoutCount, kMSBDTurnLayoutTolerance);' $S && grep -q 'objc_setAssociatedObject(st, kStageLayoutNameKey, i >= 0 ? @(kMSBDTurnLayouts\[i\]) : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);' $S && grep -q 'if (t - lastNote >= 1.0 && DMActiveEngine() != DMEngineNone) { lastNote = t; DMNoteWindowLayouts(); }' $S && grep -q 'DMLayoutNoteHold(2.4);   // (the layouts noted are the old shape' $S"
check "item 5: the turn puts a window into its layout of the new shape first, then where it was in that shape, then in proportion (fitted: into the desktop, one the user left behind the Dock down to the screen's bottom -- 1.8.7.5, test-engineturnbehind.sh)" \
  "grep -q 'CGRect f = MSBDTurnPlaceFor(lay.length ? DMLayoutFrame(lay) : CGRectNull, saved ? saved.CGRectValue : CGRectNull, DMScaleFrame(from, fromScreen, newSize), &why);' $S && grep -qF 'if (why != MSBDTurnLayout) { BOOL marked = DMBehindDockHas(b); f = DMFitInto(f, DMBehindDockTurnArea(b, usable));' $S"
check "item 5: a Mac Switcher desktop that comes back turned keeps the layouts its windows had (the hold before its turn)" \
  "grep -q 'DMLayoutNoteHold(2.4);   // (the layouts its windows had when it was left' ../statusbar/MSBDMacSwitcher.m"
# items 7 and 11: Stage Manager
check "items 7/11: Stage Manager notes each window's layout and its frame per shape while still, not under the App Switcher, a slide or a transition" \
  "grep -q 'if (!turnPending && now - lastSnap >= 1.0 && !(gSidePromptCtx && !\[gSidePromptCtx\[@\"decided\"\] boolValue\]) && !DMSwitcherVisible() && !gMSWSwitching && DMFrontApp() && !DMSMWorkspaceBusy()) { lastSnap = now; DMSMTurnNote(); }' $S && grep -q 'by\[shape\] = frames\[b\];' $S"
check "items 7/11: the turn's records are the shape before it until its body has run (only that turn's body ends the wait)" \
  "grep -q 'unsigned gen = ++turnGen;' $S && grep -q 'if (gen == turnGen) { turnPending = NO; lastSnap = CACurrentMediaTime() + 1.5; }' $S"
check "item 7: a window in no layout goes back where it was in this shape (Stage Manager scales it itself otherwise)" \
  "grep -q 'CGRect t = MSBDTurnPlaceFor(CGRectNull, was ? was.CGRectValue : CGRectNull, CGRectNull, &why);' $S"
check "item 11: the stages not on screen take the same rule in the model (layout, else the place in this shape), a full-screen window stays" \
  "grep -q 'id placed = lay ? DMSMAttrsForLayoutIn(a, lay, al) : (was ? DMSMAttrsForFrameIn(a, was.CGRectValue, al) : nil);' $S && grep -q 'if (k && !DMSMAttrsFullScreen(a)) {' $S && grep -q 'DMSMFitHiddenStages(frames.count ? DMSMWorkingStage() : nil, layouts, places);' $S"
# item 4: Fit to Window off
check "item 4: Fit to Window off spreads the tiles on every engine (Stage Manager: DMSMSpreadFit), one geometry" \
  "grep -q 'if (primed && wasOn && !now) { if (sm) DMSMSpreadFit(0); else DMSpreadFitGroup(); }' $S && [ \$(grep -c 'MSBDSpreadFrame((int)i, (int)' $S) = 2 ]"
check "item 4: Stage Manager's spread: only windows still in their own tiles, oldest first, the Medium size, one request; the arrangement let go" \
  "grep -q 'if (!\[slotNow isEqualToString:slots\[sk\]\] && !(\[slots\[sk\] isEqualToString:@\"fill\"\] && !slotNow)) continue;' $S && grep -q 'CGRect u = DMSMUsableAreaForStage(stage, &scr), size = DMSMLayoutFrameIn(@\"medium\", u, scr);' $S && grep -q 'BOOL ok = DMSMApplyPlacesIn(plan, stage);' $S && grep -q 'gSMFitSlots = nil; gSMFitLoose = nil;   // (let go' $S"
# item 14: the saved windows across an engine switch
check "item 14: the save names its frames' kind (Aerial 5.x's stage with its margins, or the window), the restore turns them into this engine's" \
  "grep -q 'if (DMA5MacGeometry()) { saving\[@\"frameKind\"\] = @\"a5stage\"; saving\[@\"a5margins\"\] = NSStringFromUIEdgeInsets(gA5Insets); }' $S && grep -q 'CGRect f = DMSavedFrameForThisEngine(CGRectFromString(w\[@\"frame\"\]), state, bundle, waited == 0);' $S && grep -q 'CGRect g = MSBDSavedFrameForEngine(f, savedStage, sm, nowStage, nm, &converted);' $S"
# item 1: a minimized window on another desktop (Stage Manager)
check "item 1: a minimized Stage Manager window takes the Go / Bring decision as any window (no minimized exception)" \
  "grep -q 'if (!gMSWSwitching && DMMSWSMElsewhere(key)) {' ../statusbar/MSBDMacSwitcher.m && ! grep -q '!wasMinimized && !gMSWSwitching' ../statusbar/MSBDMacSwitcher.m"
check "item 1: SpringBoard's own transition to a minimized window of another desktop (card, Command-Tab) with Go on: opened again there, not by a gesture" \
  "grep -q 'if (!tv && reopenAsk && askedW.count == 1 && !(flags & ~DMSMJoinOtherDesk) && !(\[label0 isKindOfClass:\[NSString class\]\] && \[label0 isEqualToString:@\"FinalFluidSwitcherGestureAction\"\])' '$W/SMDesktop.h' && grep -q 'if (reopened && DMSMJoinMinimizedGo(ctx, asked, askedW, flags, identity, reopened)) return;' '$W/SMDesktop.h' && grep -qF 'if (!gMSWOn || !gMSWGoToAppDesk || !DMSMEngine() || gMSWSwitching || !k.length || !DMSMIsMinimized(k) || !DMMSWForMain() || !DMMSWMulti()) return NO;' '$W/SMDesktop.h'"
# item 11: the place before full screen, across a respring
check "item 11: Stage Manager keeps each window's place before full screen in its state file (with the minimized set: one writer, and since 1.8.8 App Window Sizes' forget, which puts only preZoom in the file on the same queue) and the green finds it after a respring" \
  "grep -q 'DMSMPreZoomPlaces()\[wk\] = @{@\"f\": NSStringFromCGRect(on.CGRectValue), @\"s\": NSStringFromCGSize(scr)};' $S && grep -q 'back = DMSMAttrsForFrameIn(attrs, f, stage);' $S && [ \$(grep -c 'DMSMStateWrite();' $S) -ge 4 ] && ! grep -q 'writeToFile:DMSMStatePath()' $S && [ \$(grep -c 'NSString \*path = DMSMStatePath();' $S) = 2 ] && awk '/^static void DMAppSizeWriteSMPreZoom\(void\) \{/,/^}/' $S | grep -c 'NSString \*path = DMSMStatePath();\|dispatch_async(DMSMStateWriteQueue(), ^{\|st\[@\"preZoom\"\] = left; else \[st removeObjectForKey:@\"preZoom\"\];' | grep -qx 3 && awk '/^static void DMSMStateWrite\(void\) \{/,/^}/' $S | grep -qF 'NSString *path = DMSMStatePath();' && awk '/^static void DMSMStateWrite\(void\) \{/,/^}/' $S | grep -qF 'dispatch_async(DMSMStateWriteQueue(), ^{ [out writeToFile:path atomically:YES]; });'"
check "item 11: Aerial, Zetsu and MilkyWay4 keep the green's places of apps not in a window with the saved windows, and get them back first at a restore" \
  "grep -q 'if (places.count) saving\[@\"lastFrames\"\] = places;' $S && awk '/NSDictionary \*state = \[NSDictionary dictionaryWithContentsOfFile:DMWindowStatePath\(\)\];/{a=NR} /DMRestoreLastFrames\(state\);   \/\/ \(1.7.4 item 11/{b=NR} /if \(!wins.count\) \{ gWindowSaveOn = YES; return; \}/{c=NR} END{print (a&&b&&c&&a<b&&b<c) ? \"ok\" : \"no\"}' $S | grep -q ok"
check "  ... and never keeps more than the windows still in a stage once there are over 64 (a window closed while full screen left its place for good), the one just kept stays" \
  "awk '/^static void DMSMPreZoomPrune\\(NSString \\*keep\\) \\{/,/^}/' $S | awk '/if \\(gSMPreZoomPlaces.count <= 64\\) return;/{a=1} a && /if \\(!alive.count\\) return;/{b=1} b && /if \\(\\[k isEqualToString:keep\\] \\|\\| \\[alive containsObject:k\\]\\) continue;/{c=1} c && /if \\(!covered\\) \\[gSMPreZoomPlaces removeObjectForKey:k\\];/{print \"ok\"; exit}' | grep -q ok && awk '/DMSMPreZoomPlaces\\(\\)\\[wk\\] = @\\{/{p=NR} /DMSMPreZoomPrune\\(wk\\);/{q=NR} /DMSMStateWrite\\(\\);/{if (q && !w) w=NR} END{exit !(p && q == p + 1 && w == q + 1)}' $S"
# item 13: Stage Manager's title-bar drop
check "item 13: a title-bar drop in open space asks for the dropped card's middle, not its anchor's point (the snap path's way)" \
  "grep -q 'CGRect dropped = \[card convertRect:card.bounds toView:sup\];' $S && grep -q 'else if (b.width > 0 && b.height > 0) DMSMSetWindowGeometry(w, CGPointMake(mid.x / b.width, mid.y / b.height), CGSizeZero);' $S"
IR=../statusbar/MSBDInputRouter.x
check "item 13: Stage Manager's window drag (_unpinSplitViewApplicationGestureRecognizer) leaves a touch on our title bar to the bar -- not a pointer press on its resize band; installed with the engine, not only with Finder" \
  "grep -q 'if (DMSMTitleBarDragTouch(self, g, touch)) return NO;' $IR && grep -q 'iv = class_getInstanceVariable(ivClass, \"_unpinSplitViewApplicationGestureRecognizer\");' $S && grep -q 'if (t.type == UITouchTypeIndirectPointer && DMSMPointerOnResizeEdge(bar.card)) return NO;' $S && grep -q 'DMNativeSysGesturesInit();  // (Stage Manager' $S && [ \$(grep -c '%init(DMNativeSysGestures);' $IR) = 1 ]"
# 1.7.5 item 14: a window a turn put back where it was in this shape keeps no layout while it stays there (every engine)
check "1.7.5 item 14: Stage Manager notes a window a turn put back at its remembered place as in no layout while it stays there; the turn records it (on screen and hidden stages)" \
  "grep -q 'if (MSBDTurnNoteIndex(f, lay ? 0 : -1, tp.CGRectValue, kMSBDTurnPlacedTolerance, &keep) < 0) lay = nil;' $S && grep -q 'if (why == MSBDTurnRemembered) gSMTurnPlaced\[b\] = \[NSValue valueWithCGRect:CGRectMake(x, y, w, h)\];' $S && grep -q 'if (placed && !lay) { if (!gSMTurnPlaced) gSMTurnPlaced = \[NSMutableDictionary dictionary\]; gSMTurnPlaced\[k\] = was; }' $S"
check "1.7.5 item 14: Aerial, Zetsu and MilkyWay4 the same (the note, the turn's record), and a layout picked from the Window menu is a layout again" \
  "grep -q 'if (tp) { bool keep = false; i = MSBDTurnNoteIndex(f, i, tp.CGRectValue, kMSBDTurnPlacedTolerance, &keep);' $S && grep -q 'objc_setAssociatedObject(s, &kStageTurnPlacedKey, why == MSBDTurnRemembered ? \[NSValue valueWithCGRect:f\] : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);' $S && grep -q 'if (st) objc_setAssociatedObject(st, &kStageTurnPlacedKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);' $S"
# 1.7.5 item 15: Stage Manager's layouts noted against its own stage area (under the bar also while the auto-hiding bar is hidden)
check "1.7.5 item 15: DMSMLayoutsFor measures against DMSMUsableAreaForIdentity, the area its layouts are placed in, not DMUsableArea (top 0 while the bar hides)" \
  "awk '/^static NSDictionary<NSString \*, NSString \*> \*DMSMLayoutsFor\(/{f=1} f&&/CGRect u = DMSMUsableAreaForIdentity\(nil, NULL\); CGSize scr/{print \"ok\"; exit} f&&/^}/{exit}' $S | grep -q ok"
# 1.7.5 item 11: Aerial after another engine's save: the stage worked out when the window is placed, re-placed once its own margins are known
check "1.7.5 item 11: a restored window saved as a window gets its Aerial stage when it is placed (the margins known then), again at the reveal (1.8.9.8: DMRestoreReveal), and is placed again once its own margins are measured" \
  "grep -q 'CGRect drawnWanted = fromWindowFrame ? DMA5WindowFromStage(f) : CGRectNull;' $S && grep -q 'CGRect place = CGRectIsNull(drawnWanted) ? f : DMA5StageFromWindow(drawnWanted);' $S && grep -q '    if (fromWindowFrame) DMA5NoteProvisionalPlace(stage, place);' $S && grep -q '        CGRect place = DMA5StageFromWindow(dw.CGRectValue);' $S && grep -q '        DMA5NoteProvisionalPlace(st, place);' $S && grep -q 'if (stable && objc_getAssociatedObject(stage, kA5ProvisionalPlaceKey)) DMA5ProvisionalPlaceCheck(stage, m, holder);' $S && grep -q 'CGRect t = MSBDStageFromWindowFrame(drawn, own);' $S"
check "1.7.5 item 11: the green's places a restore turned with the old margins are turned again when Aerial's margins are learned" \
  "grep -q 'gLastWindowFrames\[b\] = \[NSValue valueWithCGRect:MSBDStageFromWindowFrame(rec\[1\].CGRectValue, nm)\];' $S && grep -q 'gA5ProvisionalLast\[b\] = @\[\[NSValue valueWithCGRect:f\], \[NSValue valueWithCGRect:DMA5WindowFromStage(f)\]\];' $S"
# 1.7.5 item 13: a window back at its own last place is not moved by the new-window cascade unless it would sit right on another one
check "1.7.5 item 13: a window that comes back at its own last place (Aerial 5.x's remembered frame, Zetsu's and MilkyWay4's marks) stays there unless its corner is on another window's (the engines' one cascade rule since 1.8.0, common/WindowSize.h MSBDWindowCascadeIn, test-windowsize)" \
  "grep -q 'if (remembered) ownPlace = YES;' $S && grep -q 'if (MSBDZetsuOpensAtOwnPlace(asked, lastPlace != nil) && !CGRectIsNull(target)) DMMarkOwnPlace(w, target);' $S && grep -q 'if (remembered && !pending) DMMarkOwnPlace(window, big);' $S \
   && grep -q 'CGRect pick = MSBDWindowCascadeIn(base, otherFrames, nOthers, usable, ownPlace, &how);' $S && grep -q 'if (how == MSBDCascadeOwnKept) {' $S \
   && grep -q 'if (own && !MSBDWindowCornerTaken(base, others, n)) { if (how) \*how = MSBDCascadeOwnKept; return base; }' ../common/WindowSize.h"
[ $fails = 0 ] && echo "test-turnplace: site checks pass" || { echo "test-turnplace: site checks FAILED"; exit 1; }
