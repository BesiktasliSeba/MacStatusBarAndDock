// MSBDDisplayRegistryCore.h -- the core's types, macros and functions that MSBDDisplayRegistry.m uses (Wave 2 M03).
// Each core function or static variable is reached through a hidden trampoline defined at the end of StatusBar.x
// (MSBDDisplayRegistryCoreImpl.h); inside MSBDDisplayRegistry.m the macros below preserve the moved code's exact names.
// (behaviour-preserving mechanical move from StatusBar.x, Wave 2 M03)
#pragma once
#include "../common/CrossPartAPI.h"

#ifdef MSBD_DISP_MODULE_TU
static const CGFloat kNWTitleH = 30.0;
static const CGFloat kNWCorner = 10.0;
@interface UIResponder (DMNativeFirst)
+ (BOOL)dm_currentFirstResponderIsIn:(UIWindow *)w;
@end
typedef enum { DMEngineNone = 0, DMEngineMilkyWay, DMEngineAerial, DMEngineZetsu } DMEngine;
@interface UIWindow (DMPrivateEarly)
+ (NSArray *)allWindowsIncludingInternalWindows:(BOOL)internal onlyVisibleWindows:(BOOL)visible;
@end
#if DEBUG
@interface NSObject (DMShowResizeHandlesTouchCorners)
- (unsigned long long)allowedTouchResizeCorners;
@end
#endif
#endif

MSBD_INTERNAL UIWindow * __strong (*MSBDDispCore_gNativeLayer_ref(void));
MSBD_INTERNAL BOOL (*MSBDDispCore_gFinderOn_ref(void));
MSBD_INTERNAL BOOL MSBDDispCore_DMNativeMayOpen(NSString *what);
MSBD_INTERNAL DMNativeWindow *MSBDDispCore_DMNativeActiveApp(void);
MSBD_INTERNAL CGRect MSBDDispCore_DMNativeDesktop(void);
MSBD_INTERNAL BOOL (*MSBDDispCore_gDMInCtor_ref(void));
MSBD_INTERNAL int (*MSBDDispCore_gDMMenuSize_ref(void));
MSBD_INTERNAL __weak UIScreen * (*MSBDDispCore_gDMMenuScreen_ref(void));
MSBD_INTERNAL NSHashTable * __strong (*MSBDDispCore_gCopies_ref(void));
#if DEBUG
MSBD_INTERNAL NSHashTable * __strong (*MSBDDispCore_gAllBarCopies_ref(void));
#endif
MSBD_INTERNAL UIColor *MSBDDispCore_DMLightColor(NSInteger i);
MSBD_INTERNAL const void * (*MSBDDispCore_kDispLabelKey_ref(void));
MSBD_INTERNAL const void * (*MSBDDispCore_kDispPillKey_ref(void));
#if DEBUG
MSBD_INTERNAL BOOL MSBDDispCore_DMTestFlagNow(const char *path);
#endif
#if DEBUG
MSBD_INTERNAL int (*MSBDDispCore_gDMDockHideTVTest_ref(void));
#endif
MSBD_INTERNAL BOOL (*MSBDDispCore_gStockBar_ref(void));
MSBD_INTERNAL id MSBDDispCore_DMCall(id obj, NSString *name);
MSBD_INTERNAL BOOL MSBDDispCore_DMControlCenterActive(void);
MSBD_INTERNAL BOOL MSBDDispCore_DMGARefuses(NSString *what);
MSBD_INTERNAL id MSBDDispCore_DMSwitcherController(void);
MSBD_INTERNAL void MSBDDispCore_DMForceQuitBundle(NSString *bundleID);
MSBD_INTERNAL SBApplication *MSBDDispCore_DMFrontApp(void);
MSBD_INTERNAL double MSBDDispCore_DMProcessAge(void);
MSBD_INTERNAL BOOL MSBDDispCore_DMWindowingEnabled(void);
MSBD_INTERNAL DMEngine MSBDDispCore_DMActiveEngine(void);
MSBD_INTERNAL NSString *MSBDDispCore_DMTopStageBundle(void);   // (the app of the engine's top window on the iPad; nil: none shows)
#if DEBUG
MSBD_INTERNAL const long long *MSBDDispCore_DMSMRepairRoleList(size_t *n);
#endif
MSBD_INTERNAL BOOL MSBDDispCore_DMSMSigOK(id obj, SEL sel, NSString *want, const char *what);
MSBD_INTERNAL NSString *MSBDDispCore_DMSMSigObjObj(void);
#if DEBUG
MSBD_INTERNAL NSString *MSBDDispCore_DMSMSigVoidObj(void);
MSBD_INTERNAL NSString *MSBDDispCore_DMSMSigRequestOnDisplay(void);
MSBD_INTERNAL id MSBDDispCore_DMSMCoordinator(void);
#endif
MSBD_INTERNAL NSArray *MSBDDispCore_DMSMRecentStages(void);
MSBD_INTERNAL NSDictionary *MSBDDispCore_DMSMStageItemsMap(id stage);
MSBD_INTERNAL NSString *MSBDDispCore_DMSMItemBundle(id item);
MSBD_INTERNAL id MSBDDispCore_DMSMStageDisplayIdentity(id stage);
MSBD_INTERNAL void (* (*MSBDDispCore_gDMSMModelChanged_ref(void)))(void);
#if DEBUG
MSBD_INTERNAL BOOL MSBDDispCore_DMSMCtxCanWrite(id ctx);
MSBD_INTERNAL void MSBDDispCore_DMSMCtxMarkOurs(id ctx);
MSBD_INTERNAL id MSBDDispCore_DMSMEmptyEntity(void);
MSBD_INTERNAL NSString *MSBDDispCore_DMSMSigVoidLong(void);
#endif
MSBD_INTERNAL BOOL MSBDDispCore_DMSMEngine(void);
MSBD_INTERNAL BOOL MSBDDispCore_DMSwitcherVisible(void);
MSBD_INTERNAL SBApplication *MSBDDispCore_DMAppForBundle(NSString *bundleID);
MSBD_INTERNAL BOOL MSBDDispCore_DMWindowsOwnStatusBar(void);
MSBD_INTERNAL SBApplication *MSBDDispCore_DMActiveApp(void);
MSBD_INTERNAL BOOL MSBDDispCore_DMScreenOnAndUnlocked(void);
#if DEBUG
MSBD_INTERNAL void MSBDDispCore_DMSymbolize(unsigned long long a);
#endif
MSBD_INTERNAL int (*MSBDDispCore_gDMSnapDepth_ref(void));
MSBD_INTERNAL void MSBDDispCore_DMSnapInvalidate(void);
MSBD_INTERNAL NSArray<UIWindow *> *MSBDDispCore_DMAllWindows(void);
MSBD_INTERNAL BOOL MSBDDispCore_DMDockAutoHideLive(BOOL *loaded);
MSBD_INTERNAL NSString *MSBDDispCore_DMSMNewestKeyIn(id stage);
#if DEBUG
MSBD_INTERNAL void MSBDDispCore_DMDockAutoHideSMPass(void);
#endif
MSBD_INTERNAL void MSBDDispCore_DMLightAction(NSInteger which);
MSBD_INTERNAL BOOL MSBDDispCore_DMHardwareKeyboardAttached(void);
MSBD_INTERNAL BOOL (*MSBDDispCore_gRestoringWindows_ref(void));
MSBD_INTERNAL id MSBDDispCore_DMKeyboardFocusController(void);
MSBD_INTERNAL NSString *MSBDDispCore_DMBundleOfSceneID(id scene);
MSBD_INTERNAL BOOL MSBDDispCore_DMKBUserFocusRequest(id kfc, id scene, NSString *why);
MSBD_INTERNAL id MSBDDispCore_DMKBSceneForApp(NSString *app);
MSBD_INTERNAL UIView * __strong (*MSBDDispCore_gOverlay_ref(void));
MSBD_INTERNAL UIView *MSBDDispCore_DMMenuHost(void);
MSBD_INTERNAL id MSBDDispCore_DMSpringBoardFocusLock(UIWindow *w, NSString *why);
MSBD_INTERNAL void MSBDDispCore_DMCloseOverlay(void);
MSBD_INTERNAL UIUserInterfaceStyle MSBDDispCore_DMSystemInterfaceStyle(void);
MSBD_INTERNAL UIControl *MSBDDispCore_DMMakeOverlay(UIView *host, CGFloat dimAlpha);
MSBD_INTERNAL dispatch_block_t MSBDDispCore_DMCloseThen(dispatch_block_t action);
MSBD_INTERNAL BOOL MSBDDispCore_DMTitleTapWithMenuOpen(UIButton *btn);
MSBD_INTERNAL void MSBDDispCore_DMPresentMenu(UIButton *btn, const void *labelKey, const void *pillKey, NSArray *items);
MSBD_INTERNAL void MSBDDispCore_DMOpenStatusBarSettings(uint32_t target);
MSBD_INTERNAL UIView *MSBDDispCore_DMA5ComingBackTop(void);
MSBD_INTERNAL UIWindow * __strong (*MSBDDispCore_gEngineWarningWindow_ref(void));
MSBD_INTERNAL UIWindow * __strong (*MSBDDispCore_gWelcomeWindow_ref(void));
MSBD_INTERNAL BOOL MSBDDispCore_DMWelcomePref(CFStringRef key);
MSBD_INTERNAL void MSBDDispCore_DMWelcomeSetPref(CFStringRef key, CFPropertyListRef value);
MSBD_INTERNAL BOOL MSBDDispCore_DMCoverSheetShown(void);
#if DEBUG
MSBD_INTERNAL id MSBDDispCore_DMBarSizeObjectOf(id o, const char *name);
#endif
MSBD_INTERNAL int MSBDDispCore_DMTVBarSizeNow(void);
MSBD_INTERNAL BOOL MSBDDispCore_DMSMStageShownOnDisplay(id al, id identity);
MSBD_INTERNAL BOOL MSBDDispCore_DMSMWindowAction(NSString *key, NSString *name);
MSBD_INTERNAL id MSBDDispCore_DMSMIdentityOfScreen(UIScreen *sc);
MSBD_INTERNAL BOOL MSBDDispCore_DMSMIsMainIdentity(id identity);
MSBD_INTERNAL BOOL MSBDDispCore_DMSMRedLight(NSString *key);
MSBD_INTERNAL id MSBDDispCore_DMSMStageOf(NSString *key);
MSBD_INTERNAL id MSBDDispCore_DMSMIPadStageShown(void);
MSBD_INTERNAL id MSBDDispCore_DMSMFrontStageOnDisplay(id identity);
#if DEBUG
MSBD_INTERNAL NSString *MSBDDispCore_DMSMItemKey(id item);
#endif
MSBD_INTERNAL id MSBDDispCore_DMSMItemFor(id stage, NSString *key, id *attrsOut);
#if DEBUG
MSBD_INTERNAL BOOL MSBDDispCore_DMSMRequestWindow(NSString *key, id attrs, long policy);
#endif
MSBD_INTERNAL NSString *MSBDDispCore_DMSMFullScreenKeyIn(id stage);
MSBD_INTERNAL BOOL MSBDDispCore_DMSMRequestStageOrderAs(id stage, NSDictionary *timeByItem, id frontItem, BOOL activates);
MSBD_INTERNAL BOOL MSBDDispCore_DMSMToggleZoom(NSString *key);
MSBD_INTERNAL BOOL MSBDDispCore_DMSMItemInFront(NSDictionary *map, id item, long long *newest);
MSBD_INTERNAL NSString * __strong (*MSBDDispCore_gSMFullActive_ref(void));
MSBD_INTERNAL id MSBDDispCore_DMSwitcherObjCall(id obj, NSString *name);
MSBD_INTERNAL CGRect MSBDDispCore_DMSMUsableAreaForIdentity(id identity, CGSize *screenOut);
MSBD_INTERNAL BOOL MSBDDispCore_DMSMHomeStateOf(id state, long long *env, id *stage);
MSBD_INTERNAL void MSBDDispCore_DMSnapForgetSMFront(void);
MSBD_INTERNAL void MSBDDispCore_DMSMFullScreenActiveEnd(void);

#ifdef MSBD_DISP_MODULE_TU
#define gNativeLayer (*MSBDDispCore_gNativeLayer_ref())
#define gFinderOn (*MSBDDispCore_gFinderOn_ref())
#define DMNativeMayOpen MSBDDispCore_DMNativeMayOpen
#define DMNativeActiveApp MSBDDispCore_DMNativeActiveApp
#define DMNativeDesktop MSBDDispCore_DMNativeDesktop
#define gDMInCtor (*MSBDDispCore_gDMInCtor_ref())
#define gDMMenuSize (*MSBDDispCore_gDMMenuSize_ref())
#define gDMMenuScreen (*MSBDDispCore_gDMMenuScreen_ref())
#define gCopies (*MSBDDispCore_gCopies_ref())
#if DEBUG
#define gAllBarCopies (*MSBDDispCore_gAllBarCopies_ref())
#endif
#define DMLightColor MSBDDispCore_DMLightColor
#define kDispLabelKey (*MSBDDispCore_kDispLabelKey_ref())
#define kDispPillKey (*MSBDDispCore_kDispPillKey_ref())
#if DEBUG
#define DMTestFlagNow MSBDDispCore_DMTestFlagNow
#endif
#if DEBUG
#define gDMDockHideTVTest (*MSBDDispCore_gDMDockHideTVTest_ref())
#endif
#define gStockBar (*MSBDDispCore_gStockBar_ref())
#define DMCall MSBDDispCore_DMCall
#define DMControlCenterActive MSBDDispCore_DMControlCenterActive
#define DMGARefuses MSBDDispCore_DMGARefuses
#define DMSwitcherController MSBDDispCore_DMSwitcherController
#define DMForceQuitBundle MSBDDispCore_DMForceQuitBundle
#define DMFrontApp MSBDDispCore_DMFrontApp
#define DMProcessAge MSBDDispCore_DMProcessAge
#define DMWindowingEnabled MSBDDispCore_DMWindowingEnabled
#define DMActiveEngine MSBDDispCore_DMActiveEngine
#define DMTopStageBundle MSBDDispCore_DMTopStageBundle
#if DEBUG
#define DMSMRepairRoleList MSBDDispCore_DMSMRepairRoleList
#endif
#define DMSMSigOK MSBDDispCore_DMSMSigOK
#define DMSMSigObjObj MSBDDispCore_DMSMSigObjObj
#if DEBUG
#define DMSMSigVoidObj MSBDDispCore_DMSMSigVoidObj
#define DMSMSigRequestOnDisplay MSBDDispCore_DMSMSigRequestOnDisplay
#define DMSMCoordinator MSBDDispCore_DMSMCoordinator
#endif
#define DMSMRecentStages MSBDDispCore_DMSMRecentStages
#define DMSMStageItemsMap MSBDDispCore_DMSMStageItemsMap
#define DMSMItemBundle MSBDDispCore_DMSMItemBundle
#define DMSMStageDisplayIdentity MSBDDispCore_DMSMStageDisplayIdentity
#define gDMSMModelChanged (*MSBDDispCore_gDMSMModelChanged_ref())
#if DEBUG
#define DMSMCtxCanWrite MSBDDispCore_DMSMCtxCanWrite
#define DMSMCtxMarkOurs MSBDDispCore_DMSMCtxMarkOurs
#define DMSMEmptyEntity MSBDDispCore_DMSMEmptyEntity
#define DMSMSigVoidLong MSBDDispCore_DMSMSigVoidLong
#endif
#define DMSMEngine MSBDDispCore_DMSMEngine
#define DMSwitcherVisible MSBDDispCore_DMSwitcherVisible
#define DMAppForBundle MSBDDispCore_DMAppForBundle
#define DMWindowsOwnStatusBar MSBDDispCore_DMWindowsOwnStatusBar
#define DMActiveApp MSBDDispCore_DMActiveApp
#define DMScreenOnAndUnlocked MSBDDispCore_DMScreenOnAndUnlocked
#if DEBUG
#define DMSymbolize MSBDDispCore_DMSymbolize
#endif
#define gDMSnapDepth (*MSBDDispCore_gDMSnapDepth_ref())
#define DMSnapInvalidate MSBDDispCore_DMSnapInvalidate
#define DMAllWindows MSBDDispCore_DMAllWindows
#define DMDockAutoHideLive MSBDDispCore_DMDockAutoHideLive
#define DMSMNewestKeyIn MSBDDispCore_DMSMNewestKeyIn
#if DEBUG
#define DMDockAutoHideSMPass MSBDDispCore_DMDockAutoHideSMPass
#endif
#define DMLightAction MSBDDispCore_DMLightAction
#define DMHardwareKeyboardAttached MSBDDispCore_DMHardwareKeyboardAttached
#define gRestoringWindows (*MSBDDispCore_gRestoringWindows_ref())
#define DMKeyboardFocusController MSBDDispCore_DMKeyboardFocusController
#define DMBundleOfSceneID MSBDDispCore_DMBundleOfSceneID
#define DMKBUserFocusRequest MSBDDispCore_DMKBUserFocusRequest
#define DMKBSceneForApp MSBDDispCore_DMKBSceneForApp
#define gOverlay (*MSBDDispCore_gOverlay_ref())
#define DMMenuHost MSBDDispCore_DMMenuHost
#define DMSpringBoardFocusLock MSBDDispCore_DMSpringBoardFocusLock
#define DMCloseOverlay MSBDDispCore_DMCloseOverlay
#define DMSystemInterfaceStyle MSBDDispCore_DMSystemInterfaceStyle
#define DMMakeOverlay MSBDDispCore_DMMakeOverlay
#define DMCloseThen MSBDDispCore_DMCloseThen
#define DMTitleTapWithMenuOpen MSBDDispCore_DMTitleTapWithMenuOpen
#define DMPresentMenu MSBDDispCore_DMPresentMenu
#define DMOpenStatusBarSettings MSBDDispCore_DMOpenStatusBarSettings
#define DMA5ComingBackTop MSBDDispCore_DMA5ComingBackTop
#define gEngineWarningWindow (*MSBDDispCore_gEngineWarningWindow_ref())
#define gWelcomeWindow (*MSBDDispCore_gWelcomeWindow_ref())
#define DMWelcomePref MSBDDispCore_DMWelcomePref
#define DMWelcomeSetPref MSBDDispCore_DMWelcomeSetPref
#define DMCoverSheetShown MSBDDispCore_DMCoverSheetShown
#if DEBUG
#define DMBarSizeObjectOf MSBDDispCore_DMBarSizeObjectOf
#endif
#define DMTVBarSizeNow MSBDDispCore_DMTVBarSizeNow
#define DMSMStageShownOnDisplay MSBDDispCore_DMSMStageShownOnDisplay
#define DMSMWindowAction MSBDDispCore_DMSMWindowAction
#define DMSMIdentityOfScreen MSBDDispCore_DMSMIdentityOfScreen
#define DMSMIsMainIdentity MSBDDispCore_DMSMIsMainIdentity
#define DMSMRedLight MSBDDispCore_DMSMRedLight
#define DMSMStageOf MSBDDispCore_DMSMStageOf
#define DMSMIPadStageShown MSBDDispCore_DMSMIPadStageShown
#define DMSMFrontStageOnDisplay MSBDDispCore_DMSMFrontStageOnDisplay
#if DEBUG
#define DMSMItemKey MSBDDispCore_DMSMItemKey
#endif
#define DMSMItemFor MSBDDispCore_DMSMItemFor
#if DEBUG
#define DMSMRequestWindow MSBDDispCore_DMSMRequestWindow
#endif
#define DMSMFullScreenKeyIn MSBDDispCore_DMSMFullScreenKeyIn
#define DMSMRequestStageOrderAs MSBDDispCore_DMSMRequestStageOrderAs
#define DMSMToggleZoom MSBDDispCore_DMSMToggleZoom
#define DMSMItemInFront MSBDDispCore_DMSMItemInFront
#define gSMFullActive (*MSBDDispCore_gSMFullActive_ref())
#define DMSwitcherObjCall MSBDDispCore_DMSwitcherObjCall
#define DMSMUsableAreaForIdentity MSBDDispCore_DMSMUsableAreaForIdentity
#define DMSMHomeStateOf MSBDDispCore_DMSMHomeStateOf
#define DMSnapForgetSMFront MSBDDispCore_DMSnapForgetSMFront
#define DMSMFullScreenActiveEnd MSBDDispCore_DMSMFullScreenActiveEnd
void DMSMRefreshBars(void);
NSString *DMSMFrontWindowKey(void);
#endif
