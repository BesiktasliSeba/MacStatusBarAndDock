// MSBDSystemUtilities.h -- Internal module interface for M14 MSBDSystemUtilities.m (Wave 1 Batch A).
// Public cross-part entry points (MSBDActMonDockRemove, MSBDOwnAppsRunning, MSBDCCActivityMonitorSectionReady)
// are declared in ../common/CrossPartAPI.h.
#pragma once

#import "MSBDCoreInternal.h"
#include "../common/ActMonText.h"

@class DMNativeWindow;

#ifndef MSBD_CORE_MONOLITH_TU
#ifndef MSBD_DMAXBUTTON_DECLARED
#define MSBD_DMAXBUTTON_DECLARED 1
@interface DMAXButton : UIButton
@property (nonatomic, copy) NSString *(^axLabel)(void);
@property (nonatomic, copy) NSString *(^axValue)(void);
@end
#endif

#ifndef MSBD_DMROW_DECLARED
#define MSBD_DMROW_DECLARED 1
@interface DMRow : UIControl
@property (nonatomic, copy) NSString *hint;
@property (nonatomic, strong) UILabel *hintLabel;
@property (nonatomic, copy) dispatch_block_t handler;
@property (nonatomic, strong) UILabel *label;
@property (nonatomic, strong) UIView *highlightView;
@property (nonatomic, assign) BOOL hovering;
@property (nonatomic, assign) BOOL checked;
@property (nonatomic, strong) UIImageView *tickView;
@property (nonatomic, assign) BOOL getBadge;
- (instancetype)initWithTitle:(NSString *)title enabled:(BOOL)enabled handler:(dispatch_block_t)handler;
@end
#endif

#ifndef MSBD_DMWIFIHEADERROW_DECLARED
#define MSBD_DMWIFIHEADERROW_DECLARED 1
@interface DMWiFiHeaderRow : DMRow
- (instancetype)initWithTitle:(NSString *)title;
@end
#endif

#ifndef MSBD_DMFINDERWINDOW_DECLARED
#define MSBD_DMFINDERWINDOW_DECLARED 1
@interface DMFinderWindow : DMNativeWindow
@property (nonatomic, copy, readonly) NSString *path;
@end
#endif

#ifndef MSBD_DMACTIVITYMONITORWINDOW_DECLARED
#define MSBD_DMACTIVITYMONITORWINDOW_DECLARED 1
@interface DMActivityMonitorWindow : DMNativeWindow <UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate>
- (void)dm_focusSearch;
#if DEBUG
- (void)dm_raceTest:(NSInteger)k;
#endif
@end
#endif
#endif

// ---- M14 Module Entry Points (called by StatusBar.x / MSBDCoreInit.x and sibling modules) ----
MSBD_INTERNAL void MSBDActivityMonitorOpen(void);
MSBD_INTERNAL void MSBDActivityMonitorOpenOnDisplay(NSString *displayKey);

MSBD_INTERNAL void MSBDAppLibraryGalleryInit(void);
MSBD_INTERNAL void MSBDAppLibraryApplyPref(BOOL on);
MSBD_INTERNAL BOOL MSBDAppLibraryIsOurs(id icon);
MSBD_INTERNAL id MSBDAppLibraryIvarObj(id obj, const char *name);

MSBD_INTERNAL void MSBDActMonCmdTabInstall(void);
MSBD_INTERNAL BOOL MSBDActMonCmdTabPicked(id controller, id item);
MSBD_INTERNAL void MSBDActMonCmdTabTick(void);
MSBD_INTERNAL void MSBDActMonCmdTabAppsForward(void);

MSBD_INTERNAL void MSBDMemoryMonitorLoadPrefs(void);
MSBD_INTERNAL CGFloat MSBDMemoryMonitorLayoutIcon(UIView *fg, CGFloat left, CGFloat midY, UIFont *barFont, CGFloat k);
MSBD_INTERNAL void MSBDMemoryMonitorNoteAppExit(SBApplication *app, NSString *bid, unsigned domain, unsigned long long code, BOOL wasVoluntaryQuit);
MSBD_INTERNAL void MSBDMemoryRelaunchTick(void);
MSBD_INTERNAL BOOL MSBDMemoryHoldOpen(NSString *bid, dispatch_block_t open);   // (an open while the app's quit still ends: kept until that is over)
MSBD_INTERNAL BOOL MSBDMemoryOpenIsHeld(NSString *bid);
MSBD_INTERNAL BOOL MSBDMemoryLaunchWaits(NSString *bid);
MSBD_INTERNAL BOOL MSBDMemoryHoldLaunch(NSString *bid, dispatch_block_t open);
MSBD_INTERNAL void MSBDMemoryForgetHeldOpen(NSString *bid);
MSBD_INTERNAL dispatch_block_t MSBDMemoryQuitCalledOff(NSString *bid);
MSBD_INTERNAL const void *MSBDMemoryMenuTextKey(void);
MSBD_INTERNAL const void *MSBDMemoryMenuIconKey(void);     // (its item in a bar and its button there, for the bar's lists of its own things)
MSBD_INTERNAL const void *MSBDMemoryMenuButtonKey(void);
MSBD_INTERNAL UILabel *MSBDMemoryMenuTextLabelOf(UIView *fg);

MSBD_INTERNAL void MSBDSpotlightBridgeInit(void);
MSBD_INTERNAL void MSBDSpotlightPublishOff(void);
MSBD_INTERNAL void MSBDSpotlightReadPrefs(void);
MSBD_INTERNAL void MSBDSpotlightNoteAppExit(NSString *bid, id context, unsigned domain, unsigned long long code);   // (every app's end, main thread)
MSBD_INTERNAL void MSBDSpotlightFilesInit(void);

#if DEBUG
MSBD_INTERNAL void MSBDActMonDebugTrigger(NSString *cmd);
MSBD_INTERNAL void MSBDActMonProbe(void);
MSBD_INTERNAL void MSBDAppLibraryGalleryDump(void);
MSBD_INTERNAL void MSBDSpotlightDebugWrite(NSString *why);
MSBD_INTERNAL void MSBDSpotlightDebugPicked(uint64_t st);
MSBD_INTERNAL NSArray<NSDictionary *> *MSBDSpotlightDebugItems(void);
MSBD_INTERNAL uint64_t MSBDSpotlightDebugGen(void);
MSBD_INTERNAL CFTimeInterval MSBDSpotlightDebugWrittenAt(void);
#endif

// ---- Core / Sibling Bridge Getters Consumed by MSBDSystemUtilities.m (hidden cross-TU) ----
MSBD_INTERNAL void MSBDCoreLog(NSString *line);
MSBD_INTERNAL BOOL MSBDCoreTestFlag(const char *path);
MSBD_INTERNAL BOOL MSBDCoreIsScreenOff(void);
MSBD_INTERNAL void MSBDCoreGateTimer(NSTimer *t);
MSBD_INTERNAL BOOL MSBDCoreStockBarSwitch(void);
MSBD_INTERNAL BOOL MSBDCoreLockUp(id mgr);
MSBD_INTERNAL void MSBDCoreLockScreen(void);

MSBD_INTERNAL NSArray<UIView *> *MSBDCoreBarCopies(void);
MSBD_INTERNAL UIColor *MSBDCoreStatusTextColor(void);
MSBD_INTERNAL CGFloat MSBDCoreBarCopyHeight(UIView *fg);
MSBD_INTERNAL BOOL MSBDCoreBarRTL(UIView *v);
MSBD_INTERNAL CGRect MSBDCoreBarRect(UIView *fg, BOOL rtl, CGRect r);
MSBD_INTERNAL BOOL MSBDCoreButtonPointerEffects(void);
MSBD_INTERNAL int MSBDCoreMenuSize(void);
MSBD_INTERNAL CGFloat MSBDCoreMenuTextPt(void);
MSBD_INTERNAL BOOL MSBDCoreRowsHostLocked(void);
MSBD_INTERNAL BOOL MSBDCoreTitleTapWithMenuOpen(UIButton *btn);
MSBD_INTERNAL dispatch_block_t MSBDCoreCloseThen(dispatch_block_t action);
MSBD_INTERNAL void MSBDCoreCloseOverlay(void);
MSBD_INTERNAL UIView *MSBDCoreOverlayView(void);
MSBD_INTERNAL void MSBDCorePresentMenu(UIButton *btn, const void *labelKey, const void *pillKey, NSArray *items);
MSBD_INTERNAL UIWindow *MSBDCoreMenuWindow(void);
MSBD_INTERNAL void MSBDCoreCreateMenuWindow(void);
MSBD_INTERNAL UIView *MSBDCoreMenuHost(void);
MSBD_INTERNAL void MSBDCoreShowConfirm(UIView *host, NSString *title, NSString *message, NSString *confirmTitle, BOOL destructive, dispatch_block_t confirm);
MSBD_INTERNAL void MSBDCoreShowForceQuitList(UIView *host);

MSBD_INTERNAL NSArray<UIWindow *> *MSBDCoreAllWindows(void);
MSBD_INTERNAL SBApplication *MSBDCoreActiveApp(void);
MSBD_INTERNAL SBApplication *MSBDCoreForceQuitTargetApp(void);
MSBD_INTERNAL NSArray *MSBDCoreUserRunningApps(void);
MSBD_INTERNAL NSSet<NSString *> *MSBDCoreLiveRunningBundleIDs(void);
MSBD_INTERNAL BOOL MSBDCoreWasAppOpenedByUser(NSString *bundleID);
MSBD_INTERNAL int MSBDCoreAppPid(NSString *bundleID);
MSBD_INTERNAL int MSBDWin_DMAppEndingPid(NSString *bundleID);   // (these seven: MSBDForceQuit.x)
MSBD_INTERNAL void MSBDWin_DMQuitOpenedAgain(NSString *bundleID);
MSBD_INTERNAL void MSBDWin_DMWindowActionLeft(NSString *name);
MSBD_INTERNAL BOOL MSBDWin_DMQuitReopenedSince(NSString *bundleID, CFTimeInterval asked);
MSBD_INTERNAL BOOL MSBDWin_DMAppIsEnding(NSString *bundleID);
MSBD_INTERNAL void MSBDWin_DMAppEndOver(NSString *bundleID, int pid);
MSBD_INTERNAL BOOL MSBDWin_DMAppQuitRecently(NSString *b);
MSBD_INTERNAL BOOL MSBDStage_DMSMTVEmptyAwaited(NSString *bundleID);   // (MSBDStageDesktops.x)
MSBD_INTERNAL void MSBDWin_DMPrewarmQuitClear(NSString *bundleID);
MSBD_INTERNAL int MSBDCorePidForApp(SBApplication *app);
MSBD_INTERNAL void MSBDCoreForceQuitBundle(NSString *bundleID);
MSBD_INTERNAL void MSBDCoreQuitPurgeFromCmdTab(NSString *bundleID);
MSBD_INTERNAL id MSBDCoreCmdTabSelectedItem(id vc);
MSBD_INTERNAL BOOL MSBDCoreFullScreenAppInFront(void);
MSBD_INTERNAL void MSBDCoreMinimize(void);
MSBD_INTERNAL NSUInteger MSBDCoreMinimizeAllWindowsOn(UIScreen *screen);
MSBD_INTERNAL BOOL MSBDCoreSurfaceWindowForApp(NSString *bundleID);
MSBD_INTERNAL BOOL MSBDCoreSpotlightShown(void);
MSBD_INTERNAL BOOL MSBDCoreSwitcherVisible(void);
MSBD_INTERNAL CFTimeInterval MSBDCoreSwitcherEventAt(void);
MSBD_INTERNAL BOOL MSBDCoreLibraryVisible(void);
MSBD_INTERNAL NSString *MSBDCoreLibraryShowCall(BOOL up);

MSBD_INTERNAL int MSBDCoreActiveEngine(void);
MSBD_INTERNAL NSArray<UIView *> *MSBDCoreAerialStagesAll(void);
MSBD_INTERNAL NSString *MSBDCoreStageBundle(UIView *stage);
MSBD_INTERNAL BOOL MSBDCoreStageMinimized(UIView *stage);
MSBD_INTERNAL BOOL MSBDCoreStageIsClosing(UIView *stage);
MSBD_INTERNAL BOOL MSBDCoreStageIsHidden(UIView *stage);
MSBD_INTERNAL NSArray<UIWindow *> *MSBDCoreZetsuAllWindows(void);
MSBD_INTERNAL NSString *MSBDCoreZetsuWindowBundle(UIWindow *w);
MSBD_INTERNAL BOOL MSBDCoreSMEngine(void);
MSBD_INTERNAL BOOL MSBDCoreSMWorkspaceBusy(void);
MSBD_INTERNAL NSArray<NSString *> *MSBDCoreSMWindowKeys(void);
MSBD_INTERNAL NSSet<NSString *> *MSBDCoreSMMinimizedSet(void);
MSBD_INTERNAL void MSBDCoreSMBringToFront(NSString *key);
MSBD_INTERNAL NSString *MSBDCoreSMKeyBundle(NSString *key);
MSBD_INTERNAL BOOL MSBDCoreSMKeyIsApp(NSString *key);

MSBD_INTERNAL BOOL MSBDCoreIsFinderOn(void);
MSBD_INTERNAL NSArray<DMNativeWindow *> *MSBDCoreNativeWindows(void);
MSBD_INTERNAL DMNativeWindow *MSBDCoreNativeActiveWindow(void);
MSBD_INTERNAL DMNativeWindow *MSBDCoreNativeActiveApp(void);
MSBD_INTERNAL void MSBDCoreNativeStepBack(NSString *why);
MSBD_INTERNAL BOOL MSBDCoreNativeWindowKeys(DMNativeWindow *w, UIKey *key);
MSBD_INTERNAL NSSet<NSString *> *MSBDCoreFinderHiddenApps(void);
MSBD_INTERNAL NSString *MSBDCoreFinderOnMyIPad(void);
MSBD_INTERNAL void MSBDCoreFinderOpen(NSString *path, BOOL newWindow);
MSBD_INTERNAL NSString *MSBDCoreFinderNorm(NSString *p);
MSBD_INTERNAL NSArray<NSDictionary *> *MSBDCoreFinderAppFoldersScan(void);

MSBD_INTERNAL NSString *MSBDCoreMSWBareTypes(const char *enc);
MSBD_INTERNAL BOOL MSBDCoreMSWHasMethod(Class c, NSString *sel, NSString *types);
MSBD_INTERNAL NSString *MSBDCoreMSWAppName(NSString *bundle);
MSBD_INTERNAL BOOL MSBDCoreMSWForMain(void);
MSBD_INTERNAL BOOL MSBDCoreMSWMulti(void);
MSBD_INTERNAL NSArray<NSNumber *> *MSBDCoreMSWDesks(void);
MSBD_INTERNAL NSUInteger MSBDCoreMSWCur(void);
MSBD_INTERNAL NSInteger MSBDCoreMSWCurId(void);
MSBD_INTERNAL NSString *MSBDCoreMSWDeskName(NSUInteger i);
MSBD_INTERNAL void MSBDCoreMSWSwitchTo(NSUInteger to, NSString *why, void (^done)(void));
MSBD_INTERNAL NSArray<DMNativeWindow *> *MSBDCoreMSWAwayNatives(void);
MSBD_INTERNAL NSNumber *MSBDCoreMSWNativeDeskOf(DMNativeWindow *w);
MSBD_INTERNAL NSDictionary<NSString *, NSNumber *> *MSBDCoreMSWWinDesk(void);
MSBD_INTERNAL NSUInteger MSBDCoreMSWElsewhereIndex(NSString *b);
MSBD_INTERNAL NSArray<NSArray *> *MSBDCoreMSWSMDeskWindows(NSInteger did);
MSBD_INTERNAL NSNumber *MSBDCoreMSWSMRecordOf(NSString *k);
