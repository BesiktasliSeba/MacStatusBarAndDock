// MSBDWindowCore.h -- the window core module's interface to MacStatusBarCore (Wave 2 M07: MSBDWindowCore.x).
// Each module function or static the core uses is reached through a hidden trampoline (MSBDWin_<name>, at the end of MSBDWindowCore.x);
// in the core TU the macros below keep the moved code's exact names.
// (behaviour-preserving mechanical move, Wave 2 M07)
#pragma once
#include "SBLaunchRule.h"
#include "../common/PrewarmDefault.h"
#include "../common/QuitPurge.h"
#include "../common/TapRule.h"
#if DEBUG   // (the debug bridge, MSBDDebugBridgeImpl.h, still calls some of these from StatusBar.x; the rest serve the moved code)
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunused-function"
#include "AerialResolve.h"
#pragma clang diagnostic pop
#endif
#ifndef MSBD_DMENGINE_DECLARED
#define MSBD_DMENGINE_DECLARED 1
typedef enum { DMEngineNone = 0, DMEngineMilkyWay, DMEngineAerial, DMEngineZetsu } DMEngine;   // (from StatusBar.x: the window engines, read by both units)
#endif
@class AXWindowView, DMDrawnWatch, DMLightGroup, DMRow, DMWeakScene, SBApplication;
@class FBScene;
MSBD_INTERNAL void (**MSBDWin_logos_orig_FBScene_updateSettings_withTransitionContext_ref(void))(__unsafe_unretained FBScene *const, SEL, id, id);   // (the %orig of the FBScene hook, MSBDWindowCore.x)
#ifndef MSBD_WINDOW_CORE_TU
#define _logos_orig$_ungrouped$FBScene$updateSettings$withTransitionContext$ (*MSBDWin_logos_orig_FBScene_updateSettings_withTransitionContext_ref())
@class DMBlockLink, DMDrawnWatch, DMLightCell, DMLightGroup, DMLights, DMWeakScene, FBScene, _UIStatusBarForegroundView;
@interface DMLightGroup : NSObject
@property (nonatomic, weak) UIView *container;
@property (nonatomic, strong) NSArray<UIView *> *dots;
@property (nonatomic, copy) NSString *(^bundle)(void);   // nil: always active
@property (nonatomic) BOOL lit;
- (void)apply;
- (void)down;
- (void)up;
- (void)hover:(UIHoverGestureRecognizer *)g;
@end
@interface DMBlockLink : NSObject   // a CADisplayLink that calls a block on every display frame until it returns NO (debug triggers)
@property (nonatomic, copy) BOOL (^block)(void);
@property (nonatomic, strong) CADisplayLink *link;
- (void)start;
@end
@interface UIWindow (DMPrivateEarly)
+ (NSArray *)allWindowsIncludingInternalWindows:(BOOL)internal onlyVisibleWindows:(BOOL)visible;
@end
@interface FBScene : NSObject
@end
@interface DMWeakScene : NSObject
@property (nonatomic, weak) id scene;
@end
@interface DMDrawnWatch : NSObject
@property (nonatomic, copy) NSString *bundleID;
@property (nonatomic, copy) void (^done)(BOOL ready);
@property (nonatomic, strong) CADisplayLink *link;
@property (nonatomic) CFTimeInterval began, deadline;
@property (nonatomic) long long lastState;
@property (nonatomic) BOOL needFront;
@end
void DMWhenAppDrawn(NSString *bundleID, BOOL needFront, double timeout, void (^done)(BOOL ready));
long DMWantedSceneOrientationForBundle(NSString *bundleID, long current);
BOOL gMoveKeepsOrderFlag(void);
void DMSetMoveKeepsOrder(BOOL keep);
UIColor *DMIconAccent(NSString *bundleID);
extern BOOL gFitClosureCheckDue;
void DMFitWatchSyncExtern(void);
void DMOutsideTouch(void);
BOOL gRestoringWindowsFlag(void);
BOOL gWindowSaveOnFlag(void);
BOOL DMRestoreWantsHidden(NSString *bundleID);
void DMNoteOpenedBeforeRestore(NSString *bundleID);
BOOL DMSwallowZetsuRelaunch(NSString *bundleID, const char *engine);
const char *DMSBLaunchEngineFrom(void *caller);
BOOL DMSBLaunchOpensWindow(NSString *bundleID, BOOL suspended, const char *engine);
extern NSMutableSet<NSString *> *gZetsuWarmStartApps;
void DMZetsuWarmStart(NSString *bundleID, NSString *why);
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
#endif

MSBD_INTERNAL void MSBDWindowCoreMainHooksInit(void);
MSBD_INTERNAL void MSBDWin_EngineMedusaInit(void);
MSBD_INTERNAL void MSBDWin_EngineDockTurnInit(void);
MSBD_INTERNAL void MSBDWin_SceneFollowInit(void);
MSBD_INTERNAL void MSBDWin_WindowingOffInit(void);
MSBD_INTERNAL void MSBDWin_SceneMonitorGuardInit(void);
MSBD_INTERNAL BOOL MSBDWin_DMA5MaskOld(void);
MSBD_INTERNAL NSString *MSBDWin_DMActiveBundleForLights(void);
MSBD_INTERNAL DMEngine MSBDWin_DMActiveEngine(void);
MSBD_INTERNAL void MSBDWin_DMAerial5SyncState(UIView *stage, CGRect frame);
MSBD_INTERNAL BOOL MSBDWin_DMAerialAskedPlaceTake(NSString *bundle, CGRect *frame);
MSBD_INTERNAL BOOL MSBDWin_DMAerialBuildTested(void);
MSBD_INTERNAL void MSBDWin_DMAerialClose(NSString *bundleID);
MSBD_INTERNAL void MSBDWin_DMAerialGestureAfter(UIView *stage, UIGestureRecognizer *g, BOOL wasPan);
MSBD_INTERNAL BOOL MSBDWin_DMAerialGreenOpensNew(NSString *bundle);
MSBD_INTERNAL void MSBDWin_DMAerialHandStart(UIView *stage, UIGestureRecognizer *g);
MSBD_INTERNAL NSString *MSBDWin_DMAerialImageUUID(void);
#if DEBUG
MSBD_INTERNAL UIView *MSBDWin_DMAerialKeyboardHostIn(UIWindow *w);
#endif
MSBD_INTERNAL void MSBDWin_DMAerialKeyboardOut(NSString *why);
MSBD_INTERNAL void MSBDWin_DMAerialLockedNote(UIView *stage);
MSBD_INTERNAL void MSBDWin_DMAerialMinimizeBody(UIView *stage);
MSBD_INTERNAL void MSBDWin_DMAerialMoveStage(UIView *stage, CGRect target, void (^done)(void));
MSBD_INTERNAL BOOL MSBDWin_DMAerialPanBefore(UIView *stage, UIPanGestureRecognizer *g);
MSBD_INTERNAL BOOL MSBDWin_DMAerialResolveObfuscated(NSMutableArray<NSString *> *missing);
MSBD_INTERNAL SEL MSBDWin_DMAerialSel(NSString *name);
MSBD_INTERNAL NSArray<UIView *> *MSBDWin_DMAerialStages(void);
MSBD_INTERNAL NSArray<UIView *> *MSBDWin_DMAerialStagesAll(void);
MSBD_INTERNAL NSArray<UIWindow *> *MSBDWin_DMAllWindows(void);
MSBD_INTERNAL SBApplication *MSBDWin_DMAppForBundle(NSString *bundleID);
MSBD_INTERNAL UIImage *MSBDWin_DMAppIcon(NSString *bundleID);
MSBD_INTERNAL int MSBDWin_DMAppPid(NSString *bundleID);
MSBD_INTERNAL BOOL MSBDWin_DMAppQuitRecently(NSString *b);
MSBD_INTERNAL int MSBDWin_DMAppSizeOf(NSString *bundle);
MSBD_INTERNAL void MSBDWin_DMAppSizesLoad(void);
#if DEBUG
MSBD_INTERNAL BOOL MSBDWin_DMAppSizesSkipped(void);
#endif
MSBD_INTERNAL BOOL MSBDWin_DMAppSupportsMultipleScenes(NSString *bundleID);
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMApplyHalfQuarterSwap(UIView *half, NSString *halfSlot, UIView *quarter, NSString *quarterSlot);
#endif
MSBD_INTERNAL void MSBDWin_DMAssignDefaultSlots(void);
MSBD_INTERNAL void MSBDWin_DMAssignTilesKeepingPlaces(NSString *fresh);
MSBD_INTERNAL void MSBDWin_DMAttachOutsideTaps(void);
MSBD_INTERNAL void MSBDWin_DMAttachWindowFocus(UIView *window);
MSBD_INTERNAL BOOL MSBDWin_DMBehindDockHas(NSString *bundle);
MSBD_INTERNAL void MSBDWin_DMBehindDockMoveEnded(UIView *st);
MSBD_INTERNAL void MSBDWin_DMBehindDockPlacedByUs(UIView *v, NSString *why);
MSBD_INTERNAL void MSBDWin_DMBehindDockSet(NSString *bundle, BOOL behind, NSString *why);
MSBD_INTERNAL CGRect MSBDWin_DMBehindDockTurnArea(NSString *bundle, CGRect usable);
MSBD_INTERNAL BOOL MSBDWin_DMBoolIvar(id obj, const char *name, BOOL *found);
MSBD_INTERNAL NSString *MSBDWin_DMBundleOfSceneID(id scene);
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMCPUSample(double seconds);
#endif
MSBD_INTERNAL NSString *MSBDWin_DMCardWindowApp(id container);
MSBD_INTERNAL CGFloat MSBDWin_DMCenterTopFor(CGSize screen);
MSBD_INTERNAL void MSBDWin_DMCloseMenuIfOrientationStale(void);
MSBD_INTERNAL BOOL MSBDWin_DMCloseStockSwitcher(void);
MSBD_INTERNAL void MSBDWin_DMCollectClassNames(UIView *v, int depth, NSMutableArray *out);
MSBD_INTERNAL void MSBDWin_DMCornerGrabApply(BOOL on);
MSBD_INTERNAL void MSBDWin_DMCoverSheetPutAway(NSString *bundleID);
MSBD_INTERNAL NSArray<NSString *> *MSBDWin_DMDefaultSlotNames(NSUInteger n);
MSBD_INTERNAL void MSBDWin_DMDeliverURLToWindow(NSString *bundleID, NSURL *url, int attempt);
MSBD_INTERNAL void MSBDWin_DMDismissLibraryForWindow(NSString *bundleID);
MSBD_INTERNAL void MSBDWin_DMDismissSpotlightSoon(void);
MSBD_INTERNAL BOOL MSBDWin_DMDockAutoHideAnyTakenOn(void);
MSBD_INTERNAL void MSBDWin_DMDockAutoHideDisplaysFollow(int ipadWant, NSString *why);
MSBD_INTERNAL void MSBDWin_DMDockAutoHideForgetDisplays(void);
MSBD_INTERNAL BOOL MSBDWin_DMDockAutoHideLive(BOOL *loaded);
MSBD_INTERNAL void MSBDWin_DMDockAutoHideSMPass(void);
MSBD_INTERNAL void MSBDWin_DMDockAutoHideSMTick(BOOL smOn);
MSBD_INTERNAL int MSBDWin_DMDockAutoHideStoredOn(void);
MSBD_INTERNAL void MSBDWin_DMDockAutoHideSyncSM(NSString *why);
MSBD_INTERNAL BOOL MSBDWin_DMDockAutoHides(void);
MSBD_INTERNAL BOOL MSBDWin_DMDockAutoHidesForIdentity(id identity);
MSBD_INTERNAL BOOL MSBDWin_DMDockAutoHidesOn(UIScreen *s);
MSBD_INTERNAL BOOL MSBDWin_DMDockAutoHidesOnSize(CGSize size);
MSBD_INTERNAL CGFloat MSBDWin_DMDockCenterX(void);
MSBD_INTERNAL BOOL MSBDWin_DMDockOnScreen(void);
MSBD_INTERNAL void MSBDWin_DMDockPositionMoved(NSDictionary<NSString *, NSString *> *layouts);
MSBD_INTERNAL int MSBDWin_DMDockPositionRead(void);
MSBD_INTERNAL BOOL MSBDWin_DMDockRoomChangedSinceSave(void);
MSBD_INTERNAL int MSBDWin_DMDockRoomNow(void);
MSBD_INTERNAL int MSBDWin_DMDockRoomSaved(void);
MSBD_INTERNAL CGRect MSBDWin_DMDockSideDesktopOf(CGSize shape, int side);
MSBD_INTERNAL CGRect MSBDWin_DMDockSideKept(CGRect window, unsigned how);
MSBD_INTERNAL int MSBDWin_DMDockSideNow(CGSize screen);
#if DEBUG
MSBD_INTERNAL double MSBDWin_DMDockSideStripNow(CGSize screen, int side);
#endif
MSBD_INTERNAL void MSBDWin_DMEnforceStageFrame(UIView *stage, NSString *why);
MSBD_INTERNAL BOOL MSBDWin_DMEngineBuildTested(NSString *lib);
MSBD_INTERNAL void MSBDWin_DMEngineRaise(UIView *stage, NSString *why);
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMFakeResize(CGFloat dx, CGFloat dy);
#endif
MSBD_INTERNAL BOOL MSBDWin_DMFitEnabled(void);
MSBD_INTERNAL void MSBDWin_DMFitGroupForget(NSString *bundleID);
MSBD_INTERNAL CGRect MSBDWin_DMFitInto(CGRect f, CGRect usable);
MSBD_INTERNAL BOOL MSBDWin_DMFitKeepsTile(UIView *s);
MSBD_INTERNAL NSMutableArray<NSString *> *MSBDWin_DMFitLeftAtCloseUp(NSArray<NSString *> *candidates);
MSBD_INTERNAL void MSBDWin_DMFitWatchSync(void);
MSBD_INTERNAL uint64_t MSBDWin_DMFootprintBytes(int pid);
MSBD_INTERNAL void MSBDWin_DMForceQuit(SBApplication *app);
MSBD_INTERNAL void MSBDWin_DMForceQuitAll(void);
MSBD_INTERNAL void MSBDWin_DMForceQuitBundle(NSString *bundleID);
MSBD_INTERNAL SBApplication *MSBDWin_DMFrontApp(void);
MSBD_INTERNAL id MSBDWin_DMFrontBoardSceneForBundle(NSString *bundleID);
MSBD_INTERNAL BOOL MSBDWin_DMFrontWindowTakesKeysNow(NSString *why);
MSBD_INTERNAL void MSBDWin_DMGALightsContainerInert(UIView *c, BOOL inert);
#if DEBUG
MSBD_INTERNAL BOOL MSBDWin_DMHalfQuarterPlan(UIView **halfStage, NSString **halfSlot, NSArray<UIView *> **quarterStages, NSArray<NSString *> **quarterSlots);
#endif
MSBD_INTERNAL BOOL MSBDWin_DMHardwareKeyboardAttached(void);
MSBD_INTERNAL BOOL MSBDWin_DMHasWindowFor(NSString *bundleID);
MSBD_INTERNAL BOOL MSBDWin_DMHomeAdaptMinimizes(int *pointer);
MSBD_INTERNAL void MSBDWin_DMHomeAwayHookDismissTap(void);
MSBD_INTERNAL void MSBDWin_DMHomeAwayHookKeys(void);
MSBD_INTERNAL void MSBDWin_DMHomeAwayLift(void);
MSBD_INTERNAL void MSBDWin_DMHomeAwayPress(BOOL handled, BOOL coveredBefore);
MSBD_INTERNAL BOOL MSBDWin_DMHomeAwayPressCovered(void);
MSBD_INTERNAL void MSBDWin_DMHomeAwayScanKeys(void);
MSBD_INTERNAL BOOL MSBDWin_DMHomeFromKeys(void);
MSBD_INTERNAL BOOL MSBDWin_DMHomeIsOurs(void);
MSBD_INTERNAL void MSBDWin_DMIdleWindowFrontInit(void);
MSBD_INTERNAL void MSBDWin_DMIdleWindowFrontTick(BOOL windowsOwnBar, NSString *activeBundle);
MSBD_INTERNAL void MSBDWin_DMInstallDeathLog(void);
MSBD_INTERNAL void MSBDWin_DMInvalidateEngineCache(void);
MSBD_INTERNAL void MSBDWin_DMInvalidateFitCache(void);
#if DEBUG
MSBD_INTERNAL BOOL MSBDWin_DMIsSceneOfBundle(id s, NSString *bundle);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMKBGateList(NSSet<NSString *> * __strong *behind, NSString * __strong *active);
#endif
MSBD_INTERNAL id MSBDWin_DMKBSceneForApp(NSString *app);
MSBD_INTERNAL BOOL MSBDWin_DMKBUserFocusRequest(id kfc, id scene, NSString *why);
MSBD_INTERNAL UIView *MSBDWin_DMKeepCoveredActive(UIView *top);
MSBD_INTERNAL void MSBDWin_DMKeepCoveredByHand(UIView *v);
MSBD_INTERNAL void MSBDWin_DMKeepCoveredReset(void);
MSBD_INTERNAL void MSBDWin_DMKeepCoveredTick(void);
MSBD_INTERNAL void MSBDWin_DMKeepKeyboardFocusOnWindowAfterTurn(void);
MSBD_INTERNAL BOOL MSBDWin_DMKeepWindowedApp(id app, NSString *what);
MSBD_INTERNAL void MSBDWin_DMKeyboardFocusBehindWindows(void);
MSBD_INTERNAL id MSBDWin_DMKeyboardFocusController(void);
MSBD_INTERNAL void MSBDWin_DMKeyboardFocusFollowsFrontWindow(void);
MSBD_INTERNAL BOOL MSBDWin_DMKeyboardHostIsContainer(UIView *v);
#if DEBUG
MSBD_INTERNAL BOOL MSBDWin_DMKeyboardHostIsWholeScreen(UIView *v);
#endif
MSBD_INTERNAL id MSBDWin_DMKeyboardHostOwningScene(UIView *host);
MSBD_INTERNAL UIView *MSBDWin_DMKeyboardPresentingHost(void);
MSBD_INTERNAL CGFloat MSBDWin_DMKeyboardQuarterTurn(long appSide, long screenSide);
MSBD_INTERNAL void MSBDWin_DMLaunchAsWindow(NSString *bundleID);
MSBD_INTERNAL CGRect MSBDWin_DMLayoutFrame(NSString *name);
MSBD_INTERNAL CGRect MSBDWin_DMLayoutFrameInArea(NSString *name, CGRect u, CGSize screen);
#if DEBUG
MSBD_INTERNAL CGRect MSBDWin_DMLayoutFrameWindow(NSString *name);
#endif
MSBD_INTERNAL void MSBDWin_DMLayoutNoteHold(CFTimeInterval seconds);
MSBD_INTERNAL BOOL MSBDWin_DMLayoutNotesHeld(void);
MSBD_INTERNAL NSString *MSBDWin_DMLibraryShowCall(BOOL up);
MSBD_INTERNAL void MSBDWin_DMLightAction(NSInteger which);
MSBD_INTERNAL UIColor *MSBDWin_DMLightColor(NSInteger i);
MSBD_INTERNAL DMLightGroup *MSBDWin_DMLightGroupAttach(UIView *container, NSArray<UIControl *> *buttons, NSArray<UIView *> *dots, NSString *(^bundle)(void));
MSBD_INTERNAL void MSBDWin_DMLightGroupsRefresh(void);
MSBD_INTERNAL NSSet<NSString *> *MSBDWin_DMLiveRunningBundleIDs(void);
#if DEBUG
MSBD_INTERNAL NSString *MSBDWin_DMLockRead(void);
#endif
MSBD_INTERNAL void MSBDWin_DMMWKeepMinSize(UIView *win);
MSBD_INTERNAL void MSBDWin_DMMWKeepStepRecord(UIView *win);
MSBD_INTERNAL id MSBDWin_DMMainSwitcherContent(void);
MSBD_INTERNAL id MSBDWin_DMMainSwitcherController(void);
MSBD_INTERNAL BOOL MSBDWin_DMMainSwitcherVisible(void);
MSBD_INTERNAL UIView *MSBDWin_DMMakeLightDot(NSInteger i, BOOL inward, UIImageView **glyphOut);
MSBD_INTERNAL UIView *MSBDWin_DMMakeResizeGrip(void);
MSBD_INTERNAL BOOL MSBDWin_DMMilkyWayInstalled(void);
MSBD_INTERNAL void MSBDWin_DMMinimize(void);
MSBD_INTERNAL void MSBDWin_DMMinimizeAllForHome(void);
MSBD_INTERNAL NSUInteger MSBDWin_DMMinimizeAllWindowsOn(UIScreen *screen);
MSBD_INTERNAL DMRow *MSBDWin_DMMinimizeAllRowFor(UIView *barItem);
MSBD_INTERNAL void MSBDWin_DMMinimizeNativeWindowsForHome(void);
#if DEBUG
MSBD_INTERNAL NSUInteger MSBDWin_DMNativeUnpinnedVisibleWindowCount(void);
MSBD_INTERNAL NSUInteger MSBDWin_DMUnpinnedVisibleWindowCount(void);
#endif
MSBD_INTERNAL BOOL MSBDWin_DMNewOS(void);
MSBD_INTERNAL CGRect MSBDWin_DMNewWindowFrame(void);
MSBD_INTERNAL void MSBDWin_DMNoteAppInFront(NSString *bid);
MSBD_INTERNAL void MSBDWin_DMNoteAppQuitting(NSString *bid);
MSBD_INTERNAL void MSBDWin_DMOpenFullScreen(NSString *bundleID);
MSBD_INTERNAL void MSBDWin_DMOpenWindowMenu(UIButton *btn);
MSBD_INTERNAL CGRect MSBDWin_DMOpeningWindowFrameFor(NSString *bundle);
MSBD_INTERNAL NSString *MSBDWin_DMOrientKey(void);
MSBD_INTERNAL NSString *MSBDWin_DMOriginName(id origin);
MSBD_INTERNAL void MSBDWin_DMOwnHome(void (^home)(void));
MSBD_INTERNAL int MSBDWin_DMPidForApp(SBApplication *app);
MSBD_INTERNAL BOOL MSBDWin_DMPinHomeSkipped(void);
MSBD_INTERNAL BOOL MSBDWin_DMPinKeyKeepsAtHomeOnMain(NSString *pk);
MSBD_INTERNAL NSString *MSBDWin_DMPinStageKeyForBundle(NSString *bundle);
MSBD_INTERNAL void MSBDWin_DMPinSyncAerial5Stage(UIView *stage, CGRect lightsFrame, BOOL hide);
MSBD_INTERNAL void MSBDWin_DMPinSyncBarButton(UIView *bar, NSString *pinKey, BOOL lightsOnRight, BOOL activeLook);
MSBD_INTERNAL void MSBDWin_DMPlaceKeyboardPill(void);
MSBD_INTERNAL id MSBDWin_DMPortraitWindowSettings(id scene, id settings);
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMPostAppBridgeAction(NSString *bundleID, NSString *action);
#endif
MSBD_INTERNAL void MSBDWin_DMPrewarmAppsSet(BOOL on);
MSBD_INTERNAL void MSBDWin_DMPrewarmBlockOff(NSString *why);
MSBD_INTERNAL void MSBDWin_DMPrewarmQuitAdd(NSString *bundleID);
MSBD_INTERNAL void MSBDWin_DMPrewarmQuitClear(NSString *bundleID);
MSBD_INTERNAL void MSBDWin_DMPrewarmQuitLoad(void);
MSBD_INTERNAL void MSBDWin_DMPrewarmQuitPublish(void);
MSBD_INTERNAL double MSBDWin_DMProcessAge(void);
MSBD_INTERNAL void MSBDWin_DMPromptBeforeLaunch(NSString *newBundle, NSString *leftBundle, NSString *rightBundle, void (^launch)(CGRect frame));
MSBD_INTERNAL void MSBDWin_DMPromptForSide(UIView *stage, NSString *newBundle, NSString *leftBundle, NSString *rightBundle);
MSBD_INTERNAL void MSBDWin_DMPromptForSideApply(UIView *stage, NSString *newBundle, NSString *leftBundle, NSString *rightBundle, void (^apply)(NSString *side));
MSBD_INTERNAL void MSBDWin_DMPublishWindowSizes(void);
MSBD_INTERNAL void MSBDWin_DMQuitOpenedAgain(NSString *bundleID);
MSBD_INTERNAL void MSBDWin_DMWindowActionLeft(NSString *name);
MSBD_INTERNAL SBApplication *MSBDWin_DMQuitOrphanAppForPid(int pid);
MSBD_INTERNAL void MSBDWin_DMQuitPurgeFromCmdTab(NSString *bundleID);
MSBD_INTERNAL void MSBDWin_DMRaiseStageForBundle(NSString *bundle);
MSBD_INTERNAL void MSBDWin_DMRegisterTouchListeners(void);
MSBD_INTERNAL void MSBDWin_DMRelayoutForOrientation(CGSize oldSize, CGSize newSize);
MSBD_INTERNAL void MSBDWin_DMRememberStageFrame(UIView *stage);
#if DEBUG
MSBD_INTERNAL CGFloat MSBDWin_DMRemoteKeyboardHeight(void);
#endif
MSBD_INTERNAL BOOL MSBDWin_DMRemoteKeyboardRects(CGRect *f, CGRect *g);
MSBD_INTERNAL void MSBDWin_DMRepairCollapsedStage(UIView *stage);
MSBD_INTERNAL void MSBDWin_DMResignWindowedKeyboards(NSString *exceptBundle);
MSBD_INTERNAL UIColor *MSBDWin_DMResizeGripColor(BOOL dark);
MSBD_INTERNAL UIColor *MSBDWin_DMResizeGripColorFor(NSString *bundleID, BOOL dark);
MSBD_INTERNAL void MSBDWin_DMRestoreWindows(int attempt);
MSBD_INTERNAL void MSBDWin_DMRestyleWindowButtons(AXWindowView *w);
MSBD_INTERNAL void MSBDWin_DMRunHeldForBack(void);
MSBD_INTERNAL void MSBDWin_DMSMFitLetGo(NSString *key);
#if DEBUG
MSBD_INTERNAL BOOL MSBDWin_DMSMHalfQuarterPlan(NSString **halfB, NSString **halfSlot, NSArray<NSString *> **quarterBs, NSArray<NSString *> **quarterSlots);
#endif
MSBD_INTERNAL NSString *MSBDWin_DMSMNewestKeyIn(id stage);
MSBD_INTERNAL UIScreen *MSBDWin_DMSMScreenOfSize(CGSize size);
MSBD_INTERNAL NSString *MSBDWin_DMSMWindowKeyOf(NSString *key);
MSBD_INTERNAL void MSBDWin_DMSaveWindowState(void);
MSBD_INTERNAL CGRect MSBDWin_DMScaleFrame(CGRect f, CGSize from, CGSize to);
MSBD_INTERNAL BOOL MSBDWin_DMSceneAlive(id scene);
MSBD_INTERNAL id MSBDWin_DMSceneForBundle(NSString *bundleID);
MSBD_INTERNAL BOOL MSBDWin_DMSceneFrameIsCanvas(CGRect f);
#if DEBUG
MSBD_INTERNAL BOOL MSBDWin_DMSceneHasWindowFrame(id scene, CGRect has, CGRect f, long o);
#endif
MSBD_INTERNAL BOOL MSBDWin_DMSceneIsStageScene(id scene, NSString *bundle);
MSBD_INTERNAL long MSBDWin_DMSceneSide(id scene);
#if DEBUG
MSBD_INTERNAL unsigned long MSBDWin_DMSceneSupportedOrientations(id scene);
#endif
MSBD_INTERNAL BOOL MSBDWin_DMScreenOnAndUnlocked(void);
MSBD_INTERNAL UIView *MSBDWin_DMScreenStillCopy(UIView *still, CGRect bounds);
MSBD_INTERNAL CGPoint MSBDWin_DMScreenToNative(CGPoint s, long orientation, CGSize native);
MSBD_INTERNAL void MSBDWin_DMSendWindowSize(NSString *bundleID, CGSize size);
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMSetFitEnabled(BOOL on);
#endif
MSBD_INTERNAL BOOL MSBDWin_DMSetSceneFrame(id scene, CGRect frame);
MSBD_INTERNAL void MSBDWin_DMSetStageFrameSafe(UIView *stage, CGRect f);
MSBD_INTERNAL void MSBDWin_DMSetStageIntent(UIView *stage, CGRect frame);
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMSetWindowedLaunch(BOOL on);
#endif
#if DEBUG
MSBD_INTERNAL BOOL MSBDWin_DMSettingsForeground(id settings);
#endif
#if DEBUG
MSBD_INTERNAL NSString *MSBDWin_DMShortSceneID(id scene);
#endif
MSBD_INTERNAL void MSBDWin_DMShowForceQuitList(UIView *host);
MSBD_INTERNAL void MSBDWin_DMShowResizeHandlesFollow(void);
MSBD_INTERNAL BOOL MSBDWin_DMShowResizeHandlesForSMCard(UIView *card);
MSBD_INTERNAL BOOL MSBDWin_DMShowResizeHandlesForStage(UIView *w);
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMShowResizeHandlesInfo(void);
#endif
MSBD_INTERNAL void MSBDWin_DMShowResizeHandlesLoadPref(void);
MSBD_INTERNAL void MSBDWin_DMShowResizeHandlesSyncSMCards(void);
MSBD_INTERNAL BOOL MSBDWin_DMShowResizeHandlesTickNeeded(void);
MSBD_INTERNAL CGRect MSBDWin_DMSlotFrame(NSString *bundleID);
MSBD_INTERNAL NSString *MSBDWin_DMSlotNameForFrame(CGRect f);
MSBD_INTERNAL void MSBDWin_DMSnapBegin(void);
MSBD_INTERNAL void MSBDWin_DMSnapEnd(void);
MSBD_INTERNAL CGRect MSBDWin_DMSnapEngineFrameFor(UIView *st, CGRect window);
MSBD_INTERNAL CGRect MSBDWin_DMSnapEngineWindow(UIView *st, CGRect window, unsigned how);
MSBD_INTERNAL CGRect MSBDWin_DMSnapFrameFor(NSString *who, CGRect window, unsigned how, const CGRect *others, int n, CGRect area);
MSBD_INTERNAL void MSBDWin_DMSnapInvalidate(void);
MSBD_INTERNAL void MSBDWin_DMSnapMoveEnded(UIView *st);
MSBD_INTERNAL BOOL MSBDWin_DMSnapOff(void);
MSBD_INTERNAL UIScreen *MSBDWin_DMSnapScreenOf(UIView *v);
MSBD_INTERNAL CGRect MSBDWin_DMSnapWindowOf(UIView *st);
MSBD_INTERNAL CGRect MSBDWin_DMSnapWindowOfFrame(UIView *st, CGRect f);
MSBD_INTERNAL BOOL MSBDWin_DMSpotlightShown(void);
MSBD_INTERNAL BOOL MSBDWin_DMSpotlightShownOn(UIWindowScene *scene);
MSBD_INTERNAL void MSBDWin_DMSpreadFitGroup(void);
MSBD_INTERNAL BOOL MSBDWin_DMSpringBoardCrashedSince(time_t since);
MSBD_INTERNAL NSString *MSBDWin_DMStageBundle(UIView *stage);
MSBD_INTERNAL void MSBDWin_DMStageCoverPrepare(BOOL forEntrance);
MSBD_INTERNAL void MSBDWin_DMStageCoverRemove(void);
MSBD_INTERNAL UIView *MSBDWin_DMStageForBundle(NSString *bundleID);
MSBD_INTERNAL BOOL MSBDWin_DMStageMinimized(UIView *stage);
MSBD_INTERNAL void MSBDWin_DMStagePutBack(UIView *stage, CGRect frame);
MSBD_INTERNAL id MSBDWin_DMStageScene(UIView *stage, NSString *bundle);
MSBD_INTERNAL void MSBDWin_DMStageSetLayoutNote(UIView *st, id saved);
MSBD_INTERNAL BOOL MSBDWin_DMStageTakesPartInFit(UIView *s);
MSBD_INTERNAL void MSBDWin_DMStageTrace(NSString *what, UIView *stage);
MSBD_INTERNAL id MSBDWin_DMStageValue(UIView *stage, NSArray<NSString *> *keys);
MSBD_INTERNAL void MSBDWin_DMStartSwitcherGCTimer(void);
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMSwapHalfWithQuarter(void);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMSwapWindows(BOOL horizontal);
#endif
#if DEBUG
MSBD_INTERNAL NSSet<NSString *> *MSBDWin_DMSwitcherBundleIDs(id sw);
#endif
MSBD_INTERNAL void MSBDWin_DMSwitcherHooksInit(void);
MSBD_INTERNAL BOOL MSBDWin_DMSwitcherVisible(void);
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMSymbolize(unsigned long long a);
#endif
MSBD_INTERNAL void MSBDWin_DMSyncMinimizedScenes(void);
MSBD_INTERNAL void MSBDWin_DMSyncWindowsForLibrary(void);
MSBD_INTERNAL NSString *MSBDWin_DMTilesText(NSArray<NSString *> *order, NSDictionary<NSString *, NSString *> *slots);
MSBD_INTERNAL void MSBDWin_DMTitleTapAttach(UIView *bar, int kind);
MSBD_INTERNAL void MSBDWin_DMTitleTapSettingChanged(void);
MSBD_INTERNAL BOOL MSBDWin_DMToggleMainSwitcher18(BOOL doIt, long long source, BOOL *ok);
MSBD_INTERNAL UIView *MSBDWin_DMTopStage(void);
MSBD_INTERNAL UIView *MSBDWin_DMTopWindow(void);
MSBD_INTERNAL void MSBDWin_DMTryHookWindowLaunch(int attempt);
MSBD_INTERNAL CGRect MSBDWin_DMUsableArea(void);
MSBD_INTERNAL NSArray *MSBDWin_DMUserRunningApps(void);
MSBD_INTERNAL void MSBDWin_DMWakeAllStages(NSString *why);
MSBD_INTERNAL long MSBDWin_DMWantedSceneOrientationOf(id scene, long current);
MSBD_INTERNAL void MSBDWin_DMWatchFitClosures(void);
MSBD_INTERNAL void MSBDWin_DMWatchOrientation(void);
MSBD_INTERNAL void MSBDWin_DMWatchSwitcher(void);
#if DEBUG
MSBD_INTERNAL CGRect MSBDWin_DMWindowFrameForApp(CGRect f, long o);
#endif
#if DEBUG
MSBD_INTERNAL CGRect MSBDWin_DMWindowFrameOnScreen(CGRect f, long o);
#endif
#if DEBUG
MSBD_INTERNAL BOOL MSBDWin_DMWindowFrameTurns(id scene, CGRect f, long o);
#endif
MSBD_INTERNAL void MSBDWin_DMWindowLayout(NSString *name);
MSBD_INTERNAL UIView *MSBDWin_DMWindowPinActiveStage(UIView *top);
MSBD_INTERNAL void MSBDWin_DMWindowPinApplyZetsuLevels(NSArray<UIWindow *> *ordered, CGFloat unpinnedTop);
MSBD_INTERNAL BOOL MSBDWin_DMWindowPinBlocksUnpinnedNativePoint(UIWindow *layer, CGPoint layerPoint);
MSBD_INTERNAL BOOL MSBDWin_DMWindowPinHasVisibleStageOnEngine(void);
MSBD_INTERNAL DMRow *MSBDWin_DMWindowPinMenuRow(NSString *barKey, BOOL otherBar);
MSBD_INTERNAL void MSBDWin_DMWindowPinOnBundleClosed(NSString *bundle);
MSBD_INTERNAL void MSBDWin_DMWindowPinOnKeyLifecycle(NSString *key, BOOL closedOrQuit, BOOL enteredFullScreen);
MSBD_INTERNAL void MSBDWin_DMWindowPinSyncNative(void);
MSBD_INTERNAL void MSBDWin_DMWindowPinTick(void);
MSBD_INTERNAL CGRect MSBDWin_DMWindowSlotInArea(NSString *name, CGRect u, CGSize screen);
MSBD_INTERNAL NSString *MSBDWin_DMWindowStatePath(void);
MSBD_INTERNAL BOOL MSBDWin_DMWindowWorkNeeded(void);
MSBD_INTERNAL BOOL MSBDWin_DMWindowedLaunchOn(void);
MSBD_INTERNAL BOOL MSBDWin_DMWindowingEnabled(void);
MSBD_INTERNAL BOOL MSBDWin_DMWindowsInFront(void);
MSBD_INTERNAL BOOL MSBDWin_DMWindowsOwnStatusBar(void);
MSBD_INTERNAL void MSBDWin_DMWindowingNoteStart(void);
MSBD_INTERNAL BOOL MSBDWin_DMWorkspaceIdle(void);
MSBD_INTERNAL CFTimeInterval (*MSBDWin_gA5EntranceAt_ref(void));
MSBD_INTERNAL NSString * __strong (*MSBDWin_gA5EntranceBundle_ref(void));
MSBD_INTERNAL CGRect (*MSBDWin_gA5EntranceFrame_ref(void));
MSBD_INTERNAL int (*MSBDWin_gA5PrefsState_ref(void));
MSBD_INTERNAL NSMutableDictionary<NSString *, NSArray<NSValue *> *> * __strong (*MSBDWin_gA5ProvisionalLast_ref(void));
MSBD_INTERNAL NSMutableDictionary<NSString *, NSValue *> * __strong (*MSBDWin_gAccessibilitySceneFrame_ref(void));
MSBD_INTERNAL int (*MSBDWin_gAerialFlavor_ref(void));
MSBD_INTERNAL BOOL (*MSBDWin_gAerialGuardWaiting_ref(void));
MSBD_INTERNAL BOOL (*MSBDWin_gAerialMinimizeTakesTransform_ref(void));
MSBD_INTERNAL NSMutableDictionary<NSString *, NSString *> * __strong (*MSBDWin_gAerialSelMap_ref(void));
MSBD_INTERNAL BOOL (*MSBDWin_gAirPodsMenuOn_ref(void));
#if DEBUG
MSBD_INTERNAL NSMutableSet<NSString *> * __strong (*MSBDWin_gAppSizeForgotten_ref(void));
#endif
#if DEBUG
MSBD_INTERNAL NSDictionary * __strong (*MSBDWin_gAppSizes_ref(void));
#endif
#if DEBUG
MSBD_INTERNAL BOOL (*MSBDWin_gAppSizesRead_ref(void));
#endif
MSBD_INTERNAL NSMutableSet<NSString *> * __strong (*MSBDWin_gAppsEndedByQuit_ref(void));
MSBD_INTERNAL NSMutableSet<NSString *> * __strong (*MSBDWin_gAppsEndedInCrash_ref(void));
MSBD_INTERNAL NSMutableSet<NSString *> * __strong (*MSBDWin_gAppsInFrontSinceStart_ref(void));
MSBD_INTERNAL NSMutableSet<NSString *> * __strong (*MSBDWin_gAppsQuitting_ref(void));
MSBD_INTERNAL BOOL (*MSBDWin_gBattMenuOn_ref(void));
MSBD_INTERNAL CGFloat (*MSBDWin_gCCScale_ref(void));
MSBD_INTERNAL UIView * __strong (*MSBDWin_gCoverSnap_ref(void));
MSBD_INTERNAL int (*MSBDWin_gDMDockAutoHideTaken_ref(void));
#if DEBUG
MSBD_INTERNAL unsigned (*MSBDWin_gDMIconsUpdatedCalls_ref(void));
#endif
#if DEBUG
MSBD_INTERNAL unsigned (*MSBDWin_gDMIconsUpdatedLayouts_ref(void));
#endif
#if DEBUG
MSBD_INTERNAL BOOL (*MSBDWin_gDMIdleWindowFront_ref(void));
#endif
#if DEBUG
MSBD_INTERNAL BOOL (*MSBDWin_gDMIdleWindowHooked_ref(void));
#endif
MSBD_INTERNAL BOOL (**MSBDWin_gDMShowHandlesSMCardFn_ref(void))(UIView *);
MSBD_INTERNAL int (*MSBDWin_gDMSnapDepth_ref(void));
MSBD_INTERNAL id __strong (*MSBDWin_gDMSnapSMShown_ref(void));
MSBD_INTERNAL BOOL (*MSBDWin_gDMSnapSMShownKnown_ref(void));
MSBD_INTERNAL BOOL (*MSBDWin_gDMWatcherStarted_ref(void));
#if DEBUG
MSBD_INTERNAL NSMutableSet<DMDrawnWatch *> * __strong (*MSBDWin_gDrawnWatches_ref(void));
#endif
MSBD_INTERNAL NSString * __strong (*MSBDWin_gEnginePref_ref(void));
MSBD_INTERNAL NSMutableArray<NSString *> * __strong (*MSBDWin_gFitGroup_ref(void));
MSBD_INTERNAL NSMutableDictionary<NSString *, NSString *> * __strong (*MSBDWin_gFitSlots_ref(void));
MSBD_INTERNAL NSMutableSet<NSString *> * __strong (*MSBDWin_gFreeWindows_ref(void));
MSBD_INTERNAL NSString * __strong (*MSBDWin_gFullFrameGuardBundle_ref(void));
MSBD_INTERNAL CFTimeInterval (*MSBDWin_gFullFrameGuardUntil_ref(void));
MSBD_INTERNAL BOOL (*MSBDWin_gGALightsInert_ref(void));
MSBD_INTERNAL NSString * __strong (*MSBDWin_gGoingFullBundle_ref(void));
MSBD_INTERNAL CFTimeInterval (*MSBDWin_gGoingFullUntil_ref(void));
MSBD_INTERNAL BOOL (*MSBDWin_gHomeAdapt_ref(void));
MSBD_INTERNAL BOOL (*MSBDWin_gHomeMinimizes_ref(void));
#if DEBUG
MSBD_INTERNAL __weak id (*MSBDWin_gKBArbiter_ref(void));
#endif
#if DEBUG
MSBD_INTERNAL NSMutableDictionary<NSString *, id> * __strong (*MSBDWin_gKBBehind_ref(void));
#endif
#if DEBUG
MSBD_INTERNAL os_unfair_lock (*MSBDWin_gKBGateLock_ref(void));
#endif
#if DEBUG
MSBD_INTERNAL NSMutableSet<NSString *> * __strong (*MSBDWin_gKBHeldBack_ref(void));
#endif
#if DEBUG
MSBD_INTERNAL BOOL (*MSBDWin_gKbLogAgain_ref(void));
#endif
MSBD_INTERNAL BOOL (*MSBDWin_gKeepCoveredInFront_ref(void));
MSBD_INTERNAL NSMutableDictionary<NSString *, NSMutableArray *> * __strong (*MSBDWin_gKeepFgFlood_ref(void));
#if DEBUG
MSBD_INTERNAL NSDictionary * __strong (*MSBDWin_gLastWindowState_ref(void));
#endif
MSBD_INTERNAL BOOL (*MSBDWin_gLibraryTransitionHooked_ref(void));
MSBD_INTERNAL NSHashTable<DMLightGroup *> * __strong (*MSBDWin_gLightGroups_ref(void));
MSBD_INTERNAL BOOL (*MSBDWin_gLightMagnify_ref(void));
MSBD_INTERNAL BOOL (*MSBDWin_gLightTapStays_ref(void));
MSBD_INTERNAL CFTimeInterval (*MSBDWin_gLockingUntil_ref(void));
MSBD_INTERNAL NSSet<NSString *> * __strong (*MSBDWin_gMinimizedOnlyApps_ref(void));
MSBD_INTERNAL NSObject * __strong (*MSBDWin_gMinimizedOnlyLock_ref(void));
MSBD_INTERNAL BOOL (*MSBDWin_gMoveKeepsOrder_ref(void));
MSBD_INTERNAL BOOL (*MSBDWin_gMuteIconShown_ref(void));
MSBD_INTERNAL BOOL (*MSBDWin_gNewWindowsFill_ref(void));
MSBD_INTERNAL NSString * __strong (*MSBDWin_gPendingFrontBundle_ref(void));
MSBD_INTERNAL CFTimeInterval (*MSBDWin_gPendingFrontUntil_ref(void));
MSBD_INTERNAL BOOL (*MSBDWin_gPreferRememberedFrame_ref(void));
#if DEBUG
MSBD_INTERNAL BOOL (*MSBDWin_gPretendNoHardwareKeyboard_ref(void));
#endif
MSBD_INTERNAL NSMutableArray<NSString *> * __strong (*MSBDWin_gPrewarmQuitSet_ref(void));
MSBD_INTERNAL BOOL (*MSBDWin_gRestoringWindows_ref(void));
MSBD_INTERNAL BOOL (*MSBDWin_gRingerMuted_ref(void));
MSBD_INTERNAL BOOL (*MSBDWin_gSMAppleHandles_ref(void));
MSBD_INTERNAL BOOL (*MSBDWin_gSMStripSwipe_ref(void));
MSBD_INTERNAL BOOL (*MSBDWin_gSSHActive_ref(void));
MSBD_INTERNAL NSMutableDictionary<NSString *, NSValue *> * __strong (*MSBDWin_gSaneSceneFrames_ref(void));
MSBD_INTERNAL NSMutableDictionary<NSString *, DMWeakScene *> * __strong (*MSBDWin_gSceneByID_ref(void));
#if DEBUG
MSBD_INTERNAL int (*MSBDWin_gSceneCreateLogs_ref(void));
#endif
#if DEBUG
MSBD_INTERNAL int (*MSBDWin_gSceneStackLogs_ref(void));
#endif
MSBD_INTERNAL NSMutableDictionary<NSString *, NSNumber *> * __strong (*MSBDWin_gSceneUpdateTime_ref(void));
MSBD_INTERNAL BOOL (*MSBDWin_gShowMuteIcon_ref(void));
MSBD_INTERNAL BOOL (*MSBDWin_gSnapWindows_ref(void));
MSBD_INTERNAL UIView * __strong (*MSBDWin_gStageCover_ref(void));
MSBD_INTERNAL CGFloat (*MSBDWin_gStatusIconsLeft_ref(void));
MSBD_INTERNAL UIColor * __strong (*MSBDWin_gStatusTextColor_ref(void));
MSBD_INTERNAL BOOL (*MSBDWin_gStyleMilkyWay_ref(void));
#if DEBUG
MSBD_INTERNAL int (*MSBDWin_gSwitcherStackLogs_ref(void));
#endif
MSBD_INTERNAL BOOL (*MSBDWin_gTidyKeyboardPill_ref(void));
MSBD_INTERNAL BOOL (*MSBDWin_gTintGrips_ref(void));
MSBD_INTERNAL int (*MSBDWin_gTitleDoubleTap_ref(void));
MSBD_INTERNAL BOOL (*MSBDWin_gVPNActive_ref(void));
MSBD_INTERNAL NSString * __strong (*MSBDWin_gVPNAppBundleID_ref(void));
MSBD_INTERNAL NSString * __strong (*MSBDWin_gVPNAppName_ref(void));
MSBD_INTERNAL NSString * __strong (*MSBDWin_gVPNConfigName_ref(void));
#if DEBUG
MSBD_INTERNAL NSString * __strong (*MSBDWin_gVPNFakeProvider_ref(void));
#endif
MSBD_INTERNAL NEVPNManager * __strong (*MSBDWin_gVPNManager_ref(void));
MSBD_INTERNAL UIColor * __strong (*MSBDWin_gVeilColor_ref(void));
MSBD_INTERNAL CFTimeInterval (*MSBDWin_gVeilColorTime_ref(void));
MSBD_INTERNAL UIView * __strong (*MSBDWin_gVeilSnap_ref(void));
MSBD_INTERNAL BOOL (*MSBDWin_gWiFiMenuOn_ref(void));
MSBD_INTERNAL BOOL (*MSBDWin_gWindowKeysOn_ref(void));
MSBD_INTERNAL BOOL (*MSBDWin_gWindowSaveOn_ref(void));
MSBD_INTERNAL int (*MSBDWin_gWindowSizeChoice_ref(void));
MSBD_INTERNAL BOOL (*MSBDWin_gWindowsUnderCover_ref(void));
MSBD_INTERNAL const void * (*MSBDWin_kAerialHandStartKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWin_kAirPodsButtonKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWin_kAirPodsIconKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWin_kBattButtonKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWin_kCCButtonKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWin_kCCIconKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWin_kCCPillKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWin_kIconsBornKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWin_kIconsRecheckKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWin_kIconsSlowLookKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWin_kIconsStartKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWin_kLightGroupKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWin_kMWDragStartSizeKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWin_kMWDragTopLeftKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWin_kMWGripKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWin_kMWMinToldKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWin_kMuteIconKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWin_kSSHButtonKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWin_kSSHIconKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWin_kStageByOrientKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWin_kStageFitAloneKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWin_kStageGestureKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWin_kStageIntentSizeKey_ref(void));
#if DEBUG
MSBD_INTERNAL const void * (*MSBDWin_kStageLayoutNameKey_ref(void));
#endif
#if DEBUG
MSBD_INTERNAL const void * (*MSBDWin_kStageSceneKey_ref(void));
#endif
MSBD_INTERNAL char (*MSBDWin_kStageTurnPlacedKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWin_kVPNButtonKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWin_kVPNIconKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWin_kWiFiButtonKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWin_kWiFiIconKey_ref(void));

#ifndef MSBD_WINDOW_CORE_TU
#define DMA5MaskOld MSBDWin_DMA5MaskOld
#define DMActiveBundleForLights MSBDWin_DMActiveBundleForLights
#define DMActiveEngine MSBDWin_DMActiveEngine
#define DMAerial5SyncState MSBDWin_DMAerial5SyncState
#define DMAerialAskedPlaceTake MSBDWin_DMAerialAskedPlaceTake
#define DMAerialBuildTested MSBDWin_DMAerialBuildTested
#define DMAerialClose MSBDWin_DMAerialClose
#define DMAerialGestureAfter MSBDWin_DMAerialGestureAfter
#define DMAerialGreenOpensNew MSBDWin_DMAerialGreenOpensNew
#define DMAerialHandStart MSBDWin_DMAerialHandStart
#define DMAerialImageUUID MSBDWin_DMAerialImageUUID
#if DEBUG
#define DMAerialKeyboardHostIn MSBDWin_DMAerialKeyboardHostIn
#endif
#define DMAerialKeyboardOut MSBDWin_DMAerialKeyboardOut
#define DMAerialLockedNote MSBDWin_DMAerialLockedNote
#define DMAerialMinimizeBody MSBDWin_DMAerialMinimizeBody
#define DMAerialMoveStage MSBDWin_DMAerialMoveStage
#define DMAerialPanBefore MSBDWin_DMAerialPanBefore
#define DMAerialResolveObfuscated MSBDWin_DMAerialResolveObfuscated
#define DMAerialSel MSBDWin_DMAerialSel
#define DMAerialStages MSBDWin_DMAerialStages
#define DMAerialStagesAll MSBDWin_DMAerialStagesAll
#define DMAllWindows MSBDWin_DMAllWindows
#define DMAppForBundle MSBDWin_DMAppForBundle
#define DMAppIcon MSBDWin_DMAppIcon
#define DMAppPid MSBDWin_DMAppPid
#define DMAppQuitRecently MSBDWin_DMAppQuitRecently
#define DMAppSizeOf MSBDWin_DMAppSizeOf
#define DMAppSizesLoad MSBDWin_DMAppSizesLoad
#if DEBUG
#define DMAppSizesSkipped MSBDWin_DMAppSizesSkipped
#endif
#define DMAppSupportsMultipleScenes MSBDWin_DMAppSupportsMultipleScenes
#if DEBUG
#define DMApplyHalfQuarterSwap MSBDWin_DMApplyHalfQuarterSwap
#endif
#define DMAssignDefaultSlots MSBDWin_DMAssignDefaultSlots
#define DMAssignTilesKeepingPlaces MSBDWin_DMAssignTilesKeepingPlaces
#define DMAttachOutsideTaps MSBDWin_DMAttachOutsideTaps
#define DMAttachWindowFocus MSBDWin_DMAttachWindowFocus
#define DMBehindDockHas MSBDWin_DMBehindDockHas
#define DMBehindDockMoveEnded MSBDWin_DMBehindDockMoveEnded
#define DMBehindDockPlacedByUs MSBDWin_DMBehindDockPlacedByUs
#define DMBehindDockSet MSBDWin_DMBehindDockSet
#define DMBehindDockTurnArea MSBDWin_DMBehindDockTurnArea
#define DMBoolIvar MSBDWin_DMBoolIvar
#define DMBundleOfSceneID MSBDWin_DMBundleOfSceneID
#if DEBUG
#define DMCPUSample MSBDWin_DMCPUSample
#endif
#define DMCardWindowApp MSBDWin_DMCardWindowApp
#define DMCenterTopFor MSBDWin_DMCenterTopFor
#define DMCloseMenuIfOrientationStale MSBDWin_DMCloseMenuIfOrientationStale
#define DMCloseStockSwitcher MSBDWin_DMCloseStockSwitcher
#define DMCollectClassNames MSBDWin_DMCollectClassNames
#define DMCornerGrabApply MSBDWin_DMCornerGrabApply
#define DMCoverSheetPutAway MSBDWin_DMCoverSheetPutAway
#define DMDefaultSlotNames MSBDWin_DMDefaultSlotNames
#define DMDeliverURLToWindow MSBDWin_DMDeliverURLToWindow
#define DMDismissLibraryForWindow MSBDWin_DMDismissLibraryForWindow
#define DMDismissSpotlightSoon MSBDWin_DMDismissSpotlightSoon
#define DMDockAutoHideAnyTakenOn MSBDWin_DMDockAutoHideAnyTakenOn
#define DMDockAutoHideDisplaysFollow MSBDWin_DMDockAutoHideDisplaysFollow
#define DMDockAutoHideForgetDisplays MSBDWin_DMDockAutoHideForgetDisplays
#define DMDockAutoHideLive MSBDWin_DMDockAutoHideLive
#define DMDockAutoHideSMPass MSBDWin_DMDockAutoHideSMPass
#define DMDockAutoHideSMTick MSBDWin_DMDockAutoHideSMTick
#define DMDockAutoHideStoredOn MSBDWin_DMDockAutoHideStoredOn
#define DMDockAutoHideSyncSM MSBDWin_DMDockAutoHideSyncSM
#define DMDockAutoHides MSBDWin_DMDockAutoHides
#define DMDockAutoHidesForIdentity MSBDWin_DMDockAutoHidesForIdentity
#define DMDockAutoHidesOn MSBDWin_DMDockAutoHidesOn
#define DMDockAutoHidesOnSize MSBDWin_DMDockAutoHidesOnSize
#define DMDockCenterX MSBDWin_DMDockCenterX
#define DMDockOnScreen MSBDWin_DMDockOnScreen
#define DMDockPositionMoved MSBDWin_DMDockPositionMoved
#define DMDockPositionRead MSBDWin_DMDockPositionRead
#define DMDockRoomChangedSinceSave MSBDWin_DMDockRoomChangedSinceSave
#define DMDockRoomNow MSBDWin_DMDockRoomNow
#define DMDockRoomSaved MSBDWin_DMDockRoomSaved
#define DMDockSideDesktopOf MSBDWin_DMDockSideDesktopOf
#define DMDockSideKept MSBDWin_DMDockSideKept
#define DMDockSideNow MSBDWin_DMDockSideNow
#if DEBUG
#define DMDockSideStripNow MSBDWin_DMDockSideStripNow
#endif
#define DMEnforceStageFrame MSBDWin_DMEnforceStageFrame
#define DMEngineBuildTested MSBDWin_DMEngineBuildTested
#define DMEngineRaise MSBDWin_DMEngineRaise
#if DEBUG
#define DMFakeResize MSBDWin_DMFakeResize
#endif
#define DMFitEnabled MSBDWin_DMFitEnabled
#define DMFitGroupForget MSBDWin_DMFitGroupForget
#define DMFitInto MSBDWin_DMFitInto
#define DMFitKeepsTile MSBDWin_DMFitKeepsTile
#define DMFitLeftAtCloseUp MSBDWin_DMFitLeftAtCloseUp
#define DMFitWatchSync MSBDWin_DMFitWatchSync
#define DMFootprintBytes MSBDWin_DMFootprintBytes
#define DMForceQuit MSBDWin_DMForceQuit
#define DMForceQuitAll MSBDWin_DMForceQuitAll
#define DMForceQuitBundle MSBDWin_DMForceQuitBundle
#define DMFrontApp MSBDWin_DMFrontApp
#define DMFrontBoardSceneForBundle MSBDWin_DMFrontBoardSceneForBundle
#define DMFrontWindowTakesKeysNow MSBDWin_DMFrontWindowTakesKeysNow
#define DMGALightsContainerInert MSBDWin_DMGALightsContainerInert
#if DEBUG
#define DMHalfQuarterPlan MSBDWin_DMHalfQuarterPlan
#endif
#define DMHardwareKeyboardAttached MSBDWin_DMHardwareKeyboardAttached
#define DMHasWindowFor MSBDWin_DMHasWindowFor
#define DMHomeAdaptMinimizes MSBDWin_DMHomeAdaptMinimizes
#define DMHomeAwayHookDismissTap MSBDWin_DMHomeAwayHookDismissTap
#define DMHomeAwayHookKeys MSBDWin_DMHomeAwayHookKeys
#define DMHomeAwayLift MSBDWin_DMHomeAwayLift
#define DMHomeAwayPress MSBDWin_DMHomeAwayPress
#define DMHomeAwayPressCovered MSBDWin_DMHomeAwayPressCovered
#define DMHomeAwayScanKeys MSBDWin_DMHomeAwayScanKeys
#define DMHomeFromKeys MSBDWin_DMHomeFromKeys
#define DMHomeIsOurs MSBDWin_DMHomeIsOurs
#define DMIdleWindowFrontInit MSBDWin_DMIdleWindowFrontInit
#define DMIdleWindowFrontTick MSBDWin_DMIdleWindowFrontTick
#define DMInstallDeathLog MSBDWin_DMInstallDeathLog
#define DMInvalidateEngineCache MSBDWin_DMInvalidateEngineCache
#define DMInvalidateFitCache MSBDWin_DMInvalidateFitCache
#if DEBUG
#define DMIsSceneOfBundle MSBDWin_DMIsSceneOfBundle
#endif
#if DEBUG
#define DMKBGateList MSBDWin_DMKBGateList
#endif
#define DMKBSceneForApp MSBDWin_DMKBSceneForApp
#define DMKBUserFocusRequest MSBDWin_DMKBUserFocusRequest
#define DMKeepCoveredActive MSBDWin_DMKeepCoveredActive
#define DMKeepCoveredByHand MSBDWin_DMKeepCoveredByHand
#define DMKeepCoveredReset MSBDWin_DMKeepCoveredReset
#define DMKeepCoveredTick MSBDWin_DMKeepCoveredTick
#define DMKeepKeyboardFocusOnWindowAfterTurn MSBDWin_DMKeepKeyboardFocusOnWindowAfterTurn
#define DMKeepWindowedApp MSBDWin_DMKeepWindowedApp
#define DMKeyboardFocusBehindWindows MSBDWin_DMKeyboardFocusBehindWindows
#define DMKeyboardFocusController MSBDWin_DMKeyboardFocusController
#define DMKeyboardFocusFollowsFrontWindow MSBDWin_DMKeyboardFocusFollowsFrontWindow
#define DMKeyboardHostIsContainer MSBDWin_DMKeyboardHostIsContainer
#if DEBUG
#define DMKeyboardHostIsWholeScreen MSBDWin_DMKeyboardHostIsWholeScreen
#endif
#define DMKeyboardHostOwningScene MSBDWin_DMKeyboardHostOwningScene
#define DMKeyboardPresentingHost MSBDWin_DMKeyboardPresentingHost
#define DMKeyboardQuarterTurn MSBDWin_DMKeyboardQuarterTurn
#define DMLaunchAsWindow MSBDWin_DMLaunchAsWindow
#define DMLayoutFrame MSBDWin_DMLayoutFrame
#define DMLayoutFrameInArea MSBDWin_DMLayoutFrameInArea
#if DEBUG
#define DMLayoutFrameWindow MSBDWin_DMLayoutFrameWindow
#endif
#define DMLayoutNoteHold MSBDWin_DMLayoutNoteHold
#define DMLayoutNotesHeld MSBDWin_DMLayoutNotesHeld
#define DMLibraryShowCall MSBDWin_DMLibraryShowCall
#define DMLightAction MSBDWin_DMLightAction
#define DMLightColor MSBDWin_DMLightColor
#define DMLightGroupAttach MSBDWin_DMLightGroupAttach
#define DMLightGroupsRefresh MSBDWin_DMLightGroupsRefresh
#define DMLiveRunningBundleIDs MSBDWin_DMLiveRunningBundleIDs
#if DEBUG
#define DMLockRead MSBDWin_DMLockRead
#endif
#define DMMWKeepMinSize MSBDWin_DMMWKeepMinSize
#define DMMWKeepStepRecord MSBDWin_DMMWKeepStepRecord
#define DMMainSwitcherContent MSBDWin_DMMainSwitcherContent
#define DMMainSwitcherController MSBDWin_DMMainSwitcherController
#define DMMainSwitcherVisible MSBDWin_DMMainSwitcherVisible
#define DMMakeLightDot MSBDWin_DMMakeLightDot
#define DMMakeResizeGrip MSBDWin_DMMakeResizeGrip
#define DMMilkyWayInstalled MSBDWin_DMMilkyWayInstalled
#define DMMinimize MSBDWin_DMMinimize
#define DMMinimizeAllForHome MSBDWin_DMMinimizeAllForHome
#define DMMinimizeAllWindowsOn MSBDWin_DMMinimizeAllWindowsOn
#define DMMinimizeAllRowFor MSBDWin_DMMinimizeAllRowFor
#define DMMinimizeNativeWindowsForHome MSBDWin_DMMinimizeNativeWindowsForHome
#if DEBUG
#define DMNativeUnpinnedVisibleWindowCount MSBDWin_DMNativeUnpinnedVisibleWindowCount
#define DMUnpinnedVisibleWindowCount MSBDWin_DMUnpinnedVisibleWindowCount
#endif
#define DMNewOS MSBDWin_DMNewOS
#define DMNewWindowFrame MSBDWin_DMNewWindowFrame
#define DMNoteAppInFront MSBDWin_DMNoteAppInFront
#define DMNoteAppQuitting MSBDWin_DMNoteAppQuitting
#define DMOpenFullScreen MSBDWin_DMOpenFullScreen
#define DMOpenWindowMenu MSBDWin_DMOpenWindowMenu
#define DMOpeningWindowFrameFor MSBDWin_DMOpeningWindowFrameFor
#define DMOrientKey MSBDWin_DMOrientKey
#define DMOriginName MSBDWin_DMOriginName
#define DMOwnHome MSBDWin_DMOwnHome
#define DMPidForApp MSBDWin_DMPidForApp
#define DMPinHomeSkipped MSBDWin_DMPinHomeSkipped
#define DMPinKeyKeepsAtHomeOnMain MSBDWin_DMPinKeyKeepsAtHomeOnMain
#define DMPinStageKeyForBundle MSBDWin_DMPinStageKeyForBundle
#define DMPinSyncAerial5Stage MSBDWin_DMPinSyncAerial5Stage
#define DMPinSyncBarButton MSBDWin_DMPinSyncBarButton
#define DMPlaceKeyboardPill MSBDWin_DMPlaceKeyboardPill
#define DMPortraitWindowSettings MSBDWin_DMPortraitWindowSettings
#if DEBUG
#define DMPostAppBridgeAction MSBDWin_DMPostAppBridgeAction
#endif
#define DMPrewarmAppsSet MSBDWin_DMPrewarmAppsSet
#define DMPrewarmBlockOff MSBDWin_DMPrewarmBlockOff
#define DMPrewarmQuitAdd MSBDWin_DMPrewarmQuitAdd
#define DMPrewarmQuitClear MSBDWin_DMPrewarmQuitClear
#define DMPrewarmQuitLoad MSBDWin_DMPrewarmQuitLoad
#define DMProcessAge MSBDWin_DMProcessAge
#define DMPromptBeforeLaunch MSBDWin_DMPromptBeforeLaunch
#define DMPromptForSide MSBDWin_DMPromptForSide
#define DMPromptForSideApply MSBDWin_DMPromptForSideApply
#define DMPublishWindowSizes MSBDWin_DMPublishWindowSizes
#define DMQuitOpenedAgain MSBDWin_DMQuitOpenedAgain
#define DMQuitOrphanAppForPid MSBDWin_DMQuitOrphanAppForPid
#define DMQuitPurgeFromCmdTab MSBDWin_DMQuitPurgeFromCmdTab
#define DMRaiseStageForBundle MSBDWin_DMRaiseStageForBundle
#define DMRegisterTouchListeners MSBDWin_DMRegisterTouchListeners
#define DMRelayoutForOrientation MSBDWin_DMRelayoutForOrientation
#define DMRememberStageFrame MSBDWin_DMRememberStageFrame
#if DEBUG
#define DMRemoteKeyboardHeight MSBDWin_DMRemoteKeyboardHeight
#endif
#define DMRemoteKeyboardRects MSBDWin_DMRemoteKeyboardRects
#define DMRepairCollapsedStage MSBDWin_DMRepairCollapsedStage
#define DMResignWindowedKeyboards MSBDWin_DMResignWindowedKeyboards
#define DMResizeGripColor MSBDWin_DMResizeGripColor
#define DMResizeGripColorFor MSBDWin_DMResizeGripColorFor
#define DMRestoreWindows MSBDWin_DMRestoreWindows
#define DMRestyleWindowButtons MSBDWin_DMRestyleWindowButtons
#define DMRunHeldForBack MSBDWin_DMRunHeldForBack
#define DMSMFitLetGo MSBDWin_DMSMFitLetGo
#if DEBUG
#define DMSMHalfQuarterPlan MSBDWin_DMSMHalfQuarterPlan
#endif
#define DMSMNewestKeyIn MSBDWin_DMSMNewestKeyIn
#define DMSMScreenOfSize MSBDWin_DMSMScreenOfSize
#define DMSMWindowKeyOf MSBDWin_DMSMWindowKeyOf
#define DMSaveWindowState MSBDWin_DMSaveWindowState
#define DMScaleFrame MSBDWin_DMScaleFrame
#define DMSceneAlive MSBDWin_DMSceneAlive
#define DMSceneForBundle MSBDWin_DMSceneForBundle
#define DMSceneFrameIsCanvas MSBDWin_DMSceneFrameIsCanvas
#if DEBUG
#define DMSceneHasWindowFrame MSBDWin_DMSceneHasWindowFrame
#endif
#define DMSceneIsStageScene MSBDWin_DMSceneIsStageScene
#define DMSceneSide MSBDWin_DMSceneSide
#if DEBUG
#define DMSceneSupportedOrientations MSBDWin_DMSceneSupportedOrientations
#endif
#define DMScreenOnAndUnlocked MSBDWin_DMScreenOnAndUnlocked
#define DMScreenStillCopy MSBDWin_DMScreenStillCopy
#define DMScreenToNative MSBDWin_DMScreenToNative
#define DMSendWindowSize MSBDWin_DMSendWindowSize
#if DEBUG
#define DMSetFitEnabled MSBDWin_DMSetFitEnabled
#endif
#define DMSetSceneFrame MSBDWin_DMSetSceneFrame
#define DMSetStageFrameSafe MSBDWin_DMSetStageFrameSafe
#define DMSetStageIntent MSBDWin_DMSetStageIntent
#if DEBUG
#define DMSetWindowedLaunch MSBDWin_DMSetWindowedLaunch
#endif
#if DEBUG
#define DMSettingsForeground MSBDWin_DMSettingsForeground
#endif
#if DEBUG
#define DMShortSceneID MSBDWin_DMShortSceneID
#endif
#define DMShowForceQuitList MSBDWin_DMShowForceQuitList
#define DMShowResizeHandlesFollow MSBDWin_DMShowResizeHandlesFollow
#define DMShowResizeHandlesForSMCard MSBDWin_DMShowResizeHandlesForSMCard
#define DMShowResizeHandlesForStage MSBDWin_DMShowResizeHandlesForStage
#if DEBUG
#define DMShowResizeHandlesInfo MSBDWin_DMShowResizeHandlesInfo
#endif
#define DMShowResizeHandlesLoadPref MSBDWin_DMShowResizeHandlesLoadPref
#define DMShowResizeHandlesSyncSMCards MSBDWin_DMShowResizeHandlesSyncSMCards
#define DMShowResizeHandlesTickNeeded MSBDWin_DMShowResizeHandlesTickNeeded
#define DMSlotFrame MSBDWin_DMSlotFrame
#define DMSlotNameForFrame MSBDWin_DMSlotNameForFrame
#define DMSnapBegin MSBDWin_DMSnapBegin
#define DMSnapEnd MSBDWin_DMSnapEnd
#define DMSnapEngineFrameFor MSBDWin_DMSnapEngineFrameFor
#define DMSnapEngineWindow MSBDWin_DMSnapEngineWindow
#define DMSnapFrameFor MSBDWin_DMSnapFrameFor
#define DMSnapInvalidate MSBDWin_DMSnapInvalidate
#define DMSnapMoveEnded MSBDWin_DMSnapMoveEnded
#define DMSnapOff MSBDWin_DMSnapOff
#define DMSnapScreenOf MSBDWin_DMSnapScreenOf
#define DMSnapWindowOf MSBDWin_DMSnapWindowOf
#define DMSnapWindowOfFrame MSBDWin_DMSnapWindowOfFrame
#define DMSpotlightShown MSBDWin_DMSpotlightShown
#define DMSpotlightShownOn MSBDWin_DMSpotlightShownOn
#define DMSpreadFitGroup MSBDWin_DMSpreadFitGroup
#define DMSpringBoardCrashedSince MSBDWin_DMSpringBoardCrashedSince
#define DMStageBundle MSBDWin_DMStageBundle
#define DMStageCoverPrepare MSBDWin_DMStageCoverPrepare
#define DMStageCoverRemove MSBDWin_DMStageCoverRemove
#define DMStageForBundle MSBDWin_DMStageForBundle
#define DMStageMinimized MSBDWin_DMStageMinimized
#define DMStagePutBack MSBDWin_DMStagePutBack
#define DMStageScene MSBDWin_DMStageScene
#define DMStageSetLayoutNote MSBDWin_DMStageSetLayoutNote
#define DMStageTakesPartInFit MSBDWin_DMStageTakesPartInFit
#define DMStageTrace MSBDWin_DMStageTrace
#define DMStageValue MSBDWin_DMStageValue
#define DMStartSwitcherGCTimer MSBDWin_DMStartSwitcherGCTimer
#if DEBUG
#define DMSwapHalfWithQuarter MSBDWin_DMSwapHalfWithQuarter
#endif
#if DEBUG
#define DMSwapWindows MSBDWin_DMSwapWindows
#endif
#if DEBUG
#define DMSwitcherBundleIDs MSBDWin_DMSwitcherBundleIDs
#endif
#define DMSwitcherHooksInit MSBDWin_DMSwitcherHooksInit
#define DMSwitcherVisible MSBDWin_DMSwitcherVisible
#if DEBUG
#define DMSymbolize MSBDWin_DMSymbolize
#endif
#define DMSyncMinimizedScenes MSBDWin_DMSyncMinimizedScenes
#define DMSyncWindowsForLibrary MSBDWin_DMSyncWindowsForLibrary
#define DMTilesText MSBDWin_DMTilesText
#define DMTitleTapAttach MSBDWin_DMTitleTapAttach
#define DMTitleTapSettingChanged MSBDWin_DMTitleTapSettingChanged
#define DMToggleMainSwitcher18 MSBDWin_DMToggleMainSwitcher18
#define DMTopStage MSBDWin_DMTopStage
#define DMTopWindow MSBDWin_DMTopWindow
#define DMTryHookWindowLaunch MSBDWin_DMTryHookWindowLaunch
#define DMUsableArea MSBDWin_DMUsableArea
#define DMUserRunningApps MSBDWin_DMUserRunningApps
#define DMWakeAllStages MSBDWin_DMWakeAllStages
#define DMWantedSceneOrientationOf MSBDWin_DMWantedSceneOrientationOf
#define DMWatchFitClosures MSBDWin_DMWatchFitClosures
#define DMWatchOrientation MSBDWin_DMWatchOrientation
#define DMWatchSwitcher MSBDWin_DMWatchSwitcher
#if DEBUG
#define DMWindowFrameForApp MSBDWin_DMWindowFrameForApp
#endif
#if DEBUG
#define DMWindowFrameOnScreen MSBDWin_DMWindowFrameOnScreen
#endif
#if DEBUG
#define DMWindowFrameTurns MSBDWin_DMWindowFrameTurns
#endif
#define DMWindowLayout MSBDWin_DMWindowLayout
#define DMWindowPinActiveStage MSBDWin_DMWindowPinActiveStage
#define DMWindowPinApplyZetsuLevels MSBDWin_DMWindowPinApplyZetsuLevels
#define DMWindowPinBlocksUnpinnedNativePoint MSBDWin_DMWindowPinBlocksUnpinnedNativePoint
#define DMWindowPinHasVisibleStageOnEngine MSBDWin_DMWindowPinHasVisibleStageOnEngine
#define DMWindowPinMenuRow MSBDWin_DMWindowPinMenuRow
#define DMWindowPinOnBundleClosed MSBDWin_DMWindowPinOnBundleClosed
#define DMWindowPinOnKeyLifecycle MSBDWin_DMWindowPinOnKeyLifecycle
#define DMWindowPinSyncNative MSBDWin_DMWindowPinSyncNative
#define DMWindowPinTick MSBDWin_DMWindowPinTick
#define DMWindowSlotInArea MSBDWin_DMWindowSlotInArea
#define DMWindowStatePath MSBDWin_DMWindowStatePath
#define DMWindowWorkNeeded MSBDWin_DMWindowWorkNeeded
#define DMWindowedLaunchOn MSBDWin_DMWindowedLaunchOn
#define DMWindowingEnabled MSBDWin_DMWindowingEnabled
#define DMWindowsInFront MSBDWin_DMWindowsInFront
#define DMWindowsOwnStatusBar MSBDWin_DMWindowsOwnStatusBar
#define DMWorkspaceIdle MSBDWin_DMWorkspaceIdle
#define gA5EntranceAt (*MSBDWin_gA5EntranceAt_ref())
#define gA5EntranceBundle (*MSBDWin_gA5EntranceBundle_ref())
#define gA5EntranceFrame (*MSBDWin_gA5EntranceFrame_ref())
#define gA5PrefsState (*MSBDWin_gA5PrefsState_ref())
#define gA5ProvisionalLast (*MSBDWin_gA5ProvisionalLast_ref())
#define gAccessibilitySceneFrame (*MSBDWin_gAccessibilitySceneFrame_ref())
#define gAerialFlavor (*MSBDWin_gAerialFlavor_ref())
#define gAerialGuardWaiting (*MSBDWin_gAerialGuardWaiting_ref())
#define gAerialMinimizeTakesTransform (*MSBDWin_gAerialMinimizeTakesTransform_ref())
#define gAerialSelMap (*MSBDWin_gAerialSelMap_ref())
#define gAirPodsMenuOn (*MSBDWin_gAirPodsMenuOn_ref())
#if DEBUG
#define gAppSizeForgotten (*MSBDWin_gAppSizeForgotten_ref())
#endif
#if DEBUG
#define gAppSizes (*MSBDWin_gAppSizes_ref())
#endif
#if DEBUG
#define gAppSizesRead (*MSBDWin_gAppSizesRead_ref())
#endif
#define gAppsEndedByQuit (*MSBDWin_gAppsEndedByQuit_ref())
#define gAppsEndedInCrash (*MSBDWin_gAppsEndedInCrash_ref())
#define gAppsInFrontSinceStart (*MSBDWin_gAppsInFrontSinceStart_ref())
#define gAppsQuitting (*MSBDWin_gAppsQuitting_ref())
#define gBattMenuOn (*MSBDWin_gBattMenuOn_ref())
#define gCCScale (*MSBDWin_gCCScale_ref())
#define gCoverSnap (*MSBDWin_gCoverSnap_ref())
#define gDMDockAutoHideTaken (*MSBDWin_gDMDockAutoHideTaken_ref())
#if DEBUG
#define gDMIconsUpdatedCalls (*MSBDWin_gDMIconsUpdatedCalls_ref())
#endif
#if DEBUG
#define gDMIconsUpdatedLayouts (*MSBDWin_gDMIconsUpdatedLayouts_ref())
#endif
#if DEBUG
#define gDMIdleWindowFront (*MSBDWin_gDMIdleWindowFront_ref())
#endif
#if DEBUG
#define gDMIdleWindowHooked (*MSBDWin_gDMIdleWindowHooked_ref())
#endif
#define gDMShowHandlesSMCardFn (*MSBDWin_gDMShowHandlesSMCardFn_ref())
#define gDMSnapDepth (*MSBDWin_gDMSnapDepth_ref())
#define gDMSnapSMShown (*MSBDWin_gDMSnapSMShown_ref())
#define gDMSnapSMShownKnown (*MSBDWin_gDMSnapSMShownKnown_ref())
#define gDMWatcherStarted (*MSBDWin_gDMWatcherStarted_ref())
#if DEBUG
#define gDrawnWatches (*MSBDWin_gDrawnWatches_ref())
#endif
#define gEnginePref (*MSBDWin_gEnginePref_ref())
#define gFitGroup (*MSBDWin_gFitGroup_ref())
#define gFitSlots (*MSBDWin_gFitSlots_ref())
#define gFreeWindows (*MSBDWin_gFreeWindows_ref())
#define gFullFrameGuardBundle (*MSBDWin_gFullFrameGuardBundle_ref())
#define gFullFrameGuardUntil (*MSBDWin_gFullFrameGuardUntil_ref())
#define gGALightsInert (*MSBDWin_gGALightsInert_ref())
#define gGoingFullBundle (*MSBDWin_gGoingFullBundle_ref())
#define gGoingFullUntil (*MSBDWin_gGoingFullUntil_ref())
#define gHomeAdapt (*MSBDWin_gHomeAdapt_ref())
#define gHomeMinimizes (*MSBDWin_gHomeMinimizes_ref())
#if DEBUG
#define gKBArbiter (*MSBDWin_gKBArbiter_ref())
#endif
#if DEBUG
#define gKBBehind (*MSBDWin_gKBBehind_ref())
#endif
#if DEBUG
#define gKBGateLock (*MSBDWin_gKBGateLock_ref())
#endif
#if DEBUG
#define gKBHeldBack (*MSBDWin_gKBHeldBack_ref())
#endif
#if DEBUG
#define gKbLogAgain (*MSBDWin_gKbLogAgain_ref())
#endif
#define gKeepCoveredInFront (*MSBDWin_gKeepCoveredInFront_ref())
#define gKeepFgFlood (*MSBDWin_gKeepFgFlood_ref())
#if DEBUG
#define gLastWindowState (*MSBDWin_gLastWindowState_ref())
#endif
#define gLibraryTransitionHooked (*MSBDWin_gLibraryTransitionHooked_ref())
#define gLightGroups (*MSBDWin_gLightGroups_ref())
#define gLightMagnify (*MSBDWin_gLightMagnify_ref())
#define gLightTapStays (*MSBDWin_gLightTapStays_ref())
#define gLockingUntil (*MSBDWin_gLockingUntil_ref())
#define gMinimizedOnlyApps (*MSBDWin_gMinimizedOnlyApps_ref())
#define gMinimizedOnlyLock (*MSBDWin_gMinimizedOnlyLock_ref())
#define gMoveKeepsOrder (*MSBDWin_gMoveKeepsOrder_ref())
#define gMuteIconShown (*MSBDWin_gMuteIconShown_ref())
#define gNewWindowsFill (*MSBDWin_gNewWindowsFill_ref())
#define gPendingFrontBundle (*MSBDWin_gPendingFrontBundle_ref())
#define gPendingFrontUntil (*MSBDWin_gPendingFrontUntil_ref())
#define gPreferRememberedFrame (*MSBDWin_gPreferRememberedFrame_ref())
#if DEBUG
#define gPretendNoHardwareKeyboard (*MSBDWin_gPretendNoHardwareKeyboard_ref())
#endif
#define gPrewarmQuitSet (*MSBDWin_gPrewarmQuitSet_ref())
#define gRestoringWindows (*MSBDWin_gRestoringWindows_ref())
#define gRingerMuted (*MSBDWin_gRingerMuted_ref())
#define gSMAppleHandles (*MSBDWin_gSMAppleHandles_ref())
#define gSMStripSwipe (*MSBDWin_gSMStripSwipe_ref())
#define gSSHActive (*MSBDWin_gSSHActive_ref())
#define gSaneSceneFrames (*MSBDWin_gSaneSceneFrames_ref())
#define gSceneByID (*MSBDWin_gSceneByID_ref())
#if DEBUG
#define gSceneCreateLogs (*MSBDWin_gSceneCreateLogs_ref())
#endif
#if DEBUG
#define gSceneStackLogs (*MSBDWin_gSceneStackLogs_ref())
#endif
#define gSceneUpdateTime (*MSBDWin_gSceneUpdateTime_ref())
#define gShowMuteIcon (*MSBDWin_gShowMuteIcon_ref())
#define gSnapWindows (*MSBDWin_gSnapWindows_ref())
#define gStageCover (*MSBDWin_gStageCover_ref())
#define gStatusIconsLeft (*MSBDWin_gStatusIconsLeft_ref())
#define gStatusTextColor (*MSBDWin_gStatusTextColor_ref())
#define gStyleMilkyWay (*MSBDWin_gStyleMilkyWay_ref())
#if DEBUG
#define gSwitcherStackLogs (*MSBDWin_gSwitcherStackLogs_ref())
#endif
#define gTidyKeyboardPill (*MSBDWin_gTidyKeyboardPill_ref())
#define gTintGrips (*MSBDWin_gTintGrips_ref())
#define gTitleDoubleTap (*MSBDWin_gTitleDoubleTap_ref())
#define gVPNActive (*MSBDWin_gVPNActive_ref())
#define gVPNAppBundleID (*MSBDWin_gVPNAppBundleID_ref())
#define gVPNAppName (*MSBDWin_gVPNAppName_ref())
#define gVPNConfigName (*MSBDWin_gVPNConfigName_ref())
#if DEBUG
#define gVPNFakeProvider (*MSBDWin_gVPNFakeProvider_ref())
#endif
#define gVPNManager (*MSBDWin_gVPNManager_ref())
#define gVeilColor (*MSBDWin_gVeilColor_ref())
#define gVeilColorTime (*MSBDWin_gVeilColorTime_ref())
#define gVeilSnap (*MSBDWin_gVeilSnap_ref())
#define gWiFiMenuOn (*MSBDWin_gWiFiMenuOn_ref())
#define gWindowKeysOn (*MSBDWin_gWindowKeysOn_ref())
#define gWindowSaveOn (*MSBDWin_gWindowSaveOn_ref())
#define gWindowSizeChoice (*MSBDWin_gWindowSizeChoice_ref())
#define gWindowsUnderCover (*MSBDWin_gWindowsUnderCover_ref())
#define kAerialHandStartKey (*MSBDWin_kAerialHandStartKey_ref())
#define kAirPodsButtonKey (*MSBDWin_kAirPodsButtonKey_ref())
#define kAirPodsIconKey (*MSBDWin_kAirPodsIconKey_ref())
#define kBattButtonKey (*MSBDWin_kBattButtonKey_ref())
#define kCCButtonKey (*MSBDWin_kCCButtonKey_ref())
#define kCCIconKey (*MSBDWin_kCCIconKey_ref())
#define kCCPillKey (*MSBDWin_kCCPillKey_ref())
#define kIconsBornKey (*MSBDWin_kIconsBornKey_ref())
#define kIconsRecheckKey (*MSBDWin_kIconsRecheckKey_ref())
#define kIconsSlowLookKey (*MSBDWin_kIconsSlowLookKey_ref())
#define kIconsStartKey (*MSBDWin_kIconsStartKey_ref())
#define kLightGroupKey (*MSBDWin_kLightGroupKey_ref())
#define kMWDragStartSizeKey (*MSBDWin_kMWDragStartSizeKey_ref())
#define kMWDragTopLeftKey (*MSBDWin_kMWDragTopLeftKey_ref())
#define kMWGripKey (*MSBDWin_kMWGripKey_ref())
#define kMWMinToldKey (*MSBDWin_kMWMinToldKey_ref())
#define kMuteIconKey (*MSBDWin_kMuteIconKey_ref())
#define kSSHButtonKey (*MSBDWin_kSSHButtonKey_ref())
#define kSSHIconKey (*MSBDWin_kSSHIconKey_ref())
#define kStageByOrientKey (*MSBDWin_kStageByOrientKey_ref())
#define kStageFitAloneKey (*MSBDWin_kStageFitAloneKey_ref())
#define kStageGestureKey (*MSBDWin_kStageGestureKey_ref())
#define kStageIntentSizeKey (*MSBDWin_kStageIntentSizeKey_ref())
#if DEBUG
#define kStageLayoutNameKey (*MSBDWin_kStageLayoutNameKey_ref())
#endif
#if DEBUG
#define kStageSceneKey (*MSBDWin_kStageSceneKey_ref())
#endif
#define kStageTurnPlacedKey (*MSBDWin_kStageTurnPlacedKey_ref())
#define kVPNButtonKey (*MSBDWin_kVPNButtonKey_ref())
#define kVPNIconKey (*MSBDWin_kVPNIconKey_ref())
#define kWiFiButtonKey (*MSBDWin_kWiFiButtonKey_ref())
#define kWiFiIconKey (*MSBDWin_kWiFiIconKey_ref())
#endif
