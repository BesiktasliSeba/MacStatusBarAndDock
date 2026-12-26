// MSBDLegacyEnginesCoreImpl.h -- included at the end of StatusBar.x only: the hidden trampolines MSBDLegacyEnginesCore.h declares.
#pragma once
#include "MSBDLegacyEnginesCore.h"

MSBD_INTERNAL void MSBDLegCore_FBSceneOrigUpdateSettings(id scene, SEL sel, id settings, id ctx) { _logos_orig$_ungrouped$FBScene$updateSettings$withTransitionContext$((FBScene *)scene, sel, settings, ctx); }
MSBD_INTERNAL NSString *MSBDLegCore_MSBDWindowEngineSettingsPath(void) { return MSBDWindowEngineSettingsPath(); }
MSBD_INTERNAL NSString *MSBDLegCore_MSBDFocusBareTypes(Method m) { return MSBDFocusBareTypes(m); }
MSBD_INTERNAL double MSBDLegCore_MSBDSmoothMaxBefore(bool sameSingleTouch, double dt) { return MSBDSmoothMaxBefore(sameSingleTouch, dt); }
MSBD_INTERNAL double MSBDLegCore_MSBDSmoothAdvance(double prevCaught, double sinceX, double sinceY, double beforeX, double beforeY, bool ended) { return MSBDSmoothAdvance(prevCaught, sinceX, sinceY, beforeX, beforeY, ended); }
MSBD_INTERNAL BOOL MSBDLegCore_DMButtonPointerEffects(void) { return DMButtonPointerEffects(); }
MSBD_INTERNAL __typeof__(gDMDockPosition) *MSBDLegCore_gDMDockPosition_ref(void) { return &gDMDockPosition; }
MSBD_INTERNAL __typeof__(gDMWindowsRoomPending) *MSBDLegCore_gDMWindowsRoomPending_ref(void) { return &gDMWindowsRoomPending; }
MSBD_INTERNAL __typeof__(gSMIPadDesktopScope) *MSBDLegCore_gSMIPadDesktopScope_ref(void) { return &gSMIPadDesktopScope; }
MSBD_INTERNAL __typeof__(kMilkyWayCorner) *MSBDLegCore_kMilkyWayCorner_ref(void) { return &kMilkyWayCorner; }
MSBD_INTERNAL __typeof__(gStyleMilkyWay) *MSBDLegCore_gStyleMilkyWay_ref(void) { return &gStyleMilkyWay; }
MSBD_INTERNAL UIView *MSBDLegCore_DMMakeLightDot(NSInteger i, BOOL inward, UIImageView **glyphOut) { return DMMakeLightDot(i, inward, glyphOut); }
MSBD_INTERNAL DMLightGroup *MSBDLegCore_DMLightGroupAttach(UIView *container, NSArray<UIControl *> *buttons, NSArray<UIView *> *dots, NSString *(^bundle)(void)) { return DMLightGroupAttach(container, buttons, dots, bundle); }
MSBD_INTERNAL __typeof__(gSidePromptCtx) *MSBDLegCore_gSidePromptCtx_ref(void) { return &gSidePromptCtx; }
MSBD_INTERNAL __typeof__(gSMFitSlots) *MSBDLegCore_gSMFitSlots_ref(void) { return &gSMFitSlots; }
MSBD_INTERNAL __typeof__(gSMFreeWindows) *MSBDLegCore_gSMFreeWindows_ref(void) { return &gSMFreeWindows; }
MSBD_INTERNAL __typeof__(gSMBehindDock) *MSBDLegCore_gSMBehindDock_ref(void) { return &gSMBehindDock; }
MSBD_INTERNAL __typeof__(kSMBarH) *MSBDLegCore_kSMBarH_ref(void) { return &kSMBarH; }
MSBD_INTERNAL __typeof__(gDMScreenOff) *MSBDLegCore_gDMScreenOff_ref(void) { return &gDMScreenOff; }
MSBD_INTERNAL __typeof__(gDMScreenOffAt) *MSBDLegCore_gDMScreenOffAt_ref(void) { return &gDMScreenOffAt; }
MSBD_INTERNAL __typeof__(gStockBar) *MSBDLegCore_gStockBar_ref(void) { return &gStockBar; }
MSBD_INTERNAL BOOL MSBDLegCore_DMStockBarPending(void) { return DMStockBarPending(); }
MSBD_INTERNAL BOOL MSBDLegCore_DMAutoHideTopEdgeTouch(UITouch *touch) { return DMAutoHideTopEdgeTouch(touch); }
MSBD_INTERNAL __typeof__(gKbBarOnly) *MSBDLegCore_gKbBarOnly_ref(void) { return &gKbBarOnly; }
MSBD_INTERNAL void MSBDLegCore_DMTitleRecordHandEnded(UIView *v, UIGestureRecognizerState s) { DMTitleRecordHandEnded(v, s); }
MSBD_INTERNAL id MSBDLegCore_DMCall(id obj, NSString *name) { return DMCall(obj, name); }
MSBD_INTERNAL id MSBDLegCore_DMSBManager(const char *cls) { return DMSBManager(cls); }
MSBD_INTERNAL NSString *MSBDLegCore_DMBoolStr(id obj, NSString *name) { return DMBoolStr(obj, name); }
MSBD_INTERNAL BOOL MSBDLegCore_DMGARefuses(NSString *what) { return DMGARefuses(what); }
MSBD_INTERNAL void MSBDLegCore_DMRespringChecked(void) { DMRespringChecked(); }
MSBD_INTERNAL BOOL MSBDLegCore_DMAppNeedsFullScreen(NSString *bundleID) { return DMAppNeedsFullScreen(bundleID); }
MSBD_INTERNAL BOOL MSBDLegCore_DMWaitForContextMenu(NSString *key, dispatch_block_t again) { return DMWaitForContextMenu(key, again); }
MSBD_INTERNAL void MSBDLegCore_DMPrewarmQuitClear(NSString *bundleID) { DMPrewarmQuitClear(bundleID); }
MSBD_INTERNAL void MSBDLegCore_DMQuitOpenedAgain(NSString *bundleID) { DMQuitOpenedAgain(bundleID); }
MSBD_INTERNAL void MSBDLegCore_DMForceQuitBundle(NSString *bundleID) { DMForceQuitBundle(bundleID); }
MSBD_INTERNAL SBApplication *MSBDLegCore_DMFrontApp(void) { return DMFrontApp(); }
MSBD_INTERNAL BOOL MSBDLegCore_DMEngineBuildTested(NSString *lib) { return DMEngineBuildTested(lib); }
MSBD_INTERNAL BOOL MSBDLegCore_DMMilkyWayInstalled(void) { return DMMilkyWayInstalled(); }
MSBD_INTERNAL __typeof__(gEnginePref) *MSBDLegCore_gEnginePref_ref(void) { return &gEnginePref; }
MSBD_INTERNAL __typeof__(gAerialFlavor) *MSBDLegCore_gAerialFlavor_ref(void) { return &gAerialFlavor; }
MSBD_INTERNAL __typeof__(gA5PrefsState) *MSBDLegCore_gA5PrefsState_ref(void) { return &gA5PrefsState; }
MSBD_INTERNAL __typeof__(gAerialSelMap) *MSBDLegCore_gAerialSelMap_ref(void) { return &gAerialSelMap; }
#if DEBUG
MSBD_INTERNAL __typeof__(gAerialMinimizeTakesTransform) *MSBDLegCore_gAerialMinimizeTakesTransform_ref(void) { return &gAerialMinimizeTakesTransform; }
#endif
MSBD_INTERNAL BOOL MSBDLegCore_DMAerialResolveObfuscated(NSMutableArray<NSString *> *missing) { return DMAerialResolveObfuscated(missing); }
MSBD_INTERNAL SEL MSBDLegCore_DMAerialSel(NSString *name) { return DMAerialSel(name); }
MSBD_INTERNAL void MSBDLegCore_DMInstallDeathLog(void) { DMInstallDeathLog(); }
MSBD_INTERNAL BOOL MSBDLegCore_DMAerialBuildTested(void) { return DMAerialBuildTested(); }
MSBD_INTERNAL __typeof__(gAerialGuardWaiting) *MSBDLegCore_gAerialGuardWaiting_ref(void) { return &gAerialGuardWaiting; }
MSBD_INTERNAL BOOL MSBDLegCore_DMSpringBoardCrashedSince(time_t since) { return DMSpringBoardCrashedSince(since); }
MSBD_INTERNAL double MSBDLegCore_DMProcessAge(void) { return DMProcessAge(); }
MSBD_INTERNAL BOOL MSBDLegCore_DMWindowingEnabled(void) { return DMWindowingEnabled(); }
MSBD_INTERNAL void MSBDLegCore_DMInvalidateEngineCache(void) { DMInvalidateEngineCache(); }
MSBD_INTERNAL DMEngine MSBDLegCore_DMActiveEngine(void) { return DMActiveEngine(); }
MSBD_INTERNAL NSSet<NSString *> *MSBDLegCore_DMSMFitClosedKeys(id<NSFastEnumeration> keys, NSSet<NSString *> *present, NSSet<NSString *> *pending) { return DMSMFitClosedKeys(keys, present, pending); }
MSBD_INTERNAL __typeof__(gSMCheckOK) *MSBDLegCore_gSMCheckOK_ref(void) { return &gSMCheckOK; }
MSBD_INTERNAL __typeof__(gSMCheckDone) *MSBDLegCore_gSMCheckDone_ref(void) { return &gSMCheckDone; }
MSBD_INTERNAL NSString *MSBDLegCore_DMSMNormEncoding(const char *e) { return DMSMNormEncoding(e); }
MSBD_INTERNAL NSString *MSBDLegCore_DMSMSigOfMethod(Method m) { return DMSMSigOfMethod(m); }
MSBD_INTERNAL NSArray *MSBDLegCore_DMSMRecentStages(void) { return DMSMRecentStages(); }
MSBD_INTERNAL NSDictionary *MSBDLegCore_DMSMStageItemsMap(id stage) { return DMSMStageItemsMap(stage); }
MSBD_INTERNAL NSString *MSBDLegCore_DMSMItemBundle(id item) { return DMSMItemBundle(item); }
MSBD_INTERNAL BOOL MSBDLegCore_DMSMGestureLive(void) { return DMSMGestureLive(); }
MSBD_INTERNAL BOOL MSBDLegCore_DMSMEngine(void) { return DMSMEngine(); }
MSBD_INTERNAL BOOL MSBDLegCore_DMFitEnabled(void) { return DMFitEnabled(); }
MSBD_INTERNAL __typeof__(gLibraryTransitionHooked) *MSBDLegCore_gLibraryTransitionHooked_ref(void) { return &gLibraryTransitionHooked; }
MSBD_INTERNAL void MSBDLegCore_DMDismissLibraryForWindow(NSString *bundleID) { DMDismissLibraryForWindow(bundleID); }
MSBD_INTERNAL void MSBDLegCore_DMLaunchAsWindow(NSString *bundleID) { DMLaunchAsWindow(bundleID); }
MSBD_INTERNAL __typeof__(gCover) *MSBDLegCore_gCover_ref(void) { return &gCover; }
MSBD_INTERNAL UIWindow *MSBDLegCore_DMStatusBarWindow(void) { return DMStatusBarWindow(); }
MSBD_INTERNAL void MSBDLegCore_DMCoverRemove(void) { DMCoverRemove(); }
MSBD_INTERNAL void MSBDLegCore_DMCoverFadeOut(NSTimeInterval delay) { DMCoverFadeOut(delay); }
MSBD_INTERNAL UIView *MSBDLegCore_DMFindMilkyWayWindow(NSString *bundleID) { return DMFindMilkyWayWindow(bundleID); }
MSBD_INTERNAL void MSBDLegCore_DMWaitFor(BOOL (^condition)(void), int tries, void (^done)(BOOL ok)) { DMWaitFor(condition, tries, done); }
MSBD_INTERNAL BOOL MSBDLegCore_DMSwitcherVisible(void) { return DMSwitcherVisible(); }
MSBD_INTERNAL __typeof__(gWindowsUnderCover) *MSBDLegCore_gWindowsUnderCover_ref(void) { return &gWindowsUnderCover; }
MSBD_INTERNAL BOOL MSBDLegCore_DMSMStageManagerOnNow(void) { return DMSMStageManagerOnNow(); }
MSBD_INTERNAL __typeof__(gMilkyWayHiddenForSwitcher) *MSBDLegCore_gMilkyWayHiddenForSwitcher_ref(void) { return &gMilkyWayHiddenForSwitcher; }
MSBD_INTERNAL void MSBDLegCore_DMSyncWindowFade(void) { DMSyncWindowFade(); }
MSBD_INTERNAL __typeof__(gLastWindowFrames) *MSBDLegCore_gLastWindowFrames_ref(void) { return &gLastWindowFrames; }
MSBD_INTERNAL UIView *MSBDLegCore_DMTopWindow(void) { return DMTopWindow(); }
MSBD_INTERNAL SBApplication *MSBDLegCore_DMAppForBundle(NSString *bundleID) { return DMAppForBundle(bundleID); }
MSBD_INTERNAL __typeof__(gPendingFrontBundle) *MSBDLegCore_gPendingFrontBundle_ref(void) { return &gPendingFrontBundle; }
MSBD_INTERNAL __typeof__(gPendingFrontUntil) *MSBDLegCore_gPendingFrontUntil_ref(void) { return &gPendingFrontUntil; }
MSBD_INTERNAL BOOL MSBDLegCore_DMWindowsOwnStatusBar(void) { return DMWindowsOwnStatusBar(); }
MSBD_INTERNAL __typeof__(gZetsuFlexFrames) *MSBDLegCore_gZetsuFlexFrames_ref(void) { return &gZetsuFlexFrames; }
MSBD_INTERNAL __typeof__(gSceneUpdateTime) *MSBDLegCore_gSceneUpdateTime_ref(void) { return &gSceneUpdateTime; }
MSBD_INTERNAL BOOL MSBDLegCore_DMSceneAlive(id scene) { return DMSceneAlive(scene); }
MSBD_INTERNAL id MSBDLegCore_DMStageScene(UIView *stage, NSString *bundle) { return DMStageScene(stage, bundle); }
MSBD_INTERNAL BOOL MSBDLegCore_DMSceneIsStageScene(id scene, NSString *bundle) { return DMSceneIsStageScene(scene, bundle); }
MSBD_INTERNAL id MSBDLegCore_DMSceneForBundle(NSString *bundleID) { return DMSceneForBundle(bundleID); }
MSBD_INTERNAL id MSBDLegCore_DMFrontBoardSceneForBundle(NSString *bundleID) { return DMFrontBoardSceneForBundle(bundleID); }
MSBD_INTERNAL __typeof__(gVeilColor) *MSBDLegCore_gVeilColor_ref(void) { return &gVeilColor; }
MSBD_INTERNAL __typeof__(gVeilColorTime) *MSBDLegCore_gVeilColorTime_ref(void) { return &gVeilColorTime; }
MSBD_INTERNAL __typeof__(gCoverSnap) *MSBDLegCore_gCoverSnap_ref(void) { return &gCoverSnap; }
MSBD_INTERNAL __typeof__(gStageCover) *MSBDLegCore_gStageCover_ref(void) { return &gStageCover; }
MSBD_INTERNAL __typeof__(gVeilSnap) *MSBDLegCore_gVeilSnap_ref(void) { return &gVeilSnap; }
MSBD_INTERNAL void MSBDLegCore_DMStageCoverRemove(void) { DMStageCoverRemove(); }
MSBD_INTERNAL UIView *MSBDLegCore_DMScreenStillCopy(UIView *still, CGRect bounds) { return DMScreenStillCopy(still, bounds); }
MSBD_INTERNAL void MSBDLegCore_DMStageCoverPrepare(BOOL forEntrance) { DMStageCoverPrepare(forEntrance); }
MSBD_INTERNAL __typeof__(gFullFrameGuardBundle) *MSBDLegCore_gFullFrameGuardBundle_ref(void) { return &gFullFrameGuardBundle; }
MSBD_INTERNAL __typeof__(gFullFrameGuardUntil) *MSBDLegCore_gFullFrameGuardUntil_ref(void) { return &gFullFrameGuardUntil; }
MSBD_INTERNAL __typeof__(gGoingFullBundle) *MSBDLegCore_gGoingFullBundle_ref(void) { return &gGoingFullBundle; }
MSBD_INTERNAL __typeof__(gGoingFullUntil) *MSBDLegCore_gGoingFullUntil_ref(void) { return &gGoingFullUntil; }
MSBD_INTERNAL void MSBDLegCore_DMAerialClose(NSString *bundleID) { DMAerialClose(bundleID); }
MSBD_INTERNAL BOOL MSBDLegCore_DMScreenOnAndUnlocked(void) { return DMScreenOnAndUnlocked(); }
MSBD_INTERNAL BOOL MSBDLegCore_DMKeepWindowedApp(id app, NSString *what) { return DMKeepWindowedApp(app, what); }
MSBD_INTERNAL long MSBDLegCore_DMWantedSceneOrientationOf(id scene, long current) { return DMWantedSceneOrientationOf(scene, current); }
MSBD_INTERNAL id MSBDLegCore_DMPortraitWindowSettings(id scene, id settings) { return DMPortraitWindowSettings(scene, settings); }
#if DEBUG
MSBD_INTERNAL __typeof__(gSwitcherStackLogs) *MSBDLegCore_gSwitcherStackLogs_ref(void) { return &gSwitcherStackLogs; }
#endif
MSBD_INTERNAL BOOL MSBDLegCore_DMSetSceneFrame(id scene, CGRect frame) { return DMSetSceneFrame(scene, frame); }
MSBD_INTERNAL BOOL MSBDLegCore_DMLockUp(id mgr) { return DMLockUp(mgr); }
MSBD_INTERNAL void MSBDLegCore_DMSnapInvalidate(void) { DMSnapInvalidate(); }
MSBD_INTERNAL NSArray<UIWindow *> *MSBDLegCore_DMAllWindows(void) { return DMAllWindows(); }
MSBD_INTERNAL NSArray<UIView *> *MSBDLegCore_DMAerialStages(void) { return DMAerialStages(); }
MSBD_INTERNAL NSArray<UIView *> *MSBDLegCore_DMAerialStagesAll(void) { return DMAerialStagesAll(); }
MSBD_INTERNAL BOOL MSBDLegCore_DMWindowWorkNeeded(void) { return DMWindowWorkNeeded(); }
MSBD_INTERNAL id MSBDLegCore_DMStageValue(UIView *stage, NSArray<NSString *> *keys) { return DMStageValue(stage, keys); }
MSBD_INTERNAL NSString *MSBDLegCore_DMStageBundle(UIView *stage) { return DMStageBundle(stage); }
MSBD_INTERNAL BOOL MSBDLegCore_DMBoolIvar(id obj, const char *name, BOOL *found) { return DMBoolIvar(obj, name, found); }
MSBD_INTERNAL BOOL MSBDLegCore_DMStageMinimized(UIView *stage) { return DMStageMinimized(stage); }
MSBD_INTERNAL UIView *MSBDLegCore_DMTopStage(void) { return DMTopStage(); }
MSBD_INTERNAL UIView *MSBDLegCore_DMStageForBundle(NSString *bundleID) { return DMStageForBundle(bundleID); }
MSBD_INTERNAL __typeof__(gFreeWindows) *MSBDLegCore_gFreeWindows_ref(void) { return &gFreeWindows; }
MSBD_INTERNAL BOOL MSBDLegCore_DMStageTakesPartInFit(UIView *s) { return DMStageTakesPartInFit(s); }
MSBD_INTERNAL BOOL MSBDLegCore_DMFitKeepsTile(UIView *s) { return DMFitKeepsTile(s); }
MSBD_INTERNAL NSMutableArray<NSString *> *MSBDLegCore_DMFitLeftAtCloseUp(NSArray<NSString *> *candidates) { return DMFitLeftAtCloseUp(candidates); }
MSBD_INTERNAL __typeof__(kStageFitAloneKey) *MSBDLegCore_kStageFitAloneKey_ref(void) { return &kStageFitAloneKey; }
MSBD_INTERNAL __typeof__(gMoveKeepsOrder) *MSBDLegCore_gMoveKeepsOrder_ref(void) { return &gMoveKeepsOrder; }
MSBD_INTERNAL void MSBDLegCore_DMAerial5SyncState(UIView *stage, CGRect frame) { DMAerial5SyncState(stage, frame); }
MSBD_INTERNAL void MSBDLegCore_DMRepairCollapsedStage(UIView *stage) { DMRepairCollapsedStage(stage); }
MSBD_INTERNAL void MSBDLegCore_DMSetStageFrameSafe(UIView *stage, CGRect f) { DMSetStageFrameSafe(stage, f); }
MSBD_INTERNAL void MSBDLegCore_DMAerialMoveStage(UIView *stage, CGRect target, void (^done)(void)) { DMAerialMoveStage(stage, target, done); }
MSBD_INTERNAL BOOL MSBDLegCore_DMSnapOff(void) { return DMSnapOff(); }
MSBD_INTERNAL UIScreen *MSBDLegCore_DMSnapScreenOf(UIView *v) { return DMSnapScreenOf(v); }
MSBD_INTERNAL CGRect MSBDLegCore_DMDockSideKept(CGRect window, unsigned how) { return DMDockSideKept(window, how); }
MSBD_INTERNAL CGRect MSBDLegCore_DMSnapEngineWindow(UIView *st, CGRect window, unsigned how) { return DMSnapEngineWindow(st, window, how); }
MSBD_INTERNAL void MSBDLegCore_DMBehindDockSet(NSString *bundle, BOOL behind, NSString *why) { DMBehindDockSet(bundle, behind, why); }
MSBD_INTERNAL void MSBDLegCore_DMBehindDockMoveEnded(UIView *st) { DMBehindDockMoveEnded(st); }
MSBD_INTERNAL void MSBDLegCore_DMSnapMoveEnded(UIView *st) { DMSnapMoveEnded(st); }
MSBD_INTERNAL void MSBDLegCore_DMAttachWindowFocus(UIView *window) { DMAttachWindowFocus(window); }
MSBD_INTERNAL int MSBDLegCore_DMDockPositionRead(void) { return DMDockPositionRead(); }
MSBD_INTERNAL int MSBDLegCore_DMDockSideNow(CGSize screen) { return DMDockSideNow(screen); }
MSBD_INTERNAL BOOL MSBDLegCore_DMDockAutoHideLive(BOOL *loaded) { return DMDockAutoHideLive(loaded); }
MSBD_INTERNAL __typeof__(gDMDockAutoHideTaken) *MSBDLegCore_gDMDockAutoHideTaken_ref(void) { return &gDMDockAutoHideTaken; }
MSBD_INTERNAL void MSBDLegCore_DMDockAutoHideForgetDisplays(void) { DMDockAutoHideForgetDisplays(); }
MSBD_INTERNAL BOOL MSBDLegCore_DMDockRoomChangedSinceSave(void) { return DMDockRoomChangedSinceSave(); }
MSBD_INTERNAL int MSBDLegCore_DMDockAutoHideStoredOn(void) { return DMDockAutoHideStoredOn(); }
MSBD_INTERNAL NSString *MSBDLegCore_DMSMNewestKeyIn(id stage) { return DMSMNewestKeyIn(stage); }
MSBD_INTERNAL void MSBDLegCore_DMDockAutoHideSMPass(void) { DMDockAutoHideSMPass(); }
MSBD_INTERNAL void MSBDLegCore_DMDockAutoHideDisplaysFollow(int ipadWant, NSString *why) { DMDockAutoHideDisplaysFollow(ipadWant, why); }
MSBD_INTERNAL void MSBDLegCore_DMDockAutoHideSyncSM(NSString *why) { DMDockAutoHideSyncSM(why); }
MSBD_INTERNAL CGRect MSBDLegCore_DMUsableArea(void) { return DMUsableArea(); }
MSBD_INTERNAL BOOL MSBDLegCore_DMDockOnScreen(void) { return DMDockOnScreen(); }
MSBD_INTERNAL CGFloat MSBDLegCore_DMDockCenterX(void) { return DMDockCenterX(); }
MSBD_INTERNAL CGRect MSBDLegCore_DMLayoutFrame(NSString *name) { return DMLayoutFrame(name); }
MSBD_INTERNAL CGRect MSBDLegCore_DMLayoutFrameInArea(NSString *name, CGRect u, CGSize screen) { return DMLayoutFrameInArea(name, u, screen); }
MSBD_INTERNAL CGRect MSBDLegCore_DMWindowSlotInArea(NSString *name, CGRect u, CGSize screen) { return DMWindowSlotInArea(name, u, screen); }
MSBD_INTERNAL __typeof__(gWindowSizeChoice) *MSBDLegCore_gWindowSizeChoice_ref(void) { return &gWindowSizeChoice; }
MSBD_INTERNAL __typeof__(gNewWindowsFill) *MSBDLegCore_gNewWindowsFill_ref(void) { return &gNewWindowsFill; }
MSBD_INTERNAL int MSBDLegCore_DMAppSizeOf(NSString *bundle) { return DMAppSizeOf(bundle); }
MSBD_INTERNAL CGRect MSBDLegCore_DMNewWindowFrame(void) { return DMNewWindowFrame(); }
MSBD_INTERNAL CGRect MSBDLegCore_DMOpeningWindowFrameFor(NSString *bundle) { return DMOpeningWindowFrameFor(bundle); }
MSBD_INTERNAL __typeof__(gFitGroup) *MSBDLegCore_gFitGroup_ref(void) { return &gFitGroup; }
MSBD_INTERNAL __typeof__(gPrewarmQuitSet) *MSBDLegCore_gPrewarmQuitSet_ref(void) { return &gPrewarmQuitSet; }
MSBD_INTERNAL __typeof__(gFitSlots) *MSBDLegCore_gFitSlots_ref(void) { return &gFitSlots; }
MSBD_INTERNAL void MSBDLegCore_DMFitGroupForget(NSString *bundleID) { DMFitGroupForget(bundleID); }
MSBD_INTERNAL void MSBDLegCore_DMAssignDefaultSlots(void) { DMAssignDefaultSlots(); }
MSBD_INTERNAL void MSBDLegCore_DMAssignTilesKeepingPlaces(NSString *fresh) { DMAssignTilesKeepingPlaces(fresh); }
#if DEBUG
MSBD_INTERNAL NSString *MSBDLegCore_DMTilesText(NSArray<NSString *> *order, NSDictionary<NSString *, NSString *> *slots) { return DMTilesText(order, slots); }
#endif
MSBD_INTERNAL CGRect MSBDLegCore_DMSlotFrame(NSString *bundleID) { return DMSlotFrame(bundleID); }
MSBD_INTERNAL NSString *MSBDLegCore_DMSlotNameForFrame(CGRect f) { return DMSlotNameForFrame(f); }
MSBD_INTERNAL __typeof__(gA5EntranceBundle) *MSBDLegCore_gA5EntranceBundle_ref(void) { return &gA5EntranceBundle; }
MSBD_INTERNAL __typeof__(gA5EntranceFrame) *MSBDLegCore_gA5EntranceFrame_ref(void) { return &gA5EntranceFrame; }
MSBD_INTERNAL __typeof__(gA5EntranceAt) *MSBDLegCore_gA5EntranceAt_ref(void) { return &gA5EntranceAt; }
MSBD_INTERNAL BOOL MSBDLegCore_DMAerialAskedPlaceTake(NSString *bundle, CGRect *frame) { return DMAerialAskedPlaceTake(bundle, frame); }
MSBD_INTERNAL BOOL MSBDLegCore_DMAerialGreenOpensNew(NSString *bundle) { return DMAerialGreenOpensNew(bundle); }
MSBD_INTERNAL BOOL MSBDLegCore_DMWorkspaceIdle(void) { return DMWorkspaceIdle(); }
MSBD_INTERNAL void MSBDLegCore_DMOpenFullScreen(NSString *bundleID) { DMOpenFullScreen(bundleID); }
MSBD_INTERNAL NSString *MSBDLegCore_DMActiveBundleForLights(void) { return DMActiveBundleForLights(); }
MSBD_INTERNAL UIView *MSBDLegCore_DMMakeResizeGrip(void) { return DMMakeResizeGrip(); }
MSBD_INTERNAL UIColor *MSBDLegCore_DMResizeGripColorFor(NSString *bundleID, BOOL dark) { return DMResizeGripColorFor(bundleID, dark); }
MSBD_INTERNAL __typeof__(kMWMinToldKey) *MSBDLegCore_kMWMinToldKey_ref(void) { return &kMWMinToldKey; }
MSBD_INTERNAL __typeof__(kMWDragTopLeftKey) *MSBDLegCore_kMWDragTopLeftKey_ref(void) { return &kMWDragTopLeftKey; }
MSBD_INTERNAL __typeof__(kMWDragStartSizeKey) *MSBDLegCore_kMWDragStartSizeKey_ref(void) { return &kMWDragStartSizeKey; }
MSBD_INTERNAL void MSBDLegCore_DMMWKeepMinSize(UIView *win) { DMMWKeepMinSize(win); }
MSBD_INTERNAL void MSBDLegCore_DMMWKeepStepRecord(UIView *win) { DMMWKeepStepRecord(win); }
MSBD_INTERNAL void MSBDLegCore_DMRestyleWindowButtons(AXWindowView *w) { DMRestyleWindowButtons(w); }
MSBD_INTERNAL __typeof__(gLockingUntil) *MSBDLegCore_gLockingUntil_ref(void) { return &gLockingUntil; }
MSBD_INTERNAL __typeof__(kStageGestureKey) *MSBDLegCore_kStageGestureKey_ref(void) { return &kStageGestureKey; }
MSBD_INTERNAL __typeof__(kStageIntentSizeKey) *MSBDLegCore_kStageIntentSizeKey_ref(void) { return &kStageIntentSizeKey; }
MSBD_INTERNAL void MSBDLegCore_DMStageSetLayoutNote(UIView *st, id saved) { DMStageSetLayoutNote(st, saved); }
MSBD_INTERNAL void MSBDLegCore_DMSetStageIntent(UIView *stage, CGRect frame) { DMSetStageIntent(stage, frame); }
MSBD_INTERNAL void MSBDLegCore_DMDockPositionMoved(NSDictionary<NSString *, NSString *> *layouts) { DMDockPositionMoved(layouts); }
MSBD_INTERNAL void MSBDLegCore_DMRememberStageFrame(UIView *stage) { DMRememberStageFrame(stage); }
MSBD_INTERNAL BOOL MSBDLegCore_DMA5MaskOld(void) { return DMA5MaskOld(); }
MSBD_INTERNAL void MSBDLegCore_DMStagePutBack(UIView *stage, CGRect frame) { DMStagePutBack(stage, frame); }
MSBD_INTERNAL void MSBDLegCore_DMEnforceStageFrame(UIView *stage, NSString *why) { DMEnforceStageFrame(stage, why); }
MSBD_INTERNAL CGRect MSBDLegCore_DMFitInto(CGRect f, CGRect usable) { return DMFitInto(f, usable); }
MSBD_INTERNAL void MSBDLegCore_DMLayoutNoteHold(CFTimeInterval seconds) { DMLayoutNoteHold(seconds); }
MSBD_INTERNAL BOOL MSBDLegCore_DMLayoutNotesHeld(void) { return DMLayoutNotesHeld(); }
MSBD_INTERNAL CGPoint MSBDLegCore_DMScreenToNative(CGPoint s, long orientation, CGSize native) { return DMScreenToNative(s, orientation, native); }
MSBD_INTERNAL CGFloat MSBDLegCore_DMKeyboardQuarterTurn(long appSide, long screenSide) { return DMKeyboardQuarterTurn(appSide, screenSide); }
MSBD_INTERNAL long MSBDLegCore_DMSceneSide(id scene) { return DMSceneSide(scene); }
MSBD_INTERNAL void MSBDLegCore_DMAerialKeyboardOut(NSString *why) { DMAerialKeyboardOut(why); }
MSBD_INTERNAL void MSBDLegCore_DMSpreadFitGroup(void) { DMSpreadFitGroup(); }
MSBD_INTERNAL void MSBDLegCore_DMResignWindowedKeyboards(NSString *exceptBundle) { DMResignWindowedKeyboards(exceptBundle); }
MSBD_INTERNAL void MSBDLegCore_DMAttachOutsideTaps(void) { DMAttachOutsideTaps(); }
MSBD_INTERNAL void MSBDLegCore_DMRegisterTouchListeners(void) { DMRegisterTouchListeners(); }
MSBD_INTERNAL void MSBDLegCore_DMSendWindowSize(NSString *bundleID, CGSize size) { DMSendWindowSize(bundleID, size); }
MSBD_INTERNAL void MSBDLegCore_DMPublishWindowSizes(void) { DMPublishWindowSizes(); }
MSBD_INTERNAL void MSBDLegCore_DMSaveWindowState(void) { DMSaveWindowState(); }
MSBD_INTERNAL __typeof__(gA5ProvisionalLast) *MSBDLegCore_gA5ProvisionalLast_ref(void) { return &gA5ProvisionalLast; }
MSBD_INTERNAL id MSBDLegCore_DMKeyboardHostOwningScene(UIView *host) { return DMKeyboardHostOwningScene(host); }
MSBD_INTERNAL NSString *MSBDLegCore_DMBundleOfSceneID(id scene) { return DMBundleOfSceneID(scene); }
MSBD_INTERNAL void MSBDLegCore_DMStageTrace(NSString *what, UIView *stage) { DMStageTrace(what, stage); }
MSBD_INTERNAL void MSBDLegCore_DMAerialMinimizeBody(UIView *stage) { DMAerialMinimizeBody(stage); }
MSBD_INTERNAL __typeof__(kAerialHandStartKey) *MSBDLegCore_kAerialHandStartKey_ref(void) { return &kAerialHandStartKey; }
MSBD_INTERNAL void MSBDLegCore_DMAerialHandStart(UIView *stage, UIGestureRecognizer *g) { DMAerialHandStart(stage, g); }
MSBD_INTERNAL void MSBDLegCore_DMAerialLockedNote(UIView *stage) { DMAerialLockedNote(stage); }
MSBD_INTERNAL BOOL MSBDLegCore_DMAerialPanBefore(UIView *stage, UIPanGestureRecognizer *g) { return DMAerialPanBefore(stage, g); }
MSBD_INTERNAL void MSBDLegCore_DMAerialGestureAfter(UIView *stage, UIGestureRecognizer *g, BOOL wasPan) { DMAerialGestureAfter(stage, g, wasPan); }
MSBD_INTERNAL NSString *MSBDLegCore_DMCCStyleSwitchText(NSString *how) { return DMCCStyleSwitchText(how); }
MSBD_INTERNAL NSString *MSBDLegCore_DMBannerStyleSwitchText(NSString *how) { return DMBannerStyleSwitchText(how); }
MSBD_INTERNAL BOOL MSBDLegCore_DMHasWindowFor(NSString *bundleID) { return DMHasWindowFor(bundleID); }
MSBD_INTERNAL BOOL MSBDLegCore_DMSpotlightShown(void) { return DMSpotlightShown(); }
MSBD_INTERNAL __typeof__(gOverlay) *MSBDLegCore_gOverlay_ref(void) { return &gOverlay; }
MSBD_INTERNAL long MSBDLegCore_DMRealInterfaceOrientation(void) { return DMRealInterfaceOrientation(); }
MSBD_INTERNAL void MSBDLegCore_DMSwitcherEnvCloseMenus(long long mode) { DMSwitcherEnvCloseMenus(mode); }
MSBD_INTERNAL UIUserInterfaceStyle MSBDLegCore_DMSystemInterfaceStyle(void) { return DMSystemInterfaceStyle(); }
MSBD_INTERNAL NSSet<NSString *> *MSBDLegCore_DMLiveRunningBundleIDs(void) { return DMLiveRunningBundleIDs(); }
MSBD_INTERNAL void MSBDLegCore_DMLaunchIntoTile(NSString *bundleID, CGRect frame) { DMLaunchIntoTile(bundleID, frame); }
MSBD_INTERNAL void MSBDLegCore_DMDesktopTypingSwitcherEvent(long long mode) { DMDesktopTypingSwitcherEvent(mode); }
MSBD_INTERNAL void MSBDLegCore_DMPromptForSide(UIView *stage, NSString *newBundle, NSString *leftBundle, NSString *rightBundle) { DMPromptForSide(stage, newBundle, leftBundle, rightBundle); }
MSBD_INTERNAL void MSBDLegCore_DMPromptBeforeLaunch(NSString *newBundle, NSString *leftBundle, NSString *rightBundle, void (^launch)(CGRect frame)) { DMPromptBeforeLaunch(newBundle, leftBundle, rightBundle, launch); }
MSBD_INTERNAL __typeof__(gShowWindowButtons) *MSBDLegCore_gShowWindowButtons_ref(void) { return &gShowWindowButtons; }
MSBD_INTERNAL BOOL MSBDLegCore_DMTopEdgeTitleBarTouch(UITouch *t) { return DMTopEdgeTitleBarTouch(t); }
MSBD_INTERNAL __typeof__(kA5AttachedKey) *MSBDLegCore_kA5AttachedKey_ref(void) { return &kA5AttachedKey; }
MSBD_INTERNAL __typeof__(kA5GestureKey) *MSBDLegCore_kA5GestureKey_ref(void) { return &kA5GestureKey; }
MSBD_INTERNAL __typeof__(kA5SeenKey) *MSBDLegCore_kA5SeenKey_ref(void) { return &kA5SeenKey; }
MSBD_INTERNAL __typeof__(gA5Bundles) *MSBDLegCore_gA5Bundles_ref(void) { return &gA5Bundles; }
MSBD_INTERNAL __typeof__(kA5RimKey) *MSBDLegCore_kA5RimKey_ref(void) { return &kA5RimKey; }
MSBD_INTERNAL __typeof__(kA5ChromeKey) *MSBDLegCore_kA5ChromeKey_ref(void) { return &kA5ChromeKey; }
MSBD_INTERNAL __typeof__(kA5GripBLKey) *MSBDLegCore_kA5GripBLKey_ref(void) { return &kA5GripBLKey; }
MSBD_INTERNAL __typeof__(kA5GripBRKey) *MSBDLegCore_kA5GripBRKey_ref(void) { return &kA5GripBRKey; }
MSBD_INTERNAL __typeof__(kA5VeilKey) *MSBDLegCore_kA5VeilKey_ref(void) { return &kA5VeilKey; }
MSBD_INTERNAL __typeof__(gA5Rewrites) *MSBDLegCore_gA5Rewrites_ref(void) { return &gA5Rewrites; }
MSBD_INTERNAL void MSBDLegCore_DMA5Set(UIView *v, BOOL hidden, CGFloat alpha) { DMA5Set(v, hidden, alpha); }
MSBD_INTERNAL BOOL MSBDLegCore_DMA5ViewCovered(UIView *stage, UIView *v) { return DMA5ViewCovered(stage, v); }
MSBD_INTERNAL BOOL MSBDLegCore_DMWelcomePref(CFStringRef key) { return DMWelcomePref(key); }
MSBD_INTERNAL void MSBDLegCore_DMWelcomeSetPref(CFStringRef key, CFPropertyListRef value) { DMWelcomeSetPref(key, value); }
MSBD_INTERNAL void MSBDLegCore_DMWelcomeDismissForLock(void) { DMWelcomeDismissForLock(); }
MSBD_INTERNAL BOOL MSBDLegCore_DMCoverSheetShown(void) { return DMCoverSheetShown(); }
MSBD_INTERNAL CGFloat MSBDLegCore_DMTopLimit(void) { return DMTopLimit(); }
MSBD_INTERNAL CGFloat MSBDLegCore_DMAutoHideTitleShiftOf(UIView *stage) { return DMAutoHideTitleShiftOf(stage); }
MSBD_INTERNAL void MSBDLegCore_DMAutoHideBeforeRetile(void) { DMAutoHideBeforeRetile(); }
MSBD_INTERNAL void MSBDLegCore_DMAutoHideAfterRetile(void) { DMAutoHideAfterRetile(); }
MSBD_INTERNAL CGFloat MSBDLegCore_DMAutoHideShiftOf(UIView *stage) { return DMAutoHideShiftOf(stage); }
MSBD_INTERNAL NSString *MSBDLegCore_DMSMStatePath(void) { return DMSMStatePath(); }
MSBD_INTERNAL void MSBDLegCore_DMSMStateWrite(void) { DMSMStateWrite(); }
MSBD_INTERNAL void MSBDLegCore_DMSMMinimizedLook(void) { DMSMMinimizedLook(); }
MSBD_INTERNAL void MSBDLegCore_DMSMSeenLook(BOOL now) { DMSMSeenLook(now); }
MSBD_INTERNAL void MSBDLegCore_DMSMClosedLook(NSString *app) { DMSMClosedLook(app); }
MSBD_INTERNAL void MSBDLegCore_DMSMClosedPlaceForgetApp(NSString *bundle, NSString *why) { DMSMClosedPlaceForgetApp(bundle, why); }
MSBD_INTERNAL UIView *MSBDLegCore_DMSMDockIconViewFor(NSString *bundle) { return DMSMDockIconViewFor(bundle); }
MSBD_INTERNAL UIView *MSBDLegCore_DMSMDockViewForTarget(void) { return DMSMDockViewForTarget(); }
MSBD_INTERNAL id MSBDLegCore_DMSMStageOf(NSString *key) { return DMSMStageOf(key); }
MSBD_INTERNAL id MSBDLegCore_DMSMShownMainStage(void) { return DMSMShownMainStage(); }
MSBD_INTERNAL NSString *MSBDLegCore_DMSMItemKey(id item) { return DMSMItemKey(item); }
MSBD_INTERNAL id MSBDLegCore_DMSMItemFor(id stage, NSString *key, id *attrsOut) { return DMSMItemFor(stage, key, attrsOut); }
MSBD_INTERNAL void MSBDLegCore_DMSMFitHiddenStages(id onScreen, NSDictionary<NSString *, NSString *> *layouts, NSDictionary<NSString *, NSDictionary *> *places) { DMSMFitHiddenStages(onScreen, layouts, places); }
MSBD_INTERNAL BOOL MSBDLegCore_DMSMSetFullScreenInStage(NSString *key, BOOL front) { return DMSMSetFullScreenInStage(key, front); }
MSBD_INTERNAL BOOL MSBDLegCore_DMSMAttrsFullScreen(id attrs) { return DMSMAttrsFullScreen(attrs); }
MSBD_INTERNAL BOOL MSBDLegCore_DMSMPreZoomHas(NSString *key) { return DMSMPreZoomHas(key); }
MSBD_INTERNAL NSString *MSBDLegCore_DMSMFullScreenBundle(void) { return DMSMFullScreenBundle(); }
MSBD_INTERNAL BOOL MSBDLegCore_DMSMFrontIsFullScreen(void) { return DMSMFrontIsFullScreen(); }
MSBD_INTERNAL void MSBDLegCore_DMSMBarsForEnvironment(long long mode) { DMSMBarsForEnvironment(mode); }
MSBD_INTERNAL NSArray<NSString *> *MSBDLegCore_DMSMWindowKeys(void) { return DMSMWindowKeys(); }
MSBD_INTERNAL id MSBDLegCore_DMSMWorkingStage(void) { return DMSMWorkingStage(); }
MSBD_INTERNAL id MSBDLegCore_DMSMIPadStageShown(void) { return DMSMIPadStageShown(); }
MSBD_INTERNAL id MSBDLegCore_DMSMStageDisplayIdentity(id stage) { return DMSMStageDisplayIdentity(stage); }
MSBD_INTERNAL BOOL MSBDLegCore_DMSMIsMainIdentity(id identity) { return DMSMIsMainIdentity(identity); }
MSBD_INTERNAL NSDictionary<NSString *, NSValue *> *MSBDLegCore_DMSMOpenWindowFrames(void) { return DMSMOpenWindowFrames(); }
MSBD_INTERNAL CGRect MSBDLegCore_DMSMUsableAreaForIdentity(id identity, CGSize *screenOut) { return DMSMUsableAreaForIdentity(identity, screenOut); }
MSBD_INTERNAL BOOL MSBDLegCore_DMSMApplyLayouts(NSDictionary<NSString *, NSString *> *keyToLayout) { return DMSMApplyLayouts(keyToLayout); }
MSBD_INTERNAL BOOL MSBDLegCore_DMSMApplyPlacesMarkedIn(NSDictionary<NSString *, id> *bundleToLayout, id stage, NSSet<NSString *> *placedByUser) { return DMSMApplyPlacesMarkedIn(bundleToLayout, stage, placedByUser); }
MSBD_INTERNAL BOOL MSBDLegCore_DMSMWorkspaceBusy(void) { return DMSMWorkspaceBusy(); }
MSBD_INTERNAL void MSBDLegCore_DMSMBarsSettleSoon(NSString *why) { DMSMBarsSettleSoon(why); }
MSBD_INTERNAL BOOL MSBDLegCore_DMSMTurnSettling(void) { return DMSMTurnSettling(); }
MSBD_INTERNAL void MSBDLegCore_DMSMSpreadFit(int tries) { DMSMSpreadFit(tries); }
MSBD_INTERNAL BOOL MSBDLegCore_DMSMDeskIsFaded(void) { return DMSMDeskIsFaded(); }
MSBD_INTERNAL void MSBDLegCore_DMSMDeskSyncFade(void) { DMSMDeskSyncFade(); }
MSBD_INTERNAL void MSBDLegCore_DMSMCardsSwitcherEnv(long long mode) { DMSMCardsSwitcherEnv(mode); }
MSBD_INTERNAL void MSBDLegCore_DMSMHookBottomInsets17(void) { DMSMHookBottomInsets17(); }
MSBD_INTERNAL void MSBDLegCore_DMDockNotePositionResetForBarSync(void) { DMDockNotePositionResetForBarSync(); }
MSBD_INTERNAL void MSBDLegCore_DMTitleTapAttach(UIView *bar, int kind) { DMTitleTapAttach(bar, kind); }
MSBD_INTERNAL void MSBDLegCore_DMEngineRaise(UIView *stage, NSString *why) { DMEngineRaise(stage, why); }
MSBD_INTERNAL NSString *MSBDLegCore_DMPinStageKeyForBundle(NSString *bundle) { return DMPinStageKeyForBundle(bundle); }
MSBD_INTERNAL void MSBDLegCore_DMPinSyncBarButton(UIView *bar, NSString *pinKey, BOOL lightsOnRight, BOOL activeLook) { DMPinSyncBarButton(bar, pinKey, lightsOnRight, activeLook); }
MSBD_INTERNAL void MSBDLegCore_DMPinSyncAerial5Stage(UIView *stage, CGRect lightsFrame, BOOL hide) { DMPinSyncAerial5Stage(stage, lightsFrame, hide); }
MSBD_INTERNAL BOOL MSBDLegCore_DMWindowPinHasVisibleStageOnEngine(void) { return DMWindowPinHasVisibleStageOnEngine(); }
MSBD_INTERNAL UIView *MSBDLegCore_DMWindowPinActiveStage(UIView *top) { return DMWindowPinActiveStage(top); }
MSBD_INTERNAL void MSBDLegCore_DMWindowPinApplyZetsuLevels(NSArray<UIWindow *> *ordered, CGFloat unpinnedTop) { DMWindowPinApplyZetsuLevels(ordered, unpinnedTop); }
MSBD_INTERNAL BOOL MSBDLegCore_DMShowResizeHandlesForStage(UIView *w) { return DMShowResizeHandlesForStage(w); }
MSBD_INTERNAL UIView *MSBDLegCore_DMKeepCoveredActive(UIView *top) { return DMKeepCoveredActive(top); }
MSBD_INTERNAL void MSBDLegCore_DMKeepCoveredByHand(UIView *v) { DMKeepCoveredByHand(v); }
