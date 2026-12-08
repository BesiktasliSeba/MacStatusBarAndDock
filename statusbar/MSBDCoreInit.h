// MSBDCoreInit.h -- the start-up module's interface to MacStatusBarCore (Wave 2 M02: MSBDCoreInit.x, the one %ctor).
// Each module function or static the core uses is reached through a hidden trampoline (MSBDInit_<name>, at the end of MSBDCoreInit.x);
// in the core TU the macros below keep the moved code's exact names.
// Mechanical move from StatusBar.x (Wave 2 M02); behaviour-preserving.
#pragma once
#ifndef MSBD_CORE_INIT_TU
@class AXWindowView, LSApplicationWorkspace;
@interface AXWindowView : UIView
- (NSString *)bundleIdentifier;
- (void)closeButtonAction:(id)sender;
- (void)updateLayers;
@end
@interface LSApplicationWorkspace : NSObject
+ (instancetype)defaultWorkspace;
- (BOOL)openSensitiveURL:(NSURL *)url withOptions:(NSDictionary *)options;
- (BOOL)openApplicationWithBundleID:(NSString *)bundleID;
@end
#endif

MSBD_INTERNAL void MSBDInit_DMBackAfterScreenOff(NSString *why, double zetsuDelay);
MSBD_INTERNAL BOOL MSBDInit_DMBarLockedNow(void);
MSBD_INTERNAL NSString *MSBDInit_DMBoolStr(id obj, NSString *name);
MSBD_INTERNAL id MSBDInit_DMCall(id obj, NSString *name);
MSBD_INTERNAL BOOL MSBDInit_DMControlCenterActive(void);
MSBD_INTERNAL id MSBDInit_DMControlCenterController(void);
MSBD_INTERNAL BOOL MSBDInit_DMCoverSheetShown(void);
MSBD_INTERNAL void MSBDInit_DMDotsApply(void);
MSBD_INTERNAL UIView *MSBDInit_DMFindMilkyWayWindow(NSString *bundleID);
MSBD_INTERNAL void MSBDInit_DMGateTimer(NSTimer *t);
MSBD_INTERNAL void MSBDInit_DMGiveBackStartupAssertionNow(NSString *when);
MSBD_INTERNAL void MSBDInit_DMHideAppBarItemsNow(void);
MSBD_INTERNAL void MSBDInit_DMLoadPrefs(void);
MSBD_INTERNAL void MSBDInit_DMNativeStepBackForOpen(NSString *what);
MSBD_INTERNAL void MSBDInit_DMOpenAppFullScreen(NSString *bundleID);
MSBD_INTERNAL void MSBDInit_DMOpenAppFullScreenThen(NSString *bundleID, void (^then)(void));
MSBD_INTERNAL void MSBDInit_DMOpenSettingsLink(NSString *link);
MSBD_INTERNAL void MSBDInit_DMOpenSettingsLinkAs(NSString *link, BOOL windowed, int attempt);
MSBD_INTERNAL void MSBDInit_DMOpenURL(NSString *urlString, NSString *tag);
#if DEBUG
MSBD_INTERNAL void MSBDInit_DMOrientationFeedWant(BOOL want);
#endif
MSBD_INTERNAL void MSBDInit_DMRelayoutUnattachedBars(NSString *why);
MSBD_INTERNAL id MSBDInit_DMSBManager(const char *cls);
MSBD_INTERNAL BOOL MSBDInit_DMStarting(void);
MSBD_INTERNAL BOOL MSBDInit_DMStockBarPending(void);
MSBD_INTERNAL BOOL MSBDInit_DMStockBarSwitch(void);
MSBD_INTERNAL void MSBDInit_DMWPTick(void);
MSBD_INTERNAL void MSBDInit_DMWatchLock(void);
MSBD_INTERNAL NSString *MSBDInit_DMWelcomeBlocker(void);
MSBD_INTERNAL void MSBDInit_DMWelcomeDismissForLock(void);
MSBD_INTERNAL BOOL MSBDInit_DMWelcomePref(CFStringRef key);
MSBD_INTERNAL void MSBDInit_DMWelcomeSetPref(CFStringRef key, CFPropertyListRef value);
MSBD_INTERNAL BOOL (*MSBDInit_gBlockPointerPull_ref(void));
MSBD_INTERNAL BOOL (*MSBDInit_gCCWindowSeen_ref(void));
MSBD_INTERNAL CFTimeInterval (*MSBDInit_gDMCSPullAt_ref(void));
MSBD_INTERNAL BOOL (*MSBDInit_gDMCSPullPending_ref(void));
#if DEBUG
MSBD_INTERNAL NSHashTable<NSTimer *> * __strong (*MSBDInit_gDMGatedTimers_ref(void));
#endif
MSBD_INTERNAL unsigned (*MSBDInit_gDMLocaleGen_ref(void));
MSBD_INTERNAL BOOL (*MSBDInit_gDMOffSinceBack_ref(void));
MSBD_INTERNAL BOOL (*MSBDInit_gDMScreenOff_ref(void));
MSBD_INTERNAL CFTimeInterval (*MSBDInit_gDMScreenOffAt_ref(void));
MSBD_INTERNAL int (*MSBDInit_gDMTouchWatchArm_ref(void));
MSBD_INTERNAL NSString * __strong (*MSBDInit_gDMTouchWatchWhy_ref(void));
MSBD_INTERNAL __weak UIView * (*MSBDInit_gDotsAffordance_ref(void));
MSBD_INTERNAL BOOL (*MSBDInit_gDotsOwnChange_ref(void));
MSBD_INTERNAL NSHashTable<UIView *> * __strong (*MSBDInit_gDotsViews_ref(void));
MSBD_INTERNAL BOOL (*MSBDInit_gHideMultitaskingDots_ref(void));
MSBD_INTERNAL BOOL (*MSBDInit_gOwnBarUnderFloor_ref(void));
MSBD_INTERNAL BOOL (*MSBDInit_gShowSeconds_ref(void));
MSBD_INTERNAL BOOL (*MSBDInit_gShowSpotlight_ref(void));
MSBD_INTERNAL BOOL (*MSBDInit_gShowWindowButtons_ref(void));
MSBD_INTERNAL BOOL (*MSBDInit_gStockBar_ref(void));
MSBD_INTERNAL const void * (*MSBDInit_kBarLaidOutLockedKey_ref(void));
MSBD_INTERNAL const void * (*MSBDInit_kDotsWantAlphaKey_ref(void));
MSBD_INTERNAL const void * (*MSBDInit_kDotsWantHiddenKey_ref(void));

#ifndef MSBD_CORE_INIT_TU
#define DMBackAfterScreenOff MSBDInit_DMBackAfterScreenOff
#define DMBarLockedNow MSBDInit_DMBarLockedNow
#define DMBoolStr MSBDInit_DMBoolStr
#define DMCall MSBDInit_DMCall
#define DMControlCenterActive MSBDInit_DMControlCenterActive
#define DMControlCenterController MSBDInit_DMControlCenterController
#define DMCoverSheetShown MSBDInit_DMCoverSheetShown
#define DMDotsApply MSBDInit_DMDotsApply
#define DMFindMilkyWayWindow MSBDInit_DMFindMilkyWayWindow
#define DMGateTimer MSBDInit_DMGateTimer
#define DMGiveBackStartupAssertionNow MSBDInit_DMGiveBackStartupAssertionNow
#define DMHideAppBarItemsNow MSBDInit_DMHideAppBarItemsNow
#define DMLoadPrefs MSBDInit_DMLoadPrefs
#define DMNativeStepBackForOpen MSBDInit_DMNativeStepBackForOpen
#define DMOpenAppFullScreen MSBDInit_DMOpenAppFullScreen
#define DMOpenAppFullScreenThen MSBDInit_DMOpenAppFullScreenThen
#define DMOpenSettingsLink MSBDInit_DMOpenSettingsLink
#define DMOpenSettingsLinkAs MSBDInit_DMOpenSettingsLinkAs
#define DMOpenURL MSBDInit_DMOpenURL
#if DEBUG
#define DMOrientationFeedWant MSBDInit_DMOrientationFeedWant
#endif
#define DMRelayoutUnattachedBars MSBDInit_DMRelayoutUnattachedBars
#define DMSBManager MSBDInit_DMSBManager
#define DMStarting MSBDInit_DMStarting
#define DMStockBarPending MSBDInit_DMStockBarPending
#define DMStockBarSwitch MSBDInit_DMStockBarSwitch
#define DMWPTick MSBDInit_DMWPTick
#define DMWatchLock MSBDInit_DMWatchLock
#define DMWelcomeBlocker MSBDInit_DMWelcomeBlocker
#define DMWelcomeDismissForLock MSBDInit_DMWelcomeDismissForLock
#define DMWelcomePref MSBDInit_DMWelcomePref
#define DMWelcomeSetPref MSBDInit_DMWelcomeSetPref
#define gBlockPointerPull (*MSBDInit_gBlockPointerPull_ref())
#define gCCWindowSeen (*MSBDInit_gCCWindowSeen_ref())
#define gDMCSPullAt (*MSBDInit_gDMCSPullAt_ref())
#define gDMCSPullPending (*MSBDInit_gDMCSPullPending_ref())
#if DEBUG
#define gDMGatedTimers (*MSBDInit_gDMGatedTimers_ref())
#endif
#define gDMLocaleGen (*MSBDInit_gDMLocaleGen_ref())
#define gDMOffSinceBack (*MSBDInit_gDMOffSinceBack_ref())
#define gDMScreenOff (*MSBDInit_gDMScreenOff_ref())
#define gDMScreenOffAt (*MSBDInit_gDMScreenOffAt_ref())
#define gDMTouchWatchArm (*MSBDInit_gDMTouchWatchArm_ref())
#define gDMTouchWatchWhy (*MSBDInit_gDMTouchWatchWhy_ref())
#define gDotsAffordance (*MSBDInit_gDotsAffordance_ref())
#define gDotsOwnChange (*MSBDInit_gDotsOwnChange_ref())
#define gDotsViews (*MSBDInit_gDotsViews_ref())
#define gHideMultitaskingDots (*MSBDInit_gHideMultitaskingDots_ref())
#define gOwnBarUnderFloor (*MSBDInit_gOwnBarUnderFloor_ref())
#define gShowSeconds (*MSBDInit_gShowSeconds_ref())
#define gShowSpotlight (*MSBDInit_gShowSpotlight_ref())
#define gShowWindowButtons (*MSBDInit_gShowWindowButtons_ref())
#define gStockBar (*MSBDInit_gStockBar_ref())
#define kBarLaidOutLockedKey (*MSBDInit_kBarLaidOutLockedKey_ref())
#define kDotsWantAlphaKey (*MSBDInit_kDotsWantAlphaKey_ref())
#define kDotsWantHiddenKey (*MSBDInit_kDotsWantHiddenKey_ref())
#endif
