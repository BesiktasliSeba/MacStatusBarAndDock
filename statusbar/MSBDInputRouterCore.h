// MSBDInputRouterCore.h -- the core's types, macros and functions that MSBDInputRouter.x uses (Wave 2 M10).
// Each core function or static variable is reached through a hidden trampoline defined at the end of StatusBar.x
// (MSBDInputRouterCoreImpl.h); inside MSBDInputRouter.x the macros below preserve the moved code's exact names.
// (behaviour-preserving mechanical move from StatusBar.x, Wave 2 M10)
#pragma once
#include "../common/CrossPartAPI.h"
#include "../common/PointerRegion.h"
#include "../common/KeyboardChords.h"

#ifdef MSBD_INPUT_MODULE_TU
@interface SpringBoard : UIApplication
- (SBApplication *)_accessibilityFrontMostApplication;
- (BOOL)launchApplicationWithIdentifier:(NSString *)identifier suspended:(BOOL)suspended;
@end
@interface SBSApplicationShortcutItem : NSObject
- (void)setType:(NSString *)type;
@end
@interface SBIconView : UIView
+ (void)activateShortcut:(SBSApplicationShortcutItem *)item withBundleIdentifier:(NSString *)bundleID forIconView:(id)iconView;
@end
typedef enum { DMEngineNone = 0, DMEngineMilkyWay, DMEngineAerial, DMEngineZetsu } DMEngine;
#define kMSBDQuitFromAppNote "com.besiktasliseba.macstatusbar.cmdquit"
#define kMSBDQuitYoursState  "com.besiktasliseba.macstatusbar.cmdquit.yours"
#define kMSBDQuitHIDQ 0x14
@interface UIWindow (DMPrivateEarly)
+ (NSArray *)allWindowsIncludingInternalWindows:(BOOL)internal onlyVisibleWindows:(BOOL)visible;
@end
@interface DMA5GripBox : UIView <UIGestureRecognizerDelegate>
@property (nonatomic, weak) UIView *handle;
- (void)watchHandle;
@end
#if DEBUG
@interface NSObject (DMShowResizeHandlesTouchCorners)
- (unsigned long long)allowedTouchResizeCorners;
@end
#endif
#define gNativeLayer (*MSBDNativeLayerPtr())
#define gNativeRotator (*MSBDNativeRotatorPtr())
#define gNativePinnedLayer (*MSBDNativePinnedLayerPtr())
#define gNativePinnedRotator (*MSBDNativePinnedRotatorPtr())
#define gNativeWindows (*MSBDNativeWindowsPtr())
#define gNativeActive (*MSBDNativeActivePtr())
#define gNativeAway (*MSBDNativeAwayPtr())
#define gDMNativeScrollTurn (*MSBDNativeScrollTurnPtr())
#define gDMNativePinnedScrollTurn (*MSBDNativePinnedScrollTurnPtr())
#define gDesktop (MSBDDesktopForDisplay(nil))
static inline id DMNativeLayerHitTest(UIWindow *self, SEL _cmd, CGPoint p, UIEvent *e) { return MSBDNativeLayerHitTest(self, _cmd, p, e); }
static inline DMNativeWindow *DMNativeActiveApp(void) { return MSBDNativeActiveApp(); }
static inline void DMNativeSetActive(DMNativeWindow *w) { MSBDNativeSetActive(w); }
static inline UIWindow *DMNativeWindowTaking(CGPoint p, CGFloat aboveLevel) { return MSBDNativeWindowTaking(p, aboveLevel); }
static inline DMNativeWindow *DMNativeWindowAtScreenPoint(CGPoint p) { return MSBDNativeWindowAtScreenPoint(p); }
static inline DMNativeWindow *DMNativeWindowForTouch(UITouch *t, BOOL *onChrome) { return MSBDNativeWindowForTouch(t, onChrome); }
static inline BOOL DMPointOnOwnKeyboard(CGPoint p) { return MSBDNativePointOnOwnKeyboard(p); }
static inline void DMNativeNotePress(UIEvent *e) { MSBDNativeNotePress(e); }
static inline void DMNativeTouchBegan(UITouch *t) { MSBDNativeTouchBegan(t); }
static inline CGRect DMNativeDesktop(void) { return MSBDNativeDesktop(); }
static inline BOOL DMNativeHandlePress(UIPress *p) { return MSBDNativeHandlePress(p); }
static inline BOOL DMDesktopTypingTouch(UITouch *t, BOOL *onGrip) { return MSBDDesktopTypingTouch(t, onGrip); }
static inline BOOL DMDesktopOwnKeyboard(void) { return MSBDDesktopOwnKeyboard(); }
#if DEBUG
#define DMCtorSkip(step) MSBDCtorSkip(step)
#else
#define DMCtorSkip(step) 0
#endif
#endif

MSBD_INTERNAL BOOL MSBDInputCore_DMButtonPointerEffects(void);
MSBD_INTERNAL BOOL (*MSBDInputCore_gSMKeyboardShown_ref(void));
MSBD_INTERNAL CGRect (*MSBDInputCore_gSMKeyboardFrame_ref(void));
MSBD_INTERNAL NSMutableSet<NSString *> * __strong (*MSBDInputCore_gSMBehindDock_ref(void));
MSBD_INTERNAL void MSBDInputCore_DMGateTimer(NSTimer *t);
MSBD_INTERNAL BOOL (*MSBDInputCore_gStockBar_ref(void));
MSBD_INTERNAL BOOL MSBDInputCore_DMStockBarPending(void);
MSBD_INTERNAL MSBDKCYoursSet (*MSBDInputCore_gKCYours_ref(void));
MSBD_INTERNAL id MSBDInputCore_DMCall(id obj, NSString *name);
MSBD_INTERNAL id MSBDInputCore_DMSBManager(const char *cls);
MSBD_INTERNAL NSString *MSBDInputCore_DMBoolStr(id obj, NSString *name);
MSBD_INTERNAL BOOL MSBDInputCore_DMControlCenterActive(void);
MSBD_INTERNAL BOOL MSBDInputCore_DMGARefuses(NSString *what);
MSBD_INTERNAL void MSBDInputCore_DMOpenURL(NSString *urlString, NSString *tag);
MSBD_INTERNAL BOOL MSBDInputCore_DMAppNeedsFullScreen(NSString *bundleID);
MSBD_INTERNAL id MSBDInputCore_DMSwitcherController(void);
MSBD_INTERNAL bool MSBDInputCore_MSBDQuitCmdQMatches(long keyCode, const char *charsIgnoreMods, unsigned long long modifierFlags, bool customTakesCmdQ, bool isRecording);
MSBD_INTERNAL bool MSBDInputCore_MSBDQuitAppKeepsCmdQ(const char *bundleID);
MSBD_INTERNAL BOOL MSBDWin_DMWindowingIsOff(void);   // (MSBDWindowCore.x)
MSBD_INTERNAL uint64_t MSBDInputCore_MSBDQuitStateWord(bool macBarListening, bool customTakesCmdQ);
MSBD_INTERNAL void MSBDInputCore_DMForceQuit(SBApplication *app);
MSBD_INTERNAL SBApplication *MSBDQuitAppInUse(SBApplication *front);   // (MSBDForceQuit.x: in Split View the app with the keyboard)
MSBD_INTERNAL SBApplication *MSBDInputCore_DMFrontApp(void);
MSBD_INTERNAL BOOL MSBDInputCore_DMHomeIsOurs(void);
MSBD_INTERNAL BOOL MSBDInputCore_DMHomeFromKeys(void);
MSBD_INTERNAL void MSBDInputCore_DMMinimize(void);
MSBD_INTERNAL NSString * __strong (*MSBDInputCore_gEnginePref_ref(void));
MSBD_INTERNAL int (*MSBDInputCore_gAerialFlavor_ref(void));
MSBD_INTERNAL BOOL MSBDInputCore_DMSBIsBarWindowName(NSString *name);
MSBD_INTERNAL BOOL MSBDInputCore_DMAerialInstalled(void);
MSBD_INTERNAL BOOL MSBDInputCore_DMAerialToggleOn(void);
MSBD_INTERNAL DMEngine MSBDInputCore_DMActiveEngine(void);
MSBD_INTERNAL NSString *MSBDInputCore_DMSMNormEncoding(const char *e);
MSBD_INTERNAL NSString *MSBDInputCore_DMSMSigOfMethod(Method m);
MSBD_INTERNAL long long MSBDInputCore_DMSMAttrTimeOr(id attrs, long long dflt);
MSBD_INTERNAL NSArray *MSBDInputCore_DMSMRecentStages(void);
MSBD_INTERNAL NSDictionary *MSBDInputCore_DMSMStageItemsMap(id stage);
MSBD_INTERNAL BOOL MSBDInputCore_DMSMGestureLive(void);
MSBD_INTERNAL int MSBDInputCore_DMSMLayoutGen(void);
MSBD_INTERNAL const CGFloat (*MSBDInputCore_kSM17MinWindowHeight_ref(void));
MSBD_INTERNAL BOOL MSBDInputCore_DMSMEngine(void);
MSBD_INTERNAL UIView *MSBDInputCore_DMFindMilkyWayWindow(NSString *bundleID);
MSBD_INTERNAL BOOL (*MSBDInputCore_gDockMenuOpen_ref(void));
MSBD_INTERNAL void MSBDInputCore_DMHomeFolderMovedOn(NSString *what);
MSBD_INTERNAL BOOL MSBDInputCore_DMWindowMinimized(UIView *window);
MSBD_INTERNAL CGFloat (*MSBDInputCore_gSoftKeyboardH_ref(void));
MSBD_INTERNAL BOOL MSBDInputCore_DMSwitcherVisible(void);
MSBD_INTERNAL NSMutableDictionary<NSString *, NSValue *> * __strong (*MSBDInputCore_gLastWindowFrames_ref(void));
MSBD_INTERNAL SBApplication *MSBDInputCore_DMAppForBundle(NSString *bundleID);
MSBD_INTERNAL UIWindow *MSBDInputCore_DMZetsuWindowFor(NSString *bundleID);
MSBD_INTERNAL const void * (*MSBDInputCore_kZetsuGripLKey_ref(void));
MSBD_INTERNAL const void * (*MSBDInputCore_kZetsuGripRKey_ref(void));
MSBD_INTERNAL SBApplication *MSBDInputCore_DMActiveApp(void);
MSBD_INTERNAL BOOL MSBDInputCore_DMLockUp(id mgr);
MSBD_INTERNAL NSArray<UIWindow *> *MSBDInputCore_DMAllWindows(void);
MSBD_INTERNAL NSArray<UIView *> *MSBDInputCore_DMAerialStages(void);
MSBD_INTERNAL BOOL MSBDInputCore_DMWindowWorkNeeded(void);
MSBD_INTERNAL id MSBDInputCore_DMStageValue(UIView *stage, NSArray<NSString *> *keys);
MSBD_INTERNAL NSString *MSBDInputCore_DMStageBundle(UIView *stage);
MSBD_INTERNAL BOOL MSBDInputCore_DMStageMinimized(UIView *stage);
MSBD_INTERNAL UIView *MSBDInputCore_DMStageForBundle(NSString *bundleID);
MSBD_INTERNAL BOOL (*MSBDInputCore_gMoveKeepsOrder_ref(void));
MSBD_INTERNAL void MSBDInputCore_DMAerialMoveStage(UIView *stage, CGRect target, void (^done)(void));
MSBD_INTERNAL BOOL MSBDInputCore_DMBehindDockHas(NSString *bundle);
MSBD_INTERNAL void MSBDInputCore_DMBehindDockPlacedByUs(UIView *v, NSString *why);
MSBD_INTERNAL CGSize MSBDInputCore_DMEngineWindowMin(void);
MSBD_INTERNAL NSMutableDictionary<NSString *, NSValue *> * __strong (*MSBDInputCore_gSMTurnPlaced_ref(void));
MSBD_INTERNAL int MSBDInputCore_DMDockSideNow(CGSize screen);
MSBD_INTERNAL CGRect MSBDInputCore_DMLayoutFrame(NSString *name);
MSBD_INTERNAL CGRect MSBDInputCore_DMLayoutFrameInArea(NSString *name, CGRect u, CGSize screen);
MSBD_INTERNAL BOOL (*MSBDInputCore_gWindowKeysOn_ref(void));
MSBD_INTERNAL int (*MSBDInputCore_gTitleDoubleTap_ref(void));
MSBD_INTERNAL void MSBDInputCore_DMFitGroupForget(NSString *bundleID);
MSBD_INTERNAL NSString *MSBDInputCore_DMSMWindowKeyOf(NSString *key);
MSBD_INTERNAL void MSBDInputCore_DMSMFitLetGo(NSString *key);
MSBD_INTERNAL BOOL (*MSBDInputCore_gPreferRememberedFrame_ref(void));
MSBD_INTERNAL char (*MSBDInputCore_kStageTurnPlacedKey_ref(void));
MSBD_INTERNAL BOOL MSBDInputCore_DMWorkspaceIdle(void);
MSBD_INTERNAL void MSBDInputCore_DMWindowLayout(NSString *name);
MSBD_INTERNAL const void * (*MSBDInputCore_kMWGripKey_ref(void));
MSBD_INTERNAL const void * (*MSBDInputCore_kStageGripBLKey_ref(void));
MSBD_INTERNAL const void * (*MSBDInputCore_kStageGripBRKey_ref(void));
MSBD_INTERNAL const void * (*MSBDInputCore_kStageClosingKey_ref(void));
MSBD_INTERNAL const void * (*MSBDInputCore_kStageEnteringKey_ref(void));
MSBD_INTERNAL BOOL MSBDInputCore_DMLayoutNotesHeld(void);
MSBD_INTERNAL BOOL MSBDInputCore_DMHardwareKeyboardAttached(void);
MSBD_INTERNAL CGPoint MSBDInputCore_DMScreenToNative(CGPoint s, long orientation, CGSize native);
MSBD_INTERNAL NSString *MSBDInputCore_DMIconViewApp(id iconView);
MSBD_INTERNAL UIView * __strong (*MSBDInputCore_gOverlay_ref(void));
MSBD_INTERNAL UIWindow * __strong (*MSBDInputCore_gMenuWindow_ref(void));
MSBD_INTERNAL _Atomic int (*MSBDInputCore_gDMMenuScrollTurn_ref(void));
MSBD_INTERNAL BOOL MSBDInputCore_DMOverlayEscape(UIWindow *inWindow);
MSBD_INTERNAL long MSBDInputCore_DMRealInterfaceOrientation(void);
MSBD_INTERNAL void MSBDInputCore_DMOpenApp(NSString *bundleID);
#if DEBUG
MSBD_INTERNAL NSUInteger MSBDInputCore_DMUnpinnedVisibleWindowCount(void);
MSBD_INTERNAL NSUInteger MSBDInputCore_DMNativeUnpinnedVisibleWindowCount(void);
#endif
MSBD_INTERNAL void MSBDInputCore_DMMinimizeAllForHome(void);
MSBD_INTERNAL void MSBDInputCore_DMMinimizeNativeWindowsForHome(void);
MSBD_INTERNAL BOOL (*MSBDInputCore_gBlockPointerPull_ref(void));
MSBD_INTERNAL const void * (*MSBDInputCore_kA5GripBLKey_ref(void));
MSBD_INTERNAL const void * (*MSBDInputCore_kA5GripBRKey_ref(void));
MSBD_INTERNAL CGPoint *MSBDInputCore_DMA5CornerOffsetAt(UIView *stage);
MSBD_INTERNAL CGRect *MSBDInputCore_DMA5ResizeStartAt(UIView *stage);
MSBD_INTERNAL char (*MSBDInputCore_kA5MinWatchedKey_ref(void));
MSBD_INTERNAL void MSBDInputCore_DMA5HoldStageAt(UIView *stage, CGRect target, CFTimeInterval until);
MSBD_INTERNAL BOOL MSBDInputCore_DMBeingSwitchedOff(void);
MSBD_INTERNAL BOOL MSBDInputCore_DMCoverSheetShown(void);
MSBD_INTERNAL void MSBDInputCore_DMAutoHideRefreshTimerIfStarted(void);
MSBD_INTERNAL BOOL MSBDInputCore_DMAutoHideActive(void);
MSBD_INTERNAL void MSBDInputCore_DMAutoHideTVSystemHover(UIHoverGestureRecognizer *g, BOOL inside);
MSBD_INTERNAL void MSBDInputCore_DMAutoHideTVPointerOnIPad(void);
MSBD_INTERNAL BOOL MSBDInputCore_DMAutoHideHandlePointerPull(void);
MSBD_INTERNAL void MSBDInputCore_DMAutoHideIPadHover(CGPoint n, BOOL inside);
MSBD_INTERNAL id MSBDInputCore_DMSMStageOf(NSString *key);
MSBD_INTERNAL NSString *MSBDInputCore_DMSMItemKey(id item);
MSBD_INTERNAL id MSBDInputCore_DMSMItemFor(id stage, NSString *key, id *attrsOut);
MSBD_INTERNAL BOOL MSBDInputCore_DMSMAttrsFullScreen(id attrs);
MSBD_INTERNAL BOOL MSBDInputCore_DMSMTitleBarDragTouch(id manager, UIGestureRecognizer *g, UITouch *t);
MSBD_INTERNAL NSArray<NSString *> *MSBDInputCore_DMSMWindowKeys(void);
MSBD_INTERNAL id MSBDInputCore_DMSMWorkingStage(void);
MSBD_INTERNAL NSDictionary<NSString *, NSValue *> *MSBDInputCore_DMSMOpenWindowFrames(void);
MSBD_INTERNAL CGRect MSBDInputCore_DMSMUsableAreaForStage(id stage, CGSize *screenOut);
MSBD_INTERNAL CGRect MSBDInputCore_DMSMLayoutFrameIn(NSString *name, CGRect u, CGSize screen);
MSBD_INTERNAL BOOL MSBDInputCore_DMSMApplyLayoutsIn(NSDictionary<NSString *, NSString *> *bundleToLayout, id stage);
MSBD_INTERNAL BOOL MSBDInputCore_DMSMApplyPlacesIn(NSDictionary<NSString *, id> *bundleToLayout, id stage);
MSBD_INTERNAL BOOL MSBDInputCore_DMSMTurnSettling(void);
MSBD_INTERNAL BOOL MSBDInputCore_DMSMFree(void);
MSBD_INTERNAL BOOL MSBDInputCore_DMSMWindowDragLeavesTouch(id manager, UIGestureRecognizer *g, UITouch *t);
MSBD_INTERNAL BOOL MSBDInputCore_DMSMDockOwnsKeyboard(void);
MSBD_INTERNAL void MSBDInputCore_DMSMMinimizeUnpinnedForHome(NSString *why);
MSBD_INTERNAL BOOL MSBDInputCore_DMSMHomeStateOf(id state, long long *env, id *stage);
MSBD_INTERNAL BOOL MSBDInputCore_DMSMHomeUILocked(void);
MSBD_INTERNAL id MSBDInputCore_DMSMHomeSwitcherController(void);
MSBD_INTERNAL id MSBDInputCore_DMSMHomeCurrentState(void);
MSBD_INTERNAL BOOL MSBDInputCore_DMBarRevealPointerPull(void);

#ifdef MSBD_INPUT_MODULE_TU
#define DMButtonPointerEffects MSBDInputCore_DMButtonPointerEffects
#define gSMKeyboardShown (*MSBDInputCore_gSMKeyboardShown_ref())
#define gSMKeyboardFrame (*MSBDInputCore_gSMKeyboardFrame_ref())
#define gSMBehindDock (*MSBDInputCore_gSMBehindDock_ref())
#define DMGateTimer MSBDInputCore_DMGateTimer
#define gStockBar (*MSBDInputCore_gStockBar_ref())
#define DMStockBarPending MSBDInputCore_DMStockBarPending
#define gKCYours (*MSBDInputCore_gKCYours_ref())
#define DMCall MSBDInputCore_DMCall
#define DMSBManager MSBDInputCore_DMSBManager
#define DMBoolStr MSBDInputCore_DMBoolStr
#define DMControlCenterActive MSBDInputCore_DMControlCenterActive
#define DMGARefuses MSBDInputCore_DMGARefuses
#define DMOpenURL MSBDInputCore_DMOpenURL
#define DMAppNeedsFullScreen MSBDInputCore_DMAppNeedsFullScreen
#define DMSwitcherController MSBDInputCore_DMSwitcherController
#define MSBDQuitCmdQMatches MSBDInputCore_MSBDQuitCmdQMatches
#define MSBDQuitAppKeepsCmdQ MSBDInputCore_MSBDQuitAppKeepsCmdQ
#define MSBDQuitStateWord MSBDInputCore_MSBDQuitStateWord
#define DMForceQuit MSBDInputCore_DMForceQuit
#define DMFrontApp MSBDInputCore_DMFrontApp
#define DMHomeIsOurs MSBDInputCore_DMHomeIsOurs
#define DMHomeFromKeys MSBDInputCore_DMHomeFromKeys
#define DMMinimize MSBDInputCore_DMMinimize
#define gEnginePref (*MSBDInputCore_gEnginePref_ref())
#define gAerialFlavor (*MSBDInputCore_gAerialFlavor_ref())
#define DMSBIsBarWindowName MSBDInputCore_DMSBIsBarWindowName
#define DMAerialInstalled MSBDInputCore_DMAerialInstalled
#define DMAerialToggleOn MSBDInputCore_DMAerialToggleOn
#define DMActiveEngine MSBDInputCore_DMActiveEngine
#define DMSMNormEncoding MSBDInputCore_DMSMNormEncoding
#define DMSMSigOfMethod MSBDInputCore_DMSMSigOfMethod
#define DMSMAttrTimeOr MSBDInputCore_DMSMAttrTimeOr
#define DMSMRecentStages MSBDInputCore_DMSMRecentStages
#define DMSMStageItemsMap MSBDInputCore_DMSMStageItemsMap
#define DMSMGestureLive MSBDInputCore_DMSMGestureLive
#define DMSMLayoutGen MSBDInputCore_DMSMLayoutGen
#define kSM17MinWindowHeight (*MSBDInputCore_kSM17MinWindowHeight_ref())
#define DMSMEngine MSBDInputCore_DMSMEngine
#define DMFindMilkyWayWindow MSBDInputCore_DMFindMilkyWayWindow
#define gDockMenuOpen (*MSBDInputCore_gDockMenuOpen_ref())
#define DMHomeFolderMovedOn MSBDInputCore_DMHomeFolderMovedOn
#define DMWindowMinimized MSBDInputCore_DMWindowMinimized
#define gSoftKeyboardH (*MSBDInputCore_gSoftKeyboardH_ref())
#define DMSwitcherVisible MSBDInputCore_DMSwitcherVisible
#define gLastWindowFrames (*MSBDInputCore_gLastWindowFrames_ref())
#define DMAppForBundle MSBDInputCore_DMAppForBundle
#define DMZetsuWindowFor MSBDInputCore_DMZetsuWindowFor
#define kZetsuGripLKey (*MSBDInputCore_kZetsuGripLKey_ref())
#define kZetsuGripRKey (*MSBDInputCore_kZetsuGripRKey_ref())
#define DMActiveApp MSBDInputCore_DMActiveApp
#define DMLockUp MSBDInputCore_DMLockUp
#define DMAllWindows MSBDInputCore_DMAllWindows
#define DMAerialStages MSBDInputCore_DMAerialStages
#define DMWindowWorkNeeded MSBDInputCore_DMWindowWorkNeeded
#define DMStageValue MSBDInputCore_DMStageValue
#define DMStageBundle MSBDInputCore_DMStageBundle
#define DMStageMinimized MSBDInputCore_DMStageMinimized
#define DMStageForBundle MSBDInputCore_DMStageForBundle
#define gMoveKeepsOrder (*MSBDInputCore_gMoveKeepsOrder_ref())
#define DMAerialMoveStage MSBDInputCore_DMAerialMoveStage
#define DMBehindDockHas MSBDInputCore_DMBehindDockHas
#define DMBehindDockPlacedByUs MSBDInputCore_DMBehindDockPlacedByUs
#define DMEngineWindowMin MSBDInputCore_DMEngineWindowMin
#define gSMTurnPlaced (*MSBDInputCore_gSMTurnPlaced_ref())
#define DMDockSideNow MSBDInputCore_DMDockSideNow
#define DMLayoutFrame MSBDInputCore_DMLayoutFrame
#define DMLayoutFrameInArea MSBDInputCore_DMLayoutFrameInArea
#define gWindowKeysOn (*MSBDInputCore_gWindowKeysOn_ref())
#define gTitleDoubleTap (*MSBDInputCore_gTitleDoubleTap_ref())
#define DMFitGroupForget MSBDInputCore_DMFitGroupForget
#define DMSMWindowKeyOf MSBDInputCore_DMSMWindowKeyOf
#define DMSMFitLetGo MSBDInputCore_DMSMFitLetGo
#define gPreferRememberedFrame (*MSBDInputCore_gPreferRememberedFrame_ref())
#define kStageTurnPlacedKey (*MSBDInputCore_kStageTurnPlacedKey_ref())
#define DMWorkspaceIdle MSBDInputCore_DMWorkspaceIdle
#define DMWindowLayout MSBDInputCore_DMWindowLayout
#define kMWGripKey (*MSBDInputCore_kMWGripKey_ref())
#define kStageGripBLKey (*MSBDInputCore_kStageGripBLKey_ref())
#define kStageGripBRKey (*MSBDInputCore_kStageGripBRKey_ref())
#define kStageClosingKey (*MSBDInputCore_kStageClosingKey_ref())
#define kStageEnteringKey (*MSBDInputCore_kStageEnteringKey_ref())
#define DMLayoutNotesHeld MSBDInputCore_DMLayoutNotesHeld
#define DMHardwareKeyboardAttached MSBDInputCore_DMHardwareKeyboardAttached
#define DMScreenToNative MSBDInputCore_DMScreenToNative
#define DMIconViewApp MSBDInputCore_DMIconViewApp
#define gOverlay (*MSBDInputCore_gOverlay_ref())
#define gMenuWindow (*MSBDInputCore_gMenuWindow_ref())
#define gDMMenuScrollTurn (*MSBDInputCore_gDMMenuScrollTurn_ref())
#define DMOverlayEscape MSBDInputCore_DMOverlayEscape
#define DMRealInterfaceOrientation MSBDInputCore_DMRealInterfaceOrientation
#define DMOpenApp MSBDInputCore_DMOpenApp
#if DEBUG
#define DMUnpinnedVisibleWindowCount MSBDInputCore_DMUnpinnedVisibleWindowCount
#define DMNativeUnpinnedVisibleWindowCount MSBDInputCore_DMNativeUnpinnedVisibleWindowCount
#else
#define DMUnpinnedVisibleWindowCount() ((NSUInteger)0)
#define DMNativeUnpinnedVisibleWindowCount() ((NSUInteger)0)
#endif
#define DMMinimizeAllForHome MSBDInputCore_DMMinimizeAllForHome
#define DMMinimizeNativeWindowsForHome MSBDInputCore_DMMinimizeNativeWindowsForHome
#define gBlockPointerPull (*MSBDInputCore_gBlockPointerPull_ref())
#define kA5GripBLKey (*MSBDInputCore_kA5GripBLKey_ref())
#define kA5GripBRKey (*MSBDInputCore_kA5GripBRKey_ref())
#define DMA5CornerOffsetAt MSBDInputCore_DMA5CornerOffsetAt
#define DMA5ResizeStartAt MSBDInputCore_DMA5ResizeStartAt
#define kA5MinWatchedKey (*MSBDInputCore_kA5MinWatchedKey_ref())
#define DMA5HoldStageAt MSBDInputCore_DMA5HoldStageAt
#define DMBeingSwitchedOff MSBDInputCore_DMBeingSwitchedOff
#define DMCoverSheetShown MSBDInputCore_DMCoverSheetShown
#define DMAutoHideRefreshTimerIfStarted MSBDInputCore_DMAutoHideRefreshTimerIfStarted
#define DMAutoHideActive MSBDInputCore_DMAutoHideActive
#define DMAutoHideTVSystemHover MSBDInputCore_DMAutoHideTVSystemHover
#define DMAutoHideTVPointerOnIPad MSBDInputCore_DMAutoHideTVPointerOnIPad
#define DMAutoHideHandlePointerPull MSBDInputCore_DMAutoHideHandlePointerPull
#define DMAutoHideIPadHover MSBDInputCore_DMAutoHideIPadHover
#define DMSMStageOf MSBDInputCore_DMSMStageOf
#define DMSMItemKey MSBDInputCore_DMSMItemKey
#define DMSMItemFor MSBDInputCore_DMSMItemFor
#define DMSMAttrsFullScreen MSBDInputCore_DMSMAttrsFullScreen
#define DMSMTitleBarDragTouch MSBDInputCore_DMSMTitleBarDragTouch
#define DMSMWindowKeys MSBDInputCore_DMSMWindowKeys
#define DMSMWorkingStage MSBDInputCore_DMSMWorkingStage
#define DMSMOpenWindowFrames MSBDInputCore_DMSMOpenWindowFrames
#define DMSMUsableAreaForStage MSBDInputCore_DMSMUsableAreaForStage
#define DMSMLayoutFrameIn MSBDInputCore_DMSMLayoutFrameIn
#define DMSMApplyLayoutsIn MSBDInputCore_DMSMApplyLayoutsIn
#define DMSMApplyPlacesIn MSBDInputCore_DMSMApplyPlacesIn
#define DMSMTurnSettling MSBDInputCore_DMSMTurnSettling
#define DMSMFree MSBDInputCore_DMSMFree
#define DMSMWindowDragLeavesTouch MSBDInputCore_DMSMWindowDragLeavesTouch
#define DMSMDockOwnsKeyboard MSBDInputCore_DMSMDockOwnsKeyboard
#define DMSMMinimizeUnpinnedForHome MSBDInputCore_DMSMMinimizeUnpinnedForHome
#define DMSMHomeStateOf MSBDInputCore_DMSMHomeStateOf
#define DMSMHomeUILocked MSBDInputCore_DMSMHomeUILocked
#define DMSMHomeSwitcherController MSBDInputCore_DMSMHomeSwitcherController
#define DMSMHomeCurrentState MSBDInputCore_DMSMHomeCurrentState
#define DMBarRevealPointerPull MSBDInputCore_DMBarRevealPointerPull
BOOL gRestoringWindowsFlag(void);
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
