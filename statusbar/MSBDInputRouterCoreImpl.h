// MSBDInputRouterCoreImpl.h -- included at the end of StatusBar.x only: the hidden trampolines MSBDInputRouterCore.h declares.
// (behaviour-preserving mechanical move from StatusBar.x, Wave 2 M10)
#pragma once
#include "MSBDInputRouterCore.h"

MSBD_INTERNAL BOOL MSBDInputCore_DMButtonPointerEffects(void) { return DMButtonPointerEffects(); }
MSBD_INTERNAL __typeof__(gSMKeyboardShown) *MSBDInputCore_gSMKeyboardShown_ref(void) { return &gSMKeyboardShown; }
MSBD_INTERNAL __typeof__(gSMKeyboardFrame) *MSBDInputCore_gSMKeyboardFrame_ref(void) { return &gSMKeyboardFrame; }
MSBD_INTERNAL __typeof__(gSMBehindDock) *MSBDInputCore_gSMBehindDock_ref(void) { return &gSMBehindDock; }
MSBD_INTERNAL void MSBDInputCore_DMGateTimer(NSTimer *t) { DMGateTimer(t); }
MSBD_INTERNAL __typeof__(gStockBar) *MSBDInputCore_gStockBar_ref(void) { return &gStockBar; }
MSBD_INTERNAL BOOL MSBDInputCore_DMStockBarPending(void) { return DMStockBarPending(); }
MSBD_INTERNAL __typeof__(gKCYours) *MSBDInputCore_gKCYours_ref(void) { return &gKCYours; }
MSBD_INTERNAL id MSBDInputCore_DMCall(id obj, NSString *name) { return DMCall(obj, name); }
MSBD_INTERNAL id MSBDInputCore_DMSBManager(const char *cls) { return DMSBManager(cls); }
MSBD_INTERNAL NSString *MSBDInputCore_DMBoolStr(id obj, NSString *name) { return DMBoolStr(obj, name); }
MSBD_INTERNAL BOOL MSBDInputCore_DMControlCenterActive(void) { return DMControlCenterActive(); }
MSBD_INTERNAL BOOL MSBDInputCore_DMGARefuses(NSString *what) { return DMGARefuses(what); }
MSBD_INTERNAL void MSBDInputCore_DMOpenURL(NSString *urlString, NSString *tag) { DMOpenURL(urlString, tag); }
MSBD_INTERNAL BOOL MSBDInputCore_DMAppNeedsFullScreen(NSString *bundleID) { return DMAppNeedsFullScreen(bundleID); }
MSBD_INTERNAL id MSBDInputCore_DMSwitcherController(void) { return DMSwitcherController(); }
MSBD_INTERNAL bool MSBDInputCore_MSBDQuitCmdQMatches(long keyCode, const char *charsIgnoreMods, unsigned long long modifierFlags, bool customTakesCmdQ, bool isRecording) { return MSBDQuitCmdQMatches(keyCode, charsIgnoreMods, modifierFlags, customTakesCmdQ, isRecording); }
MSBD_INTERNAL bool MSBDInputCore_MSBDQuitAppKeepsCmdQ(const char *bundleID) { return MSBDQuitAppKeepsCmdQ(bundleID); }
MSBD_INTERNAL uint64_t MSBDInputCore_MSBDQuitStateWord(bool macBarListening, bool customTakesCmdQ) { return MSBDQuitStateWord(macBarListening, customTakesCmdQ); }
MSBD_INTERNAL void MSBDInputCore_DMForceQuit(SBApplication *app) { DMForceQuit(app); }
MSBD_INTERNAL SBApplication *MSBDInputCore_DMFrontApp(void) { return DMFrontApp(); }
MSBD_INTERNAL BOOL MSBDInputCore_DMHomeIsOurs(void) { return DMHomeIsOurs(); }
MSBD_INTERNAL BOOL MSBDInputCore_DMHomeFromKeys(void) { return DMHomeFromKeys(); }
MSBD_INTERNAL void MSBDInputCore_DMMinimize(void) { DMMinimize(); }
MSBD_INTERNAL __typeof__(gEnginePref) *MSBDInputCore_gEnginePref_ref(void) { return &gEnginePref; }
MSBD_INTERNAL __typeof__(gAerialFlavor) *MSBDInputCore_gAerialFlavor_ref(void) { return &gAerialFlavor; }
MSBD_INTERNAL BOOL MSBDInputCore_DMSBIsBarWindowName(NSString *name) { return DMSBIsBarWindowName(name); }
MSBD_INTERNAL BOOL MSBDInputCore_DMAerialInstalled(void) { return DMAerialInstalled(); }
MSBD_INTERNAL BOOL MSBDInputCore_DMAerialToggleOn(void) { return DMAerialToggleOn(); }
MSBD_INTERNAL DMEngine MSBDInputCore_DMActiveEngine(void) { return DMActiveEngine(); }
MSBD_INTERNAL NSString *MSBDInputCore_DMSMNormEncoding(const char *e) { return DMSMNormEncoding(e); }
MSBD_INTERNAL NSString *MSBDInputCore_DMSMSigOfMethod(Method m) { return DMSMSigOfMethod(m); }
MSBD_INTERNAL long long MSBDInputCore_DMSMAttrTimeOr(id attrs, long long dflt) { return DMSMAttrTimeOr(attrs, dflt); }
MSBD_INTERNAL NSArray *MSBDInputCore_DMSMRecentStages(void) { return DMSMRecentStages(); }
MSBD_INTERNAL NSDictionary *MSBDInputCore_DMSMStageItemsMap(id stage) { return DMSMStageItemsMap(stage); }
MSBD_INTERNAL BOOL MSBDInputCore_DMSMGestureLive(void) { return DMSMGestureLive(); }
MSBD_INTERNAL int MSBDInputCore_DMSMLayoutGen(void) { return DMSMLayoutGen(); }
MSBD_INTERNAL __typeof__(kSM17MinWindowHeight) *MSBDInputCore_kSM17MinWindowHeight_ref(void) { return &kSM17MinWindowHeight; }
MSBD_INTERNAL BOOL MSBDInputCore_DMSMEngine(void) { return DMSMEngine(); }
MSBD_INTERNAL UIView *MSBDInputCore_DMFindMilkyWayWindow(NSString *bundleID) { return DMFindMilkyWayWindow(bundleID); }
MSBD_INTERNAL __typeof__(gDockMenuOpen) *MSBDInputCore_gDockMenuOpen_ref(void) { return &gDockMenuOpen; }
MSBD_INTERNAL void MSBDInputCore_DMHomeFolderMovedOn(NSString *what) { DMHomeFolderMovedOn(what); }
MSBD_INTERNAL BOOL MSBDInputCore_DMWindowMinimized(UIView *window) { return DMWindowMinimized(window); }
MSBD_INTERNAL __typeof__(gSoftKeyboardH) *MSBDInputCore_gSoftKeyboardH_ref(void) { return &gSoftKeyboardH; }
MSBD_INTERNAL BOOL MSBDInputCore_DMSwitcherVisible(void) { return DMSwitcherVisible(); }
MSBD_INTERNAL __typeof__(gLastWindowFrames) *MSBDInputCore_gLastWindowFrames_ref(void) { return &gLastWindowFrames; }
MSBD_INTERNAL SBApplication *MSBDInputCore_DMAppForBundle(NSString *bundleID) { return DMAppForBundle(bundleID); }
MSBD_INTERNAL UIWindow *MSBDInputCore_DMZetsuWindowFor(NSString *bundleID) { return DMZetsuWindowFor(bundleID); }
MSBD_INTERNAL __typeof__(kZetsuGripLKey) *MSBDInputCore_kZetsuGripLKey_ref(void) { return &kZetsuGripLKey; }
MSBD_INTERNAL __typeof__(kZetsuGripRKey) *MSBDInputCore_kZetsuGripRKey_ref(void) { return &kZetsuGripRKey; }
MSBD_INTERNAL SBApplication *MSBDInputCore_DMActiveApp(void) { return DMActiveApp(); }
MSBD_INTERNAL BOOL MSBDInputCore_DMLockUp(id mgr) { return DMLockUp(mgr); }
MSBD_INTERNAL NSArray<UIWindow *> *MSBDInputCore_DMAllWindows(void) { return DMAllWindows(); }
MSBD_INTERNAL NSArray<UIView *> *MSBDInputCore_DMAerialStages(void) { return DMAerialStages(); }
MSBD_INTERNAL BOOL MSBDInputCore_DMWindowWorkNeeded(void) { return DMWindowWorkNeeded(); }
MSBD_INTERNAL id MSBDInputCore_DMStageValue(UIView *stage, NSArray<NSString *> *keys) { return DMStageValue(stage, keys); }
MSBD_INTERNAL NSString *MSBDInputCore_DMStageBundle(UIView *stage) { return DMStageBundle(stage); }
MSBD_INTERNAL BOOL MSBDInputCore_DMStageMinimized(UIView *stage) { return DMStageMinimized(stage); }
MSBD_INTERNAL UIView *MSBDInputCore_DMStageForBundle(NSString *bundleID) { return DMStageForBundle(bundleID); }
MSBD_INTERNAL __typeof__(gMoveKeepsOrder) *MSBDInputCore_gMoveKeepsOrder_ref(void) { return &gMoveKeepsOrder; }
MSBD_INTERNAL void MSBDInputCore_DMAerialMoveStage(UIView *stage, CGRect target, void (^done)(void)) { DMAerialMoveStage(stage, target, done); }
MSBD_INTERNAL BOOL MSBDInputCore_DMBehindDockHas(NSString *bundle) { return DMBehindDockHas(bundle); }
MSBD_INTERNAL void MSBDInputCore_DMBehindDockPlacedByUs(UIView *v, NSString *why) { DMBehindDockPlacedByUs(v, why); }
MSBD_INTERNAL CGSize MSBDInputCore_DMEngineWindowMin(void) { return DMEngineWindowMin(); }
MSBD_INTERNAL __typeof__(gSMTurnPlaced) *MSBDInputCore_gSMTurnPlaced_ref(void) { return &gSMTurnPlaced; }
MSBD_INTERNAL int MSBDInputCore_DMDockSideNow(CGSize screen) { return DMDockSideNow(screen); }
MSBD_INTERNAL CGRect MSBDInputCore_DMLayoutFrame(NSString *name) { return DMLayoutFrame(name); }
MSBD_INTERNAL CGRect MSBDInputCore_DMLayoutFrameInArea(NSString *name, CGRect u, CGSize screen) { return DMLayoutFrameInArea(name, u, screen); }
MSBD_INTERNAL __typeof__(gWindowKeysOn) *MSBDInputCore_gWindowKeysOn_ref(void) { return &gWindowKeysOn; }
MSBD_INTERNAL __typeof__(gTitleDoubleTap) *MSBDInputCore_gTitleDoubleTap_ref(void) { return &gTitleDoubleTap; }
MSBD_INTERNAL void MSBDInputCore_DMFitGroupForget(NSString *bundleID) { DMFitGroupForget(bundleID); }
MSBD_INTERNAL NSString *MSBDInputCore_DMSMWindowKeyOf(NSString *key) { return DMSMWindowKeyOf(key); }
MSBD_INTERNAL void MSBDInputCore_DMSMFitLetGo(NSString *key) { DMSMFitLetGo(key); }
MSBD_INTERNAL __typeof__(gPreferRememberedFrame) *MSBDInputCore_gPreferRememberedFrame_ref(void) { return &gPreferRememberedFrame; }
MSBD_INTERNAL __typeof__(kStageTurnPlacedKey) *MSBDInputCore_kStageTurnPlacedKey_ref(void) { return &kStageTurnPlacedKey; }
MSBD_INTERNAL BOOL MSBDInputCore_DMWorkspaceIdle(void) { return DMWorkspaceIdle(); }
MSBD_INTERNAL void MSBDInputCore_DMWindowLayout(NSString *name) { DMWindowLayout(name); }
MSBD_INTERNAL __typeof__(kMWGripKey) *MSBDInputCore_kMWGripKey_ref(void) { return &kMWGripKey; }
MSBD_INTERNAL __typeof__(kStageGripBLKey) *MSBDInputCore_kStageGripBLKey_ref(void) { return &kStageGripBLKey; }
MSBD_INTERNAL __typeof__(kStageGripBRKey) *MSBDInputCore_kStageGripBRKey_ref(void) { return &kStageGripBRKey; }
MSBD_INTERNAL __typeof__(kStageClosingKey) *MSBDInputCore_kStageClosingKey_ref(void) { return &kStageClosingKey; }
MSBD_INTERNAL __typeof__(kStageEnteringKey) *MSBDInputCore_kStageEnteringKey_ref(void) { return &kStageEnteringKey; }
MSBD_INTERNAL BOOL MSBDInputCore_DMLayoutNotesHeld(void) { return DMLayoutNotesHeld(); }
MSBD_INTERNAL BOOL MSBDInputCore_DMHardwareKeyboardAttached(void) { return DMHardwareKeyboardAttached(); }
MSBD_INTERNAL CGPoint MSBDInputCore_DMScreenToNative(CGPoint s, long orientation, CGSize native) { return DMScreenToNative(s, orientation, native); }
MSBD_INTERNAL NSString *MSBDInputCore_DMIconViewApp(id iconView) { return DMIconViewApp(iconView); }
MSBD_INTERNAL __typeof__(gOverlay) *MSBDInputCore_gOverlay_ref(void) { return &gOverlay; }
MSBD_INTERNAL __typeof__(gMenuWindow) *MSBDInputCore_gMenuWindow_ref(void) { return &gMenuWindow; }
MSBD_INTERNAL __typeof__(gDMMenuScrollTurn) *MSBDInputCore_gDMMenuScrollTurn_ref(void) { return &gDMMenuScrollTurn; }
MSBD_INTERNAL BOOL MSBDInputCore_DMOverlayEscape(UIWindow *inWindow) { return DMOverlayEscape(inWindow); }
MSBD_INTERNAL long MSBDInputCore_DMRealInterfaceOrientation(void) { return DMRealInterfaceOrientation(); }
MSBD_INTERNAL void MSBDInputCore_DMOpenApp(NSString *bundleID) { DMOpenApp(bundleID); }
#if DEBUG
MSBD_INTERNAL NSUInteger MSBDInputCore_DMUnpinnedVisibleWindowCount(void) { return DMUnpinnedVisibleWindowCount(); }
MSBD_INTERNAL NSUInteger MSBDInputCore_DMNativeUnpinnedVisibleWindowCount(void) { return DMNativeUnpinnedVisibleWindowCount(); }
#endif
MSBD_INTERNAL void MSBDInputCore_DMMinimizeAllForHome(void) { DMMinimizeAllForHome(); }
MSBD_INTERNAL void MSBDInputCore_DMMinimizeNativeWindowsForHome(void) { DMMinimizeNativeWindowsForHome(); }
MSBD_INTERNAL __typeof__(gBlockPointerPull) *MSBDInputCore_gBlockPointerPull_ref(void) { return &gBlockPointerPull; }
MSBD_INTERNAL __typeof__(kA5GripBLKey) *MSBDInputCore_kA5GripBLKey_ref(void) { return &kA5GripBLKey; }
MSBD_INTERNAL __typeof__(kA5GripBRKey) *MSBDInputCore_kA5GripBRKey_ref(void) { return &kA5GripBRKey; }
MSBD_INTERNAL CGPoint *MSBDInputCore_DMA5CornerOffsetAt(UIView *stage) { return DMA5CornerOffsetAt(stage); }
MSBD_INTERNAL CGRect *MSBDInputCore_DMA5ResizeStartAt(UIView *stage) { return DMA5ResizeStartAt(stage); }
MSBD_INTERNAL __typeof__(kA5MinWatchedKey) *MSBDInputCore_kA5MinWatchedKey_ref(void) { return &kA5MinWatchedKey; }
MSBD_INTERNAL void MSBDInputCore_DMA5HoldStageAt(UIView *stage, CGRect target, CFTimeInterval until) { DMA5HoldStageAt(stage, target, until); }
MSBD_INTERNAL BOOL MSBDInputCore_DMBeingSwitchedOff(void) { return DMBeingSwitchedOff(); }
MSBD_INTERNAL BOOL MSBDInputCore_DMCoverSheetShown(void) { return DMCoverSheetShown(); }
MSBD_INTERNAL void MSBDInputCore_DMAutoHideRefreshTimerIfStarted(void) { DMAutoHideRefreshTimerIfStarted(); }
MSBD_INTERNAL BOOL MSBDInputCore_DMAutoHideActive(void) { return DMAutoHideActive(); }
MSBD_INTERNAL void MSBDInputCore_DMAutoHideTVSystemHover(UIHoverGestureRecognizer *g, BOOL inside) { DMAutoHideTVSystemHover(g, inside); }
MSBD_INTERNAL void MSBDInputCore_DMAutoHideTVPointerOnIPad(void) { DMAutoHideTVPointerOnIPad(); }
MSBD_INTERNAL BOOL MSBDInputCore_DMAutoHideHandlePointerPull(void) { return DMAutoHideHandlePointerPull(); }
MSBD_INTERNAL void MSBDInputCore_DMAutoHideIPadHover(CGPoint n, BOOL inside) { DMAutoHideIPadHover(n, inside); }
MSBD_INTERNAL id MSBDInputCore_DMSMStageOf(NSString *key) { return DMSMStageOf(key); }
MSBD_INTERNAL NSString *MSBDInputCore_DMSMItemKey(id item) { return DMSMItemKey(item); }
MSBD_INTERNAL id MSBDInputCore_DMSMItemFor(id stage, NSString *key, id *attrsOut) { return DMSMItemFor(stage, key, attrsOut); }
MSBD_INTERNAL BOOL MSBDInputCore_DMSMAttrsFullScreen(id attrs) { return DMSMAttrsFullScreen(attrs); }
MSBD_INTERNAL BOOL MSBDInputCore_DMSMTitleBarDragTouch(id manager, UIGestureRecognizer *g, UITouch *t) { return DMSMTitleBarDragTouch(manager, g, t); }
MSBD_INTERNAL NSArray<NSString *> *MSBDInputCore_DMSMWindowKeys(void) { return DMSMWindowKeys(); }
MSBD_INTERNAL id MSBDInputCore_DMSMWorkingStage(void) { return DMSMWorkingStage(); }
MSBD_INTERNAL NSDictionary<NSString *, NSValue *> *MSBDInputCore_DMSMOpenWindowFrames(void) { return DMSMOpenWindowFrames(); }
MSBD_INTERNAL CGRect MSBDInputCore_DMSMUsableAreaForStage(id stage, CGSize *screenOut) { return DMSMUsableAreaForStage(stage, screenOut); }
MSBD_INTERNAL CGRect MSBDInputCore_DMSMLayoutFrameIn(NSString *name, CGRect u, CGSize screen) { return DMSMLayoutFrameIn(name, u, screen); }
MSBD_INTERNAL BOOL MSBDInputCore_DMSMApplyLayoutsIn(NSDictionary<NSString *, NSString *> *bundleToLayout, id stage) { return DMSMApplyLayoutsIn(bundleToLayout, stage); }
MSBD_INTERNAL BOOL MSBDInputCore_DMSMApplyPlacesIn(NSDictionary<NSString *, id> *bundleToLayout, id stage) { return DMSMApplyPlacesIn(bundleToLayout, stage); }
MSBD_INTERNAL BOOL MSBDInputCore_DMSMTurnSettling(void) { return DMSMTurnSettling(); }
MSBD_INTERNAL BOOL MSBDInputCore_DMSMFree(void) { return DMSMFree(); }
MSBD_INTERNAL BOOL MSBDInputCore_DMSMWindowDragLeavesTouch(id manager, UIGestureRecognizer *g, UITouch *t) { return DMSMWindowDragLeavesTouch(manager, g, t); }
MSBD_INTERNAL BOOL MSBDInputCore_DMSMDockOwnsKeyboard(void) { return DMSMDockOwnsKeyboard(); }
MSBD_INTERNAL void MSBDInputCore_DMSMMinimizeUnpinnedForHome(NSString *why) { DMSMMinimizeUnpinnedForHome(why); }
MSBD_INTERNAL BOOL MSBDInputCore_DMSMHomeStateOf(id state, long long *env, id *stage) { return DMSMHomeStateOf(state, env, stage); }
MSBD_INTERNAL BOOL MSBDInputCore_DMSMHomeUILocked(void) { return DMSMHomeUILocked(); }
MSBD_INTERNAL id MSBDInputCore_DMSMHomeSwitcherController(void) { return DMSMHomeSwitcherController(); }
MSBD_INTERNAL id MSBDInputCore_DMSMHomeCurrentState(void) { return DMSMHomeCurrentState(); }
MSBD_INTERNAL BOOL MSBDInputCore_DMBarRevealPointerPull(void) { return DMBarRevealPointerPull(); }
