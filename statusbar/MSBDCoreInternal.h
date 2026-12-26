// MSBDCoreInternal.h -- Internal cross-unit bridge for MacStatusBarCore.dylib modules (Wave 0 + Wave 1).
// Every symbol declared here uses MSBD_INTERNAL (__attribute__((visibility("hidden")))) so multi-TU
// compilation inside MacStatusBarCore.dylib leaks zero internal symbols into the Mach-O global export table.
#pragma once

#include <stdint.h>
#import <UIKit/UIKit.h>
#include "../common/CrossPartAPI.h"
#include "../common/HomeFolderRule.h"
#include "Ext15Desktop.h"   // (the Mac desktop on an external display, iPadOS 15: DM_EXT15 and what its call sites use)

#ifndef MSB_DOMAIN
#define MSB_DOMAIN CFSTR("com.besiktasliseba.macstatusbar")
#endif

#ifndef MSB_NOTIFY
#define MSB_NOTIFY CFSTR("com.besiktasliseba.macstatusbar/prefsChanged")
#endif

#ifndef MSBD_OVERLAY_STYLE_FOLLOW   // (1.8.9.9, 190-F3, hold switch: our open menus, dialogs, the About panel and the TV's Display Settings panel
#define MSBD_OVERLAY_STYLE_FOLLOW 1  //  follow a Light / Dark switch while open (the watcher's tick, DMOverlayStyleFollow). 0 = 1.8.9.8: until reopened)
#endif
#ifndef MSBD_SBAPPLICATION_DECLARED
#define MSBD_SBAPPLICATION_DECLARED 1
@interface SBApplication : NSObject
- (NSString *)bundleIdentifier;
- (NSString *)displayName;
@end
#endif

@class DMNativeWindow, DMFinderWindow, DMFinderItem, DMFDrag, DMLightGroup, DMRow;

#ifndef MSBD_CORE_MONOLITH_TU
#ifndef MSBD_DMNATIVEWINDOW_DECLARED
#define MSBD_DMNATIVEWINDOW_DECLARED 1
@interface DMNativeWindow : UIView <UIGestureRecognizerDelegate>
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *appName;
@property (nonatomic, strong, readonly) UIView *titleBar;
@property (nonatomic, strong, readonly) UIView *contentView;
@property (nonatomic, assign) CGSize minSize;
@property (nonatomic, assign) CGFloat titleBarHeight;
@property (nonatomic, assign) BOOL fullSizeContent;
@property (nonatomic, assign) BOOL showsTitle;
@property (nonatomic, assign) BOOL documentEdited;
@property (nonatomic, assign) CGRect restoreFrame;
@property (nonatomic, copy) void (^onClose)(DMNativeWindow *w);
@property (nonatomic, assign) BOOL dm_wasMinimized;
@property (nonatomic, copy) void (^onActiveChanged)(DMNativeWindow *w, BOOL active);
@property (nonatomic, copy) NSString *layoutName;
@property (nonatomic, assign) BOOL resizable;                   // (174: the same four as MSBDNativeWindowFinder.h's declaration)
@property (nonatomic, assign) BOOL minimizable;
@property (nonatomic, assign) BOOL movableByWindowBackground;
@property (nonatomic, assign) BOOL drawsOwnFrame;
- (instancetype)initWithTitle:(NSString *)title frame:(CGRect)frame;
- (BOOL)dm_takesPoint:(CGPoint)q;
- (void)show;
- (void)activate;
- (void)close;
- (void)minimize;
- (void)dm_minimizeNow;
- (BOOL)dm_comesLast;                                      // NO; YES: when the active window goes, any other one of ours is the next active one
- (void)zoom;
- (BOOL)dm_isChrome:(UIView *)v;
- (UIView *)dm_titleArea;
@end

@interface DMNativeWindow (Sheet)
- (void)sheetTitle:(NSString *)title message:(NSString *)message field:(NSString *)field action:(NSString *)action destructive:(BOOL)destructive then:(void (^)(NSString *text))then;
- (void)sheetTitle:(NSString *)title message:(NSString *)message field:(NSString *)field action:(NSString *)action destructive:(BOOL)destructive then:(void (^)(NSString *text))then cancel:(void (^)(void))cancel;
- (BOOL)hasSheet;
@end
#endif

#define MSBD_DMLIGHTGROUP_DECLARED 1  // (87: one DMLightGroup declaration for every module; MSBDMacSwitcherCore.h skips its copy)
@interface DMLightGroup : NSObject
@property (nonatomic, weak) UIView *container;
@property (nonatomic, strong) NSArray<UIView *> *dots;
@property (nonatomic, copy) NSString *(^bundle)(void);
@property (nonatomic) BOOL lit;
- (void)apply;
- (void)down;
- (void)up;
- (void)hover:(UIHoverGestureRecognizer *)g;
@end

#define MSBD_DMROW_DECLARED 1      // (87: one DMRow declaration for every module; MSBDSystemUtilities.h skips its copy)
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

#define MSBD_DMAXBUTTON_DECLARED 1  // (87: likewise DMAXButton)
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

#ifndef MA_VOL_DOMAIN
#define MA_VOL_DOMAIN CFSTR("com.besiktasliseba.mixaudio.volumes")
#endif
static const CFTimeInterval kAudioIdleWindow = 20.0;   // (the Audio menu, MSBDSystemMenus.m: moved from StatusBar.x with its users) an app counts as "playing" for the Audio menu for this long after it last registered a playback-ish AVAudioSession category

static const CGFloat kBelowDockLevel = 24.0;
static const CGFloat kLightCell = 20.0;
static const CGFloat kMenuWindowLevel = 1040.0;
static const CGFloat kPanelPad = 6.0;

#if !DEBUG
#pragma clang diagnostic ignored "-Wunused-function"
#pragma clang diagnostic ignored "-Wunneeded-internal-declaration"
#pragma clang diagnostic ignored "-Wunused-variable"
#pragma clang diagnostic ignored "-Wunused-const-variable"
#endif

#if DEBUG
MSBD_INTERNAL void MSBDCoreLogWrite(NSString *line);
MSBD_INTERNAL BOOL MSBDCoreTestFlagNow(const char *path);
MSBD_INTERNAL void MSBDCoreSymbolize(unsigned long long a);
#ifndef DMLog
#define DMLog(...) MSBDCoreLogWrite(__VA_ARGS__)
#endif
#ifndef DMTestFlag
#define DMTestFlag(path) MSBDCoreTestFlagNow(path)
#endif
#else
#ifndef DMLog
#define DMLog(...) do { if (0) { (void)(__VA_ARGS__); } } while (0)
#endif
#ifndef DMTestFlag
#define DMTestFlag(path) 0
#endif
#endif

#ifndef DM_FEATURE_MARK
#define DM_FEATURE_MARK(name) do { static const char *const dmFeatureMark = "msbd-feature:" name; __asm__ volatile("" :: "r"(dmFeatureMark)); } while (0)
#endif
#endif /* !MSBD_CORE_MONOLITH_TU */

typedef void (*MSBDUserQuitCallbackFn)(NSString *bundleID, int pid);

MSBD_INTERNAL BOOL MSBDIsInCtor(void);
MSBD_INTERNAL BOOL MSBDCtorSkip(const char *step);
MSBD_INTERNAL id MSBDCall(id obj, NSString *name);
MSBD_INTERNAL id MSBDSBManager(const char *cls);
MSBD_INTERNAL SBApplication *MSBDFrontApp(void);
MSBD_INTERNAL UIView *MSBDStageForBundle(NSString *bundleID);
MSBD_INTERNAL void MSBDOpenApp(NSString *bundleID);
MSBD_INTERNAL dispatch_block_t MSBDOpenLater(dispatch_block_t open);   // (an open kept until its app's quit is over: MSBDAppMenusHost.x)
MSBD_INTERNAL void MSBDOpenStatusBarSettings(uint32_t target);

MSBD_INTERNAL BOOL MSBDNativeMayOpen(NSString *what);
MSBD_INTERNAL CGRect MSBDNativeDesktop(void);
MSBD_INTERNAL UIWindow *MSBDNativeLayerWindow(void);

MSBD_INTERNAL void MSBDMemorySetUserQuitCallback(MSBDUserQuitCallbackFn fn);

// ---- Core / Window / Desktop internal bridges for Wave 1 modules ----
MSBD_INTERNAL const void *MSBDCoreLightGroupKey(void);
MSBD_INTERNAL const void *MSBDCoreOverlayEscapeKey(void);
MSBD_INTERNAL UIView *MSBDCoreOverlayView(void);
MSBD_INTERNAL UIWindow *MSBDCoreMenuWindow(void);
MSBD_INTERNAL UIView *MSBDCoreMenuRotator(void);
MSBD_INTERNAL BOOL MSBDCoreIsDockMenuOpen(void);
MSBD_INTERNAL UIWindow *MSBDCoreDockMenuWindow(void);
MSBD_INTERNAL MSBDHomeFolderState *MSBDCoreHomeFolderStatePtr(void);
MSBD_INTERNAL BOOL MSBDCoreWindowsHiddenForLibrary(void);
MSBD_INTERNAL UIView *MSBDCoreDesktopView(void);

MSBD_INTERNAL void MSBDCoreAXScreenChanged(id element);
MSBD_INTERNAL void MSBDCoreDesktopApplyPref(void);
MSBD_INTERNAL void MSBDCoreLockFirstPageApplyPref(void);
MSBD_INTERNAL SBApplication *MSBDCoreActiveApp(void);
MSBD_INTERNAL NSArray<UIView *> *MSBDCoreAerialStages(void);
MSBD_INTERNAL NSArray<UIWindow *> *MSBDCoreAllWindows(void);
MSBD_INTERNAL BOOL MSBDCoreAppInstalled(NSString *bundleID);
MSBD_INTERNAL NSString *MSBDCoreBoolStr(id obj, NSString *name);
MSBD_INTERNAL NSString *MSBDCoreBundleOfSceneID(id scene);
MSBD_INTERNAL void MSBDCoreCloseOverlay(void);
MSBD_INTERNAL dispatch_block_t MSBDCoreCloseThen(dispatch_block_t action);
MSBD_INTERNAL void MSBDCoreDeliverURLToWindow(NSString *bundleID, NSURL *url, int attempt);
MSBD_INTERNAL UIButton *MSBDCoreDialogButton(NSString *title, BOOL bold, UIColor *color, CGRect frame, dispatch_block_t action);
MSBD_INTERNAL CGRect MSBDCoreDockSideKept(CGRect window, unsigned how);
MSBD_INTERNAL int MSBDWin_DMDockSideNow(CGSize screen);   // (MSBDWindowCore.x: the side the Dock stands on, common/DockSide.h)
MSBD_INTERNAL UIWindow *MSBDCoreExtMenuWindowFor(UIView *fg);
MSBD_INTERNAL id MSBDCoreFindJailbreakFolderIcon(NSString **nameOut);
MSBD_INTERNAL NSString *MSBDCoreFinderICleanAfterBlocker(void);
MSBD_INTERNAL id MSBDCoreFrontBoardSceneForBundle(NSString *bundleID);
MSBD_INTERNAL BOOL MSBDCoreGARefuses(NSString *what);
MSBD_INTERNAL BOOL MSBDCoreHasHomeIcon(NSString *bundleID);
MSBD_INTERNAL void MSBDCoreHomeFolderMovedOn(NSString *what);
MSBD_INTERNAL BOOL MSBDCoreHomeFolderOpenNow(void);
MSBD_INTERNAL BOOL MSBDCoreIsZetsuWindow(id v);
MSBD_INTERNAL BOOL MSBDCoreKeyboardHostIsContainer(UIView *v);
MSBD_INTERNAL CGRect MSBDCoreLayoutFrameInArea(NSString *name, CGRect u, CGSize screen);
MSBD_INTERNAL DMLightGroup *MSBDCoreLightGroupAttach(UIView *container, NSArray<UIControl *> *buttons, NSArray<UIView *> *dots, NSString *(^bundle)(void));
MSBD_INTERNAL void MSBDCoreLightGroupsRefresh(void);
MSBD_INTERNAL UIVisualEffectView *MSBDCoreMakeBlur(CGFloat radius);
MSBD_INTERNAL UIView *MSBDCoreMakeFitPanel(NSArray *items, CGFloat room);
MSBD_INTERNAL UIView *MSBDCoreMakeLightDot(NSInteger i, BOOL inward, UIImageView **glyphOut);
MSBD_INTERNAL UIControl *MSBDCoreMakeOverlay(UIView *host, CGFloat dimAlpha);
MSBD_INTERNAL UIView *MSBDCoreMakeResizeGrip(void);
MSBD_INTERNAL CGFloat MSBDCoreMenuBarHeight(void);
MSBD_INTERNAL UIView *MSBDCoreMenuHost(void);
MSBD_INTERNAL void MSBDCoreNativeHooksInit(void);
MSBD_INTERNAL void MSBDCoreNativeMenuBarChanged(void);
MSBD_INTERNAL void MSBDCoreOpenHomeFolder(id icon, NSString *what);
MSBD_INTERNAL void MSBDCoreOpenSettingsLink(NSString *link);
MSBD_INTERNAL double MSBDCoreProcessAge(void);
MSBD_INTERNAL id MSBDCoreProxyForBundle(NSString *bundleID);
MSBD_INTERNAL void MSBDCoreResignWindowedKeyboards(NSString *exceptBundle);
MSBD_INTERNAL UIColor *MSBDCoreResizeGripColor(BOOL dark);
MSBD_INTERNAL void MSBDCoreRespringChecked(void);
MSBD_INTERNAL void MSBDCoreRespringCheckedOr(dispatch_block_t first, dispatch_block_t otherwise);
MSBD_INTERNAL int MSBDCoreRingerMutedState(void);
MSBD_INTERNAL BOOL MSBDCoreSBIsBarWindowName(NSString *name);
MSBD_INTERNAL BOOL MSBDCoreSMEngine(void);
MSBD_INTERNAL NSArray<NSString *> *MSBDCoreSMWindowBundles(void);
MSBD_INTERNAL id MSBDCoreSceneForBundle(NSString *bundleID);
MSBD_INTERNAL void MSBDCoreScrollTurnWindowClass(Class sub);
MSBD_INTERNAL void MSBDCoreShowConfirm(UIView *host, NSString *title, NSString *message, NSString *confirmTitle, BOOL destructive, dispatch_block_t confirm);
MSBD_INTERNAL void MSBDCoreSnapInvalidate(void);
MSBD_INTERNAL NSString *MSBDCoreStageBundle(UIView *stage);
MSBD_INTERNAL BOOL MSBDCoreStageMinimized(UIView *stage);
MSBD_INTERNAL CGRect MSBDCoreUsableArea(void);
MSBD_INTERNAL id MSBDCoreZetsuController(UIWindow *w);
MSBD_INTERNAL NSString *MSBDCoreZetsuWindowBundle(UIWindow *w);

MSBD_INTERNAL void MSBDCoreAMCmdTabAppsForward(void);
MSBD_INTERNAL BOOL MSBDCoreDesktopShownAtScreen(CGPoint sp);
MSBD_INTERNAL CGFloat MSBDCoreDesktopWindowLevel(void);
MSBD_INTERNAL BOOL MSBDCoreDesktopHasKeysNow(void);
MSBD_INTERNAL void MSBDCoreDesktopYieldKeys(void);
MSBD_INTERNAL BOOL MSBDCoreDesktopTypingTakes(CGPoint sp, UIScreen *screen);
MSBD_INTERNAL void MSBDCoreKeyboardDockWatch(void);
MSBD_INTERNAL NSString *MSBDCoreDesktopFolderAt(CGPoint sp, UIView **icon);
MSBD_INTERNAL void MSBDCoreDesktopTakeDrop(DMFDrag *d, CGPoint sp, NSString *dest, BOOL ontoFolderIcon);

MSBD_INTERNAL void MSBDCoreDeskVolNoteExpectedEject(NSString *root);
MSBD_INTERNAL BOOL MSBDCoreDeskVolConfirmMultiPartitionEject(NSString *root, NSString *name, void (^proceed)(void));
MSBD_INTERNAL void MSBDCoreDeskVolEjectStateChanged(void);
MSBD_INTERNAL void MSBDCoreDeskVolDrivesChanged(NSArray<NSDictionary *> *drives, BOOL first);
MSBD_INTERNAL BOOL MSBDCoreDeskVolShowGetInfo(DMFinderItem *it, DMFinderWindow *win);

MSBD_INTERNAL void MSBDCoreStickyPutBack(NSString *path, void (^done)(NSError *e));
MSBD_INTERNAL void MSBDCoreStickyUndoTrash(NSArray<NSArray<NSString *> *> *pairs, DMFinderWindow *window);

MSBD_INTERNAL NSArray<UIScreen *> *MSBDCoreDispScreens(void);
MSBD_INTERNAL void MSBDCoreDispReload(void);
MSBD_INTERNAL BOOL MSBDCoreDispBool(UIScreen *s, const char *part, const char *key, BOOL ipad);

MSBD_INTERNAL CGRect MSBDCoreRStripNativeFlight(DMNativeWindow *w, BOOL into);
MSBD_INTERNAL void MSBDCoreRStripNativeLanded(DMNativeWindow *w);
MSBD_INTERNAL BOOL MSBDCoreRStripWindowDrag(UIView *win, UIGestureRecognizer *g, UIGestureRecognizerState state);

MSBD_INTERNAL BOOL MSBDCoreSMDeskIsFaded(void);
MSBD_INTERNAL void MSBDCoreTitleTapAttach(UIView *bar, int kind);
MSBD_INTERNAL void MSBDCoreTitleRecordMovedView(UIView *v);
MSBD_INTERNAL void MSBDCoreTitleRecordFollowDesktopView(UIView *v, CGRect wasFrame, CGRect newFrame);
MSBD_INTERNAL void MSBDCoreTitleRecordNativeTo(DMNativeWindow *w, CGRect to);
MSBD_INTERNAL void MSBDCorePinSyncBarButton(UIView *bar, NSString *pinKey, BOOL lightsOnRight, BOOL activeLook);
MSBD_INTERNAL BOOL MSBDCoreWindowPinBlocksUnpinnedNativePoint(UIWindow *layer, CGPoint layerPoint);
MSBD_INTERNAL void MSBDCoreWindowPinSyncNative(void);

// ---- Wave 1 M05 SystemMenus Core/CC/Window bridges ----
MSBD_INTERNAL int *MSBDCoreBarSizePtr(void);
MSBD_INTERNAL NSHashTable *MSBDCoreCopiesTable(void);
MSBD_INTERNAL NSHashTable *MSBDCoreAllBarCopiesTable(void);
MSBD_INTERNAL BOOL *MSBDCoreScreenOffPtr(void);
MSBD_INTERNAL BOOL *MSBDCoreWiFiMenuOnPtr(void);
MSBD_INTERNAL BOOL *MSBDCoreBattMenuOnPtr(void);
MSBD_INTERNAL BOOL *MSBDCoreAirPodsMenuOnPtr(void);
MSBD_INTERNAL BOOL *MSBDCoreShowMuteIconPtr(void);
MSBD_INTERNAL BOOL *MSBDCoreRingerMutedPtr(void);
MSBD_INTERNAL unsigned *MSBDCoreSBItemHooksPtr(void);
#if DEBUG
MSBD_INTERNAL unsigned *MSBDCoreIconsUpdatedCallsPtr(void);
MSBD_INTERNAL unsigned *MSBDCoreIconsUpdatedLayoutsPtr(void);
#endif
MSBD_INTERNAL const void *MSBDCoreLogoKey(void);
MSBD_INTERNAL const void *MSBDCoreClockButtonKey(void);
MSBD_INTERNAL const void *MSBDCoreHoldKey(void);
MSBD_INTERNAL const void *MSBDCoreNoClockLayoutKey(void);
MSBD_INTERNAL const void *MSBDCoreAudioLabelKey(void);
MSBD_INTERNAL const void *MSBDCoreAudioPillKey(void);
MSBD_INTERNAL const void *MSBDCoreWiFiIconKey(void);
MSBD_INTERNAL const void *MSBDCoreWiFiButtonKey(void);
MSBD_INTERNAL const void *MSBDCoreBattButtonKey(void);
MSBD_INTERNAL const void *MSBDCoreCCIconKey(void);
MSBD_INTERNAL const void *MSBDCoreCCButtonKey(void);
MSBD_INTERNAL const void *MSBDCoreCCPillKey(void);
MSBD_INTERNAL const void *MSBDCoreAirPodsButtonKey(void);
MSBD_INTERNAL const void *MSBDCoreAirPodsIconKey(void);
MSBD_INTERNAL const void *MSBDCoreMuteIconKey(void);

MSBD_INTERNAL void MSBDCoreAbout(void);
MSBD_INTERNAL UIImage *MSBDCoreAppIcon(NSString *bundleID);
MSBD_INTERNAL void MSBDCoreAttachMenuHover(UIControl *overlay, UIView *fg, UIView *host, UIButton *currentButton);
MSBD_INTERNAL CGFloat MSBDCoreBarCopyHeight(UIView *fg);
MSBD_INTERNAL CGFloat MSBDCoreBarItemScale(UIView *fg);
MSBD_INTERNAL CGFloat MSBDCoreBarLead(UIView *fg, BOOL rtl, CGRect r);
MSBD_INTERNAL BOOL MSBDCoreBarRTL(UIView *v);
MSBD_INTERNAL CGRect MSBDCoreBarRect(UIView *fg, BOOL rtl, CGRect r);
MSBD_INTERNAL CGRect MSBDCoreBarSnapRect(UIView *fg, BOOL rtl, CGRect r);
MSBD_INTERNAL CGFloat MSBDCoreBarTrail(UIView *fg, BOOL rtl, CGRect r);
MSBD_INTERNAL void MSBDCoreBattHoldHookInit(void);
MSBD_INTERNAL BOOL MSBDCoreBridgeSceneOK(id scene, NSString *bundleID);
MSBD_INTERNAL id MSBDCoreBridgeScene(NSString *bundleID);
MSBD_INTERNAL BOOL MSBDCoreBridgeSendTo(id scene, NSString *bundleID, unsigned long channel, uint64_t word, NSData *data, dispatch_queue_t queue, void (^answer)(NSArray<NSNumber *> *reports, NSData *answerData));
MSBD_INTERNAL BOOL MSBDCoreBridgeSend(NSString *bundleID, unsigned long channel, uint64_t word, NSData *data, dispatch_queue_t queue, void (^answer)(NSArray<NSNumber *> *reports, NSData *answerData));
MSBD_INTERNAL BOOL MSBDCoreButtonPointerEffects(void);
MSBD_INTERNAL BOOL MSBDCoreCCPanelWanted(void);
MSBD_INTERNAL NSString *MSBDCoreCCTFrameworkString(const char *framework, const char *symbol);
MSBD_INTERNAL UIImage *MSBDCoreCCTSymbol(NSString *name, CGFloat pt, UIImageSymbolWeight w);
MSBD_INTERNAL void MSBDCoreCCTWiFiListChanged(void);
MSBD_INTERNAL BOOL MSBDCoreCCTWiFiPageShown(void);
MSBD_INTERNAL BOOL MSBDCoreControlCenterActive(void);
MSBD_INTERNAL id MSBDCoreControlCenterController(void);
MSBD_INTERNAL CGRect MSBDCoreConvertToHost(UIView *view, CGRect rect, UIView *host);
MSBD_INTERNAL BOOL MSBDCoreCoverSheetShown(void);
MSBD_INTERNAL void MSBDCoreDispSettingsOpenIPad(NSString *display);
MSBD_INTERNAL CGFloat MSBDCoreEffectiveAlpha(UIView *v);
MSBD_INTERNAL BOOL MSBDCoreFocusLock18OK(void);
MSBD_INTERNAL uint64_t MSBDCoreFootprintBytes(int pid);
MSBD_INTERNAL void MSBDCoreForceLeftToRight(UIView *v, int depth);
MSBD_INTERNAL void MSBDCoreGateTimer(NSTimer *t);
MSBD_INTERNAL BOOL MSBDCoreHardwareKeyboardAttached(void);
MSBD_INTERNAL UIView *MSBDCoreHostFor(UIView *fg);
MSBD_INTERNAL CGRect MSBDCoreImageInkRect(UIImage *img);
MSBD_INTERNAL BOOL MSBDCoreIsMenuWindowHost(UIView *host);
MSBD_INTERNAL UIColor *MSBDCoreLightColor(NSInteger i);
MSBD_INTERNAL void MSBDCoreLoadPrefs(void);
MSBD_INTERNAL BOOL MSBDCoreLockUp(id mgr);
MSBD_INTERNAL BOOL MSBDKeysLocked(void);   // (MSBDCoreInit.x: the Lock Screen or the Cover Sheet shows, or the screen is off: no key is ours, common/LockedKeys.h)
MSBD_INTERNAL void MSBDKeysLockSync(void);   // (... and what our windows and the desktop hold of the keyboard follows it)
MSBD_INTERNAL void MSBDIdleWakeAll(void);
MSBD_INTERNAL void MSBDIdleActivity(void);
MSBD_INTERNAL void MSBDIdleTouchesSeen(void);
MSBD_INTERNAL BOOL MSBDIdleMayRest(void);
MSBD_INTERNAL BOOL DMBarRevealWatching(void);   // (MSBDBarAutoHide.x: the pointer at the top edge over a full-screen app is watched)
MSBD_INTERNAL void MSBDIdleTickWake(void);
MSBD_INTERNAL void MSBDIdleWatcherStep(uint64_t signature);
MSBD_INTERNAL UIControl *MSBDCoreMakeOverlayFor(UIView *host, CGFloat dimAlpha, BOOL menu);
MSBD_INTERNAL UIView *MSBDCoreMakePanelLike(NSArray *items, UIView *old);
MSBD_INTERNAL CGFloat MSBDCoreMenuBarHeightHere(void);
MSBD_INTERNAL UIColor *MSBDCoreMenuDividerColor(void);
MSBD_INTERNAL CGFloat MSBDCoreMenuHostWidth(UIView *host);
MSBD_INTERNAL unsigned MSBDAppsGen(void);   // (MSBDCoreInit.x: +1 whenever an app was installed, updated or removed -- what was read from its Info.plist is read again)
MSBD_INTERNAL CGFloat MSBDCoreMenuHostHeight(UIView *host);
MSBD_INTERNAL CGFloat MSBDCoreMenuRowH(void);
MSBD_INTERNAL CGFloat MSBDCoreMenuScreenHeight(void);
MSBD_INTERNAL CGFloat MSBDCoreMenuSepH(void);
MSBD_INTERNAL int MSBDCoreMenuSize(void);
MSBD_INTERNAL CGFloat MSBDCoreMenuTextPt(void);
MSBD_INTERNAL BOOL MSBDCoreNewOS(void);
MSBD_INTERNAL void MSBDCoreOpenURL(NSString *urlString, NSString *tag);
MSBD_INTERNAL int MSBDCorePidForApp(SBApplication *app);
MSBD_INTERNAL SBApplication *MSBDCoreAppForOrphanPid(int pid);
MSBD_INTERNAL void MSBDCorePresentMenu(UIButton *btn, const void *labelKey, const void *pillKey, NSArray *items);
MSBD_INTERNAL void MSBDCoreRemoveOverlayNow(void);
MSBD_INTERNAL BOOL MSBDCoreRowsHostLocked(void);
MSBD_INTERNAL void MSBDCoreSBDiagFlush(void);
MSBD_INTERNAL BOOL MSBDCoreSBUseSTUI(void);
MSBD_INTERNAL BOOL MSBDCoreStockVPNRecheck(UIView *fg);
MSBD_INTERNAL BOOL MSBDCoreTitleTapWithMenuOpen(UIButton *btn);
MSBD_INTERNAL UIView *MSBDCoreTopStage(void);
MSBD_INTERNAL UIView *MSBDCoreTrailingContainer(UIView *fg);
MSBD_INTERNAL NSArray *MSBDCoreUserRunningApps(void);
MSBD_INTERNAL BOOL MSBDCoreWindowsOwnStatusBar(void);

#if !defined(MSBD_CORE_MONOLITH_TU) && !defined(MSBD_MENU_BAR_TU)   // (the scene-action sender is MSBDMenuBar.x's own; StatusBar.x reaches it through MSBDMenuBar.h)
#define DMBridgeSceneOK MSBDCoreBridgeSceneOK
#define DMBridgeScene MSBDCoreBridgeScene
#define DMBridgeSendTo MSBDCoreBridgeSendTo
#define DMBridgeSend MSBDCoreBridgeSend
#endif

#ifndef MSBD_CORE_MONOLITH_TU
#if DEBUG
MSBD_INTERNAL void MSBDDMLogWrite(NSString *line);
MSBD_INTERNAL BOOL MSBDDMTestFlagNow(const char *path);
#ifndef DMLog
#define DMLog(...) MSBDDMLogWrite(__VA_ARGS__)
#endif
#ifndef DMTestFlag
#define DMTestFlag(path) MSBDDMTestFlagNow(path)
#endif
#else
#ifndef DMLog
#define DMLog(...) do { if (0) { (void)(__VA_ARGS__); } } while (0)
#endif
#ifndef DMTestFlag
#define DMTestFlag(path) 0
#endif
#endif
#ifndef DM_FEATURE_MARK
#define DM_FEATURE_MARK(name) do { static const char *const dmFeatureMark = "msbd-feature:" name; __asm__ volatile("" :: "r"(dmFeatureMark)); } while (0)
#endif
#endif
#ifdef MSBD_CORE_MONOLITH_TU
#include "MSBDPublishedExports.h"   // (StatusBar.x only: its plain symbols that published 1.8.9.5.1 exported stay exported under -fvisibility=hidden)
#endif
