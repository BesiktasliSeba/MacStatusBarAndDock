// MSBDDisplayRegistryCoreImpl.h -- included at the end of StatusBar.x only: the hidden trampolines MSBDDisplayRegistryCore.h declares.
// (behaviour-preserving mechanical move from StatusBar.x, Wave 2 M03)
#pragma once
#include "MSBDDisplayRegistryCore.h"

MSBD_INTERNAL __typeof__(gNativeLayer) *MSBDDispCore_gNativeLayer_ref(void) { return &gNativeLayer; }
MSBD_INTERNAL __typeof__(gFinderOn) *MSBDDispCore_gFinderOn_ref(void) { return &gFinderOn; }
MSBD_INTERNAL BOOL MSBDDispCore_DMNativeMayOpen(NSString *what) { return DMNativeMayOpen(what); }
MSBD_INTERNAL DMNativeWindow *MSBDDispCore_DMNativeActiveApp(void) { return DMNativeActiveApp(); }
MSBD_INTERNAL CGRect MSBDDispCore_DMNativeDesktop(void) { return DMNativeDesktop(); }
MSBD_INTERNAL __typeof__(gDMInCtor) *MSBDDispCore_gDMInCtor_ref(void) { return &gDMInCtor; }
MSBD_INTERNAL __typeof__(gDMMenuSize) *MSBDDispCore_gDMMenuSize_ref(void) { return &gDMMenuSize; }
MSBD_INTERNAL __typeof__(gDMMenuScreen) *MSBDDispCore_gDMMenuScreen_ref(void) { return &gDMMenuScreen; }
MSBD_INTERNAL __typeof__(gCopies) *MSBDDispCore_gCopies_ref(void) { return &gCopies; }
#if DEBUG
MSBD_INTERNAL __typeof__(gAllBarCopies) *MSBDDispCore_gAllBarCopies_ref(void) { return &gAllBarCopies; }
#endif
MSBD_INTERNAL UIColor *MSBDDispCore_DMLightColor(NSInteger i) { return DMLightColor(i); }
MSBD_INTERNAL __typeof__(kDispLabelKey) *MSBDDispCore_kDispLabelKey_ref(void) { return &kDispLabelKey; }
MSBD_INTERNAL __typeof__(kDispPillKey) *MSBDDispCore_kDispPillKey_ref(void) { return &kDispPillKey; }
#if DEBUG
MSBD_INTERNAL BOOL MSBDDispCore_DMTestFlagNow(const char *path) { return DMTestFlagNow(path); }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gDMDockHideTVTest) *MSBDDispCore_gDMDockHideTVTest_ref(void) { return &gDMDockHideTVTest; }
#endif
MSBD_INTERNAL __typeof__(gStockBar) *MSBDDispCore_gStockBar_ref(void) { return &gStockBar; }
MSBD_INTERNAL id MSBDDispCore_DMCall(id obj, NSString *name) { return DMCall(obj, name); }
MSBD_INTERNAL BOOL MSBDDispCore_DMControlCenterActive(void) { return DMControlCenterActive(); }
MSBD_INTERNAL BOOL MSBDDispCore_DMGARefuses(NSString *what) { return DMGARefuses(what); }
MSBD_INTERNAL id MSBDDispCore_DMSwitcherController(void) { return DMSwitcherController(); }
MSBD_INTERNAL void MSBDDispCore_DMForceQuitBundle(NSString *bundleID) { DMForceQuitBundle(bundleID); }
MSBD_INTERNAL SBApplication *MSBDDispCore_DMFrontApp(void) { return DMFrontApp(); }
MSBD_INTERNAL double MSBDDispCore_DMProcessAge(void) { return DMProcessAge(); }
MSBD_INTERNAL BOOL MSBDDispCore_DMWindowingEnabled(void) { return DMWindowingEnabled(); }
MSBD_INTERNAL DMEngine MSBDDispCore_DMActiveEngine(void) { return DMActiveEngine(); }
MSBD_INTERNAL NSString *MSBDDispCore_DMTopStageBundle(void) { UIView *top = DMTopStage(); return top ? DMStageBundle(top) : nil; }
#if DEBUG
MSBD_INTERNAL const long long *MSBDDispCore_DMSMRepairRoleList(size_t *n) { return DMSMRepairRoleList(n); }
#endif
MSBD_INTERNAL BOOL MSBDDispCore_DMSMSigOK(id obj, SEL sel, NSString *want, const char *what) { return DMSMSigOK(obj, sel, want, what); }
MSBD_INTERNAL NSString *MSBDDispCore_DMSMSigObjObj(void) { return DMSMSigObjObj(); }
#if DEBUG
MSBD_INTERNAL NSString *MSBDDispCore_DMSMSigVoidObj(void) { return DMSMSigVoidObj(); }
MSBD_INTERNAL NSString *MSBDDispCore_DMSMSigRequestOnDisplay(void) { return DMSMSigRequestOnDisplay(); }
MSBD_INTERNAL id MSBDDispCore_DMSMCoordinator(void) { return DMSMCoordinator(); }
#endif
MSBD_INTERNAL NSArray *MSBDDispCore_DMSMRecentStages(void) { return DMSMRecentStages(); }
MSBD_INTERNAL NSDictionary *MSBDDispCore_DMSMStageItemsMap(id stage) { return DMSMStageItemsMap(stage); }
MSBD_INTERNAL NSString *MSBDDispCore_DMSMItemBundle(id item) { return DMSMItemBundle(item); }
MSBD_INTERNAL id MSBDDispCore_DMSMStageDisplayIdentity(id stage) { return DMSMStageDisplayIdentity(stage); }
MSBD_INTERNAL __typeof__(gDMSMModelChanged) *MSBDDispCore_gDMSMModelChanged_ref(void) { return &gDMSMModelChanged; }
#if DEBUG
MSBD_INTERNAL BOOL MSBDDispCore_DMSMCtxCanWrite(id ctx) { return DMSMCtxCanWrite(ctx); }
MSBD_INTERNAL void MSBDDispCore_DMSMCtxMarkOurs(id ctx) { DMSMCtxMarkOurs(ctx); }
MSBD_INTERNAL id MSBDDispCore_DMSMEmptyEntity(void) { return DMSMEmptyEntity(); }
MSBD_INTERNAL NSString *MSBDDispCore_DMSMSigVoidLong(void) { return DMSMSigVoidLong(); }
#endif
MSBD_INTERNAL BOOL MSBDDispCore_DMSMEngine(void) { return DMSMEngine(); }
MSBD_INTERNAL BOOL MSBDDispCore_DMSwitcherVisible(void) { return DMSwitcherVisible(); }
MSBD_INTERNAL SBApplication *MSBDDispCore_DMAppForBundle(NSString *bundleID) { return DMAppForBundle(bundleID); }
MSBD_INTERNAL BOOL MSBDDispCore_DMWindowsOwnStatusBar(void) { return DMWindowsOwnStatusBar(); }
MSBD_INTERNAL SBApplication *MSBDDispCore_DMActiveApp(void) { return DMActiveApp(); }
MSBD_INTERNAL BOOL MSBDDispCore_DMScreenOnAndUnlocked(void) { return DMScreenOnAndUnlocked(); }
#if DEBUG
MSBD_INTERNAL void MSBDDispCore_DMSymbolize(unsigned long long a) { DMSymbolize(a); }
#endif
MSBD_INTERNAL __typeof__(gDMSnapDepth) *MSBDDispCore_gDMSnapDepth_ref(void) { return &gDMSnapDepth; }
MSBD_INTERNAL void MSBDDispCore_DMSnapInvalidate(void) { DMSnapInvalidate(); }
MSBD_INTERNAL NSArray<UIWindow *> *MSBDDispCore_DMAllWindows(void) { return DMAllWindows(); }
MSBD_INTERNAL BOOL MSBDDispCore_DMDockAutoHideLive(BOOL *loaded) { return DMDockAutoHideLive(loaded); }
MSBD_INTERNAL NSString *MSBDDispCore_DMSMNewestKeyIn(id stage) { return DMSMNewestKeyIn(stage); }
#if DEBUG
MSBD_INTERNAL void MSBDDispCore_DMDockAutoHideSMPass(void) { DMDockAutoHideSMPass(); }
#endif
MSBD_INTERNAL void MSBDDispCore_DMLightAction(NSInteger which) { DMLightAction(which); }
MSBD_INTERNAL BOOL MSBDDispCore_DMHardwareKeyboardAttached(void) { return DMHardwareKeyboardAttached(); }
MSBD_INTERNAL __typeof__(gRestoringWindows) *MSBDDispCore_gRestoringWindows_ref(void) { return &gRestoringWindows; }
MSBD_INTERNAL id MSBDDispCore_DMKeyboardFocusController(void) { return DMKeyboardFocusController(); }
MSBD_INTERNAL NSString *MSBDDispCore_DMBundleOfSceneID(id scene) { return DMBundleOfSceneID(scene); }
MSBD_INTERNAL BOOL MSBDDispCore_DMKBUserFocusRequest(id kfc, id scene, NSString *why) { return DMKBUserFocusRequest(kfc, scene, why); }
MSBD_INTERNAL id MSBDDispCore_DMKBSceneForApp(NSString *app) { return DMKBSceneForApp(app); }
MSBD_INTERNAL __typeof__(gOverlay) *MSBDDispCore_gOverlay_ref(void) { return &gOverlay; }
MSBD_INTERNAL UIView *MSBDDispCore_DMMenuHost(void) { return DMMenuHost(); }
MSBD_INTERNAL id MSBDDispCore_DMSpringBoardFocusLock(UIWindow *w, NSString *why) { return DMSpringBoardFocusLock(w, why); }
MSBD_INTERNAL void MSBDDispCore_DMCloseOverlay(void) { DMCloseOverlay(); }
MSBD_INTERNAL UIUserInterfaceStyle MSBDDispCore_DMSystemInterfaceStyle(void) { return DMSystemInterfaceStyle(); }
MSBD_INTERNAL UIControl *MSBDDispCore_DMMakeOverlay(UIView *host, CGFloat dimAlpha) { return DMMakeOverlay(host, dimAlpha); }
MSBD_INTERNAL dispatch_block_t MSBDDispCore_DMCloseThen(dispatch_block_t action) { return DMCloseThen(action); }
MSBD_INTERNAL BOOL MSBDDispCore_DMTitleTapWithMenuOpen(UIButton *btn) { return DMTitleTapWithMenuOpen(btn); }
MSBD_INTERNAL void MSBDDispCore_DMPresentMenu(UIButton *btn, const void *labelKey, const void *pillKey, NSArray *items) { DMPresentMenu(btn, labelKey, pillKey, items); }
MSBD_INTERNAL void MSBDDispCore_DMOpenStatusBarSettings(uint32_t target) { DMOpenStatusBarSettings(target); }
MSBD_INTERNAL UIView *MSBDDispCore_DMA5ComingBackTop(void) { return DMA5ComingBackTop(); }
MSBD_INTERNAL __typeof__(gEngineWarningWindow) *MSBDDispCore_gEngineWarningWindow_ref(void) { return &gEngineWarningWindow; }
MSBD_INTERNAL __typeof__(gWelcomeWindow) *MSBDDispCore_gWelcomeWindow_ref(void) { return &gWelcomeWindow; }
MSBD_INTERNAL BOOL MSBDDispCore_DMWelcomePref(CFStringRef key) { return DMWelcomePref(key); }
MSBD_INTERNAL void MSBDDispCore_DMWelcomeSetPref(CFStringRef key, CFPropertyListRef value) { DMWelcomeSetPref(key, value); }
MSBD_INTERNAL BOOL MSBDDispCore_DMCoverSheetShown(void) { return DMCoverSheetShown(); }
#if DEBUG
MSBD_INTERNAL id MSBDDispCore_DMBarSizeObjectOf(id o, const char *name) { return DMBarSizeObjectOf(o, name); }
#endif
MSBD_INTERNAL int MSBDDispCore_DMTVBarSizeNow(void) { return DMTVBarSizeNow(); }
MSBD_INTERNAL BOOL MSBDDispCore_DMSMStageShownOnDisplay(id al, id identity) { return DMSMStageShownOnDisplay(al, identity); }
MSBD_INTERNAL BOOL MSBDDispCore_DMSMWindowAction(NSString *key, NSString *name) { return DMSMWindowAction(key, name); }
MSBD_INTERNAL id MSBDDispCore_DMSMIdentityOfScreen(UIScreen *sc) { return DMSMIdentityOfScreen(sc); }
MSBD_INTERNAL BOOL MSBDDispCore_DMSMIsMainIdentity(id identity) { return DMSMIsMainIdentity(identity); }
MSBD_INTERNAL BOOL MSBDDispCore_DMSMRedLight(NSString *key) { return DMSMRedLight(key); }
MSBD_INTERNAL id MSBDDispCore_DMSMStageOf(NSString *key) { return DMSMStageOf(key); }
MSBD_INTERNAL id MSBDDispCore_DMSMIPadStageShown(void) { return DMSMIPadStageShown(); }
MSBD_INTERNAL id MSBDDispCore_DMSMFrontStageOnDisplay(id identity) { return DMSMFrontStageOnDisplay(identity); }
#if DEBUG
MSBD_INTERNAL NSString *MSBDDispCore_DMSMItemKey(id item) { return DMSMItemKey(item); }
#endif
MSBD_INTERNAL id MSBDDispCore_DMSMItemFor(id stage, NSString *key, id *attrsOut) { return DMSMItemFor(stage, key, attrsOut); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDDispCore_DMSMRequestWindow(NSString *key, id attrs, long policy) { return DMSMRequestWindow(key, attrs, policy); }
#endif
MSBD_INTERNAL NSString *MSBDDispCore_DMSMFullScreenKeyIn(id stage) { return DMSMFullScreenKeyIn(stage); }
MSBD_INTERNAL BOOL MSBDDispCore_DMSMRequestStageOrderAs(id stage, NSDictionary *timeByItem, id frontItem, BOOL activates) { return DMSMRequestStageOrderAs(stage, timeByItem, frontItem, activates); }
MSBD_INTERNAL BOOL MSBDDispCore_DMSMToggleZoom(NSString *key) { return DMSMToggleZoom(key); }
MSBD_INTERNAL BOOL MSBDDispCore_DMSMItemInFront(NSDictionary *map, id item, long long *newest) { return DMSMItemInFront(map, item, newest); }
MSBD_INTERNAL __typeof__(gSMFullActive) *MSBDDispCore_gSMFullActive_ref(void) { return &gSMFullActive; }
MSBD_INTERNAL id MSBDDispCore_DMSwitcherObjCall(id obj, NSString *name) { return DMSwitcherObjCall(obj, name); }
MSBD_INTERNAL CGRect MSBDDispCore_DMSMUsableAreaForIdentity(id identity, CGSize *screenOut) { return DMSMUsableAreaForIdentity(identity, screenOut); }
MSBD_INTERNAL BOOL MSBDDispCore_DMSMHomeStateOf(id state, long long *env, id *stage) { return DMSMHomeStateOf(state, env, stage); }
MSBD_INTERNAL void MSBDDispCore_DMSnapForgetSMFront(void) { DMSnapForgetSMFront(); }
MSBD_INTERNAL void MSBDDispCore_DMSMFullScreenActiveEnd(void) { DMSMFullScreenActiveEnd(); }
