// MSBDMenuBar.h -- Menu Bar module interface to MacStatusBarCore (Wave 2 M04: MSBDMenuBar.x).
// Wave 2 M04 mechanical move from StatusBar.x and AppMenus.h / MenuStrip.h / EditMenuRoom.h / BarReveal.h.
#pragma once
#import "MSBDCoreInternal.h"
#import "MSBDDebugTriggers.h"
#include "../common/CrossPartAPI.h"
#include "../common/BarAutoHide.h"
#include "../common/MenuArrow.h"
#include "../common/BarReveal.h"
#include "../common/MenuStrip.h"
#include "../common/EditMenuRoom.h"
#include "BarUnlock.h"
#include "OverlayClose.h"
#include "TouchReplay.h"

#ifdef MSBD_CORE_MONOLITH_TU
#ifndef MA_VOL_DOMAIN
#define MA_VOL_DOMAIN CFSTR("com.besiktasliseba.mixaudio.volumes")
#endif
#ifndef MSBD_DMAXBUTTON_DECLARED
#define MSBD_DMAXBUTTON_DECLARED 1
@interface DMAXButton : UIButton
@property (nonatomic, copy) NSString *(^axLabel)(void);
@property (nonatomic, copy) NSString *(^axValue)(void);
@end
@interface DMSliderRow : UIView
@property (nonatomic, copy) NSString *bundleID;
@property (nonatomic, strong) UILabel *nameLabel;
@property (nonatomic, strong) UISlider *slider;
@property (nonatomic, strong) UIButton *muteButton;
@property (nonatomic, assign) CGFloat preMuteValue;
@property (nonatomic, copy) void (^onChange)(float value, BOOL commit);
@property (nonatomic, assign) BOOL sourceMuted;
@property (nonatomic, copy) void (^onMakeSource)(void);
@property (nonatomic, copy) NSString *blockedHint;
@property (nonatomic, copy) NSString *baseTitle;
- (instancetype)initWithBundleID:(NSString *)bundleID title:(NSString *)title volume:(float)volume;
@end
static const CGFloat kLightCell = 20.0;
static const CGFloat kMenuWindowLevel = 1040.0;
static const CGFloat kPanelPad = 6.0;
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
- (void)refresh;
- (void)fire:(id)sender forEvent:(UIEvent *)event;
@end
#endif
#endif /* MSBD_CORE_MONOLITH_TU */

@class DMCCRecorder, SBControlCenterController;
#ifndef MSBD_MENU_BAR_TU
extern char **environ;
static const CGFloat kDividerH = 1.0;
typedef NS_ENUM(int, DMBackgroundMode) { DMBackgroundAuto = 0, DMBackgroundOn = 1, DMBackgroundOff = 2 };
extern void BKSTerminateApplicationForReasonAndReportWithDescription(NSString *bundleID, int reasonID, bool report, NSString *description);
extern void BKSHIDEventSetDigitizerInfo(void *digitizerEvent, uint32_t contextID, uint8_t systemGestureIsPossible, uint8_t isSystemGestureStateChangeEvent, CFStringRef displayUUID, CFTimeInterval initialTouchTimestamp, float maxForce);
extern id BKSHIDEventGetDigitizerAttributes(void *digitizerEvent);
#ifndef MSBD_DMROWSHOST_DECLARED
#define MSBD_DMROWSHOST_DECLARED 1
enum { kDMRowsHostMenu = 0, kDMRowsHostCC = 1, kDMRowsHostCCLocked = 2 };
#endif
@interface DMCCRecorder : NSObject
@property (nonatomic, strong) CADisplayLink *link;
@property (nonatomic) CFTimeInterval start, until;
@property (nonatomic, strong) NSMutableDictionary *last;
@end
#define kDMTerminalToken @"@terminal"
#define kDMGoAppsSeed (@[@"com.apple.mobilecal", kDMTerminalToken, @"com.apple.Maps", @"com.minh-ton.Reynard"])
@interface SBControlCenterController : NSObject
- (UIGestureRecognizer *)statusBarPullGestureRecognizer;
@end
#if DEBUG
void DMClockTree(void);
#endif
#endif /* !MSBD_MENU_BAR_TU */

MSBD_INTERNAL void MSBDMenuBarMainHooksInit(void);
MSBD_INTERNAL void MSBDMenuBar_SBClockBackInit(void);
MSBD_INTERNAL void MSBDMenuBar_SBAttach17Init(void);
MSBD_INTERNAL void MSBDMenuBarContextMenusInit(BOOL stockBar);
MSBD_INTERNAL void MSBDMenu_DMAMApplyPref(BOOL on);
MSBD_INTERNAL void MSBDMenu_DMPill16ApplyPref(BOOL on);
MSBD_INTERNAL void MSBDMenu_DMPill16Publish(void);
MSBD_INTERNAL void MSBDMenu_DMDockNotePositionResetForBarSync(void);
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMAMAsk(NSString *bundle, BOOL force);
#endif
#if DEBUG
MSBD_INTERNAL NSArray *MSBDMenu_DMAMRows(NSString *bundle, NSString *menu);
#endif
MSBD_INTERNAL BOOL MSBDMenu_DMAXActivateControl(UIControl *c);
MSBD_INTERNAL void MSBDMenu_DMAXMenuPanel(UIView *panel, NSString *title);
MSBD_INTERNAL BOOL MSBDMenu_DMAXRunning(void);
MSBD_INTERNAL void MSBDMenu_DMAXScreenChanged(id element);
MSBD_INTERNAL UIViewController *MSBDMenu_DMAnyContextMenuVC(UIWindow **inWindow);
MSBD_INTERNAL BOOL MSBDMenu_DMAppInstalled(NSString *bundleID);
MSBD_INTERNAL void MSBDMenu_DMAttachMenuHover(UIControl *overlay, UIView *fg, UIView *host, UIButton *currentButton);
MSBD_INTERNAL BOOL MSBDMenu_DMAutoHideActive(void);
MSBD_INTERNAL void MSBDMenu_DMAutoHideAfterRetile(void);
MSBD_INTERNAL void MSBDMenu_DMAutoHideBeforeRetile(void);
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMAutoHideDebugInfo(void);
#endif
MSBD_INTERNAL BOOL MSBDMenu_DMAutoHideHandlePointerPull(void);
MSBD_INTERNAL void MSBDMenu_DMAutoHideIPadHover(CGPoint n, BOOL inside);
MSBD_INTERNAL BOOL MSBDMenu_DMAutoHideLayout(void);
MSBD_INTERNAL void MSBDMenu_DMAutoHideNoteFrame(UIView *stage);
MSBD_INTERNAL BOOL MSBDMenu_DMAutoHidePref(void);
MSBD_INTERNAL void MSBDMenu_DMAutoHideRefreshTimerIfStarted(void);
MSBD_INTERNAL CGFloat MSBDMenu_DMAutoHideShiftOf(UIView *stage);
MSBD_INTERNAL void MSBDMenu_DMAutoHideStart(void);
MSBD_INTERNAL void MSBDMenu_DMAutoHideTVPointerOnIPad(void);
MSBD_INTERNAL void MSBDMenu_DMAutoHideTVSystemHover(UIHoverGestureRecognizer *g, BOOL inside);
MSBD_INTERNAL CGFloat MSBDMenu_DMAutoHideTitleShiftOf(UIView *stage);
MSBD_INTERNAL CGFloat MSBDMenu_DMBarCopyHeight(UIView *fg);
MSBD_INTERNAL void MSBDMenu_DMBarForegroundInit(void);
MSBD_INTERNAL CGFloat MSBDMenu_DMBarItemScale(UIView *fg);
MSBD_INTERNAL void MSBDMenu_DMBarRevealInit(void);
MSBD_INTERNAL BOOL MSBDMenu_DMBarRevealPointerPull(void);
MSBD_INTERNAL id MSBDMenu_DMBarSizeAerialWindowSettings(id scene, id settings);
#if DEBUG
MSBD_INTERNAL double MSBDMenu_DMBarSizeBatteryScale(id battery);
#endif
MSBD_INTERNAL void MSBDMenu_DMBarSizeInit(void);
#if DEBUG
MSBD_INTERNAL id MSBDMenu_DMBarSizeObjectOf(id o, const char *name);
#endif
MSBD_INTERNAL UIColor *MSBDMenu_DMBarWindowTextOn(UIScreen *scr, UIView **stripOut);
#if MSBD_BATT_CHARGE
MSBD_INTERNAL void MSBDMenu_DMBattHoldHookInit(void);
#endif
MSBD_INTERNAL void MSBDMenu_DMCCRegionInit(void);
MSBD_INTERNAL BOOL MSBDMenu_DMCloseMenusForSwitcher(NSString *which);
MSBD_INTERNAL void MSBDMenu_DMCloseOverlay(void);
MSBD_INTERNAL void MSBDMenu_DMCloseOverlaysForScreenOff(void);
MSBD_INTERNAL dispatch_block_t MSBDMenu_DMCloseThen(dispatch_block_t action);
MSBD_INTERNAL CGRect MSBDMenu_DMConvertToHost(UIView *view, CGRect rect, UIView *host);
MSBD_INTERNAL void MSBDMenu_DMCoverSheetLeavingInit(void);
MSBD_INTERNAL void MSBDMenu_DMCoverSheetPullInit(void);
MSBD_INTERNAL void MSBDMenu_DMCreateMenuWindow(void);
#if DEBUG
MSBD_INTERNAL UIView *MSBDMenu_DMDateStringView(UIView *container);
#endif
MSBD_INTERNAL UIButton *MSBDMenu_DMDialogButton(NSString *title, BOOL bold, UIColor *color, CGRect frame, dispatch_block_t action);
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMDumpViewTree(UIView *v, int depth);
#endif
MSBD_INTERNAL void MSBDMenu_DMEditMenuRoomInit(void);
MSBD_INTERNAL CGFloat MSBDMenu_DMEffectiveAlpha(UIView *v);
MSBD_INTERNAL void MSBDMenu_DMEnsureLogo(int attempt);
MSBD_INTERNAL UIWindow *MSBDMenu_DMExtMenuWindowFor(UIView *fg);
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMFindByClass(UIView *v, NSString *keyword, int depth, UIWindow *w);
#endif
#if DEBUG
MSBD_INTERNAL UIView *MSBDMenu_DMFindForegroundView(UIView *v);
#endif
#if DEBUG
MSBD_INTERNAL UIView *MSBDMenu_DMFindIconView(UIView *v, NSString *bundleID);
#endif
MSBD_INTERNAL id MSBDMenu_DMFindJailbreakFolderIcon(NSString **nameOut);
MSBD_INTERNAL UIView *MSBDMenu_DMFirstStringView(UIView *container);
MSBD_INTERNAL BOOL MSBDMenu_DMFocusLock18OK(void);
MSBD_INTERNAL void MSBDMenu_DMForceLeftToRight(UIView *v, int depth);
MSBD_INTERNAL BOOL MSBDMenu_DMHasHomeIcon(NSString *bundleID);
MSBD_INTERNAL UIView *MSBDMenu_DMHostFor(UIView *fg);
MSBD_INTERNAL CGRect MSBDMenu_DMImageInkRect(UIImage *img);
MSBD_INTERNAL void MSBDMenu_DMInstallOverlayEsc(void);
MSBD_INTERNAL BOOL MSBDMenu_DMIsMenuWindowHost(UIView *host);
MSBD_INTERNAL long MSBDMenu_DMLandscapeSide(void);
MSBD_INTERNAL void MSBDMenu_DMLaunchIntoTile(NSString *bundleID, CGRect frame);
MSBD_INTERNAL UIView *MSBDMenu_DMLeadingContainer(UIView *fg);
MSBD_INTERNAL UIView *MSBDMenu_DMMakeBarMenuPanel(NSArray *items, UIView *host, CGRect anchor);
MSBD_INTERNAL UIVisualEffectView *MSBDMenu_DMMakeBlur(CGFloat radius);
MSBD_INTERNAL UIView *MSBDMenu_DMMakeFitPanel(NSArray *items, CGFloat room);
MSBD_INTERNAL UIControl *MSBDMenu_DMMakeOverlay(UIView *host, CGFloat dimAlpha);
MSBD_INTERNAL UIControl *MSBDMenu_DMMakeOverlayFor(UIView *host, CGFloat dimAlpha, BOOL menu);
MSBD_INTERNAL UIView *MSBDMenu_DMMakePanelLike(NSArray *items, UIView *old);
MSBD_INTERNAL CGFloat MSBDMenu_DMMenuBarHeight(void);
MSBD_INTERNAL CGFloat MSBDMenu_DMMenuBarHeightHere(void);
MSBD_INTERNAL CGFloat MSBDMenu_DMMenuBarKnownHeight(void);
MSBD_INTERNAL CGFloat MSBDMenu_DMMenuBarStockHeight(void);
MSBD_INTERNAL UIColor *MSBDMenu_DMMenuDividerColor(void);
MSBD_INTERNAL UIView *MSBDMenu_DMMenuHost(void);
MSBD_INTERNAL CGFloat MSBDMenu_DMMenuHostWidth(UIView *host);
MSBD_INTERNAL void MSBDMenu_DMMenuKeyboardOrder(void);
MSBD_INTERNAL CGFloat MSBDMenu_DMMenuRowH(void);
MSBD_INTERNAL CGFloat MSBDMenu_DMMenuScreenHeight(void);
MSBD_INTERNAL CGFloat MSBDMenu_DMMenuSepH(void);
MSBD_INTERNAL int MSBDMenu_DMMenuSize(void);
MSBD_INTERNAL CGFloat MSBDMenu_DMMenuTextPt(void);
MSBD_INTERNAL BOOL MSBDMenu_DMMenusOfOursShown(void);
MSBD_INTERNAL void MSBDMenu_DMMinimizeActiveApp(void);
MSBD_INTERNAL void MSBDMenu_DMNativeMenuBarChanged(void);
MSBD_INTERNAL NSUInteger MSBDMenu_DMNativeVisibleWindowCount(void);
MSBD_INTERNAL void MSBDMenu_DMOpenApp(NSString *bundleID);
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMOpenAppMenu(UIButton *btn);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMOpenAppOwnMenu(UIButton *btn);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMOpenEditMenu(UIButton *btn);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMOpenGoMenu(UIButton *btn);
#endif
MSBD_INTERNAL void MSBDMenu_DMOpenHomeFolder(id icon, NSString *what);
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMOpenJailbreakFolder(void);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMOpenMenu(UIButton *btn);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMOpenMenuForButton(UIButton *b);
#endif
MSBD_INTERNAL void MSBDMenu_DMOpenNativeWindowMenu(UIButton *btn);
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMOpenSSHMenu(UIButton *btn);
#endif
MSBD_INTERNAL void MSBDMenu_DMOpenStatusBarSettings(uint32_t target);
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMOpenVPNMenu(UIButton *btn);
#endif
MSBD_INTERNAL BOOL MSBDMenu_DMOverlayEscape(UIWindow *inWindow);
MSBD_INTERNAL CGFloat MSBDMenu_DMPanelItemHeight(id it);
MSBD_INTERNAL UIColor *MSBDMenu_DMParseHexColor(NSString *text);
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMPointHunt(UIView *v, UIWindow *w, CGPoint pt, NSString *chain);
#endif
MSBD_INTERNAL void MSBDMenu_DMPresentMenu(UIButton *btn, const void *labelKey, const void *pillKey, NSArray *items);
MSBD_INTERNAL id MSBDMenu_DMProxyForBundle(NSString *bundleID);
MSBD_INTERNAL long MSBDMenu_DMRealInterfaceOrientation(void);
MSBD_INTERNAL void MSBDMenu_DMRefitTopDone(int part);
MSBD_INTERNAL BOOL MSBDMenu_DMRefitTopWanted(int part);
MSBD_INTERNAL void MSBDMenu_DMRefreshVPNState(void);
MSBD_INTERNAL void MSBDMenu_DMReleaseStatusBarCopy(UIView *fg);
MSBD_INTERNAL void MSBDMenu_DMRemoveOverlayNow(void);
MSBD_INTERNAL void MSBDMenu_DMRinger18Init(void);
MSBD_INTERNAL BOOL MSBDMenu_DMRowsHostLocked(void);
MSBD_INTERNAL Class MSBDMenu_DMSBClass(const char *uikitName);
MSBD_INTERNAL void MSBDMenu_DMSBDiagFlush(void);
MSBD_INTERNAL BOOL MSBDMenu_DMSBIs(NSString *name, const char *uikitName);
MSBD_INTERNAL BOOL MSBDMenu_DMSBIsBarWindowName(NSString *name);
MSBD_INTERNAL NSString *MSBDMenu_DMSBName(const char *uikitName);
MSBD_INTERNAL const char *MSBDMenu_DMSBNameC(const char *uikitName);
MSBD_INTERNAL BOOL MSBDMenu_DMSBUseSTUI(void);
MSBD_INTERNAL BOOL MSBDMenu_DMSSHOn(void);
MSBD_INTERNAL void MSBDMenu_DMShowConfirm(UIView *host, NSString *title, NSString *message, NSString *confirmTitle, BOOL destructive, dispatch_block_t confirm);
MSBD_INTERNAL id MSBDMenu_DMSpringBoardFocusLock(UIWindow *w, NSString *why);
MSBD_INTERNAL void MSBDMenu_DMStartClockBalanceIfNeeded(void);
MSBD_INTERNAL void MSBDMenu_DMStartStartupWatcher(void);
MSBD_INTERNAL void MSBDMenu_DMStockVPNInit(void);
MSBD_INTERNAL BOOL MSBDMenu_DMStockVPNRecheck(UIView *fg);
MSBD_INTERNAL void MSBDMenu_DMStockWiFiInit(void);
MSBD_INTERNAL void MSBDMenu_DMSwitcherEnvCloseMenus(long long mode);
MSBD_INTERNAL UIUserInterfaceStyle MSBDMenu_DMSystemInterfaceStyle(void);
MSBD_INTERNAL CGFloat MSBDMenu_DMTVBarHeight(void);
MSBD_INTERNAL int MSBDMenu_DMTVBarSizeNow(void);
MSBD_INTERNAL NSString *MSBDMenu_DMTimeString(void);
#if DEBUG
MSBD_INTERNAL CGRect MSBDMenu_DMTitleRectOnScreen(UIView *view, CGRect rect);
#endif
MSBD_INTERNAL BOOL MSBDMenu_DMTitleTapWithMenuOpen(UIButton *btn);
MSBD_INTERNAL void MSBDMenu_DMTopEdgeTitleBarInit(void);
MSBD_INTERNAL BOOL MSBDMenu_DMTopEdgeTitleBarTouch(UITouch *t);
MSBD_INTERNAL CGFloat MSBDMenu_DMTopLimit(void);
MSBD_INTERNAL void MSBDMenu_DMTouchFixInit(void);
MSBD_INTERNAL UIView *MSBDMenu_DMTrailingContainer(UIView *fg);
#if DEBUG
MSBD_INTERNAL NSArray<UIView *> *MSBDMenu_DMVisibleCopies(void);
#endif
MSBD_INTERNAL BOOL MSBDMenu_DMWaitForContextMenu(NSString *key, dispatch_block_t again);
MSBD_INTERNAL BOOL MSBDMenu_DMWaitForOwnMenus(NSString *key, dispatch_block_t again);
MSBD_INTERNAL void MSBDMenu_DMWatchBarOverHidingApp(void);
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMWatchFrameGaps(double seconds);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMWhiteHuntAll(NSString *tag);
#endif
MSBD_INTERNAL BOOL MSBDMenu_DMWindowedLaunch(NSString *bundleID);
MSBD_INTERNAL BOOL MSBDMenu_DMWindowedLaunchEligible(NSString *bundleID);
#if DEBUG
MSBD_INTERNAL NSMutableDictionary<NSString *, NSDictionary *> * __strong (*MSBDMenu_gAMSnap_ref(void));
#endif
MSBD_INTERNAL NSHashTable * __strong (*MSBDMenu_gAllBarCopies_ref(void));
#if DEBUG
MSBD_INTERNAL CADisplayLink * __strong (*MSBDMenu_gBalanceLink_ref(void));
#endif
MSBD_INTERNAL UIColor * __strong (*MSBDMenu_gBgColor_ref(void));
MSBD_INTERNAL BOOL (*MSBDMenu_gBgColorLight_ref(void));
MSBD_INTERNAL int (*MSBDMenu_gBgMode_ref(void));
MSBD_INTERNAL CGFloat (*MSBDMenu_gBgOpacity_ref(void));
MSBD_INTERNAL double (*MSBDMenu_gBgRGB_ref(void))[3];
MSBD_INTERNAL BOOL (*MSBDMenu_gBgTextDark_ref(void));
#if DEBUG
MSBD_INTERNAL DMCCRecorder * __strong (*MSBDMenu_gCCRecorder_ref(void));
#endif
MSBD_INTERNAL NSHashTable * __strong (*MSBDMenu_gCopies_ref(void));
#if DEBUG
MSBD_INTERNAL NSMutableDictionary<NSString *, dispatch_block_t> * __strong (*MSBDMenu_gCtxWaiting_ref(void));
#endif
MSBD_INTERNAL int (*MSBDMenu_gDMBarSize_ref(void));
MSBD_INTERNAL BOOL (*MSBDMenu_gDMHoldOwnAlpha_ref(void));
MSBD_INTERNAL CGFloat (*MSBDMenu_gDMMenuBarH_ref(void));
MSBD_INTERNAL __weak UIScreen * (*MSBDMenu_gDMMenuScreen_ref(void));
MSBD_INTERNAL _Atomic int (*MSBDMenu_gDMMenuScrollTurn_ref(void));
MSBD_INTERNAL int (*MSBDMenu_gDMMenuSize_ref(void));
MSBD_INTERNAL int (*MSBDMenu_gDMRowsHost_ref(void));
#if DEBUG
MSBD_INTERNAL int (*MSBDMenu_gDebugStyle_ref(void));
#endif
MSBD_INTERNAL __weak UIWindow * (*MSBDMenu_gKbLowered_ref(void));
MSBD_INTERNAL long (*MSBDMenu_gLastConfidentLandscapeOrientation_ref(void));
MSBD_INTERNAL NSString * __strong (*MSBDMenu_gLastFront_ref(void));
MSBD_INTERNAL long (*MSBDMenu_gLastSecond_ref(void));
MSBD_INTERNAL CGSize (*MSBDMenu_gMenuBuiltForScreen_ref(void));
#if DEBUG
MSBD_INTERNAL int (*MSBDMenu_gMenuCheckFail_ref(void));
#endif
#if DEBUG
MSBD_INTERNAL int (*MSBDMenu_gMenuCheckPass_ref(void));
#endif
#if DEBUG
MSBD_INTERNAL NSString * __strong (*MSBDMenu_gMenuKeysApp_ref(void));
#endif
#if DEBUG
MSBD_INTERNAL BOOL (*MSBDMenu_gMenuKeysInApp_ref(void));
#endif
#if DEBUG
MSBD_INTERNAL NSTimer * __strong (*MSBDMenu_gMenuKeysRenew_ref(void));
#endif
MSBD_INTERNAL UIView * __strong (*MSBDMenu_gMenuRotator_ref(void));
MSBD_INTERNAL long (*MSBDMenu_gMenuRotatorBuiltForOrientation_ref(void));
MSBD_INTERNAL UIWindow * __strong (*MSBDMenu_gMenuWindow_ref(void));
MSBD_INTERNAL UIView * __strong (*MSBDMenu_gOverlay_ref(void));
MSBD_INTERNAL BOOL (*MSBDMenu_gOverlayOpenedOverCover_ref(void));
MSBD_INTERNAL BOOL (*MSBDMenu_gOverlayOpenedOverSpotlight_ref(void));
MSBD_INTERNAL __weak UIButton * (*MSBDMenu_gOverlayTitle_ref(void));
#if DEBUG
MSBD_INTERNAL CGPoint (*MSBDMenu_gSBFakePointer_ref(void));
#endif
MSBD_INTERNAL unsigned (*MSBDMenu_gSBItemHooks_ref(void));
MSBD_INTERNAL int (*MSBDMenu_gSMRetopPending_ref(void));
MSBD_INTERNAL NSMutableDictionary<NSString *, NSNumber *> * __strong (*MSBDMenu_gSMRetopTries_ref(void));
#if DEBUG
MSBD_INTERNAL CFTimeInterval (*MSBDMenu_gStartupBegan_ref(void));
#endif
#if DEBUG
MSBD_INTERNAL CADisplayLink * __strong (*MSBDMenu_gStartupLink_ref(void));
#endif
MSBD_INTERNAL NSMutableDictionary<NSString *, NSNumber *> * __strong (*MSBDMenu_gWindowLaunchUntil_ref(void));
#if DEBUG
MSBD_INTERNAL const void * (*MSBDMenu_kAMShownKey_ref(void));
#endif
#if DEBUG
MSBD_INTERNAL const void * (*MSBDMenu_kHoldGaveUpKey_ref(void));
#endif
MSBD_INTERNAL const void * (*MSBDMenu_kOverlayEscapeKey_ref(void));

#ifndef MSBD_MENU_BAR_TU
#define DMAMApplyPref MSBDMenu_DMAMApplyPref
#define DMPill16ApplyPref MSBDMenu_DMPill16ApplyPref
#define DMPill16Publish MSBDMenu_DMPill16Publish
#define DMBridgeSend MSBDCoreBridgeSend   // (the sender: MSBDMenuBar.x, declared in MSBDCoreInternal.h)
#define DMDockNotePositionResetForBarSync MSBDMenu_DMDockNotePositionResetForBarSync
#if DEBUG
#define DMAMAsk MSBDMenu_DMAMAsk
#endif
#if DEBUG
#define DMAMRows MSBDMenu_DMAMRows
#endif
#define DMAXActivateControl MSBDMenu_DMAXActivateControl
#define DMAXMenuPanel MSBDMenu_DMAXMenuPanel
#define DMAXRunning MSBDMenu_DMAXRunning
#define DMAXScreenChanged MSBDMenu_DMAXScreenChanged
#define DMAnyContextMenuVC MSBDMenu_DMAnyContextMenuVC
#define DMAppInstalled MSBDMenu_DMAppInstalled
#define DMAttachMenuHover MSBDMenu_DMAttachMenuHover
#define DMAutoHideActive MSBDMenu_DMAutoHideActive
#define DMAutoHideAfterRetile MSBDMenu_DMAutoHideAfterRetile
#define DMAutoHideBeforeRetile MSBDMenu_DMAutoHideBeforeRetile
#if DEBUG
#define DMAutoHideDebugInfo MSBDMenu_DMAutoHideDebugInfo
#endif
#define DMAutoHideHandlePointerPull MSBDMenu_DMAutoHideHandlePointerPull
#define DMAutoHideIPadHover MSBDMenu_DMAutoHideIPadHover
#define DMAutoHideLayout MSBDMenu_DMAutoHideLayout
#define DMAutoHideNoteFrame MSBDMenu_DMAutoHideNoteFrame
#define DMAutoHidePref MSBDMenu_DMAutoHidePref
#define DMAutoHideRefreshTimerIfStarted MSBDMenu_DMAutoHideRefreshTimerIfStarted
#define DMAutoHideShiftOf MSBDMenu_DMAutoHideShiftOf
#define DMAutoHideStart MSBDMenu_DMAutoHideStart
#define DMAutoHideTVPointerOnIPad MSBDMenu_DMAutoHideTVPointerOnIPad
#define DMAutoHideTVSystemHover MSBDMenu_DMAutoHideTVSystemHover
#define DMAutoHideTitleShiftOf MSBDMenu_DMAutoHideTitleShiftOf
#define DMBarCopyHeight MSBDMenu_DMBarCopyHeight
#define DMBarForegroundInit MSBDMenu_DMBarForegroundInit
#define DMBarItemScale MSBDMenu_DMBarItemScale
#define DMBarRevealInit MSBDMenu_DMBarRevealInit
#define DMBarRevealPointerPull MSBDMenu_DMBarRevealPointerPull
#define DMBarSizeAerialWindowSettings MSBDMenu_DMBarSizeAerialWindowSettings
#if DEBUG
#define DMBarSizeBatteryScale MSBDMenu_DMBarSizeBatteryScale
#endif
#define DMBarSizeInit MSBDMenu_DMBarSizeInit
#if DEBUG
#define DMBarSizeObjectOf MSBDMenu_DMBarSizeObjectOf
#endif
#define DMBarWindowTextOn MSBDMenu_DMBarWindowTextOn
#if MSBD_BATT_CHARGE
#define DMBattHoldHookInit MSBDMenu_DMBattHoldHookInit
#endif
#define DMCCRegionInit MSBDMenu_DMCCRegionInit
#define DMCloseMenusForSwitcher MSBDMenu_DMCloseMenusForSwitcher
#define DMCloseOverlay MSBDMenu_DMCloseOverlay
#define DMCloseOverlaysForScreenOff MSBDMenu_DMCloseOverlaysForScreenOff
#define DMCloseThen MSBDMenu_DMCloseThen
#define DMConvertToHost MSBDMenu_DMConvertToHost
#define DMCoverSheetLeavingInit MSBDMenu_DMCoverSheetLeavingInit
#define DMCoverSheetPullInit MSBDMenu_DMCoverSheetPullInit
#define DMCreateMenuWindow MSBDMenu_DMCreateMenuWindow
#if DEBUG
#define DMDateStringView MSBDMenu_DMDateStringView
#endif
#define DMDialogButton MSBDMenu_DMDialogButton
#if DEBUG
#define DMDumpViewTree MSBDMenu_DMDumpViewTree
#endif
#define DMEditMenuRoomInit MSBDMenu_DMEditMenuRoomInit
#define DMEffectiveAlpha MSBDMenu_DMEffectiveAlpha
#define DMEnsureLogo MSBDMenu_DMEnsureLogo
#define DMExtMenuWindowFor MSBDMenu_DMExtMenuWindowFor
#if DEBUG
#define DMFindByClass MSBDMenu_DMFindByClass
#endif
#if DEBUG
#define DMFindForegroundView MSBDMenu_DMFindForegroundView
#endif
#if DEBUG
#define DMFindIconView MSBDMenu_DMFindIconView
#endif
#define DMFindJailbreakFolderIcon MSBDMenu_DMFindJailbreakFolderIcon
#define DMFirstStringView MSBDMenu_DMFirstStringView
#define DMFocusLock18OK MSBDMenu_DMFocusLock18OK
#define DMForceLeftToRight MSBDMenu_DMForceLeftToRight
#define DMHasHomeIcon MSBDMenu_DMHasHomeIcon
#define DMHostFor MSBDMenu_DMHostFor
#define DMImageInkRect MSBDMenu_DMImageInkRect
#define DMInstallOverlayEsc MSBDMenu_DMInstallOverlayEsc
#define DMIsMenuWindowHost MSBDMenu_DMIsMenuWindowHost
#define DMLandscapeSide MSBDMenu_DMLandscapeSide
#define DMLaunchIntoTile MSBDMenu_DMLaunchIntoTile
#define DMLeadingContainer MSBDMenu_DMLeadingContainer
#define DMMakeBarMenuPanel MSBDMenu_DMMakeBarMenuPanel
#define DMMakeBlur MSBDMenu_DMMakeBlur
#define DMMakeFitPanel MSBDMenu_DMMakeFitPanel
#define DMMakeOverlay MSBDMenu_DMMakeOverlay
#define DMMakeOverlayFor MSBDMenu_DMMakeOverlayFor
#define DMMakePanelLike MSBDMenu_DMMakePanelLike
#define DMMenuBarHeight MSBDMenu_DMMenuBarHeight
#define DMMenuBarHeightHere MSBDMenu_DMMenuBarHeightHere
#define DMMenuBarKnownHeight MSBDMenu_DMMenuBarKnownHeight
#define DMMenuBarStockHeight MSBDMenu_DMMenuBarStockHeight
#define DMMenuDividerColor MSBDMenu_DMMenuDividerColor
#define DMMenuHost MSBDMenu_DMMenuHost
#define DMMenuHostWidth MSBDMenu_DMMenuHostWidth
#define DMMenuKeyboardOrder MSBDMenu_DMMenuKeyboardOrder
#define DMMenuRowH MSBDMenu_DMMenuRowH
#define DMMenuScreenHeight MSBDMenu_DMMenuScreenHeight
#define DMMenuSepH MSBDMenu_DMMenuSepH
#define DMMenuSize MSBDMenu_DMMenuSize
#define DMMenuTextPt MSBDMenu_DMMenuTextPt
#define DMMenusOfOursShown MSBDMenu_DMMenusOfOursShown
#define DMMinimizeActiveApp MSBDMenu_DMMinimizeActiveApp
#define DMNativeMenuBarChanged MSBDMenu_DMNativeMenuBarChanged
#define DMNativeVisibleWindowCount MSBDMenu_DMNativeVisibleWindowCount
#define DMOpenApp MSBDMenu_DMOpenApp
#if DEBUG
#define DMOpenAppMenu MSBDMenu_DMOpenAppMenu
#endif
#if DEBUG
#define DMOpenAppOwnMenu MSBDMenu_DMOpenAppOwnMenu
#endif
#if DEBUG
#define DMOpenEditMenu MSBDMenu_DMOpenEditMenu
#endif
#if DEBUG
#define DMOpenGoMenu MSBDMenu_DMOpenGoMenu
#endif
#define DMOpenHomeFolder MSBDMenu_DMOpenHomeFolder
#if DEBUG
#define DMOpenJailbreakFolder MSBDMenu_DMOpenJailbreakFolder
#endif
#if DEBUG
#define DMOpenMenu MSBDMenu_DMOpenMenu
#endif
#if DEBUG
#define DMOpenMenuForButton MSBDMenu_DMOpenMenuForButton
#endif
#define DMOpenNativeWindowMenu MSBDMenu_DMOpenNativeWindowMenu
#if DEBUG
#define DMOpenSSHMenu MSBDMenu_DMOpenSSHMenu
#endif
#define DMOpenStatusBarSettings MSBDMenu_DMOpenStatusBarSettings
#if DEBUG
#define DMOpenVPNMenu MSBDMenu_DMOpenVPNMenu
#endif
#define DMOverlayEscape MSBDMenu_DMOverlayEscape
#define DMPanelItemHeight MSBDMenu_DMPanelItemHeight
#define DMParseHexColor MSBDMenu_DMParseHexColor
#if DEBUG
#define DMPointHunt MSBDMenu_DMPointHunt
#endif
#define DMPresentMenu MSBDMenu_DMPresentMenu
#define DMProxyForBundle MSBDMenu_DMProxyForBundle
#define DMRealInterfaceOrientation MSBDMenu_DMRealInterfaceOrientation
#define DMRefitTopDone MSBDMenu_DMRefitTopDone
#define DMRefitTopWanted MSBDMenu_DMRefitTopWanted
#define DMRefreshVPNState MSBDMenu_DMRefreshVPNState
#define DMReleaseStatusBarCopy MSBDMenu_DMReleaseStatusBarCopy
#define DMRemoveOverlayNow MSBDMenu_DMRemoveOverlayNow
#define DMRinger18Init MSBDMenu_DMRinger18Init
#define DMRowsHostLocked MSBDMenu_DMRowsHostLocked
#define DMSBClass MSBDMenu_DMSBClass
#define DMSBDiagFlush MSBDMenu_DMSBDiagFlush
#define DMSBIs MSBDMenu_DMSBIs
#define DMSBIsBarWindowName MSBDMenu_DMSBIsBarWindowName
#define DMSBName MSBDMenu_DMSBName
#define DMSBNameC MSBDMenu_DMSBNameC
#define DMSBUseSTUI MSBDMenu_DMSBUseSTUI
#define DMSSHOn MSBDMenu_DMSSHOn
#define DMShowConfirm MSBDMenu_DMShowConfirm
#define DMSpringBoardFocusLock MSBDMenu_DMSpringBoardFocusLock
#define DMStartClockBalanceIfNeeded MSBDMenu_DMStartClockBalanceIfNeeded
#define DMStartStartupWatcher MSBDMenu_DMStartStartupWatcher
#define DMStockVPNInit MSBDMenu_DMStockVPNInit
#define DMStockVPNRecheck MSBDMenu_DMStockVPNRecheck
#define DMStockWiFiInit MSBDMenu_DMStockWiFiInit
#define DMSwitcherEnvCloseMenus MSBDMenu_DMSwitcherEnvCloseMenus
#define DMSystemInterfaceStyle MSBDMenu_DMSystemInterfaceStyle
#define DMTVBarHeight MSBDMenu_DMTVBarHeight
#define DMTVBarSizeNow MSBDMenu_DMTVBarSizeNow
#define DMTimeString MSBDMenu_DMTimeString
#if DEBUG
#define DMTitleRectOnScreen MSBDMenu_DMTitleRectOnScreen
#endif
#define DMTitleTapWithMenuOpen MSBDMenu_DMTitleTapWithMenuOpen
#define DMTopEdgeTitleBarInit MSBDMenu_DMTopEdgeTitleBarInit
#define DMTopEdgeTitleBarTouch MSBDMenu_DMTopEdgeTitleBarTouch
#define DMTopLimit MSBDMenu_DMTopLimit
#define DMTouchFixInit MSBDMenu_DMTouchFixInit
#define DMTrailingContainer MSBDMenu_DMTrailingContainer
#if DEBUG
#define DMVisibleCopies MSBDMenu_DMVisibleCopies
#endif
#define DMWaitForContextMenu MSBDMenu_DMWaitForContextMenu
#define DMWaitForOwnMenus MSBDMenu_DMWaitForOwnMenus
#define DMWatchBarOverHidingApp MSBDMenu_DMWatchBarOverHidingApp
#if DEBUG
#define DMWatchFrameGaps MSBDMenu_DMWatchFrameGaps
#endif
#if DEBUG
#define DMWhiteHuntAll MSBDMenu_DMWhiteHuntAll
#endif
#define DMWindowedLaunch MSBDMenu_DMWindowedLaunch
#define DMWindowedLaunchEligible MSBDMenu_DMWindowedLaunchEligible
#if DEBUG
#define gAMSnap (*MSBDMenu_gAMSnap_ref())
#endif
#define gAllBarCopies (*MSBDMenu_gAllBarCopies_ref())
#if DEBUG
#define gBalanceLink (*MSBDMenu_gBalanceLink_ref())
#endif
#define gBgColor (*MSBDMenu_gBgColor_ref())
#define gBgColorLight (*MSBDMenu_gBgColorLight_ref())
#define gBgMode (*MSBDMenu_gBgMode_ref())
#define gBgOpacity (*MSBDMenu_gBgOpacity_ref())
#define gBgRGB (*MSBDMenu_gBgRGB_ref())
#define gBgTextDark (*MSBDMenu_gBgTextDark_ref())
#if DEBUG
#define gCCRecorder (*MSBDMenu_gCCRecorder_ref())
#endif
#define gCopies (*MSBDMenu_gCopies_ref())
#if DEBUG
#define gCtxWaiting (*MSBDMenu_gCtxWaiting_ref())
#endif
#define gDMBarSize (*MSBDMenu_gDMBarSize_ref())
#define gDMHoldOwnAlpha (*MSBDMenu_gDMHoldOwnAlpha_ref())
#define gDMMenuBarH (*MSBDMenu_gDMMenuBarH_ref())
#define gDMMenuScreen (*MSBDMenu_gDMMenuScreen_ref())
#define gDMMenuScrollTurn (*MSBDMenu_gDMMenuScrollTurn_ref())
#define gDMMenuSize (*MSBDMenu_gDMMenuSize_ref())
#define gDMRowsHost (*MSBDMenu_gDMRowsHost_ref())
#if DEBUG
#define gDebugStyle (*MSBDMenu_gDebugStyle_ref())
#endif
#define gKbLowered (*MSBDMenu_gKbLowered_ref())
#define gLastConfidentLandscapeOrientation (*MSBDMenu_gLastConfidentLandscapeOrientation_ref())
#define gLastFront (*MSBDMenu_gLastFront_ref())
#define gLastSecond (*MSBDMenu_gLastSecond_ref())
#define gMenuBuiltForScreen (*MSBDMenu_gMenuBuiltForScreen_ref())
#if DEBUG
#define gMenuCheckFail (*MSBDMenu_gMenuCheckFail_ref())
#endif
#if DEBUG
#define gMenuCheckPass (*MSBDMenu_gMenuCheckPass_ref())
#endif
#if DEBUG
#define gMenuKeysApp (*MSBDMenu_gMenuKeysApp_ref())
#endif
#if DEBUG
#define gMenuKeysInApp (*MSBDMenu_gMenuKeysInApp_ref())
#endif
#if DEBUG
#define gMenuKeysRenew (*MSBDMenu_gMenuKeysRenew_ref())
#endif
#define gMenuRotator (*MSBDMenu_gMenuRotator_ref())
#define gMenuRotatorBuiltForOrientation (*MSBDMenu_gMenuRotatorBuiltForOrientation_ref())
#define gMenuWindow (*MSBDMenu_gMenuWindow_ref())
#define gOverlay (*MSBDMenu_gOverlay_ref())
#define gOverlayOpenedOverCover (*MSBDMenu_gOverlayOpenedOverCover_ref())
#define gOverlayOpenedOverSpotlight (*MSBDMenu_gOverlayOpenedOverSpotlight_ref())
#define gOverlayTitle (*MSBDMenu_gOverlayTitle_ref())
#if DEBUG
#define gSBFakePointer (*MSBDMenu_gSBFakePointer_ref())
#endif
#define gSBItemHooks (*MSBDMenu_gSBItemHooks_ref())
#define gSMRetopPending (*MSBDMenu_gSMRetopPending_ref())
#define gSMRetopTries (*MSBDMenu_gSMRetopTries_ref())
#if DEBUG
#define gStartupBegan (*MSBDMenu_gStartupBegan_ref())
#endif
#if DEBUG
#define gStartupLink (*MSBDMenu_gStartupLink_ref())
#endif
#define gWindowLaunchUntil (*MSBDMenu_gWindowLaunchUntil_ref())
#if DEBUG
#define kAMShownKey (*MSBDMenu_kAMShownKey_ref())
#endif
#if DEBUG
#define kHoldGaveUpKey (*MSBDMenu_kHoldGaveUpKey_ref())
#endif
#define kOverlayEscapeKey (*MSBDMenu_kOverlayEscapeKey_ref())
#endif
