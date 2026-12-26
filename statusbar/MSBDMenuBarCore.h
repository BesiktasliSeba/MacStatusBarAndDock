// MSBDMenuBarCore.h -- Core types, macros and functions used by MSBDMenuBar.x (Wave 2 M04).
// Wave 2 M04 mechanical move from StatusBar.x and AppMenus.h / MenuStrip.h / EditMenuRoom.h / BarReveal.h.
#pragma once
#include "../common/CrossPartAPI.h"
#define MSBD_MENU_SCROLL_MENUS_SHIPPED 0

#ifdef MSBD_MENU_BAR_TU
#define DM_AM_LABELS  (const void *)&gAMLabelKeys[0], (const void *)&gAMLabelKeys[1], (const void *)&gAMLabelKeys[2], (const void *)&gAMLabelKeys[3], (const void *)&gAMLabelKeys[4], (const void *)&gAMLabelKeys[5], (const void *)&gAMLabelKeys[6]
#define DM_AM_BUTTONS (const void *)&gAMButtonKeys[0], (const void *)&gAMButtonKeys[1], (const void *)&gAMButtonKeys[2], (const void *)&gAMButtonKeys[3], (const void *)&gAMButtonKeys[4], (const void *)&gAMButtonKeys[5], (const void *)&gAMButtonKeys[6]
#define DM_AM_PILLS   (const void *)&gAMPillKeys[0], (const void *)&gAMPillKeys[1], (const void *)&gAMPillKeys[2], (const void *)&gAMPillKeys[3], (const void *)&gAMPillKeys[4], (const void *)&gAMPillKeys[5], (const void *)&gAMPillKeys[6]
@interface SpringBoard : UIApplication
- (SBApplication *)_accessibilityFrontMostApplication;
- (BOOL)launchApplicationWithIdentifier:(NSString *)identifier suspended:(BOOL)suspended;
@end
@interface LSApplicationWorkspace : NSObject
+ (instancetype)defaultWorkspace;
- (BOOL)openSensitiveURL:(NSURL *)url withOptions:(NSDictionary *)options;
- (BOOL)openApplicationWithBundleID:(NSString *)bundleID;
@end
#ifndef MENUBAR_DMENGINE_DEFINED
#define MENUBAR_DMENGINE_DEFINED 1
typedef enum { DMEngineNone = 0, DMEngineMilkyWay, DMEngineAerial, DMEngineZetsu } DMEngine;
#endif
@interface UIWindow (DMPrivateEarly)
+ (NSArray *)allWindowsIncludingInternalWindows:(BOOL)internal onlyVisibleWindows:(BOOL)visible;
@end
#define kMemMenuTextKey (MSBDMemoryMenuTextKey())
#define kMemMenuIconKey (MSBDMemoryMenuIconKey())
#define kMemMenuButtonKey (MSBDMemoryMenuButtonKey())
@interface DMLightCell : UIButton
@property (nonatomic, strong) UIView *dot;
@property (nonatomic, strong) UIImageView *glyph;
@end
@interface DMLights : UIView
@property (nonatomic, strong) NSArray<DMLightCell *> *cells;
@property (nonatomic, assign) CGFloat dotCenterY;
@property (nonatomic, assign) CGFloat scale;   // (Menu Bar Size, 1.7.3: the bar's own lights x our items' scale -- 15 pt dots in 25 pt cells at Large; 1 at Small and
                                               //  until set. The windows' title-bar lights keep kLightDot / kLightCell.)
@property (nonatomic, assign) BOOL greenHidden;   // windowing is off: there is nothing for the green button to do
@property (nonatomic, assign) BOOL greenDisabled;   // the app can only run full screen (DMAppNeedsFullScreen): green shown greyed, like macOS
@property (nonatomic, copy) NSString *barKey;   // (B69 C: the full-screen window of another display's front these lights act on, by its key; nil: the active window's)
@end
@interface _UIStatusBarForegroundView : UIView
- (void)dm_layoutLogo;
- (void)dm_layoutLogoBody;
@end
#if DEBUG
@interface NSObject (DMShowResizeHandlesTouchCorners)
- (unsigned long long)allowedTouchResizeCorners;
@end
#endif
#define gDesktop (MSBDDesktopForDisplay(nil))
static inline void DMFinderDesktopViewMenuOpen(UIButton *btn) { MSBDFinderDesktopViewMenuOpen(btn); }
#if DEBUG
#define DMCtorSkip(step) MSBDCtorSkip(step)
#else
#define DMCtorSkip(step) 0
#endif
#endif

MSBD_INTERNAL BOOL MSBDMenuCore_DMButtonPointerEffects(void);
MSBD_INTERNAL BOOL (*MSBDMenuCore_gDMInCtor_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kLightsKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kLogoKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kButtonKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kPillKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kShiftedKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kTrailShiftKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kClockShiftKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kTabularFontKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kIntendedAlphaKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kDateProxyKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kBarDateOffKey_ref(void));
MSBD_INTERNAL BOOL (*MSBDMenuCore_gDMBarDateTurn_ref(void));
MSBD_INTERNAL int (*MSBDMenuCore_gDMDockPosition_ref(void));
#if MSBD_MENU_SCROLL_MENUS_SHIPPED
MSBD_INTERNAL BOOL (*MSBDMenuCore_gScrollMenus_ref(void));
#endif
MSBD_INTERNAL const void * (*MSBDMenuCore_kStripHandlerKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kStripStateKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kStripPrevButtonKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kStripPrevIconKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kStripNextButtonKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kStripNextIconKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kClockButtonKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kSpotIconKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kSpotLockHidKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kHoldKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kHoldWantAlphaKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kNoClockLayoutKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kClockSuppressedKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kSpotButtonKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kEditLabelKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kEditButtonKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kEditPillKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kGoLabelKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kGoButtonKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kGoPillKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kWinLabelKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kWinButtonKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kWinPillKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kDispLabelKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kDispButtonKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kDispPillKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kAudioLabelKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kAudioButtonKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kFileLabelKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kFileButtonKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kFilePillKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kViewLabelKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kViewButtonKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kViewPillKey_ref(void));
MSBD_INTERNAL char (*MSBDMenuCore_gAMButtonKeys_ref(void))[kMSBDAppMenuSlots];
MSBD_INTERNAL char (*MSBDMenuCore_gAMLabelKeys_ref(void))[kMSBDAppMenuSlots];
MSBD_INTERNAL char (*MSBDMenuCore_gAMPillKeys_ref(void))[kMSBDAppMenuSlots];
MSBD_INTERNAL const void * (*MSBDMenuCore_kAudioPillKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kHoverHandlerKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kBackgroundKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kAppLabelKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kAppButtonKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kAppPillKey_ref(void));
MSBD_INTERNAL BOOL MSBDMenuCore_DMBarRTL(UIView *v);
MSBD_INTERNAL CGRect MSBDMenuCore_DMBarRect(UIView *fg, BOOL rtl, CGRect r);
MSBD_INTERNAL CGRect MSBDMenuCore_DMBarSnapRect(UIView *fg, BOOL rtl, CGRect r);
MSBD_INTERNAL CGFloat MSBDMenuCore_DMBarLead(UIView *fg, BOOL rtl, CGRect r);
MSBD_INTERNAL CGFloat MSBDMenuCore_DMBarTrail(UIView *fg, BOOL rtl, CGRect r);
MSBD_INTERNAL CGAffineTransform MSBDMenuCore_DMBarShift(BOOL rtl, CGFloat dx);
MSBD_INTERNAL CGFloat MSBDMenuCore_DMBarShiftOf(BOOL rtl, CGAffineTransform t);
MSBD_INTERNAL unsigned (*MSBDMenuCore_gDMLocaleGen_ref(void));
MSBD_INTERNAL CGRect MSBDMenuCore_DMBarUntransformed(UIView *v);
#if DEBUG
MSBD_INTERNAL BOOL MSBDMenuCore_DMKeyLogHides(UIPress *p);
#endif
MSBD_INTERNAL NSMutableDictionary<NSString *, NSString *> * __strong (*MSBDMenuCore_gSMFitSlots_ref(void));
MSBD_INTERNAL BOOL (*MSBDMenuCore_gDMScreenOff_ref(void));
MSBD_INTERNAL void MSBDMenuCore_DMGateTimer(NSTimer *t);
MSBD_INTERNAL BOOL (*MSBDMenuCore_gStockBar_ref(void));
MSBD_INTERNAL id MSBDMenuCore_DMCall(id obj, NSString *name);
MSBD_INTERNAL id MSBDMenuCore_DMSBManager(const char *cls);
MSBD_INTERNAL NSString *MSBDMenuCore_DMBoolStr(id obj, NSString *name);
MSBD_INTERNAL BOOL MSBDMenuCore_DMControlCenterActive(void);
MSBD_INTERNAL NSString *MSBDMenuCore_DMDateString(void);
MSBD_INTERNAL BOOL MSBDMenuCore_DMGARefuses(NSString *what);
MSBD_INTERNAL void MSBDMenuCore_DMEnterSafeMode(void);
MSBD_INTERNAL BOOL MSBDMenuCore_DMRespringNeedsVPNWarning(void);
MSBD_INTERNAL CFTimeInterval (*MSBDMenuCore_gOwnRespringAt_ref(void));
MSBD_INTERNAL void MSBDMenuCore_DMRespringWarnThen(dispatch_block_t go);
MSBD_INTERNAL void MSBDMenuCore_DMRespringChecked(void);
MSBD_INTERNAL void MSBDMenuCore_DMLock(void);
MSBD_INTERNAL void MSBDMenuCore_DMSleep(void);
MSBD_INTERNAL void MSBDMenuCore_DMShutDown(void);
MSBD_INTERNAL void MSBDMenuCore_DMOpenURL(NSString *urlString, NSString *tag);
MSBD_INTERNAL void MSBDMenuCore_DMAppStoreUpdates(void);
MSBD_INTERNAL BOOL MSBDMenuCore_DMAppNeedsFullScreen(NSString *bundleID);
MSBD_INTERNAL void MSBDMenuCore_DMOpenAppSettings(SBApplication *app);
MSBD_INTERNAL void MSBDMenuCore_DMPrewarmQuitClear(NSString *bundleID);
MSBD_INTERNAL void MSBDMenuCore_DMForceQuit(SBApplication *app);
MSBD_INTERNAL SBApplication *MSBDMenuCore_DMFrontApp(void);
MSBD_INTERNAL void MSBDMenuCore_DMOwnHome(void (^home)(void));
MSBD_INTERNAL void MSBDMenuCore_DMMinimize(void);
MSBD_INTERNAL UIColor * __strong (*MSBDMenuCore_gStatusTextColor_ref(void));
MSBD_INTERNAL BOOL (*MSBDMenuCore_gSSHActive_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kSSHButtonKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kSSHIconKey_ref(void));
MSBD_INTERNAL BOOL (*MSBDMenuCore_gVPNActive_ref(void));
MSBD_INTERNAL NSString * __strong (*MSBDMenuCore_gVPNAppBundleID_ref(void));
MSBD_INTERNAL NSString * __strong (*MSBDMenuCore_gVPNAppName_ref(void));
MSBD_INTERNAL NSString * __strong (*MSBDMenuCore_gVPNConfigName_ref(void));
MSBD_INTERNAL NEVPNManager * __strong (*MSBDMenuCore_gVPNManager_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kVPNButtonKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kVPNIconKey_ref(void));
#if DEBUG
MSBD_INTERNAL NSString * __strong (*MSBDMenuCore_gVPNFakeProvider_ref(void));
#endif
MSBD_INTERNAL BOOL (*MSBDMenuCore_gWiFiMenuOn_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kWiFiButtonKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kWiFiIconKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kBattButtonKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kCCButtonKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kCCIconKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kCCPillKey_ref(void));
MSBD_INTERNAL BOOL (*MSBDMenuCore_gAirPodsMenuOn_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kAirPodsButtonKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kAirPodsIconKey_ref(void));
#if DEBUG
MSBD_INTERNAL unsigned (*MSBDMenuCore_gDMIconsUpdatedCalls_ref(void));
#endif
#if DEBUG
MSBD_INTERNAL unsigned (*MSBDMenuCore_gDMIconsUpdatedLayouts_ref(void));
#endif
MSBD_INTERNAL BOOL (*MSBDMenuCore_gShowMuteIcon_ref(void));
MSBD_INTERNAL BOOL (*MSBDMenuCore_gMuteIconShown_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kMuteIconKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kIconsRecheckKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kIconsStartKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kIconsBornKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kIconsSlowLookKey_ref(void));
MSBD_INTERNAL CGFloat (*MSBDMenuCore_gStatusIconsLeft_ref(void));
MSBD_INTERNAL int (*MSBDMenuCore_gAerialFlavor_ref(void));
MSBD_INTERNAL NSString *MSBDMenuCore_DMAerialImageUUID(void);
MSBD_INTERNAL double MSBDMenuCore_DMProcessAge(void);
MSBD_INTERNAL CGRect MSBDMenuCore_DMAerialOpeningFor(NSString *bundleID, CGRect usable);
MSBD_INTERNAL void MSBDMenuCore_DMAerialTrigger(NSString *bundleID, CGRect frame);
MSBD_INTERNAL DMEngine MSBDMenuCore_DMActiveEngine(void);
MSBD_INTERNAL NSString *MSBDMenuCore_DMSMNormEncoding(const char *e);
MSBD_INTERNAL NSString *MSBDMenuCore_DMSMSigOfMethod(Method m);
#if DEBUG
MSBD_INTERNAL BOOL MSBDMenuCore_DMSMCardIsFullSize(UIView *card);
#endif
MSBD_INTERNAL BOOL MSBDMenuCore_DMSMInFullScreenCard(UIView *v);
MSBD_INTERNAL UIView *MSBDMenuCore_DMSMMainBarOn(UIScreen *scr, UIView *strip);
MSBD_INTERNAL void MSBDMenuCore_DMSMMainBarChanged(UIView *fg);
MSBD_INTERNAL BOOL MSBDMenuCore_DMSMStripIsMenuBar(UIView *strip);
MSBD_INTERNAL BOOL MSBDMenuCore_DMSMStripHidden(UIView *strip);
MSBD_INTERNAL BOOL MSBDMenuCore_DMSMEngine(void);
MSBD_INTERNAL BOOL MSBDMenuCore_DMFitEnabled(void);
MSBD_INTERNAL BOOL MSBDMenuCore_DMWindowedLaunchOn(void);
MSBD_INTERNAL void MSBDMenuCore_DMDismissLibraryForWindow(NSString *bundleID);
MSBD_INTERNAL void MSBDMenuCore_DMLaunchAsWindow(NSString *bundleID);
MSBD_INTERNAL UIWindow *MSBDMenuCore_DMStatusBarWindow(void);
MSBD_INTERNAL void MSBDMenuCore_DMCoverShowFor(double hold);
MSBD_INTERNAL void MSBDMenuCore_DMCoverFadeOut(NSTimeInterval delay);
MSBD_INTERNAL void MSBDMenuCore_DMWaitFor(BOOL (^condition)(void), int tries, void (^done)(BOOL ok));
MSBD_INTERNAL const CGFloat (*MSBDMenuCore_kMilkyWayBackLevel_ref(void));
MSBD_INTERNAL BOOL (*MSBDMenuCore_gDockMenuOpen_ref(void));
MSBD_INTERNAL __weak UIWindow * (*MSBDMenuCore_gDockMenuWindow_ref(void));
MSBD_INTERNAL BOOL (*MSBDMenuCore_gHomeMenuOpen_ref(void));
MSBD_INTERNAL BOOL MSBDMenuCore_DMIconMenuOpen(void);
MSBD_INTERNAL BOOL MSBDMenuCore_DMDockIconMenuOpen(void);
MSBD_INTERNAL NSString * __strong (*MSBDMenuCore_gFullScreenActivatedBundle_ref(void));
MSBD_INTERNAL NSUInteger MSBDMenuCore_DMMilkyWayWindowCount(void);
MSBD_INTERNAL NSUInteger MSBDMenuCore_DMVisibleWindowCount(void);
MSBD_INTERNAL BOOL MSBDMenuCore_DMFullScreenAppInFront(void);
MSBD_INTERNAL CGFloat MSBDMenuCore_DMDesiredWindowLevel(void);
MSBD_INTERNAL UIWindow *MSBDMenuCore_DMWindowLayer(void);
MSBD_INTERNAL void MSBDMenuCore_DMApplyWindowLevel(void);
MSBD_INTERNAL BOOL (*MSBDMenuCore_gWindowsHiddenForLibrary_ref(void));
MSBD_INTERNAL NSString * __strong (*MSBDMenuCore_gBarOverHidingApp_ref(void));
MSBD_INTERNAL BOOL MSBDMenuCore_DMSwitcherVisible(void);
MSBD_INTERNAL void MSBDMenuCore_DMSyncWindowFade(void);
MSBD_INTERNAL BOOL (*MSBDMenuCore_gForceFullScreenLaunch_ref(void));
MSBD_INTERNAL void MSBDMenuCore_DMMinimizeWindow(UIView *window);
MSBD_INTERNAL void MSBDMenuCore_DMMinimizeStage(UIView *stage);
MSBD_INTERNAL BOOL MSBDMenuCore_DMSurfaceWindowForApp(NSString *bundleID);
MSBD_INTERNAL BOOL (*MSBDMenuCore_gIconTapLaunch_ref(void));
MSBD_INTERNAL BOOL MSBDMenuCore_DMBringFullScreenAppForward(NSString *bundleID);
MSBD_INTERNAL CGRect (*MSBDMenuCore_gPendingWindowFrame_ref(void));
MSBD_INTERNAL NSMutableDictionary<NSString *, NSValue *> * __strong (*MSBDMenuCore_gLastWindowFrames_ref(void));
MSBD_INTERNAL UIView *MSBDMenuCore_DMTopWindow(void);
MSBD_INTERNAL SBApplication *MSBDMenuCore_DMAppForBundle(NSString *bundleID);
MSBD_INTERNAL BOOL MSBDMenuCore_DMWindowsInFront(void);
MSBD_INTERNAL void MSBDMenuCore_DMZetsuLaunch(NSString *bundleID);
MSBD_INTERNAL BOOL MSBDMenuCore_DMZetsuWindowOnItsWay(NSString *bundleID);
MSBD_INTERNAL const CGFloat (*MSBDMenuCore_kZetsuFrontLevel_ref(void));
MSBD_INTERNAL id MSBDMenuCore_DMZetsuController(UIWindow *w);
MSBD_INTERNAL const void * (*MSBDMenuCore_kZetsuBarStartKey_ref(void));
MSBD_INTERNAL SBApplication *MSBDMenuCore_DMActiveApp(void);
MSBD_INTERNAL BOOL MSBDMenuCore_DMSceneIsStageScene(id scene, NSString *bundle);
MSBD_INTERNAL BOOL MSBDMenuCore_DMScreenOnAndUnlocked(void);
MSBD_INTERNAL BOOL MSBDMenuCore_DMSceneFrameIsCanvas(CGRect f);
#if DEBUG
MSBD_INTERNAL void MSBDMenuCore_DMSymbolize(unsigned long long a);
#endif
MSBD_INTERNAL BOOL MSBDMenuCore_DMLockUp(id mgr);
MSBD_INTERNAL const void * (*MSBDMenuCore_kBarLaidOutLockedKey_ref(void));
#if DEBUG
MSBD_INTERNAL BOOL (*MSBDMenuCore_gDMBarForceLockedOnce_ref(void));
#endif
MSBD_INTERNAL BOOL (*MSBDMenuCore_gDMCSPullPending_ref(void));
MSBD_INTERNAL CFTimeInterval (*MSBDMenuCore_gDMCSPullAt_ref(void));
MSBD_INTERNAL BOOL MSBDMenuCore_DMBarLockedNow(void);
MSBD_INTERNAL void MSBDMenuCore_DMBarCoverLeaving(void);
MSBD_INTERNAL void MSBDMenuCore_DMRelayoutUnattachedBars(NSString *why);
MSBD_INTERNAL void MSBDMenuCore_DMHideAppBarItemsOf(UIView *fg);
MSBD_INTERNAL void MSBDMenuCore_DMHideAppBarItemsNow(void);
MSBD_INTERNAL void MSBDMenuCore_DMSnapInvalidate(void);
MSBD_INTERNAL void MSBDMenuCore_DMSnapBegin(void);
MSBD_INTERNAL void MSBDMenuCore_DMSnapEnd(void);
MSBD_INTERNAL NSArray<UIWindow *> *MSBDMenuCore_DMAllWindows(void);
MSBD_INTERNAL NSArray<UIView *> *MSBDMenuCore_DMAerialStages(void);
MSBD_INTERNAL NSArray<UIView *> *MSBDMenuCore_DMAerialStagesAll(void);
MSBD_INTERNAL NSString *MSBDMenuCore_DMStageBundle(UIView *stage);
MSBD_INTERNAL BOOL MSBDMenuCore_DMStageMinimized(UIView *stage);
MSBD_INTERNAL UIView *MSBDMenuCore_DMTopStage(void);
MSBD_INTERNAL UIView *MSBDMenuCore_DMStageForBundle(NSString *bundleID);
MSBD_INTERNAL void MSBDMenuCore_DMAerialMoveStage(UIView *stage, CGRect target, void (^done)(void));
MSBD_INTERNAL CGRect MSBDMenuCore_DMSnapWindowOf(UIView *st);
MSBD_INTERNAL BOOL MSBDMenuCore_DMA5MacGeometry(void);
MSBD_INTERNAL int MSBDMenuCore_DMDockSideNow(CGSize screen);
MSBD_INTERNAL CGRect MSBDMenuCore_DMUsableArea(void);
MSBD_INTERNAL CGRect MSBDMenuCore_DMLayoutFrame(NSString *name);
MSBD_INTERNAL CGRect MSBDMenuCore_DMNewWindowFrame(void);
MSBD_INTERNAL CGRect MSBDMenuCore_DMOpeningWindowFrameFor(NSString *bundle);
MSBD_INTERNAL NSMutableArray<NSString *> * __strong (*MSBDMenuCore_gFitGroup_ref(void));
MSBD_INTERNAL void MSBDMenuCore_DMOpenFullScreen(NSString *bundleID);
MSBD_INTERNAL CFTimeInterval (*MSBDMenuCore_gCtxAskedAt_ref(void));
MSBD_INTERNAL const CGFloat (*MSBDMenuCore_kStageBarHeight_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kStageLightsKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kStageClosingKey_ref(void));
MSBD_INTERNAL UIView *MSBDMenuCore_DMStageInnerView(UIView *stage);
MSBD_INTERNAL CGRect (*MSBDMenuCore_gStatusLightsFrame_ref(void));
MSBD_INTERNAL CGFloat (*MSBDMenuCore_gStatusLightsDotY_ref(void));
MSBD_INTERNAL CFTimeInterval (*MSBDMenuCore_gStatusLightsTime_ref(void));
MSBD_INTERNAL void MSBDMenuCore_DMApplyGroupSlots(UIView *fresh);
MSBD_INTERNAL const void * (*MSBDMenuCore_kStageGestureKey_ref(void));
MSBD_INTERNAL BOOL MSBDMenuCore_DMHardwareKeyboardAttached(void);
MSBD_INTERNAL BOOL (*MSBDMenuCore_gRestoringWindows_ref(void));
MSBD_INTERNAL id MSBDMenuCore_DMKeyboardFocusController(void);
MSBD_INTERNAL NSString *MSBDMenuCore_DMBundleOfSceneID(id scene);
MSBD_INTERNAL BOOL MSBDMenuCore_DMThirdWindowSides(NSString *bundleID, NSString **leftOut, NSString **rightOut);
MSBD_INTERNAL BOOL MSBDMenuCore_DMAppSupportsMultipleScenes(NSString *bundleID);
MSBD_INTERNAL NSArray *MSBDMenuCore_DMUserRunningApps(void);
MSBD_INTERNAL void MSBDMenuCore_DMForceQuitAll(void);
MSBD_INTERNAL void MSBDMenuCore_DMShowForceQuitList(UIView *host);
MSBD_INTERNAL NSSet<NSString *> *MSBDMenuCore_DMLiveRunningBundleIDs(void);
MSBD_INTERNAL void MSBDMenuCore_DMNativeStepBackForOpen(NSString *what);
MSBD_INTERNAL void MSBDMenuCore_DMNoteOwnPasteboardCopy(void);
MSBD_INTERNAL CGFloat MSBDMenuCore_DMMemMonLayoutIcon(UIView *fg, CGFloat left, CGFloat midY, UIFont *barFont, CGFloat k);
MSBD_INTERNAL BOOL MSBDMenuCore_DMWPBarBackdrop(UIView *fg, MSBDWPTop *top);
MSBD_INTERNAL BOOL MSBDMenuCore_DMCCPanelOwnsCCBars(void);
MSBD_INTERNAL BOOL MSBDMenuCore_DMCCPanelEscape(NSSet<UIPress *> *presses);
MSBD_INTERNAL BOOL MSBDMenuCore_DMCCPanelLeavesDesktop(void);
MSBD_INTERNAL dispatch_block_t MSBDMenuCore_DMCCTCloseThen(dispatch_block_t action);
MSBD_INTERNAL void MSBDMenuCore_DMCCTScreenOff(void);
MSBD_INTERNAL BOOL MSBDMenuCore_DMCC18PanelEscape(NSSet<UIPress *> *presses);
MSBD_INTERNAL BOOL MSBDMenuCore_DMCC18OwnsCCBars(void);
MSBD_INTERNAL void MSBDMenuCore_DMPromptBeforeLaunch(NSString *newBundle, NSString *leftBundle, NSString *rightBundle, void (^launch)(CGRect frame));
MSBD_INTERNAL DMRow *MSBDMenuCore_DMMinimizeAllRowFor(UIView *barItem);
MSBD_INTERNAL void MSBDMenuCore_DMOpenWindowMenu(UIButton *btn);
MSBD_INTERNAL BOOL (*MSBDMenuCore_gShowSeconds_ref(void));
MSBD_INTERNAL BOOL (*MSBDMenuCore_gShowWindowButtons_ref(void));
MSBD_INTERNAL BOOL (*MSBDMenuCore_gHideMultitaskingDots_ref(void));
MSBD_INTERNAL __weak UIView * (*MSBDMenuCore_gDotsAffordance_ref(void));
MSBD_INTERNAL BOOL (*MSBDMenuCore_gDotsOwnChange_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kDotsWantAlphaKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kDotsWantHiddenKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kDotsHolderKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMenuCore_kDotsTouchOffKey_ref(void));
MSBD_INTERNAL NSHashTable<UIView *> * __strong (*MSBDMenuCore_gDotsViews_ref(void));
MSBD_INTERNAL BOOL (*MSBDMenuCore_gShowSpotlight_ref(void));
MSBD_INTERNAL BOOL (*MSBDMenuCore_gClockOpensToday_ref(void));
MSBD_INTERNAL void MSBDMenuCore_DMTodayGiveBack(NSString *why);
MSBD_INTERNAL void MSBDMenuCore_DMToggleTodayViewFrom(UIButton *clockBtn);
MSBD_INTERNAL void MSBDMenuCore_DMOpenAppFullScreenThen(NSString *bundleID, void (^then)(void));
MSBD_INTERNAL void MSBDMenuCore_DMOpenAppFullScreen(NSString *bundleID);
MSBD_INTERNAL void MSBDMenuCore_DMOpenSettingsLinkAs(NSString *link, BOOL windowed, int attempt);
MSBD_INTERNAL BOOL MSBDMenuCore_DMCoverSheetShown(void);
MSBD_INTERNAL BOOL MSBDMenuCore_DMSMWindowAction(NSString *key, NSString *name);
MSBD_INTERNAL NSString *MSBDMenuCore_DMSMFullScreenBundle(void);
MSBD_INTERNAL BOOL MSBDMenuCore_DMSMFrontIsFullScreen(void);
#if DEBUG
MSBD_INTERNAL NSString *MSBDMenuCore_DMSMCardBundle(UIView *card);
#endif
MSBD_INTERNAL BOOL MSBDMenuCore_DMSMTitleBarAtScreenPoint(CGPoint p, UIScreen *screen, UIView *hit);
MSBD_INTERNAL BOOL MSBDMenuCore_DMSMScreenInSwitcher(UIScreen *screen);
MSBD_INTERNAL BOOL MSBDMenuCore_DMSMCardGoesHome(UIView *card);
MSBD_INTERNAL UIView *MSBDMenuCore_DMSMCardOfView(UIView *v);
MSBD_INTERNAL void MSBDMenuCore_DMSMFitTick(BOOL force);
MSBD_INTERNAL void MSBDMenuCore_DMAutoHideSMSlideBars(BOOL show, CGFloat h, BOOL animated);
MSBD_INTERNAL BOOL MSBDMenuCore_DMSMFree(void);
MSBD_INTERNAL void MSBDMenuCore_DMAutoHideSMRetop(BOOL layout, BOOL active, BOOL modeChanged);
MSBD_INTERNAL BOOL MSBDMenuCore_DMAutoHideSMPressHolds(void);
MSBD_INTERNAL DMRow *MSBDMenuCore_DMWindowPinMenuRow(NSString *barKey, BOOL otherBar);
MSBD_INTERNAL UIView *MSBDMenuCore_DMKeepCoveredActive(UIView *top);

#ifdef MSBD_MENU_BAR_TU
#define DMButtonPointerEffects MSBDMenuCore_DMButtonPointerEffects
#define DMFrontBoardSceneForBundle MSBDCoreFrontBoardSceneForBundle   // (the scene-action sender's scene lookups: MSBDCoreInternal.h)
#define DMSceneForBundle MSBDCoreSceneForBundle
#define gDMInCtor (*MSBDMenuCore_gDMInCtor_ref())
#define kLightsKey (*MSBDMenuCore_kLightsKey_ref())
#define kLogoKey (*MSBDMenuCore_kLogoKey_ref())
#define kButtonKey (*MSBDMenuCore_kButtonKey_ref())
#define kPillKey (*MSBDMenuCore_kPillKey_ref())
#define kShiftedKey (*MSBDMenuCore_kShiftedKey_ref())
#define kTrailShiftKey (*MSBDMenuCore_kTrailShiftKey_ref())
#define kClockShiftKey (*MSBDMenuCore_kClockShiftKey_ref())
#define kTabularFontKey (*MSBDMenuCore_kTabularFontKey_ref())
#define kIntendedAlphaKey (*MSBDMenuCore_kIntendedAlphaKey_ref())
#define kDateProxyKey (*MSBDMenuCore_kDateProxyKey_ref())
#define kBarDateOffKey (*MSBDMenuCore_kBarDateOffKey_ref())
#define gDMBarDateTurn (*MSBDMenuCore_gDMBarDateTurn_ref())
#define gDMDockPosition (*MSBDMenuCore_gDMDockPosition_ref())
#if MSBD_MENU_SCROLL_MENUS_SHIPPED
#define gScrollMenus (*MSBDMenuCore_gScrollMenus_ref())
#else
#define gScrollMenus ((BOOL)NO)
#endif
#define kStripHandlerKey (*MSBDMenuCore_kStripHandlerKey_ref())
#define kStripStateKey (*MSBDMenuCore_kStripStateKey_ref())
#define kStripPrevButtonKey (*MSBDMenuCore_kStripPrevButtonKey_ref())
#define kStripPrevIconKey (*MSBDMenuCore_kStripPrevIconKey_ref())
#define kStripNextButtonKey (*MSBDMenuCore_kStripNextButtonKey_ref())
#define kStripNextIconKey (*MSBDMenuCore_kStripNextIconKey_ref())
#define kClockButtonKey (*MSBDMenuCore_kClockButtonKey_ref())
#define kSpotIconKey (*MSBDMenuCore_kSpotIconKey_ref())
#define kSpotLockHidKey (*MSBDMenuCore_kSpotLockHidKey_ref())
#define kHoldKey (*MSBDMenuCore_kHoldKey_ref())
#define kHoldWantAlphaKey (*MSBDMenuCore_kHoldWantAlphaKey_ref())
#define kNoClockLayoutKey (*MSBDMenuCore_kNoClockLayoutKey_ref())
#define kClockSuppressedKey (*MSBDMenuCore_kClockSuppressedKey_ref())
#define kSpotButtonKey (*MSBDMenuCore_kSpotButtonKey_ref())
#define kEditLabelKey (*MSBDMenuCore_kEditLabelKey_ref())
#define kEditButtonKey (*MSBDMenuCore_kEditButtonKey_ref())
#define kEditPillKey (*MSBDMenuCore_kEditPillKey_ref())
#define kGoLabelKey (*MSBDMenuCore_kGoLabelKey_ref())
#define kGoButtonKey (*MSBDMenuCore_kGoButtonKey_ref())
#define kGoPillKey (*MSBDMenuCore_kGoPillKey_ref())
#define kWinLabelKey (*MSBDMenuCore_kWinLabelKey_ref())
#define kWinButtonKey (*MSBDMenuCore_kWinButtonKey_ref())
#define kWinPillKey (*MSBDMenuCore_kWinPillKey_ref())
#define kDispLabelKey (*MSBDMenuCore_kDispLabelKey_ref())
#define kDispButtonKey (*MSBDMenuCore_kDispButtonKey_ref())
#define kDispPillKey (*MSBDMenuCore_kDispPillKey_ref())
#define kAudioLabelKey (*MSBDMenuCore_kAudioLabelKey_ref())
#define kAudioButtonKey (*MSBDMenuCore_kAudioButtonKey_ref())
#define kFileLabelKey (*MSBDMenuCore_kFileLabelKey_ref())
#define kFileButtonKey (*MSBDMenuCore_kFileButtonKey_ref())
#define kFilePillKey (*MSBDMenuCore_kFilePillKey_ref())
#define kViewLabelKey (*MSBDMenuCore_kViewLabelKey_ref())
#define kViewButtonKey (*MSBDMenuCore_kViewButtonKey_ref())
#define kViewPillKey (*MSBDMenuCore_kViewPillKey_ref())
#define gAMButtonKeys (*MSBDMenuCore_gAMButtonKeys_ref())
#define gAMLabelKeys (*MSBDMenuCore_gAMLabelKeys_ref())
#define gAMPillKeys (*MSBDMenuCore_gAMPillKeys_ref())
#define kAudioPillKey (*MSBDMenuCore_kAudioPillKey_ref())
#define kHoverHandlerKey (*MSBDMenuCore_kHoverHandlerKey_ref())
#define kBackgroundKey (*MSBDMenuCore_kBackgroundKey_ref())
#define kAppLabelKey (*MSBDMenuCore_kAppLabelKey_ref())
#define kAppButtonKey (*MSBDMenuCore_kAppButtonKey_ref())
#define kAppPillKey (*MSBDMenuCore_kAppPillKey_ref())
#define DMBarRTL MSBDMenuCore_DMBarRTL
#define DMBarRect MSBDMenuCore_DMBarRect
#define DMBarSnapRect MSBDMenuCore_DMBarSnapRect
#define DMBarLead MSBDMenuCore_DMBarLead
#define DMBarTrail MSBDMenuCore_DMBarTrail
#define DMBarShift MSBDMenuCore_DMBarShift
#define DMBarShiftOf MSBDMenuCore_DMBarShiftOf
#define gDMLocaleGen (*MSBDMenuCore_gDMLocaleGen_ref())
#define DMBarUntransformed MSBDMenuCore_DMBarUntransformed
#if DEBUG
#define DMKeyLogHides MSBDMenuCore_DMKeyLogHides
#endif
#define gSMFitSlots (*MSBDMenuCore_gSMFitSlots_ref())
#define gDMScreenOff (*MSBDMenuCore_gDMScreenOff_ref())
#define DMGateTimer MSBDMenuCore_DMGateTimer
#define gStockBar (*MSBDMenuCore_gStockBar_ref())
#define DMCall MSBDMenuCore_DMCall
#define DMSBManager MSBDMenuCore_DMSBManager
#define DMBoolStr MSBDMenuCore_DMBoolStr
#define DMControlCenterActive MSBDMenuCore_DMControlCenterActive
#define DMDateString MSBDMenuCore_DMDateString
#define DMGARefuses MSBDMenuCore_DMGARefuses
#define DMEnterSafeMode MSBDMenuCore_DMEnterSafeMode
#define DMRespringNeedsVPNWarning MSBDMenuCore_DMRespringNeedsVPNWarning
#define gOwnRespringAt (*MSBDMenuCore_gOwnRespringAt_ref())
#define DMRespringWarnThen MSBDMenuCore_DMRespringWarnThen
#define DMRespringChecked MSBDMenuCore_DMRespringChecked
#define DMLock MSBDMenuCore_DMLock
#define DMSleep MSBDMenuCore_DMSleep
#define DMShutDown MSBDMenuCore_DMShutDown
#define DMOpenURL MSBDMenuCore_DMOpenURL
#define DMAppStoreUpdates MSBDMenuCore_DMAppStoreUpdates
#define DMAppNeedsFullScreen MSBDMenuCore_DMAppNeedsFullScreen
#define DMOpenAppSettings MSBDMenuCore_DMOpenAppSettings
#define DMPrewarmQuitClear MSBDMenuCore_DMPrewarmQuitClear
#define DMForceQuit MSBDMenuCore_DMForceQuit
#define DMFrontApp MSBDMenuCore_DMFrontApp
#define DMOwnHome MSBDMenuCore_DMOwnHome
#define DMMinimize MSBDMenuCore_DMMinimize
#define gStatusTextColor (*MSBDMenuCore_gStatusTextColor_ref())
#define gSSHActive (*MSBDMenuCore_gSSHActive_ref())
#define kSSHButtonKey (*MSBDMenuCore_kSSHButtonKey_ref())
#define kSSHIconKey (*MSBDMenuCore_kSSHIconKey_ref())
#define gVPNActive (*MSBDMenuCore_gVPNActive_ref())
#define gVPNAppBundleID (*MSBDMenuCore_gVPNAppBundleID_ref())
#define gVPNAppName (*MSBDMenuCore_gVPNAppName_ref())
#define gVPNConfigName (*MSBDMenuCore_gVPNConfigName_ref())
#define gVPNManager (*MSBDMenuCore_gVPNManager_ref())
#define kVPNButtonKey (*MSBDMenuCore_kVPNButtonKey_ref())
#define kVPNIconKey (*MSBDMenuCore_kVPNIconKey_ref())
#if DEBUG
#define gVPNFakeProvider (*MSBDMenuCore_gVPNFakeProvider_ref())
#endif
#define gWiFiMenuOn (*MSBDMenuCore_gWiFiMenuOn_ref())
#define kWiFiButtonKey (*MSBDMenuCore_kWiFiButtonKey_ref())
#define kWiFiIconKey (*MSBDMenuCore_kWiFiIconKey_ref())
#define kBattButtonKey (*MSBDMenuCore_kBattButtonKey_ref())
#define kCCButtonKey (*MSBDMenuCore_kCCButtonKey_ref())
#define kCCIconKey (*MSBDMenuCore_kCCIconKey_ref())
#define kCCPillKey (*MSBDMenuCore_kCCPillKey_ref())
#define gAirPodsMenuOn (*MSBDMenuCore_gAirPodsMenuOn_ref())
#define kAirPodsButtonKey (*MSBDMenuCore_kAirPodsButtonKey_ref())
#define kAirPodsIconKey (*MSBDMenuCore_kAirPodsIconKey_ref())
#if DEBUG
#define gDMIconsUpdatedCalls (*MSBDMenuCore_gDMIconsUpdatedCalls_ref())
#endif
#if DEBUG
#define gDMIconsUpdatedLayouts (*MSBDMenuCore_gDMIconsUpdatedLayouts_ref())
#endif
#define gShowMuteIcon (*MSBDMenuCore_gShowMuteIcon_ref())
#define gMuteIconShown (*MSBDMenuCore_gMuteIconShown_ref())
#define kMuteIconKey (*MSBDMenuCore_kMuteIconKey_ref())
#define kIconsRecheckKey (*MSBDMenuCore_kIconsRecheckKey_ref())
#define kIconsStartKey (*MSBDMenuCore_kIconsStartKey_ref())
#define kIconsBornKey (*MSBDMenuCore_kIconsBornKey_ref())
#define kIconsSlowLookKey (*MSBDMenuCore_kIconsSlowLookKey_ref())
#define gStatusIconsLeft (*MSBDMenuCore_gStatusIconsLeft_ref())
#define gAerialFlavor (*MSBDMenuCore_gAerialFlavor_ref())
#define DMAerialImageUUID MSBDMenuCore_DMAerialImageUUID
#define DMProcessAge MSBDMenuCore_DMProcessAge
#define DMAerialOpeningFor MSBDMenuCore_DMAerialOpeningFor
#define DMAerialTrigger MSBDMenuCore_DMAerialTrigger
#define DMActiveEngine MSBDMenuCore_DMActiveEngine
#define DMSMNormEncoding MSBDMenuCore_DMSMNormEncoding
#define DMSMSigOfMethod MSBDMenuCore_DMSMSigOfMethod
#if DEBUG
#define DMSMCardIsFullSize MSBDMenuCore_DMSMCardIsFullSize
#endif
#define DMSMInFullScreenCard MSBDMenuCore_DMSMInFullScreenCard
#define DMSMMainBarOn MSBDMenuCore_DMSMMainBarOn
#define DMSMMainBarChanged MSBDMenuCore_DMSMMainBarChanged
#define DMSMStripIsMenuBar MSBDMenuCore_DMSMStripIsMenuBar
#define DMSMStripHidden MSBDMenuCore_DMSMStripHidden
#define DMSMEngine MSBDMenuCore_DMSMEngine
#define DMFitEnabled MSBDMenuCore_DMFitEnabled
#define DMWindowedLaunchOn MSBDMenuCore_DMWindowedLaunchOn
#define DMDismissLibraryForWindow MSBDMenuCore_DMDismissLibraryForWindow
#define DMLaunchAsWindow MSBDMenuCore_DMLaunchAsWindow
#define DMStatusBarWindow MSBDMenuCore_DMStatusBarWindow
#define DMCoverShowFor MSBDMenuCore_DMCoverShowFor
#define DMCoverFadeOut MSBDMenuCore_DMCoverFadeOut
#define DMWaitFor MSBDMenuCore_DMWaitFor
#define kMilkyWayBackLevel (*MSBDMenuCore_kMilkyWayBackLevel_ref())
#define gDockMenuOpen (*MSBDMenuCore_gDockMenuOpen_ref())
#define gDockMenuWindow (*MSBDMenuCore_gDockMenuWindow_ref())
#define gHomeMenuOpen (*MSBDMenuCore_gHomeMenuOpen_ref())
#define DMIconMenuOpen MSBDMenuCore_DMIconMenuOpen
#define DMDockIconMenuOpen MSBDMenuCore_DMDockIconMenuOpen
#define gFullScreenActivatedBundle (*MSBDMenuCore_gFullScreenActivatedBundle_ref())
#define DMMilkyWayWindowCount MSBDMenuCore_DMMilkyWayWindowCount
#define DMVisibleWindowCount MSBDMenuCore_DMVisibleWindowCount
#define DMFullScreenAppInFront MSBDMenuCore_DMFullScreenAppInFront
#define DMDesiredWindowLevel MSBDMenuCore_DMDesiredWindowLevel
#define DMWindowLayer MSBDMenuCore_DMWindowLayer
#define DMApplyWindowLevel MSBDMenuCore_DMApplyWindowLevel
#define gWindowsHiddenForLibrary (*MSBDMenuCore_gWindowsHiddenForLibrary_ref())
#define gBarOverHidingApp (*MSBDMenuCore_gBarOverHidingApp_ref())
#define DMSwitcherVisible MSBDMenuCore_DMSwitcherVisible
#define DMSyncWindowFade MSBDMenuCore_DMSyncWindowFade
#define gForceFullScreenLaunch (*MSBDMenuCore_gForceFullScreenLaunch_ref())
#define DMMinimizeWindow MSBDMenuCore_DMMinimizeWindow
#define DMMinimizeStage MSBDMenuCore_DMMinimizeStage
#define DMSurfaceWindowForApp MSBDMenuCore_DMSurfaceWindowForApp
#define gIconTapLaunch (*MSBDMenuCore_gIconTapLaunch_ref())
#define DMBringFullScreenAppForward MSBDMenuCore_DMBringFullScreenAppForward
#define gPendingWindowFrame (*MSBDMenuCore_gPendingWindowFrame_ref())
#define gLastWindowFrames (*MSBDMenuCore_gLastWindowFrames_ref())
#define DMTopWindow MSBDMenuCore_DMTopWindow
#define DMAppForBundle MSBDMenuCore_DMAppForBundle
#define DMWindowsInFront MSBDMenuCore_DMWindowsInFront
#define DMZetsuLaunch MSBDMenuCore_DMZetsuLaunch
#define DMZetsuWindowOnItsWay MSBDMenuCore_DMZetsuWindowOnItsWay
#define kZetsuFrontLevel (*MSBDMenuCore_kZetsuFrontLevel_ref())
#define DMZetsuController MSBDMenuCore_DMZetsuController
#define kZetsuBarStartKey (*MSBDMenuCore_kZetsuBarStartKey_ref())
#define DMActiveApp MSBDMenuCore_DMActiveApp
#define DMSceneIsStageScene MSBDMenuCore_DMSceneIsStageScene
#define DMScreenOnAndUnlocked MSBDMenuCore_DMScreenOnAndUnlocked
#define DMSceneFrameIsCanvas MSBDMenuCore_DMSceneFrameIsCanvas
#if DEBUG
#define DMSymbolize MSBDMenuCore_DMSymbolize
#endif
#define DMLockUp MSBDMenuCore_DMLockUp
#define kBarLaidOutLockedKey (*MSBDMenuCore_kBarLaidOutLockedKey_ref())
#if DEBUG
#define gDMBarForceLockedOnce (*MSBDMenuCore_gDMBarForceLockedOnce_ref())
#endif
#define gDMCSPullPending (*MSBDMenuCore_gDMCSPullPending_ref())
#define gDMCSPullAt (*MSBDMenuCore_gDMCSPullAt_ref())
#define DMBarLockedNow MSBDMenuCore_DMBarLockedNow
#define DMBarCoverLeaving MSBDMenuCore_DMBarCoverLeaving
#define DMRelayoutUnattachedBars MSBDMenuCore_DMRelayoutUnattachedBars
#define DMHideAppBarItemsOf MSBDMenuCore_DMHideAppBarItemsOf
#define DMHideAppBarItemsNow MSBDMenuCore_DMHideAppBarItemsNow
#define DMSnapInvalidate MSBDMenuCore_DMSnapInvalidate
#define DMSnapBegin MSBDMenuCore_DMSnapBegin
#define DMSnapEnd MSBDMenuCore_DMSnapEnd
#define DMAllWindows MSBDMenuCore_DMAllWindows
#define DMAerialStages MSBDMenuCore_DMAerialStages
#define DMAerialStagesAll MSBDMenuCore_DMAerialStagesAll
#define DMStageBundle MSBDMenuCore_DMStageBundle
#define DMStageMinimized MSBDMenuCore_DMStageMinimized
#define DMTopStage MSBDMenuCore_DMTopStage
#define DMStageForBundle MSBDMenuCore_DMStageForBundle
#define DMAerialMoveStage MSBDMenuCore_DMAerialMoveStage
#define DMSnapWindowOf MSBDMenuCore_DMSnapWindowOf
#define DMA5MacGeometry MSBDMenuCore_DMA5MacGeometry
#define DMDockSideNow MSBDMenuCore_DMDockSideNow
#define DMUsableArea MSBDMenuCore_DMUsableArea
#define DMLayoutFrame MSBDMenuCore_DMLayoutFrame
#define DMNewWindowFrame MSBDMenuCore_DMNewWindowFrame
#define DMOpeningWindowFrameFor MSBDMenuCore_DMOpeningWindowFrameFor
#define gFitGroup (*MSBDMenuCore_gFitGroup_ref())
#define DMOpenFullScreen MSBDMenuCore_DMOpenFullScreen
#define gCtxAskedAt (*MSBDMenuCore_gCtxAskedAt_ref())
#define kStageBarHeight (*MSBDMenuCore_kStageBarHeight_ref())
#define kStageLightsKey (*MSBDMenuCore_kStageLightsKey_ref())
#define kStageClosingKey (*MSBDMenuCore_kStageClosingKey_ref())
#define DMStageInnerView MSBDMenuCore_DMStageInnerView
#define gStatusLightsFrame (*MSBDMenuCore_gStatusLightsFrame_ref())
#define gStatusLightsDotY (*MSBDMenuCore_gStatusLightsDotY_ref())
#define gStatusLightsTime (*MSBDMenuCore_gStatusLightsTime_ref())
#define DMApplyGroupSlots MSBDMenuCore_DMApplyGroupSlots
#define kStageGestureKey (*MSBDMenuCore_kStageGestureKey_ref())
#define DMHardwareKeyboardAttached MSBDMenuCore_DMHardwareKeyboardAttached
#define gRestoringWindows (*MSBDMenuCore_gRestoringWindows_ref())
#define DMKeyboardFocusController MSBDMenuCore_DMKeyboardFocusController
#define DMBundleOfSceneID MSBDMenuCore_DMBundleOfSceneID
#define DMThirdWindowSides MSBDMenuCore_DMThirdWindowSides
#define DMAppSupportsMultipleScenes MSBDMenuCore_DMAppSupportsMultipleScenes
#define DMUserRunningApps MSBDMenuCore_DMUserRunningApps
#define DMForceQuitAll MSBDMenuCore_DMForceQuitAll
#define DMShowForceQuitList MSBDMenuCore_DMShowForceQuitList
#define DMLiveRunningBundleIDs MSBDMenuCore_DMLiveRunningBundleIDs
#define DMNativeStepBackForOpen MSBDMenuCore_DMNativeStepBackForOpen
#define DMNoteOwnPasteboardCopy MSBDMenuCore_DMNoteOwnPasteboardCopy
#define DMMemMonLayoutIcon MSBDMenuCore_DMMemMonLayoutIcon
#define DMWPBarBackdrop MSBDMenuCore_DMWPBarBackdrop
#define DMCCPanelOwnsCCBars MSBDMenuCore_DMCCPanelOwnsCCBars
#define DMCCPanelEscape MSBDMenuCore_DMCCPanelEscape
#define DMCCPanelLeavesDesktop MSBDMenuCore_DMCCPanelLeavesDesktop
#define DMCCTCloseThen MSBDMenuCore_DMCCTCloseThen
#define DMCCTScreenOff MSBDMenuCore_DMCCTScreenOff
#define DMCC18PanelEscape MSBDMenuCore_DMCC18PanelEscape
#define DMCC18OwnsCCBars MSBDMenuCore_DMCC18OwnsCCBars
#define DMPromptBeforeLaunch MSBDMenuCore_DMPromptBeforeLaunch
#define DMMinimizeAllRowFor MSBDMenuCore_DMMinimizeAllRowFor
#define DMOpenWindowMenu MSBDMenuCore_DMOpenWindowMenu
#define gShowSeconds (*MSBDMenuCore_gShowSeconds_ref())
#define gShowWindowButtons (*MSBDMenuCore_gShowWindowButtons_ref())
#define gHideMultitaskingDots (*MSBDMenuCore_gHideMultitaskingDots_ref())
#define gDotsAffordance (*MSBDMenuCore_gDotsAffordance_ref())
#define gDotsOwnChange (*MSBDMenuCore_gDotsOwnChange_ref())
#define kDotsWantAlphaKey (*MSBDMenuCore_kDotsWantAlphaKey_ref())
#define kDotsWantHiddenKey (*MSBDMenuCore_kDotsWantHiddenKey_ref())
#define kDotsHolderKey (*MSBDMenuCore_kDotsHolderKey_ref())
#define kDotsTouchOffKey (*MSBDMenuCore_kDotsTouchOffKey_ref())
#define gDotsViews (*MSBDMenuCore_gDotsViews_ref())
#define gShowSpotlight (*MSBDMenuCore_gShowSpotlight_ref())
#define gClockOpensToday (*MSBDMenuCore_gClockOpensToday_ref())
#define DMTodayGiveBack MSBDMenuCore_DMTodayGiveBack
#define DMToggleTodayViewFrom MSBDMenuCore_DMToggleTodayViewFrom
#define DMOpenAppFullScreenThen MSBDMenuCore_DMOpenAppFullScreenThen
#define DMOpenAppFullScreen MSBDMenuCore_DMOpenAppFullScreen
#define DMOpenSettingsLinkAs MSBDMenuCore_DMOpenSettingsLinkAs
#define DMCoverSheetShown MSBDMenuCore_DMCoverSheetShown
#define DMSMWindowAction MSBDMenuCore_DMSMWindowAction
#define DMSMFullScreenBundle MSBDMenuCore_DMSMFullScreenBundle
#define DMSMFrontIsFullScreen MSBDMenuCore_DMSMFrontIsFullScreen
#if DEBUG
#define DMSMCardBundle MSBDMenuCore_DMSMCardBundle
#endif
#define DMSMTitleBarAtScreenPoint MSBDMenuCore_DMSMTitleBarAtScreenPoint
#define DMSMScreenInSwitcher MSBDMenuCore_DMSMScreenInSwitcher
#define DMSMCardGoesHome MSBDMenuCore_DMSMCardGoesHome
#define DMSMCardOfView MSBDMenuCore_DMSMCardOfView
#define DMSMFitTick MSBDMenuCore_DMSMFitTick
#define DMAutoHideSMSlideBars MSBDMenuCore_DMAutoHideSMSlideBars
#define DMSMFree MSBDMenuCore_DMSMFree
#define DMAutoHideSMRetop MSBDMenuCore_DMAutoHideSMRetop
#define DMAutoHideSMPressHolds MSBDMenuCore_DMAutoHideSMPressHolds
#define DMWindowPinMenuRow MSBDMenuCore_DMWindowPinMenuRow
#define DMKeepCoveredActive MSBDMenuCore_DMKeepCoveredActive
void DMWhenAppDrawn(NSString *bundleID, BOOL needFront, double timeout, void (^done)(BOOL ready));
void DMNoteOpenedBeforeRestore(NSString *bundleID);
NSString *DMSMFrontWindowKey(void);
static inline NSString *DMSMExpect(const char *ret, ...) {
    char stack[256];
    size_t n = 0;
    va_list ap;
    va_start(ap, ret);
    const char *part = ret;
    for (int step = 0; ; step++) {
        if (part) {
            for (const char *p = part; *p; p++) {
                char ch = *p;
                if (ch >= '0' && ch <= '9') continue;
                if (ch == 'r' || ch == 'n' || ch == 'N' || ch == 'o' || ch == 'O' || ch == 'R' || ch == 'V') continue;
                if (ch == '"') { p++; while (*p && *p != '"') p++; if (!*p) break; continue; }
                if (ch == '{' || ch == '(') {
                    if (n + 1 >= sizeof(stack)) { va_end(ap); goto slow; }
                    stack[n++] = ch;
                    const char *q = p + 1;
                    while (*q && *q != '=' && *q != '}' && *q != ')' && *q != '{') q++;
                    if (*q == '=') p = q;
                    continue;
                }
                if (ch == '?' && n > 0 && stack[n - 1] == '@') continue;
                if (n + 1 >= sizeof(stack)) { va_end(ap); goto slow; }
                stack[n++] = ch;
            }
        }
        if (step == 0) {
            if (n + 2 >= sizeof(stack)) { va_end(ap); goto slow; }
            stack[n++] = '@'; stack[n++] = ':';
        }
        part = va_arg(ap, const char *);
        if (!part) break;
    }
    va_end(ap);
    return (__bridge_transfer NSString *)CFStringCreateWithBytes(kCFAllocatorDefault, (const UInt8 *)stack, (CFIndex)n, kCFStringEncodingASCII, false);
slow:;
    NSMutableString *s = [NSMutableString stringWithString:DMSMNormEncoding(ret) ?: @""];
    [s appendString:@"@:"];
    va_start(ap, ret);
    for (const char *a = va_arg(ap, const char *); a; a = va_arg(ap, const char *)) [s appendString:DMSMNormEncoding(a) ?: @""];
    va_end(ap);
    return s;
}
#endif
