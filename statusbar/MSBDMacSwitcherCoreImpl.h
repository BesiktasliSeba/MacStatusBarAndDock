// MSBDMacSwitcherCoreImpl.h -- included at the end of StatusBar.x only: the hidden trampolines MSBDMacSwitcherCore.h declares.
// (behaviour-preserving move from the 1.8.9.5.1 + Wave 0 + M15 sources, Wave 1 M13)
#pragma once
#include "MSBDMacSwitcherCore.h"

MSBD_INTERNAL __typeof__(gDMDispLayerOn) *MSBDMSWCore_gDMDispLayerOn_ref(void) { return &gDMDispLayerOn; }
MSBD_INTERNAL NSString *MSBDMSWCore_DMDispKeyOfScreen(UIScreen *s) { return DMDispKeyOfScreen(s); }
MSBD_INTERNAL NSArray<UIScreen *> *MSBDMSWCore_DMDispScreens(void) { return DMDispScreens(); }
MSBD_INTERNAL UIScreen *MSBDMSWCore_DMDispDesktopScreen(NSString *display, NSArray<UIScreen *> *screens) { return DMDispDesktopScreen(display, screens); }
MSBD_INTERNAL double MSBDMSWCore_MSBDMenuBarFixedSite(int size, double bar) { return MSBDMenuBarFixedSite(size, bar); }
MSBD_INTERNAL BOOL MSBDMSWCore_MSBDGuidedAccessActive(void) { return MSBDGuidedAccessActive(); }
MSBD_INTERNAL UIWindowScene *MSBDMSWCore_MSBDMainWindowScene(void) { return MSBDMainWindowScene(); }
MSBD_INTERNAL __typeof__(kMSBRMDuration) *MSBDMSWCore_kMSBRMDuration_ref(void) { return &kMSBRMDuration; }
MSBD_INTERNAL __typeof__(kMSBRMScale) *MSBDMSWCore_kMSBRMScale_ref(void) { return &kMSBRMScale; }
MSBD_INTERNAL BOOL MSBDMSWCore_MSBReduceMotion(void) { return MSBReduceMotion(); }
MSBD_INTERNAL void MSBDMSWCore_MSBAnimate(NSTimeInterval duration, NSTimeInterval delay, CGFloat damping, UIViewAnimationOptions options, void (^animations)(void), void (^completion)(BOOL)) { MSBAnimate(duration, delay, damping, options, animations, completion); }
MSBD_INTERNAL void MSBDMSWCore_MSBAnimateWithVelocity(NSTimeInterval duration, NSTimeInterval delay, CGFloat damping, CGFloat velocity, UIViewAnimationOptions options, void (^animations)(void), void (^completion)(BOOL)) { MSBAnimateWithVelocity(duration, delay, damping, velocity, options, animations, completion); }
MSBD_INTERNAL id MSBDMSWCore_MSBDFocusLock(UIWindowScene *scene, NSString *why, NSString **how) { return MSBDFocusLock(scene, why, how); }
MSBD_INTERNAL id MSBDMSWCore_MSBDFocusLockSwitcher(UIWindowScene *scene, NSString *why, NSString **how) { return MSBDFocusLockSwitcher(scene, why, how); }
MSBD_INTERNAL void MSBDMSWCore_MSBDFocusUnlock(id lock) { MSBDFocusUnlock(lock); }
MSBD_INTERNAL __typeof__(gDMInCtor) *MSBDMSWCore_gDMInCtor_ref(void) { return &gDMInCtor; }
MSBD_INTERNAL __typeof__(gDMBarSize) *MSBDMSWCore_gDMBarSize_ref(void) { return &gDMBarSize; }
MSBD_INTERNAL CGFloat MSBDMSWCore_DMTVBarHeight(void) { return DMTVBarHeight(); }
MSBD_INTERNAL __typeof__(kLightCell) *MSBDMSWCore_kLightCell_ref(void) { return &kLightCell; }
MSBD_INTERNAL UIView *MSBDMSWCore_DMMakeLightDot(NSInteger i, BOOL inward, UIImageView **glyphOut) { return DMMakeLightDot(i, inward, glyphOut); }
MSBD_INTERNAL __typeof__(kLightGroupKey) *MSBDMSWCore_kLightGroupKey_ref(void) { return &kLightGroupKey; }
MSBD_INTERNAL DMLightGroup *MSBDMSWCore_DMLightGroupAttach(UIView *container, NSArray<UIControl *> *buttons, NSArray<UIView *> *dots, NSString *(^bundle)(void)) { return DMLightGroupAttach(container, buttons, dots, bundle); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDMSWCore_DMCtorSkip(const char *step) { return DMCtorSkip(step); }
#endif
#if DEBUG
MSBD_INTERNAL BOOL MSBDMSWCore_DMKeyLogHides(UIPress *p) { return DMKeyLogHides(p); }
#endif
MSBD_INTERNAL __typeof__(gSidePromptCtx) *MSBDMSWCore_gSidePromptCtx_ref(void) { return &gSidePromptCtx; }
MSBD_INTERNAL __typeof__(gSMFitSlots) *MSBDMSWCore_gSMFitSlots_ref(void) { return &gSMFitSlots; }
MSBD_INTERNAL __typeof__(gSMFreeWindows) *MSBDMSWCore_gSMFreeWindows_ref(void) { return &gSMFreeWindows; }
MSBD_INTERNAL __typeof__(gSMFitLoose) *MSBDMSWCore_gSMFitLoose_ref(void) { return &gSMFitLoose; }
MSBD_INTERNAL __typeof__(kSMBarH) *MSBDMSWCore_kSMBarH_ref(void) { return &kSMBarH; }
MSBD_INTERNAL __typeof__(kSMBarKey) *MSBDMSWCore_kSMBarKey_ref(void) { return &kSMBarKey; }
MSBD_INTERNAL __typeof__(gStockBar) *MSBDMSWCore_gStockBar_ref(void) { return &gStockBar; }
MSBD_INTERNAL bool MSBDMSWCore_MSBDKCYoursTakes(const MSBDKCYoursSet *y, long usage, unsigned long long flags) { return MSBDKCYoursTakes(y, usage, flags); }
MSBD_INTERNAL __typeof__(gKCYours) *MSBDMSWCore_gKCYours_ref(void) { return &gKCYours; }
MSBD_INTERNAL CGRect MSBDMSWCore_MSBDHomeListFrameTwoSided(CGRect page, int side, double room, bool stripRight, double stripRoom, double freeLeft, double freeRight) { return MSBDHomeListFrameTwoSided(page, side, room, stripRight, stripRoom, freeLeft, freeRight); }
MSBD_INTERNAL void MSBDMSWCore_MSBDDockSideHomeFree(double insetLeft, double insetRight, bool rightToLeft, double *freeLeft, double *freeRight) { MSBDDockSideHomeFree(insetLeft, insetRight, rightToLeft, freeLeft, freeRight); }
MSBD_INTERNAL CGRect MSBDMSWCore_MSBDDockSideKeepOut(CGRect f, CGRect area, unsigned how) { return MSBDDockSideKeepOut(f, area, how); }
MSBD_INTERNAL id MSBDMSWCore_DMCall(id obj, NSString *name) { return DMCall(obj, name); }
MSBD_INTERNAL id MSBDMSWCore_DMSBManager(const char *cls) { return DMSBManager(cls); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMControlCenterActive(void) { return DMControlCenterActive(); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMGARefuses(NSString *what) { return DMGARefuses(what); }
MSBD_INTERNAL id MSBDMSWCore_DMSwitcherController(void) { return DMSwitcherController(); }
MSBD_INTERNAL __typeof__(gPrewarmQuitSet) *MSBDMSWCore_gPrewarmQuitSet_ref(void) { return &gPrewarmQuitSet; }
MSBD_INTERNAL BOOL MSBDMSWCore_DMAppQuitRecently(NSString *b) { return DMAppQuitRecently(b); }
MSBD_INTERNAL void MSBDMSWCore_DMForceQuitBundle(NSString *bundleID) { DMForceQuitBundle(bundleID); }
MSBD_INTERNAL SBApplication *MSBDMSWCore_DMFrontApp(void) { return DMFrontApp(); }
MSBD_INTERNAL __typeof__(gHomeMinimizes) *MSBDMSWCore_gHomeMinimizes_ref(void) { return &gHomeMinimizes; }
MSBD_INTERNAL void MSBDMSWCore_DMMinimize(void) { DMMinimize(); }
MSBD_INTERNAL __typeof__(gEnginePref) *MSBDMSWCore_gEnginePref_ref(void) { return &gEnginePref; }
MSBD_INTERNAL NSString *MSBDMSWCore_DMSBName(const char *uikitName) { return DMSBName(uikitName); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMSBIsBarWindowName(NSString *name) { return DMSBIsBarWindowName(name); }
MSBD_INTERNAL DMEngine MSBDMSWCore_DMActiveEngine(void) { return DMActiveEngine(); }
MSBD_INTERNAL size_t MSBDMSWCore_DMSMWindowCap(void) { return DMSMWindowCap(); }
MSBD_INTERNAL long long MSBDMSWCore_DMSMFirstFreeRole(NSSet<NSNumber *> *used) { return DMSMFirstFreeRole(used); }
MSBD_INTERNAL const long long *MSBDMSWCore_DMSMRepairRoleList(size_t *n) { return DMSMRepairRoleList(n); }
MSBD_INTERNAL NSDictionary<NSString *, NSString *> *MSBDMSWCore_MSBDFitPlanKeepingPlaces(NSArray<NSString *> *windows, NSDictionary<NSString *, NSString *> *was) { return MSBDFitPlanKeepingPlaces(windows, was); }
MSBD_INTERNAL NSArray<NSString *> *MSBDMSWCore_MSBDFitWhenOneOpens(NSString *fresh, NSArray<NSString *> *tiled, NSArray<NSString *> *loose) { return MSBDFitWhenOneOpens(fresh, tiled, loose); }
MSBD_INTERNAL BOOL MSBDMSWCore_MSBDFitMinimizedStayAtCloseUp(NSUInteger onScreen) { return MSBDFitMinimizedStayAtCloseUp(onScreen); }
MSBD_INTERNAL void MSBDMSWCore_DMSMAPIFail(NSString *what, NSString *why) { DMSMAPIFail(what, why); }
MSBD_INTERNAL NSString *MSBDMSWCore_DMSMNormEncoding(const char *e) { return DMSMNormEncoding(e); }
MSBD_INTERNAL NSString *MSBDMSWCore_DMSMSigOfMethod(Method m) { return DMSMSigOfMethod(m); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMSigOK(id obj, SEL sel, NSString *want, const char *what) { return DMSMSigOK(obj, sel, want, what); }
MSBD_INTERNAL NSString *MSBDMSWCore_DMSMSigObj(void) { return DMSMSigObj(); }
MSBD_INTERNAL NSString *MSBDMSWCore_DMSMSigObjObj(void) { return DMSMSigObjObj(); }
MSBD_INTERNAL NSString *MSBDMSWCore_DMSMSigVoidObj(void) { return DMSMSigVoidObj(); }
MSBD_INTERNAL NSString *MSBDMSWCore_DMSMSigRequestOnDisplay(void) { return DMSMSigRequestOnDisplay(); }
MSBD_INTERNAL long long MSBDMSWCore_DMSMAttrTimeOr(id attrs, long long dflt) { return DMSMAttrTimeOr(attrs, dflt); }
MSBD_INTERNAL id MSBDMSWCore_DMSMAttrWithLastInteractionTime(id attrs, long long t) { return DMSMAttrWithLastInteractionTime(attrs, t); }
MSBD_INTERNAL id MSBDMSWCore_DMSMCoordinator(void) { return DMSMCoordinator(); }
MSBD_INTERNAL NSArray *MSBDMSWCore_DMSMRecentStages(void) { return DMSMRecentStages(); }
MSBD_INTERNAL NSDictionary *MSBDMSWCore_DMSMStageItemsMap(id stage) { return DMSMStageItemsMap(stage); }
MSBD_INTERNAL NSString *MSBDMSWCore_DMSMItemBundle(id item) { return DMSMItemBundle(item); }
MSBD_INTERNAL NSString *MSBDMSWCore_DMSMItemUid(id item) { return DMSMItemUid(item); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMStageRoleOfItem(id stage, id item, long long *out) { return DMSMStageRoleOfItem(stage, item, out); }
MSBD_INTERNAL id MSBDMSWCore_DMSMStageDisplayIdentity(id stage) { return DMSMStageDisplayIdentity(stage); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMIsEntity(id e) { return DMSMIsEntity(e); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMCtxCanWrite(id ctx) { return DMSMCtxCanWrite(ctx); }
MSBD_INTERNAL void MSBDMSWCore_DMSMCtxMarkOurs(id ctx) { DMSMCtxMarkOurs(ctx); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMPlanValid(NSArray<NSArray *> *plan, NSSet<NSNumber *> *allowed, NSString **why) { return DMSMPlanValid(plan, allowed, why); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMWritePlan(id ctx, NSArray<NSArray *> *plan, id frontEntity) { return DMSMWritePlan(ctx, plan, frontEntity); }
MSBD_INTERNAL id MSBDMSWCore_DMSMEmptyEntity(void) { return DMSMEmptyEntity(); }
MSBD_INTERNAL void MSBDMSWCore_DMSMCtxClearOtherRoles(id ctx, NSArray<NSArray *> *plan) { DMSMCtxClearOtherRoles(ctx, plan); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMPerWindow(void) { return DMSMPerWindow(); }
MSBD_INTERNAL long long MSBDMSWCore_DMSMRoleOr(id stage, id item, long long dflt) { return DMSMRoleOr(stage, item, dflt); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMCardIsFullSize(UIView *card) { return DMSMCardIsFullSize(card); }
#if DEBUG
MSBD_INTERNAL void MSBDMSWCore_DMSMTestBarRefreshSoon(const char *flag, NSString *moment) { DMSMTestBarRefreshSoon(flag, moment); }
#endif
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMEngine(void) { return DMSMEngine(); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMFitEnabled(void) { return DMFitEnabled(); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMWindowedLaunchOn(void) { return DMWindowedLaunchOn(); }
MSBD_INTERNAL void MSBDMSWCore_DMLaunchAsWindow(NSString *bundleID) { DMLaunchAsWindow(bundleID); }
MSBD_INTERNAL UIWindow *MSBDMSWCore_DMStatusBarWindow(void) { return DMStatusBarWindow(); }
MSBD_INTERNAL __typeof__(gDockMenuOpen) *MSBDMSWCore_gDockMenuOpen_ref(void) { return &gDockMenuOpen; }
MSBD_INTERNAL __typeof__(gHomeMenuOpen) *MSBDMSWCore_gHomeMenuOpen_ref(void) { return &gHomeMenuOpen; }
MSBD_INTERNAL UIWindow *MSBDMSWCore_DMMilkyWayLayer(void) { return DMMilkyWayLayer(); }
MSBD_INTERNAL __typeof__(kMinimizedKey) *MSBDMSWCore_kMinimizedKey_ref(void) { return &kMinimizedKey; }
MSBD_INTERNAL BOOL MSBDMSWCore_DMWindowMinimized(UIView *window) { return DMWindowMinimized(window); }
MSBD_INTERNAL __typeof__(kStageHiddenKey) *MSBDMSWCore_kStageHiddenKey_ref(void) { return &kStageHiddenKey; }
MSBD_INTERNAL __typeof__(kMSWAwayKey) *MSBDMSWCore_kMSWAwayKey_ref(void) { return &kMSWAwayKey; }
MSBD_INTERNAL __typeof__(gMSWAwayCount) *MSBDMSWCore_gMSWAwayCount_ref(void) { return &gMSWAwayCount; }
MSBD_INTERNAL __typeof__(gEnvMode) *MSBDMSWCore_gEnvMode_ref(void) { return &gEnvMode; }
MSBD_INTERNAL BOOL MSBDMSWCore_DMFullScreenAppInFront(void) { return DMFullScreenAppInFront(); }
MSBD_INTERNAL __typeof__(gSoftKeyboardH) *MSBDMSWCore_gSoftKeyboardH_ref(void) { return &gSoftKeyboardH; }
MSBD_INTERNAL CGFloat MSBDMSWCore_DMDesiredWindowLevel(void) { return DMDesiredWindowLevel(); }
MSBD_INTERNAL UIWindow *MSBDMSWCore_DMWindowLayer(void) { return DMWindowLayer(); }
MSBD_INTERNAL __typeof__(gWindowsHiddenForLibrary) *MSBDMSWCore_gWindowsHiddenForLibrary_ref(void) { return &gWindowsHiddenForLibrary; }
MSBD_INTERNAL BOOL MSBDMSWCore_DMLibraryVisible(void) { return DMLibraryVisible(); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMSwitcherVisible(void) { return DMSwitcherVisible(); }
MSBD_INTERNAL __typeof__(gMilkyWayHiddenForSwitcher) *MSBDMSWCore_gMilkyWayHiddenForSwitcher_ref(void) { return &gMilkyWayHiddenForSwitcher; }
MSBD_INTERNAL __typeof__(gForceFullScreenLaunch) *MSBDMSWCore_gForceFullScreenLaunch_ref(void) { return &gForceFullScreenLaunch; }
MSBD_INTERNAL void MSBDMSWCore_DMRestoreAnimate(UIView *window) { DMRestoreAnimate(window); }
MSBD_INTERNAL void MSBDMSWCore_DMMinimizeWindow(UIView *window) { DMMinimizeWindow(window); }
MSBD_INTERNAL void MSBDMSWCore_DMMinimizeStage(UIView *stage) { DMMinimizeStage(stage); }
MSBD_INTERNAL void MSBDMSWCore_DMRestoreStage(UIView *stage) { DMRestoreStage(stage); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMSurfaceWindowForApp(NSString *bundleID) { return DMSurfaceWindowForApp(bundleID); }
MSBD_INTERNAL __typeof__(gIconTapLaunch) *MSBDMSWCore_gIconTapLaunch_ref(void) { return &gIconTapLaunch; }
MSBD_INTERNAL BOOL MSBDMSWCore_DMBringFullScreenAppForward(NSString *bundleID) { return DMBringFullScreenAppForward(bundleID); }
MSBD_INTERNAL __typeof__(gLastWindowFrames) *MSBDMSWCore_gLastWindowFrames_ref(void) { return &gLastWindowFrames; }
MSBD_INTERNAL UIView *MSBDMSWCore_DMTopWindow(void) { return DMTopWindow(); }
MSBD_INTERNAL SBApplication *MSBDMSWCore_DMAppForBundle(NSString *bundleID) { return DMAppForBundle(bundleID); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMWindowsInFront(void) { return DMWindowsInFront(); }
MSBD_INTERNAL NSString *MSBDMSWCore_DMZetsuWindowBundle(UIWindow *w) { return DMZetsuWindowBundle(w); }
MSBD_INTERNAL void MSBDMSWCore_DMZetsuLaunch(NSString *bundleID) { DMZetsuLaunch(bundleID); }
MSBD_INTERNAL __typeof__(kZetsuLockPillKey) *MSBDMSWCore_kZetsuLockPillKey_ref(void) { return &kZetsuLockPillKey; }
MSBD_INTERNAL BOOL MSBDMSWCore_DMIsZetsuWindow(id v) { return DMIsZetsuWindow(v); }
MSBD_INTERNAL void MSBDMSWCore_DMZetsuTap(UIWindow *w) { DMZetsuTap(w); }
MSBD_INTERNAL void MSBDMSWCore_DMZetsuMove(UIWindow *w, CGRect target, BOOL animated, void (^done)(void)) { DMZetsuMove(w, target, animated, done); }
MSBD_INTERNAL __typeof__(gZetsuReopenedAt) *MSBDMSWCore_gZetsuReopenedAt_ref(void) { return &gZetsuReopenedAt; }
MSBD_INTERNAL __typeof__(gDMDockGen) *MSBDMSWCore_gDMDockGen_ref(void) { return &gDMDockGen; }
MSBD_INTERNAL __typeof__(gDMDockPlaceGen) *MSBDMSWCore_gDMDockPlaceGen_ref(void) { return &gDMDockPlaceGen; }
MSBD_INTERNAL SBApplication *MSBDMSWCore_DMActiveApp(void) { return DMActiveApp(); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMSceneAlive(id scene) { return DMSceneAlive(scene); }
MSBD_INTERNAL id MSBDMSWCore_DMStageScene(UIView *stage, NSString *bundle) { return DMStageScene(stage, bundle); }
MSBD_INTERNAL id MSBDMSWCore_DMSceneForBundle(NSString *bundleID) { return DMSceneForBundle(bundleID); }
MSBD_INTERNAL id MSBDMSWCore_DMFrontBoardSceneForBundle(NSString *bundleID) { return DMFrontBoardSceneForBundle(bundleID); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMScreenOnAndUnlocked(void) { return DMScreenOnAndUnlocked(); }
MSBD_INTERNAL __typeof__(kFitSizeKey) *MSBDMSWCore_kFitSizeKey_ref(void) { return &kFitSizeKey; }
MSBD_INTERNAL void MSBDMSWCore_DMSnapInvalidate(void) { DMSnapInvalidate(); }
MSBD_INTERNAL NSArray<UIWindow *> *MSBDMSWCore_DMAllWindows(void) { return DMAllWindows(); }
MSBD_INTERNAL NSArray<UIView *> *MSBDMSWCore_DMAerialStages(void) { return DMAerialStages(); }
MSBD_INTERNAL NSArray<UIView *> *MSBDMSWCore_DMAerialStagesAll(void) { return DMAerialStagesAll(); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMWindowWorkNeeded(void) { return DMWindowWorkNeeded(); }
MSBD_INTERNAL NSString *MSBDMSWCore_DMStageBundle(UIView *stage) { return DMStageBundle(stage); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMBoolIvar(id obj, const char *name, BOOL *found) { return DMBoolIvar(obj, name, found); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMStageMinimized(UIView *stage) { return DMStageMinimized(stage); }
MSBD_INTERNAL UIView *MSBDMSWCore_DMTopStage(void) { return DMTopStage(); }
MSBD_INTERNAL UIView *MSBDMSWCore_DMStageForBundle(NSString *bundleID) { return DMStageForBundle(bundleID); }
MSBD_INTERNAL __typeof__(gFreeWindows) *MSBDMSWCore_gFreeWindows_ref(void) { return &gFreeWindows; }
MSBD_INTERNAL BOOL MSBDMSWCore_DMStageTakesPartInFit(UIView *s) { return DMStageTakesPartInFit(s); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMFitKeepsTile(UIView *s) { return DMFitKeepsTile(s); }
MSBD_INTERNAL NSMutableArray<NSString *> *MSBDMSWCore_DMFitLeftAtCloseUp(NSArray<NSString *> *candidates) { return DMFitLeftAtCloseUp(candidates); }
MSBD_INTERNAL __typeof__(gMoveKeepsOrder) *MSBDMSWCore_gMoveKeepsOrder_ref(void) { return &gMoveKeepsOrder; }
MSBD_INTERNAL void MSBDMSWCore_DMAerial5SyncState(UIView *stage, CGRect frame) { DMAerial5SyncState(stage, frame); }
MSBD_INTERNAL void MSBDMSWCore_DMSetStageFrameSafe(UIView *stage, CGRect f) { DMSetStageFrameSafe(stage, f); }
MSBD_INTERNAL CGRect MSBDMSWCore_DMSnapWindowOfFrame(UIView *st, CGRect f) { return DMSnapWindowOfFrame(st, f); }
MSBD_INTERNAL CGRect MSBDMSWCore_DMSnapWindowOf(UIView *st) { return DMSnapWindowOf(st); }
MSBD_INTERNAL CGRect MSBDMSWCore_DMSnapEngineFrameFor(UIView *st, CGRect window) { return DMSnapEngineFrameFor(st, window); }
MSBD_INTERNAL CGRect MSBDMSWCore_DMSnapEngineWindow(UIView *st, CGRect window, unsigned how) { return DMSnapEngineWindow(st, window, how); }
MSBD_INTERNAL CGRect MSBDMSWCore_DMBehindDockTurnArea(NSString *bundle, CGRect usable) { return DMBehindDockTurnArea(bundle, usable); }
MSBD_INTERNAL CGRect MSBDMSWCore_DMA5StageFromWindow(CGRect r) { return DMA5StageFromWindow(r); }
MSBD_INTERNAL int MSBDMSWCore_DMDockSideNow(CGSize screen) { return DMDockSideNow(screen); }
MSBD_INTERNAL CGRect MSBDMSWCore_DMUsableArea(void) { return DMUsableArea(); }
MSBD_INTERNAL CGRect MSBDMSWCore_DMLayoutFrame(NSString *name) { return DMLayoutFrame(name); }
MSBD_INTERNAL __typeof__(gFitGroup) *MSBDMSWCore_gFitGroup_ref(void) { return &gFitGroup; }
MSBD_INTERNAL __typeof__(gFitSlots) *MSBDMSWCore_gFitSlots_ref(void) { return &gFitSlots; }
MSBD_INTERNAL void MSBDMSWCore_DMFitGroupForget(NSString *bundleID) { DMFitGroupForget(bundleID); }
MSBD_INTERNAL NSArray<NSString *> *MSBDMSWCore_DMDefaultSlotNames(NSUInteger n) { return DMDefaultSlotNames(n); }
MSBD_INTERNAL void MSBDMSWCore_DMAssignDefaultSlots(void) { DMAssignDefaultSlots(); }
MSBD_INTERNAL void MSBDMSWCore_DMAssignTilesKeepingPlaces(NSString *fresh) { DMAssignTilesKeepingPlaces(fresh); }
MSBD_INTERNAL NSString *MSBDMSWCore_DMSlotNameForFrame(CGRect f) { return DMSlotNameForFrame(f); }
MSBD_INTERNAL void MSBDMSWCore_DMOpenFullScreen(NSString *bundleID) { DMOpenFullScreen(bundleID); }
MSBD_INTERNAL __typeof__(kStageBarHeight) *MSBDMSWCore_kStageBarHeight_ref(void) { return &kStageBarHeight; }
MSBD_INTERNAL __typeof__(kStageClosingKey) *MSBDMSWCore_kStageClosingKey_ref(void) { return &kStageClosingKey; }
MSBD_INTERNAL __typeof__(kStageGoingFullKey) *MSBDMSWCore_kStageGoingFullKey_ref(void) { return &kStageGoingFullKey; }
MSBD_INTERNAL __typeof__(kStageIntentKey) *MSBDMSWCore_kStageIntentKey_ref(void) { return &kStageIntentKey; }
MSBD_INTERNAL __typeof__(gStageFrameBypass) *MSBDMSWCore_gStageFrameBypass_ref(void) { return &gStageFrameBypass; }
MSBD_INTERNAL void MSBDMSWCore_DMApplyGroupSlots(UIView *fresh) { DMApplyGroupSlots(fresh); }
MSBD_INTERNAL void MSBDMSWCore_DMFitShownAgain(NSString *bundleID) { DMFitShownAgain(bundleID); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMFitOpensBesideMinimized(UIView *stage, NSString *me, NSMutableArray<NSString *> *group, NSArray<NSString *> *loose) { return DMFitOpensBesideMinimized(stage, me, group, loose); }
MSBD_INTERNAL __typeof__(kStageIntentSizeKey) *MSBDMSWCore_kStageIntentSizeKey_ref(void) { return &kStageIntentSizeKey; }
MSBD_INTERNAL __typeof__(kStageByOrientKey) *MSBDMSWCore_kStageByOrientKey_ref(void) { return &kStageByOrientKey; }
MSBD_INTERNAL NSString *MSBDMSWCore_DMOrientKey(void) { return DMOrientKey(); }
MSBD_INTERNAL void MSBDMSWCore_DMSetStageIntent(UIView *stage, CGRect frame) { DMSetStageIntent(stage, frame); }
MSBD_INTERNAL void MSBDMSWCore_DMRememberStageFrame(UIView *stage) { DMRememberStageFrame(stage); }
MSBD_INTERNAL CGRect MSBDMSWCore_DMFitInto(CGRect f, CGRect usable) { return DMFitInto(f, usable); }
MSBD_INTERNAL CGRect MSBDMSWCore_DMScaleFrame(CGRect f, CGSize from, CGSize to) { return DMScaleFrame(f, from, to); }
MSBD_INTERNAL void MSBDMSWCore_DMLayoutNoteHold(CFTimeInterval seconds) { DMLayoutNoteHold(seconds); }
MSBD_INTERNAL void MSBDMSWCore_DMFitWatchSync(void) { DMFitWatchSync(); }
MSBD_INTERNAL void MSBDMSWCore_DMRelayoutForOrientation(CGSize oldSize, CGSize newSize) { DMRelayoutForOrientation(oldSize, newSize); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMHardwareKeyboardAttached(void) { return DMHardwareKeyboardAttached(); }
MSBD_INTERNAL CGPoint MSBDMSWCore_DMScreenToNative(CGPoint s, long orientation, CGSize native) { return DMScreenToNative(s, orientation, native); }
MSBD_INTERNAL void MSBDMSWCore_DMResignWindowedKeyboards(NSString *exceptBundle) { DMResignWindowedKeyboards(exceptBundle); }
MSBD_INTERNAL void MSBDMSWCore_DMRaiseStageForBundle(NSString *bundle) { DMRaiseStageForBundle(bundle); }
MSBD_INTERNAL __typeof__(gRestoringWindows) *MSBDMSWCore_gRestoringWindows_ref(void) { return &gRestoringWindows; }
MSBD_INTERNAL __typeof__(gWindowSaveOn) *MSBDMSWCore_gWindowSaveOn_ref(void) { return &gWindowSaveOn; }
MSBD_INTERNAL NSString *MSBDMSWCore_DMWindowStatePath(void) { return DMWindowStatePath(); }
MSBD_INTERNAL void MSBDMSWCore_DMSaveWindowState(void) { DMSaveWindowState(); }
MSBD_INTERNAL id MSBDMSWCore_DMKeyboardFocusController(void) { return DMKeyboardFocusController(); }
MSBD_INTERNAL NSString *MSBDMSWCore_DMBundleOfSceneID(id scene) { return DMBundleOfSceneID(scene); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMAppJustExited(NSString *b) { return DMAppJustExited(b); }
MSBD_INTERNAL void MSBDMSWCore_DMInitSwitcherLog(void) { DMInitSwitcherLog(); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMHasWindowFor(NSString *bundleID) { return DMHasWindowFor(bundleID); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMSpotlightShown(void) { return DMSpotlightShown(); }
MSBD_INTERNAL NSString *MSBDMSWCore_DMCardWindowApp(id container) { return DMCardWindowApp(container); }
MSBD_INTERNAL id MSBDMSWCore_DMMainSwitcherController(void) { return DMMainSwitcherController(); }
MSBD_INTERNAL id MSBDMSWCore_DMMainSwitcherContent(void) { return DMMainSwitcherContent(); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMMainSwitcherVisible(void) { return DMMainSwitcherVisible(); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMToggleMainSwitcher18(BOOL doIt, long long source, BOOL *ok) { return DMToggleMainSwitcher18(doIt, source, ok); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMCloseStockSwitcher(void) { return DMCloseStockSwitcher(); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMAXRunning(void) { return DMAXRunning(); }
MSBD_INTERNAL void MSBDMSWCore_DMAXMenuPanel(UIView *panel, NSString *title) { DMAXMenuPanel(panel, title); }
MSBD_INTERNAL __typeof__(kMenuWindowLevel) *MSBDMSWCore_kMenuWindowLevel_ref(void) { return &kMenuWindowLevel; }
MSBD_INTERNAL __typeof__(gMenuWindow) *MSBDMSWCore_gMenuWindow_ref(void) { return &gMenuWindow; }
MSBD_INTERNAL long MSBDMSWCore_DMRealInterfaceOrientation(void) { return DMRealInterfaceOrientation(); }
MSBD_INTERNAL UIView *MSBDMSWCore_DMMenuHost(void) { return DMMenuHost(); }
MSBD_INTERNAL void MSBDMSWCore_DMCreateMenuWindow(void) { DMCreateMenuWindow(); }
MSBD_INTERNAL UIWindowScene *MSBDMSWCore_DMSceneLayerSceneOf(UIScreen *screen) { return DMSceneLayerSceneOf(screen); }
MSBD_INTERNAL UIWindow *MSBDMSWCore_DMSceneLayer(UIScreen *screen, NSString *role, CGFloat level, DMSceneLayerKind kind, void (^gone)(NSArray<UIWindow *> *)) { return DMSceneLayer(screen, role, level, kind, gone); }
MSBD_INTERNAL void MSBDMSWCore_DMMenuKeyboardOrder(void) { DMMenuKeyboardOrder(); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMFocusLock18OK(void) { return DMFocusLock18OK(); }
MSBD_INTERNAL void MSBDMSWCore_DMInstallOverlayEsc(void) { DMInstallOverlayEsc(); }
MSBD_INTERNAL void MSBDMSWCore_DMCloseOverlay(void) { DMCloseOverlay(); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMCloseMenusForSwitcher(NSString *which) { return DMCloseMenusForSwitcher(which); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMMenusOfOursShown(void) { return DMMenusOfOursShown(); }
MSBD_INTERNAL UIUserInterfaceStyle MSBDMSWCore_DMSystemInterfaceStyle(void) { return DMSystemInterfaceStyle(); }
MSBD_INTERNAL UIControl *MSBDMSWCore_DMMakeOverlayFor(UIView *host, CGFloat dimAlpha, BOOL menu) { return DMMakeOverlayFor(host, dimAlpha, menu); }
MSBD_INTERNAL UIView *MSBDMSWCore_DMMakeBarMenuPanel(NSArray *items, UIView *host, CGRect anchor) { return DMMakeBarMenuPanel(items, host, anchor); }
MSBD_INTERNAL UIImage *MSBDMSWCore_DMAppIcon(NSString *bundleID) { return DMAppIcon(bundleID); }
MSBD_INTERNAL NSSet<NSString *> *MSBDMSWCore_DMLiveRunningBundleIDs(void) { return DMLiveRunningBundleIDs(); }
MSBD_INTERNAL __typeof__(gAppsEndedInCrash) *MSBDMSWCore_gAppsEndedInCrash_ref(void) { return &gAppsEndedInCrash; }
MSBD_INTERNAL __typeof__(gAppsEndedByQuit) *MSBDMSWCore_gAppsEndedByQuit_ref(void) { return &gAppsEndedByQuit; }
MSBD_INTERNAL __typeof__(gAppsQuitting) *MSBDMSWCore_gAppsQuitting_ref(void) { return &gAppsQuitting; }
MSBD_INTERNAL id MSBDMSWCore_DMProxyForBundle(NSString *bundleID) { return DMProxyForBundle(bundleID); }
MSBD_INTERNAL dispatch_block_t MSBDMSWCore_DMCloseThen(dispatch_block_t action) { return DMCloseThen(action); }
MSBD_INTERNAL void MSBDMSWCore_DMLaunchIntoTile(NSString *bundleID, CGRect frame) { DMLaunchIntoTile(bundleID, frame); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMWindowedLaunch(NSString *bundleID) { return DMWindowedLaunch(bundleID); }
MSBD_INTERNAL void MSBDMSWCore_DMOpenApp(NSString *bundleID) { DMOpenApp(bundleID); }
MSBD_INTERNAL uint64_t MSBDMSWCore_DMTouchscreenSenderID(void *client) { return DMTouchscreenSenderID(client); }
MSBD_INTERNAL __typeof__(gNativeWindows) *MSBDMSWCore_gNativeWindows_ref(void) { return &gNativeWindows; }
MSBD_INTERNAL __typeof__(gNativeActive) *MSBDMSWCore_gNativeActive_ref(void) { return &gNativeActive; }
MSBD_INTERNAL __typeof__(gNativeLayer) *MSBDMSWCore_gNativeLayer_ref(void) { return &gNativeLayer; }
MSBD_INTERNAL __typeof__(kNWBackLevel) *MSBDMSWCore_kNWBackLevel_ref(void) { return &kNWBackLevel; }
MSBD_INTERNAL __typeof__(gNativeRotator) *MSBDMSWCore_gNativeRotator_ref(void) { return &gNativeRotator; }
MSBD_INTERNAL UIView *MSBDMSWCore_DMNativeHost(void) { return DMNativeHost(); }
MSBD_INTERNAL void MSBDMSWCore_DMNativeApplyLevel(void) { DMNativeApplyLevel(); }
MSBD_INTERNAL DMNativeWindow *MSBDMSWCore_DMNativeActiveApp(void) { return DMNativeActiveApp(); }
MSBD_INTERNAL void MSBDMSWCore_DMNativeSetActive(DMNativeWindow *w) { DMNativeSetActive(w); }
MSBD_INTERNAL CGRect MSBDMSWCore_DMNativeDesktop(void) { return DMNativeDesktop(); }
MSBD_INTERNAL CGRect MSBDMSWCore_DMNativeClamp(CGRect f, CGSize minSize) { return DMNativeClamp(f, minSize); }
MSBD_INTERNAL void MSBDMSWCore_DMNativeLayoutOneForDesktop(DMNativeWindow *w, CGRect desk) { DMNativeLayoutOneForDesktop(w, desk); }
// (87: gDesktop is read through MSBDDesktopForDisplay(nil), MSBDDesktopNotes.m, since Wave 1 M12: no pointer trampoline)
MSBD_INTERNAL void MSBDMSWCore_DMDesktopTypingEnd(NSString *why) { DMDesktopTypingEnd(why); }
MSBD_INTERNAL UIImageView *MSBDMSWCore_DMWPDesktopPictureView(void) { return DMWPDesktopPictureView(); }
MSBD_INTERNAL int MSBDMSWCore_MSBDPtrArrivedFromOther(double lastOtherAt, double began) { return MSBDPtrArrivedFromOther(lastOtherAt, began); }
MSBD_INTERNAL __typeof__(gDMPtrAnyAt) *MSBDMSWCore_gDMPtrAnyAt_ref(void) { return &gDMPtrAnyAt; }
MSBD_INTERNAL CFTimeInterval MSBDMSWCore_DMPtrOtherDisplayAt(void) { return DMPtrOtherDisplayAt(); }
MSBD_INTERNAL void MSBDMSWCore_DMPromptForSide(UIView *stage, NSString *newBundle, NSString *leftBundle, NSString *rightBundle) { DMPromptForSide(stage, newBundle, leftBundle, rightBundle); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMHomeAwayPressCovered(void) { return DMHomeAwayPressCovered(); }
MSBD_INTERNAL void MSBDMSWCore_DMHomeAwayLift(void) { DMHomeAwayLift(); }
MSBD_INTERNAL void MSBDMSWCore_DMHomeAwayPress(BOOL handled, BOOL coveredBefore) { DMHomeAwayPress(handled, coveredBefore); }
MSBD_INTERNAL void MSBDMSWCore_DMMinimizeActiveApp(void) { DMMinimizeActiveApp(); }
#if DEBUG
MSBD_INTERNAL NSString *MSBDMSWCore_DMNearestObjCMethod(uintptr_t a) { return DMNearestObjCMethod(a); }
#endif
#if DEBUG
MSBD_INTERNAL NSString *MSBDMSWCore_DMProbeStack(void) { return DMProbeStack(); }
#endif
MSBD_INTERNAL BOOL MSBDMSWCore_DMCoverSheetShown(void) { return DMCoverSheetShown(); }
MSBD_INTERNAL __typeof__(gDMPointerAttached) *MSBDMSWCore_gDMPointerAttached_ref(void) { return &gDMPointerAttached; }
MSBD_INTERNAL CGFloat MSBDMSWCore_DMMenuBarHeight(void) { return DMMenuBarHeight(); }
MSBD_INTERNAL CGFloat MSBDMSWCore_DMTopLimit(void) { return DMTopLimit(); }
MSBD_INTERNAL NSMutableSet<NSString *> *MSBDMSWCore_DMSMMinimizedSet(void) { return DMSMMinimizedSet(); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMIsMinimized(NSString *key) { return DMSMIsMinimized(key); }
MSBD_INTERNAL void MSBDMSWCore_DMSMSetMinimized(NSString *key, BOOL on) { DMSMSetMinimized(key, on); }
MSBD_INTERNAL id MSBDMSWCore_DMSMIdentityOfScreen(UIScreen *sc) { return DMSMIdentityOfScreen(sc); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMIsMainIdentity(id identity) { return DMSMIsMainIdentity(identity); }
MSBD_INTERNAL id MSBDMSWCore_DMSMStageOf(NSString *key) { return DMSMStageOf(key); }
MSBD_INTERNAL id MSBDMSWCore_DMSMShownMainStage(void) { return DMSMShownMainStage(); }
MSBD_INTERNAL id MSBDMSWCore_DMSMIPadStageShown(void) { return DMSMIPadStageShown(); }
MSBD_INTERNAL id MSBDMSWCore_DMSMNewEntity(NSString *bundle, id identity) { return DMSMNewEntity(bundle, identity); }
MSBD_INTERNAL NSString *MSBDMSWCore_DMSMItemKey(id item) { return DMSMItemKey(item); }
MSBD_INTERNAL NSString *MSBDMSWCore_DMSMEntityKey(id entity) { return DMSMEntityKey(entity); }
MSBD_INTERNAL NSString *MSBDMSWCore_DMSMCardKey(UIView *card) { return DMSMCardKey(card); }
MSBD_INTERNAL id MSBDMSWCore_DMSMEntityForStageItem(id stage, id item) { return DMSMEntityForStageItem(stage, item); }
MSBD_INTERNAL NSArray<NSArray *> *MSBDMSWCore_DMSMPlanFitted(id identity, NSArray<NSArray *> *plan) { return DMSMPlanFitted(identity, plan); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMRequestOnWhole(id identity, NSString *label, NSArray<NSArray *> *plan, NSSet<NSNumber *> *allowed, id frontEntity) { return DMSMRequestOnWhole(identity, label, plan, allowed, frontEntity); }
MSBD_INTERNAL NSSet<NSNumber *> *MSBDMSWCore_DMSMNewWindowRoles(void) { return DMSMNewWindowRoles(); }
MSBD_INTERNAL id MSBDMSWCore_DMSMFrontStage(void) { return DMSMFrontStage(); }
MSBD_INTERNAL id MSBDMSWCore_DMSMJoinAttributes(NSString *key, id frontAttrs, BOOL windowed, long newest, id stage) { return DMSMJoinAttributes(key, frontAttrs, windowed, newest, stage); }
MSBD_INTERNAL id MSBDMSWCore_DMSMJoinAttributesOn(NSString *key, id frontAttrs, BOOL windowed, long newest, id stage, id identity) { return DMSMJoinAttributesOn(key, frontAttrs, windowed, newest, stage, identity); }
MSBD_INTERNAL void MSBDMSWCore_DMSMDismissOtherFullScreen(id stage, NSString *keep) { DMSMDismissOtherFullScreen(stage, keep); }
MSBD_INTERNAL long MSBDMSWCore_DMSMPolicyOf(id attrs) { return DMSMPolicyOf(attrs); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMAttrsFullScreen(id attrs) { return DMSMAttrsFullScreen(attrs); }
MSBD_INTERNAL CGRect MSBDMSWCore_DMSMWindowFrameOfAttrs(id attrs, CGSize scr) { return DMSMWindowFrameOfAttrs(attrs, scr); }
MSBD_INTERNAL void MSBDMSWCore_DMSMBringToFront(NSString *key) { DMSMBringToFront(key); }
MSBD_INTERNAL __typeof__(gSMCards) *MSBDMSWCore_gSMCards_ref(void) { return &gSMCards; }
MSBD_INTERNAL UIView *MSBDMSWCore_DMSMCardFor(NSString *key) { return DMSMCardFor(key); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMCardHasBar(UIView *card) { return DMSMCardHasBar(card); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMWorkspaceBusy(void) { return DMSMWorkspaceBusy(); }
MSBD_INTERNAL NSArray<NSString *> *MSBDMSWCore_DMSMFitMinimizedIn(NSArray<NSString *> *keys, NSDictionary<NSString *, NSString *> *slots) { return DMSMFitMinimizedIn(keys, slots); }
MSBD_INTERNAL void MSBDMSWCore_DMSMFitTick(BOOL force) { DMSMFitTick(force); }
MSBD_INTERNAL CGFloat MSBDMSWCore_DMAutoHideSMSlideDrawn(UIView *bar) { return DMAutoHideSMSlideDrawn(bar); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMStripPresentationEnd(NSString *why) { return DMSMStripPresentationEnd(why); }
MSBD_INTERNAL void MSBDMSWCore_DMSMNoteRemoving(NSString *key, id stage) { DMSMNoteRemoving(key, stage); }
MSBD_INTERNAL void MSBDMSWCore_DMSMGoHomeForReal(NSString *why) { DMSMGoHomeForReal(why); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMHomeStateOf(id state, long long *env, id *stage) { return DMSMHomeStateOf(state, env, stage); }
MSBD_INTERNAL __typeof__(gSMRestoreDone) *MSBDMSWCore_gSMRestoreDone_ref(void) { return &gSMRestoreDone; }
MSBD_INTERNAL void MSBDMSWCore_DMSM17DiagSoon(void) { DMSM17DiagSoon(); }
MSBD_INTERNAL void MSBDMSWCore_DMTitleRecordMovedView(UIView *v) { DMTitleRecordMovedView(v); }
MSBD_INTERNAL BOOL MSBDMSWCore_DMCSRecording(void) { return DMCSRecording(); }
MSBD_INTERNAL UIView *MSBDMSWCore_DMKeepCoveredActive(UIView *top) { return DMKeepCoveredActive(top); }
