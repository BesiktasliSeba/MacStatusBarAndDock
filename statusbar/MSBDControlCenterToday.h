// MSBDControlCenterToday.h -- Internal module interface for Wave 2 M06 (MSBDControlCenterToday.x).
// Covers Mac Control Center (15-17 CCPanel/CCTiles, 18 CC18Shape/CC18Tiles, BigSurCenter, CCStyle, CCAutoAdd, RAM/CPU tile),
// Today View from the clock + Today Notifications, and Mac-style Notification Banners.
#pragma once

#import "MSBDCoreInternal.h"
#include "../common/CCStyleNow.h"
#include "../common/BannerStyleNow.h"

@class DMTNRow;

#ifndef MSBD_DMENGINE_DECLARED
#define MSBD_DMENGINE_DECLARED 1
typedef enum { DMEngineNone = 0, DMEngineMilkyWay, DMEngineAerial, DMEngineZetsu } DMEngine;
#endif

#ifndef MSBD_DMROWSHOST_DECLARED
#define MSBD_DMROWSHOST_DECLARED 1
enum { kDMRowsHostMenu = 0, kDMRowsHostCC = 1, kDMRowsHostCCLocked = 2 };
#endif

// ---- Named %group initializer for M06's 3 former ungrouped hooks (called from StatusBar.x %ctor mainhooks) ----
MSBD_INTERNAL void MSBDControlCenterMainHooksInit(void);

// ---- Module -> Core entry points (MSBDCC_*) ----
MSBD_INTERNAL void MSBDCC_DMApplyControlCenterScale(void);
MSBD_INTERNAL void MSBDCC_DMApplyHomeScreenTodayPage(void);
#if DEBUG
MSBD_INTERNAL double MSBDCC_DMAvailableRAM(void);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMBannerDebug(NSString *what);
#endif
MSBD_INTERNAL void MSBDCC_DMBannerStyleInit(BOOL hooks);
MSBD_INTERNAL void MSBDCC_DMBannerStyleLook(NSString *why);
MSBD_INTERNAL BOOL MSBDCC_DMBannerStyleSwitchDue(void);
MSBD_INTERNAL NSString * MSBDCC_DMBannerStyleSwitchText(NSString *how);
#if DEBUG
MSBD_INTERNAL BOOL MSBDCC_DMBannersOn(void);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMCC18DebugTrigger(NSString *cmd);
#endif
MSBD_INTERNAL void MSBDCC_DMCC18Init(void);
MSBD_INTERNAL BOOL MSBDCC_DMCC18OwnsCCBars(void);
MSBD_INTERNAL BOOL MSBDCC_DMCC18PanelEscape(NSSet<UIPress *> *presses);
MSBD_INTERNAL void MSBDCC_DMCC18PrefsChanged(void);
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMCCAutoAddDecide(NSString *when);
#endif
MSBD_INTERNAL void MSBDCC_DMCCAutoAddInit(void);
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMCCAutoAddMark(NSString *key, NSString *value);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMCCAutoAddMeasureNow(NSString *when);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMCCAutoAddRects(void);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMCCAutoAddReport(void);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMCCAutoAddTestList(NSString *mid, BOOL add);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMCCPDebugTrigger(NSString *cmd);
#endif
MSBD_INTERNAL void MSBDCC_DMCCPPrefsChanged(void);
MSBD_INTERNAL void MSBDCC_DMCCPStyleFollow(void);
MSBD_INTERNAL BOOL MSBDCC_DMCCPanelEscape(NSSet<UIPress *> *presses);
MSBD_INTERNAL void MSBDCC_DMCCPanelInit(void);
MSBD_INTERNAL BOOL MSBDCC_DMCCPanelLeavesDesktop(void);
MSBD_INTERNAL BOOL MSBDCC_DMCCPanelOwnsCCBars(void);
MSBD_INTERNAL BOOL MSBDCC_DMCCPanelWanted(void);
MSBD_INTERNAL void MSBDCC_DMCCPresentSeenInit(void);
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMCCProbeIvarPath(NSString *spec);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMCCProbeOpen(BOOL show);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMCCProbeProtocol(NSString *name);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMCCProbeSettings(void);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMCCProbeSizes(void);
#endif
#if DEBUG
MSBD_INTERNAL id MSBDCC_DMCCSettingsProvider(void);
#endif
MSBD_INTERNAL void MSBDCC_DMCCStyleInit(void);
MSBD_INTERNAL void MSBDCC_DMCCStyleLook(NSString *why);
MSBD_INTERNAL BOOL MSBDCC_DMCCStyleSwitchDue(void);
MSBD_INTERNAL NSString * MSBDCC_DMCCStyleSwitchText(NSString *how);
MSBD_INTERNAL dispatch_block_t MSBDCC_DMCCTCloseThen(dispatch_block_t action);
#if DEBUG
MSBD_INTERNAL BOOL MSBDCC_DMCCTDebugTrigger(NSString *cmd);
#endif
MSBD_INTERNAL NSString * MSBDCC_DMCCTFrameworkString(const char *framework, const char *symbol);
MSBD_INTERNAL void MSBDCC_DMCCTScreenOff(void);
MSBD_INTERNAL UIImage * MSBDCC_DMCCTSymbol(NSString *name, CGFloat pt, UIImageSymbolWeight w);
MSBD_INTERNAL void MSBDCC_DMCCTWiFiListChanged(void);
MSBD_INTERNAL BOOL MSBDCC_DMCCTWiFiPageShown(void);
#if DEBUG
MSBD_INTERNAL double MSBDCC_DMCPULoad(void);
#endif
#if DEBUG
MSBD_INTERNAL UIView * MSBDCC_DMEnclosingTile(UIView *v, BOOL stockToo);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMInitTodayOffsetProbe(void);
#endif
#if DEBUG
MSBD_INTERNAL NSString * MSBDCC_DMNearestObjCMethod(uintptr_t a);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMOfferRAMCPU(void);
#endif
#if DEBUG
MSBD_INTERNAL BOOL MSBDCC_DMOpenTodayPanel(UIButton *clockBtn);
#endif
MSBD_INTERNAL void MSBDCC_DMPrewarmControlCenter(int attempt);
#if DEBUG
MSBD_INTERNAL NSString * MSBDCC_DMProbeStack(void);
#endif
#if DEBUG
MSBD_INTERNAL NSArray * MSBDCC_DMRAMCPUInPlaceList(id provider);
#endif
#if DEBUG
MSBD_INTERNAL BOOL MSBDCC_DMRAMCPUOfferDeclined(void);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMScaleControlCenterPanel(UIView *content);
#endif
MSBD_INTERNAL void MSBDCC_DMStockCCTilesInit(void);
#if DEBUG
MSBD_INTERNAL BOOL MSBDCC_DMTNIsTest(id r);
#endif
#if DEBUG
MSBD_INTERNAL NSArray * MSBDCC_DMTNRequests(void);
#endif
#if DEBUG
MSBD_INTERNAL CGFloat MSBDCC_DMTNReveal(DMTNRow *row);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMTNRowSettle(DMTNRow *row, CGFloat to);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMTNSwipeAway(DMTNRow *row, CGFloat dir, CGFloat velocity, NSString *why);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMTNTestInfo(void);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMTNTestInit(void);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMTNTestPost(int n, unsigned long long dest, long long persistence);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMTNTestProbe(void);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMTNTestSource(void);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDCC_DMTNTestWithdraw(void);
#endif
MSBD_INTERNAL void MSBDCC_DMTNWatchInit(void);
MSBD_INTERNAL void MSBDCC_DMTodayGiveBack(NSString *why);
MSBD_INTERNAL void MSBDCC_DMTodayKeepOffsetInit(void);
MSBD_INTERNAL void MSBDCC_DMToggleTodayViewFrom(UIButton *clockBtn);
MSBD_INTERNAL void MSBDCC_DMTryHookBigSurCenter(int attempt);
MSBD_INTERNAL void MSBDCC_DMWatchTodayView(void);

// ---- Module -> Core shared state accessors ----
MSBD_INTERNAL BOOL *MSBDCC_gCCPSizeStored_ref(void);
MSBD_INTERNAL double *MSBDCC_gCCPSizeValue_ref(void);
MSBD_INTERNAL BOOL *MSBDCC_gClockOpensToday_ref(void);
MSBD_INTERNAL BOOL *MSBDCC_gTodayNotifications_ref(void);
#if DEBUG
MSBD_INTERNAL int *MSBDCC_gCCAutoAddUntold_ref(void);
#endif
#if DEBUG
MSBD_INTERNAL int *MSBDCC_gDMBannerChosen_ref(void);
#endif
#if DEBUG
MSBD_INTERNAL uint64_t *MSBDCC_gDMBannerPublished_ref(void);
#endif
#if DEBUG
MSBD_INTERNAL int *MSBDCC_gDMCCStyleChosen_ref(void);
#endif
#if DEBUG
MSBD_INTERNAL uint64_t *MSBDCC_gDMCCStylePublished_ref(void);
#endif
#if DEBUG
MSBD_INTERNAL UIView * __strong *MSBDCC_gTNBox_ref(void);
#endif
#if DEBUG
MSBD_INTERNAL UIView * MSBDCC_gTNPanel_get(void);
#endif
#if DEBUG
MSBD_INTERNAL NSMutableDictionary<NSString *, DMTNRow *> * __strong *MSBDCC_gTNRows_ref(void);
#endif
#if DEBUG
MSBD_INTERNAL UIStackView * MSBDCC_gTNStack_get(void);
#endif
#if DEBUG
MSBD_INTERNAL BOOL *MSBDCC_gTNTestLong_ref(void);
#endif
#if DEBUG
MSBD_INTERNAL UIScrollView * MSBDCC_gTodayList_get(void);
#endif
#if DEBUG
MSBD_INTERNAL UIView * MSBDCC_gTodayPanel_get(void);
#endif
#if DEBUG
MSBD_INTERNAL BOOL *MSBDCC_gTodayProbeOn_ref(void);
#endif
#if DEBUG
MSBD_INTERNAL UIViewController * __strong *MSBDCC_gTodayVC_ref(void);
#endif

// ---- Core -> Module bridges (MSBDCCCore_*) ----
MSBD_INTERNAL NSString *MSBDCoreDeskSMExpect(const char *ret, ...);
#if DEBUG
MSBD_INTERNAL BOOL MSBDCCCore_DMAXRunning(void);
#endif
MSBD_INTERNAL void MSBDCCCore_DMAXScreenChanged(id element);
MSBD_INTERNAL DMEngine MSBDCCCore_DMActiveEngine(void);
MSBD_INTERNAL NSArray<UIWindow *> * MSBDCCCore_DMAllWindows(void);
MSBD_INTERNAL UIImage * MSBDCCCore_DMAppIcon(NSString *bundleID);
MSBD_INTERNAL BOOL MSBDCCCore_DMBarRTL(UIView *v);
MSBD_INTERNAL NSString * MSBDCCCore_DMBoolStr(id obj, NSString *name);
#if DEBUG
MSBD_INTERNAL NSString * MSBDCCCore_DMBundleOfSceneID(id scene);
#endif
MSBD_INTERNAL id MSBDCCCore_DMCall(id obj, NSString *name);
MSBD_INTERNAL void MSBDCCCore_DMCloseOverlay(void);
MSBD_INTERNAL dispatch_block_t MSBDCCCore_DMCloseThen(dispatch_block_t action);
MSBD_INTERNAL BOOL MSBDCCCore_DMControlCenterActive(void);
MSBD_INTERNAL id MSBDCCCore_DMControlCenterController(void);
MSBD_INTERNAL CGRect MSBDCCCore_DMConvertToHost(UIView *view, CGRect rect, UIView *host);
MSBD_INTERNAL int MSBDCCCore_DMDockSideNow(CGSize screen);
MSBD_INTERNAL CGFloat MSBDCCCore_DMEffectiveAlpha(UIView *v);
MSBD_INTERNAL void MSBDCCCore_DMForceLeftToRight(UIView *v, int depth);
MSBD_INTERNAL SBApplication * MSBDCCCore_DMFrontApp(void);
MSBD_INTERNAL BOOL MSBDCCCore_DMGARefuses(NSString *what);
#if DEBUG
MSBD_INTERNAL BOOL MSBDCCCore_DMHardwareKeyboardAttached(void);
#endif
MSBD_INTERNAL UIView * MSBDCCCore_DMHostFor(UIView *fg);
MSBD_INTERNAL BOOL MSBDCCCore_DMIsExtMenuHost(UIView *host);
#if DEBUG
MSBD_INTERNAL id MSBDCCCore_DMKeyboardFocusController(void);
#endif
MSBD_INTERNAL BOOL MSBDCCCore_DMLockUp(id mgr);
MSBD_INTERNAL UIVisualEffectView * MSBDCCCore_DMMakeBlur(CGFloat radius);
MSBD_INTERNAL UIControl * MSBDCCCore_DMMakeOverlay(UIView *host, CGFloat dimAlpha);
MSBD_INTERNAL CGFloat MSBDCCCore_DMMenuBarHeight(void);
MSBD_INTERNAL CGFloat MSBDCCCore_DMMenuBarStockHeight(void);
MSBD_INTERNAL UIColor * MSBDCCCore_DMMenuDividerColor(void);
MSBD_INTERNAL CGFloat MSBDCCCore_DMMenuTextPt(void);
MSBD_INTERNAL NSUInteger MSBDCCCore_DMMinimizeAllWindowsOn(UIScreen *screen);
MSBD_INTERNAL void MSBDCCCore_DMOpenURL(NSString *urlString, NSString *tag);
MSBD_INTERNAL CGFloat MSBDCCCore_DMPanelItemHeight(id it);
MSBD_INTERNAL BOOL MSBDCCCore_DMPlainEngineLoaded(void);
MSBD_INTERNAL id MSBDCCCore_DMProxyForBundle(NSString *bundleID);
MSBD_INTERNAL void MSBDCCCore_DMRemoveOverlayNow(void);
MSBD_INTERNAL void MSBDCCCore_DMRespringChecked(void);
MSBD_INTERNAL BOOL MSBDCCCore_DMRowsHostLocked(void);
MSBD_INTERNAL id MSBDCCCore_DMSBManager(const char *cls);
MSBD_INTERNAL BOOL MSBDCCCore_DMSMEnginePicked(void);
MSBD_INTERNAL BOOL MSBDCCCore_DMSMSigOK(id obj, SEL sel, NSString *want, const char *what);
MSBD_INTERNAL void MSBDCCCore_DMSnapInvalidate(void);
#if DEBUG
MSBD_INTERNAL void MSBDCCCore_DMSymbolize(unsigned long long a);
#endif
MSBD_INTERNAL UIUserInterfaceStyle MSBDCCCore_DMSystemInterfaceStyle(void);
MSBD_INTERNAL CGRect MSBDCCCore_DMUsableArea(void);
MSBD_INTERNAL BOOL MSBDCCCore_DMWindowingEnabled(void);
#if DEBUG
MSBD_INTERNAL NSHashTable * __strong *MSBDCCCore_gAllBarCopies_ref(void);
#endif
MSBD_INTERNAL CGFloat *MSBDCCCore_gCCScale_ref(void);
MSBD_INTERNAL BOOL *MSBDCCCore_gCCWindowSeen_ref(void);
MSBD_INTERNAL NSHashTable * __strong *MSBDCCCore_gCopies_ref(void);
MSBD_INTERNAL int *MSBDCCCore_gDMBarSize_ref(void);
MSBD_INTERNAL int *MSBDCCCore_gDMRowsHost_ref(void);
MSBD_INTERNAL NSSet<NSString *> * __strong *MSBDCCCore_gMinimizedOnlyApps_ref(void);
MSBD_INTERNAL NSObject * __strong *MSBDCCCore_gMinimizedOnlyLock_ref(void);
MSBD_INTERNAL UIView * __strong *MSBDCCCore_gOverlay_ref(void);
MSBD_INTERNAL UIButton * __weak *MSBDCCCore_gOverlayTitle_ref(void);
#if DEBUG
MSBD_INTERNAL CFTimeInterval *MSBDCCCore_gStartupBegan_ref(void);
#endif
MSBD_INTERNAL BOOL *MSBDCCCore_gStockBar_ref(void);
MSBD_INTERNAL BOOL *MSBDCCCore_gWiFiMenuOn_ref(void);
MSBD_INTERNAL const void * MSBDCCCore_kClockButtonKey(void);
#if DEBUG
MSBD_INTERNAL const void * MSBDCCCore_kHoldKey(void);
MSBD_INTERNAL const void * MSBDCCCore_kLogoKey(void);
#endif

#ifndef MSBD_CC_MODULE_TU
#define DMApplyControlCenterScale MSBDCC_DMApplyControlCenterScale
#define DMApplyHomeScreenTodayPage MSBDCC_DMApplyHomeScreenTodayPage
#if DEBUG
#define DMAvailableRAM MSBDCC_DMAvailableRAM
#endif
#if DEBUG
#define DMBannerDebug MSBDCC_DMBannerDebug
#endif
#define DMBannerStyleInit MSBDCC_DMBannerStyleInit
#define DMBannerStyleLook MSBDCC_DMBannerStyleLook
#define DMBannerStyleSwitchDue MSBDCC_DMBannerStyleSwitchDue
#define DMBannerStyleSwitchText MSBDCC_DMBannerStyleSwitchText
#if DEBUG
#define DMBannersOn MSBDCC_DMBannersOn
#endif
#if DEBUG
#define DMCC18DebugTrigger MSBDCC_DMCC18DebugTrigger
#endif
#define DMCC18Init MSBDCC_DMCC18Init
#define DMCC18OwnsCCBars MSBDCC_DMCC18OwnsCCBars
#define DMCC18PanelEscape MSBDCC_DMCC18PanelEscape
#define DMCC18PrefsChanged MSBDCC_DMCC18PrefsChanged
#if DEBUG
#define DMCCAutoAddDecide MSBDCC_DMCCAutoAddDecide
#endif
#define DMCCAutoAddInit MSBDCC_DMCCAutoAddInit
#if DEBUG
#define DMCCAutoAddMark MSBDCC_DMCCAutoAddMark
#endif
#if DEBUG
#define DMCCAutoAddMeasureNow MSBDCC_DMCCAutoAddMeasureNow
#endif
#if DEBUG
#define DMCCAutoAddRects MSBDCC_DMCCAutoAddRects
#endif
#if DEBUG
#define DMCCAutoAddReport MSBDCC_DMCCAutoAddReport
#endif
#if DEBUG
#define DMCCAutoAddTestList MSBDCC_DMCCAutoAddTestList
#endif
#if DEBUG
#define DMCCPDebugTrigger MSBDCC_DMCCPDebugTrigger
#endif
#define DMCCPPrefsChanged MSBDCC_DMCCPPrefsChanged
#define DMCCPStyleFollow MSBDCC_DMCCPStyleFollow
#define DMCCPanelEscape MSBDCC_DMCCPanelEscape
#define DMCCPanelInit MSBDCC_DMCCPanelInit
#define DMCCPanelLeavesDesktop MSBDCC_DMCCPanelLeavesDesktop
#define DMCCPanelOwnsCCBars MSBDCC_DMCCPanelOwnsCCBars
#define DMCCPanelWanted MSBDCC_DMCCPanelWanted
#define DMCCPresentSeenInit MSBDCC_DMCCPresentSeenInit
#if DEBUG
#define DMCCProbeIvarPath MSBDCC_DMCCProbeIvarPath
#endif
#if DEBUG
#define DMCCProbeOpen MSBDCC_DMCCProbeOpen
#endif
#if DEBUG
#define DMCCProbeProtocol MSBDCC_DMCCProbeProtocol
#endif
#if DEBUG
#define DMCCProbeSettings MSBDCC_DMCCProbeSettings
#endif
#if DEBUG
#define DMCCProbeSizes MSBDCC_DMCCProbeSizes
#endif
#if DEBUG
#define DMCCSettingsProvider MSBDCC_DMCCSettingsProvider
#endif
#define DMCCStyleInit MSBDCC_DMCCStyleInit
#define DMCCStyleLook MSBDCC_DMCCStyleLook
#define DMCCStyleSwitchDue MSBDCC_DMCCStyleSwitchDue
#define DMCCStyleSwitchText MSBDCC_DMCCStyleSwitchText
#define DMCCTCloseThen MSBDCC_DMCCTCloseThen
#if DEBUG
#define DMCCTDebugTrigger MSBDCC_DMCCTDebugTrigger
#endif
#define DMCCTFrameworkString MSBDCC_DMCCTFrameworkString
#define DMCCTScreenOff MSBDCC_DMCCTScreenOff
#define DMCCTSymbol MSBDCC_DMCCTSymbol
#define DMCCTWiFiListChanged MSBDCC_DMCCTWiFiListChanged
#define DMCCTWiFiPageShown MSBDCC_DMCCTWiFiPageShown
#if DEBUG
#define DMCPULoad MSBDCC_DMCPULoad
#endif
#if DEBUG
#define DMEnclosingTile MSBDCC_DMEnclosingTile
#endif
#if DEBUG
#define DMInitTodayOffsetProbe MSBDCC_DMInitTodayOffsetProbe
#endif
#if DEBUG
#define DMNearestObjCMethod MSBDCC_DMNearestObjCMethod
#endif
#if DEBUG
#define DMOfferRAMCPU MSBDCC_DMOfferRAMCPU
#endif
#if DEBUG
#define DMOpenTodayPanel MSBDCC_DMOpenTodayPanel
#endif
#define DMPrewarmControlCenter MSBDCC_DMPrewarmControlCenter
#if DEBUG
#define DMProbeStack MSBDCC_DMProbeStack
#endif
#if DEBUG
#define DMRAMCPUInPlaceList MSBDCC_DMRAMCPUInPlaceList
#endif
#if DEBUG
#define DMRAMCPUOfferDeclined MSBDCC_DMRAMCPUOfferDeclined
#endif
#if DEBUG
#define DMScaleControlCenterPanel MSBDCC_DMScaleControlCenterPanel
#endif
#define DMStockCCTilesInit MSBDCC_DMStockCCTilesInit
#if DEBUG
#define DMTNIsTest MSBDCC_DMTNIsTest
#endif
#if DEBUG
#define DMTNRequests MSBDCC_DMTNRequests
#endif
#if DEBUG
#define DMTNReveal MSBDCC_DMTNReveal
#endif
#if DEBUG
#define DMTNRowSettle MSBDCC_DMTNRowSettle
#endif
#if DEBUG
#define DMTNSwipeAway MSBDCC_DMTNSwipeAway
#endif
#if DEBUG
#define DMTNTestInfo MSBDCC_DMTNTestInfo
#endif
#if DEBUG
#define DMTNTestInit MSBDCC_DMTNTestInit
#endif
#if DEBUG
#define DMTNTestPost MSBDCC_DMTNTestPost
#endif
#if DEBUG
#define DMTNTestProbe MSBDCC_DMTNTestProbe
#endif
#if DEBUG
#define DMTNTestSource MSBDCC_DMTNTestSource
#endif
#if DEBUG
#define DMTNTestWithdraw MSBDCC_DMTNTestWithdraw
#endif
#define DMTNWatchInit MSBDCC_DMTNWatchInit
#define DMTodayGiveBack MSBDCC_DMTodayGiveBack
#define DMTodayKeepOffsetInit MSBDCC_DMTodayKeepOffsetInit
#define DMToggleTodayViewFrom MSBDCC_DMToggleTodayViewFrom
#define DMTryHookBigSurCenter MSBDCC_DMTryHookBigSurCenter
#define DMWatchTodayView MSBDCC_DMWatchTodayView
#define gCCPSizeStored (*MSBDCC_gCCPSizeStored_ref())
#define gCCPSizeValue (*MSBDCC_gCCPSizeValue_ref())
#define gClockOpensToday (*MSBDCC_gClockOpensToday_ref())
#define gTodayNotifications (*MSBDCC_gTodayNotifications_ref())
#if DEBUG
#define gCCAutoAddUntold (*MSBDCC_gCCAutoAddUntold_ref())
#endif
#if DEBUG
#define gDMBannerChosen (*MSBDCC_gDMBannerChosen_ref())
#endif
#if DEBUG
#define gDMBannerPublished (*MSBDCC_gDMBannerPublished_ref())
#endif
#if DEBUG
#define gDMCCStyleChosen (*MSBDCC_gDMCCStyleChosen_ref())
#endif
#if DEBUG
#define gDMCCStylePublished (*MSBDCC_gDMCCStylePublished_ref())
#endif
#if DEBUG
#define gTNBox (*MSBDCC_gTNBox_ref())
#endif
#if DEBUG
#define gTNPanel (MSBDCC_gTNPanel_get())
#endif
#if DEBUG
#define gTNRows (*MSBDCC_gTNRows_ref())
#endif
#if DEBUG
#define gTNStack (MSBDCC_gTNStack_get())
#endif
#if DEBUG
#define gTNTestLong (*MSBDCC_gTNTestLong_ref())
#endif
#if DEBUG
#define gTodayList (MSBDCC_gTodayList_get())
#endif
#if DEBUG
#define gTodayPanel (MSBDCC_gTodayPanel_get())
#endif
#if DEBUG
#define gTodayProbeOn (*MSBDCC_gTodayProbeOn_ref())
#endif
#if DEBUG
#define gTodayVC (*MSBDCC_gTodayVC_ref())
#endif
#else /* MSBD_CC_MODULE_TU */
#define DMSMExpect MSBDCoreDeskSMExpect
#if DEBUG
#define DMAXRunning MSBDCCCore_DMAXRunning
#endif
#define DMAXScreenChanged MSBDCCCore_DMAXScreenChanged
#define DMActiveEngine MSBDCCCore_DMActiveEngine
#define DMAllWindows MSBDCCCore_DMAllWindows
#define DMAppIcon MSBDCCCore_DMAppIcon
#define DMBarRTL MSBDCCCore_DMBarRTL
#define DMBoolStr MSBDCCCore_DMBoolStr
#if DEBUG
#define DMBundleOfSceneID MSBDCCCore_DMBundleOfSceneID
#endif
#define DMCall MSBDCCCore_DMCall
#define DMCloseOverlay MSBDCCCore_DMCloseOverlay
#define DMCloseThen MSBDCCCore_DMCloseThen
#define DMControlCenterActive MSBDCCCore_DMControlCenterActive
#define DMControlCenterController MSBDCCCore_DMControlCenterController
#define DMConvertToHost MSBDCCCore_DMConvertToHost
#define DMDockSideNow MSBDCCCore_DMDockSideNow
#define DMEffectiveAlpha MSBDCCCore_DMEffectiveAlpha
#define DMForceLeftToRight MSBDCCCore_DMForceLeftToRight
#define DMFrontApp MSBDCCCore_DMFrontApp
#define DMGARefuses MSBDCCCore_DMGARefuses
#if DEBUG
#define DMHardwareKeyboardAttached MSBDCCCore_DMHardwareKeyboardAttached
#endif
#define DMHostFor MSBDCCCore_DMHostFor
#define DMIsExtMenuHost MSBDCCCore_DMIsExtMenuHost
#if DEBUG
#define DMKeyboardFocusController MSBDCCCore_DMKeyboardFocusController
#endif
#define DMLockUp MSBDCCCore_DMLockUp
#define DMMakeBlur MSBDCCCore_DMMakeBlur
#define DMMakeOverlay MSBDCCCore_DMMakeOverlay
#define DMMenuBarHeight MSBDCCCore_DMMenuBarHeight
#define DMMenuBarStockHeight MSBDCCCore_DMMenuBarStockHeight
#define DMMenuDividerColor MSBDCCCore_DMMenuDividerColor
#define DMMenuTextPt MSBDCCCore_DMMenuTextPt
#define DMMinimizeAllWindowsOn MSBDCCCore_DMMinimizeAllWindowsOn
#define DMOpenURL MSBDCCCore_DMOpenURL
#define DMPanelItemHeight MSBDCCCore_DMPanelItemHeight
#define DMPlainEngineLoaded MSBDCCCore_DMPlainEngineLoaded
#define DMProcessAge MSBDCoreProcessAge
#define DMProxyForBundle MSBDCCCore_DMProxyForBundle
#define DMRemoveOverlayNow MSBDCCCore_DMRemoveOverlayNow
#define DMRespringChecked MSBDCCCore_DMRespringChecked
#define DMRowsHostLocked MSBDCCCore_DMRowsHostLocked
#define DMSBManager MSBDCCCore_DMSBManager
#define DMSMEnginePicked MSBDCCCore_DMSMEnginePicked
#define DMSMSigOK MSBDCCCore_DMSMSigOK
#define DMSnapInvalidate MSBDCCCore_DMSnapInvalidate
#if DEBUG
#define DMSymbolize MSBDCCCore_DMSymbolize
#endif
#define DMSystemInterfaceStyle MSBDCCCore_DMSystemInterfaceStyle
#define DMTopStage MSBDCoreTopStage
#define DMUsableArea MSBDCCCore_DMUsableArea
#define DMWindowingEnabled MSBDCCCore_DMWindowingEnabled
#if DEBUG
#define gAllBarCopies (*MSBDCCCore_gAllBarCopies_ref())
#endif
#define gCCScale (*MSBDCCCore_gCCScale_ref())
#define gCCWindowSeen (*MSBDCCCore_gCCWindowSeen_ref())
#define gCopies (*MSBDCCCore_gCopies_ref())
#define gDMBarSize (*MSBDCCCore_gDMBarSize_ref())
#define gDMRowsHost (*MSBDCCCore_gDMRowsHost_ref())
#define gMinimizedOnlyApps (*MSBDCCCore_gMinimizedOnlyApps_ref())
#define gMinimizedOnlyLock (*MSBDCCCore_gMinimizedOnlyLock_ref())
#define gOverlay (*MSBDCCCore_gOverlay_ref())
#define gOverlayTitle (*MSBDCCCore_gOverlayTitle_ref())
#if DEBUG
#define gStartupBegan (*MSBDCCCore_gStartupBegan_ref())
#else
#define gStartupBegan ((CFTimeInterval)0.0)
#endif
#define gStockBar (*MSBDCCCore_gStockBar_ref())
#define gWiFiMenuOn (*MSBDCCCore_gWiFiMenuOn_ref())
#define kClockButtonKey (MSBDCCCore_kClockButtonKey())
#if DEBUG
#define kHoldKey (MSBDCCCore_kHoldKey())
#define kLogoKey (MSBDCCCore_kLogoKey())
#endif
#endif /* !MSBD_CC_MODULE_TU */
