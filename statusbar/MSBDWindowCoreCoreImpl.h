// MSBDWindowCoreCoreImpl.h -- included at the end of StatusBar.x only: the hidden trampolines MSBDWindowCoreCore.h declares.
// (behaviour-preserving mechanical move, Wave 2 M07)
#pragma once
#include "MSBDWindowCoreCore.h"

MSBD_INTERNAL BOOL MSBDWinCore_DMButtonPointerEffects(void) { return DMButtonPointerEffects(); }
MSBD_INTERNAL __typeof__(gDMDockPosition) *MSBDWinCore_gDMDockPosition_ref(void) { return &gDMDockPosition; }
MSBD_INTERNAL __typeof__(gDMWindowsRoomPending) *MSBDWinCore_gDMWindowsRoomPending_ref(void) { return &gDMWindowsRoomPending; }
MSBD_INTERNAL __typeof__(gSMIPadDesktopScope) *MSBDWinCore_gSMIPadDesktopScope_ref(void) { return &gSMIPadDesktopScope; }
MSBD_INTERNAL __typeof__(gDMBarSize) *MSBDWinCore_gDMBarSize_ref(void) { return &gDMBarSize; }
MSBD_INTERNAL CGFloat MSBDWinCore_DMTVBarHeight(void) { return DMTVBarHeight(); }
MSBD_INTERNAL __typeof__(kLightDot) *MSBDWinCore_kLightDot_ref(void) { return &kLightDot; }
MSBD_INTERNAL __typeof__(kMilkyWayCorner) *MSBDWinCore_kMilkyWayCorner_ref(void) { return &kMilkyWayCorner; }
MSBD_INTERNAL __typeof__(gCopies) *MSBDWinCore_gCopies_ref(void) { return &gCopies; }
MSBD_INTERNAL __typeof__(kWinLabelKey) *MSBDWinCore_kWinLabelKey_ref(void) { return &kWinLabelKey; }
MSBD_INTERNAL __typeof__(kWinPillKey) *MSBDWinCore_kWinPillKey_ref(void) { return &kWinPillKey; }
MSBD_INTERNAL BOOL MSBDWinCore_DMBarRTL(UIView *v) { return DMBarRTL(v); }
MSBD_INTERNAL BOOL MSBDWinCore_DMDesktopTypingNow(void) { return DMDesktopTypingNow(); }
MSBD_INTERNAL __typeof__(gSidePromptCtx) *MSBDWinCore_gSidePromptCtx_ref(void) { return &gSidePromptCtx; }
MSBD_INTERNAL __typeof__(gSMFitSlots) *MSBDWinCore_gSMFitSlots_ref(void) { return &gSMFitSlots; }
MSBD_INTERNAL __typeof__(gSMFreeWindows) *MSBDWinCore_gSMFreeWindows_ref(void) { return &gSMFreeWindows; }
MSBD_INTERNAL __typeof__(gSMFitLoose) *MSBDWinCore_gSMFitLoose_ref(void) { return &gSMFitLoose; }
MSBD_INTERNAL __typeof__(gSMBehindDock) *MSBDWinCore_gSMBehindDock_ref(void) { return &gSMBehindDock; }
MSBD_INTERNAL __typeof__(kSMBarH) *MSBDWinCore_kSMBarH_ref(void) { return &kSMBarH; }
MSBD_INTERNAL __typeof__(kSMBarKey) *MSBDWinCore_kSMBarKey_ref(void) { return &kSMBarKey; }
MSBD_INTERNAL __typeof__(gDMSnapHits) *MSBDWinCore_gDMSnapHits_ref(void) { return &gDMSnapHits; }
MSBD_INTERNAL __typeof__(gDMSnapMisses) *MSBDWinCore_gDMSnapMisses_ref(void) { return &gDMSnapMisses; }
MSBD_INTERNAL __typeof__(gDMSnapWinHits) *MSBDWinCore_gDMSnapWinHits_ref(void) { return &gDMSnapWinHits; }
MSBD_INTERNAL __typeof__(gDMSnapWinMisses) *MSBDWinCore_gDMSnapWinMisses_ref(void) { return &gDMSnapWinMisses; }
MSBD_INTERNAL __typeof__(gDMScreenOff) *MSBDWinCore_gDMScreenOff_ref(void) { return &gDMScreenOff; }
MSBD_INTERNAL void MSBDWinCore_DMGateTimer(NSTimer *t) { DMGateTimer(t); }
MSBD_INTERNAL __typeof__(gDMOffSinceBack) *MSBDWinCore_gDMOffSinceBack_ref(void) { return &gDMOffSinceBack; }
MSBD_INTERNAL __typeof__(gStockBar) *MSBDWinCore_gStockBar_ref(void) { return &gStockBar; }
MSBD_INTERNAL __typeof__(gKbBarOnly) *MSBDWinCore_gKbBarOnly_ref(void) { return &gKbBarOnly; }
MSBD_INTERNAL CGRect MSBDWinCore_MSBDKeyboardNoteOnScreen(CGRect f, CGRect g, CGSize screen) { return MSBDKeyboardNoteOnScreen(f, g, screen); }
MSBD_INTERNAL bool MSBDWinCore_MSBDOwnBarUnderDockFloor(bool hardwareKeyboard, double barH, double barLevel, double floorLevel) { return MSBDOwnBarUnderDockFloor(hardwareKeyboard, barH, barLevel, floorLevel); }
MSBD_INTERNAL double MSBDWinCore_MSBDKeyboardPillMeasure(double ownH, double remoteH) { return MSBDKeyboardPillMeasure(ownH, remoteH); }
MSBD_INTERNAL double MSBDWinCore_MSBDKeyboardHostShownHeight(CGRect onScreen, double hostFrameH, bool wholeHost, bool viewHidden, double viewAlpha, bool winHidden) { return MSBDKeyboardHostShownHeight(onScreen, hostFrameH, wholeHost, viewHidden, viewAlpha, winHidden); }
MSBD_INTERNAL CGRect MSBDWinCore_MSBDWindowCenterIn(CGRect u, CGSize screen, double top) { return MSBDWindowCenterIn(u, screen, top); }
MSBD_INTERNAL CGRect MSBDWinCore_MSBDWindowShareIn(CGRect u, double fw, double fh) { return MSBDWindowShareIn(u, fw, fh); }
MSBD_INTERNAL CGRect MSBDWinCore_MSBDWindowSizeShapeIn(int size, CGRect u, CGSize screen, double top) { return MSBDWindowSizeShapeIn(size, u, screen, top); }
MSBD_INTERNAL CGRect MSBDWinCore_MSBDWindowSizeFrameIn(int size, CGRect u, CGSize screen, double top, CGSize min) { return MSBDWindowSizeFrameIn(size, u, screen, top, min); }
MSBD_INTERNAL double MSBDWinCore_MSBDWindowOverlap(CGRect a, CGRect b) { return MSBDWindowOverlap(a, b); }
MSBD_INTERNAL bool MSBDWinCore_MSBDAppSizeValid(int s) { return MSBDAppSizeValid(s); }
#if DEBUG
MSBD_INTERNAL const char *MSBDWinCore_MSBDAppSizeName(int s) { return MSBDAppSizeName(s); }
#endif
MSBD_INTERNAL CFDictionaryRef MSBDWinCore_MSBDAppSizesRead(CFTypeRef stored, int *bad, int *over, CFTypeID *wrongType) { return MSBDAppSizesRead(stored, bad, over, wrongType); }
MSBD_INTERNAL int MSBDWinCore_MSBDAppSizeIn(CFDictionaryRef table, CFStringRef bundle) { return MSBDAppSizeIn(table, bundle); }
MSBD_INTERNAL int MSBDWinCore_MSBDOpeningSize(int app, int windowSize, bool fillOn) { return MSBDOpeningSize(app, windowSize, fillOn); }
MSBD_INTERNAL bool MSBDWinCore_MSBDOpensFree(int app, bool fillOn, bool ownPlace, bool askedFor) { return MSBDOpensFree(app, fillOn, ownPlace, askedFor); }
MSBD_INTERNAL CGRect MSBDWinCore_MSBDWindowPhoneIn(CGRect u, double bar, CGSize min) { return MSBDWindowPhoneIn(u, bar, min); }
MSBD_INTERNAL CFArrayRef MSBDWinCore_MSBDAppSizesToForget(bool baselineSet, CFDictionaryRef before, CFDictionaryRef after) { return MSBDAppSizesToForget(baselineSet, before, after); }
MSBD_INTERNAL CGRect MSBDWinCore_MSBDFitQuestionPanel(CGRect window) { return MSBDFitQuestionPanel(window); }
MSBD_INTERNAL CGFloat MSBDWinCore_MSBDFitQuestionTitleY(CGRect fill) { return MSBDFitQuestionTitleY(fill); }
MSBD_INTERNAL void MSBDWinCore_DMTitleRecordHandEnded(UIView *v, UIGestureRecognizerState s) { DMTitleRecordHandEnded(v, s); }
MSBD_INTERNAL CGRect MSBDWinCore_MSBDSnapFrame(CGRect f, unsigned how, const CGRect *others, int n, CGRect area, CGFloat gap, CGFloat dist, CGSize minSize, MSBDSnapWhy *why) { return MSBDSnapFrame(f, how, others, n, area, gap, dist, minSize, why); }
#if DEBUG
MSBD_INTERNAL const char *MSBDWinCore_MSBDSnapWhyText(int k) { return MSBDSnapWhyText(k); }
#endif
MSBD_INTERNAL int MSBDWinCore_MSBDDockPositionFromString(const char *s) { return MSBDDockPositionFromString(s); }
MSBD_INTERNAL int MSBDWinCore_MSBDDockSideFor(int position, double width, double height) { return MSBDDockSideFor(position, width, height); }
MSBD_INTERNAL double MSBDWinCore_MSBDDockSideStripOf(CGRect platter, CGSize screen, int side) { return MSBDDockSideStripOf(platter, screen, side); }
MSBD_INTERNAL double MSBDWinCore_MSBDDockSideStripStep(MSBDDockStripState *st, double measured, double now, double fallback, int *event, double *was) { return MSBDDockSideStripStep(st, measured, now, fallback, event, was); }
MSBD_INTERNAL CGRect MSBDWinCore_MSBDDockSideDesktop(CGSize screen, int side, double strip, double top) { return MSBDDockSideDesktop(screen, side, strip, top); }
MSBD_INTERNAL double MSBDWinCore_MSBDDockSideTitleX(double seam, double width, double screenWidth, double margin) { return MSBDDockSideTitleX(seam, width, screenWidth, margin); }
MSBD_INTERNAL CGRect MSBDWinCore_MSBDDockSideKeepOut(CGRect f, CGRect area, unsigned how) { return MSBDDockSideKeepOut(f, area, how); }
MSBD_INTERNAL int MSBDWinCore_MSBDAutoHideStored(int isBool, int value) { return MSBDAutoHideStored(isBool, value); }
MSBD_INTERNAL int MSBDWinCore_MSBDAutoHideOn(int ours) { return MSBDAutoHideOn(ours); }
MSBD_INTERNAL int MSBDWinCore_MSBDAutoHideSync(int ours, int apple, int synced) { return MSBDAutoHideSync(ours, apple, synced); }
MSBD_INTERNAL int MSBDWinCore_MSBDAutoHideSyncedNow(int synced, int then, int now) { return MSBDAutoHideSyncedNow(synced, then, now); }
MSBD_INTERNAL int MSBDWinCore_MSBDAutoHideSyncedValue(int ours, int apple, int step, int appleAfter) { return MSBDAutoHideSyncedValue(ours, apple, step, appleAfter); }
MSBD_INTERNAL int MSBDWinCore_MSBDAutoHideTickFor(int ours) { return MSBDAutoHideTickFor(ours); }
MSBD_INTERNAL int MSBDWinCore_MSBDAutoHideWritesApple(int step, int ours, int refused) { return MSBDAutoHideWritesApple(step, ours, refused); }
MSBD_INTERNAL int MSBDWinCore_MSBDAutoHideRefused(int ours, int appleAfter) { return MSBDAutoHideRefused(ours, appleAfter); }
MSBD_INTERNAL int MSBDWinCore_MSBDAutoHideCanAct(int hooks) { return MSBDAutoHideCanAct(hooks); }
MSBD_INTERNAL int MSBDWinCore_MSBDRoomNowFrom(int loaded, int hides, int partOn, double processAge) { return MSBDRoomNowFrom(loaded, hides, partOn, processAge); }
MSBD_INTERNAL int MSBDWinCore_MSBDRoomAtStart(int saved, int now) { return MSBDRoomAtStart(saved, now); }
MSBD_INTERNAL int MSBDWinCore_MSBDRoomToSave(int pending, int now) { return MSBDRoomToSave(pending, now); }
MSBD_INTERNAL __typeof__(kMSBDTurnLayouts) *MSBDWinCore_kMSBDTurnLayouts_ref(void) { return &kMSBDTurnLayouts; }
MSBD_INTERNAL int MSBDWinCore_MSBDTurnLayoutIndex(CGRect f, const CGRect *layouts, int n, CGFloat tol) { return MSBDTurnLayoutIndex(f, layouts, n, tol); }
MSBD_INTERNAL int MSBDWinCore_MSBDTurnLayoutNamed(const char *name) { return MSBDTurnLayoutNamed(name); }
MSBD_INTERNAL CGRect MSBDWinCore_MSBDTurnPlaceFor(CGRect layoutNew, CGRect remembered, CGRect proportional, int *why) { return MSBDTurnPlaceFor(layoutNew, remembered, proportional, why); }
MSBD_INTERNAL int MSBDWinCore_MSBDTurnNoteIndex(CGRect f, int i, CGRect placed, CGFloat tol, bool *keep) { return MSBDTurnNoteIndex(f, i, placed, tol, keep); }
MSBD_INTERNAL CGRect MSBDWinCore_MSBDSpreadFrame(int i, int n, CGRect u, CGSize size) { return MSBDSpreadFrame(i, n, u, size); }
MSBD_INTERNAL CGRect MSBDWinCore_MSBDSavedFrameForEngine(CGRect f, bool savedStage, MSBDStageMargins savedM, bool nowStage, MSBDStageMargins nowM, bool *converted) { return MSBDSavedFrameForEngine(f, savedStage, savedM, nowStage, nowM, converted); }
MSBD_INTERNAL CGRect MSBDWinCore_MSBDFrameForApp(CGRect f, long o, CGFloat w, CGFloat h) { return MSBDFrameForApp(f, o, w, h); }
MSBD_INTERNAL CGRect MSBDWinCore_MSBDFrameOnScreen(CGRect f, long o, CGFloat w, CGFloat h) { return MSBDFrameOnScreen(f, o, w, h); }
MSBD_INTERNAL int MSBDWinCore_MSBDWindowFrameInDisplayTerms(CGRect f, long o, CGSize window) { return MSBDWindowFrameInDisplayTerms(f, o, window); }
MSBD_INTERNAL CGRect MSBDWinCore_MSBDWindowFrameFromDisplayTerms(CGRect f, long o, CGFloat w, CGFloat h) { return MSBDWindowFrameFromDisplayTerms(f, o, w, h); }
MSBD_INTERNAL double MSBDWinCore_MSBDStillAngle(long o, CGFloat nativeW, CGFloat nativeH) { return MSBDStillAngle(o, nativeW, nativeH); }
MSBD_INTERNAL int MSBDWinCore_MSBDStillQuarter(double angle) { return MSBDStillQuarter(angle); }
MSBD_INTERNAL __typeof__(gOwnBarUnderFloor) *MSBDWinCore_gOwnBarUnderFloor_ref(void) { return &gOwnBarUnderFloor; }
MSBD_INTERNAL id MSBDWinCore_DMCall(id obj, NSString *name) { return DMCall(obj, name); }
MSBD_INTERNAL id MSBDWinCore_DMCmdTabSelectedItem(id vc) { return DMCmdTabSelectedItem(vc); }
MSBD_INTERNAL id MSBDWinCore_DMSBManager(const char *cls) { return DMSBManager(cls); }
MSBD_INTERNAL NSString *MSBDWinCore_DMBoolStr(id obj, NSString *name) { return DMBoolStr(obj, name); }
MSBD_INTERNAL BOOL MSBDWinCore_DMControlCenterActive(void) { return DMControlCenterActive(); }
MSBD_INTERNAL BOOL MSBDWinCore_DMGARefuses(NSString *what) { return DMGARefuses(what); }
MSBD_INTERNAL BOOL MSBDWinCore_DMAppNeedsFullScreen(NSString *bundleID) { return DMAppNeedsFullScreen(bundleID); }
MSBD_INTERNAL int MSBDWinCore_DMAppMedusaFlagOnly(NSString *bundleID, NSString **why) { return DMAppMedusaFlagOnly(bundleID, why); }
MSBD_INTERNAL id MSBDWinCore_DMSwitcherController(void) { return DMSwitcherController(); }
MSBD_INTERNAL BOOL MSBDWinCore_DMWaitForContextMenu(NSString *key, dispatch_block_t again) { return DMWaitForContextMenu(key, again); }
MSBD_INTERNAL BOOL MSBDWinCore_DMStarting(void) { return DMStarting(); }
MSBD_INTERNAL __typeof__(gAerialNotWorking) *MSBDWinCore_gAerialNotWorking_ref(void) { return &gAerialNotWorking; }
MSBD_INTERNAL __typeof__(gAerialSeenWindow) *MSBDWinCore_gAerialSeenWindow_ref(void) { return &gAerialSeenWindow; }
MSBD_INTERNAL void MSBDWinCore_DMAerialMarkWorking(void) { DMAerialMarkWorking(); }
MSBD_INTERNAL void MSBDWinCore_DMAerialTrigger(NSString *bundleID, CGRect frame) { DMAerialTrigger(bundleID, frame); }
MSBD_INTERNAL BOOL MSBDWinCore_DMAerialInstalled(void) { return DMAerialInstalled(); }
MSBD_INTERNAL BOOL MSBDWinCore_DMAerialToggleOn(void) { return DMAerialToggleOn(); }
MSBD_INTERNAL __typeof__(gSMCheckOK) *MSBDWinCore_gSMCheckOK_ref(void) { return &gSMCheckOK; }
MSBD_INTERNAL NSString *MSBDWinCore_DMSMNormEncoding(const char *e) { return DMSMNormEncoding(e); }
MSBD_INTERNAL NSString *MSBDWinCore_DMSMSigOfMethod(Method m) { return DMSMSigOfMethod(m); }
MSBD_INTERNAL BOOL MSBDWinCore_DMSMSigOK(id obj, SEL sel, NSString *want, const char *what) { return DMSMSigOK(obj, sel, want, what); }
MSBD_INTERNAL NSString *MSBDWinCore_DMSMSigObj(void) { return DMSMSigObj(); }
MSBD_INTERNAL NSString *MSBDWinCore_DMSMSigObjObj(void) { return DMSMSigObjObj(); }
MSBD_INTERNAL long long MSBDWinCore_DMSMAttrTimeOr(id attrs, long long dflt) { return DMSMAttrTimeOr(attrs, dflt); }
MSBD_INTERNAL BOOL MSBDWinCore_DMSMIsStage(id s) { return DMSMIsStage(s); }
MSBD_INTERNAL NSDictionary *MSBDWinCore_DMSMStageItemsMap(id stage) { return DMSMStageItemsMap(stage); }
MSBD_INTERNAL NSString *MSBDWinCore_DMSMItemBundle(id item) { return DMSMItemBundle(item); }
MSBD_INTERNAL id MSBDWinCore_DMSMStageDisplayIdentity(id stage) { return DMSMStageDisplayIdentity(stage); }
MSBD_INTERNAL BOOL MSBDWinCore_DMSMCardIsFullSize(UIView *card) { return DMSMCardIsFullSize(card); }
MSBD_INTERNAL BOOL MSBDWinCore_DMSMStandInRun(void) { return DMSMStandInRun(); }
MSBD_INTERNAL BOOL MSBDWinCore_DMSMEngine(void) { return DMSMEngine(); }
MSBD_INTERNAL UIWindow *MSBDWinCore_DMStatusBarWindow(void) { return DMStatusBarWindow(); }
MSBD_INTERNAL void MSBDWinCore_DMCoverShow(void) { DMCoverShow(); }
MSBD_INTERNAL void MSBDWinCore_DMCoverShowFor(double hold) { DMCoverShowFor(hold); }
MSBD_INTERNAL void MSBDWinCore_DMCoverFadeOut(NSTimeInterval delay) { DMCoverFadeOut(delay); }
MSBD_INTERNAL UIView *MSBDWinCore_DMFindMilkyWayWindow(NSString *bundleID) { return DMFindMilkyWayWindow(bundleID); }
MSBD_INTERNAL void MSBDWinCore_DMWaitFor(BOOL (^condition)(void), int tries, void (^done)(BOOL ok)) { DMWaitFor(condition, tries, done); }
MSBD_INTERNAL __typeof__(gFlexResize) *MSBDWinCore_gFlexResize_ref(void) { return &gFlexResize; }
MSBD_INTERNAL __typeof__(gWindowsBehindApps) *MSBDWinCore_gWindowsBehindApps_ref(void) { return &gWindowsBehindApps; }
MSBD_INTERNAL __typeof__(gWindowsPinnedForward) *MSBDWinCore_gWindowsPinnedForward_ref(void) { return &gWindowsPinnedForward; }
MSBD_INTERNAL __typeof__(gFullScreenRaised) *MSBDWinCore_gFullScreenRaised_ref(void) { return &gFullScreenRaised; }
MSBD_INTERNAL __typeof__(gDockMenuOpen) *MSBDWinCore_gDockMenuOpen_ref(void) { return &gDockMenuOpen; }
MSBD_INTERNAL __typeof__(gDockMenuWindow) *MSBDWinCore_gDockMenuWindow_ref(void) { return &gDockMenuWindow; }
MSBD_INTERNAL __typeof__(gFullScreenActivatedBundle) *MSBDWinCore_gFullScreenActivatedBundle_ref(void) { return &gFullScreenActivatedBundle; }
MSBD_INTERNAL UIWindow *MSBDWinCore_DMMilkyWayLayer(void) { return DMMilkyWayLayer(); }
MSBD_INTERNAL BOOL MSBDWinCore_DMWindowMinimized(UIView *window) { return DMWindowMinimized(window); }
MSBD_INTERNAL __typeof__(kStageHiddenKey) *MSBDWinCore_kStageHiddenKey_ref(void) { return &kStageHiddenKey; }
MSBD_INTERNAL __typeof__(kMSWAwayKey) *MSBDWinCore_kMSWAwayKey_ref(void) { return &kMSWAwayKey; }
MSBD_INTERNAL __typeof__(gMSWAwayCount) *MSBDWinCore_gMSWAwayCount_ref(void) { return &gMSWAwayCount; }
MSBD_INTERNAL NSUInteger MSBDWinCore_DMVisibleWindowCount(void) { return DMVisibleWindowCount(); }
MSBD_INTERNAL void MSBDWinCore_DMSMMinimizeUnpinnedForHome(NSString *why) { DMSMMinimizeUnpinnedForHome(why); }
MSBD_INTERNAL BOOL MSBDWinCore_DMFullScreenAppInFront(void) { return DMFullScreenAppInFront(); }
MSBD_INTERNAL __typeof__(gSoftKeyboardH) *MSBDWinCore_gSoftKeyboardH_ref(void) { return &gSoftKeyboardH; }
MSBD_INTERNAL BOOL MSBDWinCore_DMFullScreenAppTyping(void) { return DMFullScreenAppTyping(); }
MSBD_INTERNAL CGFloat MSBDWinCore_DMDesiredWindowLevel(void) { return DMDesiredWindowLevel(); }
MSBD_INTERNAL UIWindow *MSBDWinCore_DMWindowLayer(void) { return DMWindowLayer(); }
MSBD_INTERNAL void MSBDWinCore_DMApplyWindowLevel(void) { DMApplyWindowLevel(); }
MSBD_INTERNAL __typeof__(gWindowsHiddenForLibrary) *MSBDWinCore_gWindowsHiddenForLibrary_ref(void) { return &gWindowsHiddenForLibrary; }
MSBD_INTERNAL __typeof__(gLibraryDismissing) *MSBDWinCore_gLibraryDismissing_ref(void) { return &gLibraryDismissing; }
MSBD_INTERNAL __typeof__(gLibraryDismissingAt) *MSBDWinCore_gLibraryDismissingAt_ref(void) { return &gLibraryDismissingAt; }
MSBD_INTERNAL BOOL MSBDWinCore_DMLibraryVisible(void) { return DMLibraryVisible(); }
MSBD_INTERNAL id MSBDWinCore_DMSwitcherDefaults(void) { return DMSwitcherDefaults(); }
MSBD_INTERNAL BOOL MSBDWinCore_DMSMStageManagerOnNow(void) { return DMSMStageManagerOnNow(); }
MSBD_INTERNAL void MSBDWinCore_DMSyncWindowsForLibraryBody(void) { DMSyncWindowsForLibraryBody(); }
MSBD_INTERNAL void MSBDWinCore_DMToggleWindowsForward(void) { DMToggleWindowsForward(); }
MSBD_INTERNAL BOOL MSBDWinCore_DMAnswerOpenOnceRunning(id block, NSString *bundleID) { return DMAnswerOpenOnceRunning(block, bundleID); }
MSBD_INTERNAL __typeof__(gForceFullScreenLaunch) *MSBDWinCore_gForceFullScreenLaunch_ref(void) { return &gForceFullScreenLaunch; }
MSBD_INTERNAL void MSBDWinCore_DMMinimizeWindow(UIView *window) { DMMinimizeWindow(window); }
MSBD_INTERNAL void MSBDWinCore_DMMinimizeStage(UIView *stage) { DMMinimizeStage(stage); }
MSBD_INTERNAL BOOL MSBDWinCore_DMSurfaceWindowForApp(NSString *bundleID) { return DMSurfaceWindowForApp(bundleID); }
MSBD_INTERNAL __typeof__(gIconTapLaunch) *MSBDWinCore_gIconTapLaunch_ref(void) { return &gIconTapLaunch; }
MSBD_INTERNAL __typeof__(gPendingWindowFrame) *MSBDWinCore_gPendingWindowFrame_ref(void) { return &gPendingWindowFrame; }
MSBD_INTERNAL __typeof__(gLastWindowFrames) *MSBDWinCore_gLastWindowFrames_ref(void) { return &gLastWindowFrames; }
MSBD_INTERNAL void MSBDWinCore_DMZetsuAskFrame(NSString *bundleID, CGRect frame) { DMZetsuAskFrame(bundleID, frame); }
MSBD_INTERNAL void MSBDWinCore_DMMilkyWayAskFrame(NSString *bundleID, CGRect frame) { DMMilkyWayAskFrame(bundleID, frame); }
MSBD_INTERNAL BOOL MSBDWinCore_DMEnlargeNewWindow(UIView *window) { return DMEnlargeNewWindow(window); }
MSBD_INTERNAL void MSBDWinCore_DMShrinkCoverInto(UIView *window) { DMShrinkCoverInto(window); }
MSBD_INTERNAL NSArray<UIWindow *> *MSBDWinCore_DMZetsuWindows(void) { return DMZetsuWindows(); }
MSBD_INTERNAL NSString *MSBDWinCore_DMZetsuWindowBundle(UIWindow *w) { return DMZetsuWindowBundle(w); }
MSBD_INTERNAL NSArray<UIWindow *> *MSBDWinCore_DMZetsuAllWindows(void) { return DMZetsuAllWindows(); }
MSBD_INTERNAL BOOL MSBDWinCore_DMZetsuInstalled(void) { return DMZetsuInstalled(); }
MSBD_INTERNAL BOOL MSBDWinCore_DMZetsuCannotHost(NSString *bundleID) { return DMZetsuCannotHost(bundleID); }
MSBD_INTERNAL void MSBDWinCore_DMZetsuLaunch(NSString *bundleID) { DMZetsuLaunch(bundleID); }
MSBD_INTERNAL __typeof__(kZetsuFrontLevel) *MSBDWinCore_kZetsuFrontLevel_ref(void) { return &kZetsuFrontLevel; }
MSBD_INTERNAL __typeof__(kZetsuLevelKey) *MSBDWinCore_kZetsuLevelKey_ref(void) { return &kZetsuLevelKey; }
MSBD_INTERNAL __typeof__(kZetsuAdoptedKey) *MSBDWinCore_kZetsuAdoptedKey_ref(void) { return &kZetsuAdoptedKey; }
MSBD_INTERNAL __typeof__(kZetsuAdoptTimeKey) *MSBDWinCore_kZetsuAdoptTimeKey_ref(void) { return &kZetsuAdoptTimeKey; }
MSBD_INTERNAL BOOL MSBDWinCore_DMIsZetsuWindow(id v) { return DMIsZetsuWindow(v); }
MSBD_INTERNAL id MSBDWinCore_DMZetsuController(UIWindow *w) { return DMZetsuController(w); }
MSBD_INTERNAL UIWindow *MSBDWinCore_DMZetsuWindowFor(NSString *bundleID) { return DMZetsuWindowFor(bundleID); }
MSBD_INTERNAL NSArray<UIWindow *> *MSBDWinCore_DMZetsuOrdered(void) { return DMZetsuOrdered(); }
MSBD_INTERNAL void MSBDWinCore_DMZetsuApplyLevels(void) { DMZetsuApplyLevels(); }
MSBD_INTERNAL void MSBDWinCore_DMZetsuSurface(UIWindow *w) { DMZetsuSurface(w); }
MSBD_INTERNAL void MSBDWinCore_DMZetsuRaise(UIWindow *w) { DMZetsuRaise(w); }
MSBD_INTERNAL __typeof__(gZetsuFlexFrames) *MSBDWinCore_gZetsuFlexFrames_ref(void) { return &gZetsuFlexFrames; }
MSBD_INTERNAL __typeof__(gSceneFullOrientation) *MSBDWinCore_gSceneFullOrientation_ref(void) { return &gSceneFullOrientation; }
MSBD_INTERNAL __typeof__(gNextSceneFrameDone) *MSBDWinCore_gNextSceneFrameDone_ref(void) { return &gNextSceneFrameDone; }
MSBD_INTERNAL __typeof__(gA5PicStages) *MSBDWinCore_gA5PicStages_ref(void) { return &gA5PicStages; }
MSBD_INTERNAL void MSBDWinCore_DMZetsuFixScale(UIWindow *w) { DMZetsuFixScale(w); }
MSBD_INTERNAL void MSBDWinCore_DMZetsuMove(UIWindow *w, CGRect target, BOOL animated, void (^done)(void)) { DMZetsuMove(w, target, animated, done); }
MSBD_INTERNAL void MSBDWinCore_DMZetsuClose(UIWindow *w) { DMZetsuClose(w); }
MSBD_INTERNAL __typeof__(kZetsuGripLKey) *MSBDWinCore_kZetsuGripLKey_ref(void) { return &kZetsuGripLKey; }
MSBD_INTERNAL __typeof__(kZetsuGripRKey) *MSBDWinCore_kZetsuGripRKey_ref(void) { return &kZetsuGripRKey; }
MSBD_INTERNAL __typeof__(gDMDockGen) *MSBDWinCore_gDMDockGen_ref(void) { return &gDMDockGen; }
MSBD_INTERNAL __typeof__(gDMDockPlaceGen) *MSBDWinCore_gDMDockPlaceGen_ref(void) { return &gDMDockPlaceGen; }
MSBD_INTERNAL SBApplication *MSBDWinCore_DMActiveApp(void) { return DMActiveApp(); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDWinCore_DMNoPasscodeSet(void) { return DMNoPasscodeSet(); }
#endif
MSBD_INTERNAL BOOL MSBDWinCore_DMLockUp(id mgr) { return DMLockUp(mgr); }
MSBD_INTERNAL __typeof__(gDMTouchWatchArm) *MSBDWinCore_gDMTouchWatchArm_ref(void) { return &gDMTouchWatchArm; }
MSBD_INTERNAL __typeof__(gDMTouchWatchWhy) *MSBDWinCore_gDMTouchWatchWhy_ref(void) { return &gDMTouchWatchWhy; }
MSBD_INTERNAL __typeof__(kFitSizeKey) *MSBDWinCore_kFitSizeKey_ref(void) { return &kFitSizeKey; }
MSBD_INTERNAL void MSBDWinCore_DMShowMilkyWayVeil(UIView *window) { DMShowMilkyWayVeil(window); }
MSBD_INTERNAL UIWindow *MSBDWinCore_DMAerialWindow(void) { return DMAerialWindow(); }
MSBD_INTERNAL void MSBDWinCore_DMCollectStages(UIView *v, int depth, NSMutableArray *out) { DMCollectStages(v, depth, out); }
MSBD_INTERNAL __typeof__(gA5Insets) *MSBDWinCore_gA5Insets_ref(void) { return &gA5Insets; }
MSBD_INTERNAL BOOL MSBDWinCore_DMA5MacGeometry(void) { return DMA5MacGeometry(); }
MSBD_INTERNAL CGRect MSBDWinCore_DMA5StageFromWindow(CGRect r) { return DMA5StageFromWindow(r); }
MSBD_INTERNAL CGRect MSBDWinCore_DMA5WindowFromStage(CGRect f) { return DMA5WindowFromStage(f); }
MSBD_INTERNAL CGSize MSBDWinCore_DMEngineWindowMin(void) { return DMEngineWindowMin(); }
MSBD_INTERNAL CGFloat MSBDWinCore_DMSpringBoardDockHeight(void) { return DMSpringBoardDockHeight(); }
MSBD_INTERNAL NSDictionary<NSString *, NSString *> *MSBDWinCore_DMSMLayoutsNow(void) { return DMSMLayoutsNow(); }
MSBD_INTERNAL __typeof__(gSMTurnPlaced) *MSBDWinCore_gSMTurnPlaced_ref(void) { return &gSMTurnPlaced; }
MSBD_INTERNAL NSMutableDictionary<NSString *, NSString *> *MSBDWinCore_DMSMTurnLayouts(void) { return DMSMTurnLayouts(); }
MSBD_INTERNAL BOOL MSBDWinCore_DMSMSpotlightHolds(void) { return DMSMSpotlightHolds(); }
MSBD_INTERNAL __typeof__(kStageBarHeight) *MSBDWinCore_kStageBarHeight_ref(void) { return &kStageBarHeight; }
MSBD_INTERNAL __typeof__(kStageGripBLKey) *MSBDWinCore_kStageGripBLKey_ref(void) { return &kStageGripBLKey; }
MSBD_INTERNAL __typeof__(kStageGripBRKey) *MSBDWinCore_kStageGripBRKey_ref(void) { return &kStageGripBRKey; }
MSBD_INTERNAL __typeof__(kStageClosingKey) *MSBDWinCore_kStageClosingKey_ref(void) { return &kStageClosingKey; }
MSBD_INTERNAL __typeof__(kStageGoingFullKey) *MSBDWinCore_kStageGoingFullKey_ref(void) { return &kStageGoingFullKey; }
MSBD_INTERNAL __typeof__(gFSFitBundle) *MSBDWinCore_gFSFitBundle_ref(void) { return &gFSFitBundle; }
MSBD_INTERNAL __typeof__(gFSFitLeft) *MSBDWinCore_gFSFitLeft_ref(void) { return &gFSFitLeft; }
MSBD_INTERNAL void MSBDWinCore_DMFitForgetFullScreenTile(NSString *bundleID, NSString *why) { DMFitForgetFullScreenTile(bundleID, why); }
MSBD_INTERNAL void MSBDWinCore_DMFitForgetFullScreenWayBack(NSString *bundleID, NSString *why) { DMFitForgetFullScreenWayBack(bundleID, why); }
MSBD_INTERNAL void MSBDWinCore_DMFitFullScreenBackFree(NSString *bundleID) { DMFitFullScreenBackFree(bundleID); }
MSBD_INTERNAL void MSBDWinCore_DMFitRejoinAfterFullScreen(NSString *bundleID) { DMFitRejoinAfterFullScreen(bundleID); }
MSBD_INTERNAL UIView *MSBDWinCore_DMStageInnerView(UIView *stage) { return DMStageInnerView(stage); }
MSBD_INTERNAL __typeof__(kStageIntentKey) *MSBDWinCore_kStageIntentKey_ref(void) { return &kStageIntentKey; }
MSBD_INTERNAL __typeof__(kStageEnteringKey) *MSBDWinCore_kStageEnteringKey_ref(void) { return &kStageEnteringKey; }
MSBD_INTERNAL __typeof__(gStageFrameBypass) *MSBDWinCore_gStageFrameBypass_ref(void) { return &gStageFrameBypass; }
MSBD_INTERNAL __typeof__(gPreSide) *MSBDWinCore_gPreSide_ref(void) { return &gPreSide; }
MSBD_INTERNAL __typeof__(gPreSideBundle) *MSBDWinCore_gPreSideBundle_ref(void) { return &gPreSideBundle; }
MSBD_INTERNAL __typeof__(gPreSideUntil) *MSBDWinCore_gPreSideUntil_ref(void) { return &gPreSideUntil; }
MSBD_INTERNAL __typeof__(gPreSideFrame) *MSBDWinCore_gPreSideFrame_ref(void) { return &gPreSideFrame; }
MSBD_INTERNAL void MSBDWinCore_DMApplyGroupSlots(UIView *fresh) { DMApplyGroupSlots(fresh); }
MSBD_INTERNAL CGRect MSBDWinCore_DMSideChoiceFrame(NSString *newBundle, NSString *leftBundle, NSString *rightBundle, NSString *side) { return DMSideChoiceFrame(newBundle, leftBundle, rightBundle, side); }
MSBD_INTERNAL void MSBDWinCore_DMApplySideChoice(UIView *stage, NSString *newBundle, NSString *leftBundle, NSString *rightBundle, NSString *side) { DMApplySideChoice(stage, newBundle, leftBundle, rightBundle, side); }
MSBD_INTERNAL BOOL MSBDWinCore_DMStageStillZooming(UIView *stage) { return DMStageStillZooming(stage); }
MSBD_INTERNAL __typeof__(kStageCascadedKey) *MSBDWinCore_kStageCascadedKey_ref(void) { return &kStageCascadedKey; }
MSBD_INTERNAL void MSBDWinCore_DMInitSwitcherLog(void) { DMInitSwitcherLog(); }
#if DEBUG
MSBD_INTERNAL double MSBDWinCore_DMCPULoad(void) { return DMCPULoad(); }
#endif
#if DEBUG
MSBD_INTERNAL double MSBDWinCore_DMAvailableRAM(void) { return DMAvailableRAM(); }
#endif
MSBD_INTERNAL __typeof__(gOverlay) *MSBDWinCore_gOverlay_ref(void) { return &gOverlay; }
MSBD_INTERNAL __typeof__(gOverlayOpenedOverSpotlight) *MSBDWinCore_gOverlayOpenedOverSpotlight_ref(void) { return &gOverlayOpenedOverSpotlight; }
MSBD_INTERNAL __typeof__(gOverlayOpenedOverCover) *MSBDWinCore_gOverlayOpenedOverCover_ref(void) { return &gOverlayOpenedOverCover; }
MSBD_INTERNAL BOOL MSBDWinCore_DMAXActivateControl(UIControl *c) { return DMAXActivateControl(c); }
MSBD_INTERNAL __typeof__(gMenuWindow) *MSBDWinCore_gMenuWindow_ref(void) { return &gMenuWindow; }
MSBD_INTERNAL __typeof__(gMenuRotatorBuiltForOrientation) *MSBDWinCore_gMenuRotatorBuiltForOrientation_ref(void) { return &gMenuRotatorBuiltForOrientation; }
MSBD_INTERNAL __typeof__(gMenuBuiltForScreen) *MSBDWinCore_gMenuBuiltForScreen_ref(void) { return &gMenuBuiltForScreen; }
MSBD_INTERNAL __typeof__(kOverlayEscapeKey) *MSBDWinCore_kOverlayEscapeKey_ref(void) { return &kOverlayEscapeKey; }
MSBD_INTERNAL BOOL MSBDWinCore_DMOverlayEscape(UIWindow *inWindow) { return DMOverlayEscape(inWindow); }
MSBD_INTERNAL __typeof__(gLastConfidentLandscapeOrientation) *MSBDWinCore_gLastConfidentLandscapeOrientation_ref(void) { return &gLastConfidentLandscapeOrientation; }
MSBD_INTERNAL long MSBDWinCore_DMLandscapeSide(void) { return DMLandscapeSide(); }
MSBD_INTERNAL long MSBDWinCore_DMRealInterfaceOrientation(void) { return DMRealInterfaceOrientation(); }
MSBD_INTERNAL UIView *MSBDWinCore_DMMenuHost(void) { return DMMenuHost(); }
MSBD_INTERNAL void MSBDWinCore_DMRemoveOverlayNow(void) { DMRemoveOverlayNow(); }
MSBD_INTERNAL void MSBDWinCore_DMCloseOverlay(void) { DMCloseOverlay(); }
MSBD_INTERNAL UIUserInterfaceStyle MSBDWinCore_DMSystemInterfaceStyle(void) { return DMSystemInterfaceStyle(); }
MSBD_INTERNAL UIControl *MSBDWinCore_DMMakeOverlay(UIView *host, CGFloat dimAlpha) { return DMMakeOverlay(host, dimAlpha); }
MSBD_INTERNAL id MSBDWinCore_DMProxyForBundle(NSString *bundleID) { return DMProxyForBundle(bundleID); }
MSBD_INTERNAL dispatch_block_t MSBDWinCore_DMCloseThen(dispatch_block_t action) { return DMCloseThen(action); }
MSBD_INTERNAL BOOL MSBDWinCore_DMTitleTapWithMenuOpen(UIButton *btn) { return DMTitleTapWithMenuOpen(btn); }
MSBD_INTERNAL __typeof__(gWindowLaunchUntil) *MSBDWinCore_gWindowLaunchUntil_ref(void) { return &gWindowLaunchUntil; }
MSBD_INTERNAL BOOL MSBDWinCore_DMWindowedLaunchEligible(NSString *bundleID) { return DMWindowedLaunchEligible(bundleID); }
MSBD_INTERNAL BOOL MSBDWinCore_DMWindowedLaunch(NSString *bundleID) { return DMWindowedLaunch(bundleID); }
MSBD_INTERNAL void MSBDWinCore_DMPresentMenu(UIButton *btn, const void *labelKey, const void *pillKey, NSArray *items) { DMPresentMenu(btn, labelKey, pillKey, items); }
MSBD_INTERNAL BOOL MSBDWinCore_DMDesktopPointerTouch(UITouch *t, UIEvent *e) { return DMDesktopPointerTouch(t, e); }
MSBD_INTERNAL void MSBDWinCore_DMDesktopAreaChanged(void) { DMDesktopAreaChanged(); }
MSBD_INTERNAL void MSBDWinCore_DMOpenNativeWindowMenu(UIButton *btn) { DMOpenNativeWindowMenu(btn); }
MSBD_INTERNAL void MSBDWinCore_DMMinimizeActiveApp(void) { DMMinimizeActiveApp(); }
MSBD_INTERNAL void MSBDWinCore_DMDotsApply(void) { DMDotsApply(); }
MSBD_INTERNAL __typeof__(kA5GripBLKey) *MSBDWinCore_kA5GripBLKey_ref(void) { return &kA5GripBLKey; }
MSBD_INTERNAL __typeof__(kA5GripBRKey) *MSBDWinCore_kA5GripBRKey_ref(void) { return &kA5GripBRKey; }
MSBD_INTERNAL id MSBDWinCore_DMA5PicCompletion(id scene, id settings, id completion) { return DMA5PicCompletion(scene, settings, completion); }
MSBD_INTERNAL __typeof__(kA5EntranceTargetKey) *MSBDWinCore_kA5EntranceTargetKey_ref(void) { return &kA5EntranceTargetKey; }
MSBD_INTERNAL void MSBDWinCore_DMA5HoldStageAt(UIView *stage, CGRect target, CFTimeInterval until) { DMA5HoldStageAt(stage, target, until); }
MSBD_INTERNAL void MSBDWinCore_DMA5NoteProvisionalPlace(UIView *stage, CGRect placed) { DMA5NoteProvisionalPlace(stage, placed); }
MSBD_INTERNAL BOOL MSBDWinCore_DMA5DragAllowedAt(UIView *stage, CGPoint p) { return DMA5DragAllowedAt(stage, p); }
MSBD_INTERNAL BOOL MSBDWinCore_DMAerialStageLocked(UIView *stage) { return DMAerialStageLocked(stage); }
MSBD_INTERNAL void MSBDWinCore_DMAerial30NoteDown(UIView *stage, UITouch *touch) { DMAerial30NoteDown(stage, touch); }
MSBD_INTERNAL void MSBDWinCore_DMA5SyncHostMaskBy(UIView *stage, const char *by) { DMA5SyncHostMaskBy(stage, by); }
MSBD_INTERNAL __typeof__(kA5BornKey) *MSBDWinCore_kA5BornKey_ref(void) { return &kA5BornKey; }
MSBD_INTERNAL BOOL MSBDWinCore_DMCoverSheetShown(void) { return DMCoverSheetShown(); }
MSBD_INTERNAL BOOL MSBDWinCore_DMAutoHideLayout(void) { return DMAutoHideLayout(); }
MSBD_INTERNAL CGFloat MSBDWinCore_DMMenuBarHeight(void) { return DMMenuBarHeight(); }
MSBD_INTERNAL CGFloat MSBDWinCore_DMMenuBarKnownHeight(void) { return DMMenuBarKnownHeight(); }
MSBD_INTERNAL id MSBDWinCore_DMBarSizeAerialWindowSettings(id scene, id settings) { return DMBarSizeAerialWindowSettings(scene, settings); }
MSBD_INTERNAL BOOL MSBDWinCore_DMRefitTopWanted(int part) { return DMRefitTopWanted(part); }
MSBD_INTERNAL void MSBDWinCore_DMRefitTopDone(int part) { DMRefitTopDone(part); }
MSBD_INTERNAL CGFloat MSBDWinCore_DMTopLimit(void) { return DMTopLimit(); }
MSBD_INTERNAL CGFloat MSBDWinCore_DMAutoHideTitleShiftOf(UIView *stage) { return DMAutoHideTitleShiftOf(stage); }
MSBD_INTERNAL CGFloat MSBDWinCore_DMAutoHideShiftOf(UIView *stage) { return DMAutoHideShiftOf(stage); }
MSBD_INTERNAL void MSBDWinCore_DMAutoHideNoteFrame(UIView *stage) { DMAutoHideNoteFrame(stage); }
MSBD_INTERNAL NSMutableSet<NSString *> *MSBDWinCore_DMSMMinimizedSet(void) { return DMSMMinimizedSet(); }
MSBD_INTERNAL BOOL MSBDWinCore_DMSMWindowAction(NSString *key, NSString *name) { return DMSMWindowAction(key, name); }
MSBD_INTERNAL id MSBDWinCore_DMSMIdentityOfScreen(UIScreen *sc) { return DMSMIdentityOfScreen(sc); }
MSBD_INTERNAL BOOL MSBDWinCore_DMSMIsMainIdentity(id identity) { return DMSMIsMainIdentity(identity); }
MSBD_INTERNAL double MSBDWinCore_DMSMForceQuitWindows(NSString *bundleID, BOOL *windowed) { return DMSMForceQuitWindows(bundleID, windowed); }
MSBD_INTERNAL BOOL MSBDWinCore_DMSMRedLight(NSString *key) { return DMSMRedLight(key); }
MSBD_INTERNAL id MSBDWinCore_DMSMStageOf(NSString *key) { return DMSMStageOf(key); }
MSBD_INTERNAL id MSBDWinCore_DMSMShownMainStage(void) { return DMSMShownMainStage(); }
MSBD_INTERNAL NSString *MSBDWinCore_DMSMItemKey(id item) { return DMSMItemKey(item); }
MSBD_INTERNAL NSString *MSBDWinCore_DMSMCardKey(UIView *card) { return DMSMCardKey(card); }
MSBD_INTERNAL id MSBDWinCore_DMSMItemFor(id stage, NSString *key, id *attrsOut) { return DMSMItemFor(stage, key, attrsOut); }
MSBD_INTERNAL void MSBDWinCore_DMSMFitHiddenStages(id onScreen, NSDictionary<NSString *, NSString *> *layouts, NSDictionary<NSString *, NSDictionary *> *places) { DMSMFitHiddenStages(onScreen, layouts, places); }
MSBD_INTERNAL BOOL MSBDWinCore_DMSMRequestWindow(NSString *key, id attrs, long policy) { return DMSMRequestWindow(key, attrs, policy); }
MSBD_INTERNAL BOOL MSBDWinCore_DMSMAttrsFullScreen(id attrs) { return DMSMAttrsFullScreen(attrs); }
MSBD_INTERNAL NSString *MSBDWinCore_DMSMFullScreenBundle(void) { return DMSMFullScreenBundle(); }
MSBD_INTERNAL BOOL MSBDWinCore_DMSMFrontIsFullScreen(void) { return DMSMFrontIsFullScreen(); }
MSBD_INTERNAL BOOL MSBDWinCore_DMSMWindowsBehindFullScreen(void) { return DMSMWindowsBehindFullScreen(); }
MSBD_INTERNAL void MSBDWinCore_DMSMWindowsForward(BOOL forward) { DMSMWindowsForward(forward); }
MSBD_INTERNAL BOOL MSBDWinCore_DMSMRequestStageOrderAs(id stage, NSDictionary *timeByItem, id frontItem, BOOL activates) { return DMSMRequestStageOrderAs(stage, timeByItem, frontItem, activates); }
MSBD_INTERNAL BOOL MSBDWinCore_DMSMToggleZoom(NSString *key) { return DMSMToggleZoom(key); }
MSBD_INTERNAL BOOL MSBDWinCore_DMSMSetWindowGeometry(NSString *key, CGPoint center, CGSize size) { return DMSMSetWindowGeometry(key, center, size); }
MSBD_INTERNAL NSString *MSBDWinCore_DMSMCardBundle(UIView *card) { return DMSMCardBundle(card); }
MSBD_INTERNAL void MSBDWinCore_DMSMBringToFront(NSString *key) { DMSMBringToFront(key); }
MSBD_INTERNAL __typeof__(gSMBars) *MSBDWinCore_gSMBars_ref(void) { return &gSMBars; }
MSBD_INTERNAL BOOL MSBDWinCore_DMSwitcherEnvOfView(UIView *v, long long *env) { return DMSwitcherEnvOfView(v, env); }
MSBD_INTERNAL BOOL MSBDWinCore_DMSMCardInSwitcher(UIView *card) { return DMSMCardInSwitcher(card); }
MSBD_INTERNAL BOOL MSBDWinCore_DMSMCardGoesHome(UIView *card) { return DMSMCardGoesHome(card); }
MSBD_INTERNAL __typeof__(gSMCards) *MSBDWinCore_gSMCards_ref(void) { return &gSMCards; }
MSBD_INTERNAL UIView *MSBDWinCore_DMSMCardFor(NSString *key) { return DMSMCardFor(key); }
MSBD_INTERNAL NSArray<NSString *> *MSBDWinCore_DMSMWindowKeysOn(UIScreen *screen) { return DMSMWindowKeysOn(screen); }
MSBD_INTERNAL NSArray<NSString *> *MSBDWinCore_DMSMWindowKeys(void) { return DMSMWindowKeys(); }
MSBD_INTERNAL UIView *MSBDWinCore_DMSMCardOfView(UIView *v) { return DMSMCardOfView(v); }
MSBD_INTERNAL SBAppSwitcherPageView *MSBDWinCore_DMSMPageViewOf(UIView *card) { return DMSMPageViewOf(card); }
MSBD_INTERNAL id MSBDWinCore_DMSMWorkingStage(void) { return DMSMWorkingStage(); }
MSBD_INTERNAL NSString *MSBDWinCore_DMSMSlotNameForFrameIn(CGRect f, id stage) { return DMSMSlotNameForFrameIn(f, stage); }
MSBD_INTERNAL NSDictionary<NSString *, NSValue *> *MSBDWinCore_DMSMOpenWindowFrames(void) { return DMSMOpenWindowFrames(); }
MSBD_INTERNAL CGRect MSBDWinCore_DMSMUsableAreaForStage(id stage, CGSize *screenOut) { return DMSMUsableAreaForStage(stage, screenOut); }
MSBD_INTERNAL CGRect MSBDWinCore_DMSMUsableAreaForIdentity(id identity, CGSize *screenOut) { return DMSMUsableAreaForIdentity(identity, screenOut); }
MSBD_INTERNAL CGFloat MSBDWinCore_DMSMMinWindowWidth(CGSize screen) { return DMSMMinWindowWidth(screen); }
MSBD_INTERNAL CGRect MSBDWinCore_DMSMLayoutFrameIn(NSString *name, CGRect u, CGSize screen) { return DMSMLayoutFrameIn(name, u, screen); }
MSBD_INTERNAL BOOL MSBDWinCore_DMSMApplyLayouts(NSDictionary<NSString *, NSString *> *keyToLayout) { return DMSMApplyLayouts(keyToLayout); }
MSBD_INTERNAL BOOL MSBDWinCore_DMSMApplyLayoutsIn(NSDictionary<NSString *, NSString *> *bundleToLayout, id stage) { return DMSMApplyLayoutsIn(bundleToLayout, stage); }
MSBD_INTERNAL BOOL MSBDWinCore_DMSMApplyPlacesIn(NSDictionary<NSString *, id> *bundleToLayout, id stage) { return DMSMApplyPlacesIn(bundleToLayout, stage); }
MSBD_INTERNAL BOOL MSBDWinCore_DMSMApplyPlacesMarkedIn(NSDictionary<NSString *, id> *bundleToLayout, id stage, NSSet<NSString *> *placedByUser) { return DMSMApplyPlacesMarkedIn(bundleToLayout, stage, placedByUser); }
MSBD_INTERNAL void MSBDWinCore_DMSMAppSizeForgetPlace(NSString *bundle) { DMSMAppSizeForgetPlace(bundle); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDWinCore_DMSMWorkspaceBusy(void) { return DMSMWorkspaceBusy(); }
#endif
MSBD_INTERNAL void MSBDWinCore_DMSMFitTick(BOOL force) { DMSMFitTick(force); }
MSBD_INTERNAL __typeof__(kSMGripLKey) *MSBDWinCore_kSMGripLKey_ref(void) { return &kSMGripLKey; }
MSBD_INTERNAL __typeof__(kSMGripRKey) *MSBDWinCore_kSMGripRKey_ref(void) { return &kSMGripRKey; }
MSBD_INTERNAL void MSBDWinCore_DMSMPlaceGrips(UIView *card, NSString *bundle, BOOL show) { DMSMPlaceGrips(card, bundle, show); }
MSBD_INTERNAL void MSBDWinCore_DMSMChromeOnTop(UIView *card, UIView *bar) { DMSMChromeOnTop(card, bar); }
MSBD_INTERNAL BOOL MSBDWinCore_DMSMStripPresentationEnd(NSString *why) { return DMSMStripPresentationEnd(why); }
MSBD_INTERNAL BOOL MSBDWinCore_DMSMStripHoldsBack(NSString *what, dispatch_block_t act) { return DMSMStripHoldsBack(what, act); }
MSBD_INTERNAL __typeof__(kSMGrabberAppleAlphaKey) *MSBDWinCore_kSMGrabberAppleAlphaKey_ref(void) { return &kSMGrabberAppleAlphaKey; }
MSBD_INTERNAL void MSBDWinCore_DMSMGrabberAlphaOurs(UIView *g, CGFloat a) { DMSMGrabberAlphaOurs(g, a); }
MSBD_INTERNAL void MSBDWinCore_DMSMDeskOutsideTouch(void) { DMSMDeskOutsideTouch(); }
MSBD_INTERNAL void MSBDWinCore_DMSMSwipeHookInstall(void) { DMSMSwipeHookInstall(); }
MSBD_INTERNAL BOOL MSBDWinCore_DMSMAfterTVEmptyHolds(NSString *bundle, dispatch_block_t block) { return DMSMAfterTVEmptyHolds(bundle, block); }
MSBD_INTERNAL void MSBDWinCore_DMSMHookBottomInsets17(void) { DMSMHookBottomInsets17(); }
MSBD_INTERNAL void MSBDWinCore_DMSnapForgetSMFront(void) { DMSnapForgetSMFront(); }
