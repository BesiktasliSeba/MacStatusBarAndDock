// MSBDLegacyEngines.x -- the Legacy Window Engines module of MacStatusBarCore (Wave 2 M09):
// Aerial 3.0 & 5.0, Zetsu, MilkyWay4, SofaScore quick relaunch, AerialHeld.h, and engine compatibility warnings.
// Mechanical move from StatusBar.x and AerialHeld.h; 14 named %groups, 0 ungrouped hooks, no %ctor.
#define LEGACY_ENGINES_MODULE_TU 1
#import <UIKit/UIKit.h>
#import <UIKit/UIGestureRecognizerSubclass.h>
#import <QuartzCore/QuartzCore.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <dlfcn.h>
#include <notify.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <unistd.h>
#include <fcntl.h>
#include <stdatomic.h>
#include <os/lock.h>
#include <sys/time.h>
#include <sys/sysctl.h>
#include <sys/stat.h>
#include <mach/mach.h>
#include <mach/mach_time.h>
#include <mach-o/loader.h>
#if __has_include(<ptrauth.h>)
#include <ptrauth.h>
#endif
#if __has_include(<substrate.h>)
#include <substrate.h>
#else
extern void MSHookMessageEx(Class _class, SEL message, IMP hook, IMP *old);
#endif
#if !DEBUG
#pragma clang diagnostic ignored "-Wunused-function"
#pragma clang diagnostic ignored "-Wunneeded-internal-declaration"
#pragma clang diagnostic ignored "-Wunused-variable"
#pragma clang diagnostic ignored "-Wunused-const-variable"
#endif
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunused-function"
#import "MSBDCoreInternal.h"
#import "MSBDPublishedExports.h"
#import "MSBDNativeWindowFinder.h"
#define MSBD_DMFINDERWINDOW_DECLARED 1
#define MSBD_DMQUICKLOOK_DECLARED 1
#define MSBD_DMFINDERITEM_DECLARED 1
#import "MSBDDesktopNotes.h"
#import "MSBDMacSwitcher.h"
#import "MSBDSystemUtilities.h"
#import "MSBDDisplayRegistry.h"
#import "MSBDInputRouter.h"
#import "MSBDDebugTriggers.h"
#include "A5FitPass.h"
#include "A5WakeFollow.h"
#include "A5LockCatch.h"
#include "WindowMinSize.h"
#include "WindowSnap.h"
#include "TitleBarRule.h"
#include "FitPlan.h"
#include "TurnPlace.h"
#include "KeyboardDock.h"
#include "KeyboardBehind.h"
#include "SMWindowKey.h"
#include "SMSwitchOn.h"
#include "../common/CrossPartAPI.h"
#include "../common/CrashGuard.h"
#include "../common/AerialTap.h"   // (Aerial's switch off for the length of a tap)
#include "../common/CrashStep.h"
#include "../common/EngineBuilds.h"
#import "../common/AerialRest.h"
#include "../common/AppWindowSize.h"
#include "../common/ShowResizeHandlesRule.h"
#include "../common/DockSide.h"
#include "../common/GuidedAccess.h"
#include "../common/ReduceMotion.h"
#include "../common/ShotMode.h"
#include "../common/VPNRespring.h"
#include "../common/AlertQueue.h"
#include "../common/MacPointerActive.h"
#include "../common/ZoomStill.h"
#include "../common/LaunchName.h"
#include "../common/IdlePulse.h"   // (looks by the clock, not by the tick: MSBDIdleEvery)
#import "MSBDGenie.h"
#import "../common/DockPicture.h"   // (a window goes into the picture of its Dock icon, not into its touch area)
#import "MSBDTilePlace.h"
#pragma clang diagnostic pop
#import "MSBDLegacyEnginesCore.h"
#import "MSBDLegacyEngines.h"

// ---- forward declarations for intra-module callers ----
static const void *kStageClosingKey;   // (defined below)
static void (^gNextSceneFrameDone)(void);   // (defined below, with the Zetsu code: FB06's green waits for the app's word through it)
static BOOL gLibraryDismissing;            // (the App Library on its way out: with its transition hooks below)
static CFTimeInterval gLibraryDismissingAt;
static const void *kFitSizeKey;   // (defined below)
static const void *kA5BornKey;   // (defined below)
static const void *kA5EntranceTargetKey, *kA5EntranceUntilKey;   // (defined with DMA5HoldEntranceFrame)
static void DMWatchDockChanges(void);
static void DMSMWatchTurn(void);
static void DMAerial5StartFrameWatcher(void);
static BOOL DMZetsuInstalled(void);
static NSArray<UIWindow *> *DMZetsuWindows(void);
static NSArray<UIWindow *> *DMZetsuAllWindows(void);
static NSString *DMZetsuWindowBundle(UIWindow *w);
static void DMZetsuClose(UIWindow *w);
static UIWindow *DMZetsuWindowFor(NSString *bundleID);
static void DMZetsuSurface(UIWindow *w);
static BOOL DMIconMenuOpen(void);
static BOOL DMDockIconMenuOpen(void);
static void DMAerial5SwallowPrefs(NSString *why);
static void DMAerial5GiveBackPrefs(NSString *why);
static UIWindow *DMAerialWindow(void);
static void DMA5SyncHostMaskBy(UIView *stage, const char *by);   // (Aerial 5's corner mask set from the app holder now: defined with DMA5SyncHostMask)
#if DEBUG
static void DMA5CornersInfo(void);   // (trigger a5corners: defined with DMA5SyncHostMask)
#endif
static BOOL DMLibraryVisible(void);
static BOOL DMSurfaceWindowForApp(NSString *bundleID);
static BOOL DMWindowMinimized(UIView *window);
static void DMInitSwitcherLog(void);   // (below: SpringBoard's switcher transition events)
static UIView *DMStageInnerView(UIView *stage);
static void DMMarkFreeWindow(NSString *bundleID);
static void DMZetsuMove(UIWindow *w, CGRect target, BOOL animated, void (^done)(void));
static BOOL DMStageStillZooming(UIView *stage);
static void DMA5HoldStageAt(UIView *stage, CGRect target, CFTimeInterval until);   // (defined with DMA5HoldEntranceFrame)
static CGRect DMA5StageFromWindow(CGRect r);   // (Aerial 5.x's stage for a window, and back: defined with its Mac geometry below)
static CGRect DMA5WindowFromStage(CGRect f);
static void DMFitRejoinAfterFullScreen(NSString *bundleID);
static void DMFitForgetFullScreenTile(NSString *bundleID, NSString *why);
static void DMFitFullScreenBackFree(NSString *bundleID);
static void DMFitPlaceAway(UIView *stage, CGRect frame);   // (1.8.8 H2: below, with gStageFrameBypass)
static SBApplication *DMActiveApp(void);
static void DMA5NoteProvisionalPlace(UIView *stage, CGRect placed);   // (1.7.5 item 11: a restored window placed with margins not measured yet)
static BOOL DMAerialStageLocked(UIView *stage);   // (Aerial's Lock Stage, read by name: with Aerial 5's drag below)
static void DMAerialPanFollow(UIView *stage, UIPanGestureRecognizer *g, BOOL after);
static void DMAerial5Lights(void);
static NSString *DMA5ActivitySignature(void);
static UIPanGestureRecognizer *DMA5AerialDrag(UIView *stage);
static NSString *DMA5AnimationsNote(UIView *stage);
static int DMA5AnimationsRunning(UIView *stage, CFTimeInterval now, double *longestLeft);
static void DMA5AnswerFitPass(UIView *stage, CFTimeInterval now);
static BOOL DMA5AnyStageShowing(void);
static BOOL DMA5BottomRounded(CALayer *l);
static void DMA5CatchBehindHide(UIView *stage);
static void DMA5CatchNewStages(void);
static void DMA5CatchNewStagesPass(void);
static BOOL DMA5ChipFlag(UIView *stage);
static UIView *DMA5ClipHostOf(UIView *in);
static void DMA5ClipHosts(UIView *stage, UIView *in, UIView *host);
static BOOL DMA5ClipsStale(UIView *in, UIView *host);
static UIView *DMA5ComingBackTop(void);
static BOOL DMA5CornerMinWatch(UIView *h);
static CGPoint *DMA5CornerOffsetAt(UIView *stage);
static BOOL DMA5CornersByMask(void);
static NSDictionary *DMA5CurrentPrefs(void);
static BOOL DMA5DragAllowedAt(UIView *stage, CGPoint p);
static void DMA5DragFollow(UIView *stage, UIPanGestureRecognizer *g, BOOL began);
static UIView *DMA5EarlyHolder(UIView *stage);
static void DMA5FitPicture(UIView *stage);
static void DMA5FixYoungStage(UIView *stage);
static void DMA5FollowEnd(UIView *stage);
static void DMA5FollowStart(UIView *stage, BOOL back, BOOL again);
static void DMA5FollowStep(UIView *st, CFTimeInterval now);
static BOOL DMA5HasSceneHostView(UIView *stage);
// (1.8.9.8: the restore after a respring, MSBDWindowCore.x)
MSBD_INTERNAL BOOL DMRestorePlannedFrame(NSString *bundleID, CGRect *frame);   // (MSBDWindowCore.x: where the restore brings this app's window back)
MSBD_INTERNAL void DMRestoreVeil(UIView *stage, NSString *bundleID);   // (MSBDWindowCore.x: kept invisible until the restored windows are shown together)
MSBD_INTERNAL CGFloat MSBDCornerGrabWindowsHeldUnder(void);   // (MSBDWindowState.x, 259c: the corner drag card's window level while the windows are held under it, else NAN)
static void DMA5HidePlaceholder(UIView *stage, NSString *from);
static void DMA5HideUntilShown(UIView *stage);
static void DMA5HoldEntranceFrame(UIView *stage);
static BOOL DMA5HolderClipped(UIView *in);
static UIColor *DMA5HolderFill(void);
static BOOL DMA5HostClipped(UIView *v, UIColor *fill);
static void DMA5InsetsChangedRelayout(UIEdgeInsets was);
static UIEdgeInsets DMA5InsetsOf(UIView *stage);
static BOOL DMA5InsetsSame(UIEdgeInsets a, UIEdgeInsets b);
static void DMA5InstallCatcher(void);
static BOOL DMA5IsHeldPicture(UIView *v);
static BOOL DMA5IsPerAppKey(NSString *k);
static BOOL DMA5IsSceneHost(UIView *v);
static BOOL DMA5KeepPlaceholder(void);
static NSArray<NSString *> *DMA5ListFiles(void);
static void DMA5LiveSize(UIView *stage, UIPanGestureRecognizer *g);
static BOOL DMA5LiveSizes(void);
static void DMA5LogCatch(UIView *stage, NSString *how);
static BOOL DMA5MacGeometry(void);
static void DMA5MaskCost(double spent, BOOL handler);
static void DMA5MaskDebugAtCommit(void);
static BOOL DMA5MaskStale(UIView *stage);
static void DMA5MaskTrace(UIView *stage, CGSize was, CGSize now);
static void DMA5MasksAtCommit(void);
static void DMA5MasksSync(const char *by);
static BOOL DMA5NoteActivity(void);
static void DMA5NoteSmoothTouch(UIView *stage, UITouch *touch);
static void DMA5NoteStageInsets(UIView *stage, UIEdgeInsets m, UIView *holder);
static id DMA5PicCompletion(id scene, id settings, id completion);
static void DMA5PictureBegin(UIView *stage, BOOL left);
static void DMA5PictureCheck(void);
static void DMA5PictureEnd(UIView *stage);
static void DMA5PictureFade(UIView *stage, NSString *why);
static void DMA5PictureLeakTest(UIView *stage);
static UIView *DMA5PictureView(UIView *stage);
static void DMA5ProvisionalPlaceCheck(UIView *stage, UIEdgeInsets m, UIView *holder);
static void DMA5ReloadPrefsCallback(CFNotificationCenterRef c, void *o, CFStringRef n, const void *obj, CFDictionaryRef info);
static CGRect *DMA5ResizeStartAt(UIView *stage);
static void DMA5RoundBottom(CALayer *l);
static long long DMA5SceneContent(NSString *bundle);
static void DMA5SetPref(NSString *k, id v);
static BOOL DMA5ShiftCornerOffset(UIView *stage, CGPoint d);
static void DMA5ShowNow(UIView *stage, NSString *why);
static BOOL DMA5ShowWaits(UIView *stage);
static CGFloat DMA5StageShift(void);
static void DMA5SyncHostMask(UIView *stage);
static void DMA5SyncHostMaskFor(UIView *stage, UIView *holder);
static BOOL DMA5TurnFadeNow(UIWindow *w);
static void DMA5TurnKeepInstall(void);
static void DMA5UnclipHosts(UIView *in);
static void DMA5WakeFrameWatcher(void);
static void DMA5WakeTraceLock(void);
static BOOL DMA5WakeTraceOn(void);
static void DMA5WakeTraceStart(NSString *why);
static NSString *DMA5WakeTraceState(UIView *st, CFTimeInterval now);
static NSDictionary<NSString *, id> *DMA5WantedPrefs(void);
static void DMA5WatchSceneHost(UIView *stage, NSString *bundle, int tick, CFTimeInterval readyAt);
static void DMA5WindowFrame(UIWindow *self, SEL _cmd, CGRect f);
static void DMA5WindowTransform(UIWindow *self, SEL _cmd, CGAffineTransform t);
static void DMAerial5AdoptNewStage(UIView *stage);
static void DMAerial5BeginEntrance(UIView *stage);
static void DMAerial5CatchChip(UIView *stage);
static void DMAerial5CheckWindowTurn(void);
static void DMAerial5DragGuard(UIView *stage);
static BOOL DMAerial5GestureLive(UIView *stage);
static BOOL DMAerial5HandGestureLive(UIView *stage);
static void DMAerial5HideLeftovers(UIView *stage);
static void DMAerial5PrefsWatch(void);
static void DMAerial5RestoreAfterLock(CFTimeInterval since);
static void DMAerial5Theme(UIView *stage);
static void DMAerial5ThemeIfChanged(UIView *stage);
static void DMAerial5Watch(void);
static void DMAerial5WatchLock(void);
static void DMAerialCheckItWorked(NSString *bundleID);
static BOOL DMAerialCompatible(void);
static CGFloat DMAerialDragTop(void);
static void DMAerialDropNote(UIView *stage, UIGestureRecognizerState s);
static BOOL DMAerialInstalled(void);
static BOOL DMAerialLockedDrag(UIView *stage, UIGestureRecognizer *g);
static void DMAerialMarkWorking(void);
static void DMAerialToFullScreen(UIView *stage);
static BOOL DMAerialToggleOn(void);
static CGRect DMAerialOpeningFor(NSString *bundleID, CGRect usable);
static void DMAerialTrigger(NSString *bundleID, CGRect frame);
static void DMAerialTrimFollow(UIView *stage, CGFloat dx, CGFloat dy);
static BOOL DMAppJustExited(NSString *b);
static void DMApplyGroupSlots(UIView *fresh);
static void DMApplySideChoice(UIView *stage, NSString *newBundle, NSString *leftBundle, NSString *rightBundle, NSString *side);
static void DMApplyWindowLevel(void);
static void DMBeginStageEntrance(UIView *stage, UIView *inner);
static BOOL DMBeingSwitchedOff(void);
static BOOL DMBringFullScreenAppForward(NSString *bundleID);
static void DMCascadeStage(UIView *stage);
static void DMCheckEngineWarnings(void);
static void DMCollectContextLayerHosts(UIView *v, NSMutableArray *out);
static void DMCollectStages(UIView *v, int depth, NSMutableArray *out);
static void DMDarkenStageBase(UIView *stage);
static CGFloat DMDesiredWindowLevel(void);
static void DMDockChangedRelayout(NSString *why);
static CGRect DMDockTargetFor(NSString *bundle, NSString **what);
static NSDictionary *DMDomainPrefs(NSString *domain);
static void DMDropLights(UIView *stage, UIView *realLights);
static BOOL DMEngineGiveBackDomain(NSString *tag, NSString *domain, NSString *notify);
static BOOL DMEngineHelperInstalled(void);
static void DMEngineHoldDomain(NSString *tag, NSString *domain, NSDictionary *wanted, NSString *notify, NSString *why);
static NSString *DMEnginePrefsBackupDir(NSString *tag);
static void DMEnginePrefsGiveBack(NSString *engineTag, NSString *why);
static void DMEnginePrefsWatch(void);
static void DMEngineStyleWatch(void);
static NSString *DMEngineWarningText(NSString *lib, NSString *version, BOOL *needed);
static CGSize DMEngineWindowMin(void);
static BOOL DMEnlargeNewWindow(UIView *window);
static void DMExpandWindowToFullScreen(AXWindowView *window, NSString *bundleID, id sender);
static NSArray<NSString *> *DMFitAloneJoin(NSArray<NSString *> *part, NSMutableArray<NSString *> *fresh);
static void DMFitForgetFullScreenWayBack(NSString *bundleID, NSString *why);
static void DMFitFullScreenAppGone(NSString *bundleID);
static void DMFitFullScreenOpensNew(NSString *bundleID);
static void DMFitFullScreenTileGoes(NSString *bundleID, NSString *why);
static void DMFitIfNeeded(UIView *window);
static BOOL DMFitOpensBesideMinimized(UIView *stage, NSString *me, NSMutableArray<NSString *> *group, NSArray<NSString *> *loose);
static void DMFitShownAgain(NSString *bundleID);
static void DMFitWindowContent(UIView *window, BOOL swapForLandscape);
static id DMFloatingDockController(void);
static SBApplication *DMForceQuitTargetApp(void);
static BOOL DMFullScreenAppInFront(void);
static BOOL DMFullScreenAppTyping(void);
static BOOL DMGestureTargetFirst(UIGestureRecognizer *g, id target, SEL action);
static void DMHomeFolderMovedOn(NSString *what);
static BOOL DMHomeFolderOpenNow(void);
static BOOL DMHomeFolderShowing(void);
static void DMHookAerialObfuscated(void);
static NSString *DMIconViewApp(id iconView);
static void DMInitTurnProbe(void);
static void DMInstallAppExitForget(void);
static void DMInstallIconMenuFilter(void);
static void DMInstallZetsuObserverGuard(void);
static BOOL DMIsZetsuWindow(id v);
static void DMKeepFit(UIView *window);
static void DMLibTrans(id self, SEL _cmd, BOOL transitioning);
static void DMLibVisibleTrans(id self, SEL _cmd, BOOL visible, BOOL transitioning);
static void DMLibraryTransitionFade(BOOL comingBack);
static void DMLibraryTransitionInstall(void);
static BOOL DMMSWKeepAwayHidden(UIView *v, BOOL hidden);
static UIView *DMMakeStageLightsFor(UIView *stage);
static void DMMarkOwnPlace(UIView *stage, CGRect frame);
static void DMMarkStagePlaced(UIView *stage, CGRect frame);
static const char *DMMenuActionImage(UIMenuElement *el);
static UIMenu *DMMenuEngineItems(UIMenu *m, BOOL dropZetsu, BOOL greyEngines);
static void DMMilkyWayAskFrame(NSString *bundleID, CGRect frame);
static void DMMilkyWayCloseDeadWindows(void);
static BOOL DMMilkyWayContentCaughtUp(UIView *window);
static void DMMilkyWayHoldPrefs(NSString *why);
static UIWindow *DMMilkyWayLayer(void);
static void DMMilkyWayRefreshLayers(UIView *window, NSString *why);
static BOOL DMMilkyWayTakeAskedFrame(NSString *bundleID, CGRect *frame);
static void DMMilkyWayToFullScreen(AXWindowView *window, NSString *bundleID, id sender);
static void DMMilkyWayVeilCheck(UIView *window, UIView *veil, CFTimeInterval born);
static NSUInteger DMMilkyWayWindowCount(void);
static void DMMinimizeAnimate(UIView *window, CGAffineTransform away, void (^done)(BOOL));
static BOOL DMMinimizeFlies(CGAffineTransform away);
static void DMMinimizeStage(UIView *stage);
static void DMMinimizeWindow(UIView *window);
static CGAffineTransform DMMinimizedTransform(UIView *window);
static CGRect DMNoFitFrame(void);
static BOOL DMOpensAtOwnPlace(NSString *bundleID);
static CGPoint DMPanDownPointOnScreen(UIPanGestureRecognizer *g, UIWindow *w, CGRect *frame);
static BOOL DMPreSideTileFor(NSString *bundleID, CGRect *frame);
static long long DMPrefsFileSig(NSString *domain);
static void DMRecordDockRecents(double seconds);
static void DMRecordStages(double seconds);
static void DMRefitStageScene(UIView *stage);
static void DMRememberFitForFullScreen(NSString *bundleID);
static void DMRepairShrunkenStage(UIView *stage);
static void DMResetSceneFrame(UIView *window);
static void DMResetSceneFrameForBundle(NSString *bundleID);
static void DMRestoreAnimate(UIView *window);
static void DMRestoreStage(UIView *stage);
static void DMRestoreStageNow(UIView *stage);
static void DMRestyleZetsuWindow(UIWindow *w);
static NSDictionary<NSString *, NSString *> *DMSMLayoutsFor(NSDictionary<NSString *, NSValue *> *frames);
static NSDictionary<NSString *, NSString *> *DMSMLayoutsNow(void);
static void DMSMRoomWaitLift(void);
static NSDictionary<NSString *, NSString *> *DMSMRoomWaitMerged(NSDictionary<NSString *, NSString *> *notes);
static void DMSMRoomWaitNote(NSDictionary<NSString *, NSValue *> *frames);
static NSString *DMSMShapeKey(CGSize s);
static BOOL DMSMSpotlightHolds(void);
static void DMSMTurnForget(NSSet<NSString *> *keys, NSString *why);
static void DMSMTurnForgetClosed(void);
static void DMSMTurnForgetOpening(NSString *opening);
static NSMutableDictionary<NSString *, NSString *> *DMSMTurnLayouts(void);
static NSMutableDictionary<NSString *, NSString *> *DMSMTurnLayoutsFrom(NSDictionary *st);
static void DMSMTurnNote(void);
static NSSet<NSString *> *DMSMWindowKeysAfterStart(NSArray *stages);
static NSSet<NSString *> *DMSMWindowKeysIn(NSArray *stages);
static void DMSetSideChoiceGroup(NSString *newBundle, NSString *leftBundle, NSString *rightBundle, NSString *side);
static void DMSettleWindowContent(UIView *window);
static void DMShowMilkyWayVeil(UIView *window);
static void DMShrinkCoverInto(UIView *window);
static CGRect DMSideChoiceFrame(NSString *newBundle, NSString *leftBundle, NSString *rightBundle, NSString *side);
static int DMSofaLayout(void);
static void DMSofaRelaunch(UIView *window, CGFloat width, int layout);
static UIView *DMSofaVeil(UIView *window);
static UIView *DMSofaWindow(CGFloat *contentWidth);
static CGFloat DMSpringBoardDockHeight(void);
static void DMStageLightAction(UIView *stage, NSInteger which);
static void DMStyleStage(UIView *stage);
static BOOL DMThirdWindowSides(NSString *bundleID, NSString **leftOut, NSString **rightOut);
static void DMTileOpenWindows(void);
static BOOL DMTypingRuleForEngine(void);
static void DMUpdateFocusCatchers(void);
static void DMVeilCheck(UIView *stage, UIView *veil, CFTimeInterval born);
static NSUInteger DMVisibleWindowCount(void);
static void DMWatchBrightness(double seconds);
static void DMWatchFitToggle(void);
static void DMWatchSofaScore(void);
static void DMWatchTurnLoop(void);
static void DMWatchWhite(double seconds);
static void DMWatchZetsu(void);
static UIWindow *DMWindowLayer(void);
static BOOL DMWriteDomainFile(NSString *domain, NSDictionary *contents);
static void DMZetsuAdopt(UIWindow *w);
static void DMZetsuAdoptContent(UIView *host, UIView *v);
static void DMZetsuApplyLevels(void);
static void DMZetsuAskFrame(NSString *bundleID, CGRect frame);
static void DMZetsuAskWhenClosed(NSString *bundleID);
static BOOL DMZetsuCannotHost(NSString *bundleID);
static BOOL DMZetsuContentFlexed(UIView *v, CGSize *hostSize);
static void DMZetsuContentRefused(UIView *v, NSString *what);
static id DMZetsuController(UIWindow *w);
static NSString *DMZetsuDescribe(UIWindow *w);
static void DMZetsuFitLayerHosts(UIView *content);
static void DMZetsuFitStack(UIWindow *w);
static void DMZetsuFixScale(UIWindow *w);
static id DMZetsuGuardAddBlock(id self, SEL _cmd, NSString *name, id obj, NSOperationQueue *queue, id block);
static void DMZetsuHoldPrefs(NSString *why);
static void DMZetsuInstallLights(UIWindow *w);
static void DMZetsuKeyboardOut(NSString *why);
static void DMZetsuLaunch(NSString *bundleID);
static void DMZetsuMacShape(UIWindow *w, UIView *menu, UIView *toolbar);
static void DMZetsuNoteTouchDown(UIWindow *w, NSSet<UITouch *> *touches);
static void DMZetsuNoteTouchNow(UIWindow *w, NSSet<UITouch *> *touches);
static NSArray<UIWindow *> *DMZetsuOrdered(void);
static CGPoint DMZetsuPanPointOnScreen(UIPanGestureRecognizer *g, UIWindow *w);
static void DMZetsuRaise(UIWindow *w);
static void DMZetsuStopClosedRetry(void);
static void DMZetsuSyncAppOrientation(UIWindow *w);
static void DMZetsuSyncOrder(NSArray<UIWindow *> *all);
static void DMZetsuSyncOrientation(NSArray<UIWindow *> *all);
static BOOL DMZetsuTakeAskedFrame(NSString *bundleID, CGRect *frame);
static void DMZetsuTap(UIWindow *w);
static void DMZetsuToFullScreen(UIWindow *w);
static BOOL DMZetsuWindowOnItsWay(NSString *bundleID);
static BOOL MSBDA5EarlierBuildRan(NSDictionary *cur);
static NSDictionary<NSString *, id> *MSBDA5EarlierHeld(void);
static NSDictionary<NSString *, id> *MSBDA5HeldPrefs(BOOL ios16, BOOL sideHalves);
static BOOL MSBDA5IsPerAppKey(NSString *k);
static NSDictionary *MSBDA5MarkValues(NSDictionary *user);
static NSArray<NSString *> *MSBDA5RecordUser(NSMutableDictionary *user, NSDictionary *cur, NSDictionary *wanted, BOOL olderCopy);
static void MSBDA5UserBackFromMark(NSMutableDictionary *user, NSDictionary *mark);
static void h5_fit(id self, SEL _cmd);
static void h5_flex(id self, SEL _cmd, CGRect bounds);
static void h5_forceBg(id self, SEL _cmd, BOOL flag, id app);
static void h5_minimize(id self, SEL _cmd);
static void h5_minimizeT(id self, SEL _cmd, CGAffineTransform t);
static void h5_pan(id self, SEL _cmd, id gesture);
static void h5_removeSafely(id self, SEL _cmd);
static void h5_resizeBR(id self, SEL _cmd, id gesture);
static void h5_restore(id self, SEL _cmd);
static void h5_save(id self, SEL _cmd);
static void h5_setFg(id self, SEL _cmd, id app, BOOL value);

// ==== SECTION: AerialHeld.h ====
// AerialHeld.h -- Aerial 5's own settings while it is our engine (StatusBar.x DMAerial5SwallowPrefs): the values held, and which values in
// Aerial's preferences are the user's own. Plain Foundation: StatusBar.x passes what it read on the iPad; the Mac test (tools/test-aerialheld.sh)
// passes made-up preferences.
//  - Held: Aerial's own default for each setting, except what our integration needs otherwise: its window menu's Minimize off and its bottom
//    handle in Resize Mode (both lead to Aerial's round chip otherwise), "Use New Rotation Method" on for iOS 16 / off for iOS 15 (the other value
//    draws the windows sideways), and its four rows in an app icon's Haptic Touch menu off: "Enable/Disable Flex Resize" and "Enable/Disable
//    Keyboard Avoidance" change per-app state that is neutralised anyway; "Open in Aerial" and "Remove Stage State" do nothing while we wrap Aerial,
//    since our windowing opens and places the windows (1.8.1 item 4, KT). Off in Aerial's own settings, Aerial adds none of them to any menu: the
//    Mac look and iPadOS's own. They come back with the user's own settings, when Aerial stops being our engine (windowing off, another engine,
//    Mac Status Bar switched off or removed).
//  - The user's own: a value in Aerial's preferences that is not the one held was set in Aerial's own Settings page since the user's copy was
//    made, so it goes into the copy (and the held one back into Aerial's preferences). A value an earlier build held there is ours, not the
//    user's, until this build has brought the copy up to date once: 1.8.0 and earlier held Open in Aerial and Remove Stage State on (Aerial's
//    default), so on the first pass after an update their "on" is not the user's (a user who had them off keeps off in the copy).
//  - Down to an earlier build and back up (code review 1.8.1, 6): an earlier build sees our "off" for those two rows in Aerial's preferences and records it as the user's, then holds them
//    on; back here that "on" was recorded as the user's, as the mark was still there, so a user who had them off got them on. The down leg cannot be fixed in builds already out. The
//    mark keeps this build's copy of those keys, which no earlier build touches: both rows on in Aerial's preferences at once mean an earlier build ran (from Aerial's own Settings page one
//    changes at a time, and a pass 0.3 s later holds it off again): not the user's, and the copy gets back what the mark kept, for those who had them on and those who had them off.
#import <Foundation/Foundation.h>

// (ios16: iPadOS 16 or later; sideHalves: this Aerial build has 5.1's left and right halves in its Split Stage menu)
static NSDictionary<NSString *, id> *MSBDA5HeldPrefs(BOOL ios16, BOOL sideHalves) {
    NSMutableDictionary *w = [@{ @"useNewDesign": @YES, @"useNewRotationMethod": @(ios16), @"ccToggleAutoStage": @YES,
              @"minusHandleDefaultSwipeMode": @1, @"switcherGestureType": @0,
              @"contextMenu_showOpenApp": @YES, @"contextMenu_showMaximize": @YES, @"contextMenu_showMinimize": @NO, @"contextMenu_showSplitStage": @YES,
              @"contextMenu_showTrimMode": @YES, @"contextMenu_showLockStage": @YES, @"contextMenu_showClose": @YES,
              @"splitMenu_showUpperHalf": @YES, @"splitMenu_showLowerHalf": @YES, @"splitMenu_showUpperThird": @YES, @"splitMenu_showMiddleThird": @YES, @"splitMenu_showLowerThird": @YES,
              @"shortcut_openInAerial": @NO, @"shortcut_flexResize": @NO, @"shortcut_keyboardAvoidance": @NO, @"shortcut_removeState": @NO } mutableCopy];
    if (sideHalves) { w[@"splitMenu_showLeftHalf"] = @YES; w[@"splitMenu_showRightHalf"] = @YES; }
    return w;
}
// The values earlier builds held for the keys held differently now (see above).
static NSDictionary<NSString *, id> *MSBDA5EarlierHeld(void) { return @{ @"shortcut_openInAerial": @YES, @"shortcut_removeState": @YES }; }
// The name of the mark kept in the user's copy's folder once this build has brought the copy up to date (from then on an "on" there is the user's): a property list of the copy's values
// of the keys earlier builds held differently (MSBDA5MarkValues). A beta's mark is an empty file: nothing to give back then.
#define MSBD_A5_COPY_MARK @"HeldShortcutsOff"

static NSDictionary *MSBDA5MarkValues(NSDictionary *user) {
    NSMutableDictionary *m = [NSMutableDictionary dictionary];
    for (NSString *k in MSBDA5EarlierHeld()) if (user[k]) m[k] = user[k];
    return m;
}
// Aerial's preferences now (`cur`) hold what only an earlier build holds: every one of those keys at its earlier value, at once.
static BOOL MSBDA5EarlierBuildRan(NSDictionary *cur) {
    NSDictionary *earlier = MSBDA5EarlierHeld();
    for (NSString *k in earlier) if (![cur[k] isEqual:earlier[k]]) return NO;
    return YES;
}
// Back from an earlier build: the copy's values of those keys as the mark kept them (a key the mark does not have was not in the copy: Aerial's default). No mark's values (nil): left as they are.
static void MSBDA5UserBackFromMark(NSMutableDictionary *user, NSDictionary *mark) {
    if (![mark isKindOfClass:[NSDictionary class]]) return;
    for (NSString *k in MSBDA5EarlierHeld()) { if (mark[k]) user[k] = mark[k]; else [user removeObjectForKey:k]; }
}
// Per-app state Aerial mirrors into its preferences (its Settings switches; Aerial itself ignores them): never the user's to keep.
static BOOL MSBDA5IsPerAppKey(NSString *k) { return [k hasPrefix:@"flexResizeDisabled_"] || [k hasPrefix:@"keyboardAvoidanceEnabled_"]; }

// The user's copy brought up to date with Aerial's preferences now (`cur`): returns the keys recorded as the user's new values. olderCopy: the copy
// was last brought up to date by an earlier build (no mark yet), so a value it held is still ours. Aerial's own other keys that are gone from its
// preferences are dropped from the copy too (mirrored).
static NSArray<NSString *> *MSBDA5RecordUser(NSMutableDictionary *user, NSDictionary *cur, NSDictionary *wanted, BOOL olderCopy) {
    NSMutableArray *recorded = [NSMutableArray array];
    NSDictionary *earlier = olderCopy ? MSBDA5EarlierHeld() : @{};
    for (NSString *k in cur) {
        id v = cur[k], w = wanted[k];
        if (w && [v isEqual:w]) continue;   // still ours
        if (w && earlier[k] && [v isEqual:earlier[k]]) continue;   // held there by an earlier build: ours too
        if (![user[k] isEqual:v]) { user[k] = v; [recorded addObject:k]; }   // changed in Aerial's own Settings since: that is the user's value now
    }
    for (NSString *k in [user allKeys]) if (!wanted[k] && !MSBDA5IsPerAppKey(k) && !cur[k]) [user removeObjectForKey:k];   // Aerial's own other keys: mirrored
    return recorded;
}
// ==== END SECTION: AerialHeld.h ====
// ==== end AerialHeld ====

static BOOL DMAerialCompatible(void) {
    if (gAerialFlavor >= 0) return gAerialFlavor != 0;
    Class stage = objc_getClass("AerialStage");
    if (!stage || !objc_getClass("AerialCore")) return NO;   // not loaded (yet): ask again later
    if (!DMAerialBuildTested()) { gAerialFlavor = 0; return NO; }
    NSArray<NSString *> *required = @[@"initWithBundleID:", @"minimizeStage", @"handleResizeBR:", @"handlePan:", @"_adjustStageToFitScreenIfNeeded"];
    BOOL named = YES;
    for (NSString *name in required) if (![stage instancesRespondToSelector:NSSelectorFromString(name)]) { named = NO; break; }
    if (named) { gAerialFlavor = 3; return YES; }
    NSMutableArray<NSString *> *missing = [NSMutableArray array];
    // Crash-loop guard (new code path, and two SpringBoard crashes in a row mean Safe Mode): a marker is written when the 5.0 integration
    // switches on and removed 30 s later. Finding it at startup means the previous SpringBoard ENDED inside that window -- but an ordinary respring
    // (Settings, sbreload, a quick second respring) ends it too, and the old guard then switched the integration off for no reason (Phase 1 finding).
    // So the marker only counts when there is evidence of a real crash since it was written: a SpringBoard crash report newer than the marker, or
    // the Safe Mode file. The crash report is written by ReportCrash a moment after the crash, possibly after this SpringBoard started, so while
    // the marker is there and no evidence has shown up yet, the decision waits until this process is 6 s old (the integration just starts later).
    static const char *kProbation = "/tmp/macstatusbar-aerial5-probation";
    struct stat probation;
    if (stat(kProbation, &probation) == 0) {
        BOOL crashed = DMSpringBoardCrashedSince(probation.st_mtime);
        if (!crashed && DMProcessAge() < 6.0) { gAerialGuardWaiting = YES; return NO; }   // ask again on a later tick
        gAerialGuardWaiting = NO;
        unlink(kProbation);
        if (crashed) {
            gAerialFlavor = 0;
            MSBDAerialRestSay();   // (Settings says it in the Window Engine group: common/AerialRest.h)
            DMLog(@"[aerial] the previous SpringBoard crashed right after the Aerial 5.0 integration switched on (crash report / Safe Mode found): it stays off for this run (respring to try again)");
            return NO;
        }
        DMLog(@"[aerial] the previous SpringBoard ended within 30 s of switching the Aerial 5.0 integration on, but without a crash (an ordinary respring): integration stays on");
    }
    DMInstallDeathLog();
    if (DMAerialResolveObfuscated(missing)) {
        int fd = open(kProbation, O_CREAT | O_WRONLY, 0644); if (fd >= 0) close(fd);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(30 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ unlink(kProbation); });
        gAerialFlavor = 5;
        NSMutableArray *pairs = [NSMutableArray array];
        for (NSString *k in [gAerialSelMap.allKeys sortedArrayUsingSelector:@selector(compare:)]) [pairs addObject:[NSString stringWithFormat:@"%@=%@", k, gAerialSelMap[k]]];
        DMLog([NSString stringWithFormat:@"[aerial] obfuscated Aerial build: every role resolved (minimize takes a transform: %d): %@", gAerialMinimizeTakesTransform, [pairs componentsJoinedByString:@" "]]);
        return YES;
    }
    gAerialFlavor = 0;
    DMLog([NSString stringWithFormat:@"[aerial] this Aerial build renamed the methods our integration needs and these could not be identified with certainty: %@ -- Aerial integration stays off rather than hook a guess", [missing componentsJoinedByString:@", "]]);
    return NO;
}
// Opens an app in an Aerial window. On 3.0 our +triggerAerialForBundle:withFrame: hook sends the app its window size before it launches (a cold
// launch that only learns its small size later can hang); 5.0 cannot be hooked, so the size is sent here, before the call, instead.
static UIPanGestureRecognizer *DMA5AerialDrag(UIView *stage);
static BOOL DMA5DragAllowedAt(UIView *stage, CGPoint p);
// Aerial installed but not working (Aerial 5.0 right after a fresh install, before its license check and its own respring: its classes are there, but
// asking it for a window does nothing). Any Aerial window seen in this SpringBoard -- by any path: a tap on an icon, our menus, the stage list, a new
// window's veil -- proves it works (2026-09-26, M1: Photos opened from inside the full-screen Camera got its window, but the check 3 s later did not
// find it, and earlier windows opened by icon taps had never been counted: a false "not active" note). Until then, each window we ask for is checked 3 s later; if none
// came, Aerial counts as not working for the rest of this run: the engine is "none" (apps open full screen, as without our tweak) and that app is
// opened full screen now. The next SpringBoard (Aerial's own respring after activation) tries again.
static BOOL gAerialSeenWindow = NO, gAerialNotWorking = NO;
static BOOL gAerialNotePending = NO;   // (DMCheckAerialNote: tell the user, once per SpringBoard run)
// Once Aerial has made a window on this iPad it is activated for good (2026-09-26: once it is seen active on a device it is never
// checked again): that is saved (aerialSeenWorking, with the welcome's other one-time marks) and the 3 s check never runs again.
static void DMAerialMarkWorking(void) {
    gAerialSeenWindow = YES;
    static BOOL saved = NO;
    if (saved || gAerialFlavor != 5) return;   // (the saved mark is about Aerial 5.0's activation only)
    saved = YES;
    if (!DMWelcomePref(CFSTR("aerialSeenWorking"))) { DMWelcomeSetPref(CFSTR("aerialSeenWorking"), kCFBooleanTrue); DMLog(@"[aerial] Aerial made a window: saved as working on this iPad, never checked again"); }
}
static void DMAerialCheckItWorked(NSString *bundleID) {
    if (gAerialFlavor != 5) return;   // (only Aerial 5.0 has an activation; 3.0 always works once loaded)
    if (gAerialSeenWindow || !bundleID.length) return;
    if (DMWelcomePref(CFSTR("aerialSeenWorking"))) { gAerialSeenWindow = YES; return; }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (gAerialSeenWindow || gAerialNotWorking) return;
        if (DMStageForBundle(bundleID) || DMAerialStages().count) { DMAerialMarkWorking(); return; }
        gAerialNotWorking = YES;
        gAerialNotePending = YES;
        DMInvalidateEngineCache();
        DMLog([NSString stringWithFormat:@"[aerial] no window came 3 s after asking Aerial for %@ (Aerial not working yet, e.g. not activated): our window engine stays off until the next respring; the app opens full screen", bundleID]);
        if (![[DMFrontApp() bundleIdentifier] isEqualToString:bundleID]) DMOpenFullScreen(bundleID);
    });
}
__attribute__((visibility("hidden"))) BOOL MSBDWebAppEngineBlocksOpen(NSString *bundleID);   // (372: MSBDWebAppDock.m)
static void DMAerialTrigger(NSString *bundleID, CGRect frame) {
    if (bundleID.length && MSBDWebAppEngineBlocksOpen(bundleID)) return;   // (372: before DMAerialCheckItWorked, which would mark Aerial broken after 3 s)
    if (MSBDMemoryHoldOpen(bundleID, ^{ DMLaunchIntoTile(bundleID, frame); })) return;   // (quit a moment ago: Aerial would take the new window for the old one, QuitPurge.h)
    if (!DMAppNeedsFullScreen(bundleID)) DMAerialCheckItWorked(bundleID);   // (a full-screen-only app is never asked for, so no window is expected)
    if (DMAppNeedsFullScreen(bundleID)) {
        DMLog([NSString stringWithFormat:@"[fullscreenonly] %@ cannot live in a window: opened full screen instead of an Aerial window", bundleID]);
        dispatch_async(dispatch_get_main_queue(), ^{ DMOpenFullScreen(bundleID); });
        return;
    }
    if (gAerialFlavor == 5 && bundleID.length) DMSendWindowSize(bundleID, CGSizeMake(MAX(0, frame.size.width - 12.0), MAX(0, frame.size.height - 33.0)));   // 5.0: the app sits 6 pt in at the sides, 13 pt below the top and 20 above the bottom (measured live)
    if (DMTestFlag("/tmp/msb-aerial-simdead")) { DMLog(@"[aerial] (test) Aerial not asked: acting as an Aerial that does not work yet"); return; }   // debug: simulates a not-yet-activated Aerial
    ((void (*)(id, SEL, id, CGRect))objc_msgSend)((id)objc_getClass("AerialCore"), NSSelectorFromString(@"triggerAerialForBundle:withFrame:"), bundleID, frame);
    if (gAerialFlavor == 5) {   // style the new window before it is ever drawn in Aerial's own (white) look, then keep at it while it fades in
        extern void DMAerial5WatchNow(void);
        DMAerial5WatchNow();
        DMLog([NSString stringWithFormat:@"[aerial5] %@ triggered: its window %@ right after the call", bundleID, DMStageForBundle(bundleID) ? @"exists (styled before its first frame)" : @"does not exist yet"]);
        for (int i = 1; i <= 40; i++) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(i * 0.016 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMAerial5WatchNow(); });
    }
}
static BOOL DMAerialInstalled(void) { return objc_getClass("AerialCore") != Nil && !gAerialNotWorking && DMAerialCompatible(); }
// A tap that Aerial would open as a window by itself: kept too while the app's quit still ends (DMAerialTrigger).
static BOOL DMAerialHoldsTap(NSString *bundleID) {
    if (!bundleID.length || DMActiveEngine() != DMEngineAerial) return NO;
    return MSBDMemoryHoldOpen(bundleID, ^{ DMLaunchIntoTile(bundleID, DMAerialOpeningFor(bundleID, DMLayoutFrame(@"fill"))); });
}
// Aerial's Control Center toggle ("open new apps as windows"): a plain boolean in Aerial's own preferences, read the same way Aerial reads it.
static BOOL DMAerialToggleOn(void) {
    CFPreferencesAppSynchronize(CFSTR("com.uzra.aerial"));
    Boolean valid = false;
    Boolean on = CFPreferencesGetAppBooleanValue(CFSTR("AerialEnabled"), CFSTR("com.uzra.aerial"), &valid);
    return valid && on;
}

// ---- MilkyWay windows behind full-screen apps ------------------------------------------------------------------
// MilkyWay's window layer floats at window level 1033, above everything, so its windows covered every full-screen app.
// Now the layer sits just above the Home Screen (below every app window) while an app is full screen, and goes back to
// the front on the Home Screen. The windows and their apps keep running either way; only their stacking changes. They
// come forward over a full-screen app when a new window is opened, or from the app menu's "Show Windows".
static const CGFloat kMilkyWayFrontLevel = 1033.0;
static const CGFloat kMilkyWayBackLevel = -0.5;      // above the Home Screen (-2), below the apps (0 and up)
static BOOL gFlexResize = YES;                       // apps re-lay out to their window's size (Aerial style) instead of MilkyWay scaling a full-screen picture
static BOOL gWindowsBehindApps = YES;                // Settings > Mac Status Bar > Window Buttons
static BOOL gWindowsPinnedForward = NO;              // brought over the current full-screen app on purpose
static BOOL gFullScreenRaised = NO;                  // its Dock icon brought the full-screen app over the windows (also with Windows Behind Full-Screen Apps off)
static BOOL gDockMenuOpen = NO;                      // a Dock icon's Haptic Touch menu is showing
static __weak UIWindow *gDockMenuWindow = nil;       // the Dock's window that holds it (DMNativeFrontLevel: our native windows go just under it)
static BOOL gHomeMenuOpen = NO;                      // a Home Screen icon's Haptic Touch menu is showing (the windows fade like for the App Library)
static BOOL DMIconMenuOpen(void) { return gDockMenuOpen || gHomeMenuOpen; }   // (the menu-closing wait, DMWaitForContextMenu)
// A Home Screen folder is what the user is looking at (1.7.9): it opens in the Home Screen's own window, under every window, like the icon menus --
// opened from the Finder menu's folder rows (FinderFolders.h) it came up behind a Finder window (A12Z 18.5, 2 Nov) --, so the windows step aside
// the same way while it is. From the folder's own opening until it closes or an app or a window comes to the front (common/HomeFolderRule.h):
// iPadOS keeps a folder open behind the app launched from it, and with -hasOpenFolder alone every window, that app's included, faded away and
// took no touches for as long as the folder stayed open behind it (17.5.1, Stage Manager engine, 2 Nov; code review).
static MSBDHomeFolderState gHomeFolder;
static BOOL DMHomeFolderOpenNow(void) { return [DMBoolStr(DMCall(DMSBManager("SBIconController"), @"iconManager"), @"hasOpenFolder") isEqualToString:@"Y"]; }
static SBApplication *DMActiveApp(void);
static BOOL DMHomeFolderShowing(void) {   // (one look: the watcher's fades and the native windows' tick ask it)
    BOOL open = DMHomeFolderOpenNow(), was = gHomeFolder.showing;
    if (!open && !gHomeFolder.wasOpen) return NO;   // (no folder: nothing more to read)
    uint64_t front = open ? MSBDHomeFolderFrontID([DMActiveApp() bundleIdentifier].UTF8String) : 0;   // (the menu bar's app: an engine's front window, else the full-screen app)
    BOOL covered = open && !gHomeFolder.wasOpen && (DMSMEngine() ? DMSMFrontIsFullScreen() : DMFrontApp() != nil);   // (only asked as it opens)
    BOOL showing = MSBDHomeFolderStep(&gHomeFolder, open, front, covered) != 0;
    if (open && covered) DMLog(@"[folder] a folder opened behind a full-screen app: the windows stay");
    if (was && !showing && open) DMLog([NSString stringWithFormat:@"[folder] %@ came to the front: the windows come back, the folder stays open behind them", [DMActiveApp() bundleIdentifier]]);
    return showing;
}
static void DMHomeFolderMovedOn(NSString *what) {   // (an app icon tapped, a native window made active: DMHomeFolderTapInstall, NativeWindow.h)
    BOOL was = gHomeFolder.showing;
    MSBDHomeFolderMovedOn(&gHomeFolder, DMHomeFolderOpenNow());
    if (!was) return;
    DMLog([NSString stringWithFormat:@"[folder] %@: the windows come back, the folder stays open behind them", what]);
    dispatch_async(dispatch_get_main_queue(), ^{ DMSyncWindowFade(); });   // (now, not at the next tick: with the app's own opening)
}
static BOOL DMDockIconMenuOpen(void) { return gDockMenuOpen; }
// A full-screen app sitting behind windows still shows through around them; tapping that visible part reclaims the status bar's name and traffic lights
// for it, the same way clicking a partly-covered window's visible edge focuses it on a Mac, even though the windows stay exactly where they are (on
// top). A tap on a window (DMRaiseStageForBundle) gives it back; so does the front app itself changing (a fresh value here is only ever meaningful for
// the app it was set for).
static NSString *gFullScreenActivatedBundle = nil;

static UIWindow *DMMilkyWayLayer(void) {
    Class layerClass = objc_getClass("AXPassthroughWindow");
    return [layerClass respondsToSelector:@selector(sharedInstance)] ? ((id (*)(id, SEL))objc_msgSend)((id)layerClass, @selector(sharedInstance)) : nil;
}
// A window minimized with the orange button stays alive (its app keeps running with all its state) but is hidden.
static const void *kMinimizedKey = &kMinimizedKey;
static BOOL DMWindowMinimized(UIView *window) { return [objc_getAssociatedObject(window, kMinimizedKey) boolValue]; }
static const void *kStageHiddenKey = &kStageHiddenKey;   // an Aerial stage we minimized the MilkyWay way (shrunk toward the Dock and hidden)
// Mac Switcher desktops (MacSwitcher.h): a window on another desktop than the current one is "away" -- hidden, its app in the background, and left
// out of DMAerialStages() (so menus, counts, layouts and focus only ever see the current desktop's windows; DMAerialStagesAll() has them all).
static const void *kMSWAwayKey = &kMSWAwayKey;
static NSUInteger gMSWAwayCount = 0;   // (how many stages are away: 0 = DMAerialStages() is the plain list)
// MilkyWay4's windows on screen: shown, not minimized, not on another Mac Switcher desktop (kMSWAwayKey) and not on their way out (our closing mark,
// which MilkyWay's own close sets too: -closeButtonAction:, below; MilkyWay keeps a closed window in its layer for its animation). Every window on
// MilkyWay's layer that was not minimized counted, so with Mac Switcher desktops the other desktops' windows and closing ones did too: Minimize All
// stayed enabled and did nothing, a Dock tap on the full-screen app passed the "no windows" test, Home Minimizes counted windows not on screen
// (1.8.7.5, audit L33 of 1.8.7.2). Now as the Aerial branch of DMVisibleWindowCount reads its stages and as DMFindMilkyWayWindow skips closing ones.
static NSUInteger DMMilkyWayWindowCount(void) {
    Class viewClass = objc_getClass("AXWindowView");
    NSUInteger n = 0;
    for (UIView *v in DMMilkyWayLayer().subviews) {
        if (!viewClass || ![v isKindOfClass:viewClass] || v.hidden || DMWindowMinimized(v)) continue;
        if ([objc_getAssociatedObject(v, kMSWAwayKey) boolValue] || [objc_getAssociatedObject(v, kStageClosingKey) boolValue]) continue;
        n++;
    }
    return n;
}
static NSUInteger DMVisibleWindowCount(void) {   // windowed apps on screen (not minimized), whichever engine, PLUS any Zetsu windows (a
    // separate, independent engine that can have windows open alongside/instead of either of the two above -- counted unconditionally,
    // not gated on DMActiveEngine(), the same reasoning as DMMinimizeAllWindowsOn).
    if (DMSMEngine()) return DMSMWindowKeys().count;   // (windows, not apps)
    if (DMActiveEngine() == DMEngineZetsu) { NSUInteger z = 0; for (UIView *s in DMAerialStages()) if (!s.hidden && !DMStageMinimized(s)) z++; return z; }
    NSUInteger n = DMZetsuWindows().count;
    if (DMActiveEngine() == DMEngineAerial) { for (UIView *s in DMAerialStages()) if (!s.hidden && !DMStageMinimized(s)) n++; return n; }
    return n + DMMilkyWayWindowCount();
}
// The Dock (and its Haptic Touch menus) live in SBFloatingDockWindow at level 25. While one of its menus is open, the
// windows drop to just under it, so the menu opens in front of them instead of behind.
static long long gEnvMode = 0;   // the App Switcher's latest environment mode (2 = the switcher is up), from SpringBoard's transition events
static CFTimeInterval gEnvLeftSwitcherAt = 0;   // (when it last went from the App Switcher to another mode)
static void DMA5TurnKeepInstall(void);
static CFTimeInterval gSwitcherEventAt = 0;   // when SpringBoard's switcher last sent a transition event (a turn, a launch, a layout: one is animating)
static CFTimeInterval gSMTurnAt = -100;   // when the screen last changed shape (the Stage Manager engine's Fit waits for the turn to settle, DMSMTurnSettling)
static unsigned gSMTurns;   // (how often it changed shape: part of Fit's set, so every turn lays the tiles out again -- DMSMFitTick)
// An app that has a window showing is never a full-screen app, even when SpringBoard reports it as the front app (it does while the App Switcher gesture
// runs over a window), so it must not sink the windows behind itself.
static const void *kStageGoingFullKey;   // (defined with kStageClosingKey: the window is on its way to full screen, green)
static BOOL DMFullScreenAppInFront(void) {
    SBApplication *front = DMFrontApp();
    if (!front) return NO;
    UIView *stage = DMStageForBundle([front bundleIdentifier]);
    // (a window going full screen with green is the full-screen app already: its own stage fades out after the app is up, and while it did, the
    //  windows stayed in front of the new full-screen app -- DMAerialToFullScreen)
    return !(stage && !stage.hidden && !DMStageMinimized(stage) && ![objc_getAssociatedObject(stage, kStageGoingFullKey) boolValue]);
}
static CGFloat gSoftKeyboardH = 0.0;   // how much of the screen SpringBoard's on-screen keyboard covers now (DMPlaceKeyboardPill, every tick)
// Windows brought forward over a full-screen app covered that app's own on-screen keyboard: on iPadOS 15 the keyboard of a full-screen app is drawn
// in the app's own layer, below our window level, so only its bottom row showed under the windows (seen live on the M1). While the full-screen app
// that was tapped last (gFullScreenActivatedBundle, set by a tap on the part of it showing around the windows) has the on-screen keyboard up, the
// windows step behind it; they come forward again as soon as the keyboard goes away.
// Every engine (layering audit F5): the cause is not Aerial 5.0's -- any window layer above the apps covers a full-screen app's keyboard -- and the
// signals are the engine's neither (SpringBoard's keyboard height, the app bridge's tap, DMDesiredWindowLevel, which Zetsu's per-window levels
// follow too, as they do for "Windows Behind Full-Screen Apps"). First seen and tested with Aerial 5.0; each engine has its own debug switch
// (/tmp/msb-typing-off-<aerial3|aerial5|milkyway|zetsu>) so a device test can compare with the old behaviour.
static BOOL DMTypingRuleForEngine(void) {
    switch (DMActiveEngine()) {
        case DMEngineAerial: return gAerialFlavor == 5 ? !DMTestFlag("/tmp/msb-typing-off-aerial5") : !DMTestFlag("/tmp/msb-typing-off-aerial3");
        case DMEngineMilkyWay: return !DMTestFlag("/tmp/msb-typing-off-milkyway");
        case DMEngineZetsu: return !DMTestFlag("/tmp/msb-typing-off-zetsu");
        default: return NO;
    }
}
static BOOL DMFullScreenAppTyping(void) {
    if (!gWindowsPinnedForward || gSoftKeyboardH < 100.0 || !gFullScreenActivatedBundle) return NO;
    if (!DMTypingRuleForEngine()) return NO;
    SBApplication *front = DMFrontApp();
    return front && [gFullScreenActivatedBundle isEqualToString:[front bundleIdentifier]] && DMFullScreenAppInFront();
}
static CGFloat DMDesiredWindowLevel(void) {
    BOOL typing = DMFullScreenAppTyping();
    static BOOL wasTyping = NO;
    if (typing != wasTyping) { wasTyping = typing; DMLog([NSString stringWithFormat:@"[focus] the full-screen app %@ its on-screen keyboard: the windows in front of it %@", typing ? @"brought up" : @"put away", typing ? @"step behind it" : @"come forward again"]); }
    if (typing) return kMilkyWayBackLevel;
    BOOL raised = gFullScreenRaised && !gWindowsPinnedForward;   // (DMBringFullScreenAppForward: until windows are brought over it again or the front app changes)
    if ((!gWindowsBehindApps && !raised) || gWindowsPinnedForward || !DMFullScreenAppInFront() || DMWindowPinHasVisibleStageOnEngine()) {
        if (gDockMenuOpen) return kBelowDockLevel;
        // A status bar menu opens in the window that hosts the status bar (level 999 on the Home Screen, an app-level window inside
        // an app). While it is open the windows drop to just under that window so the menu is not hidden behind them.
        UIWindow *host = gOverlay.window;
        if (host) return MAX(kMilkyWayBackLevel, MIN(kMilkyWayFrontLevel, host.windowLevel - 0.5));
        // (259c: a corner drag's card, from the re-host until the hand-off has faded: the new window comes up under the card, not over it)
        CGFloat card = MSBDCornerGrabWindowsHeldUnder();
        if (isfinite(card)) return MAX(kMilkyWayBackLevel, MIN(kMilkyWayFrontLevel, card - 0.5));
        return kMilkyWayFrontLevel;
    }
    return kMilkyWayBackLevel;
}
// The window that holds every windowed app: MilkyWay's layer or Aerial's window, whichever engine is in use.
static UIWindow *DMWindowLayer(void) { return DMActiveEngine() == DMEngineAerial ? DMAerialWindow() : DMMilkyWayLayer(); }
static void DMZetsuApplyLevels(void);
static CGFloat gLayerLevelWant = -1;   // the level last decided for the window layer (Aerial 5.0's pre-commit check compares with it, DMA5CatchNewStages)
static void DMApplyWindowLevel(void) {
    if (gStockBar) return;   // (Use Stock Status Bar: the engines run on their own; a menu of a banner opens and closes there too)
    if (DMActiveEngine() == DMEngineZetsu) DMZetsuApplyLevels();   // Zetsu: one UIWindow per app, each given its level in turn
    else {
        UIWindow *layer = DMWindowLayer();
        if (layer) {
            CGFloat want = DMDesiredWindowLevel();
            gLayerLevelWant = want;
            if (layer.windowLevel != want) { layer.windowLevel = want; DMLog([NSString stringWithFormat:@"[lights] windows (%@) moved to level %.1f", DMActiveEngine() == DMEngineAerial ? @"Aerial" : @"MilkyWay", want]); }
        }
    }
    // (our native windows last, by the same rules -- under an open menu's window; called when a menu opens and closes --, counted from the engine's
    //  windows where they now stand: first, a Dock menu's close counted from the windows still under the Dock (24) and put an active Finder at 25,
    //  behind the windows going back to 1033 until the next tick)
    DMNativeApplyLevel();
}
// The App Library is hosted in the Home Screen window, far below the windows. Like Launchpad on a Mac, it takes over the screen: the windows
// fade away while it is showing (they would sit over its list) and come back when it is dismissed.
static BOOL gWindowsHiddenForLibrary = NO;
#include <substrate.h>
// The App Library's own transition (iPadOS 16+, SBHIconManager): the windows follow it from its first frame (KT, 24 Oct: "the app library dropping
// back into our launchpad looks a bit jaggy"). They used to follow DMLibraryVisible(), polled every 0.2 s, which turns NO only when the dismissal
// is over: the App Library shrank into the Launchpad icon, an empty Home Screen showed for 0.3-0.5 s, then the windows faded in (17.5.1: back
// 0.8-1.0 s after the tap). Seen on 17.5.1: -setMainDisplayLibraryViewVisible:YES libraryViewTransitioning:YES as it starts to open,
// -setMainDisplayLibraryViewVisibilityTransitioning:YES (while visible) as it starts to close, -setMainDisplayLibraryViewVisible:NO
// libraryViewTransitioning:NO when it is gone. Now the windows go as it opens and come back as it starts to close, over about the time of its own
// animation, so the two are one movement, as Launchpad and the desktop on a Mac. (iPadOS 15 has other methods: the 0.2 s check as before.)
static BOOL gLibraryDismissing = NO;   // (the App Library is on its way out: counted as gone, DMLibraryVisible)
static CFTimeInterval gLibraryDismissingAt = 0;   // (when it was set: it counts for 1.5 s at most -- a dismissal the user cancels never reaches
                                                  //  -setMainDisplayLibraryViewVisible:NO, and the windows stayed over the App Library: logic test W2)
static double gLibraryFadeIn = 0, gLibraryFadeOut = 0;   // (the next fade's length when a transition started it: DMSyncWindowFade, DMSMDeskSyncFade)
static void DMLibraryTransitionFade(BOOL comingBack) {
    if (comingBack) gLibraryFadeIn = 0.36; else gLibraryFadeOut = 0.22;
    DMSyncWindowFade();
    gLibraryFadeIn = 0; gLibraryFadeOut = 0;
}
static void (*o_LibVisibleTrans)(id, SEL, BOOL, BOOL);
static void DMLibVisibleTrans(id self, SEL _cmd, BOOL visible, BOOL transitioning) {
    o_LibVisibleTrans(self, _cmd, visible, transitioning);
    MSBDIdleWakeAll();
    if (visible) { gLibraryDismissing = NO; if (transitioning) { DM_FEATURE_MARK("library-fade-with-transition"); DMLibraryTransitionFade(NO); } }   // (opening: the windows go now)
    else if (!transitioning) gLibraryDismissing = NO;   // (gone)
}
static void (*o_LibTrans)(id, SEL, BOOL);
static void DMLibTrans(id self, SEL _cmd, BOOL transitioning) {
    SEL vis = NSSelectorFromString(@"isMainDisplayLibraryViewVisible");
    BOOL wasVisible = [self respondsToSelector:vis] && ((BOOL (*)(id, SEL))objc_msgSend)(self, vis);
    o_LibTrans(self, _cmd, transitioning);
    MSBDIdleWakeAll();
    if (transitioning && wasVisible && !gLibraryDismissing) { gLibraryDismissing = YES; gLibraryDismissingAt = CACurrentMediaTime(); DMLibraryTransitionFade(YES); }   // (closing: the windows come back now)
}
static void DMLibraryTransitionInstall(void) {
    Class c = objc_getClass("SBHIconManager");
    SEL a = NSSelectorFromString(@"setMainDisplayLibraryViewVisible:libraryViewTransitioning:"), b = NSSelectorFromString(@"setMainDisplayLibraryViewVisibilityTransitioning:");
    Method ma = c ? class_getInstanceMethod(c, a) : NULL, mb = c ? class_getInstanceMethod(c, b) : NULL;
    NSString *(^shape)(Method) = ^NSString *(Method m) {   // (the types without the frame offsets: "v@:BB")
        NSMutableString *o = [NSMutableString string]; const char *t = m ? method_getTypeEncoding(m) : "";
        for (; t && *t; t++) if (!isdigit((unsigned char)*t)) [o appendFormat:@"%c", *t];
        return o;
    };
    if (![shape(ma) isEqualToString:@"v@:BB"] || ![shape(mb) isEqualToString:@"v@:B"]) {   // (both, as seen on 17, or neither)
        DMLog([NSString stringWithFormat:@"[library] the App Library's transition setters are not as expected here (%s, %s): the windows follow it by the 0.2 s check",
            ma ? method_getTypeEncoding(ma) : "-", mb ? method_getTypeEncoding(mb) : "-"]);
        return;
    }
    MSHookMessageEx(c, a, (IMP)DMLibVisibleTrans, (IMP *)&o_LibVisibleTrans);
    MSHookMessageEx(c, b, (IMP)DMLibTrans, (IMP *)&o_LibTrans);
    gLibraryTransitionHooked = YES;
}
static BOOL DMLibraryVisible(void) {
    if (gLibraryDismissing && CACurrentMediaTime() - gLibraryDismissingAt > 1.5) gLibraryDismissing = NO;   // (a dismissal that never ended: cancelled -- the
                                                                                                         //  real state below decides again; 0.36 s fade + its own animation fit well inside)
    if (gLibraryDismissing && gLibraryTransitionHooked) return NO;   // (on its way out: the windows are already coming back, DMLibTrans)
    id mgr = DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager");
    for (NSString *name in @[@"isOverlayLibraryViewVisible", @"isLibraryViewControllerVisible", @"isMainDisplayLibraryViewVisible"]) {   // (the last: iPadOS 16, where the first two are gone -- the windows stayed over the App Library)
        SEL s = NSSelectorFromString(name);
        if ([mgr respondsToSelector:s] && ((BOOL (*)(id, SEL))objc_msgSend)(mgr, s)) return !gLibraryDismissing;   // (iPadOS 15: a close we started, DMLibraryClosingNow)
    }
    gLibraryDismissing = NO;   // (gone: iPadOS 15's count of a close we started ends with it -- opened again later, it shows again)
    return NO;
}
static void DMWatchFitToggle(void);
static void DMUpdateFocusCatchers(void);
static void DMWatchSofaScore(void);
static void DMWatchZetsu(void);
static NSString *gBarOverHidingApp = nil;    // the app whose hidden status bar is shown over it right now (GameStatusBar)

// ---- the orange button: minimize a MilkyWay window like a native app ----------------------------------------------
// MilkyWay's own orange button only collapses the window to a small title bar that stays on screen. Now the window shrinks
// toward the Dock and is hidden, the app keeps running behind it (still "windowed"), and launching the app again from
// anywhere (Home Screen icon, Dock, Spotlight, a link) brings the same window back instead of opening it full screen.
static BOOL gForceFullScreenLaunch = NO;   // set while we deliberately open an app full screen, so the launch is not turned back into a window
// Minimize as on a Mac, with every engine (KT, 24 Oct 2026): the window shrinks into its app's Dock icon -- the Dock's middle when the app has no
// icon there --, fading at the end, and comes back growing out of the same place. Reduce Motion: a fade where it is with a tiny scale. (Since
// 26 Sep the Aerial / Zetsu / MilkyWay4 windows faded where they were -- a shrink toward the Dock had looked like a launch -- while the Stage
// Manager engine shrank into the Dock icon, DMSMFlyToDock; KT made every engine do the latter.) No Dock on screen: the old fade where it is.
static CGRect DMDockTargetFor(NSString *bundle, NSString **what) {   // (screen coordinates; CGRectNull: no Dock on screen)
    UIView *icon = DMSMDockIconViewFor(bundle), *dock = icon ? nil : DMSMDockViewForTarget();
    id<UICoordinateSpace> space = [UIScreen mainScreen].coordinateSpace;
    if (icon) { if (what) *what = @"its Dock icon"; return [icon convertRect:MSBDDockPictureRect(icon) toCoordinateSpace:space]; }
    if (dock) { if (what) *what = @"the Dock's middle"; CGRect d = [dock convertRect:dock.bounds toCoordinateSpace:space]; return CGRectMake(CGRectGetMidX(d) - 34.0, CGRectGetMidY(d) - 34.0, 68.0, 68.0); }
    return CGRectNull;
}
// (the Genie Effect, MSBDGenie.h: the Dock place found for a flight, kept for the lines right after it; null when it goes elsewhere -- the strip, a fade)
static CGRect gFlightDockPlace;
static BOOL DMGenieIn(UIView *window, void (^done)(BOOL)) { return MSBDGenieIn(window, gFlightDockPlace, DMDockSideNow([UIScreen mainScreen].bounds.size), [UIScreen mainScreen].coordinateSpace, done); }
static BOOL DMGenieOut(UIView *window) { return MSBDGenieOut(window, gFlightDockPlace, DMDockSideNow([UIScreen mainScreen].bounds.size), [UIScreen mainScreen].coordinateSpace, nil); }
static CGAffineTransform DMMinimizedTransform(UIView *window) {   // (a window by its centre over its Dock place, scaled to fit it; or the fade's scale)
    // (the Recent Windows Strip first, 1.8.8.4: a minimize flies into the slot the window takes, a way back grows out of its card -- also with Reduce
    //  Motion, which fades: the strip lays its cards out for the change. CGRectNull: the strip is off or cannot show, the Dock icon as before)
    CGRect strip = DMRStripFlightRect(window, NULL);
    gFlightDockPlace = CGRectNull;
    if (MSBReduceMotion()) return CGAffineTransformMakeScale(kMSBRMScale, kMSBRMScale);
    NSString *what = nil;
    CGRect target = CGRectIsNull(strip) ? DMDockTargetFor(DMStageBundle(window), &what) : strip;
    BOOL inScreen = window.window != nil || [window isKindOfClass:[UIWindow class]];
    if (CGRectIsNull(target) || !inScreen || window.bounds.size.width < 1.0 || window.bounds.size.height < 1.0) return CGAffineTransformMakeScale(0.94, 0.94);
    CGAffineTransform keep = window.transform;
    window.transform = CGAffineTransformIdentity;   // (measured as it stands, unscaled -- given back at once, nothing is drawn in between)
    CGRect t = [window convertRect:target fromCoordinateSpace:(window.window.screen ?: [UIScreen mainScreen]).coordinateSpace];   // (in its own space)
    window.transform = keep;
    CGRect b = window.bounds;
    CGFloat sc = MIN(t.size.width / b.size.width, t.size.height / b.size.height);
    if (!isfinite(sc) || sc <= 0.0) return CGAffineTransformMakeScale(0.94, 0.94);
    if (CGRectIsNull(strip)) gFlightDockPlace = target;
    return CGAffineTransformScale(CGAffineTransformMakeTranslation(CGRectGetMidX(t) - CGRectGetMidX(b), CGRectGetMidY(t) - CGRectGetMidY(b)), sc, sc);
}
static BOOL DMMinimizeFlies(CGAffineTransform away) { return !MSBReduceMotion() && (fabs(away.tx) > 1.0 || fabs(away.ty) > 1.0); }
// Into the Dock (0.36 s, the picture fading over the last 40 %, as the Stage Manager engine's) or, without a Dock / with Reduce Motion, the fade.
// (The Recent Windows Strip's burst, Minimize All and Home: each window's flight 30 ms after the one before, RecentStrip.h DMRStripFlightDelay.)
static void DMMinimizeAnimate(UIView *window, CGAffineTransform away, void (^done)(BOOL)) {
    double delay = DMRStripFlightDelay(window);
    if (DMMinimizeFlies(away) && DMGenieIn(window, done)) return;
    MSBDGenieCut(window);   // (on its way back still, and it goes another way: a fade, the strip)
    if (DMMinimizeFlies(away)) {
        DM_FEATURE_MARK("minimize-to-dock");
        [UIView animateKeyframesWithDuration:0.36 delay:delay options:UIViewKeyframeAnimationOptionCalculationModeCubic | UIViewKeyframeAnimationOptionBeginFromCurrentState animations:^{
            [UIView addKeyframeWithRelativeStartTime:0.0 relativeDuration:1.0 animations:^{ window.transform = away; }];
            [UIView addKeyframeWithRelativeStartTime:0.6 relativeDuration:0.4 animations:^{ window.alpha = 0.0; }];
        } completion:done];
        return;
    }
    MSBAnimate(0.2, 0, 0, UIViewAnimationOptionCurveEaseIn | UIViewAnimationOptionBeginFromCurrentState, ^{ window.transform = away; window.alpha = 0.0; }, done);
}
// Back out of the Dock: the mirror (the picture fading in over the first 40 %), or the fade.
static void DMRestoreAnimate(UIView *window) {
    CGAffineTransform from = DMMinimizedTransform(window);
    if (DMMinimizeFlies(from) && DMGenieOut(window)) { window.alpha = 1.0; window.hidden = NO; return; }
    MSBDGenieCut(window);   // (on its way in still, and the way back is another: a fade, the strip)
    window.transform = from;
    window.alpha = 0.0;
    window.hidden = NO;
    if (DMMinimizeFlies(from)) {
        [UIView animateKeyframesWithDuration:0.36 delay:0 options:UIViewKeyframeAnimationOptionCalculationModeCubic animations:^{
            [UIView addKeyframeWithRelativeStartTime:0.0 relativeDuration:1.0 animations:^{ window.transform = CGAffineTransformIdentity; }];
            [UIView addKeyframeWithRelativeStartTime:0.0 relativeDuration:0.4 animations:^{ window.alpha = 1.0; }];
        } completion:nil];
        return;
    }
    MSBAnimate(0.26, 0, 0.95, 0, ^{ window.transform = CGAffineTransformIdentity; window.alpha = 1.0; }, nil);
}
static void DMMinimizeWindow(UIView *window) {
    if (DMWindowMinimized(window)) return;
    if (DMWaitForContextMenu([NSString stringWithFormat:@"minimize %p", window], ^{ DMMinimizeWindow(window); })) return;
    DMRStripWillMinimize(window);
    objc_setAssociatedObject(window, kMinimizedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    DMLog([NSString stringWithFormat:@"[lights] window of %@ minimized", [(AXWindowView *)window bundleIdentifier]]);
    DMMinimizeAnimate(window, DMMinimizedTransform(window), ^(BOOL finished) {
        if (!DMWindowMinimized(window)) return;   // brought back while shrinking
        window.hidden = YES;
        window.transform = CGAffineTransformIdentity;
        window.alpha = 1.0;
        DMApplyWindowLevel();
        DMRStripLanded(window);
    });
}
// The same for an Aerial stage. Aerial's own minimize turns the stage into a round app-icon chip that stays on screen; instead the stage
// shrinks toward the Dock and disappears, the app keeps running, and opening the app again brings the same stage back.
static void DMMinimizeStage(UIView *stage) {
    if ([objc_getAssociatedObject(stage, kStageHiddenKey) boolValue]) return;
    if (DMWaitForContextMenu([NSString stringWithFormat:@"minimize %p", stage], ^{ DMMinimizeStage(stage); })) return;
    DMRStripWillMinimize(stage);
    objc_setAssociatedObject(stage, kStageHiddenKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    CGAffineTransform away = DMMinimizedTransform(stage);
    DMLog([NSString stringWithFormat:@"[lights] Aerial stage minimized (%@)", DMMinimizeFlies(away) ? @"into the Dock" : @"a fade where it is"]);
    DMMinimizeAnimate(stage, away, ^(BOOL finished) {
        if (![objc_getAssociatedObject(stage, kStageHiddenKey) boolValue]) return;   // brought back while shrinking
        stage.hidden = YES;
        stage.transform = CGAffineTransformIdentity;
        stage.alpha = 1.0;
        DMApplyWindowLevel();
        DMRStripLanded(stage);
    });
}
static BOOL DMA5ShowWaits(UIView *stage);   // (Aerial 5 still has it minimized: shown once its own restore is over -- with the round-icon catch)
static void DMRestoreStageNow(UIView *stage) {
    objc_setAssociatedObject(stage, kStageHiddenKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    DMRestoreAnimate(stage);   // (out of its Dock icon)
}
#if MSBD_EXT15
static BOOL gExt15StageCall;   // (MSBExt15StageMinimize, below, is running: the TV desktop itself hides / brings back an iPad window)
#endif
static void DMRestoreStage(UIView *stage) {
    if (![objc_getAssociatedObject(stage, kStageHiddenKey) boolValue]) return;
#if MSBD_EXT15
    // (the iPadOS 15 TV desktop: an app living on the TV keeps its iPad window hidden. Opening a URL in Safari while Safari was on the TV brought its
    //  hidden iPad window back -- one scene shown on BOTH displays, both copies flashing. The TV window comes forward instead, as a Dock click does)
    if (DM_EXT15 && !gExt15StageCall && MSBExt15SurfaceOnTV(DMStageBundle(stage))) { DMLog([NSString stringWithFormat:@"[ext15] %@ lives on the TV: its iPad window stays hidden, the TV window comes forward", DMStageBundle(stage)]); return; }
#endif
    if (DMA5ShowWaits(stage)) return;
    DMRestoreStageNow(stage);
}
#if MSBD_EXT15
// An iPad window whose app goes to the TV is gone at once, with no flight into the iPad's Dock: from that moment its scene is the TV's and is shown
// there, so a flight of 0.36 s drew one scene on both displays, laid out for the TV -- the cause found for flashing windows there (2 Oct), and that
// night for a crash of the render server. A Mac's window does not go into the Dock either when it moves to another display.
static void DMExt15HideStageNow(UIView *stage) {
    if ([objc_getAssociatedObject(stage, kStageHiddenKey) boolValue]) return;
    if (DMWaitForContextMenu([NSString stringWithFormat:@"to the TV %p", stage], ^{ DMExt15HideStageNow(stage); })) return;
    [UIView performWithoutAnimation:^{ stage.hidden = YES; }];
    DMRStripWillMinimize(stage);   // (hidden already: the Recent Windows Strip takes no picture of it)
    objc_setAssociatedObject(stage, kStageHiddenKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    DMApplyWindowLevel();
    DMRStripLanded(stage);
}
// (Ext15Desktop.m: hide / bring back an app's iPad window while the app is on the TV)
void MSBExt15StageMinimize(NSString *bundle, BOOL minimize) {
    UIView *st = DMStageForBundle(bundle);
    if (!st) { DMLog([NSString stringWithFormat:@"[ext15] no iPad window for %@", bundle]); return; }
    // (back with Zetsu: as from the Dock -- a lock had put every window of Zetsu's in its pill, and shown again alone it stayed one, behind the others)
    gExt15StageCall = YES; if (minimize) DMExt15HideStageNow(st); else if (DMActiveEngine() == DMEngineZetsu) DMZetsuSurface((UIWindow *)st); else DMRestoreStage(st); gExt15StageCall = NO;
}
BOOL MSBExt15HasIPadWindow(NSString *bundle) { return bundle.length && DMStageForBundle(bundle) != nil; }   // (XTVBack: an app first opened on the TV has none -- it is opened on the iPad instead of "brought back")
// (Ext15Desktop.m: a TV window minimizes and comes back with the engines' own flight. icon: its Dock place on the TV, in the window's superview's
//  space, null without a Dock. The transform is DMMinimizedTransform's, for a window of another display and a Dock place that is given)
static CGAffineTransform MSBExt15DockTransform(UIView *box, CGRect icon) {
    if (MSBReduceMotion()) return CGAffineTransformMakeScale(kMSBRMScale, kMSBRMScale);
    CGSize b = box.bounds.size;
    CGFloat sc = CGRectIsNull(icon) || b.width < 1.0 || b.height < 1.0 ? 0.0 : MIN(icon.size.width / b.width, icon.size.height / b.height);
    if (!isfinite(sc) || sc <= 0.0) return CGAffineTransformMakeScale(0.94, 0.94);
    return CGAffineTransformScale(CGAffineTransformMakeTranslation(CGRectGetMidX(icon) - box.center.x, CGRectGetMidY(icon) - box.center.y), sc, sc);
}
void MSBExt15MinimizeAnimate(UIView *box, CGRect icon, void (^done)(BOOL)) {
    if (box.superview && MSBDGenieIn(box, icon, MSBDDockBottom, box.superview, done)) return;   // (the Dock there is at the bottom)
    gFlightDockPlace = CGRectNull;   // (no place on the iPad)
    DMMinimizeAnimate(box, MSBExt15DockTransform(box, icon), done);
}
// Out of its Dock place: it lands a little past its size and comes back to it. One that is still on its way in is turned round where it is seen (it was put
// into its Dock place first and jumped).
void MSBExt15RestoreAnimate(UIView *box, CGRect icon) {
    if (box.superview && MSBDGenieOut(box, icon, MSBDDockBottom, box.superview, nil)) { box.alpha = 1.0; box.hidden = NO; return; }
    MSBDGenieCut(box);
    CGAffineTransform from = MSBExt15DockTransform(box, icon);
    BOOL onItsWay = !box.hidden && !CGAffineTransformIsIdentity(box.transform);
    if (!onItsWay) [UIView performWithoutAnimation:^{ box.transform = from; box.alpha = 0.0; box.hidden = NO; }];
    UIViewAnimationOptions how = UIViewAnimationOptionAllowUserInteraction | (onItsWay ? UIViewAnimationOptionBeginFromCurrentState : 0);
    MSBAnimate(kMSBDFadeTime, 0, 0, how | UIViewAnimationOptionCurveEaseOut, ^{ box.alpha = 1.0; }, nil);
    MSBAnimateSpring(DMMinimizeFlies(from) ? kMSBDSpringLand : kMSBDSpringCalm, 0, how, ^{ box.transform = CGAffineTransformIdentity; }, nil);
}
#endif
// The app was launched from somewhere: if it has a MilkyWay window, show that (un-minimize it, bring it to the front, and over
// a full-screen app if needed) and report YES so the caller skips the full-screen launch.
static void DMFitShownAgain(NSString *bundleID);   // (1.8.8 H2: a minimized window of Fit's arrangement shown again -- below, with Fit's tiles)
MSBD_INTERNAL void MSBDRestoreShow(NSString *bundleID);   // (MSBDWindowState.x)
static BOOL DMSurfaceWindowForApp(NSString *bundleID) {
    if (gForceFullScreenLaunch || !bundleID.length || DMActiveEngine() == DMEngineNone) return NO;
    MSBDRestoreShow(bundleID);
#if MSBD_EXT15
    // (the iPadOS 15 TV desktop: an app living on the TV comes forward there -- before the Mac Switcher looks for its hidden iPad window on another desktop and
    //  brings that, and also when it has no iPad window at all, one first opened on the TV: Command-Tab opened that one full screen on the iPad)
    if (DM_EXT15 && !MSBDMemoryLaunchWaits(bundleID) && MSBExt15SurfaceOnTV(bundleID)) { DMLog([NSString stringWithFormat:@"[ext15] launch of %@: it lives on the TV -- its TV window comes forward, the iPad window stays hidden", bundleID]); return YES; }
#endif
    if (DMMSWLaunchSwitches(bundleID)) return YES;   // (its window, or its full-screen app, is on another desktop: that desktop comes, as on a Mac)
    if (DMActiveEngine() == DMEngineZetsu) {   // a Zetsu window: shown again if we minimized it, brought to the front (over a full-screen app if needed)
        UIWindow *zw = DMZetsuWindowFor(bundleID);
        if (!zw || [objc_getAssociatedObject(zw, kStageClosingKey) boolValue] || MSBDMemoryLaunchWaits(bundleID)) return NO;   // (or its app's quit is under way: as Aerial's, below)
        DMLog([NSString stringWithFormat:@"[zetsu] launch of %@ turned into showing its window (minimized %d)", bundleID, DMStageMinimized(zw)]);
        if (DMFrontApp()) gWindowsPinnedForward = YES;
        gFullScreenActivatedBundle = nil;   // (opening an app makes it the status bar's app, as on a Mac, even when its window was already on top)
        if (DMStageMinimized(zw)) DMFitShownAgain(bundleID);   // (still minimized: the tiles laid out with it first, 1.8.8 H2)
        DMZetsuSurface(zw);
        DMDismissLibraryForWindow(bundleID);
        return YES;
    }
    if (DMActiveEngine() == DMEngineAerial) {   // an Aerial stage: un-minimize it and bring it to the front (over a full-screen app if needed)
        UIView *stage = DMStageForBundle(bundleID);
        // (a window on its way out -- closed, or the green button's way to full screen: the launch goes on as a launch, as Zetsu's and MilkyWay4's
        //  branches have it; "showing" it swallowed the tap while it went. The same for the window of an app whose quit is still under way, not
        //  marked as closing yet: the App Switcher's swipe up, the red light's first 0.3 s. The launch then waits for that end, DMAerialTrigger)
        if (!stage || [objc_getAssociatedObject(stage, kStageClosingKey) boolValue] || MSBDWin_DMAppIsEnding(bundleID)) return NO;
        BOOL minimized = DMStageMinimized(stage);
        DMLog([NSString stringWithFormat:@"[lights] launch of %@ turned into showing its Aerial stage (minimized %d)", bundleID, minimized]);
        if (DMFrontApp()) gWindowsPinnedForward = YES;
        gFullScreenActivatedBundle = nil;   // (opening an app makes it the status bar's app, as on a Mac, even when its window was already on top:
        // the full-screen app behind that had reclaimed the bar with a tap kept it, M1 portrait, 26 Sep)
        DMApplyWindowLevel();
        SEL restore = DMAerialSel(@"restoreFromMinimize");
        if (minimized) DMFitShownAgain(bundleID);   // (still minimized: the tiles laid out with it first, 1.8.8 H2)
        DMEnforceStageFrame(stage, @"a relaunch");   // it comes back exactly where it was put
        if ([objc_getAssociatedObject(stage, kStageHiddenKey) boolValue]) DMRestoreStage(stage);
        else if (minimized && [stage respondsToSelector:restore]) ((void (*)(id, SEL))objc_msgSend)(stage, restore);   // Aerial's own chip
        // (its window above the others, as a Mac's Dock icon and Command-Tab do: Aerial's own raise, and where that did not take -- a window clicked
        //  in front of it since, KT 8 Nov --, its place in the layer: WindowFront.h, 1.8.4.1 item 6)
        DMEngineRaise(stage, [NSString stringWithFormat:@"%@ opened (its Dock icon, Command-Tab, the Mac Switcher)", bundleID]);
        DMDismissLibraryForWindow(bundleID);
        return YES;
    }
    UIView *window = DMFindMilkyWayWindow(bundleID);
    if (!window) return NO;
    DMDismissLibraryForWindow(bundleID);
    DMLog([NSString stringWithFormat:@"[lights] launch of %@ turned into showing its window (minimized %d)", bundleID, DMWindowMinimized(window)]);
    if (DMFrontApp()) gWindowsPinnedForward = YES;
    gFullScreenActivatedBundle = nil;   // (opening an app makes it the status bar's app, see the Aerial branch above)
    DMApplyWindowLevel();
    [window.superview bringSubviewToFront:window];
    // Bug (reported): Spotify stopped opening as a window at all, even after force quitting it. Its MilkyWay window was still there with the app's scene
    // in it, but hidden without being minimized, so every launch came here, "showed" it, and nothing appeared: only a minimized window was ever
    // brought back. A window that is hidden or faded out for any other reason is now shown again too (and its state logged, to find out what
    // hid it).
    if (!DMWindowMinimized(window) && (window.hidden || window.alpha < 0.05)) {
        DMLog([NSString stringWithFormat:@"[lights] %@'s window was hidden (hidden %d, alpha %.2f, frame %@) without being minimized: showing it", bundleID, window.hidden, window.alpha, NSStringFromCGRect(window.frame)]);
        window.transform = CGAffineTransformIdentity;
        window.alpha = 1.0;
        window.hidden = NO;
    }
    if (DMWindowMinimized(window)) {
        DMFitShownAgain(bundleID);   // (still minimized: the tiles laid out with it first, 1.8.8 H2)
        objc_setAssociatedObject(window, kMinimizedKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMRestoreAnimate(window);   // (out of its Dock icon)
    }
    return YES;
}
// A Dock tap of the full-screen app that the windows cover -- they were brought over it: a window opened or shown over it, Bring All to Front, or
// Windows Behind Full-Screen Apps off: it comes to the front, the windows behind it, as a click on an app's Dock icon brings that app forward on a
// Mac. It did nothing: SpringBoard "activated" the app already in front and the windows stayed over it, so it could only be reached by minimizing
// them (a report from use, 1.4.5). The windows come forward again with the next window opened or shown, or Bring All to Front.
// Aerial, Zetsu and MilkyWay4; the Stage Manager engine raises a full-screen window in its stage the same way (DMSMAddToStage -> DMSMBringToFront).
// Icon taps only (gIconTapLaunch: SBUIController's activation with an icon, Aerial's toggle-on tap hook, and a launch they queued during a desktop
// slide): a notification, a link, Cmd-Tab or a menu opening the app in front leaves the windows where they are, as in 1.4.4 (1.4.5 logic test F2).
// The Mac Switcher's pick of that app's thumbnail is a Dock tap too and comes here directly (MacSwitcher.h DMMSWBringForward, 1.5.2 item 12).
static BOOL gIconTapLaunch = NO;
static BOOL DMBringFullScreenAppForward(NSString *bundleID) {
    if (gForceFullScreenLaunch || !bundleID.length || DMActiveEngine() == DMEngineNone || DMSMEngine()) return NO;
    if (![[DMFrontApp() bundleIdentifier] isEqualToString:bundleID] || !DMFullScreenAppInFront()) return NO;
    if (!DMVisibleWindowCount() || DMDesiredWindowLevel() == kMilkyWayBackLevel) return NO;   // (no window over it: it is in front already)
    gWindowsPinnedForward = NO;
    gFullScreenRaised = !gWindowsBehindApps;   // (Windows Behind Full-Screen Apps off: the windows stay behind it all the same, until they are brought forward)
    gFullScreenActivatedBundle = bundleID;     // (the status bar's app, as a tap on the part of it showing around the windows makes it)
    DMResignWindowedKeyboards(nil);            // (a window's keyboard does not stay over the app in front)
    DMApplyWindowLevel();
    DM_FEATURE_MARK("dock-tap-full-screen-forward");
    DMLog([NSString stringWithFormat:@"[windowed] %@ opened while it is full screen behind the windows: it comes to the front, the windows behind it", bundleID]);
    return YES;
}

// MilkyWay opens windows at about half the screen. Open them larger instead: 78% x 80% of the screen, centred (only
// when the window is still at its small default size, so a window the user has resized is never touched).
// Set by the Window menu when a full-screen app is turned into a window: the new window is opened at this frame instead of the
// default large one. CGRectNull when unused. MilkyWay only (Zetsu's request: DMZetsuAskFrame below).
static CGRect gPendingWindowFrame = {{INFINITY, INFINITY}, {0, 0}};
// Zetsu: a window we asked for at a frame of ours -- the Window menu's layouts and the green light's way back from full screen (DMWindowLayout),
// SofaScore's relaunch -- for that app only, for 4 s, taken once by DMZetsuAdopt, which opens the window there and keeps it there (the cascade
// leaves it). Not the frame above: that is MilkyWay's, cleared by a 4 s timer of whichever request set it (a newer request lost its frame to an
// older timer) and read for any app's window; and DMSendToWindow's default place (where the window last was, else the middle) is no request --
// every full-screen app sent to a window, a warm start's too, counted as "asked" and skipped the cascade and Fit to Window (1.6.0 code review).
static NSString *gZetsuAskedBundle;
static CGRect gZetsuAskedFrame;
static CFTimeInterval gZetsuAskedUntil;
static void DMZetsuAskFrame(NSString *bundleID, CGRect frame) {
    gZetsuAskedBundle = [bundleID copy]; gZetsuAskedFrame = frame; gZetsuAskedUntil = CACurrentMediaTime() + 4.0;
}
static BOOL DMZetsuTakeAskedFrame(NSString *bundleID, CGRect *frame) {
    if (!bundleID.length || ![gZetsuAskedBundle isEqualToString:bundleID] || CACurrentMediaTime() > gZetsuAskedUntil || CGRectIsNull(gZetsuAskedFrame) || CGRectIsEmpty(gZetsuAskedFrame)) return NO;
    if (frame) *frame = gZetsuAskedFrame;
    gZetsuAskedBundle = nil;
    return YES;
}
// MilkyWay4: the same request as Zetsu's above -- a Window menu layout, or the green light's way back from full screen to where the window was --,
// for that app only, for 4 s, taken once by its new window (AXWindowView -initWithContentView:identifier:scene:), which is then kept where it was
// asked for: the cascade leaves it, as Zetsu's (DMZetsuAdopt) and Aerial's window flying in from full screen. Before, the green light's way back on
// MilkyWay4 opened the window where it was and the cascade moved it off another window 0.5 s later (M1 15.6.1, 1.6.0 parity check: Clock came back
// at {131, 36}, then {81, 23} "so it does not sit over another window"). gPendingWindowFrame still sizes the new window (DMEnlargeNewWindow).
static NSString *gMWAskedBundle;
static CGRect gMWAskedFrame;
static CFTimeInterval gMWAskedUntil;
static void DMMilkyWayAskFrame(NSString *bundleID, CGRect frame) {
    gMWAskedBundle = [bundleID copy]; gMWAskedFrame = frame; gMWAskedUntil = CACurrentMediaTime() + 4.0;
}
static BOOL DMMilkyWayTakeAskedFrame(NSString *bundleID, CGRect *frame) {
    if (!bundleID.length || ![gMWAskedBundle isEqualToString:bundleID] || CACurrentMediaTime() > gMWAskedUntil || CGRectIsNull(gMWAskedFrame) || CGRectIsEmpty(gMWAskedFrame)) return NO;
    if (frame) *frame = gMWAskedFrame;
    gMWAskedBundle = nil;
    return YES;
}
static void DMMarkOwnPlace(UIView *stage, CGRect frame);   // (1.7.5 item 13: opened at its own last place, DMCascadeStage)
static BOOL DMEnlargeNewWindow(UIView *window) {
    CGSize screen = [UIScreen mainScreen].bounds.size;
    // (1.8.9.8: a window the restore brings back after a respring opens at its saved place -- it showed as a small card first, then grew there 0.9 s
    //  later: iPadOS 15.6.1, 9 Dec. It counts as a place asked for, as gPendingWindowFrame)
    CGRect planned = CGRectNull;
    { NSString *pb = nil; @try { pb = [(AXWindowView *)window bundleIdentifier]; } @catch (id e) {}
      if (![pb isKindOfClass:[NSString class]] || !gRestoringWindowsFlag() || !DMRestorePlannedFrame(pb, &planned) || CGRectIsEmpty(planned)) planned = CGRectNull; }
    BOOL pending = !CGRectIsNull(gPendingWindowFrame) || !CGRectIsNull(planned);
    CGRect pendingFrame = !CGRectIsNull(planned) ? planned : gPendingWindowFrame;
    // (MilkyWay's default place is x 0, y 100. Upside down it keeps its LANDSCAPE default size, 597 wide -- over 60% of the 834 pt portrait width,
    // so the size test alone took it for a big window and left it small and landscape-shaped: M1, MilkyWay4, orientation 2.)
    BOOL atDefault = fabs(window.frame.origin.x) < 1.0 && fabs(window.frame.origin.y - 100.0) < 1.0;
    if (!window || screen.width < 300.0 || (!pending && !atDefault && window.frame.size.width >= screen.width * 0.6)) return NO;
    if (pending && CGRectEqualToRect(window.frame, pendingFrame)) return NO;
    // (no place asked for: where the app's window last was, as Zetsu's new windows (DMZetsuAdopt) and Aerial 5.0's (DMCascadeStage) open -- also the
    //  place the Mac Switcher gives a window it opens again (DMMSWRelaunchClosed) --, else where a new window opens, at Window Size's size, as on
    //  every engine (DMNewWindowFrame: at Default the middle place, its own copy here before 1.8.0 -- the same but for the Dock's limit); MilkyWay4
    //  opened every window at the default place, 1.4.2)
    NSString *bundle = nil; @try { bundle = [(AXWindowView *)window bundleIdentifier]; } @catch (id e) {}
    if (![bundle isKindOfClass:[NSString class]]) bundle = nil;   // (none read: Window Size's window or Fill, as before App Window Sizes)
    NSValue *remembered = (!pending && bundle) ? gLastWindowFrames[bundle] : nil;
    CGRect usable = remembered ? DMLayoutFrame(@"fill") : CGRectNull;
    CGRect big = pending ? pendingFrame
               : (remembered && !CGRectIsNull(usable)) ? DMFitInto(remembered.CGRectValue, usable)
               : DMOpeningWindowFrameFor(bundle);   // (the app's own size, App Window Sizes; else Window Size's window, or Fill: New Windows Open at Fill)
    if (CGRectIsNull(big) || CGRectIsEmpty(big)) return NO;
    if (remembered && !pending) DMMarkOwnPlace(window, big);
    // (no place of its own kept for the app -- while it runs only App Window Sizes' forget takes one, 1.8.8 --: its window opens at a place of ours,
    //  the green light's way back too (pending), so the behind-the-Dock mark of the window whose place went goes with it, as at the app's exit.
    //  Review R1 of the port; without a forget the mark never outlives the place, gBehindDock)
    if (bundle && !gLastWindowFrames[bundle]) DMBehindDockSet(bundle, NO, @"its window opens with no place of its own kept (App Window Sizes)");
    if (CGRectEqualToRect(window.frame, big)) return NO;
    DMLog([NSString stringWithFormat:@"[lights] window enlarged from %@ to %@%@", NSStringFromCGRect(window.frame), NSStringFromCGRect(big), remembered && !pending ? @" (where its window last was)" : @""]);
    window.frame = big;
    [window setNeedsLayout];
    [window layoutIfNeeded];
    return YES;
}

// FB06 part A: the green light's zoom without a stretched picture, and its waits on events (common/ZoomStill.h, MSBD_FB06_SHIPPED). (Kept under the
// orange button's section: a crash in it is the window engines' -- crashmap-rules.txt.)
// A wait checked whenever the main run loop has done something -- before it sleeps, and at the start of each of its passes --, not on 50 ms ticks
// (DMWaitFor): whatever makes a green's condition true (FrontBoard's completion of the app's new size, SpringBoard's transition ending, the front
// app changing, the zoom's end) runs on the main run loop, so the check right after it sees it, and nothing wakes SpringBoard only to look. One
// timer for the deadline. done(YES) once the condition holds, else done(condition) at the deadline; called once, on the main thread.
static void DMWaitUntil(BOOL (^condition)(void), double seconds, void (^done)(BOOL ok)) {
    if (condition()) { done(YES); return; }
    __block BOOL over = NO;
    __block CFRunLoopObserverRef observer = NULL;
    void (^finish)(BOOL) = ^(BOOL ok) {
        if (over) return;
        over = YES;
        if (observer) { CFRunLoopObserverInvalidate(observer); CFRelease(observer); observer = NULL; }
        done(ok);
    };
    observer = CFRunLoopObserverCreateWithHandler(kCFAllocatorDefault, kCFRunLoopBeforeTimers | kCFRunLoopBeforeWaiting, true, 0, ^(CFRunLoopObserverRef o, CFRunLoopActivity a) {
        if (!over && condition()) finish(YES);
    });
    if (observer) CFRunLoopAddObserver(CFRunLoopGetMain(), observer, kCFRunLoopCommonModes);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(seconds * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ finish(condition()); });
}
// The greens' waits: on events with the hold on (DMWaitUntil, at most `seconds`), on 50 ms ticks as in 1.8.9.9 with it off (`ticks` of them).
static void DMGreenWait(BOOL (^condition)(void), int ticks, double seconds, void (^done)(BOOL ok)) {
    if (MSBD_FB06_SHIPPED) DMWaitUntil(condition, seconds, done);
    else DMWaitFor(condition, ticks, done);
}
// How far below a window's top its app's content area starts (the title bar the zoom slides off the top): MilkyWay4's title bar view (as
// DMKeepFit reads it), Zetsu's app host inside its window; a reading out of range counts as none (ZoomStill.h MSBDZoomBarFrom).
static CGFloat DMZoomBarHeight(UIView *window) {
    if (!window || window.bounds.size.height < 1.0) return 0.0;
    CGFloat h = window.bounds.size.height;
    if (DMIsZetsuWindow(window)) {
        UIView *host = nil; @try { host = [DMZetsuController((UIWindow *)window) valueForKey:@"hosts"]; } @catch (id e) {}
        if (![host isKindOfClass:[UIView class]] || host.window != (UIWindow *)window) return 0.0;
        return MSBDZoomBarFrom([host convertRect:host.bounds toView:window].origin.y, h);
    }
    UIView *bar = nil; @try { bar = [window valueForKey:@"titleBar"]; } @catch (id e) {}
    return [bar isKindOfClass:[UIView class]] ? MSBDZoomBarFrom(bar.bounds.size.height, h) : 0.0;
}
// (debug builds: the flag /tmp/msb-fb06-slow makes these zooms 8 times slower, so a look picture can catch one half-way; 1 in release)
static double DMFB06Slow(void) {
#if DEBUG
    return DMTestFlag("/tmp/msb-fb06-slow") ? 8.0 : 1.0;
#else
    return 1.0;
#endif
}
// The way back (FB06 part A): the full-screen picture goes into a clipping view that shrinks from the screen to the window's frame; the picture
// inside keeps ONE scale, covering the window's content area (aspect-fill, ZoomStill.h MSBDZoomBackFrame), its top at the content area's top,
// cropped where it overflows; the window fades in over the last part as before. NO: nothing sensible to do this way (the caller's way then).
static BOOL DMShrinkCoverOneScale(UIView *cover, UIView *window) {
    UIView *sup = cover.superview;
    if (!sup || !CGAffineTransformIsIdentity(cover.transform)) return NO;
    // (the window's frame where the cover is: a Zetsu window is a UIWindow of its own, with no superview -- the coordinate spaces meet on the screen)
    CGRect target = [window convertRect:window.bounds toCoordinateSpace:sup];
    CGRect full = cover.frame;
    CGFloat s = 1.0;
    CGRect pic = MSBDZoomBackFrame(full.size, target.size, DMZoomBarHeight(window), &s);
    if (CGRectIsNull(pic) || CGRectIsNull(target) || CGRectIsEmpty(target)) return NO;
    DM_FEATURE_MARK("green-back-one-scale");
    UIView *clip = [[UIView alloc] initWithFrame:full];
    clip.clipsToBounds = YES;
    clip.userInteractionEnabled = NO;
    clip.layer.cornerCurve = kCACornerCurveContinuous;
    [sup insertSubview:clip aboveSubview:cover];
    cover.frame = clip.bounds;
    [clip addSubview:cover];
    gCover = clip;   // (the cover now: DMCoverRemove takes the picture with it)
    UIView *mine = clip;
    double slow = DMFB06Slow();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * slow * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (gCover == mine) DMCoverRemove(); });   // (never left frozen)
    CGFloat finalAlpha = window.alpha;
    window.alpha = 0.0;
    [UIView animateWithDuration:0.40 * slow delay:0 usingSpringWithDamping:0.9 initialSpringVelocity:0 options:0 animations:^{
        clip.frame = target;
        clip.layer.cornerRadius = kMilkyWayCorner;
        cover.transform = CGAffineTransformMakeScale(s, s);
        cover.center = CGPointMake(CGRectGetMidX(pic), CGRectGetMidY(pic));
    } completion:nil];
    [UIView animateWithDuration:0.22 * slow delay:0.18 * slow options:UIViewAnimationOptionCurveEaseIn animations:^{ window.alpha = finalAlpha > 0.0 ? finalAlpha : 1.0; clip.alpha = 0.0; }
                     completion:^(BOOL done) { if (gCover == mine) DMCoverRemove(); }];
    DMLog([NSString stringWithFormat:@"[lights] way back: the full-screen picture into %@ at one scale %.3f (content area from %.1f pt)", NSStringFromCGRect(target), s, pic.origin.y]);
    return YES;
}
// Green on a MilkyWay4 or a Zetsu window (FB06 part A), as Aerial's (DMAerialToFullScreen): the window's picture, cut out of a still of the screen,
// grows at ONE scale until its content area fills the screen (ZoomStill.h: never stretched), the title bar sliding off the top. The cover, the
// zoom's start and the window's close go to the screen at once ([CATransaction flush]); the app opens full screen in the same turn (no fixed
// 0.12 s: FB06 probe P2). The cover goes when the app is in front, laid out for the whole screen (MilkyWay4's scene given back: FrontBoard's
// completion; a scene never resized by us is laid out for it already), SpringBoard's launch is over and the zoom has ended -- on events
// (DMWaitUntil), at most 2.5 s after the app is in front --: one cut a frame after the app's word, else the cover's fade. Reduce Motion: no
// growth, the cross-fade once the app is up, as before. NO: no still to grow (the caller swaps as before).
static BOOL DMZoomToFullScreen(UIView *window, CGRect wf, NSString *bundleID, NSString *tag, void (^close)(void)) {
    UIWindow *host = DMStatusBarWindow();
    UIView *snap = host ? [[UIScreen mainScreen] snapshotViewAfterScreenUpdates:NO] : nil;
    CGRect full = host.bounds;
    CGFloat s = 1.0;
    CGRect to = snap ? MSBDZoomGrownFrame(wf, DMZoomBarHeight(window), full.size, &s) : CGRectNull;
    if (!snap || !bundleID.length || CGRectIsNull(to)) return NO;
    DMCoverRemove();
    UIView *container = [[UIView alloc] initWithFrame:wf];
    container.clipsToBounds = YES;
    container.layer.cornerRadius = kMilkyWayCorner;
    container.layer.cornerCurve = kCACornerCurveContinuous;
    container.userInteractionEnabled = NO;
    snap.layer.anchorPoint = CGPointZero;
    snap.frame = CGRectMake(-wf.origin.x, -wf.origin.y, full.size.width, full.size.height);
    [container addSubview:snap];
    [host addSubview:container];
    gCover = container;
    UIView *mine = container;
    double slow = DMFB06Slow();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(4.0 * slow * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (gCover == mine) DMCoverRemove(); });   // (never left frozen)
    BOOL rm = MSBReduceMotion();
    __block BOOL zoomed = rm;
    if (!rm) {
        DM_FEATURE_MARK("green-zoom-one-scale");
        [UIView animateWithDuration:0.36 * slow delay:0 usingSpringWithDamping:0.92 initialSpringVelocity:0 options:0 animations:^{
            container.frame = to;
            container.layer.cornerRadius = kMilkyWayCorner * s;
            snap.transform = MSBDZoomStillTransform(wf, s);
        } completion:^(BOOL f) { zoomed = YES; }];
    }
    CFTimeInterval pressed = CACurrentMediaTime();
    [CATransaction flush];   // (the cover and the zoom's start on the screen before the close and the launch hold the main thread)
    // (MilkyWay4's close gives the app its whole screen back (DMResetSceneFrame) when we had resized its scene: its completion is the app's word.
    //  Not taken -- a scene we never resized, or Zetsu's close -- the app is laid out for the whole screen already)
    __block BOOL laidOut = NO;
    void (^word)(void) = ^{ laidOut = YES; };
    gNextSceneFrameDone = word;
    close();
    BOOL waitsForWord = gNextSceneFrameDone != word;
    if (!waitsForWord) { gNextSceneFrameDone = nil; laidOut = YES; }
    DMOpenFullScreen(bundleID);
    DMWaitUntil(^BOOL{ return [[DMFrontApp() bundleIdentifier] isEqualToString:bundleID]; }, 2.0, ^(BOOL front) {
        CFTimeInterval frontAt = CACurrentMediaTime() - pressed;
        DMWaitUntil(^BOOL{ return zoomed && laidOut && DMWorkspaceIdle(); }, front ? 2.5 * slow : 0.1, ^(BOOL ready) {
            DMLog([NSString stringWithFormat:@"[%@] %@ full screen: in front %d at %.2f s, the cover goes at %.2f s (%@; zoom %@, launch %@)", tag, bundleID, front, frontAt,
                   CACurrentMediaTime() - pressed, !laidOut ? @"without the app's word" : waitsForWord ? @"the app laid itself out" : @"laid out already",
                   zoomed ? @"over" : @"still running", DMWorkspaceIdle() ? @"over" : @"still running"]);
            if (gCover != container) return;
            if (front && !rm && laidOut && waitsForWord) {   // (the app's word: the zoom ends where the live app is -- one cut, a frame later, as Aerial's)
                DM_FEATURE_MARK("green-zoom-cut-to-app");
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.017 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (gCover == container) DMCoverRemove(); });
                return;
            }
            DMCoverFadeOut(0.0);
        });
    });
    return YES;
}
#if DEBUG
// FB06 probe P4 (debug only; design-1899-fb06-genie-zoom.md 3.3): does a mesh transform on a live app window's own view bend the app's picture --
// another process's hosted layer --, and does meshTransform animate in the render server? Trigger "fb06mesh_<bundle>": that app's window on the
// engine in use (Aerial stage, MilkyWay4 window, Zetsu window) gets a funnel mesh (the bottom edge drawn in toward the middle), animated from
// flat over 4 s; shots during and after show both answers. "fb06mesh_off" takes it away. QuartzCore's factory is type-checked first (P1 read it
// on 15.6.1-18.5); anything unexpected: logged, nothing set.
typedef struct { CGFloat x, y, z; } DMFB06Point3D;
typedef struct { CGPoint from; DMFB06Point3D to; } DMFB06MeshVertex;
typedef struct { unsigned int indices[4]; float w[4]; } DMFB06MeshFace;
static id DMFB06Mesh(CGFloat t) {   // (rows of two vertices; t 0 = flat, 1 = the bottom edge drawn in to 40 % of the width)
    Class mc = NSClassFromString(@"CAMutableMeshTransform");
    SEL f = NSSelectorFromString(@"meshTransformWithVertexCount:vertices:faceCount:faces:depthNormalization:");
    Method m = mc ? class_getClassMethod(mc, f) : NULL;
    const char *types = m ? method_getTypeEncoding(m) : NULL;
    if (!types || !strstr(types, "{CGPoint=dd}{CAPoint3D=ddd}") || !strstr(types, "[4I][4f]")) {
        DMLog([NSString stringWithFormat:@"[fb06p4] the mesh factory is not as expected (%s): nothing set", types ?: "none"]);
        return nil;
    }
    enum { N = 8 };
    DMFB06MeshVertex v[2 * (N + 1)]; DMFB06MeshFace fc[N];
    for (int i = 0; i <= N; i++) {
        CGFloat y = (CGFloat)i / N, pull = t * 0.30 * y * y;
        v[2 * i] = (DMFB06MeshVertex){ {0, y}, {pull, y, 0} };
        v[2 * i + 1] = (DMFB06MeshVertex){ {1, y}, {1 - pull, y, 0} };
    }
    for (int i = 0; i < N; i++) fc[i] = (DMFB06MeshFace){ { (unsigned)(2 * i), (unsigned)(2 * i + 1), (unsigned)(2 * i + 3), (unsigned)(2 * i + 2) }, { 0, 0, 0, 0 } };
    return ((id (*)(id, SEL, NSUInteger, DMFB06MeshVertex *, NSUInteger, DMFB06MeshFace *, NSString *))objc_msgSend)(mc, f, 2 * (N + 1), v, N, fc, @"none");
}
MSBD_INTERNAL void MSBDLeg_FB06MeshProbe(NSString *cmd) {
    static __weak CALayer *probed;
    if ([cmd isEqualToString:@"fb06mesh_off"]) {
        CALayer *l = probed;
        [l removeAnimationForKey:@"fb06p4"]; @try { [l setValue:nil forKey:@"meshTransform"]; } @catch (id e) {}
        DMLog([NSString stringWithFormat:@"[fb06p4] mesh off (%@)", l ? @"was set" : @"none set"]);
        return;
    }
    NSString *bundle = [cmd hasPrefix:@"fb06mesh_"] ? [cmd substringFromIndex:9] : nil;
    DMEngine e = DMActiveEngine();
    UIView *w = !bundle.length ? nil : e == DMEngineZetsu ? (UIView *)DMZetsuWindowFor(bundle) : e == DMEngineAerial ? DMStageForBundle(bundle) : e == DMEngineMilkyWay ? DMFindMilkyWayWindow(bundle) : nil;
    if (!w) { DMLog([NSString stringWithFormat:@"[fb06p4] no window of %@ on engine %d", bundle ?: @"-", (int)e]); return; }
    id flat = DMFB06Mesh(0.0), bent = DMFB06Mesh(1.0);
    if (!flat || !bent) return;
    NSUInteger hosts = 0;
    NSMutableArray<CALayer *> *todo = [NSMutableArray arrayWithObject:w.layer];
    while (todo.count && hosts < 50) { CALayer *l = todo.lastObject; [todo removeLastObject]; if ([NSStringFromClass([l class]) containsString:@"LayerHost"] || [l respondsToSelector:NSSelectorFromString(@"contextId")]) hosts++; [todo addObjectsFromArray:l.sublayers ?: @[]]; }
    @try {
        [w.layer setValue:bent forKey:@"meshTransform"];
        CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"meshTransform"];
        a.fromValue = flat; a.toValue = bent; a.duration = 4.0;
        [w.layer addAnimation:a forKey:@"fb06p4"];
    } @catch (NSException *x) { DMLog([NSString stringWithFormat:@"[fb06p4] refused: %@", x.reason]); return; }
    probed = w.layer;
    DMLog([NSString stringWithFormat:@"[fb06p4] mesh set on %@ (%@, frame %@, %lu hosted-content layers under it), animated from flat over 4 s; mesh now %@", bundle, NSStringFromClass([w class]),
           NSStringFromCGRect(w.frame), (unsigned long)hosts, [w.layer valueForKey:@"meshTransform"] ? @"held" : @"NOT held"]);
}
#endif

// The cover shrinks (a pure transform, no relayout) into the window's frame while the window fades in.
static void DMShrinkCoverInto(UIView *window) {
    UIView *cover = gCover;
    if (!cover) return;
    if (!window) { DMCoverFadeOut(0.0); return; }
    if (MSBD_FB06_SHIPPED && !MSBReduceMotion() && DMShrinkCoverOneScale(cover, window)) return;   // (FB06 part A: one scale, cropped, never squeezed)
    CGRect full = cover.bounds;
    CGRect target = [window.superview convertRect:window.frame toView:cover.superview];
    CGAffineTransform t = CGAffineTransformMake(target.size.width / full.size.width, 0, 0, target.size.height / full.size.height,
                                                CGRectGetMidX(target) - CGRectGetMidX(full), CGRectGetMidY(target) - CGRectGetMidY(full));
    CGFloat finalAlpha = window.alpha;
    window.alpha = 0.0;
    if (MSBReduceMotion()) {   // Reduce Motion: no zoom into the window's frame; the full-screen picture and the window cross-fade
        [UIView animateWithDuration:kMSBRMDuration delay:0 options:UIViewAnimationOptionCurveEaseInOut animations:^{ window.alpha = finalAlpha > 0.0 ? finalAlpha : 1.0; cover.alpha = 0.0; }
                         completion:^(BOOL done) { if (gCover == cover) DMCoverRemove(); }];
        return;
    }
    cover.clipsToBounds = YES;
    cover.layer.cornerCurve = kCACornerCurveContinuous;
    CGFloat scale = MAX(0.2, MIN(t.a, t.d));
    [UIView animateWithDuration:0.40 delay:0 usingSpringWithDamping:0.9 initialSpringVelocity:0 options:0 animations:^{
        cover.transform = t;
        cover.layer.cornerRadius = kMilkyWayCorner / scale;   // the transform shrinks the radius too
    } completion:nil];
    [UIView animateWithDuration:0.22 delay:0.18 options:UIViewAnimationOptionCurveEaseIn animations:^{ window.alpha = finalAlpha > 0.0 ? finalAlpha : 1.0; cover.alpha = 0.0; }
                     completion:^(BOOL done) { if (gCover == cover) DMCoverRemove(); }];
}

// window -> full screen: a snapshot of the window (clipped from a screen snapshot) grows to fill the screen while the
// window is closed and the app is launched underneath; when the app is up, the snapshot fades away.
static void DMExpandWindowToFullScreen(AXWindowView *window, NSString *bundleID, id sender) {
    if (DMWaitForContextMenu([NSString stringWithFormat:@"full screen %p", window], ^{ DMExpandWindowToFullScreen(window, bundleID, sender); })) return;
    DMRememberStageFrame((UIView *)window);   // (where it was is where green on the full-screen app brings it back, whatever moved it last: 1.4.2)
    UIWindow *host = DMStatusBarWindow();
    // (FB06 part A: one scale, Aerial's order and waits on events -- DMZoomToFullScreen; with the hold off, or no still, as in 1.8.9.9 below)
    if (MSBD_FB06_SHIPPED && host && DMZoomToFullScreen((UIView *)window, [window.superview convertRect:window.frame toView:host], bundleID, @"lights", ^{ [window closeButtonAction:sender]; })) return;
    UIView *snap = host ? [[UIScreen mainScreen] snapshotViewAfterScreenUpdates:NO] : nil;
    if (!snap || !bundleID.length) {   // no way to animate: just swap
        [window closeButtonAction:sender];
        if (bundleID.length) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMOpenFullScreen(bundleID); });
        return;
    }
    DMCoverRemove();
    CGRect full = host.bounds;
    CGRect wf = [window.superview convertRect:window.frame toView:host];
    UIView *container = [[UIView alloc] initWithFrame:wf];
    container.clipsToBounds = YES;
    container.layer.cornerRadius = kMilkyWayCorner;
    container.layer.cornerCurve = kCACornerCurveContinuous;
    container.userInteractionEnabled = NO;
    snap.layer.anchorPoint = CGPointZero;
    snap.frame = CGRectMake(-wf.origin.x, -wf.origin.y, full.size.width, full.size.height);
    [container addSubview:snap];
    [host addSubview:container];
    gCover = container;
    UIView *mine = container;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (gCover == mine) DMCoverRemove(); });

    CFTimeInterval start = CACurrentMediaTime();
    CGFloat sx = full.size.width / wf.size.width, sy = full.size.height / wf.size.height;
    // (Reduce Motion: no growth; the window's picture stays where it is and cross-fades to the full-screen app once it is up, DMCoverFadeOut)
    if (!MSBReduceMotion()) [UIView animateWithDuration:0.36 delay:0 usingSpringWithDamping:0.92 initialSpringVelocity:0 options:0 animations:^{
        container.frame = full;
        container.layer.cornerRadius = 0.0;
        snap.transform = CGAffineTransformMake(sx, 0, 0, sy, wf.origin.x * (1.0 - sx), wf.origin.y * (1.0 - sy));
    } completion:nil];

    [window closeButtonAction:sender];   // the window goes away (its app keeps running) ...
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.12 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        DMOpenFullScreen(bundleID);      // ... and the app opens full screen under the growing snapshot
        DMWaitFor(^BOOL{ return [[DMFrontApp() bundleIdentifier] isEqualToString:bundleID]; }, 40, ^(BOOL ok) {
            // The app's own launch zoom (with the Home Screen showing through) runs for a moment after it is "in front":
            // keep the snapshot opaque until that has settled, and until the growth is done, then fade it.
            CFTimeInterval growthLeft = 0.38 - (CACurrentMediaTime() - start);
            DMCoverFadeOut(ok ? MAX(0.36, growthLeft) : 0.0);
        });
    });
}

// green on a full-screen app

// ---- Zetsu (a third, independent windowing engine the owner is trying alongside/instead of Aerial/MilkyWay; investigation only so far, see the dev
// notes) -- minimal first-pass integration: recognise a live ZetsuWindow as the active app for status-bar/menu purposes, the same way Aerial's
// and MilkyWay's own windows already are, WITHOUT touching how Zetsu opens/closes its own windows (it does that itself, already working via its
// own Haptic Touch menu item). Read-only: `_app_id` is a real, plain NSString ivar (confirmed via classearch on a live instance), read with KVC
// the same way this file already reads other tweaks' ivars elsewhere; no alloc/init of anything, no hooking Zetsu's own classes.
static NSArray<UIWindow *> *DMZetsuWindows(void) {
    NSMutableArray<UIWindow *> *out = [NSMutableArray array];
    Class c = objc_getClass("ZetsuWindow");
    if (!c) return out;
    for (UIWindow *w in DMAllWindows())
        if ([w isKindOfClass:c] && !w.hidden && w.alpha > 0.05) [out addObject:w];
    return out;
}
static NSString *DMZetsuWindowBundle(UIWindow *w) {
    // Read fresh every time (perf step 6 kept the first answer on the window, but Zetsu may clear _app_id when it closes a window and keep the
    // object; see DMZetsuAllWindows). Still cheap: the Ivar is looked up once per class and read directly, KVC only if there is no such ivar.
    if (!w) return nil;
    static Class ivClass = Nil; static Ivar iv = NULL;
    Class cls = object_getClass(w);
    if (cls != ivClass) {
        ivClass = cls;
        iv = class_getInstanceVariable(cls, "_app_id");
        const char *type = iv ? ivar_getTypeEncoding(iv) : NULL;
        if (!(type && type[0] == '@')) iv = NULL;
    }
    id bid = nil;
    if (iv) bid = object_getIvar(w, iv);
    else @try { bid = [w valueForKey:@"_app_id"]; } @catch (id e) {}
    return [bid isKindOfClass:[NSString class]] ? bid : nil;
}
// Every ZetsuWindow that still exists, INCLUDING hidden/minimized ones (DMZetsuWindows above only lists the ones on screen).
static NSArray<UIWindow *> *DMZetsuAllWindows(void) {
    NSMutableArray<UIWindow *> *out = [NSMutableArray array];
    Class c = objc_getClass("ZetsuWindow");
    if (!c) return out;
    for (UIWindow *w in DMAllWindows()) {
        if (![w isKindOfClass:c] || !DMZetsuWindowBundle(w).length) continue;
        if (w.hidden && (CGRectIsEmpty(w.bounds) || !w.rootViewController)) continue;   // (closed, below)
        [out addObject:w];
    }
    // (hidden with a 0 x 0 frame, or hidden without its root view controller = closed: Zetsu's close ends by taking its controller out of the
    // window and hiding it (-CloseAppWindow:'s completion, read in Zetsu 1.6.6), and Zetsu sometimes keeps a closed window, _app_id and all, for
    // a while -- at 0 x 0 (it counted as the app's window, so the app's next icon tap did nothing -- iPad 2, Safari) or at the frame its close
    // left (iPad 2, 26 Oct, a 1.5.2 test build that closed Settings' window while SpringBoard opened the app full screen: its next green "moved"
    // that closed window and nothing came). A minimized window is hidden too, but keeps its frame and its controller.)
    return out;
}
// Zetsu is loaded into SpringBoard (our code only runs in SpringBoard, so its classes being here means it is loaded here) and is a tested build.
// (1.6.2 also added -getZetsuMenuWindow to SpringBoard; 1.6.4+ no longer does, so that is not checked any more.)
static BOOL DMZetsuInstalled(void) {
    return objc_getClass("ZetsuWindow") != Nil && objc_getClass("ZetsuAppController") != Nil && DMEngineBuildTested(@"Zetsu");
}
// Opens an app in a Zetsu window, through Zetsu's own entry point. Found in Zetsu.dylib's code: Zetsu hooks
// +[SBIconView activateShortcut:withBundleIdentifier:forIconView:] and, for a shortcut item of type "jp.dcsyhi.zetsu" (its Home Screen
// long-press item), posts an in-process NSNotification "ZetsuSwitcher" carrying the bundle ID; its observer builds the window. So this is
// the same call MilkyWay is driven with (DMLaunchAsWindow), just Zetsu's item type: works for any app, no icon on screen needed, and nothing
// of Zetsu's is alloc/init'ed here (Zetsu creates its own window).
// Apps Zetsu cannot host in a window on iPadOS 16: Reminders (a two-scene app) is started in the background by Zetsu, never shows up in the window, is
// killed by the 10 s background-launch watchdog, and both ways out -- leaving the hidden window, or closing it (our old 6 s rescue) -- crashed
// SpringBoard in -[FBSceneMonitor dealloc] (iPad 2, twice; the second time in the cross-test right after an engine switch). So they are never put
// in a Zetsu window: they open full screen, and a respring's window restore skips them.
static BOOL DMZetsuCannotHost(NSString *bundleID) {
    if (DMTestFlag("/tmp/msb-zetsu-allow-reminders")) return NO;   // (test: whether the Lock Screen fix, DMZetsuHoldBackWhileLocked, made it safe)
    return [bundleID isEqualToString:@"com.apple.reminders"];
}
static NSMutableDictionary<NSString *, NSNumber *> *gZetsuOpening;   // bundle ID -> when DMZetsuLaunch asked Zetsu for its window (until it appears)
// An app's Zetsu window just closed (DMZetsuClose): the window's controller, held weakly -- while it is alive Zetsu builds no new window for the app,
// so a request waits for it to go (ZetsuReopen.h, 1.7.4 item 16).
#include "ZetsuReopen.h"
@interface DMZetsuClosedWindow : NSObject
@property (nonatomic, weak) id controller;
@property (nonatomic) CFTimeInterval at;
@property (nonatomic) BOOL asking;   // (a request is waiting for it)
@end
@implementation DMZetsuClosedWindow
@end
static NSMutableDictionary<NSString *, DMZetsuClosedWindow *> *gZetsuClosed;   // bundle ID -> its window closed last
static NSMutableDictionary<NSString *, NSNumber *> *gZetsuAskedAt;   // bundle ID -> when Zetsu was last asked for its window (a closed controller's -setHost: after it is a reopen)
static void DMZetsuLaunch(NSString *bundleID);
static void DMZetsuAskWhenClosed(NSString *bundleID) {
    DMZetsuClosedWindow *c = gZetsuClosed[bundleID];
    double since = c ? CACurrentMediaTime() - c.at : MSBD_ZETSU_CLOSE_WAIT;
    if (c && MSBDZetsuReopenStep(c.controller != nil, since) == MSBDZetsuWaitForClose) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(MSBD_ZETSU_CLOSE_POLL * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMZetsuAskWhenClosed(bundleID); });
        return;
    }
    if (c) DMLog([NSString stringWithFormat:@"[zetsu] %@: the closed window's controller %@ %.0f ms after the close -> asked now", bundleID, c.controller ? @"still alive at the limit" : @"is gone", since * 1000.0]);
    [gZetsuClosed removeObjectForKey:bundleID];
    DMZetsuLaunch(bundleID);
}
static void DMZetsuLaunch(NSString *bundleID) {
    if (bundleID.length && MSBDWebAppEngineBlocksOpen(bundleID)) return;   // (372d: its profile was last used with a newer web engine)
    if (MSBDMemoryHoldLaunch(bundleID, ^{ DMLaunchIntoTile(bundleID, DMNewWindowFrame()); })) return;   // (quit a moment ago: asked once that process has ended)
    if (DMAppNeedsFullScreen(bundleID)) {
        DMLog([NSString stringWithFormat:@"[fullscreenonly] %@ cannot live in a window: opened full screen instead of a Zetsu window", bundleID]);
        dispatch_async(dispatch_get_main_queue(), ^{ DMOpenFullScreen(bundleID); });
        return;
    }
    if (DMZetsuCannotHost(bundleID)) {
        DMLog([NSString stringWithFormat:@"[zetsu] %@ cannot live in a Zetsu window (it crashed SpringBoard): opened full screen instead", bundleID]);
        dispatch_async(dispatch_get_main_queue(), ^{ DMOpenFullScreen(bundleID); });
        return;
    }
    // Zetsu's own "open this app in a window" is an in-process NSNotification "ZetsuSwitcher" whose object is the bundle ID: 1.6.2 posted it from its
    // Home Screen icon shortcut (activateShortcut hook), 1.6.6 from dragging an app out of its app bar (disassembly: [NSNotification
    // notificationWithName:@"ZetsuSwitcher" object:[app bundleIdentifier]] then -postNotification:, and its observers pass -object to
    // -getAppView:). 1.6.4+ has no Home Screen shortcut any more, so the notification is posted directly, the same way Zetsu posts it (works on both).
    // Nothing of Zetsu's is alloc/init'ed or called here: Zetsu's own observer builds the window. (Its "Stage" menu style takes a different path in that
    // observer; Stage is held off while Zetsu is our engine -- DMZetsuHoldPrefs.)
    if (!bundleID.length || !DMZetsuInstalled()) { DMLog(@"[zetsu] launch as window: Zetsu not available"); return; }
    {   // an app that needed the full-screen-first way this session, and is not running now: that way straight away (DMZetsuWarmStart)
        extern NSMutableSet<NSString *> *gZetsuWarmStartApps; extern void DMZetsuWarmStart(NSString *bundleID, NSString *why);
        if ([gZetsuWarmStartApps containsObject:bundleID] && ![DMLiveRunningBundleIDs() containsObject:bundleID] && !DMTestFlag("/tmp/msb-zetsu-nowarmstart")) {
            DMZetsuWarmStart(bundleID, @"it did not come up in a window from the background earlier");
            return;
        }
    }
    // Its window was just closed: Zetsu builds nothing for the app while that window's controller is alive (~0.7 s after the close on the 17.5):
    // a request then was lost, no window at all. It waits for the controller to go (at most 2 s from the close), then is asked as below.
    DMZetsuClosedWindow *closed = gZetsuClosed[bundleID];
    if (closed && closed.controller && !DMTestFlag("/tmp/msb-zetsu-noclosewait")) {   // (debug switch: as before 1.7.4)
        if (closed.asking) { DMLog([NSString stringWithFormat:@"[zetsu] %@ is already waiting for its closed window to go: not asked twice", bundleID]); return; }
        closed.asking = YES;
        DMLog([NSString stringWithFormat:@"[zetsu] %@: its window closed %.0f ms ago is still being taken down: asked once it has gone", bundleID, (CACurrentMediaTime() - closed.at) * 1000.0]);
        DMZetsuAskWhenClosed(bundleID);
        return;
    }
    if (closed) [gZetsuClosed removeObjectForKey:bundleID];   // (gone already)
    // One window at a time per app: a second request while the first window is still being built made Zetsu build TWO windows for the app, and
    // tearing one down crashed SpringBoard (iPad 2, 2026-09-25: Settings opened by hand 0.2 s before the respring's window restore opened it too ->
    // EXC_BAD_ACCESS in FBScene's client-settings KVO, Safe Mode). So a repeat within 4 s, while the app has no Zetsu window yet, is not passed on:
    // the window already on its way is the one (the restore waits for it and puts it at its saved place). The note goes as soon as the window
    // appears (DMZetsuAdopt), so a later relaunch (SofaScore's layout switch) is never held up by it.
    if (!gZetsuOpening) gZetsuOpening = [NSMutableDictionary dictionary];
    CFTimeInterval now = CACurrentMediaTime();
    NSNumber *prev = gZetsuOpening[bundleID];
    if (prev && now - prev.doubleValue < 4.0 && !DMZetsuWindowFor(bundleID) && !DMTestFlag("/tmp/msb-zetsu-nolaunchdedupe")) {
        DMLog([NSString stringWithFormat:@"[zetsu] %@ is already opening in a window (asked %.2f s ago): not asked again", bundleID, now - prev.doubleValue]);
        return;
    }
    gZetsuOpening[bundleID] = @(now);
    if (!gZetsuAskedAt) gZetsuAskedAt = [NSMutableDictionary dictionary];
    gZetsuAskedAt[bundleID] = @(now);
    DMLog([NSString stringWithFormat:@"[zetsu] launch %@ as a Zetsu window", bundleID]);
    [[NSNotificationCenter defaultCenter] postNotification:[NSNotification notificationWithName:@"ZetsuSwitcher" object:bundleID]];
}
// The app's Zetsu window is on its way and the app has no window of its own yet: Zetsu was asked less than 4 s ago (the one-at-a-time note above),
// or a request waits for the app's closed window to go (item 16) -- a window still being closed is not its window (DMSurfaceWindowForApp's way).
// DMOpenApp does not open the app full screen too then. (1.7.4 review: the wait left no note, so a second open during it went full screen and
// the window came as well once the closed controller had gone.)
static BOOL DMZetsuWindowOnItsWay(NSString *bundleID) {
    if (!bundleID.length) return NO;
    NSNumber *asked = gZetsuOpening[bundleID];
    if (!((asked && CACurrentMediaTime() - asked.doubleValue < 4.0) || gZetsuClosed[bundleID].asking)) return NO;
    UIWindow *zw = DMZetsuWindowFor(bundleID);
    return !zw || [objc_getAssociatedObject(zw, kStageClosingKey) boolValue];
}
static NSString *DMZetsuDescribe(UIWindow *w) {
    id appCtl = nil; @try { appCtl = [w valueForKey:@"ZetsuApp"]; } @catch (id e) {}
    NSMutableString *s = [NSMutableString stringWithFormat:@"%@ %p frame %@ bounds %@ level %.3f hidden %d alpha %.2f key %d transform %@ superview %@",
        DMZetsuWindowBundle(w), w, NSStringFromCGRect(w.frame), NSStringFromCGRect(w.bounds), w.windowLevel, w.hidden, w.alpha, w.isKeyWindow,
        NSStringFromCGAffineTransform(w.transform), w.superview ? NSStringFromClass([w.superview class]) : @"-"];
    for (NSString *k in @[@"_isReduction", @"_appOrientation", @"_pid", @"_sceneId", @"moveRange", @"kWidth", @"kHeight"]) {
        @try { [s appendFormat:@" %@=%@", k, [w valueForKey:k]]; } @catch (id e) {}
    }
    if (appCtl) for (NSString *k in @[@"window_w", @"window_h", @"_isArea", @"_scalingMode", @"_isOrientation", @"first_showing", @"_front_bundleid"]) {
        @try { [s appendFormat:@" ctl.%@=%@", k, [appCtl valueForKey:k]]; } @catch (id e) {}
    }
    UIView *root = w.rootViewController.view;
    if (root) [s appendFormat:@" root %@ %@", NSStringFromClass([root class]), NSStringFromCGRect(root.frame)];
    UIView *stack = nil; @try { stack = [appCtl valueForKey:@"stack"]; } @catch (id e) {}
    if ([stack isKindOfClass:[UIView class]]) {
        [s appendFormat:@"\n    stack %@ autoresizing-constraints %d", NSStringFromCGRect(stack.frame), stack.translatesAutoresizingMaskIntoConstraints];
        NSMutableArray *all = [NSMutableArray arrayWithArray:stack.constraints];
        if (stack.superview) [all addObjectsFromArray:stack.superview.constraints];
        for (NSLayoutConstraint *c in all) if (c.firstItem == stack || c.secondItem == stack) [s appendFormat:@"\n    constraint %@", c];
    }
    return s;
}

// ==== Zetsu as a window engine (Settings > Window Engine > Zetsu) ====
// Everything here drives Zetsu from OUTSIDE: its windows are plain UIWindows (ZetsuWindow), one per app, each hosting the app's full-screen
// scene scaled into it (ZetsuHost's single subview carries a non-uniform scale transform: host size / full-screen size, measured live). Nothing
// of Zetsu's is alloc/init'ed, and no new hooks are put on Zetsu's classes (the only one is the existing, long-tolerated -didAddSubview: styling
// hook). What is used, and why it is safe:
//  - opening: Zetsu's own Home Screen shortcut type (DMZetsuLaunch);
//  - moving/resizing: the window's frame plus the content scale recomputed with Zetsu's own formula (Zetsu's -ZetsuResizeAction: must never
//    be driven from outside: a scripted pan crashed SpringBoard inside Zetsu's CardShrink);
//  - stacking: Zetsu orders its windows by windowLevel (its tap-to-front, -ZetsuTapView:, sets the tapped app to UIWindowLevelStatusBar+2 and
//    every other to +1, read in its code), so our order is kept as distinct levels in that same band, and a raise Zetsu does itself (a real tap
//    on a title bar) is picked up from the level it set;
//  - minimize: the window is faded and hidden exactly like an Aerial stage (DMMinimizeStage), not Zetsu's own title-bar pill (which only a real
//    tap on the pill can undo);
//  - close: Zetsu's own -CloseAppWindow: on the controller Zetsu created.
static void DMCascadeStage(UIView *stage);
static void DMMarkStagePlaced(UIView *stage, CGRect frame);   // (a window opened where we asked: the cascade leaves it there)
static UIView *DMMakeStageLightsFor(UIView *stage);
static const void *kStageIntentKey;   // (defined below) where we last put the window
static const void *kStageClosingKey;   // (defined below)
static const CGFloat kZetsuFrontLevel = 1002.0;   // Zetsu's own front level (UIWindowLevelStatusBar + 2): never put its windows higher than Zetsu itself does
static const void *kZetsuLevelKey = &kZetsuLevelKey;     // the level we last gave the window
static const void *kZetsuAdoptedKey = &kZetsuAdoptedKey; // the window has been seen and set up (size, place, tiling) once
static const void *kZetsuAdoptTimeKey = &kZetsuAdoptTimeKey, *kZetsuSurfacedKey = &kZetsuSurfacedKey;
// The Lock Screen collapses EVERY Zetsu window into its title-bar pill, hidden ones too (a window on another Mac Switcher desktop, one minimized by
// us). DMZetsuAfterUnlock opens the ones on screen again at the unlock and marks the hidden ones: each is opened again when it is shown -- its desktop
// comes (MacSwitcher.h DMMSWApply) or its app is opened (DMZetsuSurface). One mark, set by the event itself, whichever way the window became hidden
// (a window restored on another desktop after a respring had no mark of the away path's own and stayed a pill on its desktop, 1.4 logic test).
static const void *kZetsuLockPillKey = &kZetsuLockPillKey;
static const void *kZetsuShownKey = &kZetsuShownKey;           // the window was on screen once (it showed its app: DMWatchZetsu's 6 s rescue)
static const void *kZetsuExpectedAtKey = &kZetsuExpectedAtKey; // since when it is expected on screen (opened, or its desktop came back; -1: away)
static const void *kZetsuLightsKey = &kZetsuLightsKey;   // our red/yellow/green in its title bar
static NSMutableArray<NSString *> *gZetsuOrder = nil;    // bundle ids, back to front
static BOOL DMIsZetsuWindow(id v) { Class c = objc_getClass("ZetsuWindow"); return c && [v isKindOfClass:c]; }
static id DMZetsuController(UIWindow *w) { id c = nil; @try { c = [w valueForKey:@"ZetsuApp"]; } @catch (id e) {} return c; }
static UIWindow *DMZetsuWindowFor(NSString *bundleID) {
    if (!bundleID.length) return nil;
    for (UIWindow *w in DMZetsuAllWindows()) if ([DMZetsuWindowBundle(w) isEqualToString:bundleID]) return w;
    return nil;
}
// Keeps gZetsuOrder in step with the windows that exist: gone ones leave, new ones go to the front, and a window Zetsu itself raised (a real tap
// on its title bar sets levels outside the ones we gave) goes to the front. No levels are SET here (it runs inside DMAerialStages, which the
// level computation itself uses).
static void DMZetsuSyncOrder(NSArray<UIWindow *> *all) {
    if (!gZetsuOrder) gZetsuOrder = [NSMutableArray array];
    NSMutableDictionary<NSString *, UIWindow *> *by = [NSMutableDictionary dictionary];
    for (UIWindow *w in all) { NSString *b = DMZetsuWindowBundle(w); if (b.length) by[b] = w; }
    for (NSString *b in [gZetsuOrder copy]) if (!by[b]) [gZetsuOrder removeObject:b];
    // Zetsu's own raise (a real tap on a title bar) leaves exactly ONE window strictly above all the others (+2 against +1). Zetsu also puts windows
    // at its front level in other moments (a window becoming visible), which is not a raise: then several share the top level, and our order stays.
    UIWindow *top = nil; CGFloat topLevel = -CGFLOAT_MAX; NSUInteger atTop = 0;
    for (NSString *b in by) {
        UIWindow *w = by[b];
        if (![gZetsuOrder containsObject:b]) { [gZetsuOrder addObject:b]; continue; }
        if (w.windowLevel > topLevel + 0.0001) { top = w; topLevel = w.windowLevel; atTop = 1; }
        else if (fabs(w.windowLevel - topLevel) <= 0.0001) atTop++;
    }
    NSNumber *topMine = top ? objc_getAssociatedObject(top, kZetsuLevelKey) : nil;
    UIWindow *raised = (top && atTop == 1 && by.count > 1 && topMine && fabs(top.windowLevel - topMine.doubleValue) > 0.0001) ? top : nil;
    if (raised) {
        NSString *b = DMZetsuWindowBundle(raised);
        if (![gZetsuOrder.lastObject isEqualToString:b]) { [gZetsuOrder removeObject:b]; [gZetsuOrder addObject:b]; DMLog([NSString stringWithFormat:@"[zetsu] %@ brought to the front by Zetsu (a tap on its title bar)", b]); }
        for (UIWindow *w in all) objc_setAssociatedObject(w, kZetsuLevelKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // Zetsu re-levelled them all: ours are stale
    }
}
static NSArray<UIWindow *> *DMZetsuOrdered(void) {
    NSArray<UIWindow *> *all = DMZetsuAllWindows();
    DMZetsuSyncOrder(all);
    return [all sortedArrayUsingComparator:^NSComparisonResult(UIWindow *a, UIWindow *b) {
        NSUInteger ia = [gZetsuOrder indexOfObject:DMZetsuWindowBundle(a)], ib = [gZetsuOrder indexOfObject:DMZetsuWindowBundle(b)];
        return ia < ib ? NSOrderedAscending : (ia > ib ? NSOrderedDescending : NSOrderedSame);
    }];
}
// The windows' levels: the front one at the level every other engine's windows get (DMDesiredWindowLevel: over the apps, under an open status bar
// menu or Dock menu, behind a full-screen app when "Windows Behind Full-Screen Apps" says so), capped at Zetsu's own front level, and each one
// further back 0.01 lower.
static void DMZetsuApplyLevels(void) {
    NSArray<UIWindow *> *ordered = DMZetsuOrdered();
    if (!ordered.count) return;
    CGFloat top = MIN(DMDesiredWindowLevel(), kZetsuFrontLevel);
    DMWindowPinApplyZetsuLevels(ordered, top);
}
static void DMZetsuFixScale(UIWindow *w);
// Zetsu's own title-bar pill (its minimize) is undone only by a tap on the pill: -ZetsuTapView: is what Zetsu's own tap recognizer on the title
// bar (ZetsuMenu) calls, so it is called here with THAT real recognizer (its view is the real title bar: nothing is faked, unlike the scripted
// pan that crashed Zetsu's resize).
static void DMZetsuTap(UIWindow *w) {
    id ctl = DMZetsuController(w);
    UIView *menu = nil; @try { menu = [ctl valueForKey:@"menu"]; } @catch (id e) {}
    SEL tapSel = NSSelectorFromString(@"ZetsuTapView:");
    if (![menu isKindOfClass:[UIView class]] || ![ctl respondsToSelector:tapSel]) return;
    for (UIGestureRecognizer *g in menu.gestureRecognizers) {
        if (![NSStringFromClass([g class]) isEqualToString:@"UITapGestureRecognizer"]) continue;
        DMLog([NSString stringWithFormat:@"[zetsu] tapping %@'s title bar the way Zetsu's own recognizer does", DMZetsuWindowBundle(w)]);
        ((void (*)(id, SEL, id))objc_msgSend)(ctl, tapSel, g);
        return;
    }
}
static void DMZetsuRaise(UIWindow *w);
static void DMZetsuMove(UIWindow *w, CGRect target, BOOL animated, void (^done)(void));
static CFTimeInterval gZetsuReopenedAt;   // (defined with DMZetsuAfterUnlock)
static void DMZetsuSurface(UIWindow *w) {
    if (!w) return;
    BOOL reduced = NO; @try { reduced = [[w valueForKey:@"_isReduction"] boolValue]; } @catch (id e) {}
    if ([objc_getAssociatedObject(w, kStageHiddenKey) boolValue]) DMRestoreStage(w);
    // (in its pill: opened as a tap on the pill does -- also a window we had minimized that the Lock Screen collapsed meanwhile (kZetsuLockPillKey):
    //  restored, it showed only its pill)
    objc_setAssociatedObject(w, kZetsuLockPillKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (reduced) {
        DMZetsuTap(w);
        // (Zetsu opens a collapsed window at its own height -- 26 pt taller than where we had put it, seen on the iPad 2 with Safari -- which the
        // watcher then took for a hand resize and dropped the window from Fit's tiles. That change is Zetsu's: the window goes back to its place.)
        gZetsuReopenedAt = CACurrentMediaTime();
        __weak UIWindow *weakW = w;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            UIWindow *w2 = weakW; NSValue *intent = w2 ? objc_getAssociatedObject(w2, kStageIntentKey) : nil;
            if (!intent || w2.hidden || DMStageMinimized(w2) || [objc_getAssociatedObject(w2, kStageClosingKey) boolValue]) return;
            CGRect want = intent.CGRectValue, f = w2.frame;
            if (fabs(want.size.width - f.size.width) > 2.0 || fabs(want.size.height - f.size.height) > 2.0) {
                DMLog([NSString stringWithFormat:@"[zetsu] %@: opened from Zetsu's collapsed state at %@: back to its place %@", DMZetsuWindowBundle(w2), NSStringFromCGRect(f), NSStringFromCGRect(want)]);
                gZetsuReopenedAt = CACurrentMediaTime();
                DMZetsuMove(w2, want, NO, nil);
            }
        });
    }
    if (!DMStageMinimized(w) && (w.hidden || w.alpha < 0.05) && !gWindowsHiddenForLibrary) { w.transform = CGAffineTransformIdentity; w.alpha = 1.0; w.hidden = NO; }
    DMZetsuRaise(w);
    DMApplyWindowLevel();
    DMZetsuFixScale(w);
}
static void DMZetsuRaise(UIWindow *w) {
    NSString *b = DMZetsuWindowBundle(w);
    if (!b.length) return;
    if (!gZetsuOrder) gZetsuOrder = [NSMutableArray array];
    [gZetsuOrder removeObject:b]; [gZetsuOrder addObject:b];
    DMZetsuApplyLevels();
}
// The app's picture fills the window's content area: Zetsu's own formula (host size / the scene's full-screen size, per axis), applied again after
// every size change we make (Zetsu itself only recomputes it inside its own resize gesture).
// Zetsu's window content (a UIStackView: title bar, app host, bottom bar) is sized by Zetsu to the window size it chose itself and does not
// follow the window's frame, so after we size the window the stack is given the same size: through its own width/height constraints when it
// has them (their constants, the same thing Zetsu sets), else its frame.
static void DMZetsuFitStack(UIWindow *w) {
    UIView *stack = nil; @try { stack = [DMZetsuController(w) valueForKey:@"stack"]; } @catch (id e) {}
    UIView *root = stack.superview;
    if (![stack isKindOfClass:[UIView class]] || !root) return;
    CGSize want = root.bounds.size;
    if (want.width < 60.0 || want.height < 60.0) return;
    if (fabs(stack.frame.size.width - want.width) < 0.5 && fabs(stack.frame.size.height - want.height) < 0.5 && fabs(stack.frame.origin.x) < 0.5 && fabs(stack.frame.origin.y) < 0.5) return;
    BOOL viaConstraints = NO;
    if (!stack.translatesAutoresizingMaskIntoConstraints) {
        NSMutableArray *all = [NSMutableArray arrayWithArray:stack.constraints];
        [all addObjectsFromArray:root.constraints];
        for (NSLayoutConstraint *c in all) {
            if (c.firstItem != stack || c.secondItem != nil) continue;   // a fixed size of the stack itself
            if (c.firstAttribute == NSLayoutAttributeWidth) { c.constant = want.width; viaConstraints = YES; }
            else if (c.firstAttribute == NSLayoutAttributeHeight) { c.constant = want.height; viaConstraints = YES; }
        }
    }
    if (viaConstraints) { [root setNeedsLayout]; [root layoutIfNeeded]; }
    if (!viaConstraints || fabs(stack.frame.size.width - want.width) > 0.5 || fabs(stack.frame.size.height - want.height) > 0.5) stack.frame = CGRectMake(0, 0, want.width, want.height);
    [stack layoutIfNeeded];
}
static long gSceneFullOrientation = 0;   // (set while DMResetSceneFrameForBundle gives a scene the full screen back: the orientation it gets with it)
static void (^gNextSceneFrameDone)(void) = nil;   // (DMResetSceneFrameForBundle: called once the app has taken the frame -- the update's completion)
static NSHashTable<UIView *> *gA5PicStages;   // Aerial 5: the windows whose corner is dragged or whose picture is held (FBScene's update hooks look only then)
static id DMA5PicCompletion(id scene, id settings, id completion);   // (with the Aerial 5 corner resize)
#if DEBUG
static void DMA5PictureLeakTest(UIView *stage);   // (debug trigger a5picleak_, with the Aerial 5 corner resize)
#endif
// iPad 2 fix (2026-09-24, "grey bars in Zetsu windows", mostly after a hand resize): the app's picture reaches Zetsu's content view through
// _UIContextLayerHostView views that UIKit makes the size of the PORTRAIT screen (768 x 1024) and that clip (masksToBounds). A flexed window lays the
// app out at the window's size (verified in the app: its UIWindow was 878.5 x 596), so in landscape any window wider than 768 pt had everything past
// 768 pt cut off, and Zetsu's grey host showed through on the right. The layer hosts now always have the content view's size (the app's own size
// when flexed, the full-screen picture's otherwise), so they clip exactly at the window's edge.
static void DMZetsuFitLayerHosts(UIView *content) {
    if (!content || DMTestFlag("/tmp/msb-zetsu-nohostfit")) return;
    CGRect want = content.bounds;
    Class hostClass = objc_getClass("_UIContextLayerHostView");
    NSMutableArray<UIView *> *q = [NSMutableArray arrayWithArray:content.subviews];
    for (int n = 0; q.count && n < 16; n++) {
        UIView *v = q.firstObject; [q removeObjectAtIndex:0];
        if (hostClass && [v isKindOfClass:hostClass]) {
            if (!CGAffineTransformIsIdentity(v.transform)) continue;   // (a turned or scaled host is not ours to size)
            if (fabs(v.bounds.size.width - want.size.width) > 0.5 || fabs(v.bounds.size.height - want.size.height) > 0.5 || fabs(v.frame.origin.x) > 0.5 || fabs(v.frame.origin.y) > 0.5) {
                CGRect before = v.frame;
                v.frame = CGRectMake(0, 0, want.size.width, want.size.height);
                static int told = 0; if (told++ < 20) DMLog([NSString stringWithFormat:@"[zflex] layer host %@ -> %@ (the window's content)", NSStringFromCGRect(before), NSStringFromCGRect(v.frame)]);
            }
        }
        [q addObjectsFromArray:v.subviews];
    }
}
static void DMZetsuFixScale(UIWindow *w) {
    if (DMStageMinimized(w)) return;
    DMZetsuFitStack(w);
    UIView *host = nil; @try { host = [DMZetsuController(w) valueForKey:@"hosts"]; } @catch (id e) {}
    UIView *content = [host isKindOfClass:[UIView class]] ? host.subviews.firstObject : nil;
    CGSize hs = host.bounds.size, cs = content.bounds.size;
    if (!content || hs.width < 20.0 || hs.height < 20.0 || cs.width < 20.0 || cs.height < 20.0) return;
    NSString *flexB = DMZetsuWindowBundle(w);
    if (flexB.length && !gZetsuFlexFrames[flexB] && !DMTestFlag("/tmp/msb-zetsu-noflex") && ![objc_getAssociatedObject(w, kStageClosingKey) boolValue]) {
        if (!gZetsuFlexFrames) gZetsuFlexFrames = [NSMutableDictionary dictionary];
        CGRect r0 = [host convertRect:host.bounds toCoordinateSpace:w.screen.coordinateSpace];
        gZetsuFlexFrames[flexB] = [NSValue valueWithCGRect:CGRectZero];   // (set for real just below, with the scene update)
        DMLog([NSString stringWithFormat:@"[zflex] %@: laid out at its window's size %@ instead of Zetsu's scaled full-screen picture", flexB, NSStringFromCGSize(r0.size)]);
    }
    if (flexB.length && gZetsuFlexFrames[flexB]) {   // flexed (see DMZetsuFlexSettings): the app is laid out at the content size, shown 1:1
        CGRect r = [host convertRect:host.bounds toCoordinateSpace:w.screen.coordinateSpace];
        if (!CGRectEqualToRect(gZetsuFlexFrames[flexB].CGRectValue, r)) { gZetsuFlexFrames[flexB] = [NSValue valueWithCGRect:r]; id sc = DMSceneForBundle(flexB); if (sc) DMSetSceneFrame(sc, r); }
        if (!CGAffineTransformIsIdentity(content.transform)) content.transform = CGAffineTransformIdentity;
        if (fabs(cs.width - hs.width) > 0.5 || fabs(cs.height - hs.height) > 0.5) content.bounds = CGRectMake(0, 0, hs.width, hs.height);
        CGPoint mid = CGPointMake(hs.width / 2.0, hs.height / 2.0);
        if (fabs(content.center.x - mid.x) > 0.5 || fabs(content.center.y - mid.y) > 0.5) content.center = mid;
        DMZetsuFitLayerHosts(content);
        {   // behind the app: the system background (black in Dark Mode) instead of Zetsu's light grey, so the edge a live resize uncovers before the app
            // catches up (a few pt, for a tenth of a second) blends in
            UIColor *bg = [[UIColor systemBackgroundColor] resolvedColorWithTraitCollection:[UITraitCollection traitCollectionWithUserInterfaceStyle:DMSystemInterfaceStyle()]];
            if (!DMTestFlag("/tmp/msb-zetsu-nohostfit") && ![host.backgroundColor isEqual:bg]) host.backgroundColor = bg;
        }
        return;
    }
    DMZetsuFitLayerHosts(content);
    CGAffineTransform want = CGAffineTransformMakeScale(hs.width / cs.width, hs.height / cs.height);
    CGAffineTransform now = content.transform;
    CGPoint mid = CGPointMake(hs.width / 2.0, hs.height / 2.0);
    if (fabs(now.a - want.a) < 0.0005 && fabs(now.d - want.d) < 0.0005 && fabs(now.b) < 0.0005 && fabs(now.c) < 0.0005 &&
        fabs(content.center.x - mid.x) < 0.5 && fabs(content.center.y - mid.y) < 0.5) return;
    content.transform = want;
    content.center = mid;
}
static void DMZetsuMove(UIWindow *w, CGRect target, BOOL animated, void (^done)(void)) {
    if (!w || CGRectIsNull(target) || CGRectIsEmpty(target)) { if (done) done(); return; }
    extern BOOL gMoveKeepsOrderFlag(void);
    if (!gMoveKeepsOrderFlag()) DMZetsuRaise(w);
    void (^apply)(void) = ^{ w.frame = target; [w layoutIfNeeded]; DMZetsuFixScale(w); };
    void (^finish)(BOOL) = ^(BOOL f) { DMZetsuFixScale(w); DMRememberStageFrame(w); DMSaveWindowState(); if (done) done(); };
    if (!animated) { [UIView performWithoutAnimation:apply]; finish(YES); return; }
    MSBAnimate(gMSBDTileLanding ? MSBDSpringSettle(kMSBDSpringPlace) : 0.36, 0, gMSBDTileLanding ? MSBDSpringRatio(kMSBDSpringPlace) : 1.0, UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, apply, finish);   // (Reduce Motion: a short ease-in-out move; 572: let go at the screen's edge, into its tile with a small swing)
}
// Closes the Zetsu window (the app keeps running), through Zetsu's own close on the controller it created. Marked as closing first, so the
// scene-foreground veto (DMKeepWindowedApp) lets the app go to the background as Zetsu tears the window down.
static void DMZetsuClose(UIWindow *w) {
    if (!w) return;
    if (DMWaitForContextMenu([NSString stringWithFormat:@"close %p", w], ^{ DMZetsuClose(w); })) return;
    objc_setAssociatedObject(w, kStageClosingKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC); { extern BOOL gFitClosureCheckDue; gFitClosureCheckDue = YES; }
    { NSString *fb = DMZetsuWindowBundle(w); if (fb.length) [gZetsuFlexFrames removeObjectForKey:fb]; }   // the app gets full-screen frames again
    id ctl = DMZetsuController(w);
    SEL closeSel = NSSelectorFromString(@"CloseAppWindow:");
    NSString *cb = DMZetsuWindowBundle(w);
    if (ctl && cb.length) {   // (its controller watched until it is gone: a reopen waits for it, DMZetsuLaunch)
        if (!gZetsuClosed) gZetsuClosed = [NSMutableDictionary dictionary];
        DMZetsuClosedWindow *c = [DMZetsuClosedWindow new]; c.controller = ctl; c.at = CACurrentMediaTime();
        gZetsuClosed[cb] = c;
    }
    if (cb.length) [gZetsuOpening removeObjectForKey:cb];   // (a window still on its way is not on its way any more: a reopen is asked, not taken for a repeat)
    DMLog([NSString stringWithFormat:@"[zetsu] closing the window of %@", DMZetsuWindowBundle(w)]);
    if ([ctl respondsToSelector:closeSel]) ((void (*)(id, SEL, BOOL))objc_msgSend)(ctl, closeSel, NO);
}
// Window -> full screen (the green light): a snapshot of the window grows to fill the screen while the window closes and the app opens full
// screen underneath (the same transition as MilkyWay's, DMExpandWindowToFullScreen). Zetsu's scene is already full-screen size, so the app
// needs no re-layout.
static void DMZetsuToFullScreen(UIWindow *w) {
    NSString *bundleID = DMZetsuWindowBundle(w);
    if (!w || !bundleID.length) return;
    if (DMWaitForContextMenu([NSString stringWithFormat:@"full screen %p", w], ^{ DMZetsuToFullScreen(w); })) return;
    // (where it was is where green on the full-screen app brings it back, whatever moved it last, as MilkyWay4's DMExpandWindowToFullScreen and
    //  Aerial's DMAerialToFullScreen record it at this same point, after a context menu's wait: 1.8.8, App Window Sizes design 1.9. Before, Zetsu
    //  kept only the window's last move's end, so after App Window Sizes forgot it green and back gave the app's new size, not the one it had)
    DMRememberStageFrame((UIView *)w);
    DMLog([NSString stringWithFormat:@"[zetsu] %@ to full screen (its place kept for the way back: %@)", bundleID, gLastWindowFrames[bundleID] ? NSStringFromCGRect(gLastWindowFrames[bundleID].CGRectValue) : @"none"]);
    UIWindow *host = DMStatusBarWindow();
    if (MSBD_FB06_SHIPPED && host) {   // (FB06 part A: one scale, Aerial's order and waits on events -- DMZoomToFullScreen; with the hold off, or no still, as in 1.8.9.9 below)
        gPendingFrontBundle = [bundleID copy]; gPendingFrontUntil = CACurrentMediaTime() + 3.0;
        if (DMZoomToFullScreen(w, w.frame, bundleID, @"zetsu", ^{ DMZetsuClose(w); })) return;
    }
    UIView *snap = host ? [[UIScreen mainScreen] snapshotViewAfterScreenUpdates:NO] : nil;
    gPendingFrontBundle = [bundleID copy]; gPendingFrontUntil = CACurrentMediaTime() + 3.0;
    if (!snap) { DMZetsuClose(w); dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMOpenFullScreen(bundleID); }); return; }
    DMCoverRemove();
    CGRect full = host.bounds;
    CGRect wf = w.frame;
    UIView *container = [[UIView alloc] initWithFrame:wf];
    container.clipsToBounds = YES;
    container.layer.cornerRadius = kMilkyWayCorner;
    container.layer.cornerCurve = kCACornerCurveContinuous;
    container.userInteractionEnabled = NO;
    snap.layer.anchorPoint = CGPointZero;
    snap.frame = CGRectMake(-wf.origin.x, -wf.origin.y, full.size.width, full.size.height);
    [container addSubview:snap];
    [host addSubview:container];
    gCover = container;
    UIView *mine = container;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (gCover == mine) DMCoverRemove(); });
    CFTimeInterval start = CACurrentMediaTime();
    CGFloat sx = full.size.width / wf.size.width, sy = full.size.height / wf.size.height;
    if (!MSBReduceMotion()) [UIView animateWithDuration:0.36 delay:0 usingSpringWithDamping:0.92 initialSpringVelocity:0 options:0 animations:^{   // (Reduce Motion: no growth, a cross-fade once the app is up)
        container.frame = full;
        container.layer.cornerRadius = 0.0;
        snap.transform = CGAffineTransformMake(sx, 0, 0, sy, wf.origin.x * (1.0 - sx), wf.origin.y * (1.0 - sy));
    } completion:nil];
    DMZetsuClose(w);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.12 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        DMOpenFullScreen(bundleID);
        DMWaitFor(^BOOL{ return [[DMFrontApp() bundleIdentifier] isEqualToString:bundleID]; }, 40, ^(BOOL ok) {
            CFTimeInterval growthLeft = 0.38 - (CACurrentMediaTime() - start);
            DMLog([NSString stringWithFormat:@"[zetsu] %@ %@ full screen", bundleID, ok ? @"is" : @"did NOT come up"]);
            DMCoverFadeOut(ok ? MAX(0.36, growthLeft) : 0.0);
        });
    });
}
// Our red / yellow / green in the window's title bar (Zetsu's ZetsuMenu, top left), the same DMStageLights Aerial windows get; Zetsu's own
// close / minimize / kill buttons in its bottom bar are hidden (they did the same three things, differently); its rotate button stays.
// ---- Zetsu in the Aerial 3.0 look ------------------------------------------------------------------------------------------------------------
// Zetsu's title bar carries the app's name and icon, and a 25 pt bar under the app holds its resize handle (and a rotate button). Like on Aerial
// 3.0: no name or icon in the title bar, no bottom bar -- the app goes down to the window's bottom edge -- and the two bottom corners resize the
// window with our grips (Zetsu's own resize, -ZetsuResizeAction:, must never be driven from outside: it crashed SpringBoard; ours resizes the
// window frame the way DMZetsuMove does, and the app is laid out at the new size, see DMZetsuFlexSettings). Debug: /tmp/msb-zetsu-nomacshape.
@interface DMZetsuGripBox : UIView
@property (nonatomic, weak) UIWindow *zwindow;
@property (nonatomic) BOOL left;
@property (nonatomic) CGRect startFrame;
@property (nonatomic) CGPoint startPoint;
@property (nonatomic) CGPoint beforeDelta;
@property (nonatomic) CGFloat caught;
@property (nonatomic) BOOL atMinimum;   // (this drag has reached the smallest a window may be: logged once)
@end
static void DMZetsuFitStack(UIWindow *w);
static void DMZetsuFixScale(UIWindow *w);
// Where the finger went down, in screen space. A pan is only recognized after the finger has moved ~10-15 pt, and UIKit counts the drag from
// there: a Zetsu window's corner (grip) or title bar trailed the finger by that much for the whole drag (M1, iPadOS 15, 26 Sep: a (-50, -70)
// grip drag resized by (-42, -58.5), a (+80, +100) one by (+70.5, +88.5); the translation at recognition is already 0). So the touch-down
// point is noted where the touch begins (the grip box itself; the title bar's DMZetsuTopClamp) and the drag is measured from it, together
// with the window's frame at that moment (Zetsu's own title drag already moves the window a little before ours is recognized: measured from
// the touch-down with the later frame, a (+40, +60) title drag moved it by (+47.5, +71.5)). A point that is old or far away (another touch)
// is not used: the drag is then measured from the recognition point and frame, as before.
@interface DMWeakTouchBox : NSObject
@property (nonatomic, weak) UITouch *touch;
+ (instancetype)boxWithTouch:(UITouch *)t;
@end
@implementation DMWeakTouchBox
+ (instancetype)boxWithTouch:(UITouch *)t { DMWeakTouchBox *b = [DMWeakTouchBox new]; b.touch = t; return b; }
@end
static const void *kZetsuTouchDownKey = &kZetsuTouchDownKey;
static const void *kZetsuTouchNowKey = &kZetsuTouchNowKey;
static void DMZetsuNoteTouchDown(UIWindow *w, NSSet<UITouch *> *touches) {
    if (w) objc_setAssociatedObject(w, kZetsuTouchNowKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UITouch *t = touches.anyObject;
    if (!w || !t || touches.count != 1) { if (w) objc_setAssociatedObject(w, kZetsuTouchDownKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); return; }
    CGPoint p = [w convertPoint:[t locationInView:w] toCoordinateSpace:w.screen.coordinateSpace];
    objc_setAssociatedObject(w, kZetsuTouchDownKey, @[[NSValue valueWithCGPoint:p], @(CACurrentMediaTime()), [NSValue valueWithCGRect:w.frame], [DMWeakTouchBox boxWithTouch:t], @(t.timestamp)], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
// Where the finger is now, in screen space. A pan only reports a move when the finger's point IN THE WINDOW changed; while the window follows the
// finger 1:1, two equal steps in a row look like no move at all, so the pan skipped the last step(s) and the window stopped one step short (iPad 2,
// iOS 16, 26 Sep: title-bar drags of (+40, +60) ended at (+39, +58.5), a left-grip drag of +60 at +58.5; 1.5 pt, every time the last steps were
// equal). The touch itself still gets every move: a watcher recognizer (DMZetsuTouchWatch) notes its screen point, and the pans use that.
static void DMZetsuNoteTouchNow(UIWindow *w, NSSet<UITouch *> *touches) {
    UITouch *t = touches.anyObject;
    if (!w || !t || touches.count != 1) return;
    CGPoint p = [w convertPoint:[t locationInView:w] toCoordinateSpace:w.screen.coordinateSpace];
    objc_setAssociatedObject(w, kZetsuTouchNowKey, @[[NSValue valueWithCGPoint:p], @(CACurrentMediaTime())], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
@interface DMZetsuTouchWatch : UIGestureRecognizer <UIGestureRecognizerDelegate>
@end
@implementation DMZetsuTouchWatch   // (only looks: never recognizes, cancels or delays anything; it keeps getting the touch while a pan runs)
- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { DMZetsuNoteTouchNow(self.view.window, touches); }
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { DMZetsuNoteTouchNow(self.view.window, touches); self.state = UIGestureRecognizerStateFailed; }
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { self.state = UIGestureRecognizerStateFailed; }
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)a shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)b { return YES; }
@end
static CGPoint DMZetsuPanPointOnScreen(UIPanGestureRecognizer *g, UIWindow *w) {
    CGPoint p = [w convertPoint:[g locationInView:w] toCoordinateSpace:w.screen.coordinateSpace];
    NSArray *n = objc_getAssociatedObject(w, kZetsuTouchNowKey);
    if (n.count != 2 || CACurrentMediaTime() - [n[1] doubleValue] > 0.5) return p;
    CGPoint q = [n[0] CGPointValue];
    return hypot(q.x - p.x, q.y - p.y) < 30.0 ? q : p;   // (only a step or two apart; anything else is another touch)
}
static CGPoint DMPanDownPointOnScreen(UIPanGestureRecognizer *g, UIWindow *w, CGRect *frame) {   // (*frame: in, the frame now; out, the frame at that point)
    CGPoint now = [w convertPoint:[g locationInView:w] toCoordinateSpace:w.screen.coordinateSpace];
    NSArray *d = objc_getAssociatedObject(w, kZetsuTouchDownKey);
    objc_setAssociatedObject(w, kZetsuTouchDownKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (d.count < 3 || CACurrentMediaTime() - [d[1] doubleValue] > MSBD_SMOOTH_MAX_AGE) return now;
    CGPoint down = [d[0] CGPointValue]; CGRect f = [d[2] CGRectValue];
    UITouch *dt = (d.count >= 5 && [d[3] isKindOfClass:[DMWeakTouchBox class]]) ? ((DMWeakTouchBox *)d[3]).touch : nil;
    double downTs = d.count >= 5 ? [d[4] doubleValue] : 0.0;
    BOOL same = dt && g.numberOfTouches == 1 && dt.phase != UITouchPhaseEnded && dt.phase != UITouchPhaseCancelled;
    double lim = MSBDSmoothMaxBefore(same, same ? (dt.timestamp - downTs) : 0.0);
    if (!(hypot(now.x - down.x, now.y - down.y) < lim) || f.size.width < 50.0 || f.size.height < 50.0) return now;
    if (frame) *frame = f;
    return down;
}
@implementation DMZetsuGripBox
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { DMZetsuNoteTouchDown(self.window, touches); [super touchesBegan:touches withEvent:event]; }
- (void)pan:(UIPanGestureRecognizer *)g {
    UIWindow *w = self.zwindow;
    if (!w) return;
    CGPoint p = DMZetsuPanPointOnScreen(g, w);
    DMRZGripDrag(p, w.screen, g.state);   // (1.8.9 F51b: macOS's resize pointers follow the drag's own point -- no hovers come while it runs)
    if (g.state == UIGestureRecognizerStateBegan) {
        CGRect cur = w.frame, f0 = cur; CGPoint p0 = DMPanDownPointOnScreen(g, w, &f0);
        self.startFrame = cur; self.startPoint = p;
        self.beforeDelta = CGPointMake((p.x - p0.x) + (self.left ? (cur.origin.x - f0.origin.x) : (f0.size.width - cur.size.width)), (p.y - p0.y) + (f0.size.height - cur.size.height));
        self.caught = 0.0; self.atMinimum = NO;
        objc_setAssociatedObject(w, kStageGestureKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMZetsuRaise(w);   // (iPad 2, 2026-09-24: a window resized by its grip stayed behind its neighbours; like macOS, it comes to the front)
        return;
    }
    BOOL end = g.state != UIGestureRecognizerStateBegan && g.state != UIGestureRecognizerStateChanged;
    CGRect s0 = self.startFrame; CGPoint since = CGPointMake(p.x - self.startPoint.x, p.y - self.startPoint.y), b = self.beforeDelta;
    self.caught = MSBDSmoothAdvance(self.caught, since.x, since.y, b.x, b.y, end);
    CGFloat dx = since.x + b.x * self.caught, dy = since.y + b.y * self.caught;
    CGSize sc = w.screen.bounds.size;
    // (never smaller than a window may be -- WindowMinSize.h, as Stage Manager's: 320 x 324 since 1.7.0, 320 x 260 before -- nor past the screen's
    //  edges; the top edge and the side not dragged stay)
    CGSize minSize = MSBDWindowMinSize();
    CGRect f = MSBDWindowCornerDrag(s0, CGPointMake(dx, dy), self.left, minSize, sc);
    if ((self.left ? s0.size.width - dx : s0.size.width + dx) < minSize.width || s0.size.height + dy < minSize.height) {
        DM_FEATURE_MARK("zetsu-corner-min-size");
        if (!self.atMinimum) { self.atMinimum = YES; DMLog([NSString stringWithFormat:@"[minsize] %@: the corner stops at the smallest a window may be (%@)", DMZetsuWindowBundle(w), NSStringFromCGSize(f.size)]); }
    }
    DMTitleRecordHandEnded(w, g.state);   // (a resize by hand: the title bar's frame from before is older, P4-1; also one cut short, L2)
    [UIView performWithoutAnimation:^{ w.frame = f; [w layoutIfNeeded]; DMZetsuFitStack(w); }];
    if (g.state == UIGestureRecognizerStateEnded) {   // (1.7.3 item 3: let go, its two sides line up with what is near)
        CGRect to = DMSnapEngineWindow(w, f, (self.left ? MSBDSnapLeft : MSBDSnapRight) | MSBDSnapBottom);
        if (!CGRectEqualToRect(to, f))   // (572, FB05 part A: it settles there as a moved window does -- it jumped up to 10 pt)
            MSBAnimate(0.36, 0, 1.0, UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, ^{ w.frame = to; [w layoutIfNeeded]; DMZetsuFixScale(w); }, ^(BOOL done) { DMZetsuFixScale(w); });
    }
    {   // (iPad 2, 2026-09-24) the app follows the drag every 0.1 s (the 0.2 s watcher alone left a strip of Zetsu's grey at the moving edge)
        static CFTimeInterval lastFit = 0; CFTimeInterval t = CACurrentMediaTime();
        if (g.state == UIGestureRecognizerStateChanged && t - lastFit >= 0.1) { lastFit = t; DMZetsuFixScale(w); }
    }
    if (g.state == UIGestureRecognizerStateEnded || g.state == UIGestureRecognizerStateCancelled || g.state == UIGestureRecognizerStateFailed) {
        objc_setAssociatedObject(w, kStageGestureKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMZetsuFixScale(w);
        DMRememberStageFrame(w);
        DMFitGroupForget(DMZetsuWindowBundle(w));   // resized by hand: no longer tiled
        DMSaveWindowState();
        DMLog([NSString stringWithFormat:@"[zetsu] %@ resized by hand to %@", DMZetsuWindowBundle(w), NSStringFromCGRect(w.frame)]);
    }
}
@end
// The title bar moves the window with the finger, 1:1 (measured with a real injected drag: Zetsu's own title-bar drag moved the window only ~71% of
// the finger's way -- 28.5 x 86 pt for a 40 x 120 pt drag -- so the window slid away from under the finger). Our pan cancels Zetsu's own touch
// handling once it recognises (cancelsTouchesInView) and places the window from where it started plus the finger's travel on the screen.
@interface DMZetsuBarPan : NSObject
+ (instancetype)shared;
@end
static void DMZetsuRaise(UIWindow *w);
static const void *kZetsuBarPanKey = &kZetsuBarPanKey, *kZetsuBarStartKey = &kZetsuBarStartKey;
@implementation DMZetsuBarPan
+ (instancetype)shared { static DMZetsuBarPan *p; static dispatch_once_t once; dispatch_once(&once, ^{ p = [DMZetsuBarPan new]; }); return p; }
- (void)pan:(UIPanGestureRecognizer *)g {
    UIWindow *w = g.view.window;
    if (!w) return;
    CGPoint p = DMZetsuPanPointOnScreen(g, w);
    if (g.state == UIGestureRecognizerStateBegan) {
        CGRect cur = w.frame, f0 = cur; CGPoint p0 = DMPanDownPointOnScreen(g, w, &f0);
        CGPoint b = CGPointMake((f0.origin.x + p.x - p0.x) - cur.origin.x, (f0.origin.y + p.y - p0.y) - cur.origin.y);
        objc_setAssociatedObject(w, kZetsuBarStartKey, @[[NSValue valueWithCGRect:cur], [NSValue valueWithCGPoint:p], [NSValue valueWithCGPoint:b], @0.0], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(w, kStageGestureKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMZetsuRaise(w);
        DMRStripWindowDrag(w, g, g.state);   // (the Recent Windows Strip, 1.8.8.4: a drag begins)
        MSBDTileDrag(w, g, g.state, p, cur);   // (572: and the places at the screen's edges)
        return;
    }
    NSArray *start = objc_getAssociatedObject(w, kZetsuBarStartKey);
    if (start.count != 4) return;
    BOOL end = g.state != UIGestureRecognizerStateBegan && g.state != UIGestureRecognizerStateChanged;
    CGRect f0 = [start[0] CGRectValue]; CGPoint p0 = [start[1] CGPointValue], b = [start[2] CGPointValue];
    CGPoint since = CGPointMake(p.x - p0.x, p.y - p0.y);
    double caught = MSBDSmoothAdvance([start[3] doubleValue], since.x, since.y, b.x, b.y, end);
    if (!end) objc_setAssociatedObject(w, kZetsuBarStartKey, @[start[0], start[1], start[2], @(caught)], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    CGRect f = CGRectOffset(f0, since.x + b.x * caught, since.y + b.y * caught);
    f.origin.y = MAX(DMTopLimit(), f.origin.y);   // the title bar never goes above the screen's top edge, nor under the status bar while it shows (24 pt; 0 while it hides itself)
    [UIView performWithoutAnimation:^{ w.frame = f; }];
    // (the Recent Windows Strip, 1.8.8.4: over its cards it steps aside at once, at its edge it opens a slot; let go there, the window goes in -- its
    //  snap, Behind the Dock, the title bar's record and its place left alone: it comes back where it was before the drag)
    BOOL toStrip = DMRStripWindowDrag(w, g, g.state) || MSBDTileDrag(w, g, g.state, p, f0);   // (572: or let go at the screen's edge; the point is the finger's now, the window has moved since)
    if (g.state == UIGestureRecognizerStateEnded || g.state == UIGestureRecognizerStateCancelled || g.state == UIGestureRecognizerStateFailed) {
        objc_setAssociatedObject(w, kStageGestureKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(w, kZetsuBarStartKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (toStrip) { DMZetsuFixScale(w); return; }
        if (g.state == UIGestureRecognizerStateEnded) DMSnapMoveEnded(w);   // (1.7.3 item 3: let go, it lines up with what is near)
        else DMTitleRecordHandEnded(w, g.state);   // (a move by hand cut short: moved all the same, review 1.8.3 L2)
        if (g.state == UIGestureRecognizerStateCancelled) DMBehindDockMoveEnded(w);   // (... and left behind the Dock or not, as one let go: 1.8.7.5)
        DMZetsuFixScale(w);
        DMRememberStageFrame(w);
        DMFitGroupForget(DMZetsuWindowBundle(w));   // moved by hand: no longer tiled
        DMSaveWindowState();
        DMLog([NSString stringWithFormat:@"[zetsu] %@ moved by its title bar to %@", DMZetsuWindowBundle(w), NSStringFromCGRect(w.frame)]);
    }
}
@end
// Zetsu can also move a window by its own touch handling on the title bar (a drag that begins before our pan recognises -- seen right after a
// respring: the window went 9 pt above the top edge, its lights half off-screen, or up over the status bar). This watcher only looks: when a touch on
// the title bar ends with the window above the allowed top (right under the status bar; 0 while the bar hides itself), the window is put back there.
@interface DMZetsuTopClamp : UIGestureRecognizer <UIGestureRecognizerDelegate>
@end
@implementation DMZetsuTopClamp
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { DMZetsuNoteTouchDown(self.view.window, touches); }
- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { DMZetsuNoteTouchNow(self.view.window, touches); }
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { DMZetsuNoteTouchNow(self.view.window, touches); [self clamp]; self.state = UIGestureRecognizerStateFailed; }
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { [self clamp]; self.state = UIGestureRecognizerStateFailed; }
- (void)clamp {
    UIWindow *w = self.view.window;
    dispatch_async(dispatch_get_main_queue(), ^{   // (after Zetsu's own touch handling has placed it)
        if (!w || w.hidden || [objc_getAssociatedObject(w, kStageGestureKey) boolValue]) return;
        // (only a window at its place: a tap on its yellow light ends here too, and the window flies into its Dock icon by then -- its frame the flight's.
        //  Kept out of a side Dock, that flying frame moved the window by the Dock's room, and it came back from the Dock 54 to 66 pt toward the middle:
        //  A12Z F8, M1, 1.8.2.2. Minimized by us or by Zetsu, or under a turn of ours, it is not where it stands.)
        if ([objc_getAssociatedObject(w, kStageHiddenKey) boolValue] || DMStageMinimized(w) || !CGAffineTransformIsIdentity(w.transform)) return;
        {   // (Settings > Dock > Position: Zetsu's own drag, let go under a Dock at a screen side, as our pan's)
            CGRect kept = DMDockSideKept(w.frame, MSBDSnapMove);
            if (!CGRectEqualToRect(kept, w.frame)) { DMZetsuMove(w, kept, YES, nil); return; }
        }
        CGFloat top = DMTopLimit();
        if (w.frame.origin.y >= top - 0.5) return;
        CGRect f = w.frame; CGFloat was = f.origin.y; f.origin.y = top;
        DMZetsuMove(w, f, YES, nil);
        DMLog([NSString stringWithFormat:@"[zetsu] %@ was dragged above the top (y %.1f): back to %.0f", DMZetsuWindowBundle(w), was, top]);
    });
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)a shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)b { return YES; }
@end
static const void *kZetsuTopClampKey = &kZetsuTopClampKey;
static const void *kZetsuGripLKey = &kZetsuGripLKey, *kZetsuGripRKey = &kZetsuGripRKey;
static void DMZetsuMacShape(UIWindow *w, UIView *menu, UIView *toolbar) {
    if (DMTestFlag("/tmp/msb-zetsu-nomacshape")) return;
    for (UIView *v in menu.subviews) {   // the app's name and icon: not on a Mac title bar; nor Zetsu's frosted layer (it lightened our bar colour: 110 vs 3.0's 48)
        if ([v isKindOfClass:[UILabel class]] || [v isKindOfClass:[UIVisualEffectView class]] || ([v isMemberOfClass:[UIImageView class]] && v.bounds.size.width < 30.0)) { if (!v.hidden) v.hidden = YES; }
    }
    for (NSLayoutConstraint *c in menu.constraints)   // 24 pt, like Aerial 3.0's title bar (Zetsu's is 25)
        if (c.firstItem == menu && c.secondItem == nil && c.firstAttribute == NSLayoutAttributeHeight && fabs(c.constant - 25.0) < 0.5) c.constant = 24.0;
    if ([toolbar isKindOfClass:[UIView class]] && !toolbar.hidden) toolbar.hidden = YES;   // (an arranged view of Zetsu's stack: the app takes its room)
    if (!objc_getAssociatedObject(menu, kZetsuBarPanKey)) {
        UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:[DMZetsuBarPan shared] action:@selector(pan:)];
        pan.maximumNumberOfTouches = 1;
        pan.cancelsTouchesInView = YES;
        [menu addGestureRecognizer:pan];
        objc_setAssociatedObject(menu, kZetsuBarPanKey, pan, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (!objc_getAssociatedObject(menu, kZetsuTopClampKey)) {
        DMZetsuTopClamp *c = [[DMZetsuTopClamp alloc] initWithTarget:nil action:nil];
        c.cancelsTouchesInView = NO; c.delaysTouchesBegan = NO; c.delaysTouchesEnded = NO; c.delegate = c;
        [menu addGestureRecognizer:c];
        objc_setAssociatedObject(menu, kZetsuTopClampKey, c, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    UIView *root = menu.superview.superview;   // window > root > stack > menu
    if (!root) return;
    BOOL dark = DMSystemInterfaceStyle() == UIUserInterfaceStyleDark;
    for (int side = 0; side < 2; side++) {
        const void *key = side == 0 ? kZetsuGripLKey : kZetsuGripRKey;
        DMZetsuGripBox *box = objc_getAssociatedObject(w, key);
        if (!box) {
            box = [[DMZetsuGripBox alloc] initWithFrame:CGRectMake(0, 0, 32.0, 32.0)];
            box.zwindow = w; box.left = side == 0; box.accessibilityIdentifier = @"MSBGrip";
            box.autoresizingMask = UIViewAutoresizingFlexibleTopMargin | (side == 0 ? UIViewAutoresizingFlexibleRightMargin : UIViewAutoresizingFlexibleLeftMargin);
            UIView *g = DMMakeResizeGrip(); g.userInteractionEnabled = NO;
            g.center = CGPointMake(side == 0 ? kMilkyWayCorner : 32.0 - kMilkyWayCorner, 32.0 - kMilkyWayCorner);
            g.transform = CGAffineTransformMakeRotation(side == 0 ? -M_PI_4 : M_PI_4);
            [box addSubview:g];
            [box addGestureRecognizer:[[UIPanGestureRecognizer alloc] initWithTarget:box action:@selector(pan:)]];
            DMZetsuTouchWatch *tw = [[DMZetsuTouchWatch alloc] initWithTarget:nil action:nil];
            tw.cancelsTouchesInView = NO; tw.delaysTouchesBegan = NO; tw.delaysTouchesEnded = NO; tw.delegate = tw;
            [box addGestureRecognizer:tw];
            {   // (the box is clear apart from the grip mark, and the render server hands a touch to the layer that has content there: over the app's
                // corner a drag went to the app -- it scrolled the app instead of resizing, iPad 2, 26 Sep; the whole box now takes its touches)
                SEL opaque = NSSelectorFromString(@"setHitTestsAsOpaque:");
                if ([box.layer respondsToSelector:opaque]) ((void (*)(id, SEL, BOOL))objc_msgSend)(box.layer, opaque, YES);
            }
            objc_setAssociatedObject(w, key, box, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        if (box.superview != root) [root addSubview:box];
        if (root.subviews.lastObject != box && root.subviews.lastObject != objc_getAssociatedObject(w, side == 0 ? kZetsuGripRKey : kZetsuGripLKey)) [root bringSubviewToFront:box];
        CGSize rs = root.bounds.size;
        CGRect bf = CGRectMake(side == 0 ? 0 : rs.width - 32.0, rs.height - 32.0, 32.0, 32.0);
        if (fabs(box.frame.origin.x - bf.origin.x) > 0.25 || fabs(box.frame.origin.y - bf.origin.y) > 0.25) box.frame = bf;
        UIView *g = box.subviews.firstObject;
        BOOL showGrip = DMShowResizeHandlesForStage(w);
        if (g && g.hidden == showGrip) g.hidden = !showGrip;
        UIColor *gc = DMResizeGripColorFor(DMZetsuWindowBundle(w), dark);
        if (![g.backgroundColor isEqual:gc]) g.backgroundColor = gc;
    }
    DMPinSyncBarButton(menu, DMPinStageKeyForBundle(DMZetsuWindowBundle(w)), NO, w == DMZetsuOrdered().lastObject);
}
static void DMZetsuInstallLights(UIWindow *w) {
    id ctl = DMZetsuController(w);
    UIView *menu = nil, *toolbar = nil;
    @try { menu = [ctl valueForKey:@"menu"]; toolbar = [ctl valueForKey:@"toolbar"]; } @catch (id e) {}
    if (![menu isKindOfClass:[UIView class]]) return;
    UIView *lights = objc_getAssociatedObject(w, kZetsuLightsKey);
    if (!lights) {
        lights = DMMakeStageLightsFor(w);
        if (!lights) return;
        objc_setAssociatedObject(w, kZetsuLightsKey, lights, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (lights.superview != menu) [menu addSubview:lights];
    DMTitleTapAttach(menu, kDMTitleZetsu);   // (its top bar's double tap ours: TitleBarTap.h)
    lights.frame = CGRectMake(4.0, round((menu.bounds.size.height - lights.bounds.size.height) / 2.0), lights.bounds.size.width, lights.bounds.size.height);
    [menu bringSubviewToFront:lights];
    if ([toolbar isKindOfClass:[UIView class]]) for (NSString *k in @[@"close_menu", @"mini_menu", @"killapp_menu"]) {
        UIView *b = nil; @try { b = [toolbar valueForKey:k]; } @catch (id e) {}
        if ([b isKindOfClass:[UIView class]] && !b.hidden) b.hidden = YES;
    }
    DMZetsuMacShape(w, menu, toolbar);
}
// Full screen -> window (the green button, iPad 2 landscape): Zetsu records the app's orientation from the full-screen app (landscape, 3/4) in the
// window's appOrientation and its controller's isOrientation; our scene settings then put the window's app scene at orientation 1
// (DMPortraitWindowSettings), the app turns, and Zetsu answered that turn ~0.9 s later by resetting the window to its own default size
// (460.8 x 758, off the bottom of the screen), which the watcher then took for a hand resize. A window opened fresh records 1 and never does this.
// So for the window's first 3 s (Zetsu fills these in a moment after the window appears) that record is set to the orientation the scene gets.
// Plain properties; nothing of Zetsu's is called. Off switch: /tmp/msb-zetsu-noorientadopt.
long DMWantedSceneOrientationForBundle(NSString *bundleID, long current);
static void DMZetsuSyncAppOrientation(UIWindow *w) {
    if (DMTestFlag("/tmp/msb-zetsu-noorientadopt")) return;
    id ctl = DMZetsuController(w);
    long ao = 0, co = 0;
    @try { ao = [[w valueForKey:@"appOrientation"] longValue]; co = [[ctl valueForKey:@"isOrientation"] longValue]; } @catch (id e) { return; }
    if (ao < 1 || ao > 4) return;   // (not recorded yet)
    long want = DMWantedSceneOrientationForBundle(DMZetsuWindowBundle(w), ao);   // (as its scene gets it: I-7)
    if (want < 1 || want > 4 || (want == ao && (co < 1 || co > 4 || want == co))) return;
    @try { [w setValue:@(want) forKey:@"appOrientation"]; if (co >= 1 && co <= 4) [ctl setValue:@(want) forKey:@"isOrientation"]; } @catch (id e) {}
    DMLog([NSString stringWithFormat:@"[zetsu] %@: Zetsu's record of the app's orientation %ld/%ld -> %ld (what its window scene gets), so Zetsu does not reset the window when the app turns", DMZetsuWindowBundle(w), ao, co, want]);
}
// A Zetsu window seen for the first time: it gets its size and place (Zetsu opens every window at the same small default), joins Fit to Window
// or is kept off the other windows, comes to the front, and the App Library goes away. Called at once from the window's own -didAddSubview:
// (the existing styling hook) and, as a fallback, from the 0.2 s watcher.
static BOOL DMPreSideTileFor(NSString *bundleID, CGRect *frame);   // (Fit's side question answered before the launch: its tile, below)
static void DMZetsuAdopt(UIWindow *w) {
    if (DMActiveEngine() != DMEngineZetsu || !w || [objc_getAssociatedObject(w, kZetsuAdoptedKey) boolValue]) return;
    NSString *bundleID = DMZetsuWindowBundle(w);
    if (!bundleID.length || !DMZetsuController(w)) return;
    objc_setAssociatedObject(w, kZetsuAdoptedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(w, kZetsuAdoptTimeKey, @(CACurrentMediaTime()), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    DMMSWNewStage(w, bundleID);   // (Mac Switcher: a window of another desktop -- the restore after a respring -- stays hidden from the start)
    [gZetsuOpening removeObjectForKey:bundleID];   // (its window is here: DMZetsuLaunch's one-at-a-time note goes)
    BOOL onTV = NO;
#if MSBD_EXT15
    // (the iPadOS 15 TV desktop: an app living on the TV gets no iPad window, as on Aerial -- one scene drawn on both displays: hidden at once, the TV
    //  window comes forward. It is placed all the same below, for the day the app comes back)
    if (DM_EXT15 && MSBExt15BundleOnTV(bundleID)) {
        onTV = YES; w.hidden = YES;
        objc_setAssociatedObject(w, kStageHiddenKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMLog([NSString stringWithFormat:@"[ext15] %@ lives on the TV: its new Zetsu window is hidden at once, the TV window comes forward", bundleID]);
        dispatch_async(dispatch_get_main_queue(), ^{ MSBExt15SurfaceOnTV(bundleID); DMApplyWindowLevel(); });
    }
#endif
    extern BOOL gRestoringWindowsFlag(void);
    CGRect askedFrame = CGRectNull;
    BOOL asked = DMZetsuTakeAskedFrame(bundleID, &askedFrame);   // (this app's window asked for at a frame: the green light's way back, a Window menu layout)
    // (else where its window last was, else where a new window opens: Window Size's size, DMNewWindowFrame -- the last place read now, before the
    //  move: the move records where it puts the window as the app's place, ZetsuReopen.h MSBDZetsuOpensAtOwnPlace)
    NSValue *lastPlace = gLastWindowFrames[bundleID];
    if (!lastPlace) DMBehindDockSet(bundleID, NO, @"its window opens with no place of its own kept (App Window Sizes)");   // (as MilkyWay4's DMEnlargeNewWindow, review R1: read before the move records the new place)
    CGRect tile = CGRectNull;   // (Fit's third window asked about before its launch: it opens in its tile, and the cascade applies the choice, 1.8.1 item 13)
    BOOL inTile = !asked && DMPreSideTileFor(bundleID, &tile);
    if (inTile) lastPlace = nil;
    CGRect target = asked ? askedFrame : (inTile ? tile : (lastPlace ? lastPlace.CGRectValue : DMOpeningWindowFrameFor(bundleID)));   // (the app's own size, or Fill: New Windows Open at Fill)
    DMLog([NSString stringWithFormat:@"[zetsu] new window for %@ at %@ -> %@%@%@", bundleID, NSStringFromCGRect(w.frame), NSStringFromCGRect(target), asked ? @" (asked for)" : (inTile ? @" (its tile: asked before its launch)" : @""), gRestoringWindowsFlag() ? @" (being restored)" : @""]);
    DMZetsuInstallLights(w);
    DMZetsuSyncAppOrientation(w);
    // (1.8.9.8: brought back by the restore after a respring -- at its saved place from its first frame and invisible until the restored windows are
    //  shown together, MSBDWindowCore.x DMRestoreVeil. Before, it stood at Zetsu's own small default size in the middle until the restore moved it
    //  0.9 s later, with an animation: iPadOS 18.5, 9 Dec)
    CGRect planned = CGRectNull;
    if (gRestoringWindowsFlag() && DMRestorePlannedFrame(bundleID, &planned)) {
        DMRestoreVeil(w, bundleID);
        DMZetsuMove(w, planned, NO, nil);
        DMLog([NSString stringWithFormat:@"[zetsu] %@: brought back by the restore -- at %@ from its first frame", bundleID, NSStringFromCGRect(planned)]);
    }
    if (!CGRectIsNull(target) && !gRestoringWindowsFlag()) DMZetsuMove(w, target, NO, nil);
    if (MSBDZetsuOpensAtOwnPlace(asked, lastPlace != nil) && !CGRectIsNull(target)) DMMarkOwnPlace(w, target);   // (where its window last was: DMCascadeStage keeps it there)
    // (opened where we asked -- green from full screen back to where the window was, or a Window menu layout -- it stays there, as a Mac's window
    //  leaving full screen: not moved off the other windows by the cascade below, as Aerial's window flying in from full screen keeps its frame.
    //  Before, the green light's way back on Zetsu came out moved down and right "so it does not sit over another window" -- A12Z 18.5, 1.6.0)
    if (asked && !CGRectIsNull(target) && !gRestoringWindowsFlag()) DMMarkStagePlaced(w, target);
    DMZetsuRaise(w);
    if (DMFrontApp() && !onTV) { gWindowsPinnedForward = YES; DMLog(@"[zetsu] a new window opened over a full-screen app: windows brought forward"); }
    DMApplyWindowLevel();
    DMDismissLibraryForWindow(bundleID);
    // Placed among the others (Fit to Window, or kept off them) 0.5 s later. A window still minimized then -- the Home press of a warm start
    // (opened full screen first, then into a window) can leave it so for a moment, and it is shown again at ~1.1 s -- is looked at again, up to
    // 2 s (iPad 2, 2026-09-26: Safari came up stacked on Notes with Fit to Window on, and only fell into place when a third app opened).
    __weak UIWindow *weakW = w;
    __block void (^place)(int) = nil;
    void (^placeImpl)(int) = ^(int tries) {
        UIWindow *s = weakW;
        if (!s || [objc_getAssociatedObject(s, kStageClosingKey) boolValue]) { place = nil; return; }
        if (DMStageMinimized(s)) {
            if (tries < 6) { void (^again)(int) = place; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ again(tries + 1); }); }
            else place = nil;
            return;
        }
        if (tries) DMLog([NSString stringWithFormat:@"[zetsu] %@: placed among the windows after it was shown again (%d later look%@)", DMZetsuWindowBundle(s), tries, tries == 1 ? @"" : @"s"]);
        DMCascadeStage(s); DMZetsuFixScale(s); DMSaveWindowState();
        place = nil;
    };
    place = placeImpl;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (place) place(0); });
}
// The App Switcher: Zetsu's windows float above it (level ~1002) and would hide it, so they fade out while it is showing and come back when it
// is gone (Aerial and MilkyWay take their windows out of the way the same way). Called when the switcher starts to appear, and every 0.2 s.
extern BOOL gZetsuHiddenForSwitcherFlag;
BOOL gZetsuHiddenForSwitcherFlag = NO;
static UIWindow *DMMilkyWayLayer(void);
void DMZetsuSwitcherCheck(BOOL appearing) {
    if (DMSMEngine() || DMSMDeskIsFaded()) {   // (Stage Manager: the App Switcher is drawn in the window its windows faded with -- given back at once)
        DMSMDeskSyncFade();
        if (DMSMEngine()) return;
    }
    // (with the Mac Switcher's gestures on, a gesture's start is no App Switcher: SpringBoard readies its switcher view at every bottom-edge gesture
    //  -- -viewWillAppear: --, yet iPadOS's switcher never comes up by a gesture then. The windows faded out for it at every side swipe and came back
    //  1 s later, after the Spaces slide had landed: the reveal waited 0.9 s for them -- Zetsu / MilkyWay4, M1 7 Oct. Nothing is done at that call
    //  then: the 0.2 s check (appearing NO) fades them while a switcher is really on screen -- Show App Switcher's once still fades them at once
    //  (DMMSWStockOnce), and so does a Guided Access session's (the gestures are SpringBoard's then). Only flags are read here, nothing of
    //  SpringBoard's: its start calls -viewWillAppear: inside the switcher controller's own +sharedInstance, and DMSwitcherVisible() asking for it
    //  again there was a re-entered dispatch_once -- SpringBoard crashed at its start, M1 7 Oct, msw83.)
    if (appearing && gMSWOn && !DMMSWStockOnce() && !MSBDGuidedAccessActive()) return;
    if (DMActiveEngine() == DMEngineMilkyWay) {   // MilkyWay (M1, Phase 2b): its window layer (level 1033) stayed over the App Switcher, hiding it
        static CFTimeInterval mwAppearedAt = 0;
        if (appearing) mwAppearedAt = CACurrentMediaTime();
        BOOL want = appearing || DMSwitcherVisible() || CACurrentMediaTime() - mwAppearedAt < 1.0;
        if (want == gMilkyWayHiddenForSwitcher) return;
        gMilkyWayHiddenForSwitcher = want;
        UIWindow *layer = DMMilkyWayLayer();
        DMLog([NSString stringWithFormat:@"[milkyway] App Switcher %@: windows %@", want ? @"showing" : @"gone", want ? @"fade out" : @"come back"]);
        CGFloat alpha = (want || gWindowsHiddenForLibrary) ? 0.0 : 1.0;
        [UIView animateWithDuration:want ? 0.12 : 0.22 delay:0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{ layer.alpha = alpha; } completion:nil];
        return;
    }
    if (DMActiveEngine() != DMEngineZetsu) return;
    static CFTimeInterval appearedAt = 0;
    if (appearing) appearedAt = CACurrentMediaTime();
    BOOL want = appearing || DMSwitcherVisible() || CACurrentMediaTime() - appearedAt < 1.0;
    if (want == gZetsuHiddenForSwitcherFlag) return;
    gZetsuHiddenForSwitcherFlag = want;
    NSArray<UIWindow *> *all = DMZetsuAllWindows();
    DMLog([NSString stringWithFormat:@"[zetsu] App Switcher %@: %lu windows %@", want ? @"showing" : @"gone", (unsigned long)all.count, want ? @"fade out" : @"come back"]);
    CGFloat alpha = (want || gWindowsHiddenForLibrary) ? 0.0 : 1.0;
    [UIView animateWithDuration:want ? 0.12 : 0.22 delay:0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{ for (UIWindow *w in all) w.alpha = alpha; } completion:nil];
}
// Locking the iPad makes Zetsu collapse every window into its title-bar pill (its own behaviour, like Aerial's minimize-all on lock, which we
// stop with a hook there; nothing of Zetsu's is hooked for this). After the unlock every window Zetsu collapsed (not one we minimized) is opened
// again the way a tap on its pill does, back to front, so the order is the same as before.
static CFTimeInterval gZetsuReopenedAt = -10;   // when DMZetsuAfterUnlock last reopened windows (their size changes then are Zetsu's, not the user's)
void DMZetsuAfterUnlock(void) {
    if (DMActiveEngine() != DMEngineZetsu) return;
    NSUInteger n = 0;
    NSUInteger marked = 0;
    for (UIWindow *w in DMZetsuOrdered()) {
        BOOL reduced = NO; @try { reduced = [[w valueForKey:@"_isReduction"] boolValue]; } @catch (id e) {}
        if (!reduced) continue;
        if ([objc_getAssociatedObject(w, kStageHiddenKey) boolValue] || [objc_getAssociatedObject(w, kMSWAwayKey) boolValue]) {   // (hidden: opened again when shown)
            objc_setAssociatedObject(w, kZetsuLockPillKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC); marked++;
            continue;
        }
        DMZetsuTap(w); n++;
    }
    if (marked) DMLog([NSString stringWithFormat:@"[zetsu] unlocked: %lu hidden window(s) (another desktop, or minimized) Zetsu collapsed on lock: opened again when shown", (unsigned long)marked]);
    if (n) { gZetsuReopenedAt = CACurrentMediaTime(); DMZetsuApplyLevels(); DMLog([NSString stringWithFormat:@"[zetsu] unlocked: %lu windows Zetsu had collapsed on lock opened again", (unsigned long)n]); }
    // Zetsu reopens them at its own default size (461 x 640 on the iPad 2), not where they were: once it has, every one goes back to its place
    // (its tile, or where it was put), without changing which one is in front.
    // (twice: Zetsu can change a reopened window's height again a moment later -- seen on the iPad 2: 608 -> 633.5 pt about 0.4 s after the reopen)
    if (n) for (NSNumber *delay in @[@0.6, @1.6]) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        extern BOOL gMoveKeepsOrderFlag(void);
        for (UIWindow *w in DMZetsuOrdered()) {
            NSValue *intent = objc_getAssociatedObject(w, kStageIntentKey);
            if (!intent || DMStageMinimized(w) || w.hidden) continue;
            CGRect want = intent.CGRectValue, f = w.frame;
            if (fabs(want.origin.x - f.origin.x) <= 1.0 && fabs(want.origin.y - f.origin.y) <= 1.0 && fabs(want.size.width - f.size.width) <= 1.0 && fabs(want.size.height - f.size.height) <= 1.0) continue;
            DMLog([NSString stringWithFormat:@"[zetsu] %@ back to %@ after the unlock (Zetsu reopened it at %@)", DMZetsuWindowBundle(w), NSStringFromCGRect(want), NSStringFromCGRect(f)]);
            extern void DMSetMoveKeepsOrder(BOOL keep);
            DMSetMoveKeepsOrder(YES); DMZetsuMove(w, want, YES, nil); DMSetMoveKeepsOrder(NO);
        }
    });
}
// Zetsu, the on-screen keyboard (the A1 report, M1 iOS 15): the keyboard of an app in a Zetsu window is drawn by a keyboard layer host
// (_UIKeyboardLayerHostView, a full-screen-sized view) that Zetsu puts INSIDE that app's ZetsuWindow -- and a ZetsuWindow clips to its own frame,
// so the keyboard showed only within the window's width, and after a turn it was cut away completely (a grey patch was left). Zetsu also keeps a
// full-screen window of its own for the keyboard (ZetsuKeyboard, level 1003, above every window, touches pass through it); the host is moved
// there, at that window's full size, so the keyboard spans the screen's bottom edge and covers the windows like on Aerial 3.0 (the rule: no
// keyboard avoidance). Nothing of Zetsu's is called; only the existing view is moved. Kill switch: /tmp/msb-zkb-off.
static void DMApplyGroupSlots(UIView *fresh);
static unsigned gDMDockGen = 0;   // (bumped when the Dock itself changes: its own apps, its size or gap -- DMWatchDockChanges)
static unsigned gDMDockPlaceGen = 0;   // (bumped when Settings > Dock > Position changes: a side Dock's strip is measured afresh there, DMDockSideStripNow)
static void DMZetsuKeyboardOut(NSString *why) {
    if (DMActiveEngine() != DMEngineZetsu || DMTestFlag("/tmp/msb-zkb-off")) return;
    UIWindow *target = nil;
    NSMutableArray<UIView *> *hosts = [NSMutableArray array];
    NSArray<UIWindow *> *allW = DMAllWindows();
    for (UIWindow *w in allW) if ([NSStringFromClass([w class]) isEqualToString:@"ZetsuKeyboard"]) { target = w; break; }
    if (!target || target.hidden) return;   // (the target first: without it nothing below is used, so the windows' views are not walked)
    for (UIWindow *w in allW) {
        NSString *c = NSStringFromClass([w class]);
        if (![c isEqualToString:@"ZetsuWindow"]) continue;
        NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
        while (stack.count) {
            UIView *v = stack.lastObject; [stack removeLastObject];
            if ([NSStringFromClass([v class]) isEqualToString:@"_UIKeyboardLayerHostView"]) { [hosts addObject:v]; continue; }
            [stack addObjectsFromArray:v.subviews];
        }
    }
    if (!target || target.hidden) return;
    for (UIView *h in hosts) {   // (a borrowed system view: if UIKit refuses the move, it goes back where it was and SpringBoard carries on)
        UIView *oldSuper = h.superview; NSUInteger oldIndex = oldSuper ? [oldSuper.subviews indexOfObject:h] : 0;
        CGRect oldFrame = h.frame; UIViewAutoresizing oldMask = h.autoresizingMask;
        @try {
            [target addSubview:h];
            h.frame = target.bounds;
            h.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
            static int nAtOnce = 0;
            if (![why isEqualToString:@"at once"] || nAtOnce++ < 20) DMLog([NSString stringWithFormat:@"[zetsu] keyboard host moved out of the window into Zetsu's full-screen keyboard window (%@), frame %@", why, NSStringFromCGRect(h.frame)]);
        } @catch (NSException *e) {
            DMLog([NSString stringWithFormat:@"[zetsu] UIKit refused to move the keyboard host (%@: %@): put back", e.name, e.reason]);
            @try {
                if (oldSuper && h.superview != oldSuper) { if (oldIndex < oldSuper.subviews.count) [oldSuper insertSubview:h atIndex:oldIndex]; else [oldSuper addSubview:h]; }
                h.frame = oldFrame; h.autoresizingMask = oldMask;
            } @catch (NSException *e2) { DMLog(@"[zetsu] could not put the keyboard host back either"); }
        }
    }
    // Keyboard Phase (iPad 2, iOS 16): Zetsu makes a NEW keyboard host for the app every time the window is laid out again (every turn, ~5-10 per
    // turn), and each one was moved out here and kept: 29 hosts of Safari's piled up in ZetsuKeyboard after four turns, all "paired". Only the newest
    // host of each app is kept; the older ones (Zetsu no longer uses them) are taken away.
    {
        NSMutableDictionary<NSString *, UIView *> *newest = [NSMutableDictionary dictionary];
        NSMutableArray<UIView *> *stale = [NSMutableArray array];
        for (UIView *h in target.subviews) {
            if (![NSStringFromClass([h class]) isEqualToString:@"_UIKeyboardLayerHostView"]) continue;
            id owner = DMKeyboardHostOwningScene(h);
            NSString *key = owner ? [NSString stringWithFormat:@"%p", owner] : @"?";
            if (newest[key]) [stale addObject:newest[key]];
            newest[key] = h;   // (subviews are in the order they were added: the last one is the newest)
        }
        for (UIView *h in stale) { @try { [h removeFromSuperview]; } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[zetsu] an old keyboard host could not be taken away (%@)", e.reason]); } }
        if (stale.count) { static int nStale = 0; if (nStale++ < 20) DMLog([NSString stringWithFormat:@"[zetsu] %lu old keyboard host(s) of the same app taken away (%@)", (unsigned long)stale.count, why]); }
    }
    // Upside down (2): Zetsu's keyboard window does not turn to 2 (it stays at 1 -- measured), so the picture is turned by half a turn inside it.
    long want = ((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"activeInterfaceOrientation"));
    SEL haveSel = NSSelectorFromString(@"_windowInterfaceOrientation");
    long have = [target respondsToSelector:haveSel] ? ((long (*)(id, SEL))objc_msgSend)(target, haveSel) : want;
    CGAffineTransform t = (want == 2 && have == 1) ? CGAffineTransformMakeRotation(M_PI) : CGAffineTransformIdentity;
    // Keyboard Phase: with a hardware keyboard only the app's input bar is in the picture (laid out for a portrait screen, bar at the bottom). In
    // landscape it showed SIDEWAYS at the screen's side edge, and in portrait it sat on the Dock's corner. Like on Aerial (DMFixKeyboardOrientation):
    // the bar is turned upright and, in landscape, shown as a small pill in the middle of the Dock; its bottom edge sits just above the Dock (or 6 pt
    // off the bottom edge when no Dock is showing). Only in this bar-only state -- the on-screen keyboard (no hardware keyboard) is left as it was.
    // (and the ON-SCREEN keyboard in landscape, found on the way: Zetsu's keyboard window is never turned on iOS 16 and the keyboard picture is laid
    // out for a portrait screen, so in landscape the keyboard stood SIDEWAYS in a strip at the side edge -- with or without a hardware keyboard ever
    // attached. It is turned upright and stretched to the screen's width, bottom edge on the screen's bottom edge, like DMFixKeyboardOrientation
    // does for Aerial.)
    {
        CGSize native = target.bounds.size;   // (portrait: the window is never turned)
        CGSize screen = [UIScreen mainScreen].bounds.size;
        long o = DMRealInterfaceOrientation();
        BOOL landscape = (o == 3 || o == 4) && screen.width > screen.height;
        BOOL bar = gKbBarOnly && !DMTestFlag("/tmp/msb-zbar-off");
        BOOL turnKeyboard = !gKbBarOnly && landscape && native.height > native.width && !DMTestFlag("/tmp/msb-zkbturn-off");
        if (have == 1 && (bar || turnKeyboard)) {
            CGFloat aboveDock = 0.0;
            if (bar && DMDockOnScreen()) { CGRect usable = DMUsableArea(); if (!CGRectIsEmpty(usable)) aboveDock = MAX(0.0, screen.height - (CGRectGetMaxY(usable) + 2.0) + 4.0); }
            const CGFloat barMiddle = 314.25, barBottom = 1019.0;   // (measured on Aerial: the same keyboard scene, 768 x 1024)
            CGFloat sx, sy; CGPoint pictureAnchor, screenAnchor;
            if (turnKeyboard) { sx = screen.width / native.width; sy = 1.0; pictureAnchor = CGPointMake(native.width / 2.0, native.height); screenAnchor = CGPointMake(screen.width / 2.0, screen.height); }
            else if (landscape) { sx = sy = 0.62; pictureAnchor = CGPointMake(barMiddle, barBottom); screenAnchor = CGPointMake(DMDockCenterX(), screen.height - MAX(aboveDock, 6.0)); }
            else { sx = sy = 1.0; pictureAnchor = CGPointMake(native.width / 2.0, barBottom); screenAnchor = CGPointMake(screen.width / 2.0, screen.height - (native.height - barBottom) - aboveDock); }
            CGPoint n0 = DMScreenToNative(screenAnchor, o, native);
            CGPoint nx = DMScreenToNative(CGPointMake(screenAnchor.x + 1.0, screenAnchor.y), o, native), ny = DMScreenToNative(CGPointMake(screenAnchor.x, screenAnchor.y + 1.0), o, native);
            CGFloat a = (nx.x - n0.x) * sx, b = (nx.y - n0.y) * sx, c = (ny.x - n0.x) * sy, d = (ny.y - n0.y) * sy;   // picture axes -> native
            CGPoint centre = CGPointMake(native.width / 2.0, native.height / 2.0);
            CGFloat px = pictureAnchor.x - centre.x, py = pictureAnchor.y - centre.y;
            t = CGAffineTransformMake(a, b, c, d, n0.x - centre.x - (a * px + c * py), n0.y - centre.y - (b * px + d * py));
        }
    }
    // iPadOS 15 (M1, 9 Oct; 1.4.1): there Zetsu's keyboard window DOES turn with the interface (keyboard window 3 / 4, landscape bounds), while the
    // keyboard's picture is still the remote keyboard scene's portrait canvas (834 x 1194), drawn for the app's orientation. Left as it was in the
    // landscape window, the on-screen keyboard stood SIDEWAYS -- at the screen's left edge in side 3, left of the middle in side 4 --, before and
    // after a half turn. As Aerial's keyboard host there (DMFixKeyboardHostIOS15, ad7c309) and as MilkyWay4 turns its own keyboard window (-90 in
    // both sides, measured): the host gets the portrait canvas's bounds, centred, turned a quarter the same way for both landscape sides.
    // Debug /tmp/msb-zkb15-off = before.
    BOOL portraitCanvas = NO;
    if ((have == 3 || have == 4) && target.bounds.size.width > target.bounds.size.height && !DMTestFlag("/tmp/msb-zkb15-off")) {
        portraitCanvas = YES;
        t = CGAffineTransformMakeRotation(-M_PI_2);
    }
    for (UIView *h in target.subviews) {
        if (![NSStringFromClass([h class]) isEqualToString:@"_UIKeyboardLayerHostView"]) continue;
        // (the turn by its own app's side against the window's: an app on the other landscape side -- it keeps its own at a half turn, I-7 -- has its
        //  picture drawn the other way round; DMKeyboardQuarterTurn, 1.4.1 logic test M-2)
        CGAffineTransform th = portraitCanvas ? CGAffineTransformMakeRotation(DMKeyboardQuarterTurn(DMSceneSide(DMKeyboardHostOwningScene(h)), want)) : t;
        if (!CGAffineTransformEqualToTransform(h.transform, th)) { h.transform = th; DMLog([NSString stringWithFormat:@"[zetsu] keyboard picture %@ (screen %ld, keyboard window %ld, its app %ld)", CGAffineTransformIsIdentity(th) ? @"upright" : [NSString stringWithFormat:@"placed (turned / lifted / scaled: %@)", NSStringFromCGAffineTransform(th)], want, have, DMSceneSide(DMKeyboardHostOwningScene(h))]); }
        CGRect b = target.bounds;
        if (portraitCanvas) b = CGRectMake(0, 0, MIN(b.size.width, b.size.height), MAX(b.size.width, b.size.height));   // (turned about the window's middle)
        CGPoint mid = CGPointMake(CGRectGetMidX(target.bounds), CGRectGetMidY(target.bounds));
        if (!CGRectEqualToRect(h.bounds, b) || !CGPointEqualToPoint(h.center, mid)) { h.bounds = b; h.center = mid; }   // (after a turn)
    }
}
// Every 0.2 s (with the other watchers): new windows adopted, lights kept in place, the content scale kept right, the levels kept in order.
static CFTimeInterval gZetsuOrientationChangedAt = -10;   // when the interface orientation last changed (DMWatchZetsu)
// Zetsu's windows turn with the DEVICE (UIKit autorotation of each ZetsuWindow), not with the screen. When the two differ -- a landscape-only
// game full screen with the iPad upright (iPad 2, Jetpack Joyride) -- the windows were drawn upright over a sideways screen, their title bars
// and our status bar pointing different ways. Like Aerial 5.0 on iOS 15 (DMAerial5SyncLayerOrientation): a window whose own orientation is not the
// screen's is turned to the screen's with UIKit's window rotation call. Nothing of Zetsu's is called. Off switch: /tmp/msb-nozetsuorient.
static void DMZetsuSyncOrientation(NSArray<UIWindow *> *all) {
    if (!all.count || DMTestFlag("/tmp/msb-nozetsuorient")) return;
    id app = [UIApplication sharedApplication];
    SEL activeSel = NSSelectorFromString(@"activeInterfaceOrientation"), haveSel = NSSelectorFromString(@"_windowInterfaceOrientation");
    SEL rot4 = NSSelectorFromString(@"_setRotatableViewOrientation:updateStatusBar:duration:force:");
    SEL rot3 = NSSelectorFromString(@"_setRotatableViewOrientation:duration:force:"), busySel = NSSelectorFromString(@"isRotating");
    if (![app respondsToSelector:activeSel]) return;
    long want = ((long (*)(id, SEL))objc_msgSend)(app, activeSel);
    if (want < 1 || want > 4) return;
    for (UIWindow *w in all) {
        if (w.hidden || ![w respondsToSelector:haveSel]) continue;
        long have = ((long (*)(id, SEL))objc_msgSend)(w, haveSel);
        if (have == want || have < 1 || have > 4) continue;
        if ([w respondsToSelector:busySel] && ((BOOL (*)(id, SEL))objc_msgSend)(w, busySel)) continue;   // (UIKit is turning it right now)
        if ([w respondsToSelector:rot4]) ((void (*)(id, SEL, long, BOOL, double, BOOL))objc_msgSend)(w, rot4, want, NO, 0.0, YES);
        else if ([w respondsToSelector:rot3]) ((void (*)(id, SEL, long, double, BOOL))objc_msgSend)(w, rot3, want, 0.0, YES);
        else continue;
        gZetsuOrientationChangedAt = CACurrentMediaTime();   // (Zetsu re-places a turned window: not a hand move, the tiles stay)
        DMLog([NSString stringWithFormat:@"[zetsu] %@: window turned from orientation %ld (the device's) to the screen's %ld (frame now %@)",
               DMZetsuWindowBundle(w), have, want, NSStringFromCGRect(w.frame)]);
    }
}
static void DMMilkyWayCloseDeadWindows(void);   // (defined after DMResetSceneFrame)
static void DMWatchZetsu(void) {
    if (DMActiveEngine() == DMEngineMilkyWay) { DMZetsuSwitcherCheck(NO); DMMilkyWayCloseDeadWindows(); return; }   // (MilkyWay's App Switcher fade, same check; its windows of apps that are gone)
    if (DMActiveEngine() != DMEngineZetsu) return;
    {   // (when the interface orientation last changed: see the hand-move check below)
        static long lastO = 0; long o = DMRealInterfaceOrientation();
        if (o != lastO) { if (lastO) gZetsuOrientationChangedAt = CACurrentMediaTime(); lastO = o; }
    }
    // Idle trim (2026-09-25, like Aerial 5.0's): with no Zetsu window (DMWindowWorkNeeded: none for 3 s, so the passes that see the last window go
    // -- its saved state, its switcher fade, its flexed frames -- have run) nothing below has anything to do, and it was ~0.5-0.6 ms per pass on the
    // iPad 2 (the switcher check and the keyboard walk over every window). A new window is seen on the very next pass, as before (the answer is
    // at most 50 ms old). The switcher's own appear call (DMZetsuSwitcherCheck(YES)) is not affected. /tmp/msb-nowindowgate: every pass as before.
    BOOL windowWork = YES;
    DM_PERF("zw-gate", windowWork = DMWindowWorkNeeded());
    if (!windowWork) return;
    DM_PERF("zw-switcher", DMZetsuSwitcherCheck(NO));
    DM_PERF("zw-kbout", DMZetsuKeyboardOut(@"tick"));
    NSArray<UIWindow *> *all = DMZetsuAllWindows();
    DMZetsuSyncOrientation(all);
    for (NSString *fb in [gZetsuFlexFrames allKeys]) {   // a window closed some other way (Zetsu's own close, the app quit): its app is no longer flexed
        UIWindow *fw = DMZetsuWindowFor(fb);
        if (!fw || [objc_getAssociatedObject(fw, kStageClosingKey) boolValue]) { [gZetsuFlexFrames removeObjectForKey:fb]; DMLog([NSString stringWithFormat:@"[zflex] %@: window gone, full-screen frames again", fb]); }
    }
    static NSUInteger lastCount = 0;
    for (UIWindow *w in all) {
        if (![objc_getAssociatedObject(w, kZetsuAdoptedKey) boolValue]) DMZetsuAdopt(w);
        // A window Zetsu keeps hidden because its app never comes up in it: Zetsu starts the app in the BACKGROUND, and Reminders (a two-scene app on
        // the iPad 2) was killed by iOS's 10 s background-launch watchdog again and again, its window never shown -- once, with that app dying under a
        // hidden window, Zetsu itself crashed SpringBoard (-[FBSceneMonitor dealloc] assert) -- and when the window was shown by hand it stayed blank.
        // So a window still hidden 6 s after it opened is closed with Zetsu's own close (the app is not killed) and the app opens full screen instead.
        // Only a window that never showed its app: one that was on screen once did, and one we keep hidden on purpose -- on another desktop (Mac
        // Switcher, kMSWAwayKey) -- is not stuck. The 6 s count from when the window is expected on screen: it opened, or its desktop came back.
        // (Desktops on Zetsu, iPad 2, 7 Oct: every window of the desktop left was closed this way and its app opened full screen.)
        NSNumber *adoptedAt = objc_getAssociatedObject(w, kZetsuAdoptTimeKey);
        if (adoptedAt && CACurrentMediaTime() - adoptedAt.doubleValue < 3.0) DMZetsuSyncAppOrientation(w);
        BOOL zAway = [objc_getAssociatedObject(w, kMSWAwayKey) boolValue];
        if (!w.hidden && w.alpha > 0.05 && !zAway) objc_setAssociatedObject(w, kZetsuShownKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        NSNumber *expectedAt = objc_getAssociatedObject(w, kZetsuExpectedAtKey);
        if (zAway) { if (!expectedAt || expectedAt.doubleValue >= 0) objc_setAssociatedObject(w, kZetsuExpectedAtKey, @(-1), OBJC_ASSOCIATION_RETAIN_NONATOMIC); expectedAt = nil; }
        else if (!expectedAt || expectedAt.doubleValue < 0) {
            expectedAt = (!expectedAt && adoptedAt) ? adoptedAt : @(CACurrentMediaTime());
            objc_setAssociatedObject(w, kZetsuExpectedAtKey, expectedAt, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        if (w.hidden && adoptedAt && expectedAt && ![objc_getAssociatedObject(w, kZetsuShownKey) boolValue] && !objc_getAssociatedObject(w, kZetsuSurfacedKey)
            && CACurrentMediaTime() - expectedAt.doubleValue > 6.0
            && ![objc_getAssociatedObject(w, kStageHiddenKey) boolValue] && ![objc_getAssociatedObject(w, kStageClosingKey) boolValue] && !gWindowsHiddenForLibrary && !gZetsuHiddenForSwitcherFlag) {
            BOOL reduced = NO; @try { reduced = [[w valueForKey:@"_isReduction"] boolValue]; } @catch (id e) {}
            NSString *stuck = DMZetsuWindowBundle(w);
            if (!reduced && stuck.length) {
                objc_setAssociatedObject(w, kZetsuSurfacedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                DMLog([NSString stringWithFormat:@"[zetsu] %@: its window never showed its app (6 s): closed, the app opens full screen instead", stuck]);
                DMFitGroupForget(stuck);
                DMZetsuClose(w);
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMOpenFullScreen(stuck); });
                continue;
            }
        }
        UIView *lights = objc_getAssociatedObject(w, kZetsuLightsKey);
        BOOL collapsed = DMStageMinimized(w);
        if (lights && lights.hidden != collapsed) lights.hidden = collapsed;   // Zetsu's own pill: its label, not our lights
        if (w.hidden || collapsed || [objc_getAssociatedObject(w, kStageClosingKey) boolValue]) continue;
        DMZetsuInstallLights(w);
        DMZetsuFixScale(w);
        // Moved or resized by hand (Zetsu's own title-bar drag / bottom-bar resize, which nothing of ours sees): once it has settled away from
        // where we last put it, that is its new place, and it is no longer one of Fit to Window's tiles (the same as a hand drag of an Aerial window).
        NSValue *intent = objc_getAssociatedObject(w, kStageIntentKey);
        CGRect f = w.frame;
        f.origin.y -= DMAutoHideShiftOf(w);   // (the auto-hiding status bar's move down is not the user's)
        // (not after a turn of the screen: Zetsu then puts every window back to its own default size in the middle -- seen on the iPad 2 turning
        // back to portrait -- and that is not the user's doing: the windows stay tiled and are arranged for the new shape)
        NSValue *intentSize = objc_getAssociatedObject(w, kStageIntentSizeKey);
        BOOL turned = intentSize && !CGSizeEqualToSize(intentSize.CGSizeValue, [UIScreen mainScreen].bounds.size);
        // iPad 2 fix (2026-09-24): a flip to the OTHER landscape (3 <-> 4) or portrait <-> upside down keeps the screen size, so the test above missed it;
        // Zetsu still put every window back to its default size (460.8 pt wide, stacked), which was read as the user's hand move: the windows were dropped
        // from their tiles and stayed stacked. Any change of the interface orientation in the last 2.5 s is a turn too.
        if (!turned && CACurrentMediaTime() - gZetsuOrientationChangedAt < 2.5) turned = YES;
        // Requirement (2026-09-25): after an unlock Fit's tiles were gone -- Zetsu reopens the windows it collapsed on lock at other sizes, and this watcher
        // took that for a hand resize (untiled) before DMZetsuAfterUnlock put them back. The reopen's first 2.5 s are Zetsu's, not the user's.
        if (!turned && CACurrentMediaTime() - gZetsuReopenedAt < 2.5) turned = YES;
        if (intent && !turned && !w.layer.animationKeys.count && CGRectGetWidth(f) >= 150.0 && CGRectGetHeight(f) >= 150.0) {
            CGRect was = intent.CGRectValue;
            if (fabs(was.origin.x - f.origin.x) > 2.0 || fabs(was.origin.y - f.origin.y) > 2.0 || fabs(was.size.width - f.size.width) > 2.0 || fabs(was.size.height - f.size.height) > 2.0) {
                static NSMutableDictionary<NSString *, NSValue *> *seen; if (!seen) seen = [NSMutableDictionary dictionary];
                NSString *b = DMZetsuWindowBundle(w);
                NSValue *now = [NSValue valueWithCGRect:f];
                if (b.length && [seen[b] isEqualToValue:now]) {   // the same frame on two ticks in a row: the drag is over
                    [seen removeObjectForKey:b];
                    DMLog([NSString stringWithFormat:@"[zetsu] %@ moved by hand %@ -> %@: remembered, no longer tiled", b, NSStringFromCGRect(was), NSStringFromCGRect(f)]);
                    DMRememberStageFrame(w);
                    DMFitGroupForget(b);
                    DMKeepCoveredByHand(w);   // (a window Keep Covered Windows in Front kept above another: an ordinary one again, review 1.8.4.1 M1)
                    DMSaveWindowState();
                } else if (b.length) seen[b] = now;
            }
        }
    }
    DMZetsuApplyLevels();
    if (all.count != lastCount) { lastCount = all.count; DMSaveWindowState(); }
}
static UIView *DMA5ComingBackTop(void);   // (the front one of the windows the lock hid, on their way back after the unlock: Aerial 5, below)
static SBApplication *DMActiveApp(void) {
#if MSBD_EXT15
    if (DM_EXT15) { id tv = MSBExt15MenuApp(); if (tv) return [tv isKindOfClass:[NSNull class]] ? nil : tv; }   // (while a click on the TV's menu bar builds a menu: the TV's active app; NSNull = none, "Finder")
#endif
    if (DMSMEngine()) {   // (Stage Manager as the engine: the front window of the stage on screen -- the newest interaction)
        NSString *b = DMSMFrontWindowBundle();
        SBApplication *app = b.length ? DMAppForBundle(b) : nil;
        return app ?: DMFrontApp();
    }
    NSArray<UIWindow *> *zetsu = DMActiveEngine() == DMEngineZetsu ? @[] : DMZetsuWindows();   // (Zetsu as the engine: handled with Aerial's rules below)
    if (zetsu.count) {
        NSString *bid = DMZetsuWindowBundle(zetsu.lastObject);   // last in z-order = frontmost; good enough for a first pass (Zetsu split view, two apps at once, is not distinguished yet)
        SBApplication *zapp = bid.length ? DMAppForBundle(bid) : nil;
        if (zapp) return zapp;
    }
    if (DMActiveEngine() == DMEngineAerial || DMActiveEngine() == DMEngineZetsu) {
        UIView *stage = DMWindowsOwnStatusBar() ? DMKeepCoveredActive(DMTopStage()) : nil;   // (the top window; with Keep Covered Windows in Front, the one that came forward under the windows it kept above it)
        stage = DMWindowPinActiveStage(stage);
        SBApplication *staged = stage ? DMAppForBundle(DMStageBundle(stage)) : nil;
        if (staged) return staged;
        SBApplication *front = DMFrontApp();
        if (front) { if ([[front bundleIdentifier] isEqualToString:gPendingFrontBundle]) gPendingFrontBundle = nil; return front; }
        {   // (the windows the lock hid, on their way back after the unlock -- Aerial 5 brings them ~1.7 s after a wake: the one that comes back in
            //  front is the active app already, so the menu bar names it as soon as it is unlocked, not Finder first; 1.7.1 item 11)
            UIView *back = DMA5ComingBackTop();
            SBApplication *backApp = back ? DMAppForBundle(DMStageBundle(back)) : nil;
            if (backApp) return backApp;
        }
        if (gPendingFrontBundle.length && CACurrentMediaTime() < gPendingFrontUntil) return DMAppForBundle(gPendingFrontBundle);
        return nil;
    }
    UIView *top = DMWindowsOwnStatusBar() ? DMKeepCoveredActive(DMTopWindow()) : nil;   // (as above, MilkyWay4)
    top = DMWindowPinActiveStage(top);
    if (top) {
        SBApplication *windowed = DMAppForBundle([(AXWindowView *)top bundleIdentifier]);
        if (windowed) return windowed;
    }
    SBApplication *front = DMFrontApp();
    // (no engine of ours or another -- Enable Windowing off -- with iPadOS's own Stage Manager on: SpringBoard's front app is the stage's FIRST app,
    //  not its window in front (1.4.3's finding for the Apple menu's Force Quit). iPadOS 18.5: Settings on top of Clock in one stage, the bar said
    //  Clock. The window in front of the stage the iPad shows -- the newest interaction, as our engine's rule -- when SpringBoard's front app is in
    //  that stage (the TV's app in front: as before); iPadOS 15 has no Stage Manager)
    if (front && DMActiveEngine() == DMEngineNone && gSMCheckOK && DMSMStageManagerOnNow()) {
        id stage = DMSMShownMainStage();
        BOOL has = NO;
        for (id it in DMSMStageItemsMap(stage)) if ([DMSMItemBundle(it) isEqualToString:[front bundleIdentifier]]) { has = YES; break; }
        NSString *nb = has ? DMSMKeyBundle(DMSMNewestKeyIn(stage)) : nil;
        SBApplication *newest = nb.length ? DMAppForBundle(nb) : nil;
        if (newest) return newest;
    }
    return front;
}
// 291c (KT's 1.9.0 blocker ADD 1: a web app opened from Settings' Open row showed "Settings" in the bar for 1.6 s on a cold start, Zetsu, iPadOS 18.5):
// an app asked to open as a NEW window is the bar's app from the request on, until its window is up, something else comes forward, or the hold
// is over (common/LaunchName.h, the rule; tools/test-launchname.sh). Noted by every new window's launch (MSBDAppMenusHost.x DMWindowedLaunch /
// DMLaunchIntoTile), never by the window restore after a respring, never on the Stage Manager engine (SpringBoard's own launch names its window).
// (DMActiveApp itself, above, is as before: other tests build it as written.)
static NSString *gLaunchNameBundle = nil, *gLaunchNameBar = nil;
static CFTimeInterval gLaunchNameUntil = 0, gLaunchNameWindowSince = 0;   // (when its window was first seen: 0 none yet)
__attribute__((visibility("hidden"))) void MSBDLaunchNameNoteWindowLaunch(NSString *bundleID) {
    extern BOOL gRestoringWindowsFlag(void);
    NSString *bar = [DMActiveApp() bundleIdentifier];
    if (!MSBDLaunchNameShouldNote(bundleID, bar, gRestoringWindowsFlag()) || DMSMEngine()) return;
    gLaunchNameBundle = [bundleID copy]; gLaunchNameBar = [bar copy]; gLaunchNameUntil = CACurrentMediaTime() + kMSBDLaunchNameHold; gLaunchNameWindowSince = 0;
    DMLog([NSString stringWithFormat:@"[identity] %@ asked to open as a window: the bar names it from now (it named %@)", bundleID, bar ?: @"no app"]);
}
// The app every other part names (the menu bar and its menus, the tick, Force Quit's rows elsewhere: MSBDLeg_DMActiveApp below), 291c: DMActiveApp's
// answer, but (P24) on the Stage Manager engine no app at the iPad's Home Screen when no window is in front there -- not SpringBoard's front
// app, which named the stage's first app (Settings) over an empty desktop after a respring -- and (ADD 1) an app asked to open as a new window
// from its request on.
static SBApplication *DMActiveAppForParts(void) {
    if (DMSMEngine()) {
        extern BOOL DMSMIPadAtHome(void);
        if (!DMSMFrontWindowBundle().length && DMSMIPadAtHome()) return nil;
        return DMActiveApp();
    }
    SBApplication *base = DMActiveApp();
    if (!gLaunchNameBundle) return base;
    const char *why = NULL;
    CFTimeInterval now = CACurrentMediaTime();
    if (gLaunchNameWindowSince <= 0 && DMHasWindowFor(gLaunchNameBundle)) gLaunchNameWindowSince = now;   // (its window appeared: it has a moment to come in front)
    if (MSBDLaunchNameStep(gLaunchNameBundle, gLaunchNameBar, gLaunchNameUntil, now, [base bundleIdentifier], gLaunchNameWindowSince, &why) == MSBDLaunchNameKeep) {
        SBApplication *launching = DMAppForBundle(gLaunchNameBundle);
        if (launching) return launching;
        why = "not an app SpringBoard knows";
    }
    DMLog([NSString stringWithFormat:@"[identity] %@ no longer named for its launch: %s (%.2f s after the request)", gLaunchNameBundle, why ?: "?", now - (gLaunchNameUntil - kMSBDLaunchNameHold)]);
    gLaunchNameBundle = nil; gLaunchNameBar = nil;
    return base;
}
// The app "Force Quit <app>" means (the Apple menu, Spotlight's Force Quit row): the one the menu bar names (DMActiveApp: on the Stage Manager
// engine the front window's, on Aerial / Zetsu / MilkyWay4 the top window's while the windows own the bar, else the full-screen app), never
// another window's. (1.4.3: on the iPad 2's Stage Manager the Apple menu offered "Force Quit Settings" while Clock's window was in front and the
// menu bar said Clock -- -_accessibilityFrontMostApplication names the stage's first app.) A Finder window in front: none (Finder is not an app).
static SBApplication *DMForceQuitTargetApp(void) {
    if (DMNativeActiveApp()) return nil;
    return DMActiveApp();
}

// ---- after an unlock: wake every window's app (MilkyWay content fit) ----
static const void *kFitSizeKey = &kFitSizeKey;      // the content size the app was last laid out for
static const void *kFitPendingKey = &kFitPendingKey;
static void DMFitWindowContent(UIView *window, BOOL swapForLandscape);
static void DMSettleWindowContent(UIView *window);
static void DMShowMilkyWayVeil(UIView *window);
// Called from the window's layout: when the content area is a new size, make the app re-lay out for it (after a short pause, so a
// drag or an animation sends a handful of updates rather than one per frame).
static void DMFitIfNeeded(UIView *window) {
    if (!gFlexResize || [objc_getAssociatedObject(window, kStageClosingKey) boolValue]) return;   // (a window on its way out: no size commits)
    UIView *main = nil; @try { main = [window valueForKey:@"mainView"]; } @catch (id e) {}
    if (![main isKindOfClass:[UIView class]]) return;
    // LIVE-CONFIRMED BUG (2026-09-23, seen on Settings under MilkyWay: over 1000 repeated [fit] sends across more than two
    // minutes, never settling): this used to estimate the content size as "the window's own bounds minus a hardcoded 24 pt
    // bar", while DMFitWindowContent (below) records and re-checks against mainView's ACTUAL bounds — DMKeepFit sets
    // mainView's height from the title bar's REAL measured height, which is not always exactly 24.0, so the two numbers
    // differed by a small, non-converging amount and the "did it change" check below never matched, re-triggering a scene
    // resize forever. Comparing the exact same value (mainView's own bounds) that gets stored as kFitSizeKey fixes it.
    // SECOND LIVE-CONFIRMED BUG, same session (seen with two windows tiled, e.g. Safari): even after the fix above, mainView's
    // own measured height itself was seen oscillating by a fraction of a point between successive layout passes (714.825 vs
    // exactly 715 — DMKeepFit's title bar height fallback flips depending on exactly when it is read relative to MilkyWay's own
    // layout), which an EXACT CGSizeEqualToSize comparison can never absorb: any repeatable sub-point jitter, from whatever
    // deeper cause, re-triggers this forever. A difference under a whole point is taken as no change (the size is stored as it
    // is, in DMFitWindowContent below), which makes the gate robust to that jitter without weakening it against any real resize,
    // which is always many points, never a fraction of one. (Rounding each side to whole points first, as before, did not: two
    // heights either side of a half point round apart -- 715.27 and 715.5 in a Fill window whose bottom is the Dock's fractional
    // top, MilkyWay's own layout and ours each writing one -- and Settings was sent its size 8 times a second, M1 29 Oct.)
    CGSize contentSize = main.bounds.size;
    if (contentSize.width < 80.0 || contentSize.height < 80.0) return;
    NSValue *last = objc_getAssociatedObject(window, kFitSizeKey);
    if (last && fabs(last.CGSizeValue.width - contentSize.width) < 1.0 && fabs(last.CGSizeValue.height - contentSize.height) < 1.0) return;
    static int checks = 0;
    if (checks++ < 40 && DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[fitcheck] content %@ last %@ pending %d", NSStringFromCGSize(main.bounds.size), last ? NSStringFromCGSize(last.CGSizeValue) : @"-", [objc_getAssociatedObject(window, kFitPendingKey) boolValue]]);
    if ([objc_getAssociatedObject(window, kFitPendingKey) boolValue]) return;
    objc_setAssociatedObject(window, kFitPendingKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.10 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        objc_setAssociatedObject(window, kFitPendingKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (!window.superview || [objc_getAssociatedObject(window, kStageClosingKey) boolValue]) return;   // (closed meanwhile: the app has the full screen back)
        DMFitWindowContent(window, YES);
        DMFitIfNeeded(window);   // it changed again meanwhile
    });
}
// MilkyWay's layout puts its own scale transform back on the picture; once an app is fitted, keep the picture at 1:1.
static void DMKeepFit(UIView *window) {
    if (!gFlexResize || !objc_getAssociatedObject(window, kFitSizeKey)) return;
    @try {
        UIView *main = [window valueForKey:@"mainView"], *content = [window valueForKey:@"contentView"];
        UIView *bar = [window valueForKey:@"titleBar"], *handle = [window valueForKey:@"sizeChanger"];
        if (![main isKindOfClass:[UIView class]] || ![content isKindOfClass:[UIView class]]) return;
        // MilkyWay only lays out its inner views for some window sizes (a short window left them at the old size): keep them in step.
        CGFloat barH = [bar isKindOfClass:[UIView class]] && bar.bounds.size.height > 4.0 ? bar.bounds.size.height : 24.0;
        CGRect size = window.bounds;
        CGRect wantMain = CGRectMake(0, barH, size.size.width, MAX(0.0, size.size.height - barH));
        if (!CGRectEqualToRect(main.frame, wantMain)) main.frame = wantMain;
        if ([bar isKindOfClass:[UIView class]] && (bar.frame.size.width != size.size.width || bar.frame.origin.y != 0)) bar.frame = CGRectMake(0, 0, size.size.width, barH);
        if ([handle isKindOfClass:[UIView class]] && handle.frame.origin.x != size.size.width - handle.frame.size.width) handle.frame = CGRectMake(size.size.width - handle.frame.size.width, 0, handle.frame.size.width, handle.frame.size.height);
        CGRect want = CGRectMake(0, 0, main.bounds.size.width, main.bounds.size.height);
        if (!CGAffineTransformIsIdentity(content.transform)) content.transform = CGAffineTransformIdentity;
        if (!CGRectEqualToRect(content.frame, want)) content.frame = want;
    } @catch (id e) {}
}
// A closed window (or an app leaving its window for full screen) must give the app back the whole screen: SpringBoard does not do that by
// itself after we resized the scene, so the app would stay at its last window size.
static void DMResetSceneFrame(UIView *window) {
    if (!gFlexResize || !objc_getAssociatedObject(window, kFitSizeKey)) return;
    @try {
        id scene = [window valueForKey:@"scene"];
        CGSize screen = [UIScreen mainScreen].bounds.size;
        CGRect full = CGRectMake(0, 0, MIN(screen.width, screen.height), MAX(screen.width, screen.height));   // the scene's own portrait coordinates
        NSString *windowedID = [(AXWindowView *)window bundleIdentifier];
        Class layerClass = objc_getClass("AXPassthroughWindow");
        BOOL toggled = windowedID.length && [layerClass respondsToSelector:NSSelectorFromString(@"removeWindowedId:")] && [layerClass respondsToSelector:NSSelectorFromString(@"addWindowedId:")];
        if (toggled) ((void (*)(id, SEL, id))objc_msgSend)((id)layerClass, NSSelectorFromString(@"removeWindowedId:"), windowedID);
        BOOL ok = scene ? DMSetSceneFrame(scene, full) : NO;
        if (toggled) ((void (*)(id, SEL, id))objc_msgSend)((id)layerClass, NSSelectorFromString(@"addWindowedId:"), windowedID);
        objc_setAssociatedObject(window, kFitSizeKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMLog([NSString stringWithFormat:@"[fit] %@ given the full screen back %@ (%@)", windowedID, NSStringFromCGRect(full), ok ? @"sent" : @"FAILED"]);
    } @catch (id e) {}
}
// MilkyWay4 keeps the window of an app that is gone -- killed by iPadOS for memory, crashed, or quit some other way than our Force Quit -- as an
// empty grey window, where Aerial and Zetsu take that window away (with Mac Switcher desktops, a window of another desktop then opens again when its
// desktop comes: DMMSWRelaunchClosed). So a MilkyWay4 window whose app is not running any more goes with MilkyWay's own close, as Aerial's stage goes
// (Aerial's: ~0.6 s after the app died, measured on the M1): checked twice a second, a window seen for at least 4 s, its app found gone twice in a row
// half a second apart -- its scene not alive (or none) AND the
// app not among the running ones --; never a window that is closing, SofaScore's planned relaunch, nor during a desktop switch or with the Mac
// Switcher's view open (right after). Only while unlocked. (M1 7 Oct: Stocks killed on the desktop on screen stayed as a grey window; parity.)
static const void *kMWSeenAtKey = &kMWSeenAtKey, *kMWGoneAtKey = &kMWGoneAtKey;
extern BOOL DMSofaRelaunchKeepsFrame(NSString *bundleID);   // (SofaScore's planned relaunch: defined with SofaScore's layout switch)
static void DMMilkyWayCloseDeadWindows(void) {
    if (DMActiveEngine() != DMEngineMilkyWay || gMSWSwitching || gMSWOpen || !DMScreenOnAndUnlocked()) return;
    static CFTimeInterval lastAt = 0;
    CFTimeInterval now = CACurrentMediaTime();
    if (now - lastAt < 0.5) return;
    lastAt = now;
    NSSet<NSString *> *running = nil;
    for (UIView *w in DMAerialStagesAll()) {   // (every desktop's windows, minimized ones too)
        NSString *b = DMStageBundle(w);
        if (!b.length || [objc_getAssociatedObject(w, kStageClosingKey) boolValue] || DMSofaRelaunchKeepsFrame(b)) continue;
        NSNumber *seen = objc_getAssociatedObject(w, kMWSeenAtKey);
        if (!seen) { objc_setAssociatedObject(w, kMWSeenAtKey, @(now), OBJC_ASSOCIATION_RETAIN_NONATOMIC); continue; }
        if (now - seen.doubleValue < 4.0) continue;   // (a new window: its app may still be starting)
        id sc = DMStageScene(w, b);
        BOOL gone = !sc || !DMSceneAlive(sc);
        if (gone) { if (!running) running = DMLiveRunningBundleIDs(); gone = ![running containsObject:b]; }
        if (!gone) { if (objc_getAssociatedObject(w, kMWGoneAtKey)) objc_setAssociatedObject(w, kMWGoneAtKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); continue; }
        if (!objc_getAssociatedObject(w, kMWGoneAtKey)) { objc_setAssociatedObject(w, kMWGoneAtKey, @(now), OBJC_ASSOCIATION_RETAIN_NONATOMIC); continue; }   // (once more half a second later)
        DMLog([NSString stringWithFormat:@"[milkyway] %@'s app is gone (not running): its window closes, as Aerial's and Zetsu's do (%@%@)", b,
               [objc_getAssociatedObject(w, kMSWAwayKey) boolValue] ? @"on another desktop" : @"on the desktop on screen", DMStageMinimized(w) ? @", minimized" : @""]);
        objc_setAssociatedObject(w, kFitSizeKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (no full screen to give back to an app that is gone: DMResetSceneFrame)
        // (marked closing first, as our other closes do: the loop skips it from now on -- MilkyWay's close keeps the window in its layer for its
        //  animation, and the next pass half a second later closed it a second time, 1.4 logic test L-1 -- and Fit's closure check runs)
        objc_setAssociatedObject(w, kStageClosingKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC); { extern BOOL gFitClosureCheckDue; gFitClosureCheckDue = YES; }
        SEL close = NSSelectorFromString(@"closeButtonAction:");
        if ([w respondsToSelector:close]) ((void (*)(id, SEL, id))objc_msgSend)(w, close, nil);
    }
}
// MilkyWay4 shows the app in its window through layer hosts (_UIContextLayerHostView, one per layer of the app, each clipping to its size) that it
// sizes in its own -[AXWindowView updateLayers], on its own path -- which our resize goes around (DMSetSceneFrame skips MilkyWay's update hook so
// that the app gets the window's size at all). The app laid itself out for the bigger size, but the hosts stayed at the size they had and showed it
// cut there, grey to the right and below: a window restored after a respring and grown (Clock and Tips at 754 x 523 inside 931 x 643, M1 15.6.1,
// 29 Oct -- the 1.6.0 M1 pass's "kept its old layout after a long minimize": that window had been restored after the engine's respring). A call of
// MilkyWay's -updateLayers on such a window put the whole app on the screen at once. So once the app has laid itself out for a size of ours (the
// update's completion, DMSetSceneFrame), MilkyWay's own refresh of its layers runs, as it does after its own updates.
// Only when the hosts are not the content's size (within 2 pt, the veil's own check): MilkyWay's refresh lays the window out again with its own
// content height, a fraction of a point from ours, and asked after every size it kept the two writing in turn (Settings in a Fill window, M1 29 Oct).
static void DMCollectContextLayerHosts(UIView *v, NSMutableArray *out);   // (with MilkyWay's veil, below)
static BOOL DMMilkyWayContentCaughtUp(UIView *window);
static void DMMilkyWayRefreshLayers(UIView *window, NSString *why) {
    if (!window.superview || [objc_getAssociatedObject(window, kStageClosingKey) boolValue] || DMMilkyWayContentCaughtUp(window)) return;
    SEL s = NSSelectorFromString(@"updateLayers");
    Method m = class_getInstanceMethod(object_getClass(window), s);
    if (!m || ![MSBDFocusBareTypes(m) isEqualToString:@"v@:"]) return;   // (MilkyWay 0.1.1's; another shape: left alone)
    ((void (*)(id, SEL))objc_msgSend)(window, s);
#if DEBUG
    if (DMTestFlag("/tmp/macstatusbar-debug")) {
        NSMutableArray *hosts = [NSMutableArray array]; UIView *content = nil; @try { content = [window valueForKey:@"contentView"]; } @catch (id e) {}
        if ([content isKindOfClass:[UIView class]]) DMCollectContextLayerHosts(content, hosts);
        NSMutableString *sizes = [NSMutableString string]; for (UIView *h in hosts) [sizes appendFormat:@" %@", NSStringFromCGSize(h.bounds.size)];
        DMLog([NSString stringWithFormat:@"[fit] %@: MilkyWay's layers refreshed (%@): content %@, hosts%@", DMStageBundle(window), why, NSStringFromCGSize(content.bounds.size), sizes]);
    }
#endif
}
static void DMFitWindowContent(UIView *window, BOOL swapForLandscape) {
    @try {
        UIView *main = [window valueForKey:@"mainView"], *content = [window valueForKey:@"contentView"];
        id scene = [window valueForKey:@"scene"];
        if (![main isKindOfClass:[UIView class]] || ![content isKindOfClass:[UIView class]] || !scene) return;
        CGSize c = main.bounds.size;
        if (c.width < 80.0 || c.height < 80.0) return;
        NSNumber *orientation = [window valueForKey:@"contentViewOrientation"];
        BOOL landscape = orientation.integerValue == 3 || orientation.integerValue == 4;
        CGPoint origin = [main.superview convertPoint:main.frame.origin toView:nil];   // on-screen position of the content area
        CGRect sceneFrame = (landscape && swapForLandscape) ? CGRectMake(origin.x, origin.y, c.height, c.width) : CGRectMake(origin.x, origin.y, c.width, c.height);   // Aerial: (x, y, height, width) for landscape
        // MilkyWay treats scenes of "windowed" apps specially (its hook on updateSettings:withTransitionContext: is what keeps them at the
        // full-screen size). Take the app off its windowed list just for this update, so the change goes through like on a normal scene.
        NSString *windowedID = [(AXWindowView *)window bundleIdentifier];
        Class layerClass = objc_getClass("AXPassthroughWindow");
        BOOL toggled = windowedID.length && [layerClass respondsToSelector:NSSelectorFromString(@"removeWindowedId:")] && [layerClass respondsToSelector:NSSelectorFromString(@"addWindowedId:")];
        if (toggled) ((void (*)(id, SEL, id))objc_msgSend)((id)layerClass, NSSelectorFromString(@"removeWindowedId:"), windowedID);
        __weak UIView *weakWin = window;
        gNextSceneFrameDone = ^{ DMMilkyWayRefreshLayers(weakWin, @"the app laid itself out for its new size"); };   // (MilkyWay's layer hosts follow: above)
        BOOL ok = DMSetSceneFrame(scene, sceneFrame);
        gNextSceneFrameDone = nil;   // (taken by the call; left over only if it returned before sending)
        if (toggled) ((void (*)(id, SEL, id))objc_msgSend)((id)layerClass, NSSelectorFromString(@"addWindowedId:"), windowedID);
        content.transform = CGAffineTransformIdentity;
        content.frame = CGRectMake(0, 0, c.width, c.height);
        // Stored as it is: DMFitIfNeeded's "did it change" gate takes a difference under a whole point as none, against a mainView
        // bounds that can itself jitter by a sub-point fraction between layout passes (see there).
        objc_setAssociatedObject(window, kFitSizeKey, [NSValue valueWithCGSize:c], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMLog([NSString stringWithFormat:@"[fit] %@ content %@ scene frame %@ (orientation %@, swap %d) -> %@", [(AXWindowView *)window bundleIdentifier], NSStringFromCGSize(c), NSStringFromCGRect(sceneFrame), orientation, swapForLandscape, ok ? @"sent" : @"FAILED"]);
        DMSettleWindowContent(window);
    } @catch (id e) { DMLog(@"[fit] failed"); }
}
// Aerial's own cold-launch fix (DMRefitStageScene) found that some apps keep a slightly-too-small layout unless the scene
// is nudged with a genuinely DIFFERENT frame before the exact one lands — a repeat of the very same frame value can be a
// no-op for an app's own size-class machinery (this matters most for split-view apps like Settings, whose sidebar/detail
// collapse is driven by crossing a size-class boundary, not just "did the number change"). MilkyWay's bolt-on flex-resize
// never had this follow-up: a single commit was sent and whatever the app did with it was final. This sends the same
// target frame again, 1 pt narrower first and then exact 80 ms later, purely at the FBScene level (no view is touched,
// so there is no visible jump) — the same two-step shape as Aerial's fix, applied through this project's own already
// engine-neutral DMSetSceneFrame instead of an Aerial-only selector. A generation token cancels a stale nudge if the
// window is resized again before it fires, so a live drag never fights itself.
static const void *kSettleGenKey = &kSettleGenKey;
static void DMSettleWindowContent(UIView *window) {
    NSInteger gen = [objc_getAssociatedObject(window, kSettleGenKey) integerValue] + 1;
    objc_setAssociatedObject(window, kSettleGenKey, @(gen), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak UIView *weakWindow = window;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.08 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIView *w = weakWindow;
        if (!w || !w.superview || [objc_getAssociatedObject(w, kSettleGenKey) integerValue] != gen || [objc_getAssociatedObject(w, kStageClosingKey) boolValue]) return;   // superseded by a newer resize (or closed: no size commits)
        @try {
            UIView *main = [w valueForKey:@"mainView"];
            id scene = [w valueForKey:@"scene"];
            if (![main isKindOfClass:[UIView class]] || !scene) return;
            CGSize c = main.bounds.size;
            if (c.width < 80.0 || c.height < 80.0) return;
            NSNumber *orientation = [w valueForKey:@"contentViewOrientation"];
            BOOL landscape = orientation.integerValue == 3 || orientation.integerValue == 4;
            CGPoint origin = [main.superview convertPoint:main.frame.origin toView:nil];
            CGRect near = landscape ? CGRectMake(origin.x, origin.y, c.height - 1.0, c.width) : CGRectMake(origin.x, origin.y, c.width - 1.0, c.height);
            CGRect exact = landscape ? CGRectMake(origin.x, origin.y, c.height, c.width) : CGRectMake(origin.x, origin.y, c.width, c.height);
            NSString *windowedID = [(AXWindowView *)w bundleIdentifier];
            Class layerClass = objc_getClass("AXPassthroughWindow");
            BOOL toggled = windowedID.length && [layerClass respondsToSelector:NSSelectorFromString(@"removeWindowedId:")] && [layerClass respondsToSelector:NSSelectorFromString(@"addWindowedId:")];
            if (toggled) ((void (*)(id, SEL, id))objc_msgSend)((id)layerClass, NSSelectorFromString(@"removeWindowedId:"), windowedID);
            DMSetSceneFrame(scene, near);
            if (toggled) ((void (*)(id, SEL, id))objc_msgSend)((id)layerClass, NSSelectorFromString(@"addWindowedId:"), windowedID);
            __weak UIView *weakWindow2 = w;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.08 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                UIView *w2 = weakWindow2;
                if (!w2 || !w2.superview || [objc_getAssociatedObject(w2, kSettleGenKey) integerValue] != gen || [objc_getAssociatedObject(w2, kStageClosingKey) boolValue]) return;
                BOOL toggled2 = windowedID.length && [layerClass respondsToSelector:NSSelectorFromString(@"removeWindowedId:")] && [layerClass respondsToSelector:NSSelectorFromString(@"addWindowedId:")];
                if (toggled2) ((void (*)(id, SEL, id))objc_msgSend)((id)layerClass, NSSelectorFromString(@"removeWindowedId:"), windowedID);
                __weak UIView *weakW2 = w2;
                gNextSceneFrameDone = ^{ DMMilkyWayRefreshLayers(weakW2, @"the settle nudge laid out"); };   // (its layer hosts at the size the app has now: DMMilkyWayRefreshLayers)
                DMSetSceneFrame(scene, exact);
                gNextSceneFrameDone = nil;
                if (toggled2) ((void (*)(id, SEL, id))objc_msgSend)((id)layerClass, NSSelectorFromString(@"addWindowedId:"), windowedID);
                DMLog([NSString stringWithFormat:@"[fit] %@ settle nudge re-committed %@", windowedID, NSStringFromCGRect(exact)]);
            });
        } @catch (id e) {}
    });
}
// MilkyWay windows have no equivalent to Aerial's entrance veil (DMStyleStage / DMVeilCheck): a freshly created or
// freshly resized window shows whatever the app's content looks like mid re-layout — the picture has not caught up
// with the new frame yet — instead of a steady fill, which is the "temporary grey bars" seen applying a Window menu
// layout or drag-resizing. A plain system-background veil, a SIBLING of the content view placed above it (never
// underneath: MilkyWay re-hosts by adding new views on top of whatever is already there, same lesson Aerial's own
// veil learned), covers the content area until the app's scene has stopped sending updates for a moment, then fades —
// the same shape as Aerial's veil, driven by the same gSceneUpdateTime bookkeeping (already engine-neutral: every
// FBScene update is logged there regardless of which engine owns the scene).
static const void *kMWVeilViewKey = &kMWVeilViewKey;
// BUG FOUND LIVE (2026-09-23, animation-sweep testing): Window menu Fill on a window that was part of a tiled grid (a LARGE jump, e.g.
// grid-cell 592x340 growing to a fill of 1194x715, more than doubling each dimension) left a persistent grey gap for well over a second --
// not a brief flash, genuinely visible in a screenshot taken 1.2s after the log already said "layout done". Root-caused with a live view-
// tree dump (`wintree_AXPassthroughWindow`): the WINDOW's own frame and its `contentView` container resize immediately and correctly, but
// the actual rendering surfaces UIKit uses to host the app's scene content (`_UIContextLayerHostView`, found one level deeper) can stay
// pinned at the OLD size for well over a second on a big jump -- confirmed they DO eventually catch up on their own, just much slower than
// this check's old signal (no NEW scene-frame-push message for 0.12s) accounted for: the app can send one frame-update message and then
// spend a long time actually re-rendering at the new size without sending anything further, which this check misread as "settled".
// Fix: check the REAL content geometry directly instead of trusting message quietness as a proxy for it, with a longer (but still bounded,
// so a frozen veil is never left behind if a window genuinely never catches up) safety net now that there is a real positive signal to wait for.
static void DMCollectContextLayerHosts(UIView *v, NSMutableArray *out) {
    if ([NSStringFromClass([v class]) isEqualToString:@"_UIContextLayerHostView"]) { [out addObject:v]; return; }
    for (UIView *s in v.subviews) DMCollectContextLayerHosts(s, out);
}
static BOOL DMMilkyWayContentCaughtUp(UIView *window) {
    UIView *content = nil;
    @try { content = [window valueForKey:@"contentView"]; } @catch (id e) {}
    if (![content isKindOfClass:[UIView class]]) return YES;   // can't inspect it -- don't block fading on a check that can't run
    CGSize want = content.bounds.size;
    if (want.width < 1.0 || want.height < 1.0) return YES;
    NSMutableArray *hosts = [NSMutableArray array];
    DMCollectContextLayerHosts(content, hosts);
    if (!hosts.count) return YES;   // nothing found to compare -- same reasoning
    for (UIView *h in hosts) if (fabs(h.bounds.size.width - want.width) > 2.0 || fabs(h.bounds.size.height - want.height) > 2.0) return NO;
    return YES;
}
static void DMMilkyWayVeilCheck(UIView *window, UIView *veil, CFTimeInterval born) {
    if (!veil.superview) return;
    CFTimeInterval now = CACurrentMediaTime(), last = 0;
    NSString *bundleID = DMStageBundle(window);
    for (NSString *sid in gSceneUpdateTime) if (bundleID.length && [sid containsString:bundleID]) last = MAX(last, gSceneUpdateTime[sid].doubleValue);
    BOOL held = now - born >= 0.12;
    BOOL quiet = now - last >= 0.12;
    BOOL contentReady = DMMilkyWayContentCaughtUp(window);
    if ((held && quiet && contentReady) || now - born > 4.0) {   // never leave a frozen veil behind, whatever else goes wrong
        if (!contentReady && now - born > 4.0) DMLog([NSString stringWithFormat:@"[mw-veil] %@: content STILL not caught up after 4s -- fading anyway, this app may not resize like a normal window", bundleID]);
        DMLog([NSString stringWithFormat:@"[mw-veil] %@: fading (age %.2f s)", bundleID, now - born]);
        [UIView animateWithDuration:0.18 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{ veil.alpha = 0.0; }
                         completion:^(BOOL finished) { [veil removeFromSuperview]; }];
        return;
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMMilkyWayVeilCheck(window, veil, born); });
}
static void DMShowMilkyWayVeil(UIView *window) {
    if (!gFlexResize) return;   // MilkyWay's own stock behaviour (scaling a full-screen picture) has no re-layout lag to hide
    UIView *existing = objc_getAssociatedObject(window, kMWVeilViewKey);
    if (existing.superview) return;   // already covered — let its own check keep running rather than stacking a second one
    UIView *main = nil, *content = nil;
    @try { main = [window valueForKey:@"mainView"]; content = [window valueForKey:@"contentView"]; } @catch (id e) {}
    if (![main isKindOfClass:[UIView class]] || main.bounds.size.width < 80.0 || main.bounds.size.height < 80.0) return;
    UIView *veil = [[UIView alloc] initWithFrame:main.bounds];
    veil.accessibilityIdentifier = @"MSBVeil-mw";
    veil.backgroundColor = [UIColor systemBackgroundColor];
    veil.userInteractionEnabled = NO;
    veil.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    if ([content isKindOfClass:[UIView class]]) [main insertSubview:veil aboveSubview:content]; else [main addSubview:veil];
    objc_setAssociatedObject(window, kMWVeilViewKey, veil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    DMMilkyWayVeilCheck(window, veil, CACurrentMediaTime());
    DMLog([NSString stringWithFormat:@"[mw-veil] %@: covering while it settles", DMStageBundle(window)]);
}

// ==== the Aerial window engine (Aerial 2.2.4; its stages are AerialStage views inside its AerialWindow) ====
static UIWindow *DMAerialWindow(void) {
    for (UIWindow *w in DMAllWindows())
        if ([NSStringFromClass([w class]) isEqualToString:@"AerialWindow"]) return w;
    return nil;
}
static void DMCollectStages(UIView *v, int depth, NSMutableArray *out) {
    if ([NSStringFromClass([v class]) isEqualToString:@"AerialStage"]) { [out addObject:v]; return; }
    if (depth < 4) for (UIView *s in v.subviews) DMCollectStages(s, depth + 1, out);
}
// back to front (the last one is topmost)
static NSArray<UIWindow *> *DMZetsuOrdered(void);

// ---- Aerial 5.0 in the Aerial 3.0 look: where the window really is --------------------------------------------------------------------------
// Aerial 5.0 lays the app out inside its stage with fixed margins of its own (measured live on the iPad 2: 6 pt left/right, a 13 pt strip on top,
// 20 pt below for its bottom handle) and puts it back there on every layout pass, so the app cannot be moved inside the stage (writing the holder's
// frame is undone at once and re-sends the app a scene size). Instead the WINDOW that is drawn (our chrome: the 24 pt title bar right above the app,
// the app edge to edge below it, 12 pt corners, the hairline) is the app's rect grown by the title bar, exactly Aerial 3.0's shape; the rest of the
// stage (the side and bottom margins) stays invisible. Every place a window is put (layouts, tiles, the centre, full screen) therefore asks for the
// WINDOW rect and turns it into the stage frame that gives it: stage = window grown by the margins and moved down by (24 - top strip).
static UIEdgeInsets gA5Insets = {13.0, 6.0, 20.0, 6.0};   // top, left, bottom, right: the app's holder inside an Aerial 5.0 stage (re-measured live)
static BOOL gA5ThemeOff = NO;   // debug: /tmp/msb-a5-notheme (Aerial 5.0 keeps its own look and geometry)
static BOOL DMA5MacGeometry(void) { return gAerialFlavor == 5 && DMActiveEngine() == DMEngineAerial && !gA5ThemeOff; }
// The title bar is taller than Aerial's strip (24 vs 13 pt), so it would reach 11 pt above the stage -- and a touch there is outside the stage: it
// went to whatever lies behind (another window, a Home Screen icon). So the stage is made 11 pt taller at the top instead and draws everything in
// it 11 pt lower (its layer's sublayerTransform: Aerial lays out as always, our views keep their frames, the app is drawn -- and touched, the render
// server hit-tests the drawn layers -- where it appears). The stage then starts exactly at the window's top edge, so the whole bar is touchable.
static CGFloat DMA5StageShift(void) { return MAX(0.0, 24.0 - gA5Insets.top); }   // (24 = the title bar, kStageBarHeight)
static CGRect DMA5StageFromWindow(CGRect r) {
    if (!DMA5MacGeometry() || CGRectIsNull(r)) return r;
    UIEdgeInsets i = gA5Insets;
    return CGRectMake(r.origin.x - i.left, r.origin.y + 24.0 - i.top - DMA5StageShift(), r.size.width + i.left + i.right, r.size.height - 24.0 + i.top + i.bottom);
}
static CGRect DMA5WindowFromStage(CGRect f) {
    if (!DMA5MacGeometry() || CGRectIsNull(f)) return f;
    UIEdgeInsets i = gA5Insets;
    return CGRectMake(f.origin.x + i.left, f.origin.y - 24.0 + i.top + DMA5StageShift(), f.size.width - i.left - i.right, f.size.height + 24.0 - i.top - i.bottom);
}
// The smallest a window of the engines may be (WindowMinSize.h, as Stage Manager's), as the frame the engine has: with Aerial 5.x's Mac geometry
// its stage, the window grown by the margins (332 x 333 with 13/6/20/6); every other engine's frame is the window itself (320 x 324).
static CGSize DMEngineWindowMin(void) {
    CGSize m = MSBDWindowMinSize();
    return DMA5StageFromWindow(CGRectMake(0, 0, m.width, m.height)).size;
}
// The Dock's height from the bottom edge to its top, as SpringBoard lays everything out with it (Stage Manager's stage area uses it too: 117 pt on the
// iPad 2 with Stage Manager, where the Dock is taller than our old 84 pt guess). Known even while the Dock waits below the screen.
// The live SBFloatingDockController: SBIconController's accessor, else its ivar read directly (never key-value coding: an unknown key throws in
// SpringBoard -- the "dockctrlstate" trigger took SpringBoard down that way on iOS 16, 28 Sep).
// (iOS 16: not on SBIconController; it is the delegate of the Dock window's root view controller.) Found once, then kept (weakly).
static id DMFloatingDockController(void) {
    static __weak id cached;
    id found = cached;
    if (found) return found;
    Class dc = objc_getClass("SBFloatingDockController");
    if (!dc) return nil;
    id ic = DMCall(objc_getClass("SBIconController"), @"sharedInstance");
    SEL acc = NSSelectorFromString(@"floatingDockController");
    if ([ic respondsToSelector:acc]) found = ((id (*)(id, SEL))objc_msgSend)(ic, acc);
    if (![found isKindOfClass:dc] && ic) {
        Ivar iv = class_getInstanceVariable([ic class], "_floatingDockController");
        found = iv ? object_getIvar(ic, iv) : nil;
    }
    if (![found isKindOfClass:dc]) {
        found = nil;
        for (UIWindow *w in DMAllWindows()) {
            if (![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"] || DMExternalScreenOf(w)) continue;   // (the iPad's: a display's, found first, was kept and its Dock's height taken for the iPad's, 680)
            id root = w.rootViewController;
            id d = [root respondsToSelector:@selector(delegate)] ? ((id (*)(id, SEL))objc_msgSend)(root, @selector(delegate)) : nil;
            if ([d isKindOfClass:dc]) { found = d; break; }
        }
    }
    cached = found;
    return found;
}
static CGFloat DMSpringBoardDockHeight(void) {
    id ctrl = DMFloatingDockController();
    SEL sel = NSSelectorFromString(@"floatingDockHeight");
    if (![ctrl respondsToSelector:sel]) return 0;
    return ((double (*)(id, SEL))objc_msgSend)(ctrl, sel);
}
// The Dock changed for good (not its recents coming and going): its own apps were added or removed, or its size or gap setting changed. The
// usable area forgets the Dock height it kept (DMUsableArea), and once the Dock has settled at its new size the Fit to Window tiles are laid out
// again, so the windows reach the new Dock line without a respring.
// Stage Manager engine: which layout each window of the desktop is in now (fill, a half, a quarter...), measured against the usable area as it is
// before the Dock changes, so each can be put back into the same layout against the new one -- a lone window filling the desktop too, which
// Fit to Window (two or more windows) never re-tiles.
static NSDictionary<NSString *, NSString *> *DMSMLayoutsFor(NSDictionary<NSString *, NSValue *> *frames) {
    NSMutableDictionary *out = [NSMutableDictionary dictionary];
    if (!frames.count) return out;
    // (the nine layouts are worked out once per call, from ONE measurement of the usable area: DMLayoutFrame measures it again each time, walking
    //  the Dock's views, and DMSMWatchTurn asks for these layouts every second -- 0.78 ms per 0.2 s tick with one window open, iPad 2, S-1. The
    //  nine and the 6 pt are TurnPlace.h's, the other engines' too since 1.7.4. The area is Stage Manager's own, under the menu bar also while the
    //  auto-hiding bar is hidden -- the area the layouts are placed in, DMSMAttrsForLayoutIn: DMUsableArea's top is 0 then, so no window was ever
    //  noted in a layout and a turn kept halves and quarters at their old size, 1.7.5 item 15 -- and the same as DMUsableArea while the bar shows)
    CGRect u = DMSMUsableAreaForIdentity(nil, NULL); CGSize scr = [UIScreen mainScreen].bounds.size;
    CGRect targets[kMSBDTurnLayoutCount];
    for (int i = 0; i < kMSBDTurnLayoutCount; i++) targets[i] = DMA5StageFromWindow(DMLayoutFrameInArea(@(kMSBDTurnLayouts[i]), u, scr));   // (= DMLayoutFrame)
    for (NSString *b in frames) {
        int i = MSBDTurnLayoutIndex(frames[b].CGRectValue, targets, kMSBDTurnLayoutCount, kMSBDTurnLayoutTolerance);
        if (i >= 0) out[b] = @(kMSBDTurnLayouts[i]);
    }
    return out;
}
static NSDictionary<NSString *, NSString *> *DMSMLayoutsNow(void) { return DMSMLayoutsFor(DMSMOpenWindowFrames()); }
// 1.7.4 items 7 and 11 (TurnPlace.h's rule): what a turn needs to know of every Stage Manager window, noted while the iPad is still and kept for
// the windows that are not on screen -- another Mac Switcher desktop, a minimized window -- from the last time they were: the layout it was in (Fill,
// a half, a quarter; a window in none has no entry) and its whole frame (our title bar and the card) the last time the screen had each shape ("P",
// "L"). With them a turn puts a window into its layout, else where it was in that shape -- Clock, 1248 pt tall in portrait, squeezed to 883 in
// landscape, came back 883 tall (17.5) -- and the hidden stages too: a hidden desktop's Fill window kept the portrait width after a round trip
// (A12Z). In memory, as the other engines' (kStageByOrientKey); forgotten with the window (DMSMTurnForget).
// 1.8.2.1 (plans/v1821-f1.md): the layouts are kept across a respring too, in the state file with the minimized set (DMSMStateWrite). The stages come
// back after a respring, but a window not on screen is noted again only once it is: in memory only, a Fill window of another desktop was in no layout
// after a respring, and a Position change only fitted it beside the Dock (on the other engines 1142 wide back at the bottom, regression 1.8.2 F1). Read
// once (DMSMTurnLayouts), written when they change (DMSMTurnNote); a name that is no layout of TurnPlace.h is dropped as it is read. The file is
// written as memory is; a window's records go only where it is known to have closed (DMSMTurnForget), memory and the file together.
static NSMutableDictionary<NSString *, NSString *> *gSMTurnLayout;
static NSDictionary<NSString *, NSString *> *gSMTurnLayoutWritten;   // (gSMTurnLayout as the file was last written with it)
static NSMutableDictionary<NSString *, NSDictionary<NSString *, NSValue *> *> *gSMTurnFrames;
static NSMutableDictionary<NSString *, NSValue *> *gSMTurnPlaced;   // (1.7.5 item 14: the whole frame a turn put a window in no layout back at -- TurnPlace.h MSBDTurnNoteIndex)
static NSMutableDictionary<NSString *, NSString *> *DMSMTurnLayoutsFrom(NSDictionary *st) {   // (the state file's "layouts": window key -> a layout's name)
    NSMutableDictionary<NSString *, NSString *> *out = [NSMutableDictionary dictionary];
    NSDictionary *l = [st isKindOfClass:[NSDictionary class]] ? st[@"layouts"] : nil;
    if ([l isKindOfClass:[NSDictionary class]]) for (id k in l) {
        id v = l[k];
        if ([k isKindOfClass:[NSString class]] && [(NSString *)k length] && [v isKindOfClass:[NSString class]] && MSBDTurnLayoutNamed([(NSString *)v UTF8String]) >= 0) out[k] = v;
    }
    return out;
}
static NSMutableDictionary<NSString *, NSString *> *DMSMTurnLayouts(void) {
    if (!gSMTurnLayout) {
        NSDictionary *st = [NSDictionary dictionaryWithContentsOfFile:DMSMStatePath()];
        gSMTurnLayout = DMSMTurnLayoutsFrom(st);
        gSMTurnLayoutWritten = [gSMTurnLayout copy];
        id room = [st isKindOfClass:[NSDictionary class]] ? st[@"dockAutoHide"] : nil;   // (the Dock's room they were placed for: F2, DMDockRoomAfterStartSM)
        if (DMSMEngine() && gDMWindowsRoomPending < 0 && [room isKindOfClass:[NSNumber class]]) gDMWindowsRoomPending = [room boolValue] ? 1 : 0;
        NSMutableArray *names = [NSMutableArray array];
        for (NSString *k in gSMTurnLayout) [names addObject:[NSString stringWithFormat:@"%@ %@", DMSMKeyText(k), gSMTurnLayout[k]]];
        if (names.count) DMLog([NSString stringWithFormat:@"[sm] the windows' layouts from before the respring: %@", [names componentsJoinedByString:@", "]]);
    }
    return gSMTurnLayout;
}
// A closed window's turn records go with it (1.8.2.1 review, findings 1 and 2), as on the other engines, where they are its view's: the app's next
// window on the same scene (its default one) is a new window, not in the old one's layout. Memory and the file together: the file was pruned on its
// own at each write, against the stages as they were then, and a write inside a workspace transition could see a window for a moment in no stage.
// (1.8.8 H5: and its behind-the-Dock mark, gSMBehindDock: the turn keeps a marked window down to the screen's bottom. The mark had no forget of its own,
//  so the app's next window on that scene took it: a new Clock window, never moved, was "behind the Dock as the user left them" at both turns and ended
//  20 pt under the Dock's top, A12Z 18.5, row D5 of p05. The other engines' mark goes when the app exits, DMBehindDockSet. Each key exactly: an app's
//  key, made where windows are told apart by app, goes once no window of the app is left, DMSMFitClosedKeys)
static void DMSMTurnForget(NSSet<NSString *> *keys, NSString *why) {
    if (!keys.count) return;
    NSMutableDictionary<NSString *, NSString *> *lays = DMSMTurnLayouts();
    NSMutableArray<NSString *> *gone = [NSMutableArray array], *places = [NSMutableArray array];
    for (NSString *k in keys) {
        if (lays[k]) [gone addObject:[NSString stringWithFormat:@"%@ %@", DMSMKeyText(k), lays[k]]];
        NSUInteger shapes = [gSMTurnFrames[k] count];
        BOOL marked = [gSMBehindDock containsObject:k];
        if (shapes || marked) [places addObject:[NSString stringWithFormat:@"%@ (%lu shape(s)%@)", DMSMKeyText(k), (unsigned long)shapes, marked ? @", behind the Dock" : @""]];
        [lays removeObjectForKey:k]; [gSMTurnFrames removeObjectForKey:k]; [gSMTurnPlaced removeObjectForKey:k]; [gSMBehindDock removeObject:k];
    }
    if (places.count) {
        DM_FEATURE_MARK("sm-turn-places-forgotten");
        DMLog([NSString stringWithFormat:@"[sm] where windows that are gone were at a turn dropped (%@): %@", why, [places componentsJoinedByString:@", "]]);
    }
    if (!gone.count) return;
    DM_FEATURE_MARK("sm-turn-notes-forgotten");
    DMLog([NSString stringWithFormat:@"[sm] the layouts of windows that are gone dropped (%@): %@", why, [gone componentsJoinedByString:@", "]]);
    DMSMStateWrite();
}
// Every window of these stages (SpringBoard's recent ones: the hidden too -- a minimized window, another Mac Switcher desktop's, one full screen);
// nil when one of them can't be read, so that nothing is taken for closed (as Fit's look, DMSMFitForgetClosed).
static NSSet<NSString *> *DMSMWindowKeysIn(NSArray *stages) {
    if (!stages.count) return nil;
    NSMutableSet<NSString *> *present = [NSMutableSet set];
    for (id al in stages) {
        NSDictionary *m = DMSMStageItemsMap(al);
        if (!m) return nil;
        for (id it in m) { NSString *k = DMSMItemKey(it); if (!k.length) return nil; [present addObject:k]; }
    }
    return present.count ? present : nil;
}
// A window closed by any way (its red light, the App Switcher, its app, a force quit): no stage has it any more (SMFitPlan.h DMSMFitClosedKeys, Fit's own
// test). Looked at once the start has settled (SMHome.h, where the minimized marks of gone windows leave, or the first note), with nothing moving -- no
// switcher, Mac Switcher slide, gesture or workspace transaction (DMSMWatchTurn) --, when the stages changed and at least once a second.
static BOOL gSMTurnStartSettled = NO;
// The windows of SpringBoard's stages for the turn's forget, once the start has settled: DMSMWindowKeysIn, and no window at all when SpringBoard has no
// stage -- the iPad's last window closed, nothing left in the App Switcher (1.8.8 H5). Read as a stage not read, the close of the last window was never
// seen: Clock's places per shape and its behind-the-Dock mark stayed with its scene's key, and the app's next window took them at a turn -- a new
// 1065 x 819 Clock window put at the old iPhone window's portrait frame, A12Z 18.5, rows C17 V2 and D5 of p05 (SpringBoard listed no stage after the
// close). Fit's own look (DMSMFitForgetClosed) and the title bar's records (WindowKeys.h DMSMRecordsPrune) read an empty list the same way. nil: no
// list (SpringBoard's switcher not there, DMSMRecentStages), a stage not read whole, or the start not settled (SpringBoard's model may not be there
// yet: SMHome.h, DMSMWindowKeysIn).
static NSSet<NSString *> *DMSMWindowKeysAfterStart(NSArray *stages) {
    if (!gSMTurnStartSettled || !stages) return nil;
    return stages.count ? DMSMWindowKeysIn(stages) : [NSSet set];
}
static void DMSMTurnForgetClosed(void) {
    if (!gSMTurnStartSettled || (!DMSMTurnLayouts().count && !gSMTurnFrames.count && !gSMBehindDock.count)) return;
    NSArray *stages = DMSMRecentStages();
    static NSArray *last = nil; static CFTimeInterval lastAt = 0;
    CFTimeInterval now = CACurrentMediaTime();
    BOOL same = last.count == stages.count && now - lastAt < 1.0;
    for (NSUInteger i = 0; same && i < stages.count; i++) if (last[i] != stages[i]) same = NO;
    if (same) return;
    last = [stages copy]; lastAt = now;
    NSSet<NSString *> *present = DMSMWindowKeysAfterStart(stages);
    if (!present) return;
    NSMutableSet<NSString *> *keys = [NSMutableSet setWithArray:gSMTurnLayout.allKeys ?: @[]];
    [keys addObjectsFromArray:gSMTurnFrames.allKeys ?: @[]];
    if (gSMBehindDock.count) [keys unionSet:gSMBehindDock];   // (1.8.8 H5: the marks too, DMSMTurnForget)
    DMSMTurnForget(DMSMFitClosedKeys(keys, present, nil), @"closed");
}
// The window opening -- its key in SpringBoard's launch (DMSMJoinDesktop), its app's at an icon tap (DMSMAddToStage) -- is in no stage yet: a closed
// window of that key loses its turn records here, before the new window is in a stage and noted, also when it comes back before the look above has seen
// the old one go (a close and an open back to back, a workspace transition in flight all along: the look waits for it), as Fit forgets one where a
// window opens (DMSMFitForgetClosed). Only the keys that name the opening window (its own, its app's: DMSMKeyCovers); the look takes the others. Not
// while a Mac Switcher slide or a switcher gesture changes the stages (as Fit's). 1.8.8 H5.
static void DMSMTurnForgetOpening(NSString *opening) {
    if (!opening.length || gMSWSwitching || DMSMGestureLive()) return;   // (before the start has settled: no list read, DMSMWindowKeysAfterStart)
    NSMutableSet<NSString *> *mine = [NSMutableSet set];
    for (NSString *k in gSMTurnLayout) if (DMSMKeyCovers(opening, k) || DMSMKeyCovers(k, opening)) [mine addObject:k];   // (read from the file by the start, SMHome.h, or the first note: none read here)
    for (NSString *k in gSMTurnFrames) if (DMSMKeyCovers(opening, k) || DMSMKeyCovers(k, opening)) [mine addObject:k];
    for (NSString *k in gSMBehindDock) if (DMSMKeyCovers(opening, k) || DMSMKeyCovers(k, opening)) [mine addObject:k];
    if (!mine.count) return;
    NSSet<NSString *> *present = DMSMWindowKeysAfterStart(DMSMRecentStages());
    if (present) DMSMTurnForget(DMSMFitClosedKeys(mine, present, nil), [NSString stringWithFormat:@"closed; %@ opens", DMSMKeyText(opening)]);
}
static NSString *DMSMShapeKey(CGSize s) { return s.width > s.height ? @"L" : @"P"; }
// While the windows wait to follow the Dock's room (DMDockRoomAfterStartSM, up to 20 min if the desktop never comes back) the notes from before the start stay as they are:
// measured against the room as it is, a window placed for the other one is in no layout. A window that does sit in a layout of the room as it is was put there since the
// start: kept here, apart from those notes, so a turn in the wait doesn't lose it (NSNull: it left the layout it was noted in here). 1.8.4.1 item 8, review of the 1.8.4 fixes L2.
static NSMutableDictionary<NSString *, id> *gSMRoomWaitLayouts;
static NSDictionary<NSString *, NSString *> *DMSMRoomWaitMerged(NSDictionary<NSString *, NSString *> *notes) {
    if (!gSMRoomWaitLayouts.count) return notes;
    if (gDMWindowsRoomPending < 0) { gSMRoomWaitLayouts = nil; return notes; }   // (the wait ended some other way: what it kept is over)
    NSMutableDictionary *m = [notes mutableCopy] ?: [NSMutableDictionary dictionary];
    for (NSString *k in gSMRoomWaitLayouts) { id v = gSMRoomWaitLayouts[k]; if ([v isKindOfClass:[NSString class]]) m[k] = v; else [m removeObjectForKey:k]; }
    return m;
}
static void DMSMRoomWaitNote(NSDictionary<NSString *, NSValue *> *frames) {
    NSDictionary<NSString *, NSString *> *now = DMSMLayoutsFor(frames);
    CGSize scr = [UIScreen mainScreen].bounds.size;
    CGRect whole = CGRectMake(0, -kSMBarH, scr.width, scr.height + kSMBarH);
    if (!gSMRoomWaitLayouts) gSMRoomWaitLayouts = [NSMutableDictionary dictionary];
    for (NSString *b in frames) {
        if (CGRectEqualToRect(CGRectIntegral(frames[b].CGRectValue), CGRectIntegral(whole))) continue;   // (full screen: as DMSMTurnNote)
        if (now[b]) gSMRoomWaitLayouts[b] = now[b];
        else if (gSMRoomWaitLayouts[b]) gSMRoomWaitLayouts[b] = [NSNull null];
    }
}
// The windows are placed for the room as it is: the wait is over, what it kept joins the notes.
static void DMSMRoomWaitLift(void) {
    NSDictionary<NSString *, NSString *> *merged = DMSMRoomWaitMerged([DMSMTurnLayouts() copy]);
    if (gSMTurnLayout && merged) [gSMTurnLayout setDictionary:merged];
    gSMRoomWaitLayouts = nil;
    gDMWindowsRoomPending = -1;
}
// With a window of another display in front the working stage is that display's: the turn noted its windows as the iPad's, and pulled them into the iPad's
// size when the iPad turned (647). It is about the stage the iPad shows, as a change of the iPad's Dock is (gSMIPadDesktopScope); none at its Home Screen.
static BOOL DMSMTurnElsewhere(void) { id s = DMSMWorkingStage(); return s && !DMSMIsMainIdentity(DMSMStageDisplayIdentity(s)); }
static NSDictionary<NSString *, NSValue *> *DMSMTurnFramesNow(void) {
    if (!DMSMTurnElsewhere()) return DMSMOpenWindowFrames();
    if (!DMSMIPadStageShown()) return @{};
    gSMIPadDesktopScope++;
    NSDictionary<NSString *, NSValue *> *frames = DMSMOpenWindowFrames();
    gSMIPadDesktopScope--;
    return frames;
}
static void DMSMTurnNote(void) {
    // (the desktop measured before the hold is asked: the measurement may itself see a side Dock change its thickness, and that holds the notes -- DMDockSideStripNow.
    //  Held, the records stay the old desktop's until the windows are placed, as the other engines' notes do, DMNoteWindowLayouts; code review 1.8.2.2, 1. With a
    //  side Dock only: at the bottom the notes are taken as in 1.8.2.1, second pass 5)
    if (DMDockSideNow([UIScreen mainScreen].bounds.size)) {
        (void)DMUsableArea();
        if (DMLayoutNotesHeld()) return;
    }
    NSDictionary<NSString *, NSValue *> *frames = DMSMTurnFramesNow();
    if (!frames.count) return;
    (void)DMSMTurnLayouts();
    // (the windows placed for another answer of the Dock's auto-hide than the one taken now: the notes from before the start stay as they are until the
    //  windows are placed for the room as it is -- measured now, a Fill window was in no layout and lost its note, F2; DMDockRoomAfterStartSM)
    if (DMDockRoomChangedSinceSave()) { DMSMRoomWaitNote(frames); return; }
    gSMTurnStartSettled = YES;   // (a note is taken: the start is over -- where SMHome.h's own settled point never comes)
    if (!gSMTurnFrames) gSMTurnFrames = [NSMutableDictionary dictionary];
    NSDictionary<NSString *, NSString *> *layouts = DMSMLayoutsFor(frames);
    CGSize scr = [UIScreen mainScreen].bounds.size;
    NSString *shape = DMSMShapeKey(scr);
    CGRect whole = CGRectMake(0, -kSMBarH, scr.width, scr.height + kSMBarH);
    for (NSString *b in frames) {
        CGRect f = frames[b].CGRectValue;
        if (CGRectEqualToRect(CGRectIntegral(f), CGRectIntegral(whole))) continue;   // (full screen: no window place -- the green's own, gSMPreZoom)
        NSString *lay = layouts[b];
        NSValue *tp = gSMTurnPlaced[b];   // (put back by a turn where it was in this shape: in no layout while it stays there, 1.7.5 item 14)
        if (tp) {
            bool keep = false;
            if (MSBDTurnNoteIndex(f, lay ? 0 : -1, tp.CGRectValue, kMSBDTurnPlacedTolerance, &keep) < 0) lay = nil;
            if (!keep) [gSMTurnPlaced removeObjectForKey:b];
        }
        if (lay) gSMTurnLayout[b] = lay; else [gSMTurnLayout removeObjectForKey:b];
        NSMutableDictionary *by = [gSMTurnFrames[b] mutableCopy] ?: [NSMutableDictionary dictionary];
        by[shape] = frames[b];
        gSMTurnFrames[b] = by;
    }
    if (gSMTurnFrames.count > 64) {   // (windows closed long ago, one missed by the look above: only the ones still in a stage are kept -- the stages read)
        NSSet<NSString *> *present = DMSMWindowKeysIn(DMSMRecentStages());
        NSMutableSet<NSString *> *keys = [NSMutableSet setWithArray:gSMTurnFrames.allKeys];
        [keys addObjectsFromArray:gSMTurnLayout.allKeys];
        if (present) DMSMTurnForget(DMSMFitClosedKeys(keys, present, nil), @"more than 64 windows kept");
    }
    if (![gSMTurnLayout isEqualToDictionary:gSMTurnLayoutWritten ?: @{}]) DMSMStateWrite();   // (kept across a respring, 1.8.2.1)
}
static void DMDockChangedRelayout(NSString *why) {
    gSMIPadDesktopScope++;   // (the iPad's Dock: its own stage's windows, 1.8.7)
    NSDictionary *layouts = DMSMEngine() ? DMSMLayoutsNow() : nil;   // (before the usable area forgets the old Dock -- and the old room: it stands on the answer taken
                                                                     //  before, gDMDockAutoHideTaken, until the change below is taken)
    NSDictionary<NSString *, NSValue *> *wasSMFrames = (DMSMEngine() && DMTitleRecordSMAny()) ? DMSMOpenWindowFrames() : nil;
    // (Automatically Hide and Show the Dock: the switch as stored against the answer the room stands on; taken once the Dock part has it too, below)
    gSMIPadDesktopScope--;
    int ahWant = DMDockAutoHideStoredOn();
    BOOL ahChanged = gDMDockAutoHideTaken >= 0 && ahWant != gDMDockAutoHideTaken;
    DMDockAutoHideDisplaysFollow(ahWant, why);   // (1.8.7: another display's Dock that follows the iPad's switch, or its own)
    // (Settings > Dock > Position: up to here the windows' layouts were read against the old place. Moved for the screen as it is: in portrait the Dock stays
    //  at the bottom, and a change made there moves no window -- code review 1.8.2, 5)
    int position = DMDockPositionRead();
    CGSize scrNow = [UIScreen mainScreen].bounds.size;
    BOOL moved = gDMDockPosition >= 0 && MSBDDockSideMoved(gDMDockPosition, position, scrNow.width, scrNow.height);
    BOOL posChanged = gDMDockPosition >= 0 && position != gDMDockPosition;
    if (posChanged) gDMDockPlaceGen++;   // (another Position: a side's strip is measured afresh)
    if (gDMDockPosition >= 0) { gDMDockPosition = position; DMSMHookBottomInsets17(); }
    if (posChanged) DMDockNotePositionResetForBarSync();
    // (a Dock at a side that a setting of ours or a change of its own apps made thicker or thinner -- Icon Size, the gap, the apps it shows: the windows follow it
    //  as when it changes by itself, through its strip (DMDockSideStripNow: a thickness that really changed, once it has settled, then every window on every
    //  engine, DMDockSideThicknessChanged). Nothing is placed for a setting that leaves the thickness as it was (magnification, the Launchpad icon, the theme),
    //  nor at each step of a slider: 1.8.2.2 placed every window at every such notification, code review 1.8.2.2, 3. At the bottom and at a Position change as
    //  before: placed from here.)
    BOOL side = !moved && gDMDockPosition >= 0 && MSBDDockSideFor(position, scrNow.width, scrNow.height) != MSBDDockBottom;
    // (Aerial, Zetsu, MilkyWay4: the layouts noted are the old place's until DMDockPositionMoved has placed the windows, as at a turn. A note in between measured
    //  a window in a layout against the new desktop, found it in none, and the window was only kept out: a half kept its width, M1 Aerial, 6 Nov)
    if (moved || ahChanged) DMLayoutNoteHold(2.4);
    gDMDockGen++;
    DM_FEATURE_MARK("dock-change-relayout");
    DMLog([NSString stringWithFormat:@"[usable] the Dock changed (%@): %@ %@", why, side ? @"beside the desktop: the windows follow its thickness if it changed, layouts" : @"its height is measured again; windows in a layout follow it", layouts]);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{   // (after the Dock's own resize animation)
        if (ahChanged) { BOOL loaded = NO, v = DMDockAutoHideLive(&loaded); if (loaded) gDMDockAutoHideTaken = v; if (v) DMSMHookBottomInsets17(); }   // (the Dock part has it by now: the new room)
        if (ahChanged) gDMWindowsRoomPending = -1;   // (placed for the new answer below: one pending since the start is over -- F2)
        (void)DMUsableArea();   // (a first measurement of the new Dock; it counts once seen again 0.3 s later)
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            (void)DMUsableArea();
            if (side && !ahChanged) return;   // (followed by its strip, when its thickness changed: above)
            gSMIPadDesktopScope++; if (DMSMEngine() && layouts.count) DMTitleRecordFollowDesktopSMLayouts(layouts, wasSMFrames, DMSMWorkingStage());
            if (DMSMEngine()) { if (layouts.count) DMSMApplyLayouts(layouts); else if (ahChanged) DMDockAutoHideSMPass(); }
            else if (DMFitEnabled()) DMApplyGroupSlots(nil);
            if (moved || ahChanged) DMDockPositionMoved(layouts);   // (the Dock's room came or went: every window in a layout into the same layout of the new desktop)
            gSMIPadDesktopScope--;
            if (ahChanged && DMSMEngine()) DMSMStateWrite();   // (the answer they are placed for now, with Stage Manager's notes: F2; the window state saves it by itself)
        });
    });
}
// Spotlight is up over the Stage Manager engine's windows: SpringBoard runs any window request of ours then as Spotlight's dismissal
// (SBTransientOverlayDismissToAppsWorkspaceTransaction; 17.5.1, 29 Oct: the iPad turned with Spotlight open and the windows' re-placement below
// closed Spotlight 0.7 s after the turn, its search gone). Our own re-placements -- a turn's, Fit to Window's re-tiling -- wait until it is gone,
// as Stage Manager leaves Spotlight up over a turn. (A request the user makes -- a Window menu row -- is the user's.)
static BOOL DMSMSpotlightHolds(void) { return DMSMEngine() && DMSpotlightShown(); }
// The stage the iPad shows, for a turn: nil at the Home Screen, on an empty desktop, in the App Switcher and during a slide between desktops. (Not
// DMSMWorkingStage: with no window in front that is the last stage used, which is hidden then, and with a TV's window in front it is the TV's.)
static id DMSMTurnShown(void) { return DMSwitcherVisible() || gMSWSwitching ? nil : DMSMIPadStageShown(); }
// That stage's windows by key ("windows"), and which of them are full screen ("full"), as SpringBoard has them now; nil: no stage.
static NSDictionary<NSString *, NSSet<NSString *> *> *DMSMTurnSeen(id stage) {
    if (!stage) return nil;
    NSDictionary *map = DMSMStageItemsMap(stage);
    NSMutableSet<NSString *> *windows = [NSMutableSet set], *full = [NSMutableSet set];
    for (id it in map) { NSString *k = DMSMItemKey(it); if (k) { [windows addObject:k]; if (DMSMAttrsFullScreen(map[it])) [full addObject:k]; } }
    return @{@"windows": windows, @"full": full};
}
// The windows a turn made full screen: SpringBoard counts a window as full screen as soon as its size is the whole screen's, at each layout of its own
// (SBPreferredDisplayItemSizingPolicy, read in 17.5.1 and 18.5). A window as wide as the screen and taller than landscape's screen -- any window at Fill in
// portrait -- is cut to exactly that size as the iPad turns to landscape: it stayed a full-screen window nobody had asked for, its layout forgotten, its
// title bar's double tap without an answer (18.5, 25 Dec; 17.5.1: 4 turns of 4 with one window left alone by Fit to Window). It is a window still, and
// is placed as every other one (DMSMWatchTurn). now, was: DMSMTurnSeen after and before the turn. Nothing is touched where one of them is not known or
// they are not the same windows -- another desktop, a window opened or closed on the way --, and a window that was full screen before the turn, or was
// made so by the green light, stays full screen. Their keys.
static NSSet<NSString *> *DMSMTurnCutToFull(NSDictionary<NSString *, NSSet<NSString *> *> *now, NSDictionary<NSString *, NSSet<NSString *> *> *was, NSDictionary<NSString *, NSString *> *layouts, NSDictionary<NSString *, NSDictionary *> *places) {
    NSMutableSet<NSString *> *cut = [NSMutableSet set];
    if (!now || !was || ![now[@"windows"] isEqualToSet:was[@"windows"]] || DMTestFlag("/tmp/msb-sm-turnfull-old")) return cut;   // (debug: as before)
    for (NSString *k in now[@"full"]) if (![was[@"full"] containsObject:k] && !DMSMPreZoomHas(k) && (layouts[k] || places[k])) [cut addObject:k];
    return cut;
}
// The iPad turned (Stage Manager engine): Stage Manager keeps each window's size in proportion to the old shape, so a window in the right half of
// portrait (917 pt tall) stood 274 pt taller than landscape's desktop, its title bar above the screen, out of reach (iPad 2, 29 Sep). Fit to Window
// only re-tiles two or more windows. Now each window goes back into the layout it was in (the layouts as they were, taken while the iPad was
// still), and any other window is made to fit inside the new desktop.
// 1.7.4 (TurnPlace.h, the rule every engine has): a window in no layout goes back where it was the last time the screen had this shape -- its size
// too (item 7) --, else it stays as Stage Manager scaled it, kept inside; the stages not on screen the same, in the model (item 11). The records
// (DMSMTurnNote) are the shape before the turn until its windows are placed: no note is taken while a turn waits.
static void DMSMWatchTurn(void) {
    static CGSize lastScreen; static CFTimeInterval lastSnap = 0; static BOOL turnPending = NO; static unsigned turnGen = 0;
    static NSDictionary<NSString *, NSSet<NSString *> *> *seen, *seenBefore; static id seenStage; static CFTimeInterval seenAt = 0, seenNewAt = 0;   // (DMSMTurnSeen's last answer, and the one before it)
    if (!DMSMEngine()) { lastScreen = CGSizeZero; turnPending = NO; seen = seenBefore = nil; seenStage = nil; seenAt = 0; return; }
    (void)DMSMTurnSettling();   // (notes when the screen changes shape, for Fit's wait too)
    CGSize scr = [UIScreen mainScreen].bounds.size;
    CFTimeInterval now = CACurrentMediaTime();
    if (CGSizeEqualToSize(scr, lastScreen)) {
        // (the windows as they are placed: not under the App Switcher -- its cards are drawn small --, during a desktop's slide or a transition, or
        //  with the Home Screen in front, where no stage is shown: the records stay as they were)
        if (!turnPending && now - lastSnap >= 1.0 && !(gSidePromptCtx && ![gSidePromptCtx[@"decided"] boolValue]) && !DMSwitcherVisible() && !gMSWSwitching && DMFrontApp() && !DMSMWorkspaceBusy()) { lastSnap = now; DMSMTurnNote(); }
        // (which windows are full screen: looked at as soon as SpringBoard shows another stage object -- another desktop, a window opened, moved or made
        //  full screen by iPadOS's own menu --, else once a second; also right after a turn, once its windows have landed)
        if (!turnPending && !DMSMWorkspaceBusy()) {
            id stage = DMSMTurnShown();
            if (stage != seenStage || now - seenAt >= 1.0) {
                NSDictionary<NSString *, NSSet<NSString *> *> *is = DMSMTurnSeen(stage);
                if (is != seen && ![is isEqual:seen]) { seenBefore = seen; seen = is; seenNewAt = now; }
                seenStage = stage; seenAt = now;
            }
        }
        if (!turnPending && !DMSwitcherVisible() && !gMSWSwitching && !DMSMGestureLive() && !DMSMWorkspaceBusy()) DMSMTurnForgetClosed();   // (also with no app in front: a closed window's records go, 1.8.2.1)
        if (!turnPending) DMSMMinimizedLook();   // (a gone window's minimized mark and picture, 1.8.7.5: also under the App Switcher, DMSMMinimizedLook)
        // (every window's place while its app runs -- also under the App Switcher, only reading -- and the windows that closed leave their app its
        //  place, with nothing moving: SMClosedPlace.h. Its own look, whether or not the turn has notes: that one returns at once without them)
        if (!turnPending) DMSMSeenLook(NO);
        if (!turnPending && !DMSwitcherVisible() && !gMSWSwitching && !DMSMGestureLive() && !DMSMWorkspaceBusy()) DMSMClosedLook(nil);
        return;
    }
    BOOL first = CGSizeEqualToSize(lastScreen, CGSizeZero);
    lastScreen = scr;
    lastSnap = now + 1.5;   // (no new note until the turn has settled)
    if (first) return;
    DM_FEATURE_MARK("sm-turn-relayout");
    BOOL roomWait = DMDockRoomChangedSinceSave();   // (a turn while the windows wait for the Dock's room: it places them for the room as it is, and that ends the wait. 1.8.4.1 item 8)
    NSDictionary<NSString *, NSString *> *layouts = [DMSMRoomWaitMerged(DMSMTurnLayouts()) copy];   // (the shape before the turn: kept until the body has run)
    NSDictionary<NSString *, NSDictionary *> *places = [gSMTurnFrames copy] ?: @{};
    // (an answer newer than 0.3 s belongs to this turn: SpringBoard may have laid its windows out for the new shape before the screen's size said so)
    NSDictionary<NSString *, NSSet<NSString *> *> *wasSeen = now - seenNewAt < 0.3 ? seenBefore : seen;
#if DEBUG
    DMLog([NSString stringWithFormat:@"[sm] the iPad turns: full screen before it %@ (that answer %.2f s old)", [wasSeen[@"full"] allObjects], now - seenNewAt]);
#endif
    turnPending = YES;
    unsigned gen = ++turnGen;   // (only this turn's body ends the wait: a body left by a second turn must not end the second one's)
    __block void (^relayout)(int) = nil;
    __block int spotWaits = 0;   // (half seconds waited for Spotlight to go, and then for its transition: DMSMSpotlightHolds; ten minutes at most)
    void (^body)(int) = ^(int tries) {   // (after the turn and the Dock have settled; not inside Stage Manager's own turn, DMSMTurnSettling)
        if (!DMSMEngine() || !CGSizeEqualToSize([UIScreen mainScreen].bounds.size, scr)) { relayout = nil; if (gen == turnGen) turnPending = NO; return; }   // (turned again: that turn's own)
        if ((DMSMSpotlightHolds() || (spotWaits && DMSMWorkspaceBusy())) && spotWaits < 1200) {
            if (!spotWaits++) DMLog(@"[sm] the iPad turned while Spotlight is up over the windows: they go back into their layouts once it is gone");
            void (^again)(int) = relayout; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (again) again(tries); });
            return;
        }
        if (DMSMTurnSettling() && tries < 10) { void (^again)(int) = relayout; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (again) again(tries + 1); }); return; }
        relayout = nil;
        if (gen == turnGen) { turnPending = NO; lastSnap = CACurrentMediaTime() + 1.5; }   // (noted again once the windows below have landed)
        (void)DMUsableArea();
        NSString *shape = DMSMShapeKey(scr);
        NSMutableDictionary<NSString *, NSValue *> *frames = [DMSMTurnFramesNow() mutableCopy];
        BOOL elsewhere = DMSMTurnElsewhere();
        if (elsewhere) gSMIPadDesktopScope++;   // (until the end of this body: the stage it places is the iPad's)
        // (a window the turn cut to full screen is one of the windows to place: as large as the screen now. Only in the stage that is placed below, and
        //  only while the iPad shows it)
        id shown = DMSMTurnShown();
        NSSet<NSString *> *cut = DMSMTurnCutToFull(shown && [shown isEqual:DMSMWorkingStage()] ? DMSMTurnSeen(shown) : nil, wasSeen, layouts, places);
        for (NSString *b in cut) frames[b] = [NSValue valueWithCGRect:CGRectMake(0, -kSMBarH, scr.width, scr.height + kSMBarH)];
        if (cut.count) {
            DM_FEATURE_MARK("sm-turn-cut-to-full");
            DMLog([NSString stringWithFormat:@"[sm] the iPad turned: SpringBoard made %@ full screen by its size alone -- a window again", [cut.allObjects componentsJoinedByString:@", "]]);
        }
        NSMutableDictionary *put = [NSMutableDictionary dictionary];
        NSUInteger tiled = 0; for (NSString *b in gSMFitSlots) if (![gSMFreeWindows containsObject:b]) tiled++;
        BOOL fitRetiles = DMFitEnabled() && tiled >= 2;   // (Fit to Window lays its tiles out again itself, DMSMFitTick)
        for (NSString *b in frames) if (layouts[b] && (!(fitRetiles && gSMFitSlots[b]) || [cut containsObject:b])) put[b] = layouts[b];   // (Fit knows no full-screen window: one that was cut goes back from here)
        // (the windows that move go in ONE request for the whole stage, with the layouts, which keeps the newest window in front. Asked for one by one, each became
        //  the stage's frontmost -- DMSMRequestWindow marks the window it names: the cause of the Dock Position bug fixed in 1.8.4. 1.8.4.1 item 14)
        NSMutableDictionary<NSString *, id> *allPlaces = [put mutableCopy];
        NSMutableSet<NSString *> *movedByTurn = [NSMutableSet set];
        CGRect area = DMSMUsableAreaForIdentity(nil, NULL);   // (the iPad's desktop as Stage Manager's stage area has it: under the menu bar at 24)
        NSMutableArray<NSString *> *back = [NSMutableArray array], *behind = [NSMutableArray array];
        for (NSString *b in frames) {
            if (layouts[b] || (![cut containsObject:b] && fitRetiles && DMSMKeyLookup(gSMFitSlots, b) && !DMSMKeySetHas(gSMFreeWindows, b))) continue;   // (a Fit tile: Fit's own)
            CGRect f = frames[b].CGRectValue;   // (the whole window: our title bar and the card below it)
            if (![cut containsObject:b] && CGRectEqualToRect(CGRectIntegral(f), CGRectIntegral(CGRectMake(0, -kSMBarH, scr.width, scr.height + kSMBarH)))) continue;   // (full screen)
            // (a window the user put behind the Dock -- gSMBehindDock, recorded at the drag's end -- is kept inside the screen down to its bottom edge, as
            //  its stage area and every fit have it, DMSMCardDesk; any other window above the Dock. Kept above it, a window put back where it was in this
            //  shape came back lifted out from under the Dock: 601..1024 -> 525..948, A12Z 18.5, the 1.8.7.3 device check)
            BOOL userBehind = DMSMKeySetHas(gSMBehindDock, b);
            CGRect desk = userBehind && scr.height > CGRectGetMaxY(area) ? CGRectMake(CGRectGetMinX(area), CGRectGetMinY(area), CGRectGetWidth(area), scr.height - CGRectGetMinY(area)) : area;
            if (userBehind) [behind addObject:b];
            NSValue *was = places[b][shape];
            int why = MSBDTurnNone;
            CGRect t = MSBDTurnPlaceFor(CGRectNull, was ? was.CGRectValue : CGRectNull, CGRectNull, &why);   // (in proportion: Stage Manager's own)
            if (why == MSBDTurnRemembered) {
                if (!gSMTurnPlaced) gSMTurnPlaced = [NSMutableDictionary dictionary];
                if (fabs(t.origin.x - f.origin.x) < 1.0 && fabs(t.origin.y - f.origin.y) < 1.0 && fabs(t.size.width - f.size.width) < 1.0 && fabs(t.size.height - f.size.height) < 1.0) { gSMTurnPlaced[b] = [NSValue valueWithCGRect:f]; continue; }
                f = t; [back addObject:[NSString stringWithFormat:@"%@ %@", DMSMKeyText(b), NSStringFromCGRect(t)]];
            } else if (CGRectContainsRect(CGRectInset(desk, -1.0, -1.0), f)) continue;
            CGFloat w = MIN(f.size.width, desk.size.width), h = MIN(f.size.height, desk.size.height);
            CGFloat x = MIN(MAX(f.origin.x, CGRectGetMinX(desk)), CGRectGetMaxX(desk) - w), y = MIN(MAX(f.origin.y, CGRectGetMinY(desk)), CGRectGetMaxY(desk) - h);
            if (why == MSBDTurnRemembered) gSMTurnPlaced[b] = [NSValue valueWithCGRect:CGRectMake(x, y, w, h)];   // (1.7.5 item 14: in no layout while it stays there)
            allPlaces[b] = [NSValue valueWithCGRect:CGRectMake(x, y, w, h)];   // (the whole window, our title bar included)
            [movedByTurn addObject:b];   // (the user's place on iPadOS 17 and later, as a move by hand has it: DMSMAttrPlacedByUser; and its behind-the-Dock mark stays)
        }
        BOOL placed = !allPlaces.count || DMSMApplyPlacesMarkedIn(allPlaces, DMSMWorkingStage(), movedByTurn);   // (refused: the wait for the Dock's room stays, review 1.8.4.1 pass 2 L2)
        if (back.count) DM_FEATURE_MARK("sm-turn-remembered-place");
        DMLog([NSString stringWithFormat:@"[sm] the iPad turned: windows back in their layouts %@, back where they were in this shape: %@; the others kept inside the desktop", put, back.count ? [back componentsJoinedByString:@", "] : @"none"]);
        if (behind.count) {   // (the windows the user left behind the Dock: their place and their mark kept)
            NSMutableArray<NSString *> *where = [NSMutableArray array];
            for (NSString *b in behind) [where addObject:[NSString stringWithFormat:@"%@ %@", DMSMKeyText(b), NSStringFromCGRect([(NSValue *)(allPlaces[b] ?: frames[b]) CGRectValue])]];
            DMLog([NSString stringWithFormat:@"[sm] the iPad turned: behind the Dock as the user left them (down to the screen's bottom): %@", [where componentsJoinedByString:@", "]]);
        }
        DMSMFitHiddenStages(frames.count ? DMSMWorkingStage() : nil, layouts, places);   // (and every stage not on screen, in the model)
        if (elsewhere) gSMIPadDesktopScope--;
        if (placed && roomWait && frames.count && DMDockRoomChangedSinceSave()) { DMSMRoomWaitLift(); DMSMStateWrite(); DMLog(@"[autohide] a turn placed the windows for the Dock's room as it is: the wait is over"); }
    };
    relayout = body;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.9 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (relayout) relayout(0); });
}
static void DMWatchDockChanges(void) {
    static BOOL registered = NO;
    if (!registered) {   // (the Dock's size and gap settings: Dock.x posts this on every change)
        registered = YES;
        int token;
        notify_register_dispatch("com.besiktasliseba.dockmagnification/prefsChanged", &token, dispatch_get_main_queue(), ^(int t) {
            DMDockAutoHideSyncSM(@"the Dock's settings changed");   // (Automatically Hide and Show the Dock: Stage Manager's own tick follows ours)
            DMDockChangedRelayout(@"Dock settings");
        });
        // (1.8.7: a display's own Dock settings -- the layer's cache read first, as the order of two observers is not known; a display coming or going is
        //  asked again)
        int dtoken;
        notify_register_dispatch(MSBD_DISP_NOTIFY, &dtoken, dispatch_get_main_queue(), ^(int t) { DMDispReload(); DMDockAutoHideDisplaysFollow(DMDockAutoHideStoredOn(), @"a display's Dock settings"); });
        for (NSString *n in @[UIScreenDidConnectNotification, UIScreenDidDisconnectNotification])
            [[NSNotificationCenter defaultCenter] addObserverForName:n object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *note) { DMDockAutoHideForgetDisplays(); }];
    }
    static NSInteger lastCount = -1;
    id mgr = DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager");
    id root = DMCall(DMCall(mgr, @"iconModel"), @"rootFolder");
    id dock = [root respondsToSelector:NSSelectorFromString(@"dock")] ? DMCall(root, @"dock") : nil;
    NSArray *icons = [dock respondsToSelector:NSSelectorFromString(@"icons")] ? DMCall(dock, @"icons") : nil;
    if (![icons isKindOfClass:[NSArray class]]) return;
    NSInteger n = (NSInteger)icons.count;
    if (lastCount >= 0 && n != lastCount) DMDockChangedRelayout([NSString stringWithFormat:@"%ld -> %ld apps", (long)lastCount, (long)n]);
    lastCount = n;
}

// ==== Zetsu window styling: the same macOS-window look as MilkyWay's, ported over ====
// Zetsu's own title bar (ZetsuMenu) and bottom bar (ZetsuToolbar) come tinted per app (blue for some apps, cream for others -- seen live,
// not a guess) instead of a plain dark/light system bar, and its 4 buttons (close/mini/rotate/kill, confirmed via classearch on a live
// instance) are plain icon buttons, not traffic lights. This gives it the same rounded window, hairline border, neutral title-bar colour and
// red/yellow dots that MilkyWay's own windows already have (DMRestyleWindowButtons above). Zetsu's 4 actions do not map onto exactly 3
// lights the way MilkyWay's close/min/max do: close_menu and mini_menu are the two that read as "close" and "minimize", so those get the red
// and yellow dots (the same colours/behaviour as everywhere else in this file); rotate_menu and killapp_menu are left as plain buttons --
// forcing a fake green "maximize" onto an action that does not mean that would be more confusing than leaving it alone, not less. Purely
// cosmetic + one behaviour change (red re-targeted to our own force quit, matching MilkyWay's own red button): no alloc/init of anything
// Zetsu owns, only styling and retargeting buttons it already created.
static const void *kZetsuDotKey = &kZetsuDotKey, *kZetsuRedKey = &kZetsuRedKey;
static void DMRestyleZetsuWindow(UIWindow *w) {
    BOOL darkStyle = DMSystemInterfaceStyle() == UIUserInterfaceStyleDark;
    UIColor *barColor = darkStyle ? [UIColor colorWithWhite:0.19 alpha:1.0] : [UIColor colorWithWhite:0.91 alpha:1.0];
    w.layer.cornerRadius = kMilkyWayCorner;
    w.layer.cornerCurve = kCACornerCurveContinuous;
    if (!MSBDGenieFlies(w)) w.layer.masksToBounds = YES;   // (not cut off on its way into the Dock)
    w.layer.borderWidth = 0.5;
    w.layer.borderColor = (darkStyle ? [UIColor colorWithWhite:1.0 alpha:0.16] : [UIColor colorWithWhite:0.0 alpha:0.14]).CGColor;
    id appCtl = nil; @try { appCtl = [w valueForKey:@"ZetsuApp"]; } @catch (id e) {}
    UIView *menu = nil, *toolbar = nil;
    @try { menu = [appCtl valueForKey:@"menu"]; toolbar = [appCtl valueForKey:@"toolbar"]; } @catch (id e) {}
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[zetsu-style] restyle: window %@ appCtl %@ menu %@ toolbar %@", w, appCtl, menu, toolbar]);
    if ([menu isKindOfClass:[UIView class]]) menu.backgroundColor = barColor;
    // Zetsu's own long-press menu on its title bar ("Options": Split Mode, a scale slider) is taken off. It duplicates or fights our window controls
    // (Fit, sizes, the Window menu), and it cannot be made safe from outside: when Zetsu closes a window (its app quit or crashed, or its own close)
    // with that menu up, it takes the menu's views out of the window BEFORE replacing the window's root view controller, so UIKit's dismissal found
    // no window (the iPad 2 00:50 Safe Mode; reproduced 2026-09-25 02:56 by quitting Safari with the menu up -- only PreviewTargetGuard saved it).
    // Only the interaction object is removed from Zetsu's view (nothing of Zetsu's is hooked or called); the title bar's tap still works.
    if ([menu isKindOfClass:[UIView class]] && !DMTestFlag("/tmp/msb-zetsu-keepmenu")) {
        for (id<UIInteraction> i in [menu.interactions copy]) {
            if (![(NSObject *)i isKindOfClass:[UIContextMenuInteraction class]]) continue;
            [menu removeInteraction:i];
            static int told = 0; if (told++ < 10) DMLog([NSString stringWithFormat:@"[zetsu-style] %@: Zetsu's title-bar long-press menu taken off", DMZetsuWindowBundle(w)]);
        }
    }
    if (![toolbar isKindOfClass:[UIView class]]) return;
    toolbar.backgroundColor = barColor;
    NSString *bundleID = nil;
    @try { bundleID = [w valueForKey:@"_app_id"]; } @catch (id e) {}
    NSArray *names = @[@"close_menu", @"mini_menu"];
    NSMutableArray *zButtons = [NSMutableArray array], *zDots = [NSMutableArray array];
    for (int i = 0; i < 2; i++) {
        UIButton *b = nil;
        @try { b = [toolbar valueForKey:names[i]]; } @catch (id e) {}
        if (![b isKindOfClass:[UIButton class]]) continue;
        UIImageView *existingGlyph = nil;
        for (UIView *sub in b.subviews) if ([sub isKindOfClass:[UIImageView class]]) existingGlyph = (UIImageView *)sub;
        if (existingGlyph) existingGlyph.hidden = YES;   // Zetsu's own glyph stays in the view (in case restyling is ever turned off), just hidden under our dot
        UIView *dot = objc_getAssociatedObject(b, kZetsuDotKey);
        if (!dot) {
            dot = DMMakeLightDot(i, NO, NULL);
            dot.userInteractionEnabled = NO;
            [b addSubview:dot];
            objc_setAssociatedObject(b, kZetsuDotKey, dot, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        if (i == 0 && !objc_getAssociatedObject(b, kZetsuRedKey) && bundleID.length) {   // red = force quit, same convention as MilkyWay's red button
            objc_setAssociatedObject(b, kZetsuRedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            [b removeTarget:nil action:NULL forControlEvents:UIControlEventTouchUpInside];
            NSString *bid = bundleID;
            [b addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMForceQuitBundle(bid); }] forControlEvents:UIControlEventTouchUpInside];
        }
        dot.center = CGPointMake(b.bounds.size.width / 2.0, b.bounds.size.height / 2.0);
        [b bringSubviewToFront:dot];
        [zButtons addObject:b]; [zDots addObject:dot];
    }
    if (zButtons.count) {   // (grey on an inactive window, symbols on hover or press)
        NSString *zBid = bundleID;
        DMLightGroupAttach(((UIView *)zButtons.firstObject).superview, zButtons, zDots, zBid.length ? ^NSString *{ return zBid; } : nil);
    }
}
// Applies the restyle whenever a Zetsu window is created or its content updates (both real, existing ZetsuAppController methods, confirmed
// via methsearch on a live instance) -- runs on the window the controller already owns, never alloc/inits anything of Zetsu's.
// Same lazy-class problem as MilkyWay/Aerial (see DMTryHookMilkyWay below, and EthernetFix.x's own writeup of the identical issue):
// ZetsuAppController is not necessarily registered yet at THIS dylib's %ctor time (Zetsu's own dylib may still be loading), so a plain
// %hook here would %init against a class that does not exist yet and silently hook nothing, forever. Fixed with the same named-group +
// poll pattern as MilkyWay's own hook (DMTryHookZetsu below installs it once the class exists) -- confirmed the group itself now installs
// correctly (logged live). What did NOT work, tried first: hooking ZetsuAppController's own -viewDidLoad/-update -- neither ever fired
// even after a real window opened and the group was confirmed installed, meaning Zetsu's real window-creation path does not go through
// the standard UIViewController -loadView/-viewDidLoad machinery at all (its content is built and assigned directly, self.view is
// apparently never actually touched by Zetsu's own code). Switched to the same technique already proven for AerialStage elsewhere in
// this file: -didAddSubview: on the WINDOW itself, a plain UIView/UIWindow method guaranteed to fire whenever ANY subview is added by
// anyone, Zetsu's own internal construction included -- does not depend on Zetsu using any particular lifecycle convention.
// Mac Switcher desktops: a window of another desktop stays hidden whoever asks to show it -- Zetsu shows a window it built once its app has
// started and a window it raises; MilkyWay4 shows its windows itself too -- the way Aerial 3.0's -layoutSubviews hook and Aerial 5.0's pre-commit
// catcher keep an away stage hidden. Only DMMSWApply shows an away window again, after taking its away mark off. (The engines' -setHidden: hooks.)
static BOOL DMMSWKeepAwayHidden(UIView *v, BOOL hidden) {
    if (hidden || ![objc_getAssociatedObject(v, kMSWAwayKey) boolValue]) return hidden;
    static NSUInteger told = 0;
    if (told < 30) { told++; DMLog([NSString stringWithFormat:@"[macswitcher] %@'s window was to be shown while on another desktop: kept hidden", DMStageBundle(v) ?: @"?"]); }
    return YES;
}
%group ZetsuStyle
@interface ZetsuWindow : UIWindow
@end
%hook ZetsuWindow
- (void)setHidden:(BOOL)hidden {
    %orig(DMMSWKeepAwayHidden((UIView *)self, hidden));
}
- (void)didAddSubview:(UIView *)subview {
    %orig;
    // Only a DIRECT subview of the window triggers this (its own root content view, added once) -- the menu/toolbar this actually styles
    // are nested deeper (window > root view > stack view > menu/host/toolbar) and may not be wired up on the window's own `ZetsuApp` ivar
    // yet at this exact moment, so one immediate try plus a couple of short delayed retries (same shape as DMEnlargeNewWindow's own
    // retry below, for the identical "the real content isn't fully assembled the instant a window/subview first appears" reason).
    __weak UIWindow *weakSelf = (UIWindow *)self;
    DMRestyleZetsuWindow((UIWindow *)self);
    DMZetsuAdopt((UIWindow *)self);   // Zetsu is the window engine: size, place and front order right away, before its default size is ever seen
    for (NSNumber *ms in @[@100, @300, @700]) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(ms.intValue * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ UIWindow *w = weakSelf; if (w) { DMRestyleZetsuWindow(w); DMZetsuAdopt(w); } });
}
%end
%end   // ZetsuStyle group
// The system's Light / Dark appearance, followed by every engine's window chrome at once (1.8.9.8). Each engine's chrome takes its light or dark
// in its own pass: Zetsu's title and bottom bars and hairline edge when the window is built (DMRestyleZetsuWindow, from -didAddSubview:),
// MilkyWay4's buttons and edge and Aerial 3's stage at their window's layout (DMRestyleWindowButtons, DMStyleStage), Aerial 5's at its theme
// tick (DMAerial5ThemeIfChanged, which already follows). So a switch in Control Center or Settings reached an open Zetsu window only when it was
// built again -- after a respring (iPadOS 18.5: the windows' bars kept the old colour while everything else changed) -- and a MilkyWay4 or Aerial 3
// window only at its next layout. Every tick (the watcher's, screen on) the appearance is looked at; when it changed, each engine's own pass runs
// again on its windows, the hidden and minimized ones too: the same functions, nothing new of the engines' touched.
static UIUserInterfaceStyle gDMEngineStyleSeen = UIUserInterfaceStyleUnspecified;
static void DMEngineStyleWatch(void) {
    UIUserInterfaceStyle now = DMSystemInterfaceStyle();
    if (now == gDMEngineStyleSeen) return;
    BOOL first = gDMEngineStyleSeen == UIUserInterfaceStyleUnspecified;
    gDMEngineStyleSeen = now;
    if (first) return;   // (the first look: what is open was built in this appearance)
    NSUInteger zetsu = 0, stages = 0;
    if (DMZetsuInstalled()) for (UIWindow *w in DMZetsuAllWindows()) { DMRestyleZetsuWindow(w); zetsu++; }
    for (UIView *v in DMAerialStagesAll()) { [v setNeedsLayout]; stages++; }   // (MilkyWay4's and Aerial 3's passes run at their layout)
    DMLog([NSString stringWithFormat:@"[style] appearance now %@: %lu Zetsu windows restyled, %lu windows laid out again", now == UIUserInterfaceStyleDark ? @"dark" : @"light",
           (unsigned long)zetsu, (unsigned long)stages]);
}
static BOOL gZetsuHooked = NO;
// Zetsu's own items in the app icons' Haptic Touch menus ("Window" and "Split View") are taken out while Zetsu is our engine: opening an app in a
// window is ours (Open Apps as Windows, the Window menu, the Dock), and it goes through Zetsu's in-process "ZetsuSwitcher" notification
// (DMZetsuLaunch), never through these items. Zetsu puts them straight into the menu (they are UIActions, not shortcut items), so they are
// recognised by where their handler's code lives (Zetsu.dylib; checked live with iconmenu_ on the iPad 2), which works in every language.
// The menu's action provider is wrapped, on SpringBoard's own configuration object. This hook is installed only after Zetsu's (Zetsu.dylib
// loads after ours), so it wraps Zetsu's. With another engine nothing is removed.
// For a full-screen-only app (DMAppNeedsFullScreen), the window items the other engines put there (their handlers live in Aerial's or MilkyWay's
// dylib) are shown greyed out instead: that app never opens in a window.
static const char *DMMenuActionImage(UIMenuElement *el) {   // the file name of the image the action's handler code lives in ("Zetsu.dylib"), or NULL
    if (![el isKindOfClass:[UIAction class]]) return NULL;
    id h = nil; @try { h = [el valueForKey:@"handler"]; } @catch (id e) {}
    if (!h) return NULL;
    struct { void *isa; int flags; int reserved; void *invoke; } *blk = (__bridge void *)h;
    Dl_info di;
    if (!blk->invoke || !dladdr(blk->invoke, &di) || !di.dli_fname) return NULL;
    const char *slash = strrchr(di.dli_fname, '/');
    return slash ? slash + 1 : di.dli_fname;
}
static UIMenu *DMMenuEngineItems(UIMenu *m, BOOL dropZetsu, BOOL greyEngines) {
    NSMutableArray<UIMenuElement *> *kept = [NSMutableArray array];
    BOOL changed = NO;
    for (UIMenuElement *el in m.children) {
        if ([el isKindOfClass:[UIMenu class]]) {
            UIMenu *sub = DMMenuEngineItems((UIMenu *)el, dropZetsu, greyEngines);
            if (sub != el) changed = YES;
            if (sub.children.count || !((UIMenu *)el).children.count) [kept addObject:sub]; else changed = YES;   // (a group left empty goes)
            continue;
        }
        const char *img = DMMenuActionImage(el);
        BOOL zetsu = img && strcmp(img, "Zetsu.dylib") == 0;
        BOOL engine = img && (zetsu || strncmp(img, "Aerial", 6) == 0 || strncmp(img, "MilkyWay", 8) == 0);
        if (zetsu && dropZetsu) { changed = YES; continue; }
        if (engine && greyEngines && !(((UIAction *)el).attributes & UIMenuElementAttributesDisabled)) {
            UIAction *a = [(UIAction *)el copy];
            a.attributes |= UIMenuElementAttributesDisabled;
            [kept addObject:a]; changed = YES; continue;
        }
        [kept addObject:el];
    }
    return changed ? [m menuByReplacingChildren:kept] : m;
}
static const void *kZetsuMenuWrappedKey = &kZetsuMenuWrappedKey;
static CFTimeInterval gCtxAskedAt = 0;   // (debug: when the last icon menu was asked for, for [ctxperf])
#if DEBUG
#endif
#include "MilkyWayRow.h"   // (MilkyWay4's Launch As Window row, by where it works: plain Foundation, Mac test tools/test-milkywayrow.sh)
static NSString *DMIconViewApp(id iconView);   // (below, with the icon tap: the app an icon view stands for)
%group ZetsuIconItems
%hook SBIconView
- (id)contextMenuInteraction:(id)interaction configurationForMenuAtLocation:(CGPoint)location {
    CFTimeInterval t0 = CACurrentMediaTime();
    id cfg = %orig;
    if (DMTestFlag("/tmp/macstatusbar-debug")) { gCtxAskedAt = t0; DMLog([NSString stringWithFormat:@"[ctxperf] menu asked (the configuration took %.0f ms)", (CACurrentMediaTime() - t0) * 1000.0]); }
    BOOL dropZetsu = DMActiveEngine() == DMEngineZetsu && !DMTestFlag("/tmp/msb-zetsu-keepitems");
    NSString *bid = nil; @try { bid = [[self valueForKey:@"icon"] valueForKey:@"applicationBundleID"]; } @catch (id e) {}
    BOOL greyEngines = [bid isKindOfClass:[NSString class]] && DMAppNeedsFullScreen(bid);
    id folder = DMFFMenuFolder((UIView *)self);   // (a Home Screen folder: its Finder menu row, 1.7.9)
    if (!cfg || (!dropZetsu && !greyEngines && !folder) || objc_getAssociatedObject(cfg, kZetsuMenuWrappedKey)) return cfg;
    UIContextMenuActionProvider provider = nil; @try { provider = [cfg valueForKey:@"actionProvider"]; } @catch (id e) {}
    if (!provider) return cfg;
    __weak id weakFolder = folder;
#if DEBUG
    __weak UIView *weakView = (UIView *)self;
#endif
    UIContextMenuActionProvider wrapped = ^UIMenu *(NSArray<UIMenuElement *> *suggested) {
        UIMenu *m = provider(suggested);
        if (m && (dropZetsu || greyEngines)) m = DMMenuEngineItems(m, dropZetsu, greyEngines);
#if DEBUG
        DMFFDebugMenu(m, weakView);   // (ffmenu: the next menu's tree, as SpringBoard made it)
#endif
        id f = weakFolder;
        if (m && f) { @try { m = DMFFMenuWithRow(m, f); } @catch (id e) {} }
        return m;
    };
    @try { [cfg setValue:wrapped forKey:@"actionProvider"]; objc_setAssociatedObject(cfg, kZetsuMenuWrappedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC); } @catch (id e) {}
    return cfg;
}
// MilkyWay4's "Launch As Window" row while it is our engine: kept where it opens a window, gone where it doesn't, and gone for an app that has a
// window already -- here, on another desktop or minimized: MilkyWay4 made a second one (MilkyWayRow.h DMMilkyRowKept). Here, on the list both menu
// styles are built from, so the Mac look and iPadOS's show the same rows. (debug: /tmp/msb-mw-keeprow keeps it everywhere, to compare)
- (NSArray *)effectiveApplicationShortcutItems {
    NSArray *items = %orig;
    if (DMActiveEngine() != DMEngineMilkyWay) return items;
    id location = DMCall(self, @"location");
    NSString *app = DMIconViewApp(self);
    BOOL hasWindow = app.length && DMFindMilkyWayWindow(app) != nil;
    NSArray *kept = DMMilkyRowKept(location, hasWindow) || DMTestFlag("/tmp/msb-mw-keeprow") ? items : DMMilkyRowsWithoutLaunch(items);
    if (hasWindow && kept != items) DM_FEATURE_MARK("mw-row-app-has-window");
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[mwrow] %@ at %@ (%@ %@): %lu rows -> %lu", NSStringFromClass([self class]), location, app ?: @"?", hasWindow ? @"has a window" : @"no window", (unsigned long)[items count], (unsigned long)[kept count]]);
    return kept;
}
%end
%end
static void DMInstallIconMenuFilter(void) {   // (3 s after SpringBoard starts, so it wraps the engines' own hooks of this method)
    static BOOL done; if (done) return; done = YES;
    %init(ZetsuIconItems);
}
// The Settings shrink (see DMZetsuFixBeforeCommit): Zetsu re-scales a window's app picture from a tight loop -- after a touch in the window it asks
// SpringBoard to launch the app every ~15 ms for about a quarter of a second, and each round sends the full-screen frame and sets the picture's view
// (a plain UIView under ZetsuHost, sometimes a new one) back to 768 x 1024 scaled into the window. SpringBoard's own scene updates in that loop commit
// Core Animation transactions of their own, so a fix made at the next commit could come one commit too late. So the picture's view is given a
// subclass (no ivars: only these setters) the moment it is added under a ZetsuHost, and while its window is flexed a scale or a full-screen size
// is simply not taken: the view keeps the window's size, 1:1. Unflexed windows (and every other view) behave exactly as before.
// Kill switch: /tmp/msb-zetsu-nocontentlock.
@interface DMZetsuContentView : UIView
@end
static BOOL DMZetsuContentFlexed(UIView *v, CGSize *hostSize) {
    UIView *host = v.superview;
    UIWindow *w = host.window;
    if (!host || !w || host.subviews.firstObject != v) return NO;
    NSString *b = DMZetsuWindowBundle(w);
    if (!b.length || !gZetsuFlexFrames[b] || DMStageMinimized(w) || [objc_getAssociatedObject(w, kStageClosingKey) boolValue]) return NO;
    if (DMTestFlag("/tmp/msb-zetsu-nocontentlock")) return NO;
    CGSize hs = host.bounds.size;
    if (hs.width < 20.0 || hs.height < 20.0) return NO;
    if (hostSize) *hostSize = hs;
    return YES;
}
static void DMZetsuContentRefused(UIView *v, NSString *what) {
    static CFTimeInterval lastLog = 0; static int n = 0;
    n++;
    if (CACurrentMediaTime() - lastLog > 10.0 || DMTestFlag("/tmp/msb-zflexlog")) {
        lastLog = CACurrentMediaTime();
        DMLog([NSString stringWithFormat:@"[zflex] %@: Zetsu's %@ of the app picture not taken (the window is flexed; %d so far)", DMZetsuWindowBundle(v.window), what, n]);
    }
}
@implementation DMZetsuContentView
- (void)setTransform:(CGAffineTransform)t {
    if (!CGAffineTransformIsIdentity(t) && DMZetsuContentFlexed(self, NULL)) { DMZetsuContentRefused(self, @"scale"); t = CGAffineTransformIdentity; }
    [super setTransform:t];
}
- (void)setBounds:(CGRect)b {
    CGSize hs;
    if (DMZetsuContentFlexed(self, &hs) && (fabs(b.size.width - hs.width) > 0.5 || fabs(b.size.height - hs.height) > 0.5)) { DMZetsuContentRefused(self, @"full-screen size"); b = CGRectMake(b.origin.x, b.origin.y, hs.width, hs.height); }
    [super setBounds:b];
}
- (void)setCenter:(CGPoint)c {
    CGSize hs;
    if (DMZetsuContentFlexed(self, &hs) && (fabs(c.x - hs.width / 2.0) > 0.5 || fabs(c.y - hs.height / 2.0) > 0.5)) c = CGPointMake(hs.width / 2.0, hs.height / 2.0);
    [super setCenter:c];
}
@end
static void DMZetsuAdoptContent(UIView *host, UIView *v) {
    if (!v || object_getClass(v) != [UIView class] || DMTestFlag("/tmp/msb-zetsu-nocontentlock")) return;   // (only Zetsu's plain picture view; never a view of another class)
    object_setClass(v, [DMZetsuContentView class]);
    CGSize hs;
    if (DMZetsuContentFlexed(v, &hs) && (!CGAffineTransformIsIdentity(v.transform) || fabs(v.bounds.size.width - hs.width) > 0.5 || fabs(v.bounds.size.height - hs.height) > 0.5)) {
        [UIView performWithoutAnimation:^{ v.transform = CGAffineTransformIdentity; v.bounds = CGRectMake(0, 0, hs.width, hs.height); v.center = CGPointMake(hs.width / 2.0, hs.height / 2.0); }];
        DMZetsuContentRefused(v, @"scale (as it was added)");
    }
    if (DMZetsuContentFlexed(v, NULL)) DMZetsuFitLayerHosts(v);
}
%group ZetsuHostContent
@interface ZetsuHost : UIView
@end
%hook ZetsuHost
- (void)didAddSubview:(UIView *)subview {
    %orig;
    @try { DMZetsuAdoptContent((UIView *)self, subview); } @catch (NSException *e) { static int told = 0; if (told++ < 3) DMLog([NSString stringWithFormat:@"[zflex] adopting the app picture view: exception %@", e.reason]); }
}
%end
%end
// The on-screen keyboard in a Zetsu window, moved out the moment Zetsu puts it in (hand test, iPad 2, 2026-09-26: typing in Notes, the
// keyboard kept shrinking, vanishing and coming back, most in portrait). Every touch in a Zetsu window makes Zetsu lay it out again, and each
// time it makes a NEW keyboard host inside the window (clipped to the window: the "shrink"); the 0.2 s tick then moved it out -- up to 0.2 s
// of a cut or missing keyboard per keystroke. Now the host is moved out as soon as it arrives in a ZetsuWindow, before it is drawn; the tick
// stays as the backstop. Same kill switch as the tick (/tmp/msb-zkb-off, inside DMZetsuKeyboardOut).
%group ZetsuKeyboardHost
%hook _UIKeyboardLayerHostView
- (void)didMoveToWindow {
    %orig;
    static BOOL busy = NO;   // (moving it calls this again, for the keyboard window)
    UIWindow *w = ((UIView *)self).window;
    if (busy || !w || ![NSStringFromClass([w class]) isEqualToString:@"ZetsuWindow"]) return;
    busy = YES;
    DMZetsuKeyboardOut(@"at once");
    busy = NO;
}
%end
%end
// The same for Aerial 5.x, where the keyboard host comes into the app's stage in AerialWindow (DMAerialKeyboardOut says why): moved out as it
// arrives, before it is drawn; the keyboard tick (DMPlaceKeyboardPill) stays as the backstop. Installed with the Aerial hooks on every iPadOS (16
// with 5.1 too); no Aerial class is hooked.
%group AerialKeyboardHost
%hook _UIKeyboardLayerHostView
- (void)didMoveToWindow {
    %orig;
    static BOOL busy = NO;   // (moving it calls this again, for Aerial's keyboard window)
    UIWindow *w = ((UIView *)self).window;
    if (busy || !w || ![NSStringFromClass([w class]) isEqualToString:@"AerialWindow"]) return;
    busy = YES;
    DMAerialKeyboardOut(@"at once");
    busy = NO;
}
%end
%end
// iPadOS 15: UIKit places each host of an app's scene at minus the scene's place on the screen (-_adjustHostViewFrameAlignment:, transform and frame; read
// in 15.6.1's UIKitCore): right inside the app's stage, wrong in Aerial's keyboard window, and after the hook above. Seen on the M1 (1090): at each new
// TITLE of the app's scene the bar above the Dock jumped up by the window's top (54 pt) and stood there until the next look, up to 1 s at rest -- about once a
// second in a terminal whose program writes its state into the title, with the Keyboard Button on or off. Put back at once, before it is drawn; the look
// stays as the backstop. Debug /tmp/msb-akbplace-old: as before.
%group AerialKeyboardPlace15
%hook _UISceneLayerHostContainerView
- (void)_adjustHostViewFrameAlignment:(UIView *)host {
    %orig;
    static BOOL busy = NO;
    if (busy || ![host isKindOfClass:objc_getClass("_UIKeyboardLayerHostView")] || ![NSStringFromClass([host.window class]) isEqualToString:@"AerialKeyboardWindow"] || DMTestFlag("/tmp/msb-akbplace-old")) return;
    busy = YES;
    DMAerialKeyboardOut(@"placed");
    busy = NO;
}
%end
%end
// An app's picture that Aerial 5 lets go of while the app's scene lives on (1.9.5): UIKit's view for it (_UISceneLayerHostContainerView) aborts SpringBoard
// in its -dealloc unless it was invalidated before ("Must be invalidated before deallocating", iPadOS 15.6.1: an app opened again while its quit still
// ended, and earlier an app that ended while its window was opening). Aerial leaves that to the scene's own end, which does not come for the app's next
// process. So a picture that gets here still valid is invalidated first, by UIKit's own call, and then freed as usual, as SceneMonitorGuard does for
// FrontBoard's monitor (MSBDWindowCore.x). It acts only where the abort would come. Off switch: /tmp/msb-nohostnet.
%group AerialSceneHostNet
%hook _UISceneLayerHostContainerView
- (void)dealloc {
    static ptrdiff_t off = -2;
    if (off == -2) { Ivar iv = class_getInstanceVariable(objc_getClass("_UISceneLayerHostContainerView"), "_invalidated"); off = iv ? ivar_getOffset(iv) : -1; }
    if (off >= 0 && !*((BOOL *)((uint8_t *)(__bridge void *)self + off)) && !DMTestFlag("/tmp/msb-nohostnet")) {
        DM_FEATURE_MARK("aerial-scene-host-net");
        DMLog(@"[aerial] an app's picture was let go without being invalidated: invalidated first (UIKit would abort)");
        @try { [(id)self performSelector:@selector(invalidate)]; } @catch (id e) {}
    }
    %orig;
}
%end
%end
#define MSBD_ZG_LOG(...) DMLog(__VA_ARGS__)
#include "../common/ZetsuGuard.h"   // (a workaround for Zetsu's own dangling observer, Zetsu as the engine only)
// Zetsu as the engine: the observer Zetsu registers for its own "CloseSwitcherRemoveAlert" notification each time an App Switcher card container
// gets its content is wrapped as it registers (ZetsuGuard.h says why: the block keeps the card unretained, and the next layout transition after the
// card was freed crashed SpringBoard -- iPadOS 15, 13 Oct; iPadOS 17.5, 5 Dec). Every other registration passes untouched. The hook goes in once Zetsu's
// tested build is loaded (the engine can be switched to Zetsu without a respring); it acts only while Zetsu is the engine.
static id (*o_ZGAddBlock)(id, SEL, NSString *, id, NSOperationQueue *, id);
static Class gZGCardClass;   // (SBReusableSnapshotItemContainer, the class Zetsu's block captures)
static id DMZetsuGuardAddBlock(id self, SEL _cmd, NSString *name, id obj, NSOperationQueue *queue, id block) {
    if (block && [name isKindOfClass:[NSString class]] && [name isEqualToString:kMSBDZetsuRemoveAlertNote] && DMActiveEngine() == DMEngineZetsu
        && !DMTestFlag("/tmp/msb-zetsu-noguard")) {   // (debug switch: Zetsu's observer as it is, for A/B runs)
        id wrapped = nil; MSBDZetsuGuardBox *box = nil;
        MSBDZetsuGuardResult r = MSBDZetsuGuardBlock(block, gZGCardClass, kMSBDZetsuImageName, &wrapped, &box);
        DMLog([NSString stringWithFormat:@"[zetsu] its %@ observer registered: %s", name, MSBDZetsuGuardResultText(r)]);
        if (r == kMSBDZGWrapped && wrapped) {
            DM_FEATURE_MARK("zetsu-observer-guard");
            id token = o_ZGAddBlock(self, _cmd, name, obj, queue, wrapped);
            MSBDZetsuGuardRegistered(box, self, token);   // (the token is removed again when its card goes)
            DM_FEATURE_MARK("zetsu-observer-card-detach");
            return token;
        }
    }
    return o_ZGAddBlock(self, _cmd, name, obj, queue, block);
}
static void DMInstallZetsuObserverGuard(void) {
#if MSBD_ZETSU_GUARD_SHIPPED
    static BOOL done = NO;
    if (done || !DMZetsuInstalled()) return;   // (Zetsu not loaded, or an untested build that runs on its own: nothing hooked)
    done = YES;
    Class card = objc_getClass(kMSBDZetsuCardClassName);
    SEL s = @selector(addObserverForName:object:queue:usingBlock:);
    if (!card || !class_getInstanceMethod([NSNotificationCenter class], s)) { DMLog(@"[zetsu] no App Switcher card container class here: no observer guard"); return; }
    gZGCardClass = card;
    MSHookMessageEx([NSNotificationCenter class], s, (IMP)DMZetsuGuardAddBlock, (IMP *)&o_ZGAddBlock);
    DMLog(@"[zetsu] observer guard on (Zetsu's CloseSwitcherRemoveAlert observer runs only while its App Switcher card lives, and goes with it)");
#endif
}
// A window's launch retry that outlives its close (1.7.3 item 11, M1 15.6.1, 31 Oct: Safe Mode on an Aerial -> Zetsu switch). Zetsu opens an app in a
// window from -[ZetsuAppController setHost:]: a block run a moment later asks for the app (-[ZetsuSceneUtils getAppWithId:...], which launches it:
// our "[zetsu] launch call ... caller +0x371f8" lines) and, while the app is not there yet, calls -setHost: again -- every ~0.25 s, holding the
// controller. -CloseAppWindow: (Zetsu's own close, which ours and the 6 s rescue call) takes the window down but does not stop that chain. Settings
// never came up in its window, the rescue closed it at 18.85 and opened Settings full screen, and the closed controller went on asking for 7 s;
// when Settings was finally there (26.07) the block went on as for a new window -- it began observing the scene's layer manager and made a new
// scene monitor -- and then the controller was freed with both: FrontBoard's monitor assert, or (with our guard, SceneMonitorGuard) a KVO
// notification to the freed controller. So a controller is marked when its close runs, and its -setHost: does nothing from then on: the chain ends at
// its next turn and the controller goes with nothing registered. (A turn already queued at the close can still go through once if the app is there
// by then: SceneMonitorGuard's owner cleanup covers that.) Zetsu 1.6.6 (a tested build), the two methods checked by type first.
// 1.7.4 item 18 (1.7.3 R1, M1: App Store closed 1.05 s into its launch retry, reopened 0.25 s later: no window, the app running): Zetsu can reopen
// an app in the very window and controller it is still closing, and the mark blocked every -setHost: of that reopen. So the mark keeps when the
// close ran, and a -setHost: within a second of Zetsu being asked for that app's window again (DMZetsuLaunch, gZetsuAskedAt), the ask made 0.5 s
// or more after the close, is the reopen: the mark goes and it runs (ZetsuReopen.h MSBDZetsuReusesClosed). An ask sooner -- after a close Zetsu
// made itself, which has no item 16 wait -- let the controller's own pending retry turn through as a "reopen", the case above (1.7.4 review).
// (The reopen itself first waits for the closed controller to go, item 16 -- on the M1, 15.6.1 / Zetsu 1.6.6, that alone brought the window back
// at 0.25 s: Zetsu built nothing while the closed controller lived, it did not reuse it. This is for a Zetsu that does.)
static const void *kZetsuCtlClosedKey = &kZetsuCtlClosedKey;   // (when its close ran)
%group ZetsuRetryStop
%hook ZetsuAppController
- (void)CloseAppWindow:(BOOL)kill {
    objc_setAssociatedObject(self, kZetsuCtlClosedKey, @(CACurrentMediaTime()), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    %orig;
}
- (void)setHost:(float)ratio {
    NSNumber *closedAt = objc_getAssociatedObject(self, kZetsuCtlClosedKey);
    if (closedAt) {
        NSString *app = nil; @try { app = [(id)self valueForKey:@"app_id"]; } @catch (id e) {}
        NSNumber *asked = [app isKindOfClass:[NSString class]] ? gZetsuAskedAt[app] : nil;
        if (MSBDZetsuReusesClosed(asked != nil, asked.doubleValue, closedAt.doubleValue, CACurrentMediaTime()) && !DMTestFlag("/tmp/msb-zetsu-noreuse")) {   // (as Zetsu takes that ask; debug switch: as before 1.7.4)
            objc_setAssociatedObject(self, kZetsuCtlClosedKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            DM_FEATURE_MARK("zetsu-reopen-same-controller");
            DMLog([NSString stringWithFormat:@"[zetsu] %@: Zetsu reopens it in the window it was closing (asked %.0f ms after the close): a window again", app, (asked.doubleValue - closedAt.doubleValue) * 1000.0]);
            %orig;
            return;
        }
        DM_FEATURE_MARK("zetsu-closed-retry-stop");
        static int told = 0;
        if (told < 20) { told++; NSString *b = nil; @try { b = [(id)self valueForKey:@"app_id"]; } @catch (id e) {} DMLog([NSString stringWithFormat:@"[zetsu] %@: its window was closed -- Zetsu's launch retry for it stops here (nothing observed, no scene monitor made)", b ?: @"?"]); }
        return;
    }
    %orig;
}
%end
%end
static void DMZetsuStopClosedRetry(void) {
    if (!DMZetsuInstalled()) return;   // (an untested Zetsu build runs on its own)
    Class c = objc_getClass("ZetsuAppController");
    Method close = c ? class_getInstanceMethod(c, NSSelectorFromString(@"CloseAppWindow:")) : NULL, host = c ? class_getInstanceMethod(c, NSSelectorFromString(@"setHost:")) : NULL;
    const char *ce = close ? method_getTypeEncoding(close) : NULL, *he = host ? method_getTypeEncoding(host) : NULL;
    if (!ce || !he || strcmp(ce, "v20@0:8B16") || strcmp(he, "v20@0:8f16") || DMTestFlag("/tmp/msb-zetsu-noretrystop")) {
        DMLog([NSString stringWithFormat:@"[zetsu] its window controller is not as expected here (%s / %s): a closed window's launch retry is left to Zetsu", ce ?: "-", he ?: "-"]);
        return;
    }
    %init(ZetsuRetryStop);
    DMLog(@"[zetsu] a closed window's launch retry stops at its next turn (ZetsuAppController -CloseAppWindow: / -setHost:)");
}
static void DMInstallAppExitForget(void);   // (with the Aerial hooks: an app that quits forgets where its window was, every engine)
MSBD_INTERNAL void DMTryHookZetsu(int attempt) {
    if (gZetsuHooked) return;
    if (objc_getClass("ZetsuWindow")) {
        gZetsuHooked = YES;
        DMInstallZetsuObserverGuard();   // (first: Zetsu registers its card observers whenever an App Switcher card gets content)
        DMZetsuStopClosedRetry();
        %init(ZetsuStyle);
        DMInstallAppExitForget();
        DMLog(@"[zetsu-style] ZetsuWindow hook installed");
        if (objc_getClass("_UIKeyboardLayerHostView")) { %init(ZetsuKeyboardHost); DMLog(@"[zetsu] keyboard host hook installed (moved out at once)"); }
        if (objc_getClass("ZetsuHost") && class_getInstanceMethod(objc_getClass("ZetsuHost"), @selector(didAddSubview:))) { %init(ZetsuHostContent); DMLog(@"[zflex] ZetsuHost hook installed (the app picture keeps the window's size)"); }
        return;
    }
    if (attempt < 15) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMTryHookZetsu(attempt + 1); });
}

// ==== Aerial stage styling: the same look as our MilkyWay windows ====
// A rounded window with a hairline border, a title bar (dark or light with the system appearance) holding the traffic lights and Aerial's
// "..." menu, and the app filling the rest edge to edge. Aerial re-lays out its stage views itself, so this runs after every one of its
// layouts. The app's size is committed with Aerial's own scene-frame call whenever the visible content area changes size.
static const CGFloat kStageBarHeight = 24.0;
static const void *kStageBarKey = &kStageBarKey;
static const void *kStageLightsKey = &kStageLightsKey;
static const void *kStageCommitKey = &kStageCommitKey;
static const void *kStageGripBLKey = &kStageGripBLKey;
static const void *kStageGripBRKey = &kStageGripBRKey;
static void DMAerialToFullScreen(UIView *stage);
static UIView *DMStageInnerView(UIView *stage);
@interface DMStageRecorder : NSObject
@property (nonatomic, strong) CADisplayLink *link;
@property (nonatomic) CFTimeInterval start, until;
@property (nonatomic, strong) NSMutableDictionary *last;
@end
@implementation DMStageRecorder
- (void)tick:(CADisplayLink *)l {
    CFTimeInterval now = CACurrentMediaTime();
    if (now > self.until) { [l invalidate]; DMLog(@"[rec] done"); return; }
    for (UIView *s in DMAerialStages()) {
        CALayer *pl = s.layer.presentationLayer ?: s.layer;
        UIView *in = DMStageInnerView(s);
        CALayer *il = in.layer.presentationLayer ?: in.layer;
        NSString *line = [NSString stringWithFormat:@"%@ frame %@ inner %@ alpha %.2f hidden %d radius %.1f level %.1f", DMStageBundle(s), NSStringFromCGRect(pl.frame), NSStringFromCGRect(il.frame), pl.opacity, s.hidden, pl.cornerRadius, DMAerialWindow().windowLevel];
        NSString *key = DMStageBundle(s) ?: @"?";
        if (![self.last[key] isEqualToString:line]) { self.last[key] = line; DMLog([NSString stringWithFormat:@"[rec %4.0f ms] %@", (now - self.start) * 1000.0, line]); }
    }
}
@end
@interface DMBrightnessWatcher : NSObject
@property (nonatomic, strong) CADisplayLink *link;
@property (nonatomic) CFTimeInterval start, until;
@end
@implementation DMBrightnessWatcher
- (void)tick:(CADisplayLink *)l {
    CFTimeInterval now = CACurrentMediaTime();
    if (now > self.until) { [l invalidate]; DMLog(@"[flash] done"); return; }
    UIView *snap = [[UIScreen mainScreen] snapshotViewAfterScreenUpdates:NO];
    UIWindow *host = DMStatusBarWindow();
    if (!snap || !host) return;
    [host addSubview:snap];
    const int W = 12, H = 9;
    uint8_t buf[W * H * 4]; memset(buf, 0, sizeof buf);
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(buf, W, H, 8, W * 4, cs, kCGImageAlphaPremultipliedLast);
    CGContextScaleCTM(ctx, (CGFloat)W / snap.bounds.size.width, (CGFloat)H / snap.bounds.size.height);
    CGContextTranslateCTM(ctx, 0, snap.bounds.size.height); CGContextScaleCTM(ctx, 1, -1);
    UIGraphicsPushContext(ctx);
    [snap drawViewHierarchyInRect:snap.bounds afterScreenUpdates:YES];
    UIGraphicsPopContext();
    CGContextRelease(ctx); CGColorSpaceRelease(cs);
    [snap removeFromSuperview];
    double sum = 0; NSMutableString *grid = [NSMutableString string];
    for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
        uint8_t *px = buf + (y * W + x) * 4; double lum = (px[0] + px[1] + px[2]) / 3.0; sum += lum;
        if (y % 3 == 1 && x % 3 == 1) [grid appendFormat:@" %3.0f", lum];
    }
    DMLog([NSString stringWithFormat:@"[flash %4.0f ms] mean %5.1f  grid%@", (now - self.start) * 1000.0, sum / (W * H), grid]);
}
@end
static DMBrightnessWatcher *gBrightness;
static void DMWatchBrightness(double seconds) {
    gBrightness = [DMBrightnessWatcher new];
    gBrightness.start = CACurrentMediaTime(); gBrightness.until = gBrightness.start + seconds;
    gBrightness.link = [CADisplayLink displayLinkWithTarget:gBrightness selector:@selector(tick:)];
    gBrightness.link.preferredFramesPerSecond = 30;
    [gBrightness.link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    DMLog(@"[flash] start");
}
static DMStageRecorder *gRecorder;
static void DMRecordStages(double seconds) {
    gRecorder = [DMStageRecorder new];
    gRecorder.start = CACurrentMediaTime(); gRecorder.until = gRecorder.start + seconds; gRecorder.last = [NSMutableDictionary dictionary];
    gRecorder.link = [CADisplayLink displayLinkWithTarget:gRecorder selector:@selector(tick:)];
    [gRecorder.link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    DMLog(@"[rec] start");
}
// Debug (dockrec_<seconds>): on every display frame, what the Dock's recents section (SBDockSuggestionsIconListView) shows -- each icon view's app,
// its on-screen opacity (presentation layer) and hidden flag, and the list model's icon count -- logged whenever it changes.
@interface DMDockRecentsRecorder : NSObject
@property (nonatomic, strong) CADisplayLink *link;
@property (nonatomic) CFTimeInterval start, until;
@property (nonatomic, copy) NSString *last;
@end
static DMDockRecentsRecorder *gDockRecRecorder;
@implementation DMDockRecentsRecorder
- (void)tick:(CADisplayLink *)l {
    CFTimeInterval t = CACurrentMediaTime();
    if (t > self.until) { [l invalidate]; gDockRecRecorder = nil; DMLog(@"[dockrec] done"); return; }
    NSMutableArray *todo = [NSMutableArray array];
    for (UIWindow *w in [UIWindow allWindowsIncludingInternalWindows:YES onlyVisibleWindows:NO]) if ([NSStringFromClass([w class]) containsString:@"FloatingDock"]) [todo addObject:w];
    NSMutableString *s = [NSMutableString string];
    while (todo.count) {
        UIView *v = todo.lastObject; [todo removeLastObject];
        if ([NSStringFromClass([v class]) isEqualToString:@"SBDockSuggestionsIconListView"]) {
            NSString *cnt = @"?"; @try { cnt = [[[v valueForKey:@"model"] valueForKey:@"numberOfIcons"] description]; } @catch (id e) {}
            [s appendFormat:@"list %p model %@ alpha %.2f:", v, cnt, v.layer.presentationLayer ? v.layer.presentationLayer.opacity : v.alpha];
            NSArray *subs = [v.subviews sortedArrayUsingComparator:^NSComparisonResult(UIView *a, UIView *b) { return a.frame.origin.x < b.frame.origin.x ? NSOrderedAscending : (a.frame.origin.x > b.frame.origin.x ? NSOrderedDescending : NSOrderedSame); }];
            for (UIView *iv in subs) {
                if (![NSStringFromClass([iv class]) containsString:@"IconView"]) continue;
                NSString *b = nil; @try { id icon = [iv valueForKey:@"icon"]; b = [icon respondsToSelector:NSSelectorFromString(@"applicationBundleID")] ? [icon valueForKey:@"applicationBundleID"] : NSStringFromClass([icon class]); } @catch (id e) {}
                CALayer *p = iv.layer.presentationLayer ?: iv.layer;
                [s appendFormat:@" [%@ x%.0f op %.2f%@]", [b componentsSeparatedByString:@"."].lastObject ?: @"?", p.frame.origin.x, p.opacity, iv.hidden ? @" HIDDEN" : @""];
            }
            // the suggestions model behind it (found through the list's view controller): the recents it shows, SpringBoard's recents list, the suggestion
            id model = nil, vc = nil;
            for (UIResponder *r = v.nextResponder; r && !model; r = r.nextResponder) if ([r respondsToSelector:NSSelectorFromString(@"suggestionsModel")]) { vc = r; model = [r valueForKey:@"suggestionsModel"]; }
            @try {
                SEL onHome = NSSelectorFromString(@"_onHomescreen");
                [s appendFormat:@" || vc deferred %lu onHome %d visible %@ mode %@", (unsigned long)[[vc valueForKey:@"deferredIconUpdates"] count],
                    [vc respondsToSelector:onHome] ? ((BOOL (*)(id, SEL))objc_msgSend)(vc, onHome) : -1, [vc valueForKey:@"visible"], [vc valueForKey:@"effectiveEnvironmentMode"]];
            } @catch (NSException *e) { [s appendFormat:@" || vc %@", e.reason]; }
            NSString *(^ids)(id) = ^NSString *(id items) {
                NSMutableArray *o = [NSMutableArray array];
                for (id it in items) { NSString *b = [it respondsToSelector:NSSelectorFromString(@"bundleIdentifier")] ? [it valueForKey:@"bundleIdentifier"] : [it description]; [o addObject:[b componentsSeparatedByString:@"."].lastObject ?: @"?"]; }
                return [o componentsJoinedByString:@","];
            };
            @try {
                [s appendFormat:@" || model max %@ shown(%@) recents(%@) all(%@) sugg %@", [model valueForKey:@"maxSuggestions"], ids([model valueForKey:@"currentDisplayItems"]), ids([model valueForKey:@"currentRecentDisplayItems"]),
                    ids([model valueForKeyPath:@"recentsController.recentDisplayItems"]), [[[[model valueForKey:@"currentAppSuggestion"] description] componentsSeparatedByString:@"\n"] firstObject] ?: @"-"];
            } @catch (NSException *e) { [s appendFormat:@" || model %@: %@", model ? NSStringFromClass([model class]) : @"not found", e.reason]; }
            [s appendString:@" |"];
            continue;
        }
        [todo addObjectsFromArray:v.subviews];
    }
    if (![s isEqualToString:self.last]) { self.last = s; DMLog([NSString stringWithFormat:@"[dockrec %5.0f ms] %@", (t - self.start) * 1000.0, s]); }
}
@end
static void DMRecordDockRecents(double seconds) {
    gDockRecRecorder = [DMDockRecentsRecorder new];
    gDockRecRecorder.start = CACurrentMediaTime(); gDockRecRecorder.until = gDockRecRecorder.start + seconds;
    gDockRecRecorder.link = [CADisplayLink displayLinkWithTarget:gDockRecRecorder selector:@selector(tick:)];
    [gDockRecRecorder.link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    DMLog(@"[dockrec] start");
}
// Debug: on every display frame, every big light-coloured view on the screen (in any window) that is showing; logged when it appears and when it goes,
// so a white flash during a window transition can be told apart (which view, how long).
@interface DMWhiteWatcher : NSObject
@property (nonatomic, strong) CADisplayLink *link;
@property (nonatomic) CFTimeInterval start, until;
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSString *> *present;
@end
@implementation DMWhiteWatcher
- (void)walk:(UIView *)v window:(UIWindow *)w depth:(int)d into:(NSMutableDictionary *)now {
    if (v.hidden || v.alpha < 0.3 || d > 9) return;
    CGSize sz = v.bounds.size;
    if (sz.width * sz.height >= 30000.0) {
        CGFloat r = 0, g = 0, b = 0, a = 0; UIColor *bg = v.backgroundColor ?: (v.layer.backgroundColor ? [UIColor colorWithCGColor:v.layer.backgroundColor] : nil);
        if (bg && [bg getRed:&r green:&g blue:&b alpha:&a] && a > 0.5 && (r + g + b) / 3.0 > 0.85)
            now[[NSString stringWithFormat:@"%p", v]] = [NSString stringWithFormat:@"%@ (level %.0f) > %@ frame %@ alpha %.2f bg %.2f/%.2f/%.2f", NSStringFromClass([w class]), w.windowLevel, NSStringFromClass([v class]), NSStringFromCGRect(v.frame), v.alpha, r, g, b];
    }
    for (UIView *sub in v.subviews) [self walk:sub window:w depth:d + 1 into:now];
}
- (void)tick:(CADisplayLink *)l {
    CFTimeInterval t = CACurrentMediaTime();
    if (t > self.until) { [l invalidate]; DMLog(@"[whitew] done"); return; }
    NSMutableDictionary *now = [NSMutableDictionary dictionary];
    for (UIWindow *w in [UIWindow allWindowsIncludingInternalWindows:YES onlyVisibleWindows:YES]) [self walk:w window:w depth:0 into:now];
    for (NSString *k in now) if (!self.present[k]) DMLog([NSString stringWithFormat:@"[whitew %4.0f ms] appears: %@", (t - self.start) * 1000.0, now[k]]);
    for (NSString *k in self.present) if (!now[k]) DMLog([NSString stringWithFormat:@"[whitew %4.0f ms] gone: %@", (t - self.start) * 1000.0, self.present[k]]);
    self.present = now;
}
@end
static DMWhiteWatcher *gWhiteWatcher;
static void DMWatchWhite(double seconds) {
    gWhiteWatcher = [DMWhiteWatcher new];
    gWhiteWatcher.start = CACurrentMediaTime(); gWhiteWatcher.until = gWhiteWatcher.start + seconds; gWhiteWatcher.present = [NSMutableDictionary dictionary];
    gWhiteWatcher.link = [CADisplayLink displayLinkWithTarget:gWhiteWatcher selector:@selector(tick:)];
    [gWhiteWatcher.link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    DMLog(@"[whitew] start");
}
static const void *kStageClosingKey = &kStageClosingKey;   // the stage is on its way out: no more styling or size commits
static const void *kStageGoingFullKey = &kStageGoingFullKey;   // ... to full screen (green): not a closed window for Fit, the app in front for the window level
// Gives an app the whole screen back. When a stage closes (any way) SpringBoard does not do this itself, so the app would stay at the
// stage's size (a small layout in the corner) even when opened full screen.
static long gResetSeq = 0;   // (each full screen given back, numbered)
static NSMutableSet<NSNumber *> *gResetLaidOut;   // the numbers whose app has laid itself out for it (the update's completion)
static void DMResetSceneFrameForBundle(NSString *bundleID) {
    if (!bundleID.length) return;
#if MSBD_EXT15
    // (the iPadOS 15 TV desktop: Settings on the TV opened a page with a text field, its leftover iPad stage went away, and this reset -- a frame
    //  update with a transition context -- reached the scene that now lives on the TV: its TV window went blank. Not ours to reset)
    if (DM_EXT15 && MSBExt15BundleOnTV(bundleID)) { DMLog([NSString stringWithFormat:@"[aerial] %@ lives on the TV: not given the iPad's full screen back", bundleID]); return; }
#endif
    id scene = nil;
    scene = DMSceneForBundle(bundleID);
    if (!scene) {
        // (1.9.5: its window went away before the app's scene came -- opened while its last process was still ending, or closed as it started. The
        //  engine still sends that window's frame to the scene when it comes, and with no window there nothing turns it: the app laid itself out 668
        //  points wide, the window's height, and stays so in full screen, black beside it (iPadOS 15.6.1, landscape). So the full screen is kept for
        //  the scene to come, by the guard a window we close has anyway; a new window of the app ends it. Only while there is a scene to come: its
        //  process is there or starting (pid -1) and not on its way out -- an app that was quit, opened in Split View next, keeps its half --
        //  and never out of the hands of another app that still needs the guard. Kill switch: /tmp/msb-nofullowed)
        BOOL taken = gFullFrameGuardBundle.length && ![gFullFrameGuardBundle isEqualToString:bundleID] && CACurrentMediaTime() < gFullFrameGuardUntil;
        BOOL comes = MSBDCoreAppPid(bundleID) != 0 && !MSBDWin_DMAppIsEnding(bundleID);
        if (gAerialFlavor == 5 && comes && !taken && !DMTestFlag("/tmp/msb-nofullowed")) { gFullFrameGuardBundle = [bundleID copy]; gFullFrameGuardUntil = CACurrentMediaTime() + 3.0; }
        DMLog([NSString stringWithFormat:@"[aerial] no scene known for %@, cannot give the screen back%@", bundleID, gAerialFlavor == 5 && comes && !taken ? @" now: kept for the one to come" : @""]);
        return;
    }
    CGSize screen = [UIScreen mainScreen].bounds.size;
    CGRect before = CGRectZero; @try { before = ((CGRect (*)(id, SEL))objc_msgSend)([scene valueForKey:@"settings"], NSSelectorFromString(@"frame")); } @catch (id e) {}
    gSceneFullOrientation = DMRealInterfaceOrientation();   // (and in the screen's orientation: DMSetSceneFrame, below)
    long seq = ++gResetSeq;
    gNextSceneFrameDone = ^{ if (!gResetLaidOut) gResetLaidOut = [NSMutableSet set]; [gResetLaidOut addObject:@(seq)]; };   // (DMAerialToFullScreen waits for its own one)
    BOOL ok = DMSetSceneFrame(scene, CGRectMake(0, 0, MIN(screen.width, screen.height), MAX(screen.width, screen.height)));
    gNextSceneFrameDone = nil;
    gSceneFullOrientation = 0;
    CGRect after = CGRectZero; @try { after = ((CGRect (*)(id, SEL))objc_msgSend)([scene valueForKey:@"settings"], NSSelectorFromString(@"frame")); } @catch (id e) {}
    DMLog([NSString stringWithFormat:@"[aerial] reset: scene frame %@ -> %@", NSStringFromCGRect(before), NSStringFromCGRect(after)]);
    DMLog([NSString stringWithFormat:@"[aerial] %@ given the full screen back (%@)", bundleID, ok ? @"sent" : @"FAILED"]);
}
// Green on a tiled window (Fit to Window) and back: the tiling it left is remembered, and when the app comes back as a window it takes its old tile
// again and the others go back to theirs (before, it came back on top of the window that had grown into its space: iPad 2, Aerial 3.0 and 5.0).
static void DMApplyGroupSlots(UIView *fresh);
static const void *kStageEnteringKey;
static NSString *gFSFitBundle; static NSArray<NSString *> *gFSFitGroup; static NSDictionary<NSString *, NSString *> *gFSFitSlots;
static BOOL gFSFitLeft = NO;   // (that green's window has left the tiles for full screen: DMWatchFitClosures takes it so once per green)
static BOOL gFSFitBack = NO;   // (... and the app has a window again, opened some other way while the record keeps its way back: DMFitFullScreenOpensNew)
static void DMRememberFitForFullScreen(NSString *bundleID) {
    BOOL tiled = bundleID.length && [gFitGroup containsObject:bundleID];
    gFSFitBundle = tiled ? [bundleID copy] : nil; gFSFitGroup = tiled ? [gFitGroup copy] : nil; gFSFitSlots = tiled ? [gFitSlots copy] : nil;
    gFSFitLeft = NO;
    gFSFitBack = NO;
}
static void DMFitForgetFullScreenTile(NSString *bundleID, NSString *why) {   // (why: for the log -- a Window menu layout, the green light's way back with no place kept)
    if (!bundleID.length || ![gFSFitBundle isEqualToString:bundleID]) return;
    gFSFitBundle = nil; gFSFitGroup = nil; gFSFitSlots = nil;
    DMLog([NSString stringWithFormat:@"[fit] %@ %@: it does not take back its tile from before full screen", bundleID, why]);
}
// App Window Sizes' forget (1.8.8, DMAppSizeForgetPlace) takes only the way back into the tile (the arrangement it left), so the app full screen at
// the change comes back as a new window at its new size (design 1.6, row A7 c). That it left the tiles for full screen stays: if it quits while full
// screen, its tile is closed up (DMFitFullScreenAppGone), as without the change and as on our Stage Manager engine, which keeps that tile in
// gSMFitSlots until the window has gone (DMSMFitForgetClosed). (It took the whole record, so the window left kept its half: review of F1-F4.)
// The record then ends at the green light's way back, with no place of its own kept (DMWindowLayout), as every way back ends it.
// (An app back as a window already, opened some other way -- its Dock icon, a launch: gFSFitBack -- is full screen no more. Its record outlived the
//  full screen, keeping its way back for the green light's own way back, which can open through the cascade too (DMFitFullScreenOpensNew). The
//  whole record ends then, with no close-up. Kept, its place forgotten here, the status bar's green light on that window closed the tiles up as if
//  it came back from full screen as a free window: the review of G1-G2, finding 2.)
static void DMFitForgetFullScreenWayBack(NSString *bundleID, NSString *why) {
    if (!bundleID.length || ![gFSFitBundle isEqualToString:bundleID] || !gFSFitGroup) return;
    if (gFSFitBack) { DMFitForgetFullScreenTile(bundleID, [why stringByAppendingString:@" while it is a window again"]); return; }
    gFSFitGroup = nil; gFSFitSlots = nil;
    DMLog([NSString stringWithFormat:@"[fit] %@ %@: it does not take back its tile from before full screen (if it quits while full screen, its tile is closed up)", bundleID, why]);
}
// The app the full-screen record names opens a new window (DMCascadeStage: its Dock icon, a launch, Aerial's own toggle -- not the green light's
// way back to its place, which is placed there and takes its tile back) while the record keeps no way back: App Window Sizes' forget took it while
// the app was full screen, keeping only the close-up for a quit while full screen. The app is back as a window: the record ends here with no
// close-up -- the cascade tiles the window as a new one, or leaves it a regular window -- so its later quit, or the status bar's green light on it,
// no longer closes the tiles up as if it came back from full screen (the review of G1-G2, finding 2). A window opening free closes the tile up
// instead (KT's decision c: the free mark, DMFitFullScreenBackFree). A record that keeps its way back stays, marked as the app's window being back
// (gFSFitBack): on Aerial the green light's own way back opens through the cascade when the entrance has no cover, and takes its tile back from the
// record right after it (DMFitRejoinAfterFullScreen); left by the Dock icon, it ends at the forget then (DMFitForgetFullScreenWayBack), the only
// way it could reach G2's close-ups, which need the place forgotten.
static void DMFitFullScreenOpensNew(NSString *bundleID) {
    if (!bundleID.length || ![gFSFitBundle isEqualToString:bundleID]) return;
    if (gFSFitGroup) { gFSFitBack = YES; return; }
    DMFitForgetFullScreenTile(bundleID, @"opens a new window (its place was forgotten while it was full screen)");
}
// The tile the app the record names left for full screen is not coming back (why: for the log): the record ends, and the windows left close the tiles
// up -- one fills, the others keep their places and grow into its tile (FitPlan.h) -- as for a window that closed (DMWatchFitClosures).
static void DMFitFullScreenTileGoes(NSString *bundleID, NSString *why) {
    if (!bundleID.length || ![gFSFitBundle isEqualToString:bundleID]) return;
    gFSFitBundle = nil; gFSFitGroup = nil; gFSFitSlots = nil;
    if (!DMFitEnabled()) return;
    // (the windows on screen close the tile up, and the minimized ones keep theirs in the plan for their return -- also with no window on screen,
    //  where they close it up among themselves (one fills), as our Stage Manager engine's close-up keeps them (DMSMFitBackFree, DMSMFitForgetClosed).
    //  1.8.8 H2, KT's decision A, 19 Nov: Settings minimized by Home and Clock back free from full screen ended the record with no close-up, so
    //  Settings came back from the Dock at its old half -- Z8 of p03 on the iPad 2, Zetsu; with two or more on screen the minimized tile went, the
    //  H2-H5 review, finding 2. With one on screen it fills alone (O1): DMFitLeftAtCloseUp)
    NSMutableArray<NSString *> *g = DMFitLeftAtCloseUp(gFitGroup);
    if (!g.count) return;
    gFitGroup = g;
    DMAssignTilesKeepingPlaces(nil);
    DMLog([NSString stringWithFormat:@"[fit] %@ %@: %lu window(s) left, re-tiled to fill the space, each keeping its place", bundleID, why, (unsigned long)g.count]);
    gMoveKeepsOrder = YES;
    DMApplyGroupSlots(nil);
    gMoveKeepsOrder = NO;
    { extern void DMFitWatchSyncExtern(void); DMFitWatchSyncExtern(); }
}
// The app that went full screen out of a Fit pair is gone for good: it quit, or was force quit, while full screen.
static void DMFitFullScreenAppGone(NSString *bundleID) { DMFitFullScreenTileGoes(bundleID, @"quit while full screen"); }
// ... or it comes back as a free window (1.8.8, KT's decision c, 19 Nov): a new window -- App Window Sizes' forget took its place and the way into the
// tile while it was full screen -- at Fill (the app's own Fill, or Fill with New Windows Open at Fill), which Fit to Window leaves out (381d: an own
// size other than Fill is tiled as a new window). It does not take its tile back, so the windows
// left close it up at once, and its later quit changes nothing more, on every engine (our Stage Manager engine: DMSMFitBackFree). From the green
// light's way back (DMWindowLayout, at the light) and from the free mark (DMMarkFreeWindow: its window opened some other way, its Dock icon). Before,
// the green light's way back ended the record (the other window kept its half next to the empty one for good), and after its Dock icon the tile
// was closed up only at its quit.
static void DMFitFullScreenBackFree(NSString *bundleID) {
    if (!bundleID.length || ![gFSFitBundle isEqualToString:bundleID]) return;
    DM_FEATURE_MARK("fit-back-free-closes-up");
    DMFitFullScreenTileGoes(bundleID, @"comes back from full screen as a free window, not into its tile");
}
// The windows on screen outside the tiles (of none of part, nor of gFitGroup) that opened on their own while every window of the arrangement was
// minimized (kStageFitAloneKey: DMFitOpensBesideMinimized) join part, the arrangement's windows, now that one of them is on screen again -- each a
// new window: oldest first, as they opened (SMFitPlan.h DMSMFitTakingPart), with the regular windows over the tiles while there is room
// (MSBDFitWhenOneOpens). Returns the windows to tile (the new ones first), the ones that joined added to fresh (their marks and any old tile
// taken: a window joins as a new one, as at a window's opening), or nil when none joins (none opened on its own, or four take part already). A
// minimized window shown again (DMFitShownAgain, 1.8.8 H2) and one back from full screen by its way back (DMFitRejoinAfterFullScreen: the H2-H5
// review, finding 5), as our Stage Manager engine's join and tick take a window that opened alone into the tiles with either.
static NSArray<NSString *> *DMFitAloneJoin(NSArray<NSString *> *part, NSMutableArray<NSString *> *fresh) {
    NSMutableArray<NSString *> *alone = [NSMutableArray array], *regular = [NSMutableArray array];   // (on screen and outside the tiles, front first)
    for (UIView *o in DMAerialStages().reverseObjectEnumerator) {
        NSString *b = DMStageBundle(o);
        if (!b.length || [part containsObject:b] || [gFitGroup containsObject:b] || [alone containsObject:b] || [regular containsObject:b] || !DMStageTakesPartInFit(o)) continue;
        [([objc_getAssociatedObject(o, kStageFitAloneKey) boolValue] ? alone : regular) addObject:b];
    }
    if (!alone.count) return nil;
    NSArray<NSString *> *was = [part copy], *now = was;
    BOOL joined = NO;
    for (NSString *f in alone.reverseObjectEnumerator) {   // (oldest first, as they opened -- SMFitPlan.h DMSMFitTakingPart)
        NSArray<NSString *> *j = MSBDFitWhenOneOpens(f, now, regular);
        if (!j) continue;
        now = j; [regular removeAllObjects]; joined = YES;
    }
    if (!joined) return nil;   // (four take part already: it stays a regular window over the tiles)
    for (NSString *b in now) if (![was containsObject:b]) {
        [fresh addObject:b];
        [gFitSlots removeObjectForKey:b];   // (a regular window joins as a new one, as at a window's opening)
        UIView *s = DMStageForBundle(b);
        if (s) objc_setAssociatedObject(s, kStageFitAloneKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    return now;
}
static void DMFitRejoinAfterFullScreen(NSString *bundleID) {
    if (!bundleID.length || ![gFSFitBundle isEqualToString:bundleID]) return;
    NSArray *old = gFSFitGroup; NSDictionary *oldSlots = gFSFitSlots;
    gFSFitBundle = nil; gFSFitGroup = nil; gFSFitSlots = nil;
    if (!DMFitEnabled()) return;
    NSMutableArray<NSString *> *g = [NSMutableArray array];
    // (a minimized window of that arrangement is still in it: it keeps its tile while it is out of sight -- 1.8.8 H2, KT's decision A, 19 Nov, as our
    //  Stage Manager engine's tick lays out a window back from full screen next to a minimized tile, H3. Before, it was left out, and with only the
    //  one coming back left nothing was tiled again: Clock back from full screen at its old half, outside the tiles, Settings' tile dropped)
    for (NSString *b in old) if ([b isEqualToString:bundleID] ? DMStageTakesPartInFit(DMStageForBundle(b)) : DMFitKeepsTile(DMStageForBundle(b))) [g addObject:b];
    if (![g containsObject:bundleID]) return;
    // (the windows that opened on their own while every window of the arrangement was minimized join it now, as at a minimized window's return
    //  (DMFitShownAgain) and as our Stage Manager engine's tick takes them in at a window's way back: each a new window, the first tiles, the
    //  others keeping their places. Before, they were left out: Settings minimized, Maps opened on its own, Clock's way back gave Clock its half and
    //  Maps stayed over it, outside the tiles -- the H2-H5 review, finding 5)
    NSMutableArray<NSString *> *fresh = [NSMutableArray array];
    NSArray<NSString *> *withAlone = DMFitAloneJoin(g, fresh);
    if (withAlone) g = [withAlone mutableCopy];
    if (g.count < 2) return;
    gFitGroup = g;
    // (one of the others closed meanwhile, or windows joined: the windows, this one too, keep their places in the arrangement it left -- FitPlan.h)
    gFitSlots = [[NSSet setWithArray:g] isEqualToSet:[NSSet setWithArray:old]] ? [oldSlots mutableCopy] : [MSBDFitPlanKeepingPlaces(g, oldSlots) mutableCopy];
    gMoveKeepsOrder = YES;
    UIView *back = DMStageForBundle(bundleID);
    BOOL flying = back && [objc_getAssociatedObject(back, kStageEnteringKey) boolValue];
    for (NSString *b in g) {   // the others move back into their tiles (the returning window is already flying into its own)
        UIView *st = DMStageForBundle(b); CGRect f = DMSlotFrame(b);
        if (!st || CGRectIsNull(f) || (flying && st == back)) continue;
        if (st.hidden || DMStageMinimized(st)) { DMFitPlaceAway(st, f); continue; }   // (minimized: placed in its tile while out of sight, 1.8.8 H2)
        DMTitleRecordEngineTo(st, f);   // (as Fit's other placements, P4-1)
        DMAerialMoveStage(st, f, nil);
    }
    gMoveKeepsOrder = NO;
    if (flying) {   // it was flying to where it was remembered; if that was not its tile (SofaScore's full-screen relaunch forgets it), it goes there now
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            UIView *st = DMStageForBundle(bundleID); CGRect f = DMSlotFrame(bundleID);
            if (!st || CGRectIsNull(f) || ![gFitGroup containsObject:bundleID]) return;
            if (fabs(f.origin.x - st.frame.origin.x) <= 1.0 && fabs(f.origin.y - st.frame.origin.y) <= 1.0 && fabs(f.size.width - st.frame.size.width) <= 1.0) return;
            DMLog([NSString stringWithFormat:@"[fit] %@ landed at %@, not in its tile: moved into it", bundleID, NSStringFromCGRect(st.frame)]);
            DMTitleRecordEngineTo(st, f);   // (as Fit's other placements, P4-1)
            gMoveKeepsOrder = YES; DMAerialMoveStage(st, f, nil); gMoveKeepsOrder = NO;
        });
    }
    if (fresh.count) DM_FEATURE_MARK("fit-back-joins-alone");
    DMLog([NSString stringWithFormat:@"[fit] %@ is back from full screen: it takes its tile again (%lu windows tiled)%@", bundleID, (unsigned long)g.count,
           fresh.count ? [NSString stringWithFormat:@" -- %@ join(s) the tiles (opened on their own while the tiled windows were minimized): %@", [fresh componentsJoinedByString:@", "], DMTilesText(gFitGroup, gFitSlots)] : @""]);
}
static void DMStageLightAction(UIView *stage, NSInteger which) {
    if (DMGARefuses(@"window traffic light")) return;   // (Guided Access: the lights also refuse, whatever pressed them -- an assistive feature does without a touch)
    NSString *bundleID = DMStageBundle(stage);
    DMLog([NSString stringWithFormat:@"[aerial] stage light %ld for %@", (long)which, bundleID]);
    Class core = objc_getClass("AerialCore");
    if (which == 0) {   // red: a proper force quit (the window closes and the app is terminated)
        (void)core;
        DMForceQuitBundle(bundleID);
    } else if (which == 1) {
        DMMinimizeStage(stage);
    } else {   // (where the window was -- its way back -- is kept by DMAerialToFullScreen / DMZetsuToFullScreen, after a context menu's wait, as MilkyWay4's: 1.8.8)
        DMRememberFitForFullScreen(bundleID);
        DMMSWKeptMadeFullScreen(bundleID, YES);   // (the Mac Switcher off: its kept window is no window any more when it is on again, 1.6.0 R3)
        if (DMIsZetsuWindow(stage)) DMZetsuToFullScreen((UIWindow *)stage);
        else DMAerialToFullScreen(stage);
    }
}
@interface DMStageLights : UIView
@property (nonatomic, weak) UIView *stage;
@end
@implementation DMStageLights

- (instancetype)initWithStage:(UIView *)stage {
    if (!(self = [super initWithFrame:CGRectMake(0, 0, 3 * kLightCell, kStageBarHeight)])) return nil;
    self.stage = stage;
    // (each light's dot kept as it is made, never found again as its button's first subview: UIKit may put a view of its own there first, as it did in
    //  our own windows' lights -- GitHub #11, NativeWindow.h; review 1.8.3.1 L4)
    NSMutableArray *buttons = [NSMutableArray array], *dots = [NSMutableArray array];
    for (NSInteger i = 0; i < 3; i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
        b.tag = i;
        b.frame = CGRectMake(i * kLightCell, 0, kLightCell, kStageBarHeight);
        UIView *dot = DMMakeLightDot(i, NO, NULL);
        dot.center = CGPointMake(kLightCell / 2.0, kStageBarHeight / 2.0);
        [b addSubview:dot];
        b.pointerInteractionEnabled = DMButtonPointerEffects();   // (iPadOS's highlight and pull only with its own pointer)
        [b addTarget:self action:@selector(tapped:) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:b];
        [buttons addObject:b]; [dots addObject:dot];
    }
    __weak UIView *weakStage = stage;   // (grey on an inactive window, symbols on hover or press)
    DMLightGroupAttach(self, buttons, dots, ^NSString *{ UIView *st = weakStage; return st ? DMStageBundle(st) : nil; });
    return self;
}
- (void)tapped:(UIButton *)b { if (self.stage) DMStageLightAction(self.stage, b.tag); }
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event { UIView *v = [super hitTest:point withEvent:event]; return v == self ? nil : v; }   // only the dots take touches
@end
static UIView *DMMakeStageLightsFor(UIView *stage) { return [[DMStageLights alloc] initWithStage:stage]; }
static UIView *DMStageInnerView(UIView *stage) {   // the clipped view holding the scene's layer host
    for (UIView *v in stage.subviews) {
        if (![NSStringFromClass([v class]) isEqualToString:@"UIView"]) continue;
        for (UIView *s in v.subviews) if ([NSStringFromClass([s class]) containsString:@"SceneLayerHost"]) return v;
    }
    return nil;
}
static const void *kStageVeilKey = &kStageVeilKey;
static const void *kStageInnerRetryKey = &kStageInnerRetryKey;
static const void *kStageVeilViewKey = &kStageVeilViewKey;
static const void *kStageIntentKey = &kStageIntentKey;
static const void *kStageEnteringKey = &kStageEnteringKey;   // the window is flying in from full screen: Aerial's own fade / scale-in is switched off
static BOOL gStageFrameBypass = NO;                          // our own frame changes pass the setFrame: guard
static const void *kStageDropKey = &kStageDropKey;
// Where the status bar's traffic lights were last drawn (screen coordinates; the bar is upright), for the drop into a new window.
static CGRect gStatusLightsFrame = {{0, 0}, {0, 0}};
static CGFloat gStatusLightsDotY = 12.0;
static CFTimeInterval gStatusLightsTime = 0;
// A full-screen app becomes a window: the status bar's lights lift off from the bar and drop into the new window's title bar, where the
// window's own lights take over. A soft capsule behind them fades in on the way down and out on arrival.
static void DMDropLights(UIView *stage, UIView *realLights) {
    UIWindow *win = DMAerialWindow();
    if (!win || !gShowWindowButtons || gStatusLightsFrame.size.width < 1.0) { realLights.alpha = 1.0; return; }
    if (MSBReduceMotion()) {   // Reduce Motion: no flight from the status bar; the window's own lights fade in where they are
        [UIView animateWithDuration:kMSBRMDuration delay:0 options:UIViewAnimationOptionCurveEaseInOut animations:^{ realLights.alpha = 1.0; } completion:nil];
        return;
    }
    BOOL dark = DMSystemInterfaceStyle() == UIUserInterfaceStyleDark;
    CGFloat w = 3 * kLightCell;
    CGRect from = CGRectMake(gStatusLightsFrame.origin.x, gStatusLightsDotY - kStageBarHeight / 2.0, w, kStageBarHeight);
    CGRect to = [stage convertRect:(realLights.superview == stage ? realLights.frame : CGRectMake(4.0, 0, w, kStageBarHeight)) toView:win];   // (where the window's own lights are)
    UIView *floater = [[UIView alloc] initWithFrame:from];
    floater.userInteractionEnabled = NO;
    UIView *capsule = [[UIView alloc] initWithFrame:CGRectMake(2.0, 2.0, w - 4.0, kStageBarHeight - 4.0)];
    capsule.layer.cornerRadius = (kStageBarHeight - 4.0) / 2.0;
    capsule.backgroundColor = dark ? [UIColor colorWithWhite:0.26 alpha:1.0] : [UIColor colorWithWhite:0.98 alpha:1.0];
    capsule.layer.shadowColor = [UIColor blackColor].CGColor;
    capsule.layer.shadowOpacity = 0.35; capsule.layer.shadowRadius = 5.0; capsule.layer.shadowOffset = CGSizeMake(0, 2);
    capsule.alpha = 0.0;
    [floater addSubview:capsule];
    for (NSInteger i = 0; i < 3; i++) {
        UIView *dot = DMMakeLightDot(i, YES, NULL);
        dot.center = CGPointMake(i * kLightCell + kLightCell / 2.0, kStageBarHeight / 2.0);
        [floater addSubview:dot];
    }
    [win addSubview:floater];
    DMLog(@"[aerial] traffic lights dropping from the status bar into the new window");
    [UIView animateWithDuration:0.5 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{ capsule.alpha = 1.0; } completion:nil];
    [UIView animateWithDuration:0.62 delay:0 usingSpringWithDamping:0.7 initialSpringVelocity:0.0 options:0 animations:^{
        floater.frame = to;
    } completion:^(BOOL finished) {
        realLights.alpha = 1.0;
        [UIView animateWithDuration:0.18 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{ floater.alpha = 0.0; }
                         completion:^(BOOL f) { [floater removeFromSuperview]; }];
    }];
}
// Turning a full-screen app into a window makes Aerial send the app's scene to the background and back (foreground NO, then YES); for a
// moment the app draws a blank white frame in its window. The veil hides the window's content until no scene updates have come in for
// a little while, then fades away.
static const void *kVeilRefitKey = &kVeilRefitKey;
static const void *kVeilQuickKey = &kVeilQuickKey;   // a window opened the ordinary way (not out of a full-screen app): the veil is short
// A cold-launching app may take the window's final size while its scene is still in the background and keep a slightly smaller layout,
// which leaves a white strip along the right and bottom edges. Once it has settled (the veil still covers the window) the size is sent
// again in two quick steps, 1 pt narrower and then exact, so the app always does one last layout at the true size.
static void DMRefitStageScene(UIView *stage) {
    // Apps that mishandle this quick size change: Reddit's Home pager lays its pages out for the SCREEN size on any size transition (it was told
    // 1193 x 834 while its window was 591 x 355, M1 27 Sep: the Home feed came up skewed, 592 x 592 at x -119.5 with no posts). Its window has the
    // right size from the start (the size is sent before the launch), so for these the re-send is left out.
    static NSSet<NSString *> *noRefit; if (!noRefit) noRefit = [NSSet setWithObjects:@"com.reddit.Reddit", nil];
    if ([noRefit containsObject:DMStageBundle(stage)] || DMTestFlag("/tmp/msb-norefit")) { DMLog([NSString stringWithFormat:@"[aerial] %@: re-fit left out", DMStageBundle(stage)]); return; }
    UIView *in = DMStageInnerView(stage);
    NSString *bundleID = DMStageBundle(stage);
    if (!in || !bundleID.length) return;
    CGRect r = [in convertRect:in.bounds toView:nil];
    Class core = objc_getClass("AerialCore");
    SEL apply = DMAerialSel(@"applySceneFrameForBundle:frame:");
    ((void (*)(id, SEL, id, CGRect))objc_msgSend)((id)core, apply, bundleID, CGRectMake(r.origin.x, r.origin.y, r.size.width - 1.0, r.size.height));
    __weak UIView *weakStage = stage;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.08 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIView *s = weakStage, *inner = s ? DMStageInnerView(s) : nil;
        if (!inner) return;
        CGRect exact = [inner convertRect:inner.bounds toView:nil];
        ((void (*)(id, SEL, id, CGRect))objc_msgSend)((id)core, apply, bundleID, exact);
        SEL fit = DMAerialSel(@"adjustContentScaleToHost");
        if ([s respondsToSelector:fit]) ((void (*)(id, SEL))objc_msgSend)(s, fit);
        DMLog([NSString stringWithFormat:@"[aerial] %@ re-fitted to %@ once settled", bundleID, NSStringFromCGRect(exact)]);
    });
}
static void DMVeilCheck(UIView *stage, UIView *veil, CFTimeInterval born) {
    if (!veil.superview) return;
    CFTimeInterval now = CACurrentMediaTime(), last = 0;
    NSString *bundleID = DMStageBundle(stage);
    for (NSString *sid in gSceneUpdateTime) if (bundleID.length && [sid containsString:bundleID]) last = MAX(last, gSceneUpdateTime[sid].doubleValue);
    BOOL quick = [objc_getAssociatedObject(veil, kVeilQuickKey) boolValue];
    NSNumber *refitAt = objc_getAssociatedObject(veil, kVeilRefitKey);
    // The last layout at the true size runs WHILE the veil waits (not after it), so it costs no extra time.
    if (!refitAt && now - born >= 0.18) {
        refitAt = @(now);
        objc_setAssociatedObject(veil, kVeilRefitKey, refitAt, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMRefitStageScene(stage);
    }
    BOOL held = now - born >= (quick ? 0.28 : 0.5);                       // the shortest a veil stays (covers the app's background/foreground flip)
    BOOL quiet = now - last >= (quick ? 0.14 : 0.2);                       // the app has stopped changing
    BOOL refitted = refitAt && now - refitAt.doubleValue >= 0.1;           // the size re-send has been laid out
    if ((held && quiet && refitted) || now - born > 1.2) {
        DMLog([NSString stringWithFormat:@"[veil] %@: fading (age %.2f s)", bundleID, now - born]);
        [UIView animateWithDuration:0.2 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{ veil.alpha = 0.0; }
                         completion:^(BOOL finished) { [veil removeFromSuperview]; }];
        return;
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMVeilCheck(stage, veil, born); });
}
static void DMVeilCheck(UIView *stage, UIView *veil, CFTimeInterval born);
static void DMBeginStageEntrance(UIView *stage, UIView *inner);
// A new Aerial window fades in BEFORE its app's content is attached, and until then it shows its own light blur / backing over the Home
// Screen: a whitish flash on the whole window area. The window's base is the plain system background from the start instead.
static void DMDarkenStageBase(UIView *stage) {
    UIColor *base = DMSystemInterfaceStyle() == UIUserInterfaceStyleDark ? [UIColor blackColor] : [UIColor whiteColor];
    stage.backgroundColor = base;
    UIView *inner = DMStageInnerView(stage);   // the view that really holds the app (nil until the app's scene is attached)
    for (UIView *v in stage.subviews) {
        if ([v isKindOfClass:[UIVisualEffectView class]]) { v.hidden = YES; continue; }
        if (![NSStringFromClass([v class]) isEqualToString:@"UIView"] || v.bounds.size.width <= 300.0 || v.bounds.size.height <= 100.0) continue;
        if ([v.accessibilityIdentifier hasPrefix:@"MSBVeil"]) continue;   // our own veils are handled by their owner
        if (inner && v != inner && v.subviews.count == 0 && v.backgroundColor) {
            // When Aerial re-hosts an app it builds a fresh content view and leaves its old, empty one layered above it: a solid
            // rectangle over the whole app (white before, black now). Nothing lives in it; hide it.
            if (!v.hidden) DMLog([NSString stringWithFormat:@"[aerial] %@: an empty leftover content view (%@) hidden", DMStageBundle(stage), NSStringFromCGRect(v.frame)]);
            v.hidden = YES; v.userInteractionEnabled = NO;
        } else if (!v.hidden && v.backgroundColor) v.backgroundColor = base;   // the holder waiting for the app: system colour, not white
    }
}
// A new window must never sit over another one so that they look like a single window with one hidden behind the other.
// Windows placed by a layout (Left Half, ...) are never touched: this is only for a window that opens in its default place.
//
// "Fit to Window" (Aerial's Control Center toggle, also in the Window menu) tiles up to four windows: the first opens as usual; a new one
// takes the first slot and the open ones make room, each keeping its place as far as it can (FitPlan.h, every engine) - two windows are left and
// right halves, three are a left half with the right half split in two, four are the four quarters. A fifth window opens as a regular window over
// them and the four keep their layout.
// With Fit to Window off, and for windows beyond four, windows open like on a Mac: nudged down and right so each shows its own title bar (the
// engines' one rule, common/WindowSize.h MSBDWindowCascadeIn: Stage Manager's windows too, DMSMJoinAttributes).
static NSString *gPreSideBundle, *gPreSide;   // a side picked before the app was launched: applied when its window appears ("" = default)
static CFTimeInterval gPreSideUntil;
static CGRect gPreSideFrame;   // (its tile, or No Fit's frame: where the window opens -- Aerial's and MilkyWay4's launch take it, Zetsu's adopt reads it)
static BOOL DMPreSideTileFor(NSString *bundleID, CGRect *frame) {   // (the app was asked about before its launch and is opening into its tile now)
    if (!bundleID.length || ![gPreSideBundle isEqualToString:bundleID] || CACurrentMediaTime() >= gPreSideUntil || CGRectIsNull(gPreSideFrame) || CGRectIsEmpty(gPreSideFrame)) return NO;
    if (frame) *frame = gPreSideFrame;
    return YES;
}
// Moves every window of the group into its slot. `fresh` (the window that has just opened) appears in its slot; the others slide.
// A minimized window of the arrangement put in its tile while it is out of sight (1.8.8 H2, KT's decision A, 19 Nov): it comes back there, out of its
// Dock icon. The frame is set at once (a slide of a window not shown is no move anyone sees), with its intended place (DMEnforceStageFrame puts it
// back there as it is shown) and Aerial 5's own remembered frame (DMAerial5SyncState, as DMAerialMoveStage writes it: Aerial would put its own back).
// As the turn places a minimized tiled window (DMRelayoutForOrientation). Still shrinking into the Dock (its transform not yet back to identity,
// DMMinimizeAnimate), its size and centre are set as they will be once it is: a frame set through that transform would scale it.
// (and its tile's layout noted -- the slot Fit has for it, the place both callers put it -- as DMNoteWindowLayouts notes a window on screen, which it
//  does not while one is minimized: a turn puts a window of an arrangement of one back by its note (DMRelayoutForOrientation tiles two or more), so
//  Settings closed up to Fill while minimized (Z8) came back from a turn at its old half, its last note; our Stage Manager engine lays it out at
//  Fill -- the H2-H5 review, finding 6)
static void DMFitPlaceAway(UIView *stage, CGRect frame) {
    if (!stage || CGRectIsNull(frame)) return;
    DMAerial5SyncState(stage, frame);
    gStageFrameBypass = YES;
    if (CGAffineTransformIsIdentity(stage.transform)) stage.frame = frame;
    else { stage.bounds = CGRectMake(stage.bounds.origin.x, stage.bounds.origin.y, frame.size.width, frame.size.height); stage.center = CGPointMake(CGRectGetMidX(frame), CGRectGetMidY(frame)); }
    gStageFrameBypass = NO;
    DMSetStageIntent(stage, frame);
    NSString *b = DMStageBundle(stage);
    if (b.length && gFitSlots[b]) DMStageSetLayoutNote(stage, gFitSlots[b]);
}
static void DMApplyGroupSlots(UIView *fresh) {
    DMAutoHideBeforeRetile();
    for (NSString *b in [gFitGroup copy]) {
        UIView *s = DMStageForBundle(b);
        CGRect f = DMSlotFrame(b);
        if (s) objc_setAssociatedObject(s, kStageFitAloneKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (in the tiles: no longer one that opened on its own -- the H2-H5 review, finding 1)
        if (!s || CGRectIsNull(f)) continue;
        if (s != fresh && (s.hidden || DMStageMinimized(s))) { DMFitPlaceAway(s, f); continue; }   // (a minimized window of the arrangement, 1.8.8 H2)
        if (s == fresh && DMIsZetsuWindow(s)) DMZetsuMove((UIWindow *)s, f, NO, nil);
        else if (s == fresh) {
            gStageFrameBypass = YES;
            [UIView performWithoutAnimation:^{ DMSetStageFrameSafe(s, f); [s layoutIfNeeded]; }];
            gStageFrameBypass = NO;
            // (and remembered as its place, Aerial 5.0's own remembered state included: a window opened from its Dock icon is zoomed out to
            // that state afterwards, so the tile was lost and the window came up at the default place, 2026-09-26 M1, Settings next to Twitter)
            DMSetStageIntent(s, f);
        } else {
            // (its tile is its intended place from the start of the slide, not only once the 0.36 s slide has ended: the check made when a new
            // window's app attaches (DMCascadeStage) found a third window "moved" from the default place mid-slide and put it back there -- a side
            // picked ~1 s after the prompt opened left the window in the middle, M1 and iPad 2, logic test 1.0.6. A Zetsu window's too: the passes that put
            // its windows back at their place after an unlock read it (DMZetsuAfterUnlock), and a launch Fit's question held as the screen went off slides
            // the tiles just then: the two old tiles went back to their old frames, the new window under one of them, 1.8.1 regression)
            DMTitleRecordEngineTo(s, f);   // (Fit to Window's placement: the title bar's frame from before follows it, P4-1)
            DMSetStageIntent(s, f);
            DMAerialMoveStage(s, f, nil);
        }
    }
    DMAutoHideAfterRetile();
}
// The answer to "which side?" for a third window: the chosen side is split in two (the new window on top, the window that was there below); the other
// side keeps its window at full height. side nil = the default arrangement: the new window takes the left half and the two others keep their
// places as far as they can (FitPlan.h: the left one to the top right, the right one below it), as the Stage Manager engine's no-choice.
static void DMSetSideChoiceGroup(NSString *newBundle, NSString *leftBundle, NSString *rightBundle, NSString *side) {
    gFitGroup = [NSMutableArray arrayWithObjects:newBundle, nil];
    if ([side isEqualToString:@"left"]) {
        [gFitGroup addObjectsFromArray:@[leftBundle, rightBundle]];
        gFitSlots = [@{newBundle: @"topleft", leftBundle: @"bottomleft", rightBundle: @"right"} mutableCopy];
    } else if ([side isEqualToString:@"right"]) {
        [gFitGroup addObjectsFromArray:@[rightBundle, leftBundle]];
        gFitSlots = [@{newBundle: @"topright", rightBundle: @"bottomright", leftBundle: @"left"} mutableCopy];
    } else {
        [gFitGroup addObjectsFromArray:@[leftBundle, rightBundle]];
        gFitSlots = [MSBDFitPlanKeepingPlaces(gFitGroup, @{leftBundle: @"left", rightBundle: @"right"}) mutableCopy];
    }
}
// Where the new (third) window's tile will be for a side choice, without changing the tiling that is in force.
// No Fit's window: the standard window size, made smaller if needed to fit the free area (below the status bar, above the Dock) with a margin, and
// centred in that area (common/WindowSize.h MSBDWindowNoFitIn, Stage Manager's too: DMSMNoFitPlace). At Window Size's Small or Large: that window,
// centred in the area already -- No Fit's window on every engine then (Zetsu's and MilkyWay4's stay where they opened).
static CGRect DMNoFitFrame(void) {
    if (gWindowSizeChoice != MSBDWindowSizeDefault) return DMNewWindowFrame();
    return MSBDWindowNoFitIn(DMLayoutFrame(@"center"), DMLayoutFrame(@"fill"));
}
static CGRect DMSideChoiceFrame(NSString *newBundle, NSString *leftBundle, NSString *rightBundle, NSString *side) {
    if ([side isEqualToString:@"none"]) return DMNoFitFrame();
    NSMutableArray *g = gFitGroup; NSMutableDictionary *sl = gFitSlots;
    DMSetSideChoiceGroup(newBundle, leftBundle, rightBundle, side);
    CGRect f = DMSlotFrame(newBundle);
    gFitGroup = g; gFitSlots = sl;
    return f;
}
static void DMMarkFreeWindow(NSString *bundleID) {
    if (!bundleID.length) return;
    if (!gFreeWindows) gFreeWindows = [NSMutableSet set];
    [gFreeWindows addObject:bundleID];
    [gFitGroup removeObject:bundleID]; [gFitSlots removeObjectForKey:bundleID];
    DMLog([NSString stringWithFormat:@"[fit] %@ opens free (No Fit): Fit to Window leaves it out", bundleID]);
    DMFitFullScreenBackFree(bundleID);   // (its app was full screen out of the tiles: the tile it left closes up now, KT's decision c)
}
// A minimized window of Fit's arrangement is shown again (1.8.8 H2, KT's decision A, 19 Nov: minimized tiled windows keep their tiles on every
// engine). It comes back into its tile, which the arrangement kept and where it was placed while it was out of sight (DMFitPlaceAway). The windows
// that opened on their own while every window of the arrangement was minimized (DMCascadeStage's mark) join the tiles with it now -- each a new
// window: the first tile, the others keeping their places (FitPlan.h), oldest first, with the regular windows over the tiles while there is room
// (MSBDFitWhenOneOpens) --, as on our Stage Manager engine a window that opened alone joins at a minimized window's return (DMSMAddToStage's
// open-in-tile with DMSMFitKeptAway). Called by DMSurfaceWindowForApp (its Dock icon, Command-Tab, the Mac Switcher, Spotlight) while the window is
// still minimized, so it flies out of the Dock straight into its tile. Before, nothing was tiled at a return: Settings minimized by Home with
// Clock full screen, Clock's Dock icon, then Settings' left two windows side by side that Fit had no arrangement for (Z11c of p03, Zetsu). A
// regular window -- placed by the user, or past four -- stays where it is unless one that opened on its own joins (as at a window's opening).
static void DMFitShownAgain(NSString *bundleID) {
    if (!DMFitEnabled() || !bundleID.length || ![gFitGroup containsObject:bundleID]) return;
    NSMutableArray<NSString *> *fresh = [NSMutableArray array];
    NSArray<NSString *> *part = DMFitAloneJoin(gFitGroup, fresh);   // (none opened on its own, or four take part already: nothing joins)
    if (!part) return;
    gFitGroup = [part mutableCopy];
    DMAssignTilesKeepingPlaces(nil);
    DM_FEATURE_MARK("fit-shown-again-joins");
    DMLog([NSString stringWithFormat:@"[fit] %@ shown again (it was minimized): %@ join(s) the tiles -- %@", bundleID, [fresh componentsJoinedByString:@", "], DMTilesText(gFitGroup, gFitSlots)]);
    gMoveKeepsOrder = YES;
    DMApplyGroupSlots(nil);
    gMoveKeepsOrder = NO;
    { extern void DMFitWatchSyncExtern(void); DMFitWatchSyncExtern(); }   // (the closure check: the group as it is now)
}
static void DMApplySideChoice(UIView *stage, NSString *newBundle, NSString *leftBundle, NSString *rightBundle, NSString *side) {
    // (a fourth window opened while the question was up: it tiled all four, this one included -- the late answer (or the 12 s default) rebuilt the
    //  group from the three it was asked for, and the fourth lost its tile without a word, iPad 2 Zetsu 7 Oct. The four tiles stand.)
    if (newBundle.length && [gFitGroup containsObject:newBundle]) {
        DMLog([NSString stringWithFormat:@"[aerial] %@ is tiled already (a fourth window joined while the side question was up): the answer is not applied", newBundle]);
        return;
    }
    if ([side isEqualToString:@"none"]) {   // No Fit: the window goes to the middle, the two tiles stay
        DMMarkFreeWindow(newBundle);
        CGRect c = DMNoFitFrame();
        if (stage && !CGRectIsNull(c)) { DMSetStageIntent(stage, c); DMTitleRecordEngineTo(stage, c); DMAerialMoveStage(stage, c, nil); }   // (as Fit's other placements, P4-1)
        return;
    }
    DMSetSideChoiceGroup(newBundle, leftBundle, rightBundle, side);
    DMApplyGroupSlots(nil);
    SEL front = DMAerialSel(@"_bringStageToFrontIfNeeded");
    // (it is the active window then, on every engine: MilkyWay4's moves bring each window they move to the front in the group's order, so the new
    //  one, moved first, ended behind the two it joined and the menu bar kept their app -- it comes to the front last, 1.8.1 item 13)
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (DMIsZetsuWindow(stage)) DMZetsuRaise((UIWindow *)stage);
        else if ([stage respondsToSelector:front]) ((void (*)(id, SEL))objc_msgSend)(stage, front);
        else if (DMActiveEngine() == DMEngineMilkyWay && stage.superview && !stage.hidden) { [stage.superview bringSubviewToFront:stage]; DMApplyWindowLevel(); }
    });
    DMLog([NSString stringWithFormat:@"[aerial] third window %@ placed on the %@ side", newBundle, side ?: @"default"]);
}
// Fit to Window has just been switched on: the windows that are open (up to four, the front ones) are tiled into their places.
static void DMTileOpenWindows(void) {
    [gFreeWindows removeAllObjects];   // (Fit to Window switched on again: every window takes part, No Fit ones too)
    NSMutableArray<UIView *> *open = [NSMutableArray array];
    for (UIView *s in DMAerialStages()) if (!s.hidden && !DMStageMinimized(s) && DMStageBundle(s).length) [open addObject:s];
    if (open.count < 2) return;
    NSArray<UIView *> *front = [[open reverseObjectEnumerator] allObjects];   // front first
    if (front.count > 4) front = [front subarrayWithRange:NSMakeRange(0, 4)];
    gFitGroup = [NSMutableArray array];
    for (UIView *s in front) [gFitGroup addObject:DMStageBundle(s)];
    DMAssignDefaultSlots();
    gMoveKeepsOrder = YES;
    DMApplyGroupSlots(nil);
    gMoveKeepsOrder = NO;
    DMLog([NSString stringWithFormat:@"[aerial] Fit to Window on: %lu open windows tiled", (unsigned long)front.count]);
}
// A new window is placed (tiled, cascaded) as soon as it is first seen, while it is still fading in, so it opens right in its place: before, it was
// placed only once the app had attached (~1.2 s later) and visibly jumped from the middle of the screen into its tile (measured on the iPad 2 with
// Aerial 3.0: 599 -> 379 pt wide from one frame to the next). The later call (when the app has attached) then only puts it back where we put it,
// in case the engine moved it meanwhile -- it does not tile again (that would ask "which side?" a second time).
// A window still in its opening zoom (Aerial 5.0 opens a window from a Dock icon small at the icon, with the app's holder scaled, and zooms it up):
// its sizes then read ~3x too big (2026-09-26, M1: Twitter was told 3139 x 2207 and laid itself out for that, then squeezed into its 943 x 676
// window, distorted with its traffic lights until full screen and back). Such a window is left alone until it has settled.
static BOOL DMStageStillZooming(UIView *stage) {
    if (!stage) return NO;
    CGAffineTransform t = stage.transform;   // (the zoom starts at ~0.3x; a window Aerial keeps scaled a few percent for good is settled: M1's StageStates has one at 1.03)
    NSNumber *born = objc_getAssociatedObject(stage, kA5BornKey);   // (an Aerial 5.0 window seen over 3 s ago has finished its zoom: a scale it still has is kept for good,
    BOOL old = born && CACurrentMediaTime() - born.doubleValue > 3.0;   //  iPad 2: YouTube left at 0.85 counted as opening forever, and its settled size never went out)
    if (!old && !CGAffineTransformIsIdentity(t) && (fabs(t.b) > 0.001 || fabs(t.c) > 0.001 || MIN(fabs(t.a), fabs(t.d)) < 0.9)) return YES;
    UIView *in = DMStageInnerView(stage);   // (its own transform is not a sign: Aerial keeps apps it does not resize scaled for good)
    CGSize screen = [UIScreen mainScreen].bounds.size;
    CGFloat big = MAX(screen.width, screen.height) * 1.02;
    CGFloat k = old ? MIN(hypot(t.a, t.b), hypot(t.c, t.d)) : 1.0;   // (a settled scale counts: its content is seen at that size)
    if (k < 0.01) k = 1.0;
    return in && (in.bounds.size.width * k > big || in.bounds.size.height * k > big);   // (bigger than the screen: not a settled window)
}
static const void *kStageCascadedKey = &kStageCascadedKey;
static const void *kStageOwnPlaceKey = &kStageOwnPlaceKey;   // (1.7.5 item 13: the frame a new window got as its own last place)
static void DMMarkOwnPlace(UIView *stage, CGRect frame) {
    if (stage && !CGRectIsNull(frame)) objc_setAssociatedObject(stage, kStageOwnPlaceKey, [NSValue valueWithCGRect:frame], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
// Opens at a place of its own: we hold where its window last was (gLastWindowFrames, kept until the app quits). New Windows Open at Fill asks it
// before the launch (Fit's side question, DMThirdWindowSides) and as the window comes (DMCascadeStage's Fill decision): one answer on every engine
// (review 1.8.3 F5: Aerial 3.0's cascade took its window with a last place for one without, so it opened at Fill out of Fit, where the question
// before had counted it in). Only that decision: the cascade's own place stays 1.8.2.2's (review P2-4). Zetsu's and MilkyWay4's adoption records the
// new place as it moves the window, so the cascade reads their own-place mark, made from this same record before the move (DMMarkOwnPlace). Stage
// Manager's own: DMSMOpensAtOwnSize.
static BOOL DMOpensAtOwnPlace(NSString *bundleID) { return bundleID.length && gLastWindowFrames[bundleID] != nil; }
// Where an Aerial window of this app opens: where we last had it (gLastWindowFrames, kept until the app quits), fitted into the desktop, else where
// a new window opens (the app's own size, Window Size's window, or Fill). One answer for our windowed launch, which asks Aerial for it (Aerial 3.0
// opens at the frame asked), and for the cascade, which moves the window Aerial opened by itself there (both 3.0 and 5.x). The launch asked only a
// new window's frame and the cascade left 3.0's window where 3.0 opened it while we held a place, so a window closed while its app ran came back at
// a new window's place on Aerial 3.0, where every other engine opens it where it was.
static CGRect DMAerialOpeningFor(NSString *bundleID, CGRect usable) {
    NSValue *remembered = bundleID.length ? gLastWindowFrames[bundleID] : nil;
    return remembered && !CGRectIsNull(usable) ? DMFitInto(remembered.CGRectValue, usable) : DMOpeningWindowFrameFor(bundleID);   // (where a new window opens: the app's own size, Window Size, or Fill)
}
// A window joins Fit's arrangement on this desktop -- it opens (DMCascadeStage) or comes from another desktop (MacSwitcher.h DMMSWFitBringHere) --
// while every window of the arrangement here is minimized (1.8.8 H2, KT's decision A, 19 Nov: minimized tiled windows keep their tiles on every
// engine). group: the arrangement's windows here, without it (each keeps its tile: DMFitKeepsTile); loose: the regular windows on screen. YES: it
// opens on its own, at its own size, as the first window -- not squeezed into a tile next to the empty ones (the owner's bug: with one app minimized,
// every app opened on its own was still squeezed into half the screen -- log: "0 other windows" then "2 windows tiled") --, and the arrangement
// stays for its windows' return; marked (kStageFitAloneKey), it joins them when one is shown again (DMFitShownAgain), as on our Stage Manager
// engine. NO: it joins as always -- a tiled window is on screen; or, with regular windows on screen, it is tiled with them as a new set and the
// minimized windows' tiles go (our Stage Manager engine's join the same: no window of the arrangement among its windows, DMSMFitKeptAway) --
// unless it is a window of the arrangement itself: the full-screen record's app with its way back, which DMFitFullScreenOpensNew just marked back
// (our Stage Manager engine counts it so by the tile it kept). That one joins with the windows on screen, the first tile, and the minimized
// windows keep theirs: before, they were forgotten -- Settings left, Clock right, Clock's green, Home, Maps from the Dock, Clock's Dock icon gave
// Clock and Maps the halves, and Settings came back at its old half over Clock, in no tile (Stage Manager's row 12; the H2-H5 review, finding 1).
// The Mac Switcher's join forgot this desktop's minimized tiles at every window brought here (the H2-H5 review, finding 3).
static BOOL DMFitOpensBesideMinimized(UIView *stage, NSString *me, NSMutableArray<NSString *> *group, NSArray<NSString *> *loose) {
    if (!group.count) return NO;
    for (NSString *b in group) if (DMStageTakesPartInFit(DMStageForBundle(b))) return NO;   // (a tiled window on screen: it joins as always)
    if (!loose.count) {
        DM_FEATURE_MARK("fit-opens-alone-minimized-keep-tiles");
        if (stage) objc_setAssociatedObject(stage, kStageFitAloneKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMLog([NSString stringWithFormat:@"[fit] %@ opens on its own: the %lu tiled window(s) are minimized and keep their tiles (%@) -- it joins them when one comes back", me, (unsigned long)group.count, DMTilesText(group, gFitSlots)]);
        return YES;
    }
    if (![gFSFitBundle isEqualToString:me] || !gFSFitGroup) { for (NSString *b in [group copy]) DMFitGroupForget(b); [group removeAllObjects]; }
    return NO;
}
static void DMMarkStagePlaced(UIView *stage, CGRect frame) {
    if (!stage) return;
    objc_setAssociatedObject(stage, kStageCascadedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    DMSetStageIntent(stage, frame);
    DMLog([NSString stringWithFormat:@"[cascade] %@: opened where it was asked for (%@): kept there", DMStageBundle(stage), NSStringFromCGRect(frame)]);
}
static void DMCascadeStage(UIView *stage) {
    extern BOOL gRestoringWindowsFlag(void);
    if (gRestoringWindowsFlag()) return;   // windows being brought back after a respring are put where they were, not tiled or cascaded
    extern BOOL DMSofaRelaunchKeepsFrame(NSString *bundleID);
    if (DMSofaRelaunchKeepsFrame(DMStageBundle(stage))) {   // SofaScore's quick relaunch reopens it exactly where it was (no remembered frame, no tiling)
        extern CGRect DMSofaRelaunchPlaced(UIView *stage);
        CGRect f = DMSofaRelaunchPlaced(stage), cur = stage.frame;
        objc_setAssociatedObject(stage, kStageCascadedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMSetStageIntent(stage, f);
        if (fabs(f.origin.x - cur.origin.x) > 1.0 || fabs(f.origin.y - cur.origin.y) > 1.0 || fabs(f.size.width - cur.size.width) > 1.0 || fabs(f.size.height - cur.size.height) > 1.0) {
            DMLog([NSString stringWithFormat:@"[sofa] relaunch: the engine reopened it at %@, put back at %@", NSStringFromCGRect(cur), NSStringFromCGRect(f)]);
            gMoveKeepsOrder = YES; DMAerialMoveStage(stage, f, nil); gMoveKeepsOrder = NO;
        }
        return;
    }
    if ([objc_getAssociatedObject(stage, kStageCascadedKey) boolValue]) {
        extern void DMA5HoldEntranceFrameNow(UIView *stage);
        if (objc_getAssociatedObject(stage, kA5EntranceTargetKey)) {   // (just flown in from full screen: put back at once, no move animation)
            DMA5HoldEntranceFrameNow(stage);
            if (objc_getAssociatedObject(stage, kA5EntranceTargetKey)) return;   // (still held; a hold that has just ended falls through to the check below)
        }
        NSValue *intent = objc_getAssociatedObject(stage, kStageIntentKey);
        CGRect want = intent ? intent.CGRectValue : CGRectNull, f = stage.frame;
        if (!CGRectIsNull(want) && !DMStageMinimized(stage) && !DMIsZetsuWindow(stage) && !DMStageStillZooming(stage)
            && (fabs(want.origin.x - f.origin.x) > 1.0 || fabs(want.origin.y - f.origin.y) > 1.0 || fabs(want.size.width - f.size.width) > 1.0 || fabs(want.size.height - f.size.height) > 1.0)) {
            DMLog([NSString stringWithFormat:@"[cascade] %@: moved from where it was placed (%@ -> %@): put back", DMStageBundle(stage), NSStringFromCGRect(want), NSStringFromCGRect(f)]);
            DMAerialMoveStage(stage, want, nil);
        }
        return;
    }
    objc_setAssociatedObject(stage, kStageCascadedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UIWindow *win = [stage isKindOfClass:[UIWindow class]] ? (UIWindow *)stage : (stage.window ?: DMWindowLayer());   // (a Zetsu window IS a UIWindow)
    NSMutableArray<UIView *> *others = [NSMutableArray array];
    for (UIView *s in DMAerialStages()) if (s != stage && !s.hidden && !DMStageMinimized(s) && DMStageBundle(s).length) [others addObject:s];
    NSString *me = DMStageBundle(stage);
    CGRect base = stage.frame, usable = DMLayoutFrame(@"fill");
    BOOL fitOn = DMFitEnabled();
    DMLog([NSString stringWithFormat:@"[cascade] %@ frame %@, %lu other windows, fit to window %d", me, NSStringFromCGRect(base), (unsigned long)others.count, fitOn]);
    if (!win || !me.length || CGRectIsNull(usable) || CGRectIsEmpty(base)) { DMLog([NSString stringWithFormat:@"[cascade] %@: nothing to do (window %d, usable %@)", me, win != nil, NSStringFromCGRect(usable)]); return; }
    // (Aerial, a window asked to open at a place of the user's -- the green light's way back to where it was, a Window menu layout -- that came with
    //  no entrance cover (the cover's entrance places it and marks it so: DMAerial5BeginEntrance, DMBeginStageEntrance): kept there and marked
    //  placed, as Zetsu's and MilkyWay4's adoption marks theirs (DMMarkStagePlaced); the way back gives it its tile 0.6 s later (DMWindowLayout:
    //  DMFitRejoinAfterFullScreen). It went through Fit's part below as a new window first, tiled with the windows on screen, then the way back put
    //  it into its tile: with the other tiles minimized it was logged and marked as opened on its own, or tiled with a window that had, which was
    //  then left on its half, outside the tiles -- the H2-H5 review, finding 5)
    CGRect askedAt = CGRectNull;
    if (DMActiveEngine() == DMEngineAerial && DMAerialAskedPlaceTake(me, &askedAt)) {
        if (fabs(askedAt.origin.x - base.origin.x) > 1.0 || fabs(askedAt.origin.y - base.origin.y) > 1.0 || fabs(askedAt.size.width - base.size.width) > 1.0 || fabs(askedAt.size.height - base.size.height) > 1.0) {
            gStageFrameBypass = YES;
            [UIView performWithoutAnimation:^{ DMSetStageFrameSafe(stage, askedAt); [stage layoutIfNeeded]; }];
            gStageFrameBypass = NO;
        }
        DM_FEATURE_MARK("aerial-asked-place-no-cover");
        DMMarkStagePlaced(stage, askedAt);
        if (gAerialFlavor == 5 && !DMTestFlag("/tmp/msb-a5-nohold")) DMA5HoldStageAt(stage, askedAt, CACurrentMediaTime() + 1.5);
        return;
    }
    // Aerial 5.0 remembers every app's last window frame itself and reopens the app there (requested: Settings, opened as the only window with Fit to
    // Window off, came back at the half-screen size it last had while tiled -- log: our size 841x607 sent, then Aerial's own 481x559). On 3.0 a
    // hook kept Aerial from doing that; on 5.0 nothing of Aerial's may be hooked, so the new window is moved here instead: to where we last had
    // it (kept until the app quits, like on 3.0), or else to our default place. Fit to Window and the overlap nudge below then work from that.
    // (launched straight into its place after the side question: its frame is already the one we asked for -- the tile, or No Fit's centred
    //  frame -- so Aerial 5.0's remembered frame is not "corrected" to the default place / an old tile; logic test 1.0.7)
    BOOL preLaunched = [gPreSideBundle isEqualToString:me] && CACurrentMediaTime() < gPreSideUntil;
    NSValue *ownMark = objc_getAssociatedObject(stage, kStageOwnPlaceKey);   // (Zetsu, MilkyWay4: opened at its own last place -- DMMarkOwnPlace)
    objc_setAssociatedObject(stage, kStageOwnPlaceKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    BOOL ownPlace = ownMark && fabs(ownMark.CGRectValue.origin.x - base.origin.x) <= 1.0 && fabs(ownMark.CGRectValue.origin.y - base.origin.y) <= 1.0
                    && fabs(ownMark.CGRectValue.size.width - base.size.width) <= 1.0 && fabs(ownMark.CGRectValue.size.height - base.size.height) <= 1.0;
    int app = DMAppSizeOf(me);   // (App Window Sizes, 1.8.8: the app's own size, or none -- with none every line below is 1.8.7's)
    // (Aerial 3.0 opens the window of an icon tap at its own size -- nothing of ours asked for it: it is moved here to where a new window opens, as
    //  on 5.x, at every Window Size: Default's middle place too, as on every engine (it kept 3.0's own frame at Default), or Fill, or the app's own
    //  size -- and to where we last had it when we hold that, as 5.x's: a window closed while its app runs; it stayed as 3.0 opened it, review P2-4)
    BOOL a3Sized = gAerialFlavor == 3 && DMActiveEngine() == DMEngineAerial;
    if (DMActiveEngine() == DMEngineAerial && !gLastWindowFrames[me]) DMBehindDockSet(me, NO, @"its window opens with no place of its own kept (App Window Sizes)");   // (every flavour, as MilkyWay4's DMEnlargeNewWindow and Zetsu's adopt: review R1)
    if ((gAerialFlavor == 5 || a3Sized) && !preLaunched) {
        NSValue *remembered = gLastWindowFrames[me];
        if (remembered) ownPlace = YES;
        CGRect want = DMAerialOpeningFor(me, usable);   // (where we last had it, else where a new window opens: the app's own size, Window Size, or Fill)
        if (!CGRectIsNull(want) && (fabs(want.size.width - base.size.width) > 4.0 || fabs(want.size.height - base.size.height) > 4.0 || fabs(want.origin.x - base.origin.x) > 4.0 || fabs(want.origin.y - base.origin.y) > 4.0)) {
            DMLog([NSString stringWithFormat:@"[cascade] %@: Aerial %@ opened it at its own place %@, moved to %@ %@", me, a3Sized ? @"3.0" : @"5.x", NSStringFromCGRect(base),
                   remembered ? @"where we last had it" : MSBDAppSizeValid(app) ? [NSString stringWithFormat:@"the app's own size (App Window Sizes %s)", MSBDAppSizeName(app)] : gNewWindowsFill ? @"Fill (New Windows Open at Fill)" : [NSString stringWithFormat:@"where a new window opens (Window Size %s)", MSBDWindowSizeName(gWindowSizeChoice)], NSStringFromCGRect(want)]);
            gStageFrameBypass = YES;
            [UIView performWithoutAnimation:^{ DMSetStageFrameSafe(stage, want); [stage layoutIfNeeded]; }];
            gStageFrameBypass = NO;
            DMSetStageIntent(stage, want);
            base = want;
        }
    }

    // New Windows Open at Fill (1.8.3 item 2, common/WindowSize.h): a window that opens with no place of its own is at Fill -- the launch asked for it
    // there; one an engine opened elsewhere by itself (MilkyWay4's own, Aerial 3.0's at its size) is put there now, before it is drawn --, and Fit to
    // Window leaves it out: no side question, no tile taken from the others; a free window as No Fit's is. A place of its own here is also, on
    // Aerial, a last place we hold (DMOpensAtOwnPlace), as the question before the launch counts it (review 1.8.3 F5). With the new switches off the
    // cascade is 1.8.2.2's, but for Aerial 3.0: the middle place at Default, as 5.x's, and where we last had it, as 5.x's (review P2-4 kept 3.0's own
    // place out of the cascade's own-place rule while 3.0 did not reopen there).
    // (App Window Sizes, 1.8.8: an app at Fill of its own is put there the same way, Open at Fill on or off; an app with another size of its own is
    //  not, Open at Fill on or not -- its own size wins, common/AppWindowSize.h MSBDOpeningSize; with no entry the switch decides as before. 381d:
    //  such a window is not free -- Fit to Window tiles it below like any other window; only Fill is left out)
    BOOL own = ownPlace || (DMActiveEngine() == DMEngineAerial && DMOpensAtOwnPlace(me));
    BOOL atFill = MSBDNewWindowAtFill(MSBDOpeningSize(app, gWindowSizeChoice, gNewWindowsFill) == kMSBDOpenFill, own, preLaunched);
    // (a window of the app a full-screen record names opening here, not free: the app is back as a window -- the record ends when it keeps no way
    //  back (App Window Sizes' forget), else it is marked so: DMFitFullScreenOpensNew, the review of G1-G2; free, at Fill, it closes the tile up
    //  at the free mark below instead, KT's decision c)
    if (!fitOn || !MSBDOpensFree(app, gNewWindowsFill, own, preLaunched)) DMFitFullScreenOpensNew(me);
    if (atFill) {
        DM_FEATURE_MARK("new-windows-fill-adopt");
        if (fabs(base.origin.x - usable.origin.x) > 1.0 || fabs(base.origin.y - usable.origin.y) > 1.0 || fabs(base.size.width - usable.size.width) > 1.0 || fabs(base.size.height - usable.size.height) > 1.0) {
            if (DMIsZetsuWindow(stage)) DMZetsuMove((UIWindow *)stage, usable, NO, nil);
            else {
                gStageFrameBypass = YES;
                [UIView performWithoutAnimation:^{ DMSetStageFrameSafe(stage, usable); [stage layoutIfNeeded]; }];
                gStageFrameBypass = NO;
            }
        }
        if (!DMIsZetsuWindow(stage)) DMSetStageIntent(stage, usable);
        if (fitOn) DMMarkFreeWindow(me);
        DMLog([NSString stringWithFormat:@"[cascade] %@ opens at Fill %@ (%@%@)", me, NSStringFromCGRect(usable), MSBDAppSizeValid(app) ? @"its own size, App Window Sizes" : @"New Windows Open at Fill", fitOn ? @"; Fit to Window leaves it out" : @""]);
        return;
    }
    if (fitOn && [gFreeWindows containsObject:me]) goto regularWindow;   // (a free window, No Fit)
    if (fitOn) {
        if (!gFitGroup) gFitGroup = [NSMutableArray array];
        // Windows that have gone (closed, or on another desktop: no stage here), windows on their way out (closing, to full screen) and hidden ones
        // leave the arrangement. A minimized window stays in it with its tile (1.8.8 H2, KT's decision A, 19 Nov: minimized tiled windows keep their
        // tiles on every engine, as our Stage Manager engine keeps them -- DMSMFitKeptAway), and comes back into it (DMFitShownAgain). Before, every
        // window not on screen left it here: Settings minimized by Home while Clock was full screen, Clock's Dock icon, and Settings shown again
        // was in no tile (Z11c, Z11 of p03 on the iPad 2, Zetsu; Aerial and MilkyWay4 the same).
        for (NSString *b in [gFitGroup copy]) if (!DMFitKeepsTile(DMStageForBundle(b))) [gFitGroup removeObject:b];
        [gFitGroup removeObject:me];
        // Requirement: with four windows already tiled into the quarters, a fifth (and every one after it) opens as a regular window over them and the four
        // keep their places. Before, the "every open window takes part" step below pulled the extra windows into the group and trimmed it back to
        // three plus the new one, so the newest window replaced a tile.
        // (also counted from the windows actually open: after a respring the restored windows are put back where they were but are not in
        // gFitGroup yet, and a fifth window then joined the tiling and took the top-left quarter from one of the four -- Phase 2b, M1)
        // Every window that is open takes part, also one that was dragged, resized or given a layout by hand (those are taken out of the group
        // when that happens, so a moved first window used to make the next launch open untiled), or that was open before Fit to Window went on:
        // the regular windows over the tiles join with this one while there is room (the one rule of every engine, FitPlan.h MSBDFitWhenOneOpens --
        // newest first, the front one first; a No Fit window does not count: it was one of the four here, where Stage Manager tiles a fourth).
        NSMutableArray<NSString *> *loose = [NSMutableArray array];
        for (UIView *o in others.reverseObjectEnumerator) {
            NSString *b = DMStageBundle(o);
            if (b.length && ![b isEqualToString:me] && ![gFitGroup containsObject:b] && ![loose containsObject:b] && DMStageTakesPartInFit(o)) [loose addObject:b];
        }
        // Every window of the arrangement minimized (1.8.8 H2): it opens on its own, or joins them -- DMFitOpensBesideMinimized, the rule the Mac
        // Switcher's join takes too (MacSwitcher.h DMMSWFitBringHere).
        if (DMFitOpensBesideMinimized(stage, me, gFitGroup, loose)) goto regularWindow;
        NSArray<NSString *> *joined = MSBDFitWhenOneOpens(me, gFitGroup, loose);
        if (DMTestFlag("/tmp/msb-fitloose-asbuilt"))   // (debug: as before 1.8.0 -- a No Fit window counted among the four, the regular windows back to front)
            joined = others.count >= 4 ? nil : MSBDFitWhenOneOpens(me, gFitGroup, [[loose reverseObjectEnumerator] allObjects]);
        if (!joined) {
            DMLog([NSString stringWithFormat:@"[aerial] Fit to Window: four windows take part already (%lu tiled, %lu regular over them), %@ opens as a regular window over them", (unsigned long)gFitGroup.count, (unsigned long)loose.count, me]);
            goto regularWindow;
        }
        gFitGroup = [joined mutableCopy];
        [gFitGroup removeObject:me];   // (the others: this window goes in front of them below)
        for (NSString *b in loose) [gFitSlots removeObjectForKey:b];   // (a regular window joins as a new one: a tile it had before is no place of it now)
        // Two windows each cover a side and a third opens: ask on which side it goes. (Both on screen, as the question before a launch counts them --
        // DMThirdWindowSides, our Stage Manager engine's DMSMFitAsksAbout --: with one of them minimized it takes the first tile, the others keeping
        // their places, 1.8.8 H2.)
        if (gFitGroup.count == 2) {
            UIView *a = DMStageForBundle(gFitGroup[0]), *b = DMStageForBundle(gFitGroup[1]);
            if (!DMStageTakesPartInFit(a) || !DMStageTakesPartInFit(b)) a = b = nil;
            NSString *sa = a ? DMSlotNameForFrame(a.frame) : nil, *sb = b ? DMSlotNameForFrame(b.frame) : nil;
            NSString *leftBundle = [sa isEqualToString:@"left"] ? gFitGroup[0] : ([sb isEqualToString:@"left"] ? gFitGroup[1] : nil);
            NSString *rightBundle = [sa isEqualToString:@"right"] ? gFitGroup[0] : ([sb isEqualToString:@"right"] ? gFitGroup[1] : nil);
            if (leftBundle && rightBundle) {
                if ([gPreSideBundle isEqualToString:me] && CACurrentMediaTime() < gPreSideUntil) {   // (asked before the launch: the choice is applied, not asked again)
                    NSString *side = gPreSide.length ? gPreSide : nil; gPreSideBundle = nil;
                    if ([side isEqualToString:@"none"]) { DMMarkFreeWindow(me); if (!DMIsZetsuWindow(stage)) DMSetStageIntent(stage, base); goto regularWindow; }   // (No Fit: an ordinary window in the middle)
                    DMApplySideChoice(stage, me, leftBundle, rightBundle, side);
                    return;
                }
                DMPromptForSide(stage, me, leftBundle, rightBundle); return;
            }
        }
        [gFitGroup insertObject:me atIndex:0];   // (it and at most three others: MSBDFitWhenOneOpens)
        if (gFitGroup.count >= 2) {
            DMAssignTilesKeepingPlaces(me);   // (it takes the first tile, the regular windows that joined the next ones; the others keep their places as far as they can -- FitPlan.h)
            DMApplyGroupSlots(stage);
            SEL front = DMAerialSel(@"_bringStageToFrontIfNeeded");
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{   // (the active window, on every engine: DMApplySideChoice)
                if (DMIsZetsuWindow(stage)) DMZetsuRaise((UIWindow *)stage);
                else if ([stage respondsToSelector:front]) ((void (*)(id, SEL))objc_msgSend)(stage, front);
                else if (DMActiveEngine() == DMEngineMilkyWay && stage.superview && !stage.hidden) { [stage.superview bringSubviewToFront:stage]; DMApplyWindowLevel(); }
            });
            DMLog([NSString stringWithFormat:@"[aerial] Fit to Window: %lu windows tiled (%@ first)", (unsigned long)gFitGroup.count, me]);
            return;
        }
        // the first window: opens as usual (below, it is only kept off any other window)
    } else {
        gFitGroup = nil; gFitSlots = nil;   // Fit to Window is off: nothing is tiled any more
    }
regularWindow:;
    if ([gFreeWindows containsObject:me]) return;   // (No Fit: it stays in the middle, where it was opened, even over the tiles)

    // Kept off the other windows by the engines' one rule (common/WindowSize.h MSBDWindowCascadeIn, our Stage Manager engine's too: DMSMJoinAttributes):
    // over another window it is moved on 50 pt right and 44 down a step, or up and left, until its corner is clear of every other window's, inside
    // the desktop -- it no longer reaches 30 pt past the desktop's bottom, under the Dock, as Stage Manager's windows never did.
    // (1.7.5 item 13: a window back at its own last place -- where we last had it, kept until the app quits -- stays there, over whatever it was over
    //  before, as a Mac app's window comes back at its saved frame; only a window that would sit right on another one (their top-left corners within
    //  34 pt: its title bar hidden under the other's) is still moved on. Before, a Zetsu window reopened right after its close went from {250, 124}
    //  to {300, 152} "so it does not sit over another window" -- A12Z 18.5, 1.7.4 R1 --, and the other engines' the same.)
    CGRect otherFrames[32]; int nOthers = 0;
    for (UIView *o in others) if (nOthers < 32) otherFrames[nOthers++] = o.frame;
    int how = MSBDCascadeStays;
    CGRect pick = MSBDWindowCascadeIn(base, otherFrames, nOthers, usable, ownPlace, &how);
    if (how == MSBDCascadeOwnKept) {
        DM_FEATURE_MARK("cascade-keeps-own-place");
        DMLog([NSString stringWithFormat:@"[cascade] %@ came back at its own last place %@: kept there", me, NSStringFromCGRect(base)]);
        return;
    }
    if (CGRectEqualToRect(pick, base)) return;
    DMLog([NSString stringWithFormat:@"[aerial] new window of %@ placed at %@ (was %@) so it does not sit over another window", me, NSStringFromCGRect(pick), NSStringFromCGRect(base)]);
    if (DMIsZetsuWindow(stage)) { DMZetsuMove((UIWindow *)stage, pick, NO, nil); return; }
    gStageFrameBypass = YES;
    [UIView performWithoutAnimation:^{ DMSetStageFrameSafe(stage, pick); [stage layoutIfNeeded]; }];
    gStageFrameBypass = NO;
    // (an intended place set above (Aerial 5.0: the default place) follows the nudge: the check when the app attaches otherwise put the window
    // back over the other one, M1 logic test 1.0.6, Twitter with Fit to Window off)
    if (objc_getAssociatedObject(stage, kStageIntentKey)) DMSetStageIntent(stage, pick);
}
static void DMStyleStage(UIView *stage) {
    if (!gStyleMilkyWay) return;
    DMDarkenStageBase(stage);
    CGFloat W = stage.bounds.size.width, H = stage.bounds.size.height;
    if (W < 120.0 || H < 120.0) return;
    if ([objc_getAssociatedObject(stage, kStageClosingKey) boolValue]) return;   // leaving: the swap to the real full-screen app is being set up
    BOOL dark = DMSystemInterfaceStyle() == UIUserInterfaceStyleDark;
    BOOL entering = [objc_getAssociatedObject(stage, kStageEnteringKey) boolValue];
    if (!entering && !objc_getAssociatedObject(stage, kStageCascadedKey) && !(gVeilColor && gVeilSnap && gStageCover && CACurrentMediaTime() - gVeilColorTime < 6.0)) {
        __weak UIView *ws = stage;   // a new window: placed right away, while it fades in (see DMCascadeStage); not from inside this layout pass
        objc_setAssociatedObject(stage, kStageCascadedKey, @NO, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        dispatch_async(dispatch_get_main_queue(), ^{ UIView *st = ws; if (st && !st.hidden && ![objc_getAssociatedObject(st, kStageCascadedKey) boolValue]) DMCascadeStage(st); });
    }
    if (!MSBDGenieFlies(stage)) stage.clipsToBounds = YES;   // (not cut off on its way into the Dock)
    if (!entering) stage.layer.cornerRadius = kMilkyWayCorner;   // while the window flies in, the entrance animation owns the radius
    stage.layer.cornerCurve = kCACornerCurveContinuous;
    stage.layer.borderWidth = 0.5;
    stage.layer.borderColor = (dark ? [UIColor colorWithWhite:1.0 alpha:0.16] : [UIColor colorWithWhite:0.0 alpha:0.14]).CGColor;

    UIView *inner = DMStageInnerView(stage);
    if (inner) {
        inner.frame = CGRectMake(0, kStageBarHeight, W, H - kStageBarHeight);
        inner.layer.cornerRadius = 0.0;
    }
    if (!inner) {   // the app's scene is not attached yet (a cold launch): look again shortly, this layout pass is not repeated by itself
        NSNumber *tries = objc_getAssociatedObject(stage, kStageInnerRetryKey);
        if (tries.intValue < 80) {
            objc_setAssociatedObject(stage, kStageInnerRetryKey, @(tries.intValue + 1), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            __weak UIView *weakStage = stage;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.08 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [weakStage setNeedsLayout]; });
        }
    }
    if (inner && !objc_getAssociatedObject(stage, kStageVeilKey)) {
        BOOL fromFullScreen = gVeilColor && gVeilSnap && gStageCover && CACurrentMediaTime() - gVeilColorTime < 6.0;
        objc_setAssociatedObject(stage, kStageVeilKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (!fromFullScreen) {   // opened some other way (Aerial's toggle, a Home Screen launch): its first settled place is the one to keep
            __weak UIView *weakStage = stage;
            // While the app loads it may show a blank white screen; the window shows the system background colour until the app has settled.
            UIView *veil = [[UIView alloc] initWithFrame:inner.frame];
            veil.accessibilityIdentifier = @"MSBVeil-new";
            veil.backgroundColor = [UIColor systemBackgroundColor];
            veil.userInteractionEnabled = NO;
            [stage insertSubview:veil aboveSubview:inner];
            objc_setAssociatedObject(stage, kStageVeilViewKey, veil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(veil, kVeilQuickKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            DMVeilCheck(stage, veil, CACurrentMediaTime());
            dispatch_async(dispatch_get_main_queue(), ^{ UIView *s = weakStage; if (s) DMCascadeStage(s); });
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                UIView *s = weakStage;
                if (s && !objc_getAssociatedObject(s, kStageIntentKey)) DMRememberStageFrame(s);
            });
        }
        if (fromFullScreen) {
            objc_setAssociatedObject(stage, kStageEnteringKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // Aerial's own fade / scale-in stops right now
            // (green with no place of its own: placed as any new window first, then flown there -- as Aerial 5.x's, DMAerialGreenOpensNew)
            BOOL asNew = DMAerialGreenOpensNew(DMStageBundle(stage));
            dispatch_async(dispatch_get_main_queue(), ^{ if (asNew) DMCascadeStage(stage); DMBeginStageEntrance(stage, inner); });   // not from inside the layout pass itself
        }
    }
    UIView *veilView = objc_getAssociatedObject(stage, kStageVeilViewKey);
    if (veilView.superview == stage && inner) veilView.frame = inner.frame;   // the veil always covers exactly the content area
    UIView *bar = objc_getAssociatedObject(stage, kStageBarKey);
    if (!bar) {
        bar = [[UIView alloc] init];
        bar.userInteractionEnabled = NO;
        objc_setAssociatedObject(stage, kStageBarKey, bar, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (inner) [stage insertSubview:bar aboveSubview:inner]; else [stage addSubview:bar];
    }
    bar.frame = CGRectMake(0, 0, W, kStageBarHeight);
    bar.backgroundColor = dark ? [UIColor colorWithWhite:0.19 alpha:1.0] : [UIColor colorWithWhite:0.91 alpha:1.0];
    UIView *drag = DMStageValue(stage, @[@"_dragAreaView"]);
    if ([drag isKindOfClass:[UIView class]]) drag.frame = CGRectMake(0, 0, W, kStageBarHeight);   // Aerial's move strip is the title bar
    // Aerial's white corner resize handles stay where they are and keep working, but cannot be seen; the bottom scale pill is disabled so bottom-edge scroll drags go to the app.
    for (NSString *key in @[@"_handleBL", @"_handleBR", @"_handleTL", @"_handleTR"]) {
        UIView *h = DMStageValue(stage, @[key]);
        if ([h isKindOfClass:[UIView class]] && !h.hidden) h.alpha = 0.011;   // just above the 0.01 a view needs to be touchable
    }
    UIView *minus3 = DMStageValue(stage, @[@"_minusHandle"]);
    if ([minus3 isKindOfClass:[UIView class]]) { minus3.hidden = YES; minus3.alpha = 0.0; minus3.userInteractionEnabled = NO; }
    // A small diagonal grip at each BOTTOM corner — the two that actually resize the window (Aerial's own -handleResizeBL:/
    // -handleResizeBR:; the top corners only trim the content inset, confirmed live via methsearch_AerialStage). Purely
    // decorative: a plain, non-interactive subview placed where the real (invisible, alpha 0.011 above) handle already is,
    // so it only shows when dragging that spot would actually resize the window — hidden the moment Aerial itself hides that
    // handle (a locked window, mid-trim, etc.), and while the window is flying in (kStageEnteringKey), same as the rest of
    // this function's chrome not being drawn yet.
    if (inner && !entering) {
        for (int side = 0; side < 2; side++) {   // 0 = bottom-left, 1 = bottom-right
            NSString *handleKey = side == 0 ? @"_handleBL" : @"_handleBR";
            const void *gripKey = side == 0 ? kStageGripBLKey : kStageGripBRKey;
            UIView *handle = DMStageValue(stage, @[handleKey]);
            UIView *grip = objc_getAssociatedObject(stage, gripKey);
            if (!grip) {
                grip = DMMakeResizeGrip();
                objc_setAssociatedObject(stage, gripKey, grip, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                [stage insertSubview:grip aboveSubview:inner];
            }
            BOOL handleLive = [handle isKindOfClass:[UIView class]] && !handle.hidden;
            grip.hidden = !handleLive || !DMShowResizeHandlesForStage(stage);
            if (handleLive) {
                grip.backgroundColor = DMResizeGripColorFor(DMStageBundle(stage), dark);
                grip.transform = CGAffineTransformMakeRotation(side == 0 ? -M_PI_4 : M_PI_4);   // "/" bottom-left, "\" bottom-right
                grip.center = CGPointMake(side == 0 ? kMilkyWayCorner : (W - kMilkyWayCorner), H - kMilkyWayCorner);
            }
        }
    }
    UIView *menu = DMStageValue(stage, @[@"_menuButton", @"menuButton"]);
    if ([menu isKindOfClass:[UIView class]]) { menu.hidden = YES; menu.alpha = 0.0; menu.userInteractionEnabled = NO; }   // Aerial's "···" controls menu is not wanted; the Window menu does its job
    DMStageLights *lights = objc_getAssociatedObject(stage, kStageLightsKey);
    if (!lights) {
        lights = [[DMStageLights alloc] initWithStage:stage];
        objc_setAssociatedObject(stage, kStageLightsKey, lights, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [stage addSubview:lights];
    }
    DMTitleTapAttach(stage, kDMTitleAerial);   // (Aerial 3.0's title strip: its double tap, TitleBarTap.h)
    lights.frame = CGRectMake(4.0, 0, 3 * kLightCell, kStageBarHeight);
    [stage bringSubviewToFront:lights];
    DMPinSyncBarButton(stage, DMPinStageKeyForBundle(DMStageBundle(stage)), NO, [DMActiveBundleForLights() isEqualToString:DMStageBundle(stage)]);
    if ([objc_getAssociatedObject(stage, kStageDropKey) boolValue]) {   // the lights arrive from the status bar
        objc_setAssociatedObject(stage, kStageDropKey, @NO, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        lights.alpha = 0.0;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.12 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMDropLights(stage, lights); });
    }

    // tell the app its size now that the content area is ours
    if (inner) {
        CGSize size = inner.bounds.size;
        NSValue *committed = objc_getAssociatedObject(stage, kStageCommitKey);
        if ((!committed || !CGSizeEqualToSize(committed.CGSizeValue, size)) && !(entering && committed)) {
            objc_setAssociatedObject(stage, kStageCommitKey, [NSValue valueWithCGSize:size], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            __weak UIView *weakStage = stage;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.04 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                UIView *s = weakStage, *in = s ? DMStageInnerView(s) : nil;
                NSString *bundleID = s ? DMStageBundle(s) : nil;
                if (!in || !bundleID.length || [objc_getAssociatedObject(s, kStageClosingKey) boolValue]) return;
                CGRect screen = [in convertRect:in.bounds toView:nil];
                ((void (*)(id, SEL, id, CGRect))objc_msgSend)((id)objc_getClass("AerialCore"), DMAerialSel(@"applySceneFrameForBundle:frame:"), bundleID, screen);
                DMLog([NSString stringWithFormat:@"[aerial] committed %@ scene frame %@", bundleID, NSStringFromCGRect(screen)]);
            });
        }
    }
}
// The window comes out of the full-screen app: it starts as the full screen (showing the frozen picture of the app, so the cover can go without
// anything moving), then springs into its place while the picture eases into the smaller content area. Aerial's own entrance (a fade with a
// small scale-up) is switched off for the moment, and the picture stays over the app until the app has settled in its new size.
static void DMBeginStageEntrance(UIView *stage, UIView *inner) {
    UIWindow *host = DMStatusBarWindow();
    UIView *snap = gVeilSnap;
    if (!host || !snap || !gStageCover) { objc_setAssociatedObject(stage, kStageEnteringKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); return; }
    // (placed by the entrance, as Aerial 5.x's (DMAerial5BeginEntrance): where it was asked to come back, or where DMCascadeStage put it as a new
    //  window just before. Unmarked, the layout pass after the flight took it for a new window and tiled or moved it again, its tile from before
    //  full screen given back in the default order)
    objc_setAssociatedObject(stage, kStageCascadedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    CGRect target = stage.frame;
    CGSize sc = host.bounds.size, ss = snap.bounds.size;
    objc_setAssociatedObject(stage, kStageEnteringKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(stage, kStageDropKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    UIView *veil = [[UIView alloc] initWithFrame:CGRectMake(0, kStageBarHeight, sc.width, sc.height)];
    veil.accessibilityIdentifier = @"MSBVeil-entrance";
    veil.backgroundColor = gVeilColor;
    veil.clipsToBounds = YES;
    veil.userInteractionEnabled = NO;
    snap.layer.anchorPoint = CGPointZero;
    snap.frame = CGRectMake(0, 0, ss.width, ss.height);
    snap.transform = CGAffineTransformIdentity;
    [veil addSubview:snap];
    [stage insertSubview:veil aboveSubview:inner];   // above the WHOLE content area: a re-hosted (blank) app view can never show over it
    objc_setAssociatedObject(stage, kStageVeilViewKey, veil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    if (MSBReduceMotion()) {
        // Reduce Motion: no flight out of the full screen. The window is put straight into its final state (the state the spring below ends
        // in: its frame, corners, the picture scaled into the content area) and fades in while the full-screen picture under it fades out.
        CGFloat rs = MAX(target.size.width / ss.width, (target.size.height - kStageBarHeight) / (ss.height - kStageBarHeight)), rx = rs, ry = rs;   // (its shape kept: see below)
        CGFloat rox = (target.size.width - ss.width * rs) / 2.0;
        SEL rmScale = DMAerialSel(@"adjustContentScaleToHost");
        UIView *cover = gStageCover;
        gStageFrameBypass = YES;
        [UIView performWithoutAnimation:^{
            [stage.layer removeAllAnimations];   // (Aerial's own fade / scale-in)
            stage.transform = CGAffineTransformIdentity;
            stage.frame = target;
            stage.layer.cornerRadius = kMilkyWayCorner;
            snap.transform = CGAffineTransformMake(rx, 0, 0, ry, rox, -kStageBarHeight * ry);
            [stage layoutIfNeeded];
            if ([stage respondsToSelector:rmScale]) ((void (*)(id, SEL))objc_msgSend)(stage, rmScale);
            stage.alpha = 0.0;
        }];
        gStageFrameBypass = NO;
        [UIView animateWithDuration:kMSBRMDuration delay:0 options:UIViewAnimationOptionCurveEaseInOut | UIViewAnimationOptionAllowUserInteraction
                         animations:^{ stage.alpha = 1.0; cover.alpha = 0.0; }
                         completion:^(BOOL finished) {
            if (cover && gStageCover == cover) DMStageCoverRemove();
            objc_setAssociatedObject(stage, kStageEnteringKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            DMRememberStageFrame(stage);
            [stage setNeedsLayout];
        }];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            objc_setAssociatedObject(stage, kStageEnteringKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // safety
        });
        gVeilSnap = nil;
        DMLog(@"[aerial] window fading in from full screen (Reduce Motion); content held back until the app has settled");
        DMVeilCheck(stage, veil, CACurrentMediaTime());
        return;
    }
    CGRect full = CGRectMake(0, -kStageBarHeight, sc.width, sc.height + kStageBarHeight);
    gStageFrameBypass = YES;
    [UIView performWithoutAnimation:^{
        [stage.layer removeAllAnimations];
        stage.transform = CGAffineTransformIdentity;
        stage.alpha = 1.0;
        stage.frame = full;
        stage.layer.cornerRadius = 0.0;
    }];
    gStageFrameBypass = NO;
    DMStageCoverRemove();   // the window now shows exactly what the cover showed

    // (one scale for both sides: the full-screen picture keeps its shape as it flies into the window, filling it and centred across it; scaled
    //  separately it was squeezed to the window's shape, round shapes flying in as ovals -- the same as in the Aerial 5 flight)
    CGFloat es = MAX(target.size.width / ss.width, (target.size.height - kStageBarHeight) / (ss.height - kStageBarHeight)), ex = es, ey = es;
    CGFloat ox = (target.size.width - ss.width * es) / 2.0;
    SEL scaleSel = DMAerialSel(@"adjustContentScaleToHost");
    [UIView animateWithDuration:0.46 delay:0 usingSpringWithDamping:0.86 initialSpringVelocity:0
                        options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction animations:^{
        gStageFrameBypass = YES;
        stage.frame = target;
        gStageFrameBypass = NO;
        stage.layer.cornerRadius = kMilkyWayCorner;
        snap.transform = CGAffineTransformMake(ex, 0, 0, ey, ox, -kStageBarHeight * ey);
        [stage layoutIfNeeded];
        if ([stage respondsToSelector:scaleSel]) ((void (*)(id, SEL))objc_msgSend)(stage, scaleSel);
    } completion:^(BOOL finished) {
        objc_setAssociatedObject(stage, kStageEnteringKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMRememberStageFrame(stage);
        [stage setNeedsLayout];
    }];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        objc_setAssociatedObject(stage, kStageEnteringKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // safety
    });
    gVeilSnap = nil;
    DMLog(@"[aerial] window flying in from full screen; content held back until the app has settled");
    DMVeilCheck(stage, veil, CACurrentMediaTime());
}
// Green: the window zooms to the full screen as a Mac window does, and the app is the full-screen app where the zoom ends. The screen as it is at
// the press -- a still picture, the window in it -- is held over the apps and the windows, under the menu bar (the cover); the window's own picture,
// cut out of it, grows from its place until its content area is the whole screen (the title bar slides off the top). Under the cover, at the press,
// the window closes and the app opens full screen, laid out for the whole screen; the cover goes when the zoom is over, the app is in front and laid
// out, and SpringBoard's own launch has finished: the zoom's last picture fades into the live app.
// Until 1.7.6 the window itself grew, its picture blurred, and only then was it closed and the app opened: on the M1 (15.6.1, Aerial 5.1) Aerial put
// the window back at its place as the grow ended, the cover froze that blurred small window (the still had been refused for the M1's shape: a late
// replica) and SpringBoard's launch zoom followed it -- about a second of blur, a jump back and a second zoom (KT, 1 Nov).
static void DMAerialToFullScreen(UIView *stage) {
    NSString *bundleID = DMStageBundle(stage);
    if (!bundleID.length) return;
    if (DMWaitForContextMenu([NSString stringWithFormat:@"full screen %p", stage], ^{ DMAerialToFullScreen(stage); })) return;
    // (where it was is where green on the full-screen app brings it back, whatever moved it last, as MilkyWay4's DMExpandWindowToFullScreen records
    //  it at this same point, after a context menu's wait, and before the closing mark below, after which DMRememberStageFrame refuses: 1.8.8, App
    //  Window Sizes design 1.9. Before, Aerial kept only the window's last move's end or first settle, so a window placed without a move of ours
    //  (the Fill adopt, Aerial 5.x's correction), and every window after App Window Sizes forgot its place, came back as a new window)
    DMRememberStageFrame(stage);
    objc_setAssociatedObject(stage, kStageClosingKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC); { extern BOOL gFitClosureCheckDue; gFitClosureCheckDue = YES; }
    objc_setAssociatedObject(stage, kStageGoingFullKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (Fit: not a close; the window level: its app is the full-screen one)
    DMLog([NSString stringWithFormat:@"[aerial] %@ to full screen (its place kept for the way back: %@)", bundleID, gLastWindowFrames[bundleID] ? NSStringFromCGRect(gLastWindowFrames[bundleID].CGRectValue) : @"none"]);
    // (Reduce Motion: no zoom. The window's picture stays where it is and cross-fades into the full-screen app once it is up.)
    BOOL rm = MSBReduceMotion();
    DMStageCoverPrepare(NO);
    UIView *cover = gStageCover;
    UIWindow *host = cover.window, *layer = stage.window;
    UIView *zoom = nil, *pic = nil;
    CGRect to = CGRectZero; CGAffineTransform grown = CGAffineTransformIdentity; CGFloat s = 1.0;
    if (cover && host && layer && stage.superview) {
        CGRect from = [host convertRect:[stage.superview convertRect:DMA5WindowFromStage(stage.frame) toView:nil] fromWindow:layer];   // (the window as drawn)
        CGSize sc = host.bounds.size;
        pic = from.size.width >= 50.0 && from.size.height > kStageBarHeight + 50.0 ? DMScreenStillCopy(gCoverSnap, host.bounds) : nil;
        if (pic) {
            DM_FEATURE_MARK("aerial-green-zoom");
            // (one scale for both sides: the window keeps its shape, its content area ends filling the screen, centred across it -- ZoomStill.h, the
            //  same maths every engine's green uses since FB06)
            to = MSBDZoomGrownFrame(from, kStageBarHeight, sc, &s);
            if (CGRectIsNull(to)) { to = from; s = 1.0; }   // (never: the still is taken only for a window taller than its bar; no growth then)
            zoom = [[UIView alloc] initWithFrame:from];
            zoom.userInteractionEnabled = NO; zoom.clipsToBounds = YES; zoom.layer.cornerRadius = kMilkyWayCorner;
            pic.layer.anchorPoint = CGPointZero;
            pic.frame = CGRectMake(-from.origin.x, -from.origin.y, sc.width, sc.height);   // (the still, so that the window's own part shows)
            grown = MSBDZoomStillTransform(from, s);   // (the same part, s times larger)
            [zoom addSubview:pic];
            [cover addSubview:zoom];
        }
        // The windows are pictured in the still now: the real ones go out of sight under it until the app is up (the zoom passes over every other
        // window, not under them), then come back behind the full-screen app.
        layer.alpha = 0.0;
        gWindowsUnderCover = YES;
    } else stage.alpha = 0.0;
    __block BOOL zoomed = !zoom || rm;
    if (zoom && !rm) {
        [UIView animateWithDuration:0.36 delay:0 usingSpringWithDamping:1.0 initialSpringVelocity:0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{
            zoom.frame = to;
            zoom.layer.cornerRadius = kMilkyWayCorner * s;
            pic.transform = grown;
        } completion:^(BOOL finished) { zoomed = YES; }];
    }
    UIWindow *hidden = layer.alpha < 0.01 ? layer : nil;
    void (^showWindows)(void) = ^{ if (hidden && gWindowsUnderCover) { gWindowsUnderCover = NO; if (hidden.alpha < 0.01) hidden.alpha = 1.0; } };
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(4.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), showWindows);   // (safety: never left hidden)
    gPendingFrontBundle = [bundleID copy]; gPendingFrontUntil = CACurrentMediaTime() + 3.0;
    gGoingFullBundle = [bundleID copy]; gGoingFullUntil = CACurrentMediaTime() + 6.0;   // (its window's close must not send it to the background: DMKeepGoingFullForeground;
                                                                                         //  ends 1 s after the window has gone, at most 6 s)
    CFTimeInterval resetAt = CACurrentMediaTime();
    // (the cover, the zoom's start and the windows out of sight go to the screen now, before the launch below holds the main thread for about 0.1 s:
    //  committed at the end of this turn of the run loop, they came after the app's first frame laid out for the whole screen -- the window showed
    //  that layout, cut to its size, for 0.1 s)
    [CATransaction flush];
    // The window closes and the app opens full screen, under the cover: its launch and its layout for the whole screen happen out of sight.
    DMResetSceneFrameForBundle(bundleID);   // (its number in gResetLaidOut once the app has laid itself out for it)
    long mySeq = gResetSeq;
    DMAerialClose(bundleID);
    // (without SpringBoard's own launch animation where it can be asked for -- iPadOS 15, Mac Switcher's way: nothing of it shows under the cover,
    //  and its 0.7 s held the cover up after the zoom had ended, a still picture for half a second)
    if (!DMMSWQuietTransition(bundleID, @"green: its window's app full screen")) DMOpenFullScreen(bundleID);
#if DEBUG
    if (DMTestFlag("/tmp/macstatusbar-debug")) {   // (when each of the cover's conditions came true)
        DMWaitFor(^BOOL{ return [gResetLaidOut containsObject:@(mySeq)]; }, 60, ^(BOOL y) { DMLog([NSString stringWithFormat:@"[aerial] green: laid out %d at %.2f s", y, CACurrentMediaTime() - resetAt]); });
        DMWaitFor(^BOOL{ return DMWorkspaceIdle(); }, 60, ^(BOOL y) { DMLog([NSString stringWithFormat:@"[aerial] green: launch over %d at %.2f s", y, CACurrentMediaTime() - resetAt]); });
        DMWaitFor(^BOOL{ return zoomed; }, 60, ^(BOOL y) { DMLog([NSString stringWithFormat:@"[aerial] green: zoom over %d at %.2f s", y, CACurrentMediaTime() - resetAt]); });
    }
#endif
    // (FB06 part A: both waits on events with the hold on -- DMGreenWait / DMWaitUntil --, on 50 ms ticks as before with it off)
    DMGreenWait(^BOOL{ return [[DMFrontApp() bundleIdentifier] isEqualToString:bundleID]; }, 60, 3.0, ^(BOOL ok) {
        // The other windows go behind the full-screen app as soon as it is in front, under the cover (94889a4: they showed over it for 0.4 s)
        if (ok) { DM_FEATURE_MARK("aerial-green-windows-behind-at-once"); DMApplyWindowLevel(); }
        // The cover goes once the app has laid itself out for the whole screen (FrontBoard's completion of the update that gave it back: Settings'
        // sidebar takes 1-2 s on the iPad 2), SpringBoard's launch is over and the zoom has ended. At most 2.5 s.
        CFTimeInterval deadline = CACurrentMediaTime() + (ok ? 2.5 : 0.1);   // (a deadline in time: the 0.05 s ticks run late on a loaded iPad)
        DMGreenWait(^BOOL{ return (zoomed && [gResetLaidOut containsObject:@(mySeq)] && DMWorkspaceIdle()) || CACurrentMediaTime() > deadline; }, 400, ok ? 2.5 : 0.1, ^(BOOL waited) {
            BOOL laidOut = [gResetLaidOut containsObject:@(mySeq)];
            [gResetLaidOut removeObject:@(mySeq)];
            if (laidOut) DM_FEATURE_MARK("aerial-green-cover-waits-for-layout");
            DMLog([NSString stringWithFormat:@"[aerial] %@ full screen: the cover goes %@ (%.2f s after the press; zoom %@, launch %@)", bundleID, laidOut ? @"now that the app has laid itself out" : @"without the app's word",
                   CACurrentMediaTime() - resetAt, zoomed ? @"over" : @"still running", DMWorkspaceIdle() ? @"over" : @"still running"]);
            if (!cover || gStageCover != cover) { showWindows(); return; }
            // The zoom ends where the live app is, at its size, so the hand-over is a cut once the app has laid itself out for the whole screen: the
            // zoom's last picture -- the window's own layout, grown -- faded over the live app's full-screen layout for 0.2 s, a ghost of the old
            // layout over the new one for about a tenth of a second (M1, Aerial, 1.7.7 RC; 1.7.8). One frame after the app's word, so its first
            // full-screen frame is on the screen. Without its word (the deadline), and with Reduce Motion (a cross-fade by design), it fades as before.
            if (zoom && !rm && laidOut) {
                gCoverSnap.hidden = YES;
                if (hidden && gWindowsUnderCover && hidden.alpha < 0.01) hidden.alpha = 1.0;
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.017 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    DM_FEATURE_MARK("aerial-green-cut-to-app");
                    if (gStageCover == cover) DMStageCoverRemove();
                    showWindows();
                });
                return;
            }
            // (one picture fades: the grown window -- the still under it showed through it as it faded, a ghost of the desktop and the small window --,
            //  or with Reduce Motion the still, the window in it)
            if (zoom && !rm) gCoverSnap.hidden = YES; else zoom.hidden = YES;
            // (the windows come back with it: behind the full-screen app, or in front of it where windows stay in front of full-screen apps)
            [UIView animateWithDuration:rm ? kMSBRMDuration : 0.2 delay:0 options:rm ? UIViewAnimationOptionCurveEaseInOut : UIViewAnimationOptionCurveEaseOut
                             animations:^{ cover.alpha = 0.0; if (hidden && gWindowsUnderCover && hidden.alpha < 0.01) hidden.alpha = 1.0; }
                             completion:^(BOOL f) { if (gStageCover == cover) DMStageCoverRemove(); showWindows(); }];
        });
    });
}

// ---- SofaScore quick relaunch (SofaScore only) --------------------------------------------------------------------------
// SofaScore builds either its phone layout or its iPad split layout ONCE, at launch (MacAppBridge picks it from the window width: phone
// below 700 pt), and cannot switch later (a collapsed iPad split cannot open matches). So when the user resizes a SofaScore window across
// that line and lets go, it is relaunched quickly at the same frame, behind a snapshot of the window, and comes back in the matching
// layout. The layout the running process was built with is read from MacAppBridge's notify state "com.besiktasliseba.appbridge.sofalayout"
// (1 phone, 2 iPad, 0 = not running / unknown). Never for full-screen SofaScore, a minimized or closing window, or more than once per
// crossing. Engines: Aerial 3.0/5.0, MilkyWay, Zetsu (Zetsu: no snapshot veil, its windows are separate UIWindows).
static NSString *const kSofaBundle = @"com.SofaScore.iOS";
static UIView *DMSofaWindow(CGFloat *contentWidth) {   // SofaScore's visible window (any engine) and the app's own width inside it
    DMEngine e = DMActiveEngine();
    if (e == DMEngineAerial) {
        UIView *st = DMStageForBundle(kSofaBundle);
        if (!st || st.hidden || DMStageMinimized(st) || [objc_getAssociatedObject(st, kStageClosingKey) boolValue]) return nil;
        UIView *in = gAerialFlavor == 5 ? DMStageInnerView(st) : nil;
        *contentWidth = in ? in.bounds.size.width : (gAerialFlavor == 5 ? st.bounds.size.width - 12.0 : st.bounds.size.width);
        return st;
    }
    if (e == DMEngineMilkyWay) {
        UIView *w = DMFindMilkyWayWindow(kSofaBundle);
        if (!w || w.hidden || DMWindowMinimized(w)) return nil;
        *contentWidth = w.bounds.size.width;
        return w;
    }
    if (e == DMEngineZetsu) {
        UIWindow *zw = DMZetsuWindowFor(kSofaBundle);
        if (!zw || zw.hidden || DMStageMinimized(zw)) return nil;
        *contentWidth = zw.bounds.size.width;
        return zw;
    }
    return nil;
}
static int DMSofaLayout(void) {
    int token = 0; uint64_t state = 0;
    if (notify_register_check("com.besiktasliseba.appbridge.sofalayout", &token) != NOTIFY_STATUS_OK) return 0;
    notify_get_state(token, &state); notify_cancel(token);
    return (int)state;
}
static UIView *DMSofaVeil(UIView *window) {   // a still picture of the window, on top of it in its own container, while the app restarts
    if (!window.superview || [window isKindOfClass:[UIWindow class]]) return nil;
    UIView *snap = [[UIScreen mainScreen] snapshotViewAfterScreenUpdates:NO];
    if (!snap) return nil;
    id<UICoordinateSpace> screen = [UIScreen mainScreen].coordinateSpace;
    CGRect onScreen = [window convertRect:window.bounds toCoordinateSpace:screen];
    UIView *clip = [[UIView alloc] initWithFrame:[window.superview convertRect:onScreen fromCoordinateSpace:screen]];
    clip.clipsToBounds = YES; clip.userInteractionEnabled = NO;
    clip.layer.cornerRadius = window.layer.cornerRadius;
    snap.frame = CGRectMake(-onScreen.origin.x, -onScreen.origin.y, screen.bounds.size.width, screen.bounds.size.height);
    [clip addSubview:snap];
    [window.superview addSubview:clip];
    return clip;
}
static CFTimeInterval gSofaRelaunchAt = 0;
static CGFloat gSofaGaveUpWidth = 0;
// The relaunched window must come back exactly where the old one was (and in its Fit to Window tile, if it had one). This used to be a 3 s window
// from the start of the relaunch; on the iPad 2 the new window only reached DMCascadeStage 3.35 s after the start, so it was moved to the
// default place and tiled like a new window (an iPad layout stuck in a 379 pt tile). Now it holds until the new window has been placed (or 10 s).
static CGRect gSofaRelaunchFrame = {{0, 0}, {0, 0}};
static BOOL gSofaRelaunchPending = NO;
static NSString *gSofaRelaunchSlot = nil;   // its Fit to Window slot before the relaunch (nil: it was not tiled)
static NSArray<NSString *> *gSofaRelaunchAbove = nil;   // the windows that were in front of it
BOOL DMSofaRelaunchKeepsFrame(NSString *bundleID) {   // (asked by DMCascadeStage for a window that has just opened)
    return [bundleID isEqualToString:kSofaBundle] && gSofaRelaunchPending && CACurrentMediaTime() - gSofaRelaunchAt < 10.0;
}
CGRect DMSofaRelaunchPlaced(UIView *stage) {   // (DMCascadeStage, while DMSofaRelaunchKeepsFrame): the frame to put it at; the tile is given back
    gSofaRelaunchPending = NO;
    if (gSofaRelaunchSlot && gFitGroup && gFitSlots && ![gFitGroup containsObject:kSofaBundle] && gFitGroup.count < 4 && ![[gFitSlots allValues] containsObject:gSofaRelaunchSlot]) {
        [gFitGroup insertObject:kSofaBundle atIndex:0]; gFitSlots[kSofaBundle] = gSofaRelaunchSlot;
        DMLog([NSString stringWithFormat:@"[sofa] relaunch: back in its %@ tile", gSofaRelaunchSlot]);
    }
    gSofaRelaunchSlot = nil;
    NSArray *above = gSofaRelaunchAbove; gSofaRelaunchAbove = nil;
    if (above.count) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        SEL front = DMAerialSel(@"_bringStageToFrontIfNeeded");
        for (NSString *b in above) { UIView *st = DMStageForBundle(b); if (!st) continue; if (DMIsZetsuWindow(st)) DMZetsuRaise((UIWindow *)st); else if ([st respondsToSelector:front]) ((void (*)(id, SEL))objc_msgSend)(st, front); }
        DMLog([NSString stringWithFormat:@"[sofa] relaunch: %lu window(s) that were in front of it brought forward again", (unsigned long)above.count]);
    });
    return gSofaRelaunchFrame;
}
static void DMSofaRelaunch(UIView *window, CGFloat width, int layout) {
    CGRect frame = window.frame;
    DMEngine e = DMActiveEngine();
    CFTimeInterval t0 = CACurrentMediaTime();
    gSofaRelaunchAt = t0;
    gSofaRelaunchFrame = frame; gSofaRelaunchPending = YES;
    {   // the windows in front of it: the relaunched window opens on top, so they are brought forward again afterwards (in the same order)
        NSMutableArray *above = [NSMutableArray array]; BOOL seen = NO;
        for (UIView *st in DMAerialStages()) { NSString *b = DMStageBundle(st); if (seen && b.length && !DMStageMinimized(st)) [above addObject:b]; if (st == window) seen = YES; }
        gSofaRelaunchAbove = above;
    }
    gSofaRelaunchSlot = nil;   // (its tile is given back only if it really was in it)
    if ([gFitGroup containsObject:kSofaBundle] && gFitSlots[kSofaBundle]) {
        CGRect sf = DMSlotFrame(kSofaBundle);
        if (!CGRectIsNull(sf) && fabs(sf.origin.x - frame.origin.x) <= 2.0 && fabs(sf.size.width - frame.size.width) <= 2.0) gSofaRelaunchSlot = gFitSlots[kSofaBundle];
    }
    DMLog([NSString stringWithFormat:@"[sofa] relaunch: width %.0f does not suit the running %@ layout -> relaunching at %@", width, layout == 1 ? @"phone" : @"iPad", NSStringFromCGRect(frame)]);
    __block UIView *veil = DMSofaVeil(window);
    DMForceQuitBundle(kSofaBundle);
    __block int tries = 0;
    __block void (^waitGone)(void) = nil;
    waitGone = ^{
        SBApplication *app = DMAppForBundle(kSofaBundle);
        id ps = [app respondsToSelector:NSSelectorFromString(@"processState")] ? DMCall(app, @"processState") : nil;
        int pid = ps ? ((int (*)(id, SEL))objc_msgSend)(ps, NSSelectorFromString(@"pid")) : 0;
        if (pid > 0 && ++tries < 40) { if (veil) [veil.superview bringSubviewToFront:veil]; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), waitGone); return; }
        waitGone = nil;
        CFTimeInterval t1 = CACurrentMediaTime();
        DMSendWindowSize(kSofaBundle, CGSizeMake(width, MAX(1.0, frame.size.height - 33.0)));   // the size MacAppBridge decides the layout from
        DMQuitOpenedAgain(kSofaBundle);   // (opened again by us: the quit's late switcher clean-up is not for the new instance)
        if (e == DMEngineAerial) DMAerialTrigger(kSofaBundle, frame);
        else if (e == DMEngineMilkyWay) {
            gPendingWindowFrame = frame;
            DMLaunchAsWindow(kSofaBundle);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(4.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ gPendingWindowFrame = CGRectNull; });
        } else { DMZetsuAskFrame(kSofaBundle, frame); DMZetsuLaunch(kSofaBundle); }
        __block int polls = 0;
        __block void (^waitDrawn)(void) = nil;
        waitDrawn = ^{
            CGFloat w2 = 0; UIView *nw = DMSofaWindow(&w2);
            int now = DMSofaLayout();
            if (veil) [veil.superview bringSubviewToFront:veil];
            if (!(nw && now > 0) && ++polls < 60) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), waitDrawn); return; }
            waitDrawn = nil;
            DMLog([NSString stringWithFormat:@"[sofa] relaunch: old process gone after %.2f s, new window %@ with layout %d after %.2f s total", t1 - t0, nw ? NSStringFromCGRect(nw.frame) : @"(none)", now, CACurrentMediaTime() - t0]);
            UIView *v = veil; veil = nil;
            if (!v) return;
            [UIView animateWithDuration:0.25 delay:0.35 options:UIViewAnimationOptionCurveEaseOut animations:^{ v.alpha = 0; } completion:^(BOOL d) { [v removeFromSuperview]; }];
        };
        waitDrawn();
    };
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), waitGone);
}
void DMSofaRelaunchNow(void) { CGFloat w = 0; UIView *win = DMSofaWindow(&w); if (win) DMSofaRelaunch(win, w, DMSofaLayout()); else DMLog(@"[sofa] (test) no SofaScore window"); }
static CFTimeInterval gSofaFullPhoneSince = 0;
static int gSofaFullReopens = 0;   // (full-screen reopens since SofaScore last closed)
static void DMWatchSofaScore(void) {   // every 0.2 s
    static CGFloat lastWidth = 0; static CFTimeInterval stableSince = 0;
    {   // (S-1, 1.3.3: SofaScore not installed -- most iPads --: nothing to watch, not even its scene looked for; asked again every 30 s)
        static CFTimeInterval askedAt = -100; static BOOL installed = NO;
        CFTimeInterval t = CACurrentMediaTime();
        if (t - askedAt > 30.0) { askedAt = t; installed = DMAppForBundle(kSofaBundle) != nil; }
        if (!installed) return;
    }
    // (watcher plan step 4: nothing to watch while SofaScore has no live scene -- neither full screen nor in a window; both branches below need one)
    if (![[DMFrontApp() bundleIdentifier] isEqualToString:kSofaBundle] && !DMSceneForBundle(kSofaBundle)) { lastWidth = 0; stableSince = 0; gSofaFullPhoneSince = 0; if (CACurrentMediaTime() - gSofaRelaunchAt > 20.0) gSofaFullReopens = 0; return; }
    CGFloat width = 0;
    UIView *window = DMSofaWindow(&width);
    CFTimeInterval now = CACurrentMediaTime();
    if (!window || width <= 0) {
        lastWidth = 0;
        // FULL SCREEN = the iPad layout (iPad 2 cross-test: the green light took a phone-layout window full screen and it stayed a stretched phone
        // layout, since only windows were watched). SofaScore in front, full screen, still phone for 0.8 s -> quit and reopened full screen; with no
        // window size published MacAppBridge decides from the full-screen scene (iPad).
        CFTimeInterval fullPhoneSince = gSofaFullPhoneSince;
        // (Stage Manager engine: DMHasWindowFor knows only Aerial / Zetsu / MilkyWay windows, so a SofaScore WINDOW looked full screen here and was
        //  force-quit and reopened over and over -- it seemed to crash at launch, iPad 2 30 Sep. Stage Manager itself says which app is full screen.)
        BOOL fullScreenNow = DMSMEngine() ? [DMSMFullScreenBundle() isEqualToString:kSofaBundle] : !DMHasWindowFor(kSofaBundle);
        if (fullScreenNow && DMSofaLayout() == 2) gSofaFullReopens = 0;   // (full screen in the iPad layout: any earlier reopen worked, the count starts over)
        BOOL fullPhone = [[DMFrontApp() bundleIdentifier] isEqualToString:kSofaBundle] && fullScreenNow && DMSofaLayout() == 1 && DMScreenOnAndUnlocked();
        if (!fullPhone) { gSofaFullPhoneSince = 0; return; }
        if (!fullPhoneSince) { gSofaFullPhoneSince = now; return; }
        if (now - fullPhoneSince < 0.8 || now - gSofaRelaunchAt < 8.0) return;
        // (at most 2 full-screen reopens while SofaScore stays open: if the layout still comes back phone, it is left as it is -- logic test M1)
        if (gSofaFullReopens >= 2) { gSofaFullPhoneSince = 0; gSofaRelaunchAt = now; if (gSofaFullReopens++ == 2) DMLog(@"[sofa] relaunch: full screen still in the phone layout after 2 reopens -- left as it is until SofaScore closes"); return; }
        gSofaFullReopens++;
        gSofaRelaunchAt = now; gSofaFullPhoneSince = 0;
        DMLog(@"[sofa] relaunch: full screen in the phone layout -> reopening it full screen (iPad layout)");
        DMForceQuitBundle(kSofaBundle);
        __block int tries = 0; __block void (^waitGone)(void) = nil;
        waitGone = ^{
            SBApplication *app = DMAppForBundle(kSofaBundle);
            id ps = [app respondsToSelector:NSSelectorFromString(@"processState")] ? DMCall(app, @"processState") : nil;
            int pid = ps ? ((int (*)(id, SEL))objc_msgSend)(ps, NSSelectorFromString(@"pid")) : 0;
            if (pid > 0 && ++tries < 40) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), waitGone); return; }
            waitGone = nil;
            if (DMSMEngine()) {
                // Stage Manager engine: a launch opens it as a window, and SofaScore picks its layout once, from its first size. So it is told the
                // full-screen width first (read synchronously at its start), launched, and its window made full screen as soon as it exists; the
                // width goes back to "none" afterwards so a later windowed launch decides from its window again. (Review note, 30 Sep: the plain
                // full-screen open came back as a window, still in the phone layout.)
                CGSize sc = [UIScreen mainScreen].bounds.size;
                DMSendWindowSize(kSofaBundle, CGSizeMake(MAX(sc.width, sc.height), MIN(sc.width, sc.height)));
                DMOpenFullScreen(kSofaBundle);
                __block int polls = 0; __block void (^waitItem)(void) = nil;
                waitItem = ^{
                    id attrs = nil;
                    if (!DMSMItemFor(DMSMStageOf(kSofaBundle), kSofaBundle, &attrs) && ++polls < 40) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), waitItem); return; }
                    waitItem = nil;
                    BOOL ok = attrs && !DMSMAttrsFullScreen(attrs) ? DMSMSetFullScreenInStage(kSofaBundle, YES) : (attrs != nil);
                    DMLog([NSString stringWithFormat:@"[sofa] relaunch (Stage Manager): full screen -> %d after %d polls", ok, polls]);
                };
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), waitItem);
                // (the width goes back to "none" once the new process has decided its layout -- up to 15 s: a slow cold start on the 2 GB iPad
                //  read 0 after a fixed 6 s and picked the phone layout again, logic test M1)
                __block int waits = 0; __block void (^waitDecided)(void) = nil;
                waitDecided = ^{
                    if (DMSofaLayout() <= 0 && ++waits < 75) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), waitDecided); return; }
                    waitDecided = nil;
                    DMSendWindowSize(kSofaBundle, CGSizeZero);
                };
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), waitDecided);
                return;
            }
            DMOpenFullScreen(kSofaBundle);
        };
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), waitGone);
        return;
    }
    // A turn alone never relaunches it (iPad 2: a 611 pt phone window became 811 pt in landscape and was relaunched into the iPad layout): the
    // width a turn gives it is accepted as it is; only a later change of width by the user (a resize or a layout) applies the rule below.
    static long lastOrientation = 0; static CGFloat turnWidth = -1; static CFTimeInterval turnAt = 0;
    long orientation = DMRealInterfaceOrientation();
    if (lastOrientation && orientation != lastOrientation) { turnWidth = -2; turnAt = now; DMLog([NSString stringWithFormat:@"[sofa] turned (%ld -> %ld): its new width is kept as it is", lastOrientation, orientation]); }
    lastOrientation = orientation;
    if (fabs(width - lastWidth) > 0.5) { lastWidth = width; stableSince = now; return; }
    if (now - stableSince < 0.5 || now - gSofaRelaunchAt < 4.0) return;   // still resizing, or a relaunch just happened
    if (turnWidth == -2) { if (now - turnAt < 2.0) return; turnWidth = width; }   // (settled after the turn: the engine resizes it a moment after)
    if (turnWidth > 0) { if (fabs(width - turnWidth) < 30) return; turnWidth = -1; }
    {   // Fit to Window is still taking it into its tile (back from full screen it opens in the middle and then flies into its tile): wait for
        // that, or the relaunch is decided from the wrong width and the tile is lost (iPad 2 cross-test)
        CGRect slot = [gFitGroup containsObject:kSofaBundle] && DMFitEnabled() ? DMSlotFrame(kSofaBundle) : CGRectNull;
        if ([objc_getAssociatedObject(window, kStageEnteringKey) boolValue]) return;
        if (!CGRectIsNull(slot) && (fabs(slot.origin.x - window.frame.origin.x) > 2.0 || fabs(slot.size.width - window.frame.size.width) > 2.0)) {
            static CFTimeInterval waitingSince = 0;
            if (!waitingSince || now - waitingSince > 10.0) waitingSince = now;
            if (now - waitingSince < 3.0) return;   // (not forever: a tile it never reaches does not block the layout rule)
        }
    }
    int layout = DMSofaLayout();
    // Requirement (2026-09-24): a window in the PHONE layout keeps it when widened (and the user keeps their place in the app) until it is at least 75%
    // of the screen's width (either orientation; ~895 pt on the M1 in landscape) -- too wide for a phone layout to look right -- and only then
    // relaunches into the iPad layout. The iPad layout below 680 pt still relaunches into the phone layout (the iPad layout doesn't work narrow).
    // (never below 700 pt: MacAppBridge builds the iPad layout only for a window at least 700 pt wide, so in portrait -- 75% of 834 = 625 pt --
    // a relaunch between 625 and 700 came back in the phone layout again; seen on the M1, Aerial 3.0, Phase 2b)
    CGFloat phoneMax = MAX(700.0, 0.75 * [UIScreen mainScreen].bounds.size.width);
    BOOL wrong = (layout == 1 && width >= phoneMax) || (layout == 2 && width < 680);
    if (!wrong) { gSofaGaveUpWidth = 0; return; }
    if (gOverlay) return;   // a question is open (Fit's "which side?" is about to move it into a tile): decide once it is answered
    if (gSofaGaveUpWidth > 0 && fabs(width - gSofaGaveUpWidth) < 30) return;   // a relaunch at this size did not help: do not loop
    // (only a relaunch at about THIS width counts as "did not help": after one at 799 pt the window was tiled to 507 pt 2 s later and was left
    // in the iPad layout -- iPad 2 cross-test)
    if (gSofaRelaunchAt > 0 && now - gSofaRelaunchAt < 8.0 && fabs(width - gSofaRelaunchFrame.size.width) < 40.0) { gSofaGaveUpWidth = width; DMLog([NSString stringWithFormat:@"[sofa] layout still wrong right after a relaunch at width %.0f: not trying again at this size", width]); return; }
    DMSofaRelaunch(window, width, layout);
}

static void DMUpdateFocusCatchers(void) {
    if (DMActiveEngine() == DMEngineAerial || DMActiveEngine() == DMEngineZetsu) { static double at = 0.0; if (MSBDIdleEvery(&at, CACurrentMediaTime(), 1.9)) DMAttachOutsideTaps(); }   // (watcher plan step 4: the two windows stay for SpringBoard's lifetime: every 2 s is plenty)
    else if (DMSMEngine()) { static double at = 0.0; if (MSBDIdleEvery(&at, CACurrentMediaTime(), 1.9)) DMAttachOutsideTaps(); }   // (Stage Manager: the Home Screen behind its windows takes touches too, SMDesktop.h)
    if (!DMWindowWorkNeeded()) return;   // (no window: the listeners and the published sizes follow on the tick a window appears)
    if (DMActiveEngine() == DMEngineZetsu) {   // a tap in a window raises it (Zetsu itself raises one only from its title bar), and a tap on the full-screen
        static NSString *lastSig = nil;         // app behind them takes the focus back (the status bar returns to it) -- see DMRaiseStageForBundle, GameStatusBar
        NSMutableArray *bs = [NSMutableArray array];
        // (the windows of the desktop on screen, the ones listened for: with every window counted, a switch to another Mac Switcher desktop changed
        //  nothing here, and its windows kept the previous desktop's listeners -- a tap in them raised nothing, iPadOS 17.5.1, 24 Oct)
        for (UIView *w in DMAerialStages()) { NSString *b = DMStageBundle(w); if (b.length) [bs addObject:b]; }
        [bs sortUsingSelector:@selector(compare:)];
        NSString *sig = [NSString stringWithFormat:@"%@|%@", [DMFrontApp() bundleIdentifier] ?: @"", [bs componentsJoinedByString:@","]];
        if (![sig isEqualToString:lastSig ?: @""]) { lastSig = sig; DMRegisterTouchListeners(); }
        return;
    }
    if (DMActiveEngine() != DMEngineAerial) return;
    for (UIView *st in DMAerialStagesAll()) {   // a window whose app scene does not have the orientation the keyboard host is set up for gets an update that corrects it
                                                // (also one away on another desktop: a half turn while it is away, F5)
        NSString *b = DMStageBundle(st); id scene = b.length ? DMSceneForBundle(b) : nil; id settings = nil;
        @try { settings = [scene valueForKey:@"settings"]; } @catch (id e) {}
        if (![settings respondsToSelector:NSSelectorFromString(@"interfaceOrientation")]) continue;
        long so = ((long (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"interfaceOrientation"));
        if (DMWantedSceneOrientationOf(scene, so) == so || [objc_getAssociatedObject(st, kStageClosingKey) boolValue]) continue;
        static NSMutableDictionary *tried; if (!tried) tried = [NSMutableDictionary dictionary];
        if (CACurrentMediaTime() - [tried[b] doubleValue] < 1.0) continue;   // (not more than once a second per window)
        tried[b] = @(CACurrentMediaTime());
        id fixed = DMPortraitWindowSettings(scene, settings);
        if (fixed == settings) continue;
        Class ctxClass = objc_getClass("UIApplicationSceneTransitionContext");
        _logos_orig$_ungrouped$FBScene$updateSettings$withTransitionContext$((FBScene *)scene, NSSelectorFromString(@"updateSettings:withTransitionContext:"), fixed, ctxClass ? [[ctxClass alloc] init] : nil);
    }
    {   // (step 4: the listeners only change when the windows or the front app do)
        static NSString *lastSig = nil;
        NSMutableArray *bs = [NSMutableArray array];
        for (UIView *st in DMAerialStages()) { NSString *b = DMStageBundle(st); if (b.length) [bs addObject:b]; }
        [bs sortUsingSelector:@selector(compare:)];
        NSString *sig = [NSString stringWithFormat:@"%@|%@", [DMFrontApp() bundleIdentifier] ?: @"", [bs componentsJoinedByString:@","]];
        if (![sig isEqualToString:lastSig ?: @""]) { lastSig = sig; DMRegisterTouchListeners(); }
    }
    DMPublishWindowSizes();
}
static void DMWatchFitToggle(void) {
    static BOOL primed = NO, wasOn = NO; static double looked = 0.0;
    if (!MSBDIdleEvery(&looked, CACurrentMediaTime(), 0.55)) return;   // (every 0.6 s, once a second at rest; DMFitEnabled is a cached value now, see there)
    BOOL sm = DMSMEngine();
    if (!sm && DMActiveEngine() == DMEngineNone) return;
    BOOL now = DMFitEnabled();
    // (switched off: the tiles spread back to a normal window size on every engine -- 1.7.4 item 4, TurnPlace.h; the Stage Manager engine kept them
    //  tiled. Switched on: Stage Manager's own Fit tick tiles its windows, DMSMFitTick)
    if (primed && wasOn && !now) { if (sm) DMSMSpreadFit(0); else DMSpreadFitGroup(); }
    if (primed && !wasOn && now && !sm) DMTileOpenWindows();
    wasOn = now; primed = YES;
}

%group AerialStyleNamed
%hook AerialStage
// Every minimize (Aerial's own menu included) works the MilkyWay way instead of making the round chip.
- (void)minimizeStage { DMAerialMinimizeBody((UIView *)self); }
// Aerial's own fit-to-screen logic: whatever it does, the window returns to where it was put.
- (void)_adjustStageToFitScreenIfNeeded {
    DMStageTrace(@"_adjustStageToFitScreenIfNeeded", (UIView *)self);
    %orig;
    DMEnforceStageFrame((UIView *)self, @"fit-to-screen");
}
- (void)_saveCurrentStateForOrientation {
    DMStageTrace(@"_saveCurrentStateForOrientation", (UIView *)self);
    %orig;
}
- (void)_applyFlexDisabledLayoutWithScreenBounds:(CGRect)bounds {
    DMStageTrace(@"_applyFlexDisabledLayoutWithScreenBounds", (UIView *)self);
    %orig;
    DMEnforceStageFrame((UIView *)self, @"the flex-disabled layout");
}
- (void)removeStageSafely {
    DMStageTrace(@"removeStageSafely", (UIView *)self);
    %orig;
}
- (void)restoreFromMinimize {
    DMStageTrace(@"restoreFromMinimize", (UIView *)self);
    %orig;
}
- (void)handlePan:(id)gesture {
    if (!DMAerialPanBefore((UIView *)self, gesture)) return;
    DMAerialPanFollow((UIView *)self, gesture, NO);   // (1.8.8.3: where its drag began, before Aerial's step)
    %orig;
    DMAerialPanFollow((UIView *)self, gesture, YES);   // (... and the window where the finger has it, past the screen's edges too, after it)
    DMAerialGestureAfter((UIView *)self, gesture, YES);
}
- (void)handleResizeBR:(id)gesture {
    if ([(UIGestureRecognizer *)gesture state] == UIGestureRecognizerStateBegan) DMAerialHandStart((UIView *)self, gesture);
    %orig;
    DMAerialGestureAfter((UIView *)self, gesture, NO);
}
%end
%hook AerialCore
// Aerial sends the apps of its windows to the background when it hides its window layer for the App Switcher (a video then pauses; a music app keeps going
// on its own). The windows are not really gone, so their apps stay in the foreground: not while the screen is locked or off, and not for a window that
// is being closed.
+ (void)setForeground:(id)app foregroundvalue:(BOOL)value {
    if (!value && DMKeepWindowedApp(app, @"foreground off")) return;
    %orig;
}
+ (void)forceBackgrounded:(BOOL)flag forApp:(id)app {
    if (flag && DMKeepWindowedApp(app, @"force background")) return;
    %orig;
}
%end
%end
// The same hooks for an obfuscated build (5.0), installed on the names DMAerialResolveObfuscated found. Each replacement has exactly the
// signature the resolver verified from the method's type encoding (a mismatch would have left Aerial switched off).
static void (*o5_minimizeT)(id, SEL, CGAffineTransform);
static void (*o5_minimize)(id, SEL);
static void (*o5_fit)(id, SEL), (*o5_save)(id, SEL), (*o5_removeSafely)(id, SEL), (*o5_restore)(id, SEL);
static void (*o5_flex)(id, SEL, CGRect);
static void (*o5_pan)(id, SEL, id), (*o5_resizeBR)(id, SEL, id);
static void (*o5_setFg)(id, SEL, id, BOOL);
static void (*o5_forceBg)(id, SEL, BOOL, id);
static void h5_minimizeT(id self, SEL _cmd, CGAffineTransform t) { DMAerialMinimizeBody((UIView *)self); }
static void h5_minimize(id self, SEL _cmd) { DMAerialMinimizeBody((UIView *)self); }
static void h5_fit(id self, SEL _cmd) {
    DMStageTrace(@"_adjustStageToFitScreenIfNeeded", (UIView *)self);
    if (o5_fit) o5_fit(self, _cmd);
    DMEnforceStageFrame((UIView *)self, @"fit-to-screen");
}
static void h5_save(id self, SEL _cmd) { DMStageTrace(@"_saveCurrentStateForOrientation", (UIView *)self); if (o5_save) o5_save(self, _cmd); }
static void h5_removeSafely(id self, SEL _cmd) { DMStageTrace(@"removeStageSafely", (UIView *)self); if (o5_removeSafely) o5_removeSafely(self, _cmd); }
static void h5_restore(id self, SEL _cmd) { DMStageTrace(@"restoreFromMinimize", (UIView *)self); if (o5_restore) o5_restore(self, _cmd); }
static void h5_flex(id self, SEL _cmd, CGRect bounds) {
    DMStageTrace(@"_applyFlexDisabledLayoutWithScreenBounds", (UIView *)self);
    if (o5_flex) o5_flex(self, _cmd, bounds);
    DMEnforceStageFrame((UIView *)self, @"the flex-disabled layout");
}
static void h5_pan(id self, SEL _cmd, id gesture) {
    if (!DMAerialPanBefore((UIView *)self, gesture)) return;
    DMAerialPanFollow((UIView *)self, gesture, NO);
    if (o5_pan) o5_pan(self, _cmd, gesture);
    DMAerialPanFollow((UIView *)self, gesture, YES);
    DMAerialGestureAfter((UIView *)self, gesture, YES);
}
static void h5_resizeBR(id self, SEL _cmd, id gesture) {
    if ([(UIGestureRecognizer *)gesture state] == UIGestureRecognizerStateBegan) DMAerialHandStart((UIView *)self, gesture);
    if (o5_resizeBR) o5_resizeBR(self, _cmd, gesture);
    DMAerialGestureAfter((UIView *)self, gesture, NO);
}
static void h5_setFg(id self, SEL _cmd, id app, BOOL value) {
    if (!value && DMKeepWindowedApp(app, @"foreground off")) return;
    if (o5_setFg) o5_setFg(self, _cmd, app, value);
}
static void h5_forceBg(id self, SEL _cmd, BOOL flag, id app) {
    if (flag && DMKeepWindowedApp(app, @"force background")) return;
    if (o5_forceBg) o5_forceBg(self, _cmd, flag, app);
}
static void DMHookAerialObfuscated(void) {
    Class stage = objc_getClass("AerialStage"), coreMeta = object_getClass((id)objc_getClass("AerialCore"));
    // a last check right before hooking: each resolved method must still be there, defined on that class itself
    NSArray *stageRoles = @[@"minimizeStage", @"_adjustStageToFitScreenIfNeeded", @"_saveCurrentStateForOrientation", @"removeStageSafely", @"restoreFromMinimize",
                            @"_applyFlexDisabledLayoutWithScreenBounds:", @"handlePan:", @"handleResizeBR:"];
    for (NSString *r in stageRoles) if (!gAerialSelMap[r] || !class_getInstanceMethod(stage, DMAerialSel(r))) { DMLog([NSString stringWithFormat:@"[aerial] %@ vanished before hooking: runtime hooks skipped", r]); return; }
    for (NSString *r in @[@"setForeground:foregroundvalue:", @"forceBackgrounded:forApp:"]) if (!gAerialSelMap[r] || !class_getInstanceMethod(coreMeta, DMAerialSel(r))) { DMLog([NSString stringWithFormat:@"[aerial] %@ vanished before hooking: runtime hooks skipped", r]); return; }
    if (gAerialMinimizeTakesTransform) MSHookMessageEx(stage, DMAerialSel(@"minimizeStage"), (IMP)h5_minimizeT, (IMP *)&o5_minimizeT);
    else MSHookMessageEx(stage, DMAerialSel(@"minimizeStage"), (IMP)h5_minimize, (IMP *)&o5_minimize);
    MSHookMessageEx(stage, DMAerialSel(@"_adjustStageToFitScreenIfNeeded"), (IMP)h5_fit, (IMP *)&o5_fit);
    MSHookMessageEx(stage, DMAerialSel(@"_saveCurrentStateForOrientation"), (IMP)h5_save, (IMP *)&o5_save);
    MSHookMessageEx(stage, DMAerialSel(@"removeStageSafely"), (IMP)h5_removeSafely, (IMP *)&o5_removeSafely);
    MSHookMessageEx(stage, DMAerialSel(@"restoreFromMinimize"), (IMP)h5_restore, (IMP *)&o5_restore);
    MSHookMessageEx(stage, DMAerialSel(@"_applyFlexDisabledLayoutWithScreenBounds:"), (IMP)h5_flex, (IMP *)&o5_flex);
    MSHookMessageEx(stage, DMAerialSel(@"handlePan:"), (IMP)h5_pan, (IMP *)&o5_pan);
    MSHookMessageEx(stage, DMAerialSel(@"handleResizeBR:"), (IMP)h5_resizeBR, (IMP *)&o5_resizeBR);
    MSHookMessageEx(coreMeta, DMAerialSel(@"setForeground:foregroundvalue:"), (IMP)h5_setFg, (IMP *)&o5_setFg);
    MSHookMessageEx(coreMeta, DMAerialSel(@"forceBackgrounded:forApp:"), (IMP)h5_forceBg, (IMP *)&o5_forceBg);
    DMLog(@"[aerial] runtime hooks installed on the obfuscated Aerial methods");
}
static BOOL DMA5CornerMinWatch(UIView *handle);   // (with the Aerial 5 corner resize: a corner drag never makes a window smaller than a window may be)
static const void *kA5MinStageKey = &kA5MinStageKey;   // (both of a window's corner handles watched)
%group AerialStyle
%hook AerialStage
// Aerial's own fit-to-screen logic: whatever it does, the window returns to where it was put.
- (void)didAddSubview:(UIView *)subview {
    %orig;
    __weak UIView *weakSelf = (UIView *)self;
    for (NSNumber *ms in @[@50, @400, @1200]) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(ms.intValue * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ UIView *s = weakSelf; if (s) DMDarkenStageBase(s); });
}
- (void)traitCollectionDidChange:(id)previous {
    DMStageTrace(@"traitCollectionDidChange", (UIView *)self);
    %orig;
    DMEnforceStageFrame((UIView *)self, @"a trait change");
}
- (void)setAlpha:(CGFloat)alpha {
    %orig([objc_getAssociatedObject(self, kStageEnteringKey) boolValue] ? 1.0 : alpha);
}
- (void)setTransform:(CGAffineTransform)transform {
    %orig([objc_getAssociatedObject(self, kStageEnteringKey) boolValue] ? CGAffineTransformIdentity : transform);
}
- (void)setFrame:(CGRect)frame {
    if ([objc_getAssociatedObject(self, kStageEnteringKey) boolValue] && !gStageFrameBypass) return;
    %orig;
}
- (void)layoutSubviews {
    %orig;
    DMStyleStage((UIView *)self);
    if ([objc_getAssociatedObject(self, kMSWAwayKey) boolValue] && !((UIView *)self).hidden) ((UIView *)self).hidden = YES;   // (Mac Switcher: shown again while on another desktop)
    if (!objc_getAssociatedObject(self, kA5MinStageKey)) {   // (Aerial 3.0's corner drags never make a window smaller than a window may be: DMA5CornerMinimum)
        BOOL both = DMA5CornerMinWatch(DMStageValue((UIView *)self, @[@"_handleBL"]));
        if (DMA5CornerMinWatch(DMStageValue((UIView *)self, @[@"_handleBR"])) && both) objc_setAssociatedObject(self, kA5MinStageKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}
- (id)initWithBundleID:(id)bundleID {
    if ([gFullFrameGuardBundle isEqualToString:bundleID]) gFullFrameGuardBundle = nil;   // the app is being windowed again
    id me = %orig;
    if ([bundleID isKindOfClass:[NSString class]]) DMMSWNewStage((UIView *)me, bundleID);
    DMDarkenStageBase((UIView *)me);
    if (DMFrontApp()) { gWindowsPinnedForward = YES; DMApplyWindowLevel(); DMLog(@"[lights] a new Aerial stage opened over a full-screen app: windows brought forward"); }
    return me;
}
%end
%end
// Would opening this app make it the third window next to a left and a right tile (Fit to Window's side question)? No side effects. Aerial,
// Zetsu and MilkyWay4: each asks before the launch, so the app is never drawn behind the question and opens straight into its tile (1.8.1 item
// 13, KT: one way on every engine; Zetsu and MilkyWay4 asked once the window was up, with the app already drawn behind the question). Our Stage
// Manager engine asks on its own paths, before the launch too: an app added from the Dock or App Library (DMSMAddToStage), an open from outside
// SpringBoard, a Spotlight pick or a link (DMSMOpenRequest).
static BOOL DMThirdWindowSides(NSString *bundleID, NSString **leftOut, NSString **rightOut) {
    DMEngine engine = DMActiveEngine();
    if (!bundleID.length || (engine != DMEngineAerial && engine != DMEngineZetsu && engine != DMEngineMilkyWay) || !DMFitEnabled() || DMStageForBundle(bundleID) || DMAppNeedsFullScreen(bundleID)) return NO;
    if (gSidePromptCtx && ![gSidePromptCtx[@"decided"] boolValue]) return NO;   // (a question is already up)
    if (!MSBDFitTakesOpening(YES, MSBDOpensFree(DMAppSizeOf(bundleID), gNewWindowsFill, DMOpensAtOwnPlace(bundleID), NO))) return NO;   // (it opens at Fill -- App Window Sizes Fill, or Open at Fill: Fit leaves it out, no question; 381d)
    NSMutableArray<UIView *> *open = [NSMutableArray array];
    for (UIView *st in DMAerialStages()) if (DMStageTakesPartInFit(st) && ![DMStageBundle(st) isEqualToString:bundleID]) [open addObject:st];
    if (open.count != 2) return NO;
    NSString *sa = DMSlotNameForFrame(open[0].frame), *sb = DMSlotNameForFrame(open[1].frame);
    NSString *l = [sa isEqualToString:@"left"] ? DMStageBundle(open[0]) : ([sb isEqualToString:@"left"] ? DMStageBundle(open[1]) : nil);
    NSString *r = [sa isEqualToString:@"right"] ? DMStageBundle(open[0]) : ([sb isEqualToString:@"right"] ? DMStageBundle(open[1]) : nil);
    if (!l.length || !r.length) return NO;
    if (leftOut) *leftOut = l; if (rightOut) *rightOut = r;
    return YES;
}
// The app an icon tap opens, for our icon-tap hooks: the tapped icon's bundle identifier -- none for Activity Monitor's icon (the App Library, its
// search, the Dock), whose identifier is there for icon themes only (1.7.5, IconTheme.h) and names no app: its tap is its own launch, which opens our
// window (MSBDSystemUtilities.m DMALOpen). Taken for an app's, it was opened as an app: a black window on iPadOS 15.6.1 with Aerial (1.7.6), Stage Manager's
// add to the stage and Fit's side question asked for it.
static NSString *DMIconViewApp(id iconView) {
    id icon = nil; @try { icon = [iconView valueForKey:@"icon"]; } @catch (id e) {}
    if (!icon || MSBDAppLibraryIsOurs(icon)) return nil;
    id b = nil; @try { b = [icon valueForKey:@"applicationBundleID"]; } @catch (id e) {}
    return [b isKindOfClass:[NSString class]] ? b : nil;
}
// An app without a window, tapped in the Dock or App Library of an extended display (iPadOS 16 to 18): it opens there (SBLaunchRule.h
// MSBDLaunchStaysOnItsDisplay, asked where SpringBoard opens it). Aerial's own tap handling and everything below act on the iPad's windows before that
// is asked, so Aerial's switch is seen as off for the tap.
__attribute__((visibility("hidden"))) BOOL MSBDAerialTapElsewhere(UIView *iconView, NSString *bundleID) {
    return bundleID.length && DMAerialToggleOn() && DMExternalScreenOf(iconView) != nil && !DMHasWindowFor(bundleID) && !DMMSWWindowElsewhere(bundleID);
}
// SpringBoard-side hooks of the Aerial integration (no Aerial class is touched): installed for Aerial 5.0 too.
%group AerialSpringBoard
// Esc while the side question is up: No Fit (the same as its middle button or a tap outside the sides). Only when SpringBoard has the keys.
%hook SpringBoard
- (void)pressesBegan:(NSSet *)presses withEvent:(UIPressesEvent *)event {
    if (@available(iOS 13.4, *)) {
        NSMutableDictionary *ctx = gSidePromptCtx;
        UIPress *p = presses.anyObject;
        if (ctx && ![ctx[@"decided"] boolValue] && presses.count == 1 && p.key.keyCode == UIKeyboardHIDUsageKeyboardEscape) {
            void (^choose)(NSString *, NSString *) = ctx[@"choose"];
            if (choose) { choose(@"none", @"Esc: No Fit"); return; }
        }
    }
    %orig;
}
%end
// With Aerial's toggle on, tapping an icon shows that app's window (Aerial's own hook does that). A window we minimized is hidden, which
// Aerial does not know about, so bring it back first.
// An app opened from an icon while the App Library shows closes the App Library (1.5.2, KT 26 Oct), whichever way it opens here: Aerial's own tap
// handling made the window in its layer, which stayed faded away behind the App Library (gWindowsHiddenForLibrary) -- no launch of ours to close it.
%hook SBIconView
- (void)_handleTap {
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[icontap] _handleTap on %@", [[self valueForKey:@"icon"] valueForKey:@"applicationBundleID"]]);
    // Activity Monitor's icon: SpringBoard's own tap handling launches it (its launch opens our window, AppLibraryApps.h), with Aerial's toggle seen
    // as off for the tap. Aerial's own tap handling opens any icon with a bundle identifier as a window of that app: Activity Monitor's (for icon
    // themes, 1.7.5) came up as a black window of an app that does not exist, never in the Dock (M1 15.6.1, KT 1 Nov).
    if (MSBDAppLibraryIsOurs(DMCall(self, @"icon"))) {
        DM_FEATURE_MARK("actmon-tap-own-launch");
        if (!DMAerialToggleOn()) {
            %orig;
            return;
        }
        DMLog(@"[applib] Activity Monitor's icon tapped: SpringBoard launches it, Aerial's toggle seen as off for the tap");
        MSBDAerialTapBegins();
        %orig;
        MSBDAerialTapEnds();
        return;
    }
    NSString *tapped = DMIconViewApp(self);
    if (tapped.length && MSBDWebAppEngineBlocksOpen(tapped)) return;   // (372: before mutating restore/quit state or letting Aerial open a window)
    BOOL library = tapped.length && DMLibraryVisible();
    { extern void DMNoteOpenedBeforeRestore(NSString *); DMNoteOpenedBeforeRestore(tapped); DMPrewarmQuitClear(tapped); }
    if (MSBDAerialTapElsewhere((UIView *)self, tapped)) {
        DMLog([NSString stringWithFormat:@"[aerial] icon tap on %@ on another display: it opens there", tapped]);
        MSBDAerialTapBegins();
        %orig;
        MSBDAerialTapEnds();
        return;   // (the iPad's App Library and windows stay as they are)
    }
    if (DMAerialToggleOn()) {
        NSString *bundleID = tapped;
        if (DMAppNeedsFullScreen(bundleID) && !DMStageForBundle(bundleID)) {   // Aerial's own "open as a window" toggle is seen as off for this one tap
            DMLog([NSString stringWithFormat:@"[fullscreenonly] icon tap on %@: it cannot live in a window, opened full screen", bundleID]);
            MSBDAerialTapBegins();
            %orig;
            MSBDAerialTapEnds();
            { if (library) DMDismissLibraryForWindow(tapped); return; }
        }
        // (its window, or its full-screen app, on another Mac Switcher desktop: that desktop comes, as from every other engine's launch path --
        //  Aerial's own tap handling knows only its stages, and the window there is a hidden one: DMSurfaceWindowForApp, MacSwitcher.h)
        if (bundleID.length) { BOOL was = gIconTapLaunch; gIconTapLaunch = YES; BOOL sw = DMMSWLaunchSwitches(bundleID); gIconTapLaunch = was; if (sw) { if (library) DMDismissLibraryForWindow(tapped); return; } }
        // (the full-screen app in front with the windows over it: it comes over them -- DMBringFullScreenAppForward. Turning it into a window here
        //  acted on the front WINDOW's app, DMLightAction's active app while the windows are over it, 1.4.5)
        if (bundleID.length && DMBringFullScreenAppForward(bundleID)) { if (library) DMDismissLibraryForWindow(tapped); return; }
        // (an app that has a window: the launch's own window path, DMSurfaceWindowForApp, as from every other engine's Dock -- minimized ones come
        //  back, it comes to the front, over a full-screen app if needed. Aerial's own tap handling showed the window inside its layer only: with a
        //  full-screen app in front the layer stayed behind it and the tap did nothing, 1.4.5. A window we minimized came back this way already.)
        if (bundleID.length && DMStageForBundle(bundleID) && DMSurfaceWindowForApp(bundleID)) { if (library) DMDismissLibraryForWindow(tapped); return; }
        // The icon of the app that is open full screen in front with no window over it (a Dock tap on it; with windows over it, the branch above):
        // nothing happens, as with every other engine -- the app is in front already. SpringBoard gets the tap with Aerial's toggle seen as off, as
        // for a full-screen-only app, so it only activates the app in front again, as it does with the other engines. It used to be turned into a
        // window the green button's way (26 Sep design; Aerial's own tap handling made a window AND launched the app full screen again, so Aerial
        // closed its window at once on the M1 and the app ended up full screen in portrait on the iPad 2). Engine parity, 1.4.5.
        if (bundleID.length && [[DMFrontApp() bundleIdentifier] isEqualToString:bundleID] && !DMStageForBundle(bundleID) && DMFullScreenAppInFront()) {
            DMLog([NSString stringWithFormat:@"[aerial] icon tap on %@, open full screen in front with no window over it: nothing to do, it is in front", bundleID]);
            MSBDAerialTapBegins();
            %orig;
            MSBDAerialTapEnds();
            { if (library) DMDismissLibraryForWindow(tapped); return; }
        }
        extern BOOL DMAerialWarmStartIfNeeded(NSString *bundleID);
        extern BOOL DMAerialNeedsWarmStartFlag(NSString *bundleID);
        if (MSBDMemoryOpenIsHeld(bundleID)) { if (library) DMDismissLibraryForWindow(tapped); return; }   // (tapped again while its open waits for the end of its quit: asked once)
        NSString *leftB = nil, *rightB = nil;
        if (!DMAerialNeedsWarmStartFlag(bundleID) && DMThirdWindowSides(bundleID, &leftB, &rightB)) {   // the third window: which side first, then the launch
            NSString *b = [bundleID copy];
            DMPromptBeforeLaunch(b, leftB, rightB, ^(CGRect f) { DMLaunchIntoTile(b, f); });
            { if (library) DMDismissLibraryForWindow(tapped); return; }
        }
        if (DMAerialWarmStartIfNeeded(bundleID)) { if (library) DMDismissLibraryForWindow(tapped); return; }   // (WhatsApp cold start: full screen first, then a window -- see there)
        if (DMAerialHoldsTap(bundleID)) { if (library) DMDismissLibraryForWindow(tapped); return; }
    }
    %orig;
    // (Aerial's own window -- its tap handling makes it, with no launch of ours to close the App Library -- closes it here, now or once the window
    //  is there. A full-screen launch closes it in SpringBoard's icon launch (WindowLaunch), our windows in DMWindowedLaunch / DMSurfaceWindowForApp;
    //  a tap that opened nothing -- an offloaded or restricted app's alert -- leaves the App Library as it is: logic test L6)
    if (library && DMAerialToggleOn()) {
        NSString *t = [tapped copy];
        if (DMStageForBundle(t)) DMDismissLibraryForWindow(t);
        else dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (DMStageForBundle(t) && DMLibraryVisible()) DMDismissLibraryForWindow(t); });
    }
}
%end
// Locking the screen: Aerial minimizes all its windows (to little icons). Windows keep their place and state through a lock instead.
#if DEBUG
static void DMA5WakeTraceLock(void);   // (debug /tmp/msb-a5-waketrace: Aerial 5's windows as the lock comes, defined with the round-icon catch)
#endif
%hook SBLockScreenManager
- (void)lockUIFromSource:(int)source withOptions:(id)options {
    gLockingUntil = CACurrentMediaTime() + 2.0;
    DMWelcomeDismissForLock();
    %orig;
#if DEBUG
    DMA5WakeTraceLock();
#endif
}
- (void)lockUIFromSource:(int)source withOptions:(id)options completion:(id)completion {
    gLockingUntil = CACurrentMediaTime() + 2.0;
    DMWelcomeDismissForLock();
    %orig;
#if DEBUG
    DMA5WakeTraceLock();
#endif
}
%end
%end
// Force quitting (or any exit of) an app forgets where its window was. Its Fit to Window tile is NOT dropped here: DMWatchFitClosures does that
// when the window itself goes, and re-tiles the others -- dropping it here first (the red light force-quits the app while its window is still
// fading out) hid the closure from that watcher, so the other tiles never grew back (iPad 2, Aerial 3.0: a closed tile left an empty half).
// On every window engine (Aerial, Zetsu, MilkyWay4: DMInstallAppExitForget from each engine's hook set-up; our Stage Manager engine: from its own,
// DMSMSelfCheck, for the place its closed window left). It sat in the Aerial-only group, so under Zetsu and MilkyWay4 a force-quit app's next window
// opened where the old one was, under Aerial in the middle (1.4.2, engine parity).
static NSMutableDictionary<NSString *, NSNumber *> *gAppExitedAt;   // when each app last exited (CACurrentMediaTime): DMAppJustExited, the closed windows' places
static BOOL DMAppJustExited(NSString *b) { NSNumber *t = b.length ? gAppExitedAt[b] : nil; return t && CACurrentMediaTime() - t.doubleValue < 3.0; }
// An app's exit forgets only places of windows that are not open, on every engine (common/WindowSize.h MSBDExitPlaceStepFor). Aerial, Zetsu,
// MilkyWay4: its one place (gLastWindowFrames) is forgotten at the exit when no window of it is open on any desktop (one we are closing -- the red
// light's, Force Quit's, still fading out -- is not open); a window still open (iPadOS ended the app in the background and the engine kept its
// window) keeps it, and the tick below forgets it once that window is gone with the app not running, or stops watching once the app runs again.
// Until then the exit forgot it whatever was on screen, where our Stage Manager engine keeps such a window's size (Stage Manager's own attributes).
// The user's quit -- the App Switcher's swipe-up, our red light, Force Quit: on the prewarm quit set from its kill on, DMPrewarmQuitAddFromKill --
// forgets at once, whatever window is still fading out (Aerial 5.1's own close animation marks none). The behind-Dock mark goes with the place.
// Stage Manager: the place its closed window left (SMClosedPlace.h) is never an open window's: forgotten at the exit.
static NSMutableSet<NSString *> *gExitKeptPlaces;   // (apps that exited with a window still open: their place waits for that window)
static BOOL DMAppWindowOpenAnywhere(NSString *b) {   // (Aerial, Zetsu, MilkyWay4: a window of the app on any desktop, not one being closed)
    if (!b.length) return NO;
    for (UIView *s in DMAerialStagesAll()) if ([DMStageBundle(s) isEqualToString:b] && ![objc_getAssociatedObject(s, kStageClosingKey) boolValue]) return YES;
    return NO;
}
static void DMAppExitPlaces(NSString *bundleID) {
    if (!bundleID.length) return;
    if (gLastWindowFrames[bundleID]) {
        BOOL open = ![gPrewarmQuitSet containsObject:bundleID] && DMAppWindowOpenAnywhere(bundleID);
        if (MSBDExitPlaceStepFor(open, false) == MSBDExitPlaceForget) {
            DMLog([NSString stringWithFormat:@"[exit] %@ exited: where its window was (%@) is forgotten", bundleID, NSStringFromCGRect(gLastWindowFrames[bundleID].CGRectValue)]);
            [gLastWindowFrames removeObjectForKey:bundleID];
            [gExitKeptPlaces removeObject:bundleID];
            DMBehindDockSet(bundleID, NO, @"its app exited: its next window opens at a place of its own");   // (with where its window was: 1.8.7.5)
        } else {
            DM_FEATURE_MARK("exit-keeps-open-window-place");
            if (!gExitKeptPlaces) gExitKeptPlaces = [NSMutableSet set];
            [gExitKeptPlaces addObject:bundleID];
            DMLog([NSString stringWithFormat:@"[exit] %@ exited with its window still open: where it is (%@) stays while that window is there", bundleID, NSStringFromCGRect(gLastWindowFrames[bundleID].CGRectValue)]);
        }
    } else DMBehindDockSet(bundleID, NO, @"its app exited: its next window opens at a place of its own");
    if (DMSMEngine()) DMSMClosedPlaceForgetApp(bundleID, @"its app exited");
}
static void DMAppExitPlacesTick(void) {
    if (!gExitKeptPlaces.count) return;
    NSSet<NSString *> *running = DMLiveRunningBundleIDs();
    for (NSString *b in [gExitKeptPlaces allObjects]) {
        if (!gLastWindowFrames[b]) { [gExitKeptPlaces removeObject:b]; continue; }   // (forgotten another way: nothing to wait for)
        int step = MSBDExitPlaceStepFor(DMAppWindowOpenAnywhere(b), [running containsObject:b]);
        if (step == MSBDExitPlaceWait) continue;
        [gExitKeptPlaces removeObject:b];
        if (step == MSBDExitPlaceStays) { DMLog([NSString stringWithFormat:@"[exit] %@ runs again: where its window is stays its place", b]); continue; }
        DMLog([NSString stringWithFormat:@"[exit] %@'s window is gone with its app not running: where it was (%@) is forgotten", b, NSStringFromCGRect(gLastWindowFrames[b].CGRectValue)]);
        [gLastWindowFrames removeObjectForKey:b];
        DMBehindDockSet(b, NO, @"its window went with its app not running: its next window opens at a place of its own");
    }
}
%group AppExitForget
%hook SBApplication
- (void)_didExitWithContext:(id)context {
    NSString *bundleID = [(SBApplication *)self bundleIdentifier];
    if (bundleID.length) { if (!gAppExitedAt) gAppExitedAt = [NSMutableDictionary dictionary]; gAppExitedAt[bundleID] = @(CACurrentMediaTime()); }
    if (bundleID.length) {   // (where its windows were: above -- on the main thread, where the windows and the places are kept)
        NSString *b = [bundleID copy];
        if ([NSThread isMainThread]) DMAppExitPlaces(b); else dispatch_async(dispatch_get_main_queue(), ^{ DMAppExitPlaces(b); });
    }
    { extern BOOL gFitClosureCheckDue; gFitClosureCheckDue = YES; }
    DMFitFullScreenAppGone(bundleID);   // (it had gone full screen out of a Fit pair: the tile it kept is closed up now)
    %orig;
}
%end
%end
static void DMInstallAppExitForget(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    %init(AppExitForget);
    DMLog(@"[engine] app exit hook installed (an app that quits forgets where its window was)");
}
%group AerialStyleTail
// However a stage is closed (red button, Aerial's own menu, our Window menu), the app gets the whole screen back.
%hook AerialCore
// Aerial sends the apps of its windows to the background when it hides its window layer for the App Switcher (a video then pauses; a music app keeps going
// on its own). The windows are not really gone, so their apps stay in the foreground: not while the screen is locked or off, and not for a window that
// is being closed.
+ (void)closeAerialForBundle:(id)bundleID {
    gFullFrameGuardBundle = [bundleID copy];
    gFullFrameGuardUntil = CACurrentMediaTime() + 3.0;
    DMResetSceneFrameForBundle(bundleID);
    %orig;
}
// A cold launch straight into a window: the app is not running yet, so it starts out at the screen's own size and only gets resized to the window a moment
// later, once Aerial commits the frame. An app told about its real (small) size only after already laying out for the big one (DMPublishWindowSizes, which
// watches existing windows) flipped size mid-launch and reliably hung at least one app (Sofascore) hard enough to trip its 30 s launch watchdog — so the
// size is sent before the app is even told to open, the same way it would have seen it from the very first call, never switching under it.
+ (void)triggerAerialForBundle:(NSString *)bundleID withFrame:(CGRect)frame {
    if (bundleID.length && MSBDWebAppEngineBlocksOpen(bundleID)) return;   // (372d: its profile was last used with a newer web engine)
    if (bundleID.length) DMSendWindowSize(bundleID, CGSizeMake(frame.size.width, MAX(0, frame.size.height - kStageBarHeight)));
    %orig;
}
%end
// Aerial keeps its window at 1033; ours decides (behind a full-screen app, under a Dock menu).
%hook AerialWindow
- (void)setWindowLevel:(double)level {
    %orig(DMDesiredWindowLevel());
}
// Aerial hides its window layer with a fade and hides it for good when the fade ends. After a quick App Switcher swipe the "switcher closed" event has
// already shown the layer again by then, and the late hide left the windows gone. A hide is only accepted while the switcher is still the current mode.
- (void)setHidden:(BOOL)hidden {
    if (hidden && gEnvMode != 2) { DMLog(@"[switcher] a late hide of the window layer was ignored"); return; }
    %orig;
}
%end
%end
// Turn loop watch (M1, iOS 15, Aerial 5.0, 2026-09-24 Phase 2b): with Aerial 5.0 loaded, a full-screen app never turns upside down (orientation 2):
// SpringBoard re-runs its rotate-scenes transaction ~100-400 times a second (SBRotateScenesWorkspaceTransaction -> SBToAppsWorkspaceTransaction -> a new
// switcher transition each time) for as long as the iPad stays upside down, and the screen keeps its old orientation. Measured: the same with no windows
// open, with our windowing switched off (Aerial loaded, engine none) and with every kill switch of ours; fine on the Home Screen, fine for turns to 1/3/4,
// and fine with Aerial denied by Choicy (Safari then turns upside down at once). Aerial 5.0 replaces -[SBWorkspaceApplicationSceneTransitionContext
// setInterfaceOrientation:], -[SBOrientationLockManager deviceOrientationAsFarAsAppsAreConcerned] and -[SpringBoard noteInterfaceOrientationChanged:...]
// (hookedby_Aerial): it turns a requested 2 into 0. Fixed by AerialTurnProbe (the request is put back after Aerial, both 3.0 and 5.0); this
// only logs such a loop once per episode, should one ever come back.
static void DMWatchTurnLoop(void) {
    static CFTimeInterval start = 0, lastLog = 0; static int count = 0;
    CFTimeInterval now = CACurrentMediaTime();
    if (now - start > 1.0) { start = now; count = 0; }
    if (++count != 60 || now - lastLog < 10.0) return;
    lastLog = now;
    DMLog(@"[turn] SpringBoard re-runs a transition 60+ times a second: a turn that cannot complete (Aerial 5.0 and upside down with a full-screen app?)");
}
// Probe (Aerial 3.0 only, which may be hooked): Aerial replaces -[SBWorkspaceApplicationSceneTransitionContext setInterfaceOrientation:]; this
// wraps Aerial's replacement and logs what it did with each requested orientation (debug flag), to find out why a full-screen app never turns
// upside down while Aerial is loaded (DMWatchTurnLoop).
@interface SBWorkspaceApplicationSceneTransitionContext : NSObject
- (long long)interfaceOrientation;
@end
%group AerialTurnProbe
%hook SBWorkspaceApplicationSceneTransitionContext
- (void)setInterfaceOrientation:(long long)o {
    %orig;
    long long after = [self respondsToSelector:@selector(interfaceOrientation)] ? [self interfaceOrientation] : -1;
    // Measured: Aerial turns a request for upside down (2) into 0 ("unknown"), and SpringBoard then retries the turn endlessly. The request is put
    // back as it was (the ivar itself: nothing of Aerial's is called or changed). Kill switch: /tmp/msb-noupsidefix.
    if (o == 2 && after != 2 && !DMTestFlag("/tmp/msb-noupsidefix")) {
        Ivar iv = class_getInstanceVariable([self class], "_interfaceOrientation");
        if (iv) { *(long long *)((uint8_t *)(__bridge void *)self + ivar_getOffset(iv)) = 2; after = [self interfaceOrientation]; }
    }
    static int logged = 0;
    if (DMTestFlag("/tmp/macstatusbar-debug") && (after != o || o == 2) && logged < 40) {
        logged++;
        DMLog([NSString stringWithFormat:@"[turnprobe] transition context asked for orientation %lld, holds %lld after Aerial", o, after]);
    }
}
%end
%end
static void DMInitTurnProbe(void) { static BOOL done = NO; if (done) return; done = YES; %init(AerialTurnProbe); }
static void DMInitSwitcherLog(void);
%group SwitcherLog
%hook SBTransitionSwitcherModifierEvent
- (void)setToEnvironmentMode:(long long)mode {
    if (gEnvMode == 2 && mode != 2) gEnvLeftSwitcherAt = CACurrentMediaTime();
    gEnvMode = mode;
    DMSwitcherEnvCloseMenus(mode);
    DMDesktopTypingSwitcherEvent(mode);
    DMWinCardsSwitcherComing(mode);
    DMSMCardsSwitcherEnv(mode);
    gSwitcherEventAt = CACurrentMediaTime();
    MSBDIdleWakeAll();   // (Home, an app, the App Switcher, by whatever way: no look stays at rest; "dockturn" may be missing)
    DMSMBarsForEnvironment(mode);   // (Stage Manager engine: the title bars leave with the windows going Home)
    DMWatchTurnLoop();
#if DEBUG
    if (DMTestFlag("/tmp/macstatusbar-debug")) {
        SEL ph = NSSelectorFromString(@"phase");
        unsigned long long phase = [(id)self respondsToSelector:ph] ? ((unsigned long long (*)(id, SEL))objc_msgSend)((id)self, ph) : 99;
        id ws = DMCall(objc_getClass("SBMainWorkspace"), @"sharedInstance");
        id tx = ws && [ws respondsToSelector:NSSelectorFromString(@"currentTransaction")] ? DMCall(ws, @"currentTransaction") : nil;
        DMLog([NSString stringWithFormat:@"[switcher] transition event: to environment mode %lld (front %@; phase %llu, workspace %@)", mode, [DMFrontApp() bundleIdentifier], phase, tx ? NSStringFromClass([tx class]) : @"idle"]);
    }
    if (gSwitcherStackLogs > 0) {   // debug (trigger swstack_<n>): who creates the next n switcher transition events
        gSwitcherStackLogs--;
        NSArray *st = [NSThread callStackSymbols]; NSMutableString *tr = [NSMutableString string];
        for (NSUInteger i = 1; i < st.count && i < 70; i++) if (![st[i] containsString:@"BaseBoard"]) [tr appendFormat:@"\n      %@", st[i]];
        DMLog([NSString stringWithFormat:@"[switcher] event created from:%@", tr]);
    }
#endif
    %orig;
    DMSMBarsSettleSoon(@"a switcher transition");   // (Stage Manager engine: the top bar decided again once the switcher has settled)
}
%end
%end
// (the switcher's environment, gEnvMode, for every engine that needs it: Aerial since 1.1, the Stage Manager engine since 1.5.0, every engine
//  with the windows' App Switcher cards since 1.7.0 (WindowCards.h), every setup since 1.8.8.3 (iPadOS's App Switcher on its way closes our menus,
//  DMSwitcherEnvCloseMenus: from the 0.2 s watcher's first run) -- installed once; each of its parts asks for its own engine)
static void DMInitSwitcherLog(void) {
    static BOOL done = NO;
    if (done || !objc_getClass("SBTransitionSwitcherModifierEvent")) return;
    done = YES;
    %init(SwitcherLog);
}
static BOOL gAerialHooked = NO;
MSBD_INTERNAL void DMTryHookAerial(int attempt) {
    if (gAerialHooked) return;
    if (objc_getClass("AerialStage") && DMActiveEngine() == DMEngineAerial) {
        gAerialHooked = YES;
        // Aerial 5.0 verifies its own method implementations at runtime and kills SpringBoard (SIGKILL, no crash report) as soon as a window
        // opens while any of its classes is hooked -- confirmed live on the iPad 2 by bisection. That is the author's deliberate protection, so on
        // an obfuscated build NOTHING is hooked on Aerial's classes (neither the resolved names nor the real-named AerialStyle hooks); only the
        // hook-free parts of the integration (calls, KVC, our own views) run. DMHookAerialObfuscated is kept for reference but never called.
        if (gAerialFlavor == 5) {
            DMLog(@"[aerial] Aerial 5.0: its anti-hook protection kills SpringBoard if its classes are hooked, so no Aerial hooks are installed"); (void)DMHookAerialObfuscated;
            // The upside-down fix wraps a SpringBoard method Aerial 5.0 replaced (not an Aerial class): tested on the M1 (Phase 2b, with the owner's OK) --
            // SpringBoard stayed up, Safari turned upside down at once (5 transition events instead of an endless loop), windows drawn upright in all 4
            // orientations. Kill switch: /tmp/msb-a5-noupside (read when SpringBoard starts).
            if (!DMTestFlag("/tmp/msb-a5-noupside")) { DMInitTurnProbe(); DMLog(@"[aerial] Aerial 5.0: upside-down fix installed"); }
            DMA5TurnKeepInstall();
        }
        else { %init(AerialStyleNamed); %init(AerialStyle); %init(AerialStyleTail); DMInitTurnProbe(); }   // 3.0: unchanged (+ the upside-down probe)
        %init(AerialSpringBoard);   // SpringBoard classes only: safe on 5.0 as well
        if (gAerialFlavor == 5 && objc_getClass("_UIKeyboardLayerHostView")) {
            %init(AerialKeyboardHost);   // (a UIKit class, not Aerial's: the keyboard host leaves the app's stage as it arrives, DMAerialKeyboardOut)
            DMLog(@"[aerial] keyboard host hook installed (moved into Aerial's keyboard window at once)");
            Method placeM = class_getInstanceMethod(objc_getClass("_UISceneLayerHostContainerView"), NSSelectorFromString(@"_adjustHostViewFrameAlignment:"));   // (read on 15.6.1 alone: on another 15 with other types it stays out)
            if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion == 15 && placeM && !strcmp(method_getTypeEncoding(placeM) ?: "", "v24@0:8@16")) {
                %init(AerialKeyboardPlace15);   // (a UIKit class, not Aerial's)
                DMLog(@"[aerial] keyboard host kept in its place when iPadOS places it again");
            }
        }
        if (gAerialFlavor == 5 && [objc_getClass("_UISceneLayerHostContainerView") instancesRespondToSelector:@selector(invalidate)]) {
            %init(AerialSceneHostNet);   // (a UIKit class, not Aerial's)
            DMLog(@"[aerial] an app's picture is invalidated before it is freed");
        }
        DMInstallAppExitForget();   // (SpringBoard's SBApplication, as before: in AerialSpringBoard until 1.4.2)
        DMInitSwitcherLog();
        DMLog(@"[engine] Aerial stage styling installed");
        return;
    }
    if (attempt < 15) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMTryHookAerial(attempt + 1); });
}


// A MilkyWay4 window made full screen -- its own green button, or ours opening the app full screen (DMOpenAppFullScreen) --: what the green light
// does on Aerial's and Zetsu's windows (DMStageLightAction) before the window goes: the Fit to Window tiling it leaves is remembered, so the way back
// gives it its tile again (DMFitRejoinAfterFullScreen), and the Mac Switcher's kept copy records the move while it is off (1.6.0 R3).
static void DMMilkyWayToFullScreen(AXWindowView *window, NSString *bundleID, id sender) {
    DMRememberFitForFullScreen(bundleID);
    DMMSWKeptMadeFullScreen(bundleID, YES);
    DMExpandWindowToFullScreen(window, bundleID, sender);
}

%group MilkyWayGreen
%hook AXWindowView
- (void)setHidden:(BOOL)hidden {
    %orig(DMMSWKeepAwayHidden((UIView *)self, hidden));   // (Mac Switcher: a window of another desktop stays hidden)
}
- (void)layoutSubviews {
    %orig;
    if (gStyleMilkyWay) DMRestyleWindowButtons((AXWindowView *)self);
    DMKeepFit((UIView *)self);
    static int layouts = 0;
    if (layouts++ < 60 && DMTestFlag("/tmp/macstatusbar-debug")) {
        UIView *m = nil; @try { m = [(UIView *)self valueForKey:@"mainView"]; } @catch (id e) {}
        DMLog([NSString stringWithFormat:@"[layout] window %@ main %@ hidden %d", NSStringFromCGRect(((UIView *)self).frame), m ? NSStringFromCGRect(m.frame) : @"-", ((UIView *)self).hidden]);
    }
    DMFitIfNeeded((UIView *)self);   // a new content size: the app lays itself out for it
}
- (void)updateLayers {
    %orig;
    if (gStyleMilkyWay) DMRestyleWindowButtons((AXWindowView *)self);
    DMKeepFit((UIView *)self);
}
- (void)updateContentViewFrame:(CGRect)frame {
    UIView *cv = nil; @try { cv = [(UIView *)self valueForKey:@"contentView"]; } @catch (id e) {}
    DMLog([NSString stringWithFormat:@"[mw] updateContentViewFrame: %@ (window %@, contentView transform before %@)", NSStringFromCGRect(frame), NSStringFromCGRect(((UIView *)self).frame), cv ? NSStringFromCGAffineTransform(cv.transform) : @"-"]);
    %orig;
    DMLog([NSString stringWithFormat:@"[mw]   after: contentView frame %@ transform %@", cv ? NSStringFromCGRect(cv.frame) : @"-", cv ? NSStringFromCGAffineTransform(cv.transform) : @"-"]);
}
- (void)closeButtonAction:(id)sender {
    // (marked closing first, as our other closes do -- MilkyWay keeps a closed window in its layer for its animation --: from now on it is no window of
    //  the app's any more (DMFindMilkyWayWindow: a launch into a window right after makes a new one, 1.4.2), it gets no size commits, and Fit's
    //  closure check runs)
    objc_setAssociatedObject(self, kStageClosingKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC); { extern BOOL gFitClosureCheckDue; gFitClosureCheckDue = YES; }
    DMResetSceneFrame((UIView *)self);   // the app gets the whole screen back before the window goes
    %orig;
}
- (void)maxButtonAction:(id)sender {
    AXWindowView *me = (AXWindowView *)self;
    NSString *bundleID = [me bundleIdentifier];
    DMLog([NSString stringWithFormat:@"[lights] green on the MilkyWay window of %@: grow to full screen", bundleID]);
    DMMilkyWayToFullScreen(me, bundleID, sender);   // (as DMStageLightAction's green)
}
- (void)minButtonAction:(id)sender {
    DMMinimizeWindow((UIView *)self);
}
// GREY-BAR FIX, real hand-drag specifically (live report: grey bars are worse when dragged by hand than with a scripted/Window-menu
// resize). Root cause, confirmed by code review: DMShowMilkyWayVeil was only ever called from paths THIS project drives directly
// (DMAerialMoveStage for programmatic moves, initWithContentView:identifier:scene: below for a fresh window, Window-menu layouts) —
// never from MilkyWay's own real resize-handle gesture, "sizeChangePan:" (the exact selector DMFakeResize already calls directly on
// the window to simulate a drag for scripted testing, confirmed real, not guessed). A real finger/pointer drag on the resize handle
// calls this method through MilkyWay's own live gesture recognizer, entirely unobserved by this project before now — so the ordinary
// per-frame lag between a scene frame push and the app's own re-layout catching up (which DMShowMilkyWayVeil already exists
// specifically to hide) was never covered during a real drag, only during moves/menu actions. Fix: show the veil the moment a real
// drag begins, same as every other call site — %orig still runs unmodified, this only adds the courtesy cover. Nothing needed to
// hide it again here: DMShowMilkyWayVeil's own DMMilkyWayVeilCheck polling (already watching gSceneUpdateTime, which every real scene
// push during the drag already updates) keeps it up for the whole live drag and fades it on its own once updates go quiet after
// release — the exact same mechanism already proven correct for the programmatic paths, just reached from one more real entry point.
- (void)sizeChangePan:(id)gesture {
    UIView *me = (UIView *)self;
    UIGestureRecognizer *g = gesture;
    if ([g isKindOfClass:[UIGestureRecognizer class]] && g.view && me.window.screen)   // (1.8.9 F51b: macOS's resize pointers follow the drag's own point)
        DMRZGripDrag([g.view convertPoint:[g locationInView:g.view] toCoordinateSpace:me.window.screen.coordinateSpace], me.window.screen, g.state);
    if (g.state == UIGestureRecognizerStateBegan) {
        DMShowMilkyWayVeil(me);
        objc_setAssociatedObject(self, kMWMinToldKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(self, kMWDragTopLeftKey, [NSValue valueWithCGPoint:me.frame.origin], OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (the corner that stays)
        objc_setAssociatedObject(self, kMWDragStartSizeKey, [NSValue valueWithCGSize:me.frame.size], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    %orig;
    // (MilkyWay's step is the frame its drag began with plus the finger's travel, its top-left corner kept: a pure grow and an in-and-out short of the
    //  window's own corner followed the finger exactly. Once the finger has crossed the window's own left or top edge, MilkyWay leaves that side as it
    //  is for the rest of the drag: the width stayed at the minimum while the finger came back out, M1 15.6.1, 29 Oct. So with Resize Apps to Fit
    //  Windows on (MilkyWay's aspect lock off, gFlexResize) its step is taken as that formula gives it, from where the drag began; at least the minimum
    //  below. Where MilkyWay's own frame is that already -- every drag that stays right of and below the window's corner -- nothing changes.)
    NSValue *tl = objc_getAssociatedObject(self, kMWDragTopLeftKey), *startSize = objc_getAssociatedObject(self, kMWDragStartSizeKey);
    if (gFlexResize && tl && startSize && me.superview && [g isKindOfClass:[UIPanGestureRecognizer class]]
        && (g.state == UIGestureRecognizerStateChanged || g.state == UIGestureRecognizerStateEnded)) {
        CGPoint t = [(UIPanGestureRecognizer *)g translationInView:me.superview];
        CGRect step = CGRectMake(tl.CGPointValue.x, tl.CGPointValue.y, fmax(0.0, startSize.CGSizeValue.width + t.x), fmax(0.0, startSize.CGSizeValue.height + t.y));
        if (!CGRectEqualToRect(me.frame, step)) me.frame = step;
    }
    DMMWKeepMinSize(me);   // (its step never makes the window smaller than a window may be: WindowMinSize.h, 1.7.0)
    if (g.state == UIGestureRecognizerStateChanged || g.state == UIGestureRecognizerStateEnded) DMMWKeepStepRecord(me);   // (MilkyWay's record of it too)
}
- (id)initWithContentView:(id)contentView identifier:(id)identifier scene:(id)scene {
    id me = %orig;
    UIView *created = me;
    { NSString *b = nil; @try { b = [(AXWindowView *)created bundleIdentifier]; } @catch (id e) {}
      if ([b isKindOfClass:[NSString class]]) DMMSWNewStage(created, b); }   // (Mac Switcher: a window of another desktop is hidden before its first frame)
    DMAttachWindowFocus(created);
    { NSString *b = nil; @try { b = [(AXWindowView *)created bundleIdentifier]; } @catch (id e) {}   // (1.8.9.8: brought back by the restore -- invisible until the
      if ([b isKindOfClass:[NSString class]] && gRestoringWindowsFlag() && DMRestorePlannedFrame(b, NULL)) DMRestoreVeil(created, b); }   //  restored windows are shown together, at its place below)
    DMShowMilkyWayVeil(created);   // up before the enlarge below (and MilkyWay's own initial layout) ever runs, so none of it is seen mid-settle
    if (gFlexResize && [created respondsToSelector:NSSelectorFromString(@"setIsAspectLock:")])
        ((void (*)(id, SEL, BOOL))objc_msgSend)(created, NSSelectorFromString(@"setIsAspectLock:"), NO);   // the app can take any shape now, so no need to keep the screen's aspect ratio
    DMEnlargeNewWindow(created);   // right away, before the app is asked to lay out at the small default size
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.08 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMEnlargeNewWindow(created); });   // in case MilkyWay set its own frame afterwards
    { NSString *b = nil; @try { b = [(AXWindowView *)created bundleIdentifier]; } @catch (id e) {}
      CGRect asked = CGRectNull;
      // (opened where we asked -- the green light's way back to where it was, a Window menu layout --: kept there, as a Mac's window leaving full
      //  screen, not moved off the other windows by the cascade below; a tiled one takes its tile again once it is here, the others go back to theirs)
      if ([b isKindOfClass:[NSString class]] && DMMilkyWayTakeAskedFrame(b, &asked)) {
          DMMarkStagePlaced(created, asked);
          NSString *bundle = [b copy];
          dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.7 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMFitRejoinAfterFullScreen(bundle); });
      } }
    __weak UIView *weakCreated = created;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ UIView *w = weakCreated; if (w && w.superview && !DMWindowMinimized(w)) DMCascadeStage(w); });   // Fit to Window tiles it, a prompt asks for a side, otherwise it is kept off the others
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{   // its first settled place is the one to keep (as Aerial's new stages)
        UIView *w = weakCreated;
        if (w && w.superview && !objc_getAssociatedObject(w, kStageIntentKey) && ![objc_getAssociatedObject(w, kStageClosingKey) boolValue]) DMRememberStageFrame(w);
    });
    if (DMFrontApp()) { gWindowsPinnedForward = YES; DMApplyWindowLevel(); DMLog(@"[lights] a new window opened over a full-screen app: windows brought forward"); }
    return me;
}
%end
%hook AXPassthroughWindow
- (void)setWindowLevel:(double)level {
    %orig(DMDesiredWindowLevel());
}
%end
%end

// ---- launching an app that already has a window shows that window (MilkyWay hook) ----
static BOOL gMilkyWayHooked = NO;
// The running engine's hooks are in (1.8.9.8: the restore after a respring starts once they are -- its windows are then placed and kept invisible from
// their first frame, MSBDWindowCore.x DMRestoreStartReady)
MSBD_INTERNAL BOOL DMEngineHooksIn(void) {
    switch (DMActiveEngine()) {
        case DMEngineZetsu: return gZetsuHooked;
        case DMEngineAerial: return gAerialHooked;
        case DMEngineMilkyWay: return gMilkyWayHooked;
        default: return NO;
    }
}
MSBD_INTERNAL void DMTryHookMilkyWay(int attempt) {
    if (gMilkyWayHooked) return;
    if (DMMilkyWayInstalled() && DMActiveEngine() != DMEngineMilkyWay) {
        static BOOL said = NO;
        if (!said) { said = YES; DMLog([NSString stringWithFormat:@"[engine] MilkyWay is installed but %@ is the chosen window engine: MilkyWay's windows are left alone", DMActiveEngine() == DMEngineZetsu ? @"Zetsu" : @"Aerial"]); }
    } else if (DMMilkyWayInstalled()) {
        gMilkyWayHooked = YES;
        %init(MilkyWayGreen);
        DMInstallAppExitForget();
        DMLog(@"[lights] MilkyWay window hook installed");
        return;
    }
    if (attempt < 15 && !gMilkyWayHooked) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMTryHookMilkyWay(attempt + 1); });
}

// ---- Aerial 5: a window resized by its corner shows the app's last picture, and the app gets its new size once -------------------------------------
// While a corner is dragged, Aerial covers the app with a placeholder of its own -- a light blur with the app's icon in the middle (the stage's
// _resizeOverlay, put into the app's holder over the app on the drag's first event, faded in over 0.1 s and taken away about 0.4 s after the finger
// lifts) -- and gives the app its new size only when the finger lifts (A12Z, 18.5, Aerial 5.1: no scene update during a 7 s drag, frame by frame;
// iPad 2, 16.7.7, 5.1: the same, the size once, 13 ms after the lift). 5.0 has the same placeholder code in its corner resize (the same ivars and
// show / hide methods, read from both binaries); 5.1 also shows it while a window comes back from the Dock and for its own menu's Maximize and Split
// moves. Like the rest of Aerial's own look we do not use (its frosted frame, its white handles, its "..." menu), the placeholder is kept hidden: from
// the pass before every Core Animation commit (DMA5CatchNewStages) and from the resize handle's own events, so no frame shows it.
// While the corner moves, the window shows the app's own last picture instead, scaled to fill it (DMA5FitPicture), and the app gets no size until
// the finger lifts, as with Stage Manager. (1.6.0 gave the app its window's size as the window changed, up to 30 times a second: every step was a
// size change the app laid itself out for again -- Settings flipped between its one- and two-column layouts, scroll and web views were left off
// their place (a page not centred after the drag, Safari on the M1), and a heavy app could not keep up: Reddit froze (KT, M1, 15.6.1, Aerial 5.1,
// a watchdog kill right after); on the iPad 2 Settings drew nothing new during a 1.3 s drag of 28 sizes -- its old layout beside an empty black
// area -- and jumped 0.2 s after the lift.) When the finger lifts, Aerial gives the app the window's size; the picture, frozen as it was, is held
// over the app until FrontBoard calls that update's completion -- the app has laid itself out for it (as the green button waits, DMSetSceneFrame)
// -- and then cross-fades into the app: one layout, no jump. Debug: /tmp/msb-a5-placeholder keeps Aerial's placeholder and plain resize, to compare.
static BOOL DMA5KeepPlaceholder(void) {
#if DEBUG
    static BOOL keep = NO; static CFTimeInterval at = -10;   // (read from the pass before every commit: the flag at most once a second)
    CFTimeInterval now = CACurrentMediaTime();
    if (now - at > 1.0) { at = now; keep = DMTestFlag("/tmp/msb-a5-placeholder"); }
    return keep;
#else
    return NO;
#endif
}
static void DMA5HidePlaceholder(UIView *stage, NSString *from) {
    static Ivar iv = NULL; static Class ivClass = Nil;
    Class c = object_getClass(stage);
    if (c != ivClass) { ivClass = c; iv = class_getInstanceVariable(c, "_resizeOverlay"); }   // (Aerial's ivar names are not scrambled: one lookup per class)
    if (!iv || !ivar_getTypeEncoding(iv) || ivar_getTypeEncoding(iv)[0] != '@' || DMA5KeepPlaceholder()) return;
    id ov = object_getIvar(stage, iv);
    if (![ov isKindOfClass:[UIView class]] || [(UIView *)ov isHidden]) return;
    [(UIView *)ov setHidden:YES];
    static int told = 0;
    if (told < 40) { told++; DMLog([NSString stringWithFormat:@"[a5resize] %@: Aerial's resize placeholder hidden (%@)", DMStageBundle(stage), from]); }
}
static const void *kA5PicSizeKey = &kA5PicSizeKey;     // while the corner is dragged: the size the app's pictures were drawn at (NSValue CGSize)
static const void *kA5PicLeftKey = &kA5PicLeftKey;     // the left corner is dragged: the picture keeps its right edge
static const void *kA5PicWatchKey = &kA5PicWatchKey;   // when the size Aerial gave at the lift went out (its completion is watched: once per drag)
static const void *kA5PicLaidKey = &kA5PicLaidKey;     // the app has laid itself out for that size
static const void *kA5PicCoverKey = &kA5PicCoverKey;   // the frozen picture held over the app after the lift
static const void *kA5PicLiftKey = &kA5PicLiftKey;     // when the finger lifted
static const void *kA5PicBaseKey = &kA5PicBaseKey;     // the content view's own sublayer transform before the drag (kept under ours, given back after)
static const void *kA5PicSetKey = &kA5PicSetKey;       // the sublayer transform we set last (given back only while it is still ours)
// Aerial's content view: the app's scene layer host (the _UISceneLayerHostContainerView in its holder). A window that came out of full screen, or
// back after a respring, holds TWO of them, one over the other, both showing the same app (5.1; iPad Pro, 17.5.1). Only the first, the lower one,
// was scaled while the corner moved: a window made bigger showed the app twice, large below and small on top, and one made smaller showed the upper
// one's side cut off (films of 25 Dec 2026, published 1.9.5: 82 and 91 % of the drag). So every one of them is.
static NSArray<UIView *> *DMA5PictureViews(UIView *stage) {
    NSMutableArray<UIView *> *all = [NSMutableArray array];
    for (UIView *v in DMStageInnerView(stage).subviews) if ([NSStringFromClass([v class]) containsString:@"SceneLayerHost"]) [all addObject:v];
    return all;
}
static UIView *DMA5PictureView(UIView *stage) { return DMA5PictureViews(stage).firstObject; }
// The picture fills the holder with one scale for both sides (it keeps its shape, as the green button's held picture), from the holder's top edge
// and the side that does not move: the left one, or the right one while the left corner is dragged. It is the content view's sublayer transform,
// which Core Animation applies around the layer's anchor point (its middle), so the way back from there is added. Aerial lays the holder and the
// content view out for the window (its own sublayer transform, if it ever has one, stays under ours; neither 5.0 nor 5.1 has a selector for it);
// nothing else of the window is scaled (our title bar, lights and corners). No size noted (the drag is over): the content view's own transform is
// given back -- unless something else has set one since ours (that one is left as it is).
static void DMA5FitOnePicture(UIView *stage, UIView *pic) {   // (the content view's own transform, and ours, are noted on the view itself)
    NSValue *pv = objc_getAssociatedObject(stage, kA5PicSizeKey), *mine = objc_getAssociatedObject(pic, kA5PicSetKey), *base = objc_getAssociatedObject(pic, kA5PicBaseKey);
    if (!base && pv) {   // (the drag begins, or Aerial hung this one in while the corner moves)
        base = [NSValue valueWithCATransform3D:pic.layer.sublayerTransform];
        objc_setAssociatedObject(pic, kA5PicBaseKey, base, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (!base) return;
    CGSize p = pv.CGSizeValue, h = pic.superview.bounds.size;
    CATransform3D t = base.CATransform3DValue;
    if (pv && p.width >= 1.0 && p.height >= 1.0 && (fabs(h.width - p.width) >= 0.5 || fabs(h.height - p.height) >= 0.5)) {
        CGFloat s = MAX(h.width / p.width, h.height / p.height), x = [objc_getAssociatedObject(stage, kA5PicLeftKey) boolValue] ? h.width - p.width * s : 0.0;
        CGRect b = pic.layer.bounds; CGPoint a = CGPointMake(b.origin.x + pic.layer.anchorPoint.x * b.size.width, b.origin.y + pic.layer.anchorPoint.y * b.size.height);
        t = CATransform3DConcat(t, CATransform3DConcat(CATransform3DMakeScale(s, s, 1.0), CATransform3DMakeTranslation(x + a.x * (s - 1.0), a.y * (s - 1.0), 0.0)));
    }
    if (!pv) {
        objc_setAssociatedObject(pic, kA5PicBaseKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(pic, kA5PicSetKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (!mine || !CATransform3DEqualToTransform(pic.layer.sublayerTransform, mine.CATransform3DValue)) return;   // (not ours any more, or never set)
    }
    if (CATransform3DEqualToTransform(pic.layer.sublayerTransform, t)) return;
    pic.layer.sublayerTransform = t;
    if (pv) objc_setAssociatedObject(pic, kA5PicSetKey, [NSValue valueWithCATransform3D:t], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
#if DEBUG
    if (DMTestFlag("/tmp/msb-a5-dragtrace")) {   // (debug: where the app's picture is drawn now -- its top-left corner and its size, in the holder)
        CALayer *sub = pic.layer.sublayers.firstObject;
        CGPoint o = sub ? [pic.layer convertPoint:CGPointZero fromLayer:sub] : CGPointZero;
        DMLog([NSString stringWithFormat:@"[a5resize] %@: holder %@, picture %@ drawn from %@ at scale %.4f", DMStageBundle(stage), NSStringFromCGSize(h), NSStringFromCGSize(p), NSStringFromCGPoint(o), t.m11]);
    }
#endif
}
static void DMA5FitPicture(UIView *stage) { for (UIView *v in DMA5PictureViews(stage)) DMA5FitOnePicture(stage, v); }
static BOOL DMAerial5GestureLive(UIView *stage);   // (defined with the drag watch below)
static BOOL DMA5HolderClipped(UIView *in);   // (the app's corners: defined with DMA5SyncHostMask)
static void DMA5RoundBottom(CALayer *l);
static void DMA5PictureFade(UIView *stage, NSString *why) {   // the held picture cross-fades into the app
    UIView *box = objc_getAssociatedObject(stage, kA5PicCoverKey);
    if (!objc_getAssociatedObject(stage, kA5PicSizeKey)) [gA5PicStages removeObject:stage];
    if (!box) return;
    objc_setAssociatedObject(stage, kA5PicCoverKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSNumber *lift = objc_getAssociatedObject(stage, kA5PicLiftKey);
    DMLog([NSString stringWithFormat:@"[a5resize] %@: the held picture fades (%@, %.0f ms after the lift)", DMStageBundle(stage), why, lift ? (CACurrentMediaTime() - lift.doubleValue) * 1000.0 : -1.0]);
    [UIView animateWithDuration:0.18 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{ box.alpha = 0.0; } completion:^(BOOL finished) { [box removeFromSuperview]; }];
}
#if DEBUG
// Debug, to compare: /tmp/msb-a5-livesize gives the app its window's size as the corner moves, as 1.6.0 did (Aerial's own scene call, at most 30 a
// second, the last size always sent), and no picture is held.
static BOOL DMA5LiveSizes(void) { return DMTestFlag("/tmp/msb-a5-livesize"); }
static void DMA5LiveSize(UIView *stage, UIPanGestureRecognizer *g) {
    static const void *kAtKey = &kAtKey, *kPendingKey = &kPendingKey;
    if (!stage.superview || DMStageMinimized(stage) || (g.state != UIGestureRecognizerStateBegan && g.state != UIGestureRecognizerStateChanged)) return;
    CFTimeInterval now = CACurrentMediaTime(); NSNumber *at = objc_getAssociatedObject(stage, kAtKey);
    if (at && now - at.doubleValue < 1.0 / 30.0) {
        if ([objc_getAssociatedObject(stage, kPendingKey) boolValue]) return;
        objc_setAssociatedObject(stage, kPendingKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        __weak UIView *ws = stage; __weak UIPanGestureRecognizer *wg = g;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((1.0 / 30.0 - (now - at.doubleValue)) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            UIView *st = ws; if (!st) return;
            objc_setAssociatedObject(st, kPendingKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            if (wg) DMA5LiveSize(st, wg);
        });
        return;
    }
    [stage layoutIfNeeded];
    UIView *in = DMStageInnerView(stage); CGRect r = in.window ? [in convertRect:in.bounds toView:nil] : CGRectZero;
    if (r.size.width < 100.0 || r.size.height < 100.0) return;
    objc_setAssociatedObject(stage, kAtKey, @(now), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    ((void (*)(id, SEL, id, CGRect))objc_msgSend)((id)objc_getClass("AerialCore"), DMAerialSel(@"applySceneFrameForBundle:frame:"), DMStageBundle(stage), r);
    SEL fit = DMAerialSel(@"adjustContentScaleToHost"); if ([stage respondsToSelector:fit]) ((void (*)(id, SEL))objc_msgSend)(stage, fit);
    DMLog([NSString stringWithFormat:@"[a5resize] %@: live size %@ (debug: 1.6.0's way)", DMStageBundle(stage), NSStringFromCGRect(r)]);
}
#endif
// The drag begins (Aerial has not moved the window yet): the size the app's picture was drawn at is noted -- its scene's frame, which FrontBoard
// last gave it, else the holder's (when they are far apart: a scene in another shape).
static void DMA5PictureBegin(UIView *stage, BOOL left) {
    UIView *pic = DMA5PictureView(stage);
    BOOL found = NO, trim = DMBoolIvar(stage, "_trimMode", &found);
    if (DMA5KeepPlaceholder() || DMStageMinimized(stage) || !pic || trim) return;   // (trim mode, 5.1: Aerial crops the app's picture itself)
#if DEBUG
    if (DMA5LiveSizes()) return;
#endif
    UIView *held = objc_getAssociatedObject(stage, kA5PicCoverKey);
    if (held) { [held removeFromSuperview]; objc_setAssociatedObject(stage, kA5PicCoverKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }   // (a drag right after the last one)
    CGSize p = pic.superview.bounds.size;
    @try {
        CGRect f = ((CGRect (*)(id, SEL))objc_msgSend)([DMSceneForBundle(DMStageBundle(stage)) valueForKey:@"settings"], NSSelectorFromString(@"frame"));
        if (fabs(f.size.width - p.width) < 20.0 && fabs(f.size.height - p.height) < 20.0) p = f.size;
    } @catch (id e) {}
    objc_setAssociatedObject(stage, kA5PicSizeKey, [NSValue valueWithCGSize:p], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    DMA5FitPicture(stage);   // (nothing to scale yet: notes each picture's own transform, to be given back at the lift)
    objc_setAssociatedObject(stage, kA5PicLeftKey, left ? @YES : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(stage, kA5PicWatchKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(stage, kA5PicLaidKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!gA5PicStages) gA5PicStages = [NSHashTable weakObjectsHashTable];
    [gA5PicStages addObject:stage];
    DMLog([NSString stringWithFormat:@"[a5resize] %@: %@ corner drag: the app's picture (%@) fills the window until the lift%@", DMStageBundle(stage), left ? @"left" : @"right", NSStringFromCGSize(p),
        CATransform3DIsIdentity(pic.layer.sublayerTransform) ? @"" : @" (its content view had a sublayer transform of its own: kept under ours)"]);
}
// The frozen picture held over the app after the lift, in a box that follows the holder: if the holder changes before the picture fades (an
// animated move or layout of the window, a turn), the picture keeps filling it the way the live one did -- one scale for both sides, from the top
// edge and the side that did not move -- instead of being cut off, or the app showing past it.
@interface DMA5HeldPicture : UIView
@property (nonatomic) CGSize pictureSize;
@property (nonatomic) BOOL keepsRightEdge;
@end
@implementation DMA5HeldPicture
- (void)layoutSubviews {
    [super layoutSubviews];
    UIView *pic = self.subviews.firstObject;
    CGSize b = self.bounds.size, p = self.pictureSize;
    if (!pic || p.width < 1.0 || p.height < 1.0) return;
    CGFloat s = MAX(b.width / p.width, b.height / p.height);
    CGAffineTransform t = CGAffineTransformMake(s, 0, 0, s, self.keepsRightEdge ? b.width - p.width * s : 0.0, 0.0);
    if (!CGAffineTransformEqualToTransform(pic.transform, t)) pic.transform = t;
}
@end
// The finger lifts (Aerial has just given the app the window's size, DMA5PicCompletion), or the drag ended some other way (DMA5PictureCheck): the
// picture as the screen shows it is held over the app, the app's own picture goes back to its plain size under it, and the held one fades once the
// app has laid itself out (or after 2 s at the most). Nothing is held for a window that is not on the screen now (hidden, minimized, taken out).
static void DMA5PictureEnd(UIView *stage) {
    NSValue *pv = objc_getAssociatedObject(stage, kA5PicSizeKey);
    if (!pv) return;
    [stage layoutIfNeeded];
    UIView *in = DMA5PictureView(stage).superview;
    CGSize p = pv.CGSizeValue, h = in.bounds.size;
    BOOL resized = in && (fabs(h.width - p.width) >= 0.5 || fabs(h.height - p.height) >= 0.5);
    BOOL shown = in.window && !stage.hidden && !DMStageMinimized(stage);
    UIView *held = resized && shown ? [in snapshotViewAfterScreenUpdates:NO] : nil;
    if (held) {
        DM_FEATURE_MARK("aerial-resize-held-picture");
        DMA5HeldPicture *box = [[DMA5HeldPicture alloc] initWithFrame:in.bounds];
        box.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        box.userInteractionEnabled = NO; box.clipsToBounds = YES; box.accessibilityIdentifier = @"MSBResizePicture";
        if (DMA5HolderClipped(in)) DMA5RoundBottom(box.layer);   // (the app's corners, as its picture under it has them, when the holder has no mask: DMA5SyncHostMask)
        box.pictureSize = in.bounds.size; box.keepsRightEdge = [objc_getAssociatedObject(stage, kA5PicLeftKey) boolValue];
        held.layer.anchorPoint = CGPointZero;
        held.frame = box.bounds;
        [box addSubview:held];
        [in addSubview:box];
        objc_setAssociatedObject(stage, kA5PicCoverKey, box, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(stage, kA5PicLiftKey, @(CACurrentMediaTime()), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    objc_setAssociatedObject(stage, kA5PicSizeKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    DMA5FitPicture(stage);
    DMLog([NSString stringWithFormat:@"[a5resize] %@: lifted at %@ (picture %@): %@", DMStageBundle(stage), NSStringFromCGSize(h), NSStringFromCGSize(p),
        !resized ? @"same size" : (!shown ? @"not on the screen: nothing held" : (!held ? @"no picture to hold" : (objc_getAssociatedObject(stage, kA5PicLaidKey) ? @"held, the app has laid itself out already" : (objc_getAssociatedObject(stage, kA5PicWatchKey) ? @"held until the app has laid itself out" : @"held (no new size seen)"))))]);
    if (!held || objc_getAssociatedObject(stage, kA5PicLaidKey)) { DMA5PictureFade(stage, @"no wait"); return; }
    __weak UIView *weakStage = stage, *mine = objc_getAssociatedObject(stage, kA5PicCoverKey);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIView *st = weakStage;
        UIView *box = mine;
        if (st && box && objc_getAssociatedObject(st, kA5PicCoverKey) == box) DMA5PictureFade(st, @"no completion within 2 s");
    });
}
#if DEBUG
static void DMA5PictureLeakTest(UIView *stage) {   // (trigger a5picleak_) a picture session open with no drag, the app's picture noted at 85 % of its holder
    DMA5PictureBegin(stage, NO);
    NSValue *pv = objc_getAssociatedObject(stage, kA5PicSizeKey);
    if (!pv) { DMLog(@"[a5resize] a5picleak: no picture session (Aerial's placeholder kept, trim mode or minimized)"); return; }
    objc_setAssociatedObject(stage, kA5PicSizeKey, [NSValue valueWithCGSize:CGSizeMake(pv.CGSizeValue.width * 0.85, pv.CGSizeValue.height * 0.85)], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    DMA5FitPicture(stage);
    DMLog([NSString stringWithFormat:@"[a5resize] a5picleak: %@'s picture session left open with no drag, its picture scaled %.3f", DMStageBundle(stage), DMA5PictureView(stage).layer.sublayerTransform.m11]);
}
#endif
// Before every Core Animation commit (DMA5CatchNewStages), while a window is in gA5PicStages: a window whose corner is no longer dragged ends its
// picture here too, so its end never depends on the drag's last event reaching the handle's target (-resizeCatchUp: gives up on a window taken out
// of its superview; a lock, a minimize, the App Switcher or a desktop move can cut the drag short).
static void DMA5PictureCheck(void) {
    for (UIView *st in gA5PicStages.allObjects) {
        if (!objc_getAssociatedObject(st, kA5PicSizeKey) || DMAerial5GestureLive(st)) continue;
        DMLog([NSString stringWithFormat:@"[a5resize] %@: the corner drag is over without its end reaching us: the picture ends here", DMStageBundle(st)]);
        DMA5PictureEnd(st);
    }
}
// (FBScene's update hooks and DMSetSceneFrame, while a window is in gA5PicStages) The size Aerial gives the window when its corner is let go -- the
// first update of the scene the window shows once the drag is over, with another size than that scene has -- also calls a completion of ours:
// FrontBoard calls it when the app has laid itself out. (An app with several scenes can get it on another one first; it goes on to the shown one,
// DMPassWindowFrameToShownScene, and that update is the one watched.) A new size while the corner still moves (an Aerial build that resizes the
// app as it goes, or another move of ours) ends the scaling: the app's picture is no longer the one noted.
static id DMA5PicCompletion(id scene, id settings, id completion) {
    if (![settings respondsToSelector:NSSelectorFromString(@"frame")]) return completion;
    NSString *sb = DMBundleOfSceneID(scene);   // (exactly: com.foo.app is not com.foo.app.pro)
    for (UIView *stage in gA5PicStages.allObjects) {
        NSString *b = DMStageBundle(stage);
        if (!sb.length || ![sb isEqualToString:b] || !DMSceneIsStageScene(scene, b)) continue;
        if (objc_getAssociatedObject(stage, kA5PicWatchKey)) return completion;
        CGRect f = ((CGRect (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"frame")), cur = CGRectNull;
        @try { cur = ((CGRect (*)(id, SEL))objc_msgSend)([scene valueForKey:@"settings"], NSSelectorFromString(@"frame")); } @catch (id e) {}
        if (!CGRectIsNull(cur) && fabs(f.size.width - cur.size.width) < 0.5 && fabs(f.size.height - cur.size.height) < 0.5) return completion;   // (not a new size)
        if (DMAerial5GestureLive(stage)) {
            if (objc_getAssociatedObject(stage, kA5PicSizeKey)) {
                objc_setAssociatedObject(stage, kA5PicSizeKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                DMA5FitPicture(stage);
                [gA5PicStages removeObject:stage];
                DMLog([NSString stringWithFormat:@"[a5resize] %@: a new size (%@) while the corner moves: its picture is not scaled any more", b, NSStringFromCGSize(f.size)]);
            }
            return completion;
        }
        CFTimeInterval sent = CACurrentMediaTime();
        NSNumber *watch = @(sent);
        objc_setAssociatedObject(stage, kA5PicWatchKey, watch, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        __weak UIView *weakStage = stage; void (^theirs)(long) = (void (^)(long))completion;
        return [^(long arg) {
            if (theirs) theirs(arg);
            dispatch_async(dispatch_get_main_queue(), ^{
                UIView *st = weakStage;
                if (!st || objc_getAssociatedObject(st, kA5PicWatchKey) != watch) return;   // (a new drag has begun since)
                objc_setAssociatedObject(st, kA5PicLaidKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                DMLog([NSString stringWithFormat:@"[a5resize] %@ has laid itself out for %@ (%.0f ms after its size went)", DMStageBundle(st), NSStringFromCGSize(f.size), (CACurrentMediaTime() - sent) * 1000.0]);
                // (two display frames on: the completion can come just before the app's new picture is drawn)
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.04 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ UIView *s = weakStage; if (s) DMA5PictureFade(s, @"the app has laid itself out"); });
            });
        } copy];
    }
    return completion;
}
// Aerial 5.0's resize handles are laid out by Aerial below the app, so with the 3.0 shape most of each one sits in the invisible margin under the
// window and only a thin band of it overlaps the window's corner (UIKit hit-testing follows the stage's draw offset, see DMA5StageShift). Each of our
// grips therefore sits in a 32 pt corner box of ours -- the size of Aerial 3.0's handle, over the window's corner -- that hands every touch it gets
// to Aerial's own handle: the whole corner resizes the window, with Aerial's own resize code and feel.
@interface DMA5GripBox : UIView <UIGestureRecognizerDelegate>
@property (nonatomic, weak) UIView *handle;
- (void)watchHandle;
@end
static char kA5GripDownKey, kA5GripTargetKey;
@implementation DMA5GripBox
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *h = self.handle;
    if (self.hidden || !h || h.hidden || !h.userInteractionEnabled || ![self pointInside:point withEvent:event]) return nil;
    return h;
}
// (set up once per handle, from the theme pass: our target on Aerial's resize recogniser, and a recogniser of ours that never recognises anything
// but notes where each finger goes down on the handle -- the touch reaches the handle directly or through this box)
- (void)watchHandle {
    UIView *h = self.handle;
    if (!h || objc_getAssociatedObject(h, &kA5GripTargetKey)) return;
    objc_setAssociatedObject(h, &kA5GripTargetKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    for (UIGestureRecognizer *g in h.gestureRecognizers) if ([g isKindOfClass:[UIPanGestureRecognizer class]]) [g addTarget:self action:@selector(resizeCatchUp:)];
    UIGestureRecognizer *note = [[UIGestureRecognizer alloc] initWithTarget:nil action:NULL];
    note.cancelsTouchesInView = NO; note.delaysTouchesBegan = NO; note.delaysTouchesEnded = NO; note.delegate = (id<UIGestureRecognizerDelegate>)self;
    [h addGestureRecognizer:note];
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch {
    UIView *stage = self.superview;
    if (stage.superview && g.view) objc_setAssociatedObject(g.view, &kA5GripDownKey, [NSValue valueWithCGPoint:[touch locationInView:stage.superview]], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return NO;
}
// Like a title-bar drag (DMA5DragGuard -dragTrace:), a corner resize used to lag the finger by Aerial's recogniser threshold (~10-13 pt): the corner
// keeps the place the finger first took it by.
// Aerial puts the corner at the finger plus an offset it measures when its recogniser starts (the stage's _cornerOffset = corner - finger then;
// traced on 18.5 / 5.1: every step's frame = finger + that offset), and by then the finger has already gone the threshold's distance: so the
// distance is added to Aerial's own offset once, when the resize starts (our target runs after Aerial's), and every frame Aerial works out --
// the ones during the drag and the size it gives the app when the finger lifts -- has the corner under the finger. (1.5.x moved the corner
// after each of Aerial's steps instead: the window was right, but Aerial's own idea of it was off by that distance, and the size it gave the app
// at the end was ~10 pt off the window's -- a last jump of the app's layout after a live resize, and a slightly scaled picture.) Where the ivar is
// not there in that shape, the window is still moved after each step, as before.
// (Aerial's own values of a corner drag, where they are in this shape -- their names are not scrambled: the offset its next step works with, the
//  frame the drag began with)
static CGPoint *DMA5CornerOffsetAt(UIView *stage) {
    Ivar co = class_getInstanceVariable([stage class], "_cornerOffset");
    const char *t = co ? ivar_getTypeEncoding(co) : NULL;
    return t && !strncmp(t, "{CGPoint=", 9) ? (CGPoint *)((uint8_t *)(__bridge void *)stage + ivar_getOffset(co)) : NULL;
}
static CGRect *DMA5ResizeStartAt(UIView *stage) {
    Ivar rs = class_getInstanceVariable([stage class], "_resizeStartFrame");
    const char *t = rs ? ivar_getTypeEncoding(rs) : NULL;
    return t && !strncmp(t, "{CGRect=", 8) ? (CGRect *)((uint8_t *)(__bridge void *)stage + ivar_getOffset(rs)) : NULL;
}
static BOOL DMA5ShiftCornerOffset(UIView *stage, CGPoint d) {
    CGPoint *p = DMA5CornerOffsetAt(stage);
    if (!p) return NO;
    p->x += d.x; p->y += d.y;
    return YES;
}
- (void)resizeCatchUp:(UIPanGestureRecognizer *)g {
    UIView *h = g.view, *stage = self.superview;
    static char kOffsetKey;
    if (!stage.superview) return;
    if (g.state == UIGestureRecognizerStateBegan) {
        NSValue *down = objc_getAssociatedObject(h, &kA5GripDownKey);
        objc_setAssociatedObject(h, &kA5GripDownKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        CGPoint now = [g locationInView:stage.superview];
        CGPoint d = down ? CGPointMake(now.x - down.CGPointValue.x, now.y - down.CGPointValue.y) : CGPointZero;
        BOOL wanted = hypot(d.x, d.y) >= 0.5 && hypot(d.x, d.y) <= 40, inAerial = wanted && DMA5ShiftCornerOffset(stage, d);
        objc_setAssociatedObject(g, &kOffsetKey, wanted && !inAerial ? [NSValue valueWithCGPoint:d] : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    NSValue *dv = objc_getAssociatedObject(g, &kOffsetKey);
    if (DMTestFlag("/tmp/msb-a5-dragtrace")) {
        Ivar co = class_getInstanceVariable([stage class], "_cornerOffset"), rs = class_getInstanceVariable([stage class], "_resizeStartFrame");
        CGPoint cop = co && !strncmp(ivar_getTypeEncoding(co), "{CGPoint=", 9) ? *(CGPoint *)((uint8_t *)(__bridge void *)stage + ivar_getOffset(co)) : CGPointZero;
        CGRect rsf = rs && !strncmp(ivar_getTypeEncoding(rs), "{CGRect=", 8) ? *(CGRect *)((uint8_t *)(__bridge void *)stage + ivar_getOffset(rs)) : CGRectZero;
        DMLog([NSString stringWithFormat:@"[a5drag] resize trace state %ld location %@ in handle %@ translation %@ stage %@ catch-up %@ | Aerial's corner offset %@ start %@", (long)g.state, NSStringFromCGPoint([g locationInView:stage.superview]), NSStringFromCGPoint([g locationInView:h]), NSStringFromCGPoint([g translationInView:stage.superview]), NSStringFromCGRect(stage.frame), dv ? NSStringFromCGPoint(dv.CGPointValue) : @"-", NSStringFromCGPoint(cop), NSStringFromCGRect(rsf)]);
    }
    DMA5HidePlaceholder(stage, @"the resize handle");   // (Aerial's own target ran first: on the first event it has just put its placeholder in)
    if (dv && g.state != UIGestureRecognizerStateBegan) {
        CGPoint d = dv.CGPointValue;
        BOOL left = CGRectGetMidX(self.frame) < stage.bounds.size.width / 2;
        CGRect f = stage.frame;
        if (left) { f.origin.x += d.x; f.size.width -= d.x; } else f.size.width += d.x;
        f.size.height += d.y;
        if (f.size.width >= 200 && f.size.height >= 150) stage.frame = f;
        if (g.state != UIGestureRecognizerStateChanged) objc_setAssociatedObject(g, &kOffsetKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    // (after the catch-up: the size the window has now) The app's picture fills the window as it changes, and is held when the finger lifts.
    if (g.state == UIGestureRecognizerStateBegan) DMA5PictureBegin(stage, CGRectGetMidX(self.frame) < stage.bounds.size.width / 2);
#if DEBUG
    if (DMA5LiveSizes()) DMA5LiveSize(stage, g);
#endif
    if (g.state == UIGestureRecognizerStateBegan || g.state == UIGestureRecognizerStateChanged) {
        [stage layoutIfNeeded];   // (Aerial lays the holder out for the window's new size now rather than at the commit: the picture is fitted to it)
        DMA5FitPicture(stage);
    } else DMA5PictureEnd(stage);
}
@end
// UIKit sends a recogniser's action to its targets in the order they were added. Ours goes in front of those it has: they are taken off and added
// again behind it, in their order -- read from UIKit's own list of them (the recogniser's _targets), only when that list is as expected; else ours
// is just added behind them and the answer is NO. Never while the recogniser runs (the caller checks).
// Each entry (UIGestureRecognizerTarget) is read through its own -target / -action, as UIKit reads it: on iPadOS 18 (arm64e) the entry keeps its
// action signed (pointer authentication: -action authenticates it, disassembled on 18.5), so the action read straight from the _action instance
// variable was the signed value -- added back with it, the next -addTarget:action: on that recogniser failed UIKit's own check of its list and
// SpringBoard stopped (EXC_BREAKPOINT in _UIGestureRecognizerAddTargetToArray, the first Aerial 5.1 window on the A12Z, 29 Oct). Without those
// getters: the instance variables, as 15-17 were checked with, but never an action that carries a signature.
static BOOL DMGestureTargetFirst(UIGestureRecognizer *g, id target, SEL action) {
    static Ivar listIvar, targetIvar, actionIvar; static Class entryClass; static int ok = -1; static BOOL getters = NO;
    static SEL targetS, actionS;
    if (ok < 0) {
        listIvar = class_getInstanceVariable([UIGestureRecognizer class], "_targets");
        entryClass = objc_getClass("UIGestureRecognizerTarget");
        targetS = sel_registerName("target"); actionS = sel_registerName("action");
        Method mt = entryClass ? class_getInstanceMethod(entryClass, targetS) : NULL, ma = entryClass ? class_getInstanceMethod(entryClass, actionS) : NULL;
        getters = mt && ma && [DMSMSigOfMethod(mt) isEqualToString:DMSMExpect(@encode(id), NULL)] && [DMSMSigOfMethod(ma) isEqualToString:DMSMExpect(@encode(SEL), NULL)];
        targetIvar = entryClass ? class_getInstanceVariable(entryClass, "_target") : NULL;
        actionIvar = entryClass ? class_getInstanceVariable(entryClass, "_action") : NULL;
        const char *lt = listIvar ? ivar_getTypeEncoding(listIvar) : NULL, *tt = targetIvar ? ivar_getTypeEncoding(targetIvar) : NULL, *at = actionIvar ? ivar_getTypeEncoding(actionIvar) : NULL;
        ok = lt && lt[0] == '@' && entryClass && (getters || (tt && tt[0] == '@' && at && at[0] == ':'));
        if (!ok) DMLog(@"[minsize] UIKit's list of a recogniser's targets is not as expected: our targets go behind the others");
    }
    NSArray *now = ok ? object_getIvar(g, listIvar) : nil;
    NSMutableArray<NSArray *> *was = ok && (!now || [now isKindOfClass:[NSArray class]]) ? [NSMutableArray array] : nil;   // (no list yet: no targets)
    for (id e in now) {
        id t = nil; SEL a = NULL;
        if ([e isKindOfClass:entryClass]) {
            if (getters) { t = ((id (*)(id, SEL))objc_msgSend)(e, targetS); a = t ? ((SEL (*)(id, SEL))objc_msgSend)(e, actionS) : NULL; }
            else {
                t = object_getIvar(e, targetIvar);
                a = t ? *(SEL *)((uint8_t *)(__bridge void *)e + ivar_getOffset(actionIvar)) : NULL;
                if (a && ptrauth_strip((void *)a, ptrauth_key_process_dependent_data) != (void *)a) a = NULL;   // (a signed value: not a selector)
            }
        }
        if (!t || !a) { was = nil; break; }
        [was addObject:@[t, [NSValue valueWithPointer:a]]];
    }
    if (!was) { [g addTarget:target action:action]; return NO; }
    for (NSArray *p in was) [g removeTarget:p[0] action:(SEL)[p[1] pointerValue]];
    [g addTarget:target action:action];
    for (NSArray *p in was) [g addTarget:p[0] action:(SEL)[p[1] pointerValue]];
    return YES;
}
// Aerial 3.0 and 5.x: a corner drag never makes the window smaller than a window may be (WindowMinSize.h, as Stage Manager's, 1.7.0). Aerial works
// every step out itself -- the dragged corner at the finger plus an offset of its own (_cornerOffset, the corner's distance from the finger as its
// recogniser began; resizeCatchUp: adds the recogniser's threshold to it on 5.x), the drag's other sides where they were then (_resizeStartFrame):
// traced with 5.1 on 18.5, 16.7.7 and 15.6.1 -- and when the finger lifts it gives the app the size of that last step from inside its own handler
// (the scene's updates come before our targets see the end: M1 and iPad 2 logs, 28 Oct). So the one place where the window's size is decided is
// Aerial's step, and the one input of it we may set is that offset (no class of Aerial's may be hooked on 5.x). A target of ours in front of
// Aerial's on the corner's recogniser sets it before each step: Aerial's own while the window stays at least the minimum, else the one that holds
// the corner at the minimum (MSBDWindowMinCornerOffset) -- Aerial's frames, the app's picture filling the window until the lift (1.6.1) and the
// one size the app gets at the lift are never smaller, and the corner is under the finger again once the finger comes back to it. Ours is put
// first (DMGestureTargetFirst; resizeCatchUp: still comes after Aerial's), once per corner handle, while no drag runs on it; where that cannot be
// done it goes behind Aerial's, and the offset holds from the next step on; where Aerial's two values are not there, nothing is changed. Debug:
// /tmp/msb-a5-nominsize (the corner as Aerial alone has it).
static char kA5MinWatchedKey, kA5MinDragKey, kA5MinFirstKey;   // (kA5MinFirstKey: on a recogniser, our step runs in front of Aerial's)
@interface DMA5CornerMinimum : NSObject
+ (instancetype)shared;
@end
@implementation DMA5CornerMinimum
+ (instancetype)shared { static DMA5CornerMinimum *m; static dispatch_once_t once; dispatch_once(&once, ^{ m = [DMA5CornerMinimum new]; }); return m; }
- (void)step:(UIPanGestureRecognizer *)g {
    UIView *h = g.view, *stage = h.superview;
    UIGestureRecognizerState s = g.state;
    {   // (1.8.9 F51b: macOS's resize pointers follow the drag's own point -- no hovers come while it runs; ResizeFact.h DMRZGripDrag)
        UIView *sup = stage.superview; UIScreen *sc = sup.window.screen;
        if (sc) DMRZGripDrag([sup convertPoint:[g locationInView:sup] toCoordinateSpace:sc.coordinateSpace], sc, s);
    }
    if (s != UIGestureRecognizerStateChanged && s != UIGestureRecognizerStateEnded) {   // (began: a new drag -- Aerial measures its offset now; or it ended another way)
        objc_setAssociatedObject(g, &kA5MinDragKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    CGPoint *co = stage.superview ? DMA5CornerOffsetAt(stage) : NULL;
    CGRect *rs = co ? DMA5ResizeStartAt(stage) : NULL;
    if (!rs) return;
    NSMutableDictionary *drag = objc_getAssociatedObject(g, &kA5MinDragKey);
    if (!drag) {   // (the drag's first step: Aerial's own offset -- with our catch-up on 5.x --, which corner)
        drag = [@{@"offset": [NSValue valueWithCGPoint:*co], @"left": @(h == DMStageValue(stage, @[@"_handleBL"])), @"off": @(DMTestFlag("/tmp/msb-a5-nominsize"))} mutableCopy];
        objc_setAssociatedObject(g, &kA5MinDragKey, drag, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (![drag[@"off"] boolValue]) {
        CGPoint own = [drag[@"offset"] CGPointValue];
        CGPoint o = MSBDWindowMinCornerOffset([g locationInView:stage.superview], own, *rs, DMEngineWindowMin(), [drag[@"left"] boolValue], stage.superview.bounds.size);
        if (o.x != co->x || o.y != co->y) *co = o;
        if (!CGPointEqualToPoint(o, own)) {
            DM_FEATURE_MARK("aerial-corner-min-size");
            if (!drag[@"told"]) {
                drag[@"told"] = @YES;
                DMLog([NSString stringWithFormat:@"[minsize] %@: the %@ corner stops at the smallest a window may be (the stage at least %@)", DMStageBundle(stage), [drag[@"left"] boolValue] ? @"left" : @"right", NSStringFromCGSize(DMEngineWindowMin())]);
            }
        }
    }
    // (1.7.3 item 3: as the finger lifts, the corner's two sides line up with what is near -- the desktop's edges, the windows around --, the same
    //  way: the offset of Aerial's last step, so the frame it ends at and the size it gives the app from inside its own handler are the snapped ones.
    //  Behind Aerial's step -- its targets could not be read -- the frame is put there after it instead.)
    DMTitleRecordHandEnded(stage, s);   // (a resize by hand: the title bar's frame from before is older, P4-1; also one cut short, L2)
    if (s == UIGestureRecognizerStateEnded && !DMSnapOff()) {
        BOOL left = [drag[@"left"] boolValue];
        CGPoint fin = [g locationInView:stage.superview], o = *co;
        CGRect start = *rs;
        CGFloat cx = fin.x + o.x, cy = fin.y + o.y;   // (Aerial's step: the corner at the finger plus the offset, the other sides where the drag began)
        CGRect step = left ? CGRectMake(cx, start.origin.y, CGRectGetMaxX(start) - cx, cy - start.origin.y) : CGRectMake(start.origin.x, start.origin.y, cx - start.origin.x, cy - start.origin.y);
        UIScreen *scr = DMSnapScreenOf(stage);
        CGRect win = DMActiveEngine() == DMEngineAerial ? DMA5WindowFromStage([stage.superview convertRect:step toCoordinateSpace:scr.coordinateSpace]) : CGRectNull;
        CGRect snapped = CGRectIsNull(win) ? win : DMSnapEngineWindow(stage, win, (left ? MSBDSnapLeft : MSBDSnapRight) | MSBDSnapBottom);
        if (!CGRectIsNull(win) && !CGRectEqualToRect(snapped, win)) {
            CGRect to = [stage.superview convertRect:DMA5StageFromWindow(snapped) fromCoordinateSpace:scr.coordinateSpace];
            if ([objc_getAssociatedObject(g, &kA5MinFirstKey) boolValue]) *co = CGPointMake((left ? CGRectGetMinX(to) : CGRectGetMaxX(to)) - fin.x, CGRectGetMaxY(to) - fin.y);
            else dispatch_async(dispatch_get_main_queue(), ^{ if (stage.superview) { DMSetStageFrameSafe(stage, to); DMRememberStageFrame(stage); } });
        }
    }
    if (s == UIGestureRecognizerStateEnded) objc_setAssociatedObject(g, &kA5MinDragKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
@end
// (once per corner handle, from the windows' own passes -- Aerial 5.x's theme, Aerial 3.0's layout --, while no drag runs on it): YES when watched
static BOOL DMA5CornerMinWatch(UIView *h) {
    if (![h isKindOfClass:[UIView class]]) return NO;
    if (objc_getAssociatedObject(h, &kA5MinWatchedKey)) return YES;
    NSMutableArray<UIGestureRecognizer *> *pans = [NSMutableArray array];
    for (UIGestureRecognizer *g in h.gestureRecognizers) {
        if (![g isKindOfClass:[UIPanGestureRecognizer class]]) continue;
        if (g.state != UIGestureRecognizerStatePossible) return NO;   // (a drag runs: at a later pass)
        [pans addObject:g];
    }
    if (!pans.count) return NO;
    objc_setAssociatedObject(h, &kA5MinWatchedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    for (UIGestureRecognizer *g in pans) {
        BOOL first = DMGestureTargetFirst(g, [DMA5CornerMinimum shared], @selector(step:));
        objc_setAssociatedObject(g, &kA5MinFirstKey, @(first), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        static int told = 0;
        if (told < 4) { told++; DMLog([NSString stringWithFormat:@"[minsize] Aerial's corner handle watched: the smallest a window may be holds %@", first ? @"in front of Aerial's own step" : @"after Aerial's step (its recogniser's targets could not be read), from the next step on"]); }
    }
    return YES;
}
// ---- Aerial 5.0: the window flies in out of the full-screen app, like on Aerial 3.0 (DMBeginStageEntrance) ----------------------------------------
// The status bar's green turns the full-screen app into a window. A picture of the full-screen app is taken first (DMStageCoverPrepare); when the new
// stage shows up it is made the size of the whole screen (its app area exactly the screen, the title bar above it, off the top), the picture goes over
// its app area and the cover goes away -- nothing on screen has changed -- and then the window springs into its place while the picture shrinks into
// the app area; the picture stays until the app has drawn at its window size (DMVeilCheck). Aerial's own fade-in is stopped. Our chrome, rim, grips
// and the veil keep their distance to the stage's edges by autoresizing, so they follow the same animation.
static void DMAerial5Theme(UIView *stage);
static UIEdgeInsets DMA5InsetsOf(UIView *stage);   // (defined with the theme)
static BOOL DMAerial5GestureLive(UIView *stage);
static const void *kA5EntranceTargetKey = &kA5EntranceTargetKey;   // where the fly-in entrance lands (NSValue CGRect)
static const void *kA5EntranceUntilKey = &kA5EntranceUntilKey;     // held there until (CACurrentMediaTime)
static const void *kA5EntranceSizeKey = &kA5EntranceSizeKey;       // for this screen size
static const void *kA5PutBackTimesKey = &kA5PutBackTimesKey;       // when the hold last put it back (the last 0.25 s)
static const void *kA5PutBackCountKey = &kA5PutBackCountKey;       // how often in this hold
// Called before every Core Animation commit (DMA5CatchNewStages): a window flying in (or just landed) that Aerial has moved or resized away from its
// entrance's target is put back before the change is ever drawn. The model frame goes back without an animation, so the running fly-in
// animation (from/to values of its own) goes on undisturbed; an animation Aerial added for its change is taken off.
static NSHashTable<UIView *> *gA5HeldStages = nil;   // the windows whose entrance frame is held (weak)
static void DMA5HoldEntranceFrame(UIView *stage) {
    NSValue *tv = objc_getAssociatedObject(stage, kA5EntranceTargetKey);
    if (!tv) { [gA5HeldStages removeObject:stage]; return; }
    NSNumber *until = objc_getAssociatedObject(stage, kA5EntranceUntilKey);
    NSValue *forSize = objc_getAssociatedObject(stage, kA5EntranceSizeKey);
    BOOL turned = forSize && !CGSizeEqualToSize(forSize.CGSizeValue, [UIScreen mainScreen].bounds.size);   // (the screen turned: that place was for the other shape)
    if (!until || turned || CACurrentMediaTime() > until.doubleValue || DMStageMinimized(stage) || [objc_getAssociatedObject(stage, kStageClosingKey) boolValue] || DMAerial5GestureLive(stage)) {
        [gA5HeldStages removeObject:stage];
        DMLog([NSString stringWithFormat:@"[aerial5] %@: placement hold ends (%@)", DMStageBundle(stage), turned ? @"the screen turned" : (!until || CACurrentMediaTime() > until.doubleValue) ? @"time" : (DMStageMinimized(stage) ? @"minimized" : (DMAerial5GestureLive(stage) ? @"gesture" : @"closing"))]);
        objc_setAssociatedObject(stage, kA5EntranceTargetKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(stage, kA5EntranceUntilKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    if (!CGAffineTransformIsIdentity(stage.transform)) return;   // (Aerial's opening zoom from a Dock icon runs: its frame is not its place)
    CGRect want = tv.CGRectValue, f = stage.frame;
    if (fabs(f.origin.x - want.origin.x) < 0.5 && fabs(f.origin.y - want.origin.y) < 0.5 && fabs(f.size.width - want.size.width) < 0.5 && fabs(f.size.height - want.size.height) < 0.5) return;
    // Fight breaker: Aerial putting it somewhere again right after every put-back is not a one-off late pass (those come 1-4 times) -- holding on
    // would fight it on every frame, with a scene update to the app each time.
    CFTimeInterval tnow = CACurrentMediaTime();
    NSMutableArray<NSNumber *> *recent = objc_getAssociatedObject(stage, kA5PutBackTimesKey);
    if (!recent) { recent = [NSMutableArray array]; objc_setAssociatedObject(stage, kA5PutBackTimesKey, recent, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    [recent addObject:@(tnow)];
    while (recent.count && tnow - recent.firstObject.doubleValue > 0.25) [recent removeObjectAtIndex:0];
    int total = [objc_getAssociatedObject(stage, kA5PutBackCountKey) intValue] + 1;
    objc_setAssociatedObject(stage, kA5PutBackCountKey, @(total), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (recent.count >= 12 || total > 40) {   // (anything Aerial keeps doing: given up, no storm)
        [gA5HeldStages removeObject:stage];
        DMLog([NSString stringWithFormat:@"[aerial5] %@: placement hold ends (Aerial moved it again %lu times in 0.25 s, %d in all: not fought over)", DMStageBundle(stage), (unsigned long)recent.count, total]);
        objc_setAssociatedObject(stage, kA5EntranceTargetKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(stage, kA5EntranceUntilKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    DMAerial5SyncState(stage, want);   // (Aerial's remembered frame for this orientation is the one it puts back)
    BOOL entering = [objc_getAssociatedObject(stage, kStageEnteringKey) boolValue];
    NSMutableArray *keys = [NSMutableArray array];
    for (NSString *k in stage.layer.animationKeys ?: @[]) [keys addObject:k];
    DMLog([NSString stringWithFormat:@"[aerial5] %@: Aerial %@ it %@ -> %@ while %@: put back before it is drawn (layer animations: %@)", DMStageBundle(stage),
           CGSizeEqualToSize(f.size, want.size) ? @"moved" : @"resized", NSStringFromCGRect(want), NSStringFromCGRect(f), entering ? @"flying in" : @"just placed", [keys componentsJoinedByString:@","]]);
    DMStagePutBack(stage, want);
}
void DMA5HoldEntranceFrameNow(UIView *stage) { DMA5HoldEntranceFrame(stage); }
static void DMA5HoldStageAt(UIView *stage, CGRect target, CFTimeInterval until) {
    if (!stage) return;
    objc_setAssociatedObject(stage, kA5EntranceTargetKey, [NSValue valueWithCGRect:target], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(stage, kA5EntranceUntilKey, @(until), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(stage, kA5EntranceSizeKey, [NSValue valueWithCGSize:[UIScreen mainScreen].bounds.size], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(stage, kA5PutBackTimesKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(stage, kA5PutBackCountKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!gA5HeldStages) gA5HeldStages = [NSHashTable weakObjectsHashTable];
    [gA5HeldStages addObject:stage];
}
static void DMAerial5BeginEntrance(UIView *stage) {
    UIWindow *host = DMStatusBarWindow();
    UIView *snap = gVeilSnap;
    gVeilSnap = nil;
    if (!host || !snap || !gStageCover) return;
    CGRect target = stage.frame;
    NSString *bundle = DMStageBundle(stage);
    if (bundle.length && [gA5EntranceBundle isEqualToString:bundle] && CACurrentMediaTime() - gA5EntranceAt < 4.0 && !CGRectIsEmpty(gA5EntranceFrame)) {
        // the frame the Window menu asked for (Aerial may open the window at a frame of its own, e.g. the one it remembers for the app)
        if (!CGRectEqualToRect(target, gA5EntranceFrame)) DMLog([NSString stringWithFormat:@"[aerial5] %@: opened at %@, flies to the frame asked for %@", bundle, NSStringFromCGRect(target), NSStringFromCGRect(gA5EntranceFrame)]);
        target = gA5EntranceFrame;
    }
    gA5EntranceBundle = nil;
    // Held until shortly after the landing: Aerial's fit-to-screen pass comes ~0.15 s after the window appears and shrinks a window that reaches past
    // the screen's edges (Fill: 780 x 919 became 728 x 858, centred, iPad 2), which the landing then kept. Put back before each commit (DMA5HoldEntranceFrame).
    if (!DMTestFlag("/tmp/msb-a5-nohold")) DMA5HoldStageAt(stage, target, CACurrentMediaTime() + 1.5);   // (debug kill switch: the old behaviour)
    if (DMTestFlag("/tmp/msb-a5-entrylog")) {   // (debug: the window's on-screen frame on every display frame of the entrance, 0.9 s)
        DMBlockLink *rec = [DMBlockLink new];
        __weak UIView *ws = stage; CFTimeInterval t0 = CACurrentMediaTime();
        rec.block = ^BOOL{
            UIView *s = ws; if (!s) return NO;
            CALayer *pl = s.layer.presentationLayer;
            DMLog([NSString stringWithFormat:@"[a5entry] +%.3f on screen %@ model %@", CACurrentMediaTime() - t0, pl ? NSStringFromCGRect(pl.frame) : @"-", NSStringFromCGRect(s.frame)]);
            return CACurrentMediaTime() - t0 < 0.9;
        };
        [rec start];
    }
    DMSetStageIntent(stage, target);
    CGSize sc = host.bounds.size, ss = snap.bounds.size;
    UIEdgeInsets m = DMA5InsetsOf(stage);
    CGRect full = DMA5StageFromWindow(CGRectMake(0, -kStageBarHeight, sc.width, sc.height + kStageBarHeight));
    DMAerial5SyncState(stage, target);
    UIView *veil = [[UIView alloc] initWithFrame:CGRectMake(m.left, m.top, full.size.width - m.left - m.right, full.size.height - m.top - m.bottom)];
    veil.accessibilityIdentifier = @"MSBVeil-entrance";
    veil.backgroundColor = gVeilColor ?: [UIColor systemBackgroundColor];
    veil.clipsToBounds = YES; veil.userInteractionEnabled = NO;
    veil.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    snap.layer.anchorPoint = CGPointZero;
    snap.frame = CGRectMake(0, 0, ss.width, ss.height);
    snap.transform = CGAffineTransformIdentity;
    [veil addSubview:snap];
    objc_setAssociatedObject(stage, kA5VeilKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (the theme adds no veil of its own)
    objc_setAssociatedObject(stage, kStageVeilViewKey, veil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(stage, kStageCascadedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // placed by the entrance, not tiled again
    objc_setAssociatedObject(stage, kStageEnteringKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    DMAerial5Theme(stage);   // chrome, rim, grips in place before the first frame
    UIView *in = DMStageInnerView(stage);
    UIView *lights = objc_getAssociatedObject(stage, kStageLightsKey);
    if (in) [stage insertSubview:veil aboveSubview:in]; else if (lights) [stage insertSubview:veil belowSubview:lights]; else [stage addSubview:veil];
    UIView *chrome = objc_getAssociatedObject(stage, kA5ChromeKey), *rim = objc_getAssociatedObject(stage, kA5RimKey);
    if (MSBReduceMotion()) {
        // Reduce Motion: no flight out of the full screen. The window is put straight into the state the spring below ends in and fades in
        // while the full-screen picture under it fades out (the lights fade in where they are, DMDropLights).
        CGFloat cw = target.size.width - m.left - m.right, ch = target.size.height - m.top - m.bottom;
        CGFloat rs = MAX(cw / ss.width, ch / (ss.height - kStageBarHeight)), rx = rs, ry = rs;   // (its shape kept, as in the flight below)
        CGFloat rox = (cw - ss.width * rs) / 2.0;
        SEL rmScale = DMAerialSel(@"adjustContentScaleToHost");
        UIView *cover = gStageCover;
        [UIView performWithoutAnimation:^{
            [stage.layer removeAllAnimations];   // Aerial's own fade / scale-in
            stage.transform = CGAffineTransformIdentity;
            stage.frame = target;
            veil.frame = CGRectMake(m.left, m.top, cw, ch);
            [stage layoutIfNeeded];
            chrome.layer.cornerRadius = kMilkyWayCorner; rim.layer.cornerRadius = kMilkyWayCorner; veil.layer.cornerRadius = kMilkyWayCorner;
            snap.transform = CGAffineTransformMake(rx, 0, 0, ry, rox, -kStageBarHeight * ry);
            if ([stage respondsToSelector:rmScale]) ((void (*)(id, SEL))objc_msgSend)(stage, rmScale);
            stage.alpha = 0.0;
        }];
        [UIView animateWithDuration:kMSBRMDuration delay:0 options:UIViewAnimationOptionCurveEaseInOut | UIViewAnimationOptionAllowUserInteraction
                         animations:^{ stage.alpha = 1.0; cover.alpha = 0.0; }
                         completion:^(BOOL finished) {
            if (cover && gStageCover == cover) DMStageCoverRemove();
            objc_setAssociatedObject(stage, kStageEnteringKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            DMRememberStageFrame(stage);
        }];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ objc_setAssociatedObject(stage, kStageEnteringKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); });   // safety
        if ([lights isKindOfClass:[UIView class]] && gShowWindowButtons) { lights.alpha = 0.0; DMDropLights(stage, lights); }
        DMLog([NSString stringWithFormat:@"[aerial5] %@: window fading in from full screen to %@ (Reduce Motion)", DMStageBundle(stage), NSStringFromCGRect(target)]);
        DMVeilCheck(stage, veil, CACurrentMediaTime());
        return;
    }
    [UIView performWithoutAnimation:^{
        [stage.layer removeAllAnimations];   // Aerial's own fade / scale-in
        stage.transform = CGAffineTransformIdentity;
        stage.alpha = 1.0;
        stage.frame = full;
        [stage layoutIfNeeded];
        chrome.layer.cornerRadius = 0.0; rim.layer.cornerRadius = 0.0; veil.layer.cornerRadius = 0.0;   // the full screen has square corners
    }];
    DMStageCoverRemove();   // the window now shows exactly what the cover showed
    CGFloat contentW = target.size.width - m.left - m.right, contentH = target.size.height - m.top - m.bottom;
    // (one scale for both sides, so the full-screen picture keeps its shape as it flies into the window: scaled to fill the content area and
    //  centred across it, the veil clipping what is left over. Scaled separately the picture was squeezed to the window's shape -- round clock
    //  faces flew in as ovals for 0.4 s, iPad 2 and the 17.5 iPad, Aerial 5.1, 24 Oct 2026)
    CGFloat es = MAX(contentW / ss.width, contentH / (ss.height - kStageBarHeight)), ex = es, ey = es;
    CGFloat ox = (contentW - ss.width * es) / 2.0;
    DM_FEATURE_MARK("aerial-green-out-keeps-shape");
    SEL scaleSel = DMAerialSel(@"adjustContentScaleToHost");
    [UIView animateWithDuration:0.46 delay:0 usingSpringWithDamping:0.86 initialSpringVelocity:0
                        options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction animations:^{
        stage.frame = target;
        [stage layoutIfNeeded];
        chrome.layer.cornerRadius = kMilkyWayCorner; rim.layer.cornerRadius = kMilkyWayCorner; veil.layer.cornerRadius = kMilkyWayCorner;
        snap.transform = CGAffineTransformMake(ex, 0, 0, ey, ox, -kStageBarHeight * ey);   // the full-screen app's status bar strip goes under the title bar
        if ([stage respondsToSelector:scaleSel]) ((void (*)(id, SEL))objc_msgSend)(stage, scaleSel);
    } completion:^(BOOL finished) {
        objc_setAssociatedObject(stage, kStageEnteringKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMRememberStageFrame(stage);
    }];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ objc_setAssociatedObject(stage, kStageEnteringKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); });   // safety
    if ([lights isKindOfClass:[UIView class]] && gShowWindowButtons) {   // the status bar's lights drop into the title bar, like on 3.0
        lights.alpha = 0.0;
        __weak UIView *wl = lights;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.12 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ UIView *l = wl; if (l) DMDropLights(stage, l); });
    }
    DMLog([NSString stringWithFormat:@"[aerial5] %@: window flying in from full screen to %@", DMStageBundle(stage), NSStringFromCGRect(target)]);
    DMVeilCheck(stage, veil, CACurrentMediaTime());
}
// Aerial 5.0's margins around the app inside a stage are NOT the same for every window: on the M1 (iOS 15) some windows measured 13/6/12/6 while
// the rest had 13/6/20/6, and a resize in progress measures in-between values (19.6, iPad 2). The one global value used to follow whichever window
// was themed last, so it flipped, and with it every layout's stage frame (window heights 668 / 676 on the M1), the chrome of every other window
// (drawn 8 pt off its app) and the "put back" checks. Now each window keeps its own measured margins for drawing its chrome (DMA5InsetsOf), and
// the standard margins that the layouts use (gA5Insets) change only when a settled measurement differs on windows of two different apps while no
// settled window still has the old value (an Aerial update that changes its layout) -- never because of one odd window among others. A window that
// is the only one measured is enough on its own (1.4.1): every window on the M1 has 13/6/12/6 since, so with one window the layouts kept the
// built-in 13/6/20/6 and Fill or a half reached 8 pt under the Dock; the standard was learnt only once a second app's window had settled.
// When the standard changes, the windows that were put in a layout with the old one are put in it again (DMA5InsetsChangedRelayout).
static const void *kA5StageInsetsKey = &kA5StageInsetsKey;   // this window's own margins (NSValue UIEdgeInsets)
static const void *kA5InsetsNotedKey = &kA5InsetsNotedKey;   // the odd margins already logged for it
static BOOL DMA5InsetsSame(UIEdgeInsets a, UIEdgeInsets b) { return fabs(a.top - b.top) <= 0.25 && fabs(a.left - b.left) <= 0.25 && fabs(a.bottom - b.bottom) <= 0.25 && fabs(a.right - b.right) <= 0.25; }
static UIEdgeInsets DMA5InsetsOf(UIView *stage) {
    NSValue *v = stage ? objc_getAssociatedObject(stage, kA5StageInsetsKey) : nil;
    return v ? v.UIEdgeInsetsValue : gA5Insets;
}
static void DMA5InsetsChangedRelayout(UIEdgeInsets was);
// 1.7.5 item 11: a window a restore brings back from another engine's save (Zetsu's, MilkyWay4's: the window's own frame) is turned into Aerial's
// stage with the margins known at that moment -- Aerial's standard 13/6/20/6 until a window has been measured; the M1's are 13/6/12/6 -- so the first
// window after a switch to Aerial came out 8 pt taller than it was, out of its layout (Clock's bottom-right quarter 363.8 -> 371.8 pt tall, its
// bottom in the Dock's line; 1.7.4 R1 N3). Each such window keeps the window it is to draw (DMA5NoteProvisionalPlace); once its own margins are
// measured, settled and not the ones it was placed with, it is placed again with them -- unless it has been moved since (then it is the user's).
static const void *kA5ProvisionalPlaceKey = &kA5ProvisionalPlaceKey;   // (@[the stage frame placed, the window to draw, the margins used])
static void DMA5ProvisionalPlaceCheck(UIView *stage, UIEdgeInsets m, UIView *holder);
static void DMA5NoteProvisionalPlace(UIView *stage, CGRect placed) {
    if (!stage || CGRectIsNull(placed)) return;
    objc_setAssociatedObject(stage, kA5ProvisionalPlaceKey, @[[NSValue valueWithCGRect:placed], [NSValue valueWithCGRect:DMA5WindowFromStage(placed)], [NSValue valueWithUIEdgeInsets:gA5Insets]], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak UIView *ws = stage;   // (its own margins may be known already -- measured before it was placed: then once the move is over)
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIView *st = ws;
        NSValue *own = st ? objc_getAssociatedObject(st, kA5StageInsetsKey) : nil;
        if (own && objc_getAssociatedObject(st, kA5ProvisionalPlaceKey)) DMA5ProvisionalPlaceCheck(st, own.UIEdgeInsetsValue, DMStageInnerView(st));
    });
}
static void DMA5ProvisionalPlaceCheck(UIView *stage, UIEdgeInsets m, UIView *holder) {
    NSNumber *born = objc_getAssociatedObject(stage, kA5BornKey);   // (settled, as for the standard margins below)
    if (!born || CACurrentMediaTime() - born.doubleValue < 1.0 || stage.layer.animationKeys.count || holder.layer.animationKeys.count || !CGAffineTransformIsIdentity(holder.transform)
        || !CGAffineTransformIsIdentity(stage.transform) || DMAerial5GestureLive(stage) || [objc_getAssociatedObject(stage, kStageEnteringKey) boolValue]) return;
    NSArray<NSValue *> *rec = objc_getAssociatedObject(stage, kA5ProvisionalPlaceKey);
    objc_setAssociatedObject(stage, kA5ProvisionalPlaceKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (rec.count != 3) return;
    CGRect placed = rec[0].CGRectValue, drawn = rec[1].CGRectValue, f = stage.frame;
    if (DMA5InsetsSame(rec[2].UIEdgeInsetsValue, m)) return;   // (placed with its own margins: right as it is)
    if (fabs(f.origin.x - placed.origin.x) > 1.0 || fabs(f.origin.y - placed.origin.y) > 1.0 || fabs(f.size.width - placed.size.width) > 1.0 || fabs(f.size.height - placed.size.height) > 1.0) return;
    MSBDStageMargins own = { m.top, m.left, m.bottom, m.right };
    CGRect t = MSBDStageFromWindowFrame(drawn, own);
    if (fabs(t.origin.x - f.origin.x) < 0.5 && fabs(t.origin.y - f.origin.y) < 0.5 && fabs(t.size.width - f.size.width) < 0.5 && fabs(t.size.height - f.size.height) < 0.5) return;
    DM_FEATURE_MARK("a5-restore-own-margins");
    DMLog([NSString stringWithFormat:@"[restore] %@: placed with the margins known then (%.1f/%.1f/%.1f/%.1f), its own are %.1f/%.1f/%.1f/%.1f: placed again so it draws %@ (stage %@ -> %@)",
           DMStageBundle(stage), rec[2].UIEdgeInsetsValue.top, rec[2].UIEdgeInsetsValue.left, rec[2].UIEdgeInsetsValue.bottom, rec[2].UIEdgeInsetsValue.right, m.top, m.left, m.bottom, m.right,
           NSStringFromCGRect(drawn), NSStringFromCGRect(f), NSStringFromCGRect(t)]);
    __weak UIView *ws = stage;
    dispatch_async(dispatch_get_main_queue(), ^{ UIView *st = ws; if (!st || st.hidden || DMStageMinimized(st)) return; DMSetStageIntent(st, t); DMAerialMoveStage(st, t, nil); });   // (not inside this layout pass)
}
static void DMA5NoteStageInsets(UIView *stage, UIEdgeInsets m, UIView *holder) {
    NSValue *prev = objc_getAssociatedObject(stage, kA5StageInsetsKey);
    BOOL stable = prev && DMA5InsetsSame(prev.UIEdgeInsetsValue, m);
    if (!stable) objc_setAssociatedObject(stage, kA5StageInsetsKey, [NSValue valueWithUIEdgeInsets:m], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (stable && objc_getAssociatedObject(stage, kA5ProvisionalPlaceKey)) DMA5ProvisionalPlaceCheck(stage, m, holder);   // (1.7.5 item 11)
    if (!stable || DMA5InsetsSame(m, gA5Insets)) return;
    // settled: the same on two passes, nothing moving it (no animation, gesture, entrance or opening zoom), the app not scaled inside it
    NSNumber *born = objc_getAssociatedObject(stage, kA5BornKey);
    if (!born || CACurrentMediaTime() - born.doubleValue < 1.0 || stage.layer.animationKeys.count || holder.layer.animationKeys.count || !CGAffineTransformIsIdentity(holder.transform)
        || !CGAffineTransformIsIdentity(stage.transform) || DMAerial5GestureLive(stage) || [objc_getAssociatedObject(stage, kStageEnteringKey) boolValue]) return;
    NSValue *noted = objc_getAssociatedObject(stage, kA5InsetsNotedKey);
    if (!noted || !DMA5InsetsSame(noted.UIEdgeInsetsValue, m)) {
        objc_setAssociatedObject(stage, kA5InsetsNotedKey, [NSValue valueWithUIEdgeInsets:m], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMLog([NSString stringWithFormat:@"[aerial5] %@: its own app holder margins are %.1f/%.1f/%.1f/%.1f, the standard ones %.1f/%.1f/%.1f/%.1f: its chrome follows its own, the layouts keep the standard (frame %@)",
               DMStageBundle(stage), m.top, m.left, m.bottom, m.right, gA5Insets.top, gA5Insets.left, gA5Insets.bottom, gA5Insets.right, NSStringFromCGRect(stage.frame)]);
    }
    NSMutableSet<NSString *> *agree = [NSMutableSet set], *measured = [NSMutableSet set];
    for (UIView *st in DMAerialStages()) {
        NSValue *v = objc_getAssociatedObject(st, kA5StageInsetsKey);
        if (!v || st.hidden || DMStageMinimized(st)) continue;
        if (DMA5InsetsSame(v.UIEdgeInsetsValue, gA5Insets)) return;   // a window still has the standard margins: they stay
        if (DMStageBundle(st).length) [measured addObject:DMStageBundle(st)];
        if (DMA5InsetsSame(v.UIEdgeInsetsValue, m) && DMStageBundle(st).length) [agree addObject:DMStageBundle(st)];
    }
    if (!agree.count || agree.count < MIN((NSUInteger)2, measured.count)) return;   // (two apps when two or more are measured; the only one alone)
    if (DMTestFlag("/tmp/msb-a5-insets-two") && agree.count < 2) return;   // debug: the rule before 1.4.1 (two apps needed)
    DMLog([NSString stringWithFormat:@"[aerial5] app holder margins are now %.1f/%.1f/%.1f/%.1f in every window (%lu apps; were %.1f/%.1f/%.1f/%.1f): the layouts use them",
           m.top, m.left, m.bottom, m.right, (unsigned long)agree.count, gA5Insets.top, gA5Insets.left, gA5Insets.bottom, gA5Insets.right]);
    UIEdgeInsets was = gA5Insets;
    gA5Insets = m;
    if (!DMTestFlag("/tmp/msb-a5-insets-norelayout")) dispatch_async(dispatch_get_main_queue(), ^{ DMA5InsetsChangedRelayout(was); });   // (debug flag: before 1.4.1)
}
// The standard margins changed (above): every layout's stage frame changes with them, so a window put in a layout with the old ones is that much
// off it -- 13/6/20/6 -> 13/6/12/6 on the M1: Fit to Window's tiles, placed a second before the second window settled, reached 8 pt under the Dock
// and stayed so (Fit's check found them 8 pt taller than their slots) until they were tiled again. Each such window is put in its layout again with
// the new margins: Fit to Window's tiles by their slots, any other window (the Window menu's layouts) by the layout its stage matched exactly as
// the old margins drew it. Windows elsewhere (moved or sized by hand) are left alone. (Aerial 5.0 only: the margins are Aerial 5.0's.)
static void DMA5InsetsChangedRelayout(UIEdgeInsets was) {
    if (!DMA5MacGeometry() || DMA5InsetsSame(was, gA5Insets)) return;
    UIEdgeInsets now = gA5Insets;
    if (gA5ProvisionalLast.count) {   // (1.7.5 item 11: the green's places a restore turned into stages with the old margins: the same windows with these)
        MSBDStageMargins nm = { now.top, now.left, now.bottom, now.right };
        NSMutableArray *redone = [NSMutableArray array];
        for (NSString *b in gA5ProvisionalLast) {
            NSArray<NSValue *> *rec = gA5ProvisionalLast[b];
            NSValue *cur = gLastWindowFrames[b];
            if (!cur || !CGRectEqualToRect(CGRectIntegral(cur.CGRectValue), CGRectIntegral(rec[0].CGRectValue))) continue;   // (kept anew since: Aerial's own)
            gLastWindowFrames[b] = [NSValue valueWithCGRect:MSBDStageFromWindowFrame(rec[1].CGRectValue, nm)];
            [redone addObject:b];
        }
        gA5ProvisionalLast = nil;
        if (redone.count) DMLog([NSString stringWithFormat:@"[restore] the green's places of %@ turned again with these margins", [redone componentsJoinedByString:@", "]]);
    }
    NSArray<NSString *> *names = @[@"fill", @"left", @"right", @"top", @"bottom", @"topleft", @"topright", @"bottomleft", @"bottomright", @"center", @"small", @"medium", @"large"];
    CGRect u = DMUsableArea(); CGSize scr = [UIScreen mainScreen].bounds.size;
    CGRect before[13];
    gA5Insets = was;   // (the layouts as the old margins drew them; main thread, put back at once)
    for (NSUInteger i = 0; i < names.count; i++) before[i] = DMA5StageFromWindow(DMWindowSlotInArea(names[i], u, scr));   // (= DMLayoutFrame)
    gA5Insets = now;
    BOOL fit = DMFitEnabled() && gFitGroup.count > 0;
    NSMutableArray<NSString *> *put = [NSMutableArray array];
    for (UIView *st in DMAerialStages()) {
        NSString *b = DMStageBundle(st);
        if (!b.length || st.hidden || DMStageMinimized(st) || (fit && [gFitGroup containsObject:b])) continue;   // (Fit's tiles: by their slots, below)
        CGRect f = st.frame;
        for (NSUInteger i = 0; i < names.count; i++) {
            CGRect o = before[i];
            if (CGRectIsNull(o) || fabs(o.origin.x - f.origin.x) > 1.0 || fabs(o.origin.y - f.origin.y) > 1.0 || fabs(o.size.width - f.size.width) > 1.0 || fabs(o.size.height - f.size.height) > 1.0) continue;
            CGRect t = DMLayoutFrame(names[i]);
            if (!CGRectIsNull(t) && !CGRectEqualToRect(CGRectIntegral(t), CGRectIntegral(f))) { DMSetStageIntent(st, t); DMAerialMoveStage(st, t, nil); [put addObject:[NSString stringWithFormat:@"%@=%@", b, names[i]]]; }
            break;
        }
    }
    if (fit) DMApplyGroupSlots(nil);
    DM_FEATURE_MARK("a5-insets-relayout");
    DMLog([NSString stringWithFormat:@"[aerial5] the layouts' margins changed: windows in a layout follow (%@%@)", put.count ? [put componentsJoinedByString:@" "] : @"no Window menu layout", fit ? [NSString stringWithFormat:@"; Fit to Window's %lu tiles laid out again", (unsigned long)gFitGroup.count] : @""]);
}
static void DMAerial5Theme(UIView *stage) {
    if (gA5ThemeOff) return;
    BOOL dark = DMSystemInterfaceStyle() == UIUserInterfaceStyleDark;
    UIColor *base = dark ? [UIColor blackColor] : [UIColor whiteColor];
    UIColor *bar = dark ? [UIColor colorWithWhite:0.19 alpha:1.0] : [UIColor colorWithWhite:0.91 alpha:1.0];
    BOOL minimized = [DMStageValue(stage, @[@"_isMinimized"]) boolValue];
    CGSize S = stage.bounds.size;
    // 1. Aerial's "..." menu and bottom scale pill: not wanted (the Window menu, our lights and our two bottom-corner resize grips do their job;
    //    leaving the bottom pill touchable intercepted scroll drags starting within ~16 pt of the window's bottom edge)
    UIView *menu = DMStageValue(stage, @[@"_menuButton"]);
    if ([menu isKindOfClass:[UIView class]]) { DMA5Set(menu, YES, 0.0); if (menu.userInteractionEnabled) menu.userInteractionEnabled = NO; }
    UIView *minus = DMStageValue(stage, @[@"_minusHandle"]);
    if ([minus isKindOfClass:[UIView class]]) {
        if (!minimized) {
            DMA5Set(minus, YES, 0.0);
            if (minus.userInteractionEnabled) minus.userInteractionEnabled = NO;
        } else {
            if (minus.hidden) { minus.hidden = NO; minus.alpha = 1.0; }
            if (!minus.userInteractionEnabled) minus.userInteractionEnabled = YES;
        }
    }
    // 2. the frame: Aerial's frosted material hidden, our chrome behind everything. The chrome IS the window, drawn like Aerial 3.0's: the 24 pt
    //    title bar right above the app, the app edge to edge under it, 12 pt continuous corners, a hairline -- see DMA5StageFromWindow for why it is
    //    smaller than the stage. It keeps its distance to the stage's edges by autoresizing, so it follows every animated move or resize of the stage
    //    in the same animation (a frame written from the tick lagged behind Aerial's animations).
    UIView *chrome = objc_getAssociatedObject(stage, kA5ChromeKey);
    UIView *in0 = DMStageInnerView(stage);
    if (in0 && !minimized && S.width > 150.0 && S.height > 150.0) {   // Aerial's own margins, measured (the same for every window; kept for the layouts)
        CGRect h = in0.frame;
        UIEdgeInsets m = UIEdgeInsetsMake(h.origin.y, h.origin.x, S.height - CGRectGetMaxY(h), S.width - CGRectGetMaxX(h));
        // (a brand-new stage can have its holder still filling it for a moment -- measured 0/0/0.4/0 once, and a Fit move made then used those
        // margins -- so only a real Aerial layout, with its strip and margins, counts)
        BOOL sane = m.top >= 5 && m.top <= 40 && m.left >= 1 && m.left <= 30 && m.bottom >= 5 && m.bottom <= 40 && m.right >= 1 && m.right <= 30;
        if (sane) DMA5NoteStageInsets(stage, m, in0);
    }
    for (UIView *v in stage.subviews) if ([v isKindOfClass:[UIVisualEffectView class]] && fabs(v.bounds.size.width - S.width) < 1.5 && fabs(v.bounds.size.height - S.height) < 1.5) {   // (Aerial rounds its size: 898.5 in a 898.85 stage)
        if (!minimized && !v.hidden) { v.hidden = YES; gA5Rewrites++; }
        if (minimized && v.hidden) v.hidden = NO;   // the minimized chip keeps Aerial's own look
    }
    CGFloat radius = kMilkyWayCorner;
    if (!chrome) {
        chrome = [[UIView alloc] init];
        chrome.userInteractionEnabled = NO;
        chrome.accessibilityIdentifier = @"MSBChrome";
        chrome.layer.cornerCurve = kCACornerCurveContinuous;
        chrome.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        objc_setAssociatedObject(stage, kA5ChromeKey, chrome, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMLog([NSString stringWithFormat:@"[aerial5] %@: Mac window theme applied (Aerial 3.0 shape, holder margins %.0f/%.0f/%.0f/%.0f)", DMStageBundle(stage), gA5Insets.top, gA5Insets.left, gA5Insets.bottom, gA5Insets.right]);
    }
    if (chrome.superview != stage || stage.subviews.firstObject != chrome) [stage insertSubview:chrome atIndex:0];
    UIEdgeInsets mi = DMA5InsetsOf(stage);   // (this window's own margins: they are not the same for every window, see DMA5NoteStageInsets)
    CGRect cf = CGRectMake(mi.left, mi.top - kStageBarHeight, S.width - mi.left - mi.right, S.height - mi.top - mi.bottom + kStageBarHeight);
    { CGRect c0 = chrome.frame; if (fabs(c0.origin.x - cf.origin.x) > 0.25 || fabs(c0.origin.y - cf.origin.y) > 0.25 || fabs(c0.size.width - cf.size.width) > 0.25 || fabs(c0.size.height - cf.size.height) > 0.25) chrome.frame = cf; }
    if (chrome.hidden != minimized) chrome.hidden = minimized;
    if (![chrome.backgroundColor isEqual:bar]) chrome.backgroundColor = bar;
    if (fabs(chrome.layer.cornerRadius - radius) > 0.01) chrome.layer.cornerRadius = radius;
    if (chrome.layer.borderWidth != 0.0) chrome.layer.borderWidth = 0.0;
    // the hairline goes on a rim of ours ABOVE the app (Aerial 3.0 draws it on the stage's own layer, over the content): on the chrome, under the
    // app, it only showed along the title bar (measured: 3.0's left/bottom edge pixel 64 on dark, ours 30)
    UIView *rim = objc_getAssociatedObject(stage, kA5RimKey);
    if (!rim) {
        rim = [[UIView alloc] init];
        rim.userInteractionEnabled = NO; rim.accessibilityIdentifier = @"MSBRim"; rim.backgroundColor = nil;
        rim.layer.cornerRadius = radius; rim.layer.cornerCurve = kCACornerCurveContinuous; rim.layer.borderWidth = 0.5;
        rim.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        objc_setAssociatedObject(stage, kA5RimKey, rim, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    { CGRect r0 = rim.frame; if (fabs(r0.origin.x - cf.origin.x) > 0.25 || fabs(r0.origin.y - cf.origin.y) > 0.25 || fabs(r0.size.width - cf.size.width) > 0.25 || fabs(r0.size.height - cf.size.height) > 0.25) rim.frame = cf; }
    if (rim.hidden != minimized) rim.hidden = minimized;
    if (in0) {
        NSArray *subs = stage.subviews; NSUInteger ii = [subs indexOfObjectIdenticalTo:in0], ri = [subs indexOfObjectIdenticalTo:rim];
        if (rim.superview != stage || ri == NSNotFound || ri < ii) [stage insertSubview:rim aboveSubview:in0];
    }
    CGColorRef border = (dark ? [UIColor colorWithWhite:1.0 alpha:0.16] : [UIColor colorWithWhite:0.0 alpha:0.14]).CGColor;
    if (!CGColorEqualToColor(rim.layer.borderColor, border)) rim.layer.borderColor = border;
    // 3. no shadow: Aerial 3.0's windows have none (measured on captures: the pixels right outside a 3.0 window are untouched); Aerial 5.0's own
    //    stage shadow is switched off while it is a window (a minimized chip keeps Aerial's look)
    CALayer *L = stage.layer;
    if (!minimized && L.shadowOpacity != 0.0f) L.shadowOpacity = 0.0f;
    // 3b. the app's corners: square at the top (right under the title bar), the window's 12 pt at the bottom. Aerial rounds its holder by 30 pt
    //     on every layout pass; its own radius is disarmed (no corners masked) and the app's picture inside rounds itself (see DMA5SyncHostMask).
    if (in0 && !minimized && in0.layer.maskedCorners != 0) in0.layer.maskedCorners = 0;
    // 4. no white: the app's holder and any big plain view waiting for the app take the base colour (the holder hands its colour to the app's
    //    picture once that is in: DMA5ClipHosts)
    UIView *inner = DMStageInnerView(stage);
    for (UIView *v in stage.subviews) {
        if (v == chrome || [v.accessibilityIdentifier hasPrefix:@"MSB"] || ![NSStringFromClass([v class]) isEqualToString:@"UIView"] || v.hidden) continue;
        if (v.bounds.size.width <= 200.0 || v.bounds.size.height <= 100.0 || !v.backgroundColor) continue;
        CGFloat a = 0; [v.backgroundColor getWhite:NULL alpha:&a];
        if (a < 0.5) continue;   // Aerial's near-transparent touch overlay stays as it is
        if (![v.backgroundColor isEqual:base]) { v.backgroundColor = base; gA5Rewrites++; }
    }
    // 5. Aerial's white corner handles: invisible but still touchable; our grips at the two resizing corners
    if (!minimized) {
        for (NSString *key in @[@"_handleBL", @"_handleBR", @"_handleTL", @"_handleTR"]) {
            UIView *h = DMStageValue(stage, @[key]);
            if ([h isKindOfClass:[UIView class]] && !h.hidden && fabs(h.alpha - 0.011) > 0.001) { h.alpha = 0.011; gA5Rewrites++; }
        }
        for (int side = 0; side < 2; side++) {
            UIView *h = DMStageValue(stage, @[side == 0 ? @"_handleBL" : @"_handleBR"]);
            const void *key = side == 0 ? kA5GripBLKey : kA5GripBRKey;
            // the grip sits in a small holder of ours that keeps its distance to the window's bottom corner by autoresizing (so it moves with the
            // window in the same animation); where Aerial 3.0 has it: 12 pt in from the window's corner
            DMA5GripBox *box = objc_getAssociatedObject(stage, key);
            if (!box) {
                box = [[DMA5GripBox alloc] initWithFrame:CGRectMake(0, 0, 32.0, 32.0)];
                box.accessibilityIdentifier = @"MSBGrip";
                box.autoresizingMask = UIViewAutoresizingFlexibleTopMargin | (side == 0 ? UIViewAutoresizingFlexibleRightMargin : UIViewAutoresizingFlexibleLeftMargin);
                UIView *g = DMMakeResizeGrip(); g.userInteractionEnabled = NO;
                g.center = CGPointMake(side == 0 ? kMilkyWayCorner : 32.0 - kMilkyWayCorner, 32.0 - kMilkyWayCorner);   // 12 pt in from the corner, like 3.0
                g.transform = CGAffineTransformMakeRotation(side == 0 ? -M_PI_4 : M_PI_4);
                [box addSubview:g];
                // (the box is clear apart from the grip mark, and the render server hands a touch to the layer that has content there: over the
                //  app's corner the touch went to the app and never reached SpringBoard, so only the part of the box over Aerial's own handle
                //  (alpha 0.011, below the app) resized -- from the middle of the grip mark down; a finger on the grip or above it did nothing.
                //  iPad 2 16.7.7, Aerial 5.1, 1.6.0 RC check: touches traced, only _UISystemGestureWindow got them. Zetsu's and MilkyWay's boxes
                //  had the same fix; opaque for hit-testing, the whole box takes the touch and hands it to the handle, nothing is drawn)
                SEL opaque = NSSelectorFromString(@"setHitTestsAsOpaque:");
                if ([box.layer respondsToSelector:opaque] && !DMTestFlag("/tmp/msb-a5-clearbox")) ((void (*)(id, SEL, BOOL))objc_msgSend)(box.layer, opaque, YES);
                objc_setAssociatedObject(stage, key, box, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            if (box.superview != stage) [stage addSubview:box];
            BOOL live = [h isKindOfClass:[UIView class]] && !h.hidden;
            if (box.handle != h) box.handle = [h isKindOfClass:[UIView class]] ? h : nil;
            [box watchHandle];
            DMA5CornerMinWatch(h);   // (its drags never make the window smaller than a window may be: DMA5CornerMinimum)
            if (box.hidden == live) box.hidden = !live;
            if (!live) continue;
            UIView *grip = box.subviews.firstObject;
            BOOL showGrip = DMShowResizeHandlesForStage(stage);
            if (grip && grip.hidden == showGrip) grip.hidden = !showGrip;
            UIColor *gc = DMResizeGripColorFor(DMStageBundle(stage), dark);
            if (![grip.backgroundColor isEqual:gc]) grip.backgroundColor = gc;
            CGRect bf = CGRectMake(side == 0 ? cf.origin.x : CGRectGetMaxX(cf) - 32.0, CGRectGetMaxY(cf) - 32.0, 32.0, 32.0);
            if (fabs(box.frame.origin.x - bf.origin.x) > 0.25 || fabs(box.frame.origin.y - bf.origin.y) > 0.25) box.frame = bf;
        }
    } else {
        for (int i = 0; i < 2; i++) { UIView *g = objc_getAssociatedObject(stage, i == 0 ? kA5GripBLKey : kA5GripBRKey); if (g && !g.hidden) g.hidden = YES; }
    }
    // 6. the veil: covers the app from the moment its content is attached until it has drawn and settled (then fades), like 3.0
    if (inner && !objc_getAssociatedObject(stage, kA5VeilKey)) {
        objc_setAssociatedObject(stage, kA5VeilKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (!gRestoringWindowsFlag() && !DMTestFlag("/tmp/msb-a5-noveil")) {
            UIView *veil = [[UIView alloc] initWithFrame:inner.frame];
            veil.accessibilityIdentifier = @"MSBVeil-a5";
            veil.backgroundColor = [UIColor systemBackgroundColor];
            veil.userInteractionEnabled = NO;
            veil.layer.cornerRadius = kMilkyWayCorner; veil.layer.cornerCurve = kCACornerCurveContinuous; veil.layer.maskedCorners = kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner; veil.clipsToBounds = YES;
            [stage insertSubview:veil aboveSubview:inner];
            objc_setAssociatedObject(veil, kVeilQuickKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(stage, kStageVeilViewKey, veil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            DMAerialMarkWorking();   // (Aerial made a window: it is activated, whatever the 3 s check sees later -- DMAerialCheckItWorked)
            DMLog([NSString stringWithFormat:@"[veil] %@: new Aerial 5.0 window veiled until the app has drawn", DMStageBundle(stage)]);
            DMVeilCheck(stage, veil, CACurrentMediaTime());
        }
    }
    // (the app area's own rounded corners are left to Aerial: it re-applies its 30 pt radius on every layout pass -- measured live, 8 resets in 0.1 s)
    UIView *veil = objc_getAssociatedObject(stage, kStageVeilViewKey);
    if (veil.superview == stage && inner && !CGRectEqualToRect(veil.frame, inner.frame)) veil.frame = inner.frame;
    if (veil.superview == stage && inner && (veil.layer.cornerRadius != kMilkyWayCorner || veil.layer.maskedCorners != (kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner))) {   // the app's own shape (see 3b)
        veil.layer.cornerRadius = kMilkyWayCorner; veil.layer.cornerCurve = kCACornerCurveContinuous; veil.layer.maskedCorners = kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
    }
    // the lights and grips stay on top
    DMStageLights *lights = objc_getAssociatedObject(stage, kStageLightsKey);
    if (lights && stage.subviews.lastObject != lights && DMA5ViewCovered(stage, lights)) [stage bringSubviewToFront:lights];
}
// ---- Aerial 5.0: a window moves by its title strip only (like 3.0 and MilkyWay) ----------------------------------------------------------------
// Aerial 5.0 drags a window with a pan recogniser on the whole stage, so a touch or scroll inside the app first nudged the window. Without
// hooking Aerial, each stage gets one extra recogniser of ours that never recognises anything: its delegate is asked about every touch that
// lands in the window before any recogniser sees it move, and uses that moment to switch Aerial's drag recogniser on (touch in the title strip
// above the app) or off (touch anywhere else). Aerial's recogniser is only switched back on if we were the ones who switched it off, so its own
// "lock window" mode keeps working. Trackpad two-finger scrolling never drags a window (its scroll types are cleared).
static const void *kA5DragGuardKey = &kA5DragGuardKey, *kA5DragOffByUsKey = &kA5DragOffByUsKey;
static char kA5DragDownKey, kA5DragSmoothKey;   // (on the stage: where the finger went down and where the window was then; on a drag recogniser, from its start: DMA5DragFollow)
@interface DMA5DragState : NSObject
@property (nonatomic, weak) UITouch *downTouch, *followTouch;
@property (nonatomic) NSTimeInterval downStamp;
@property (nonatomic) CGPoint began, before, lastAt, lastWay, handOff;
@property (nonatomic) double caught;
@property (nonatomic) BOOL downTwo, follows, hadMulti, handed;
@end
@implementation DMA5DragState
@end
static void DMA5NoteSmoothTouch(UIView *stage, UITouch *touch) {
    if (!stage || !touch) return;
    DMA5DragState *st = objc_getAssociatedObject(stage, &kA5DragSmoothKey);
    UITouch *had = st.downTouch;
    if (st && had && had != touch && had.phase != UITouchPhaseEnded && had.phase != UITouchPhaseCancelled) { st.downTwo = YES; return; }
    st = [DMA5DragState new];
    st.downTouch = touch; st.downStamp = touch.timestamp;
    objc_setAssociatedObject(stage, &kA5DragSmoothKey, st, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static UIPanGestureRecognizer *DMA5AerialDrag(UIView *stage) {
    for (UIGestureRecognizer *g in stage.gestureRecognizers)
        if ([g isMemberOfClass:[UIPanGestureRecognizer class]] && g != objc_getAssociatedObject(stage, kA5DragGuardKey)) return (UIPanGestureRecognizer *)g;
    return nil;
}
static BOOL DMA5DragAllowedAt(UIView *stage, CGPoint p) {   // p in the stage's coordinates
    UIView *inner = DMStageInnerView(stage);
    CGFloat stripBottom = (inner ? inner.frame.origin.y : 13.0) + (DMA5MacGeometry() ? DMA5StageShift() : 0.0);   // (a touch is where things are drawn)
    CGFloat stripTop = DMA5MacGeometry() ? stripBottom - kStageBarHeight - 4.0 : -12.0;   // our 24 pt title bar (it reaches above the stage) / Aerial's own strip
    CGFloat titleShift = DMAutoHideTitleShiftOf(stage);   // (slid down with the auto-hiding status bar: the strip is where it is drawn)
    stripTop += titleShift; stripBottom += titleShift;
    return p.y >= stripTop && p.y < stripBottom + 2.0 && p.x >= 0 && p.x <= stage.bounds.size.width;   // the title strip (plus the touch slop above it)
}
// A title-bar drag moves the window exactly as far as the finger (1.7.5 item 10): the window goes to where it was when the finger went down plus how
// far the finger has moved since, on every move, not Aerial's own deltas from wherever it left the window. Aerial moves by deltas from the drag's
// start, some 10-13 pt after the finger went down (its recogniser's threshold), so the window used to fall that far behind (+200 -> +206 on x at the
// side of the screen: iPadOS 15.6.1 and 17.5, Aerial 5.1). The start point comes from the guard (every touch in the window is offered to it first);
// on Aerial 3.0 from our -handlePan: hook, before Aerial's step (DMAerialPanFollow).
// 1.8.8.3 (GitHub #19; KT 24 Nov): on BOTH axes, with nothing held but the top, as Zetsu's, MilkyWay4's and our Stage Manager engine's
// windows go: left, right and down as far as the finger or the pointer takes it (the point they hold stays on the screen), the title bar never above
// the menu bar's line (DMTopLimit; 0 while the bar hides itself). Aerial's own step keeps the whole STAGE inside its window on every move: the centre
// clamped to half the stage's size from each edge, x and y (read in Aerial 3.0's -handlePan:; the same min / max pair in 5.0's and 5.1's step, the
// one AerialResolve.h takes for handlePan:; 5.1's drag area calls that step), so a window at an edge stopped 6 pt in at the sides (its stage's
// margins) and 9 pt above the bottom, and 1.7.5 kept x at the drawn window's edge. None of Aerial 5's classes may be hooked: this target runs after
// Aerial's step on the same recogniser, in the same touch event (nothing is drawn between them), and Aerial goes on from our place at its next step.
// Not for a window in Aerial's own Lock (its step moves nothing then: DMAerialStageLocked); in its Trim mode the trim's baseline goes the rest of the
// way with the window (DMAerialTrimFollow), as Aerial's step moves it by its own move. The place is kept at the end (-dragTrace:, -areaDrag:,
// DMAerialGestureAfter): Aerial's fit pass puts back the frame its own step saved, its clamped one, unless ours is written over it.
static CGFloat DMAerialDragTop(void) { return (DMA5MacGeometry() || gAerialFlavor == 3) ? DMTopLimit() : 0.0; }   // (Aerial 5's own look, debug: its own top)
// Aerial's Lock Stage (its window menu): its _lockMode, read by name with its type checked (the ivar names survive Aerial 5's renaming)
static BOOL DMAerialStageLocked(UIView *stage) {
    static Class seen = Nil; static Ivar iv = NULL;
    Class c = [stage class];
    if (c != seen) {
        seen = c; iv = class_getInstanceVariable(c, "_lockMode");
        const char *t = iv ? ivar_getTypeEncoding(iv) : NULL;
        if (!t || (t[0] != 'B' && t[0] != 'c')) iv = NULL;
    }
    return iv && *((uint8_t *)(__bridge void *)stage + ivar_getOffset(iv)) != 0;
}
// A drag of a window in Aerial's own Lock (1.8.8.4): Aerial's step moves nothing (it returns at once while _lockMode is on: 3.0's -handlePan:), and
// neither does anything of ours: no follow, no title bar kept under the menu bar, and at its end no snap (1.7.3's 45 pt snap still moved a locked
// window let go near an edge onto it), no title-bar record, no behind-the-Dock mark, no place kept: the window stays exactly where it is, as Aerial's
// Lock means. Its resize handles are Aerial's own, hidden while locked. YES: locked, the drag left alone (its start points dropped).
static BOOL DMAerialLockedDrag(UIView *stage, UIGestureRecognizer *g) {
    if (!stage || !DMAerialStageLocked(stage)) return NO;
    UIGestureRecognizerState s = g.state;
    if (s != UIGestureRecognizerStateBegan && s != UIGestureRecognizerStateChanged) {
        objc_setAssociatedObject(g, &kA5DragDownKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(g, &kA5DragSmoothKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(stage, &kA5DragDownKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(stage, &kA5DragSmoothKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (s == UIGestureRecognizerStateEnded) DMAerialLockedNote(stage);
    }
    return YES;
}
// Aerial's Trim mode: its step offsets the trim's baseline frame (_trimBaselineFrame, while _trimMode is on and it is not empty) by the move it made;
// the rest of our move goes onto it too, so the trim's end puts the window back where it is.
static void DMAerialTrimFollow(UIView *stage, CGFloat dx, CGFloat dy) {
    static Class seen = Nil; static Ivar on = NULL, fr = NULL;
    Class c = [stage class];
    if (c != seen) {
        seen = c; on = class_getInstanceVariable(c, "_trimMode"); fr = class_getInstanceVariable(c, "_trimBaselineFrame");
        const char *to = on ? ivar_getTypeEncoding(on) : NULL, *tf = fr ? ivar_getTypeEncoding(fr) : NULL;
        if (!to || (to[0] != 'B' && to[0] != 'c') || !tf || strncmp(tf, "{CGRect=", 8)) on = fr = NULL;
    }
    if (!on || !fr) return;
    uint8_t *base = (uint8_t *)(__bridge void *)stage;
    if (!base[ivar_getOffset(on)]) return;
    CGRect *b = (CGRect *)(base + ivar_getOffset(fr));
    if (!CGRectIsEmpty(*b)) *b = CGRectOffset(*b, dx, dy);
}
// A drop past an edge (once per drop, before the snap and the side Dock's keep-out): the line the device rows read, and the marker
static void DMAerialDropNote(UIView *stage, UIGestureRecognizerState s) {
    CGRect w = DMA5WindowFromStage(stage.frame);   // (the window as drawn: Aerial 5's stage less its margins; 3.0's stage is the window)
    CGSize scr = stage.superview.bounds.size;
    if (!(w.origin.x < -0.5 || CGRectGetMaxX(w) > scr.width + 0.5 || CGRectGetMaxY(w) > scr.height + 0.5)) return;
    DM_FEATURE_MARK("aerial-past-edge");
    DMLog([NSString stringWithFormat:@"[a5drag] %@ %@ past the screen's edge at %@ (screen %@), where the finger had it", DMStageBundle(stage),
           s == UIGestureRecognizerStateCancelled ? @"moved (cut short)" : @"let go", NSStringFromCGRect(w), NSStringFromCGSize(scr)]);
}
static void DMA5DragFollow(UIView *stage, UIPanGestureRecognizer *g, BOOL began) {
    if (!stage.superview) return;
    NSArray *down = objc_getAssociatedObject(began ? stage : g, &kA5DragDownKey);
    DMA5DragState *st = objc_getAssociatedObject(began ? stage : g, &kA5DragSmoothKey);
    if (began) {   // (taken by this drag: another finger touching the window meanwhile does not move its start)
        objc_setAssociatedObject(stage, &kA5DragDownKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(stage, &kA5DragSmoothKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(g, &kA5DragDownKey, down, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (down.count != 2 || DMAerialStageLocked(stage)) return;   // (Aerial's Lock: its step moved nothing, nor does this)
    CGPoint d = [down[0] CGPointValue], c0 = [down[1] CGPointValue], panNow = [g locationInView:stage.superview];
    UIGestureRecognizerState s = g.state;
    BOOL end = (s == UIGestureRecognizerStateEnded || s == UIGestureRecognizerStateCancelled);
    if (began) {
        UITouch *dt = st.downTouch;
        BOOL same = st && dt && !st.downTwo && g.numberOfTouches == 1 && dt.phase != UITouchPhaseEnded && dt.phase != UITouchPhaseCancelled;
        double lim = MSBDSmoothMaxBefore(same, same ? (dt.timestamp - st.downStamp) : 0.0);
        CGPoint before = CGPointMake(panNow.x - d.x, panNow.y - d.y);
        if (!(hypot(before.x, before.y) < lim)) {
            objc_setAssociatedObject(g, &kA5DragDownKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(g, &kA5DragSmoothKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            return;
        }
        if (!st) st = [DMA5DragState new];
        st.began = st.lastAt = panNow; st.before = before; st.caught = 0.0;
        st.follows = same; st.followTouch = same ? dt : nil;
        st.lastWay = CGPointZero; st.hadMulti = NO; st.handed = NO; st.handOff = CGPointZero;
        objc_setAssociatedObject(g, &kA5DragSmoothKey, st, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (!st) return;
    CGPoint now = panNow;
    if (st.follows && !st.handed) {
        UITouch *ft = st.followTouch;
        BOOL live = ft && ft.phase != UITouchPhaseEnded && ft.phase != UITouchPhaseCancelled;
        if (g.numberOfTouches >= 2) {
            st.hadMulti = YES;
            if (live) now = [ft locationInView:stage.superview];
            else { st.handed = YES; st.handOff = CGPointMake(st.lastWay.x - (panNow.x - st.began.x), st.lastWay.y - (panNow.y - st.began.y)); }
        } else if (st.hadMulti && !live && !end) {
            st.handed = YES;
            st.handOff = CGPointMake(st.lastWay.x - (panNow.x - st.began.x), st.lastWay.y - (panNow.y - st.began.y));
        }
    }
    CGPoint since = CGPointMake(now.x - st.began.x, now.y - st.began.y);
    CGFloat dx = 0, dy = 0;
    if (st.handed) {
        dx = since.x + st.handOff.x; dy = since.y + st.handOff.y;
    } else {
        st.caught = MSBDSmoothAdvance(st.caught, since.x, since.y, st.before.x, st.before.y, end);
        dx = since.x + st.before.x * st.caught; dy = since.y + st.before.y * st.caught;
        st.lastAt = now; st.lastWay = CGPointMake(dx, dy);
    }
    CGPoint c = stage.center, want = CGPointMake(c0.x + dx, MAX(c0.y + dy, DMAerialDragTop() + stage.frame.size.height / 2.0));   // (the top only: under the menu bar)
    if (!isfinite(want.x) || !isfinite(want.y)) return;
    if (began) DM_FEATURE_MARK("a5-drag-follows-finger");
    if (fabs(want.x - c.x) > 0.25 || fabs(want.y - c.y) > 0.25) {
        stage.center = want;
        DMAerialTrimFollow(stage, want.x - c.x, want.y - c.y);
    }
    if (s == UIGestureRecognizerStateEnded || s == UIGestureRecognizerStateCancelled) DMAerialDropNote(stage, s);
}
// Aerial 3.0 (its -handlePan: hooked; the 5.0 reference h5_pan the same): before Aerial's step, where a drag taken at its start (DMAerialPanBefore)
// went down and where the window was -- noted as the touch began (DMAerial30NoteDown); none noted: where the recogniser began, its location less its
// travel --; after it, the follow above.
static void DMAerialPanFollow(UIView *stage, UIPanGestureRecognizer *g, BOOL after) {
    if (!stage.superview || ![g isKindOfClass:[UIPanGestureRecognizer class]]) return;
    UIGestureRecognizerState s = g.state;
    if (!after) {
        if (s != UIGestureRecognizerStateBegan || ![objc_getAssociatedObject(g, kAerialHandStartKey) boolValue]) return;
        // (1.8.8.3 review: the touch-down noted is kept. UIKit counts a pan's travel from where it begins it, about 10 to 50 pt after the finger
        //  went down -- its location less its travel is that place, not the finger's: "drags from y 20 read as 30", DMAerialPanBefore --, so a
        //  window of Aerial 3.0 trailed the finger by that way, as our Stage Manager engine's did before 1.8.8.3)
        if ([(NSArray *)objc_getAssociatedObject(stage, &kA5DragDownKey) count] == 2) return;
        CGPoint p = [g locationInView:stage.superview], t = [g translationInView:stage.superview];
        objc_setAssociatedObject(stage, &kA5DragDownKey, @[[NSValue valueWithCGPoint:CGPointMake(p.x - t.x, p.y - t.y)], [NSValue valueWithCGPoint:stage.center]], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    if (s == UIGestureRecognizerStateBegan || s == UIGestureRecognizerStateChanged || s == UIGestureRecognizerStateEnded || s == UIGestureRecognizerStateCancelled)
        DMA5DragFollow(stage, g, s == UIGestureRecognizerStateBegan);
    if (s != UIGestureRecognizerStateBegan && s != UIGestureRecognizerStateChanged) {
        objc_setAssociatedObject(g, &kA5DragDownKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(g, &kA5DragSmoothKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}
// Aerial 3.0: where a finger goes down on a window -- every touch its title strip's double tap of ours is offered (TitleBarTap.h), the window's
// whole stage, as Aerial 5's guard notes it (DMA5DragGuard) --, and where the window was then: the start of a drag that touch begins
// (DMAerialPanFollow, DMA5DragFollow). Each touch-down replaces the last; a drag takes it at its start. (1.8.8.3 review; out of line: its own range
// in the release crash map, the windows' -- not the title strip's double tap it is called from)
__attribute__((noinline)) static void DMAerial30NoteDown(UIView *stage, UITouch *touch) {
    if (gAerialFlavor != 3 || !stage.superview || !touch) return;
    CGPoint p = [touch locationInView:stage.superview], c = stage.center;
    if (!isfinite(p.x) || !isfinite(p.y) || !isfinite(c.x) || !isfinite(c.y)) return;
    objc_setAssociatedObject(stage, &kA5DragDownKey, @[[NSValue valueWithCGPoint:p], [NSValue valueWithCGPoint:c]], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    DMA5NoteSmoothTouch(stage, touch);
}
@interface DMA5DragGuard : NSObject <UIGestureRecognizerDelegate>
+ (instancetype)shared;
@end
@implementation DMA5DragGuard
+ (instancetype)shared { static DMA5DragGuard *g; static dispatch_once_t once; dispatch_once(&once, ^{ g = [DMA5DragGuard new]; }); return g; }
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)guard shouldReceiveTouch:(UITouch *)touch {
    UIView *stage = guard.view;
    // Also the delegate of Aerial's own drag recogniser (it has none of its own): that one only ever gets touches in the title strip. Before, the
    // guard switched it off for a touch inside the app and back on at the next touch in the title strip -- but by then UIKit had already left the
    // switched-off recogniser out of that touch, so the first title-bar drag after touching the app did nothing (iPad 2: a drag after a resize).
    if (stage && guard != objc_getAssociatedObject(stage, kA5DragGuardKey)) {
        BOOL ok = DMTestFlag("/tmp/msb-a5-dragall") || DMA5DragAllowedAt(stage, [touch locationInView:stage]);
        if (ok && DMAutoHideTopEdgeTouch(touch) && !DMTopEdgeTitleBarTouch(touch)) ok = NO;   // (the top edge swipe for Notification Center / Control Center wins -- not on a window's title bar: the pulls leave those to the window, 1.7.4 item 17)
        if (ok && stage.superview) { objc_setAssociatedObject(stage, &kA5DragDownKey, @[[NSValue valueWithCGPoint:[touch locationInView:stage.superview]], [NSValue valueWithCGPoint:stage.center]], OBJC_ASSOCIATION_RETAIN_NONATOMIC); DMA5NoteSmoothTouch(stage, touch); }   // where the finger went down
        return ok;
    }
    // (every touch in the window also comes here, to the guard: one on Aerial 5.1's drag area over the title strip starts that area's own drag, which
    //  follows the finger the same way -- DMA5DragFollow from -areaDrag:)
    if (stage && stage.superview && DMA5DragAllowedAt(stage, [touch locationInView:stage])) {
        objc_setAssociatedObject(stage, &kA5DragDownKey, @[[NSValue valueWithCGPoint:[touch locationInView:stage.superview]], [NSValue valueWithCGPoint:stage.center]], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMA5NoteSmoothTouch(stage, touch);
    }
    UIPanGestureRecognizer *drag = stage ? DMA5AerialDrag(stage) : nil;
    if (!drag || DMTestFlag("/tmp/msb-a5-dragall")) return NO;   // debug: Aerial's own behaviour
    CGPoint p = [touch locationInView:stage];
    BOOL allow = DMA5DragAllowedAt(stage, p);
    UIView *frontStage = nil; for (UIView *s2 in DMAerialStages()) if (!s2.hidden) frontStage = s2;
    if (frontStage && frontStage != stage) {   // a touch into a window that is not in front: it comes forward (the app gets the touch too)
        SEL front = DMAerialSel(@"_bringStageToFrontIfNeeded");
        __weak UIView *weakStage = stage;
        dispatch_async(dispatch_get_main_queue(), ^{ UIView *st = weakStage; if (st && [st respondsToSelector:front]) ((void (*)(id, SEL))objc_msgSend)(st, front); });
        DMLog([NSString stringWithFormat:@"[a5drag] %@: touched while behind another window: brought to the front", DMStageBundle(stage)]);
    }
    // (the drag itself is gated by our delegate on Aerial's recogniser, below; an old switched-off state from before is undone)
    if ([objc_getAssociatedObject(stage, kA5DragOffByUsKey) boolValue]) { drag.enabled = YES; objc_setAssociatedObject(stage, kA5DragOffByUsKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    static int logged = 0;
    if (logged++ < 30) DMLog([NSString stringWithFormat:@"[a5drag] %@: touch at %@ -> window drag %@", DMStageBundle(stage), NSStringFromCGPoint(p), allow ? @"allowed (title strip)" : @"off (inside the window)"]);
    return NO;   // the guard itself never takes part in the touch
}
// (debug trace, only while /tmp/msb-a5-dragtrace exists: every event of Aerial's drag recogniser with the stage frame, to measure how closely a
// dragged window follows the finger)
- (void)dragTrace:(UIPanGestureRecognizer *)g {
    UIView *stage = g.view;
    UIGestureRecognizerState st = g.state;   // (its end too: Aerial's last move put right before the snap)
    if (DMAerialLockedDrag(stage, g)) return;   // (Aerial's Lock: no move by hand, nothing of one's end -- the snap, the records -- follows: 1.8.8.4)
    if (st == UIGestureRecognizerStateBegan || st == UIGestureRecognizerStateChanged || st == UIGestureRecognizerStateEnded || st == UIGestureRecognizerStateCancelled)   // (cut short too: Aerial's step clamps that one as well, 1.8.8.3)
        DMA5DragFollow(stage, g, st == UIGestureRecognizerStateBegan);
    if (st != UIGestureRecognizerStateBegan && st != UIGestureRecognizerStateChanged) { objc_setAssociatedObject(g, &kA5DragDownKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); objc_setAssociatedObject(g, &kA5DragSmoothKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    // Like a macOS window under the menu bar, a window's title bar is kept below our status bar (a drag could take it up over the status bar:
    // stage y 0, the window's title bar drawn over the menu titles). Aerial moves by deltas, so it simply goes on from the kept position.
    if ((g.state == UIGestureRecognizerStateChanged || g.state == UIGestureRecognizerStateEnded) && stage.frame.origin.y < DMTopLimit() && DMA5MacGeometry()) {
        CGRect f = stage.frame; f.origin.y = DMTopLimit(); stage.frame = f;
    }
    // (the Recent Windows Strip, 1.8.8.4: over its cards it steps aside at once, at its edge it opens a slot; let go there, the window goes in -- its
    //  snap, Behind the Dock and the title bar's record left alone: it comes back where it was before the drag)
    if (DMRStripWindowDrag(stage, g, st) || MSBDTileDrag(stage, g, st, MSBD_TILE_NOWHERE, CGRectNull)) return;   // (572: or let go at the screen's edge)
    // (1.7.3 item 3: let go, it lines up with what is near -- the desktop's edges, the windows around. 5.x: none of Aerial's classes is hooked, so
    //  its drag ends here, in our target after its own; 3.0's ends in DMAerialGestureAfter. A drag already snapped there finds nothing left to do.)
    if (g.state == UIGestureRecognizerStateEnded && stage.superview) DMSnapMoveEnded(stage);
    else if (g.state == UIGestureRecognizerStateCancelled) DMTitleRecordHandEnded(stage, g.state);   // (a move by hand cut short: review 1.8.3 L2)
    if (g.state == UIGestureRecognizerStateCancelled && stage.superview) DMBehindDockMoveEnded(stage);   // (... and left behind the Dock or not, as one let go: 1.8.7.5)
    // (1.8.8.3: where it ends is its place at once, as Zetsu's drag keeps it: ours, and Aerial's own remembered frame for this screen shape
    //  (DMKeepStagePlace). Aerial's step had just saved ITS place, inside the screen, which its fit pass puts back: a light or dark change, another
    //  window or the Mac Switcher opening. The 0.2 s watcher remembered it only after that.)
    if ((g.state == UIGestureRecognizerStateEnded || g.state == UIGestureRecognizerStateCancelled) && stage.superview) DMRememberStageFrame(stage);
    if (!DMTestFlag("/tmp/msb-a5-dragtrace")) return;
    DMLog([NSString stringWithFormat:@"[a5drag] trace state %ld location %@ translation %@ stage origin %@", (long)g.state, NSStringFromCGPoint([g locationInView:stage.superview]), NSStringFromCGPoint([g translationInView:stage.superview]), NSStringFromCGPoint(stage.frame.origin)]);
}
// Aerial 5.1 also lays an AerialDragAreaView over the stage's top strip (the stage's whole width, 33 pt) with a drag recogniser of its own that moves
// the stage: a title-bar drag that starts on it is that recogniser's (the stage's own fails), so it never came to -dragTrace: and was let go without
// the snap (M1 15.6.1, 1.7.3 final regression: drags from the left part of the title bar). Its end gets the same step: under the bar first, then the snap.
- (void)areaDrag:(UIPanGestureRecognizer *)g {
    UIView *stage = g.view.superview;
    if (!stage.superview || ![DMAerialStages() containsObject:stage]) return;
    if (DMAerialLockedDrag(stage, g)) return;   // (as -dragTrace:)
    if (g.state == UIGestureRecognizerStateBegan || g.state == UIGestureRecognizerStateChanged) { DMA5DragFollow(stage, g, g.state == UIGestureRecognizerStateBegan); DMRStripWindowDrag(stage, g, g.state); MSBDTileDrag(stage, g, g.state, MSBD_TILE_NOWHERE, CGRectNull); return; }   // (as -dragTrace:)
    if (g.state == UIGestureRecognizerStateEnded || g.state == UIGestureRecognizerStateCancelled) DMA5DragFollow(stage, g, NO);
    objc_setAssociatedObject(g, &kA5DragDownKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(g, &kA5DragSmoothKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (DMRStripWindowDrag(stage, g, g.state) || MSBDTileDrag(stage, g, g.state, MSBD_TILE_NOWHERE, CGRectNull)) return;   // (the Recent Windows Strip, 1.8.8.4: let go at its edge, the window goes in, as -dragTrace:)
    if (g.state == UIGestureRecognizerStateCancelled) DMTitleRecordHandEnded(stage, g.state);   // (a move by hand cut short: review 1.8.3 L2)
    if (g.state == UIGestureRecognizerStateCancelled) DMBehindDockMoveEnded(stage);   // (... and left behind the Dock or not, as one let go: 1.8.7.5)
    if (g.state == UIGestureRecognizerStateCancelled) DMRememberStageFrame(stage);   // (its place kept at once, as -dragTrace: keeps it: 1.8.8.3)
    if (g.state != UIGestureRecognizerStateEnded) return;
    if (stage.frame.origin.y < DMTopLimit() && DMA5MacGeometry()) { CGRect f = stage.frame; f.origin.y = DMTopLimit(); stage.frame = f; }
    DMSnapMoveEnded(stage);
    DMRememberStageFrame(stage);
}
@end
static void DMAerial5DragGuard(UIView *stage) {
    DMTitleTapAttach(stage, kDMTitleAerial);   // (its title strip's double tap: TitleBarTap.h; once)
    UIPanGestureRecognizer *drag = DMA5AerialDrag(stage);
    if (!drag) return;
    if (!objc_getAssociatedObject(drag, @selector(dragTrace:))) { [drag addTarget:[DMA5DragGuard shared] action:@selector(dragTrace:)]; objc_setAssociatedObject(drag, @selector(dragTrace:), @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    if (drag.delegate == nil) { drag.delegate = [DMA5DragGuard shared]; DMLog([NSString stringWithFormat:@"[a5drag] %@: Aerial's drag recogniser now only takes title-strip touches", DMStageBundle(stage)]); }
    if ([drag respondsToSelector:@selector(setAllowedScrollTypesMask:)] && drag.allowedScrollTypesMask != 0) drag.allowedScrollTypesMask = 0;
    static Class areaClass = Nil;   // (Aerial 5.1's drag area over the top strip: its own recogniser's drags follow the finger and end in our step too, -areaDrag:)
    if (!areaClass) areaClass = objc_getClass("AerialDragAreaView");
    if (areaClass) for (UIView *v in stage.subviews) if ([v isKindOfClass:areaClass])
        for (UIGestureRecognizer *a in v.gestureRecognizers) if ([a isKindOfClass:[UIPanGestureRecognizer class]] && !objc_getAssociatedObject(a, @selector(areaDrag:))) {
            [a addTarget:[DMA5DragGuard shared] action:@selector(areaDrag:)];
            objc_setAssociatedObject(a, @selector(areaDrag:), @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            DMLog([NSString stringWithFormat:@"[a5drag] %@: Aerial's drag area ends its drags in our step too (its recogniser %p)", DMStageBundle(stage), a]);
        }
    if (objc_getAssociatedObject(stage, kA5DragGuardKey)) return;
    UIGestureRecognizer *guard = [[UIGestureRecognizer alloc] initWithTarget:nil action:NULL];
    guard.cancelsTouchesInView = NO; guard.delaysTouchesBegan = NO; guard.delaysTouchesEnded = NO;
    guard.delegate = [DMA5DragGuard shared];
    objc_setAssociatedObject(stage, kA5DragGuardKey, guard, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [stage addGestureRecognizer:guard];
    DMLog([NSString stringWithFormat:@"[a5drag] %@: title-strip-only dragging set up (Aerial's drag recogniser %p)", DMStageBundle(stage), drag]);
}
static void DMAerial5HideLeftovers(UIView *stage) {
    UIView *inner = DMStageInnerView(stage);
    if (!inner) return;
    for (UIView *v in stage.subviews) {
        if (v == inner || v.hidden || ![NSStringFromClass([v class]) isEqualToString:@"UIView"] || v.subviews.count || !v.backgroundColor) continue;
        if (v.bounds.size.width <= 300.0 || v.bounds.size.height <= 100.0 || [v.accessibilityIdentifier hasPrefix:@"MSB"]) continue;   // (our own chrome and veils are not leftovers)
        CGFloat a = 0; [v.backgroundColor getWhite:NULL alpha:&a];
        if (a < 0.5) continue;   // Aerial's own near-transparent touch overlay (alpha 0.01) is not a leftover
        DMLog([NSString stringWithFormat:@"[aerial5] %@: an empty leftover content view (%@) hidden", DMStageBundle(stage), NSStringFromCGRect(v.frame)]);
        v.hidden = YES; v.userInteractionEnabled = NO;
    }
}
static BOOL DMAerial5GestureLive(UIView *stage) {   // a pan (move) or a resize handle's pan of this window is in progress
    NSMutableArray *views = [NSMutableArray arrayWithObject:stage];
    [views addObjectsFromArray:stage.subviews];
    for (UIView *v in views) for (UIGestureRecognizer *g in v.gestureRecognizers) {
        if (![g isKindOfClass:[UIPanGestureRecognizer class]]) continue;
        if (g.state == UIGestureRecognizerStateBegan || g.state == UIGestureRecognizerStateChanged) return YES;
    }
    return NO;
}
// The 0.2 s watcher's move or resize by hand (DMAerial5Watch: at its end the place is kept, the window leaves Fit to Window's tiles and the state
// is saved): a pan of this window under way, but not on a window in Aerial's own Lock. Its drag moves nothing, neither Aerial's step nor ours
// (DMAerialLockedDrag), and Aerial hides its resize handles while it is locked: no move by hand (1.8.8.4 review of B91: counted as one, a locked
// window in Fit's tiles dragged for a moment and let go, nothing moved, was taken out of its tile).
static BOOL DMAerial5HandGestureLive(UIView *stage) {
    return !DMAerialStageLocked(stage) && DMAerial5GestureLive(stage);
}
// Locking the screen: Aerial minimizes every window to its round chip (3.0: our -minimizeStage hook ignored that). 5.0: the windows that were not
// minimized when the lock began are brought back after the unlock with Aerial's own restore (its resolved -restoreFromMinimize).
static const void *kA5MinStateKey = &kA5MinStateKey, *kA5MinSinceKey = &kA5MinSinceKey;
static const void *kA5UnlockBackKey = &kA5UnlockBackKey;   // (when the lock hid this window, or Aerial right after the unlock: it comes back after the unlock)
static const void *kA5ChipHiddenKey = &kA5ChipHiddenKey, *kA5LockHiddenKey = &kA5LockHiddenKey, *kA5GoodFrameKey = &kA5GoodFrameKey;
static CFTimeInterval gA5UnlockedAt = 0;   // when the screen was last unlocked (DMAerial5WatchLock)
// ---- after a round-icon catch: each step once Aerial's own animation has run out (1.7.4 item 3e, A5WakeFollow.h) ----
// Aerial's animations on a window now: the ones on its layers that still run. An endless one is never Aerial's minimize or restore; one kept on
// its layer after its end (removedOnCompletion off) is over once its time is past. One that has ended but is still on its layer still counts:
// UIKit runs its completion -- where Aerial sets the chip's frame -- as it is taken off.
static int DMA5AnimationsRunning(UIView *stage, CFTimeInterval now, double *longestLeft) {
    int n = 0, seen = 0;
    if (longestLeft) *longestLeft = 0;
    NSMutableArray<CALayer *> *todo = [NSMutableArray arrayWithObject:stage.layer];
    while (todo.count && seen < 400) {   // (the window's own layers: a few dozen -- the app's are in its own process)
        CALayer *l = todo.lastObject; [todo removeLastObject]; seen++;
        NSArray<NSString *> *keys = l.animationKeys;
        if (keys.count) {
            CFTimeInterval local = [l convertTime:now fromLayer:nil];
            for (NSString *k in keys) {
                CAAnimation *a = [l animationForKey:k];
                if (!a || a.repeatCount >= 1e6f || a.repeatDuration >= 1e6) continue;
                double left = a.beginTime > 0 ? a.beginTime + a.duration - local : a.duration;
                if (!a.removedOnCompletion && left < 0) continue;
                n++;
                if (longestLeft && left > *longestLeft) *longestLeft = left;
            }
        }
        if (l.sublayers.count) [todo addObjectsFromArray:l.sublayers];
    }
    return n;
}
static NSString *DMA5AnimationsNote(UIView *stage) {   // (debug log: Aerial's animations on a window at its catch)
    double left = 0; int n = DMA5AnimationsRunning(stage, CACurrentMediaTime(), &left);
    return [NSString stringWithFormat:@"%d of Aerial's animations on it, %.0f ms left", n, left * 1000.0];
}
@interface DMA5Follow : NSObject { @public int phase, quiet; CFTimeInterval caughtAt, phaseAt; BOOL back, again, settle, fixed, opened; }
@end
@implementation DMA5Follow
@end
static const void *kA5FollowKey = &kA5FollowKey, *kA5BackAtKey = &kA5BackAtKey;   // (kA5BackAtKey: when the follow showed it back after the unlock)
static NSHashTable<UIView *> *gA5Followed;   // (the windows being followed)
static CADisplayLink *gA5FollowLink;         // (only while one is: every display frame, so the end of Aerial's animation is seen within 17 ms)
static BOOL DMA5ChipFlag(UIView *stage);
static void DMA5FollowStep(UIView *stage, CFTimeInterval now);
@interface DMA5FollowTicker : NSObject
- (void)tick:(CADisplayLink *)link;
@end
@implementation DMA5FollowTicker
- (void)tick:(CADisplayLink *)link {
    CFTimeInterval now = CACurrentMediaTime();
    for (UIView *st in gA5Followed.allObjects) DMA5FollowStep(st, now);
    if (!gA5Followed.allObjects.count) { [link invalidate]; if (gA5FollowLink == link) gA5FollowLink = nil; }
}
@end
static void DMA5FollowEnd(UIView *stage) {
    objc_setAssociatedObject(stage, kA5FollowKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [gA5Followed removeObject:stage];
}
// back: the window comes back by itself once Aerial is done (open before the lock); again: it is back a second time (Aerial minimized it once more
// right after it came back): the last time.
static void DMA5FollowStart(UIView *stage, BOOL back, BOOL again) {
    DMA5Follow *was = objc_getAssociatedObject(stage, kA5FollowKey), *f = [DMA5Follow new];
    f->phase = MSBDA5FollowShrinking; f->caughtAt = f->phaseAt = CACurrentMediaTime(); f->back = back || (was && was->back); f->again = again;
    f->fixed = DMTestFlag("/tmp/msb-a5-fixedwake");   // (debug: the old fixed times -- 0.6 / 1.4 / 1.6 s -- for a before / after on one build)
    objc_setAssociatedObject(stage, kA5FollowKey, f, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!gA5Followed) gA5Followed = [NSHashTable weakObjectsHashTable];
    [gA5Followed addObject:stage];
    if (gA5FollowLink) return;
    gA5FollowLink = [CADisplayLink displayLinkWithTarget:[DMA5FollowTicker new] selector:@selector(tick:)];
    gA5FollowLink.preferredFramesPerSecond = 60;
    [gA5FollowLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
}
static void DMA5FollowStep(UIView *st, CFTimeInterval now) {
    DMA5Follow *f = objc_getAssociatedObject(st, kA5FollowKey);
    if (!f || !st.superview || [objc_getAssociatedObject(st, kStageClosingKey) boolValue]) { DMA5FollowEnd(st); return; }   // (closed meanwhile)
    // (another desktop's window, its minimize undone behind the desktop's hide: Aerial's restore does not show it here -- the per-frame watch, which
    //  keeps a window we minimized hidden through it, only looks at this desktop's)
    if (!st.hidden && [objc_getAssociatedObject(st, kMSWAwayKey) boolValue]) st.hidden = YES;
    BOOL chip = DMA5ChipFlag(st);
    f->quiet = DMA5AnimationsRunning(st, now, NULL) ? 0 : f->quiet + 1;
    NSString *b = DMStageBundle(st); double ms = (now - f->caughtAt) * 1000.0;
    for (int pass = 0; pass < 2; pass++) {   // (a check that finds the frame right shows the window in the same frame)
        BOOL ranOut = !f->fixed && f->quiet >= MSBD_A5_QUIET_FRAMES;
        int next = MSBDA5FollowNext(f->phase, now - f->phaseAt, f->fixed ? 0 : f->quiet, chip, f->back, f->settle);
        if (next == MSBDA5Restore) {   // Aerial's own state back to "a window" (behind our hide)
            SEL restore = DMAerialSel(@"restoreFromMinimize");
            BOOL ask = chip && [st respondsToSelector:restore];
            if (ask) ((void (*)(id, SEL))objc_msgSend)(st, restore);
            DMLog([NSString stringWithFormat:@"[aerial5] %@: Aerial's minimize %@ %.0f ms after the catch -> %@", b, ranOut ? @"ran out" : @"at its limit", ms, ask ? @"its own restore asked" : @"not minimized any more"]);
            f->phase = MSBDA5FollowRestoring; f->phaseAt = now; f->quiet = 0;
            return;   // (Aerial's restore animates from now: seen from the next frame)
        }
        if (next == MSBDA5Check) {   // the window's real frame, put back if Aerial's restore left it elsewhere
            NSValue *good = objc_getAssociatedObject(st, kStageIntentKey) ?: objc_getAssociatedObject(st, kA5GoodFrameKey);
            CGRect fr = st.frame;
            f->settle = !ranOut || chip;   // (Aerial not seen to finish -- its restore at its limit, or the window still minimized: the old 0.2 s first)
            if (chip) DMLog([NSString stringWithFormat:@"[aerial5] %@: still minimized by Aerial %.0f ms after the catch: frame not checked", b, ms]);
            else if (good && (fr.size.width < 150.0 || fr.size.height < 150.0 || !CGRectEqualToRect(fr, good.CGRectValue))) {
                [UIView performWithoutAnimation:^{ st.transform = CGAffineTransformIdentity; st.frame = good.CGRectValue; [st layoutIfNeeded]; }];
                DMRefitStageScene(st);
                f->settle = YES;   // (the app is sent its size: 0.2 s to lay out before the window shows, as before)
                DMLog([NSString stringWithFormat:@"[aerial5] %@: window frame put back to %@ after Aerial's restore (was %@, %.0f ms after the catch)", b, NSStringFromCGRect(good.CGRectValue), NSStringFromCGRect(fr), ms]);
            } else DMLog([NSString stringWithFormat:@"[aerial5] %@: Aerial's restore %@ %.0f ms after the catch, it left it at %@", b, ranOut ? @"ran out" : @"at its limit", ms, NSStringFromCGRect(fr)]);
            f->phase = MSBDA5FollowChecked; f->phaseAt = now;
            continue;
        }
        if (next == MSBDA5Show) {
            DMA5FollowEnd(st);   // (first: the restore below must not find it still under way, DMA5ShowWaits)
            if ([objc_getAssociatedObject(st, kA5ChipHiddenKey) boolValue] && [objc_getAssociatedObject(st, kStageHiddenKey) boolValue]) {
                DMLog([NSString stringWithFormat:@"[aerial5] %@: %@, %.0f ms after the catch (Aerial's restore over)", b, f->opened ? @"back, as it was asked back meanwhile" : @"back after the unlock", ms]);
                objc_setAssociatedObject(st, kA5BackAtKey, f->again ? nil : @(now), OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (once: never a minimize-and-back loop)
                DMRestoreStageNow(st);   // (Aerial is done with it, or its restore at its limit: shown now, never asked to wait again)
            }
        } else if (next == MSBDA5End) DMA5FollowEnd(st);
        return;
    }
}
#if DEBUG
// Debug (/tmp/msb-a5-waketrace, 1.7.4 item 3e): every Aerial window's state on each display frame for 2.5 s after the screen comes on, the reported
// unlock and each round-icon catch -- Aerial's minimized flag, hidden, opacity, frame, scale, how many of Aerial's animations run on it and the
// longest one's time left, the follow's step --, a line whenever it changes; and at the lock, the same right after -lockUIFromSource: and 0.3 / 1 /
// 3 s later (when Aerial minimizes them).
@interface DMA5WakeTrace : NSObject
@property (nonatomic) CFTimeInterval start, until;
@property (nonatomic, strong) NSMutableDictionary<NSValue *, NSString *> *last;
@property (nonatomic, strong) CADisplayLink *link;
- (void)tick:(CADisplayLink *)l;
@end
static DMA5WakeTrace *gA5WakeTrace;
static NSString *DMA5WakeTraceState(UIView *st, CFTimeInterval now) {
    double left = 0; int n = DMA5AnimationsRunning(st, now, &left);
    DMA5Follow *f = objc_getAssociatedObject(st, kA5FollowKey);
    return [NSString stringWithFormat:@"minimized %d hidden %d alpha %.2f frame %@ scale %.3f, %d animation(s)%@, follow %@", DMA5ChipFlag(st), st.hidden, st.alpha,
            NSStringFromCGRect(st.frame), st.transform.a, n, n ? [NSString stringWithFormat:@" (longest %.0f ms left)", left * 1000.0] : @"", f ? [NSString stringWithFormat:@"step %d back %d", f->phase, f->back] : @"-"];
}
@implementation DMA5WakeTrace
- (void)tick:(CADisplayLink *)l {
    CFTimeInterval now = CACurrentMediaTime();
    if (now > self.until) { [l invalidate]; if (gA5WakeTrace == self) gA5WakeTrace = nil; DMLog(@"[a5wake] trace over"); return; }
    for (UIView *st in DMAerialStages()) {
        NSString *s = DMA5WakeTraceState(st, now);
        NSValue *k = [NSValue valueWithNonretainedObject:st];
        if ([self.last[k] isEqualToString:s]) continue;
        self.last[k] = s;
        DMLog([NSString stringWithFormat:@"[a5wake %5.0f ms] %@: %@", (now - self.start) * 1000.0, DMStageBundle(st), s]);
    }
}
@end
static BOOL DMA5WakeTraceOn(void) { return gAerialFlavor == 5 && DMActiveEngine() == DMEngineAerial && DMTestFlag("/tmp/msb-a5-waketrace"); }
static void DMA5WakeTraceStart(NSString *why) {
    if (!DMA5WakeTraceOn()) return;
    CFTimeInterval now = CACurrentMediaTime();
    if (gA5WakeTrace) { gA5WakeTrace.until = MAX(gA5WakeTrace.until, now + 2.5); DMLog([NSString stringWithFormat:@"[a5wake %5.0f ms] %@", (now - gA5WakeTrace.start) * 1000.0, why]); return; }
    DMA5WakeTrace *t = [DMA5WakeTrace new];
    t.start = now; t.until = now + 2.5; t.last = [NSMutableDictionary dictionary];
    t.link = [CADisplayLink displayLinkWithTarget:t selector:@selector(tick:)];   // (the link and the trace hold each other until it ends itself)
    [t.link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    gA5WakeTrace = t;
    DMLog([NSString stringWithFormat:@"[a5wake] trace from %@", why]);
}
static void DMA5WakeTraceLock(void) {
    if (!DMA5WakeTraceOn()) return;
    CFTimeInterval at = CACurrentMediaTime();
    for (NSNumber *d in @[@0, @0.3, @1.0, @3.0]) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(d.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        CFTimeInterval now = CACurrentMediaTime();
        for (UIView *st in DMAerialStages()) DMLog([NSString stringWithFormat:@"[a5wake lock %4.0f ms] %@: %@ (screen off %d)", (now - at) * 1000.0, DMStageBundle(st), DMA5WakeTraceState(st, now), gDMScreenOff]);
    });
}
#endif
// The windows Aerial 5.0 minimized to chips as the screen locked, brought back with Aerial's own restore. `since`: when the lock began (the reported
// lock, or the screen going off). At most once a second, so the reported unlock and the screen-off cue do not both run it.
static void DMAerial5RestoreAfterLock(CFTimeInterval since) {
    static CFTimeInterval lastAt = -10;
    CFTimeInterval now = CACurrentMediaTime();
    if (now - lastAt < 1.0) return;
    lastAt = now; gA5UnlockedAt = now;
#if DEBUG
    DMA5WakeTraceStart(@"the reported unlock");
#endif
    for (UIView *s in DMAerialStages()) if ([objc_getAssociatedObject(s, kA5LockHiddenKey) boolValue]) {   // caught while locking: never shown as a chip
        __weak UIView *weakS = s;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            UIView *st = weakS; if (!st) return;
            if (MSBDCoreIsScreenOff() || DMLockUp(DMSBManager("SBLockScreenManager"))) { lastAt = -10; return; }   // (locked again already: it keeps the lock's mark, the next unlock brings it back, 677)
            // (the lock's mark stays until here: Aerial minimizing it once more meanwhile is still the lock's, never a window kept minimized)
            objc_setAssociatedObject(st, kA5LockHiddenKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (brought back now)
            DMA5Follow *f = objc_getAssociatedObject(st, kA5FollowKey);
            if (f) { f->back = YES; DMLog([NSString stringWithFormat:@"[aerial5] %@: back after the unlock once Aerial's restore is over", DMStageBundle(st)]); return; }   // (still under way: shown by its follow, never mid-animation -- 1.7.4)
            DMLog([NSString stringWithFormat:@"[aerial5] %@: back after the unlock (it was never shown as a round icon)", DMStageBundle(st)]);
            DMRestoreStage(st);
        });
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (MSBDCoreIsScreenOff() || DMLockUp(DMSBManager("SBLockScreenManager"))) { lastAt = -10; return; }
        SEL restore = DMAerialSel(@"restoreFromMinimize");
        for (UIView *s in DMAerialStages()) {
            NSNumber *when = objc_getAssociatedObject(s, kA5MinSinceKey);
            if (![DMStageValue(s, @[@"_isMinimized"]) boolValue] || !when || when.doubleValue < since - 2.0 || s.hidden || ![s respondsToSelector:restore]) continue;
            DMLog([NSString stringWithFormat:@"[aerial5] %@ was minimized by the lock: restored", DMStageBundle(s)]);
            ((void (*)(id, SEL))objc_msgSend)(s, restore);
        }
    });
}
// The front one of the windows the lock hid that are on their way back (hidden by our minimize since the lock, or since Aerial minimized them again
// right after the unlock; not restored yet): the menu bar names its app while it comes back (DMActiveApp). Within 4 s of the unlock -- a window
// hidden while locking counts from the unlock however long the lock was; a restore that never comes ends it.
static UIView *DMA5ComingBackTop(void) {
    if (DMActiveEngine() != DMEngineAerial || DMLockUp(DMSBManager("SBLockScreenManager"))) return nil;
    CFTimeInterval now = CACurrentMediaTime();
    UIView *top = nil;
    for (UIView *s in DMAerialStages()) {   // (back to front: the last one found is the front one)
        NSNumber *at = objc_getAssociatedObject(s, kA5UnlockBackKey);
        if (!at || ![objc_getAssociatedObject(s, kStageHiddenKey) boolValue] || [objc_getAssociatedObject(s, kStageClosingKey) boolValue]) continue;
        if (gA5UnlockedAt < at.doubleValue || now - gA5UnlockedAt < 4.0) top = s;
    }
    return top;
}
static void DMA5CatchBehindHide(UIView *stage);   // (with the round-icon catch, below)
static void DMAerial5WatchLock(void) {
    static int wasLocked = -1; static CFTimeInterval lockedAt = 0;
    CFTimeInterval now = CACurrentMediaTime();
    for (UIView *s in DMAerialStagesAll()) {   // when each window last changed between minimized and not (Aerial minimizes them right as the lock starts)
        NSNumber *cur = @([DMStageValue(s, @[@"_isMinimized"]) boolValue]);
        if (![objc_getAssociatedObject(s, kA5MinStateKey) isEqual:cur]) {
            objc_setAssociatedObject(s, kA5MinStateKey, cur, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(s, kA5MinSinceKey, @(now), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            if (cur.boolValue) DMA5CatchBehindHide(s);   // (a window we keep hidden: no per-frame watch looks at it)
        }
    }
    id mgr = DMSBManager("SBLockScreenManager");
    int locked = DMLockUp(mgr) ? 1 : 0;
    // The user back after the screen was off although the UI lock never flipped (no passcode: the M1): the chip restore below runs on the reported
    // unlock, which never came, so Aerial 5.0's windows stayed round chips. The screen going off then coming back, not locked, the Cover Sheet gone,
    // is the same cue (the screen-off time stands for when the lock began). Only while no lock is reported (as DMWatchLock's back path): where the
    // lock is reported, its unlock below is the cue and takes the screen-off one with it (1.4 logic test, RC9 Low: the reported unlock left offSeen
    // set, so the restore ran a second time once the Cover Sheet went, when that was more than a second later -- and run first in the unlock's own
    // tick it took the screen-off time, which a screen woken while locked moves past the lock).
    static BOOL offSeen = NO; static CFTimeInterval ranAt = 0;
    if (gDMScreenOff || (ranAt > 0 && gDMScreenOffAt > ranAt)) offSeen = YES;   // (or it was off since the last look: at rest none runs in a short dark, 1.9.5.2)
    ranAt = now;
    if (!gDMScreenOff && offSeen && !locked && wasLocked != 1 && !DMCoverSheetShown()) { offSeen = NO; DMLog(@"[aerial5] the lock's chip restore: back after the screen was off (no lock reported)"); DMAerial5RestoreAfterLock(gDMScreenOffAt); }
    if (wasLocked == -1) { wasLocked = locked; return; }
    if (locked == wasLocked) return;
    wasLocked = locked;
    if (locked) { lockedAt = now; return; }
    offSeen = NO;
    DMLog(@"[aerial5] the lock's chip restore: the reported unlock");
    DMAerial5RestoreAfterLock(lockedAt);
}
// ---- Aerial 5.0: never show its round minimized icon ("chip") -------------------------------------------------------------------------------
// However a window gets minimized by Aerial (its "..." menu, a swipe on its bottom handle, the screen locking, anything internal), the moment its
// _isMinimized flag turns on -- checked on every display frame -- the window is hidden (so the chip is never drawn, or at most for a frame), put in
// OUR minimized state (the same one the yellow light uses: it comes back from its app icon / the Dock / the Window menu), and Aerial is told to
// restore it with its own resolved -restoreFromMinimize, so Aerial's own state is "a normal window" again (behind our hide). A window that was on
// screen as the lock came is brought back by itself after the unlock; one we hid before (minimized, or on another desktop) stays as it was.
static NSHashTable<UIView *> *gA5StageCache;
static ptrdiff_t gA5MinOffset = -1;
static BOOL DMA5ChipFlag(UIView *stage) {
    if (gA5MinOffset < 0) { Ivar iv = class_getInstanceVariable([stage class], "_isMinimized"); gA5MinOffset = iv ? ivar_getOffset(iv) : 0; }
    if (gA5MinOffset <= 0) return NO;
    return *(BOOL *)((uint8_t *)(__bridge void *)stage + gA5MinOffset);
}
static void DMAerial5CatchChip(UIView *stage) {
    if (DMTestFlag("/tmp/msb-a5-allowchip")) return;   // debug: leave Aerial's chip alone
    BOOL locked = DMLockUp(DMSBManager("SBLockScreenManager"));
    CFTimeInterval now = CACurrentMediaTime();
    // What the window is to us decides what the catch makes of it (A5LockCatch.h). Aerial minimizes every window as the screen locks, the ones we
    // keep hidden too: one minimized our way (the yellow light, Home Minimizes Windows, Minimize All) or on another desktop stays as it was, only
    // Aerial's own state put back behind our hide -- the lock's catch took them all for open windows and brought them back (1.7.9 G-4b). One that
    // was on screen: the lock's (back after the unlock); right after an unlock Aerial minimizes the windows once more (M1, Phase 2b: 16 ms after
    // our "back after the unlock" restore every window was minimized again and stayed hidden), so a window caught within 0.5 s of the unlock was
    // open before the lock and comes back once more -- and so does one caught again on its way back, or within a second of being shown back (it
    // is back sooner since 1.7.4: before 1.6 s).
    DMA5Follow *was = objc_getAssociatedObject(stage, kA5FollowKey);
    NSNumber *backAt = objc_getAssociatedObject(stage, kA5BackAtKey);
    BOOL hiddenOurs = [objc_getAssociatedObject(stage, kStageHiddenKey) boolValue], away = [objc_getAssociatedObject(stage, kMSWAwayKey) boolValue];
    int role = MSBDA5CatchRole(hiddenOurs, away, [objc_getAssociatedObject(stage, kA5LockHiddenKey) boolValue], was ? (was->back ? 2 : 1) : 0, locked,
                               gA5UnlockedAt > 0 ? now - gA5UnlockedAt : -1, backAt ? now - backAt.doubleValue : -1);
    if (!stage.hidden) stage.hidden = YES;   // first: never let the chip be seen
    if (!away) objc_setAssociatedObject(stage, kStageHiddenKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // our minimized state (another desktop's window stays that desktop's)
    objc_setAssociatedObject(stage, kA5ChipHiddenKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (role & MSBDA5CatchLock) objc_setAssociatedObject(stage, kA5LockHiddenKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(stage, kA5BackAtKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(stage, kA5UnlockBackKey, (role & (MSBDA5CatchLock | MSBDA5CatchBack)) ? @(now) : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (DMA5ComingBackTop)
    BOOL justUnlocked = !locked && gA5UnlockedAt > 0 && now - gA5UnlockedAt < MSBD_A5_JUST_UNLOCKED;
    NSString *when = locked ? @" (screen locking)" : justUnlocked ? @" (just after the unlock)" : !(role & MSBDA5CatchBack) ? @""
                   : (was && !was->back && !hiddenOurs) ? @" (shown while Aerial's minimize was being undone)" : @" (again, on its way back)";
    if (role & MSBDA5CatchKeep)
        DMLog([NSString stringWithFormat:@"[aerial5] %@: Aerial minimized it to its round icon%@ while it was %@ -> it stays %@, Aerial's own minimize undone behind our hide (%@)", DMStageBundle(stage),
               when, away ? @"on another desktop" : @"minimized", away ? @"there" : @"minimized", DMA5AnimationsNote(stage)]);
    else DMLog([NSString stringWithFormat:@"[aerial5] %@: Aerial minimized it to its round icon%@ -> hidden and turned into our minimize (%@)", DMStageBundle(stage), when, DMA5AnimationsNote(stage)]);
    // Aerial's own state goes back to "a window" once its shrink animation has run out (restoring earlier left the window at the chip's size: the
    // end of Aerial's animation set the chip frame after the restore -- seen live), then the window's real frame is checked and put back, and a
    // window open before the lock is shown again: each step as soon as Aerial's animation of the step before has run out, the fixed waits of
    // before 1.7.4 (0.6 s, 0.8 s more, 0.2 s more) kept as each step's upper limit (DMA5FollowStep, A5WakeFollow.h).
    DMA5FollowStart(stage, (role & MSBDA5CatchBack) != 0, (role & MSBDA5CatchAgain) != 0);
#if DEBUG
    DMA5WakeTraceStart([NSString stringWithFormat:@"the catch of %@", DMStageBundle(stage)]);
#endif
    DMApplyWindowLevel();
}
// A window we keep hidden -- minimized our way, or on another desktop -- that Aerial minimizes (the lock minimizes every window, these too): the
// per-frame watch never sees it (it rests while no window is on screen, and leaves a window it caught once alone after), so Aerial's round-icon
// state stayed on it, its frame the icon's ({{1122, 46}, {56, 56}} on the M1), until it was shown again -- and then it was taken for a new
// minimize of an open window and hidden at once: the first reopen of each app after a lock showed nothing (1.7.9 G-4b). Caught by the lock
// watch's tick instead, as its _isMinimized turns on (DMAerial5WatchLock); it stays as it was.
static void DMA5CatchBehindHide(UIView *stage) {
    if (objc_getAssociatedObject(stage, kA5FollowKey) || [objc_getAssociatedObject(stage, kStageClosingKey) boolValue]) return;   // (being undone already, or closing)
    if (![objc_getAssociatedObject(stage, kStageHiddenKey) boolValue] && ![objc_getAssociatedObject(stage, kMSWAwayKey) boolValue]) return;   // (on screen: the per-frame watch's)
    if (DMA5ChipFlag(stage)) DMAerial5CatchChip(stage);
}
// A window brought back (its app opened, the Dock, the Window menu, the Mac Switcher, the unlock) while Aerial 5 still has it minimized behind our
// hide -- its minimize being undone, or never seen: shown now it is drawn as Aerial's round icon at the icon's frame and caught at once as a new
// minimize of an open window, kept hidden (G-4b's first reopen). Its follow shows it instead, as soon as Aerial's own restore is over and its frame
// is checked (DMA5FollowStep).
static BOOL DMA5ShowWaits(UIView *stage) {
    if (gAerialFlavor != 5 || DMActiveEngine() != DMEngineAerial || DMTestFlag("/tmp/msb-a5-allowchip")) return NO;
    DMA5Follow *f = objc_getAssociatedObject(stage, kA5FollowKey);
    if (!f) {
        if (!DMA5ChipFlag(stage)) return NO;
        DMLog([NSString stringWithFormat:@"[aerial5] %@: asked back while Aerial still has it minimized (at %@): Aerial's restore first, shown once it is over", DMStageBundle(stage), NSStringFromCGRect(stage.frame)]);
        objc_setAssociatedObject(stage, kA5ChipHiddenKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMA5FollowStart(stage, YES, NO);
        f = objc_getAssociatedObject(stage, kA5FollowKey);
        if (f) f->opened = YES;
    } else if (!f->back) {
        DMLog([NSString stringWithFormat:@"[aerial5] %@: asked back while Aerial's minimize is being undone: shown once its restore is over", DMStageBundle(stage)]);
        f->opened = YES;
    }
    if (f) f->back = YES;
    return YES;
}
// The app's corners in the Aerial 3.0 shape (see 3b in DMAerial5Theme): square on top, the window's 12 pt at the bottom.
// The app's picture in Aerial's app holder -- its scene host view (_UISceneLayerHostContainerView), which Aerial lays out at the holder's bounds --
// is clipped to those corners by its own layer (cornerRadius 12, continuous, the two bottom corners, masksToBounds), and it draws the holder's
// fill (the base colour of theme step 4) in place of the holder, so nothing square is left in the holder's corners (1.8.8.4, plans/efficiency.md).
// Until 1.8.8.3 a mask layer on the holder did the rounding for every window, and a mask makes the render server draw the live app offscreen and
// composite it through the mask on every frame the app changes, and keep that buffer. Measured on iPadOS 15.6.1 (Aerial 5.1, a running
// stopwatch in the window, interleaved rounds): backboardd 140.6 MB with the mask, 121.3 with the clip for a 931 x 643 pt window (no rounding at
// all: 107.0); 151.0 against 104.6 at Fill (no rounding: 104.4), the GPU 15.5 against 12.2 % busy; three still windows at Fill 135.6 against
// 100.5. A clip is the view's own bounds: it follows every size and animation of the view by itself and can never be committed at another size.
// The holder's own radius cannot be used: Aerial sets it (30 pt) on every layout pass.
// The clip is the mask's shape only when it is one picture at exactly the holder's bounds: the corners then match pixel for pixel (1 to 2 levels
// apart, the mask's offscreen rounding). Every other holder keeps 1.8.8.3's mask, as before: one with no picture yet (a new window's first
// moments, filled with the base colour), and one with more than one picture or a picture laid out otherwise -- a window brought back by a
// respring shows its app through two scene host views of the same scene (two copies, the corners' edge drawn twice: up to 58 levels off at the
// curve against a light background), one of them 0.49 pt shorter than the holder at Fill. A change between the two is made in one transaction.
// Debug /tmp/msb-a5-cornermask: the mask on every holder, 1.8.8.3's way, for before/after rows.
// The mask: kept at the holder's size on every display frame and before every commit; when the holder is resized inside an animation (a layout, a
// tile move, Aerial's own resize) the holder's running size animation is copied onto the mask, so both move together.
static const void *kA5MaskKey = &kA5MaskKey;
static const void *kA5ClipKey = &kA5ClipKey;   // (on the holder: its fill handed to its scene host views; on a scene host view: our clip is on it)
static void DMA5SyncHostMaskFor(UIView *stage, UIView *holder);
static int gA5FrameMutations = 0;   // (counts every change the frame watcher makes: its idle pause, DMA5FrameWatcher)
static void DMA5SyncHostMask(UIView *stage) { DMA5SyncHostMaskFor(stage, nil); }
static BOOL DMA5CornersByMask(void) {   // (debug: /tmp/msb-a5-cornermask, the mask on every holder as in 1.8.8.3)
#if DEBUG
    return DMTestFlag("/tmp/msb-a5-cornermask");
#else
    return NO;
#endif
}
static const CACornerMask kA5BottomCorners = kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
static void DMA5RoundBottom(CALayer *l) { l.cornerRadius = kMilkyWayCorner; l.cornerCurve = kCACornerCurveContinuous; l.maskedCorners = kA5BottomCorners; }
static BOOL DMA5IsSceneHost(UIView *v) {   // (as DMStageInnerView knows it; the class found once, as these checks run before every commit)
    static Class known = Nil;
    Class c = object_getClass(v);
    if (c == known) return YES;
    if (![NSStringFromClass(c) containsString:@"SceneLayerHost"]) return NO;
    known = c;
    return YES;
}
static UIColor *DMA5HolderFill(void) { return DMSystemInterfaceStyle() == UIUserInterfaceStyleDark ? [UIColor blackColor] : [UIColor whiteColor]; }   // (theme step 4's base colour)
static BOOL DMA5HostClipped(UIView *v, UIColor *fill) {   // (a scene host view's clip and fill as DMA5ClipHosts sets them)
    CALayer *l = v.layer;
    return l.masksToBounds && l.maskedCorners == kA5BottomCorners && fabs(l.cornerRadius - kMilkyWayCorner) < 0.01 && [l.cornerCurve isEqualToString:kCACornerCurveContinuous]
        && [v.backgroundColor isEqual:fill];
}
static BOOL DMA5IsHeldPicture(UIView *v) { return [v.accessibilityIdentifier isEqualToString:@"MSBResizePicture"]; }   // (a corner resize's held picture: DMA5PictureEnd)
static UIView *DMA5ClipHostOf(UIView *in) {   // the holder's one app picture, laid out exactly at its bounds (nil: the mask's holder)
    if (DMA5CornersByMask()) return nil;
    UIView *host = nil;
    for (UIView *v in in.subviews) if (DMA5IsSceneHost(v)) { if (host) return nil; host = v; }
    if (!host || !CATransform3DIsIdentity(host.layer.transform)) return nil;
    CGRect f = host.frame, b = in.bounds;
    if (fabs(f.origin.x - b.origin.x) > 0.01 || fabs(f.origin.y - b.origin.y) > 0.01 || fabs(f.size.width - b.size.width) > 0.01 || fabs(f.size.height - b.size.height) > 0.01) return nil;
    return host;
}
static BOOL DMA5BottomRounded(CALayer *l) { return l.maskedCorners == kA5BottomCorners && fabs(l.cornerRadius - kMilkyWayCorner) < 0.01 && [l.cornerCurve isEqualToString:kCACornerCurveContinuous]; }
static BOOL DMA5ClipsStale(UIView *in, UIView *host) {   // (our mask or the holder's own fill still on it, the picture not clipped and filled, a held picture square)
    if (in.layer.mask || in.layer.backgroundColor || !objc_getAssociatedObject(in, kA5ClipKey) || !DMA5HostClipped(host, DMA5HolderFill())) return YES;
    NSArray<UIView *> *subs = in.subviews;
    if (subs.count > 1) for (UIView *v in subs) if (DMA5IsHeldPicture(v) && !DMA5BottomRounded(v.layer)) return YES;
    return NO;
}
static void DMA5ClipHosts(UIView *stage, UIView *in, UIView *host) {
    if (!DMA5ClipsStale(in, host)) return;
    CALayer *m = objc_getAssociatedObject(in, kA5MaskKey);
    BOOL masked = in.layer.mask != nil, filled = in.layer.backgroundColor != NULL;   // (another mask goes too, as ours always took its place)
    if (masked && in.layer.mask != m) { static int toldOther = 0; if (toldOther++ < 5) DMLog([NSString stringWithFormat:@"[aerial5] %@: the app holder had another mask (%@): taken off", DMStageBundle(stage), in.layer.mask]); }
    UIColor *fill = DMA5HolderFill();
    [CATransaction begin]; [CATransaction setDisableActions:YES];
    if (!DMA5HostClipped(host, fill)) {
        DMA5RoundBottom(host.layer); host.layer.masksToBounds = YES; host.backgroundColor = fill;
        objc_setAssociatedObject(host, kA5ClipKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    for (UIView *v in in.subviews) if (DMA5IsHeldPicture(v) && !DMA5BottomRounded(v.layer)) DMA5RoundBottom(v.layer);
    if (masked) in.layer.mask = nil;
    if (filled) in.backgroundColor = nil;
    [CATransaction commit];
    objc_setAssociatedObject(in, kA5ClipKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    gA5FrameMutations++;
    static int told = 0;
    if ((masked || filled) && told++ < 40) DMLog([NSString stringWithFormat:@"[aerial5] %@: the app's corners clipped by its picture, the holder's fill on it%@", DMStageBundle(stage), masked ? @", our mask off" : @""]);
}
static void DMA5UnclipHosts(UIView *in) {   // (back to the mask: no single picture at the holder's bounds any more, or the debug A/B)
    if (!objc_getAssociatedObject(in, kA5ClipKey)) return;
    [CATransaction begin]; [CATransaction setDisableActions:YES];
    for (UIView *v in in.subviews) {
        if (DMA5IsHeldPicture(v)) { v.layer.cornerRadius = 0; continue; }   // (the holder's mask rounds it)
        if (!objc_getAssociatedObject(v, kA5ClipKey)) continue;
        CALayer *l = v.layer;
        l.cornerRadius = 0; l.cornerCurve = kCACornerCurveCircular; l.maskedCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner | kA5BottomCorners; l.masksToBounds = NO;   // (UIKit's own values)
        v.backgroundColor = nil;
        objc_setAssociatedObject(v, kA5ClipKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (!in.backgroundColor) in.backgroundColor = DMA5HolderFill();
    [CATransaction commit];
    objc_setAssociatedObject(in, kA5ClipKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    gA5FrameMutations++;
    static int told = 0;
    if (told++ < 40) DMLog([NSString stringWithFormat:@"[aerial5] the app's corners back to our mask on the holder (%lu views in it)", (unsigned long)in.subviews.count]);
}
static BOOL DMA5HolderClipped(UIView *in) { return objc_getAssociatedObject(in, kA5ClipKey) != nil; }
#if DEBUG
static void DMA5CornersInfo(void) {
    UIColor *fill = DMA5HolderFill();
    for (UIView *st in gA5StageCache.allObjects) {
        UIView *in = DMStageInnerView(st);
        CALayer *m = in ? objc_getAssociatedObject(in, kA5MaskKey) : nil;
        NSMutableString *t = [NSMutableString stringWithFormat:@"[a5corners] %@ (shown %d, minimized %d): holder %@, fill %@, %@", DMStageBundle(st), !st.hidden && st.window != nil, DMStageMinimized(st),
            in ? NSStringFromCGRect(in.bounds) : @"none", in.layer.backgroundColor ? @"on the holder" : @"none on the holder", m && in.layer.mask == m ? [NSString stringWithFormat:@"our mask %@", NSStringFromCGSize(m.bounds.size)] : @"no mask"];
        for (UIView *v in in.subviews) if (DMA5IsSceneHost(v)) {
            [t appendFormat:@" | picture %@ %@ (r %.1f %@ corners %lu clips %d)", NSStringFromCGRect(v.frame), DMA5HostClipped(v, fill) ? @"clipped and filled" : @"NOT clipped", v.layer.cornerRadius, v.layer.cornerCurve, (unsigned long)v.layer.maskedCorners, v.layer.masksToBounds];
            id sc = nil; @try { sc = [v valueForKey:@"scene"]; } @catch (id e) {}
            NSString *sid = nil; @try { sid = [sc valueForKey:@"identifier"]; } @catch (id e) {}
            NSMutableString *ctx = [NSMutableString string];
            NSMutableArray<CALayer *> *q = [NSMutableArray arrayWithObject:v.layer];
            for (int k = 0; q.count && k < 60; k++) { CALayer *l = q.firstObject; [q removeObjectAtIndex:0];
                if ([l respondsToSelector:NSSelectorFromString(@"contextId")]) [ctx appendFormat:@" %u", ((unsigned int (*)(id, SEL))objc_msgSend)(l, NSSelectorFromString(@"contextId"))];
                if (l.sublayers.count < 12) [q addObjectsFromArray:l.sublayers]; }
            [t appendFormat:@" scene %p %@ hidden %d alpha %.2f contexts%@", sc, sid ?: @"-", v.hidden, v.alpha, ctx.length ? ctx : @" none"];
        }
        DMLog(t);
    }
    DMLog([NSString stringWithFormat:@"[a5corners] %lu window(s), the A/B mask switch %@", (unsigned long)gA5StageCache.count, DMA5CornersByMask() ? @"ON (/tmp/msb-a5-cornermask)" : @"off"]);
}
#endif
#if DEBUG
// The [a5mask] trace (debug, /tmp/msb-a5-masktrace; 1.8.7.9): every size our mask is given, by whom, and whether the frame watcher runs.
static const char *gA5MaskBy = NULL;   // (who sets the mask now; NULL: the frame watcher's tick, or a new or young window)
static void DMA5MaskTrace(UIView *stage, CGSize was, CGSize now);   // (defined after the frame watcher)
#endif
static void DMA5SyncHostMaskBy(UIView *stage, const char *by) {   // (DMA5SyncHostMask, named for the trace)
#if DEBUG
    const char *was = gA5MaskBy; gA5MaskBy = by;
#endif
    DMA5SyncHostMask(stage);
#if DEBUG
    gA5MaskBy = was;
#endif
}
static void DMA5SyncHostMaskFor(UIView *stage, UIView *holder) {
    BOOL on = DMA5MacGeometry() && !DMStageMinimized(stage) && ![objc_getAssociatedObject(stage, kA5ChipHiddenKey) boolValue];
    CATransform3D want = on ? CATransform3DMakeTranslation(0, DMA5StageShift(), 0) : CATransform3DIdentity;
    if (!CATransform3DEqualToTransform(stage.layer.sublayerTransform, want)) {
        [CATransaction begin]; [CATransaction setDisableActions:YES];
        stage.layer.sublayerTransform = want;
        [CATransaction commit];
        gA5FrameMutations++;
    }
    if (!on) return;
    UIView *in = holder ?: DMStageInnerView(stage);
    if (!in) return;
    UIView *host = DMA5ClipHostOf(in);
    if (host) { DMA5ClipHosts(stage, in, host); return; }   // (the app's picture is in, at the holder's bounds: it rounds itself)
    DMA5UnclipHosts(in);
    CALayer *m = objc_getAssociatedObject(in, kA5MaskKey);
    if (!m) {
        m = [CALayer layer];
        m.anchorPoint = CGPointZero; m.position = CGPointZero;
        m.backgroundColor = [UIColor blackColor].CGColor;
        m.cornerRadius = kMilkyWayCorner; m.cornerCurve = kCACornerCurveContinuous;
        m.maskedCorners = kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
        objc_setAssociatedObject(in, kA5MaskKey, m, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    CGSize b = in.layer.bounds.size;
    if (in.layer.mask != m) {
        static int told = 0;
        if (in.layer.mask && told++ < 5) DMLog([NSString stringWithFormat:@"[aerial5] %@: the app holder had another mask (%@): ours put back", DMStageBundle(stage), in.layer.mask]);
#if DEBUG
        DMA5MaskTrace(stage, m.bounds.size, b);
#endif
        [CATransaction begin]; [CATransaction setDisableActions:YES];
        m.bounds = CGRectMake(0, 0, b.width, b.height);
        in.layer.mask = m;
        [CATransaction commit];
        gA5FrameMutations++;
    }
    if (fabs(m.bounds.size.width - b.width) > 0.01 || fabs(m.bounds.size.height - b.height) > 0.01) {
#if DEBUG
        DMA5MaskTrace(stage, m.bounds.size, b);
#endif
        [CATransaction begin]; [CATransaction setDisableActions:YES];
        m.bounds = CGRectMake(0, 0, b.width, b.height);
        [CATransaction commit];
        gA5FrameMutations++;
        for (NSString *k in in.layer.animationKeys) {
            CAAnimation *a = [in.layer animationForKey:k];
            NSString *path = [a isKindOfClass:[CAPropertyAnimation class]] ? ((CAPropertyAnimation *)a).keyPath : nil;
            if ([path isEqualToString:@"bounds"] || [path hasPrefix:@"bounds.size"]) [m addAnimation:[a copy] forKey:k];
        }
    }
}
// Is any Aerial 5.0 window on screen? With every window minimized (hidden) there is nothing for the per-frame watcher to do, and a display link
// that keeps asking for frames kept the idle Home Screen waking SpringBoard (and the render server) 60 times a second (2026-09-25).
static BOOL DMA5AnyStageShowing(void) {
    for (UIView *st in gA5StageCache.allObjects) if (!st.hidden && st.window && st.alpha > 0.01) return YES;
    return NO;
}
@interface DMA5FrameWatcher : NSObject
- (void)tick:(CADisplayLink *)link;
- (void)frameBody:(CADisplayLink *)link keep:(BOOL)keepOverlay;
@end
// Idle pause (layering audit F2): with a window open the watcher ran every frame (60 Hz) even while nothing moved. Everything it corrects is
// changed by Aerial inside SpringBoard's run loop, and the pre-commit catcher (DMA5CatchNewStages -> DMA5WakeFrameWatcher) runs one pass before
// every commit, so while idle the per-frame link can rest: after 1 s in which the pass changed nothing and no window moved, resized, showed/hid or
// animated, the link pauses (gA5IdlePaused) and each pre-commit pass checks for activity, restarting the link on the first sign. /tmp/msb-a5-framekeep:
// the old per-frame behaviour (a fallback without a new build).
static BOOL gA5IdlePaused = NO;
static CFTimeInterval gA5LastActive = 0;
static NSString *DMA5ActivitySignature(void) {   // where the windows are and whether anything on them animates
    NSMutableString *sig = [NSMutableString string];
    for (UIView *st in gA5StageCache.allObjects) {
        UIView *in = DMStageInnerView(st);
        CGRect f = st.frame, ib = in.bounds;
        [sig appendFormat:@"%p %.1f %.1f %.1f %.1f %d %.2f %lu %.1f %.1f %lu;", st, f.origin.x, f.origin.y, f.size.width, f.size.height, st.hidden, st.alpha,
            (unsigned long)st.layer.animationKeys.count, ib.size.width, ib.size.height, (unsigned long)in.layer.animationKeys.count];
    }
    return sig;
}
static BOOL DMA5NoteActivity(void) {   // YES when something changed since the last look (the pass's own changes, or the windows)
    static int mutationsSeen = -1; static NSString *lastSig = nil;
    NSString *sig = DMA5ActivitySignature();
    BOOL active = gA5FrameMutations != mutationsSeen || ![sig isEqualToString:lastSig];
    mutationsSeen = gA5FrameMutations; lastSig = sig;
    return active;
}
@implementation DMA5FrameWatcher
- (void)tick:(CADisplayLink *)link {
    static BOOL keepOverlay = NO, keepFrames = NO; static CFTimeInterval checkedAt = -10;   // (debug flags: read once a second, not every frame)
    if (link.timestamp - checkedAt > 1.0) { checkedAt = link.timestamp; keepOverlay = DMTestFlag("/tmp/msb-a5-keepoverlay"); keepFrames = DMTestFlag("/tmp/msb-a5-framekeep"); }
    if (!gA5StageCache.count || gDMScreenOff || !DMA5AnyStageShowing()) { link.paused = YES; gA5IdlePaused = NO; return; }   // (nothing to watch: stopped until a window is on screen again, DMAerial5StartFrameWatcher / DMA5WakeFrameWatcher)
    DM_PERF("a5frame", [self frameBody:link keep:keepOverlay]);
    CFTimeInterval now = CACurrentMediaTime();
    if (DMA5NoteActivity() || keepFrames) gA5LastActive = now;
    else if (now - gA5LastActive > 1.0) {
        link.paused = YES; gA5IdlePaused = YES;
        static int told = 0; if (told++ < 20) DMLog(@"[aerial5] frame watch idle for 1 s: paused (a pass still runs before every commit)");
    }
}
- (void)frameBody:(CADisplayLink *)link keep:(BOOL)keepOverlay {
    static Ivar overlayIvar = NULL; static BOOL looked = NO;
    for (UIView *stage in gA5StageCache.allObjects) {
        DMA5SyncHostMask(stage);
        // Aerial 5.0 lays a near-transparent "interaction overlay" over the app of every window that is not in front, so the first touch only
        // brings the window forward: a background window could not be scrolled. Aerial 3.0 had the same overlay and our 3.0 styling hid it (as an
        // empty leftover view); here it is hidden on every display frame (Aerial shows it again whenever the front window changes), and a touch
        // into a background window brings it forward through our drag guard instead (DMA5DragGuard), while the app gets the touch as well.
        if (!keepOverlay) {
            if (!looked) { looked = YES; overlayIvar = class_getInstanceVariable([stage class], "_interactionOverlay"); }
            UIView *ov = overlayIvar ? object_getIvar(stage, overlayIvar) : nil;
            if ([ov isKindOfClass:[UIView class]] && (!ov.hidden || ov.userInteractionEnabled)) {
                ov.hidden = YES; ov.userInteractionEnabled = NO; gA5FrameMutations++;
                static int n = 0; if (n++ < 10) DMLog([NSString stringWithFormat:@"[a5drag] %@: Aerial's touch shield over a background window removed", DMStageBundle(stage)]);
            }
        }
        if ([objc_getAssociatedObject(stage, kA5ChipHiddenKey) boolValue]) {
            if (![objc_getAssociatedObject(stage, kStageHiddenKey) boolValue]) { objc_setAssociatedObject(stage, kA5ChipHiddenKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); continue; }   // brought back by us
            if (!stage.hidden) { stage.hidden = YES; gA5FrameMutations++; }   // Aerial's restore must not show it again: it stays minimized our way
            continue;
        }
        if (DMA5ChipFlag(stage)) { DMAerial5CatchChip(stage); gA5FrameMutations++; }
    }
}
@end
static CADisplayLink *gA5FrameLink = nil;
static DMA5FrameWatcher *gA5FrameWatcher = nil;
#if DEBUG
static void DMA5MaskTrace(UIView *stage, CGSize was, CGSize now) {
    if (!DMTestFlag("/tmp/msb-a5-masktrace")) return;
    DMLog([NSString stringWithFormat:@"[a5mask] %@: mask %@ -> %@, the holder's (stage %@; by %s; watcher %@)", DMStageBundle(stage), NSStringFromCGSize(was), NSStringFromCGSize(now),
           NSStringFromCGRect(stage.frame), gA5MaskBy ?: "the frame watcher's tick or a new window", !gA5FrameLink ? @"none" : gA5FrameLink.paused ? @"paused" : @"running"]);
}
#endif
static void DMAerial5StartFrameWatcher(void) {
    if (gStockBar) return;   // (stock status bar: no per-frame watch)
    CADisplayLink *link = gA5FrameLink;
    if (link) { if (link.paused && !gA5IdlePaused && gA5StageCache.count && !gDMScreenOff && DMA5AnyStageShowing()) { link.paused = NO; gA5LastActive = CACurrentMediaTime(); } return; }   // (idle-paused: the pre-commit pass wakes it)
    gA5FrameWatcher = [DMA5FrameWatcher new];
    link = [CADisplayLink displayLinkWithTarget:gA5FrameWatcher selector:@selector(tick:)];
    // (perf: capped at 60 frames a second. Uncapped it ran at 120 on the M1's ProMotion screen -- 1,200 passes per 10 s -- and a display link
    // that asks for every frame keeps the screen refreshing at 120 Hz while any window is open. 60 is what the 60 Hz iPads have always had.)
    link.preferredFramesPerSecond = 60;
    gA5FrameLink = link;
    [link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    DMLog(@"[aerial5] per-frame watch for Aerial's round icon started");
}
// ---- Aerial 5.0's own settings, swallowed while it is our engine ----
// Requirement: "when Aerial 5.0 is our engine all its own customizations should be swallowed/ignored by our tweak". Everything a user can change in
// Aerial's Settings page (and through its icon menu) is held at the value our integration is built and tested for -- Aerial's own default,
// except three we need: its menu's Minimize off and its bottom handle in Resize Mode (both lead to Aerial's round chip otherwise), and "Use New
// Rotation Method" on for iOS 16 / off for iOS 15 (the other value draws the windows sideways; measured live with raw screen captures). Its four
// icon-menu rows are hidden: "Enable/Disable flex resize" and "Enable/Disable keyboard avoidance", since the per-app state they change is
// neutralised anyway, and "Open in Aerial" and "Remove Stage State", which do nothing while we wrap Aerial (1.8.1 item 4; the values and the
// user's copy: AerialHeld.h). Per-app state really lives in two files of Aerial's own, read only when SpringBoard starts (found live on the M1): the
// bundle-id arrays FlexResizeBlacklist.plist and KeyboardAvoidanceWhitelist.plist; the keys flexResizeDisabled_<id> / keyboardAvoidanceEnabled_<id>
// in its preferences only mirror its Settings switches (Aerial itself ignores them). Both are emptied.
// The user's own values are not thrown away: before the first change they are copied to kA5BackupDir (a full copy of Aerial's preferences as
// the user wants them, plus their two lists). A setting changed later in Aerial's own Settings page is recorded there as their new value before
// ours is put back. Everything is given back when Aerial 5.0 stops being our engine (another engine, windowing off, Mac Status Bar switched off)
// and, through the package's prerm script, when Mac Status Bar is removed. Applied at startup (before Aerial sets up its window) and whenever
// Aerial reloads its settings (jp.uzra.aerial/ReloadPrefs). Debug: /tmp/msb-a5-noprefs leaves Aerial's settings alone.
#define kA5Domain CFSTR("jp.uzra.aerial")
static NSString *const kA5DataDir = @"/var/jb/var/mobile/Library/Aerial";
static NSString *const kA5BackupDir = @"/var/jb/var/mobile/Library/Preferences/MacStatusBar-AerialUserSettings";
static NSArray<NSString *> *DMA5ListFiles(void) { return @[@"FlexResizeBlacklist.plist", @"KeyboardAvoidanceWhitelist.plist"]; }
static NSDictionary<NSString *, id> *DMA5WantedPrefs(void) {
    BOOL ios16 = [[NSProcessInfo processInfo] isOperatingSystemAtLeastVersion:(NSOperatingSystemVersion){16, 0, 0}];
    // (5.1 added the left and right halves to its Split Stage menu: held at Aerial's default like the other halves, only on a build that has them.
    //  Our Window menu does not use Aerial's split: it puts a half under the menu bar and behind the Dock, through a white placeholder, iPad 2 24 Oct)
    return MSBDA5HeldPrefs(ios16, class_getInstanceMethod(objc_getClass("AerialStage"), NSSelectorFromString(@"splitStageToLeftHalf")) != NULL);
}
static BOOL DMA5IsPerAppKey(NSString *k) { return MSBDA5IsPerAppKey(k); }
static NSDictionary *DMA5CurrentPrefs(void) {
    CFPreferencesAppSynchronize(kA5Domain);
    CFDictionaryRef d = CFPreferencesCopyMultiple(NULL, kA5Domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    return d ? (__bridge_transfer NSDictionary *)d : @{};
}
static void DMA5SetPref(NSString *k, id v) { CFPreferencesSetAppValue((__bridge CFStringRef)k, (__bridge CFPropertyListRef)v, kA5Domain); }
// Mac Status Bar switched off in Choicy/iCleaner (not yet resprung): MacSettings' root helper has just given the engines their user's settings back and
// left this marker; until the respring we must not take them again (seen: Aerial's reload after the give-back made us hold them again at once).
// The same while the stock status bar is on, or switched on and waiting for its respring.
static BOOL DMBeingSwitchedOff(void) { return gStockBar || DMStockBarPending() || access("/var/jb/var/lib/sshtoggled-engines/msb-off-restored", F_OK) == 0; }
static void DMAerial5SwallowPrefs(NSString *why) {
    if (DMTestFlag("/tmp/msb-a5-noprefs")) return;
    if (DMBeingSwitchedOff()) { static int n; if (n++ < 3) DMLog(@"[aerial5prefs] Mac Status Bar is being switched off: Aerial's settings left as the user has them"); return; }
    if (access("/var/jb/Library/MobileSubstrate/DynamicLibraries/MacStatusBar.dylib", F_OK) != 0) return;   // being removed (its prerm gave the user's settings back): hands off until the respring
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *backupPrefs = [kA5BackupDir stringByAppendingPathComponent:@"jp.uzra.aerial.plist"];
    NSDictionary *cur = DMA5CurrentPrefs(), *wanted = DMA5WantedPrefs();
    BOOL haveBackup = [fm fileExistsAtPath:backupPrefs];
    NSMutableDictionary *user = haveBackup ? [[NSDictionary dictionaryWithContentsOfFile:backupPrefs] mutableCopy] : nil;
    if (!user) { user = [cur mutableCopy]; haveBackup = NO; }   // first time (or an unreadable copy): what is there now is the user's own setup
    NSDictionary *userBefore = haveBackup ? [user copy] : nil;
    // (a value set in Aerial's own Settings since is the user's now; one an earlier build held is ours until the copy has this build's mark)
    NSString *mark = [kA5BackupDir stringByAppendingPathComponent:MSBD_A5_COPY_MARK];
    BOOL marked = [fm fileExistsAtPath:mark], earlierRan = haveBackup && marked && MSBDA5EarlierBuildRan(cur);   // (down to an earlier build and back: AerialHeld.h)
    NSArray *recorded = haveBackup ? MSBDA5RecordUser(user, cur, wanted, !marked || earlierRan) : @[];
    if (earlierRan) { MSBDA5UserBackFromMark(user, [NSDictionary dictionaryWithContentsOfFile:mark]); DMLog(@"[aerial5prefs] an earlier build ran since: the two rows' \"on\" is not the user's, the copy has back what the mark kept"); }
    [fm createDirectoryAtPath:kA5BackupDir withIntermediateDirectories:YES attributes:nil error:nil];
    // The per-app lists: the user's apps are kept in the copy, then Aerial's file is emptied -- once the copy of the settings is there too, below. (Up to
    // 1.9.5 they were emptied first: a SpringBoard that ended before that copy was written took the empty lists for the user's own at its next start.)
    NSMutableDictionary<NSString *, NSArray *> *toEmpty = [NSMutableDictionary dictionary];
    for (NSString *name in DMA5ListFiles()) {
        NSString *saved = [kA5BackupDir stringByAppendingPathComponent:name];
        NSArray *now = [NSArray arrayWithContentsOfFile:[kA5DataDir stringByAppendingPathComponent:name]];
        if (!now || (haveBackup && !now.count)) continue;
        NSMutableArray *merged = [[NSArray arrayWithContentsOfFile:saved] ?: @[] mutableCopy];
        for (id b in now) if (![merged containsObject:b]) [merged addObject:b];
        if ([merged writeToFile:saved atomically:YES] && now.count) toEmpty[name] = now;
    }
    if ((!userBefore || ![user isEqualToDictionary:userBefore]) && ![user writeToFile:backupPrefs atomically:YES]) {   // (written only when new or changed)
        DMLog([NSString stringWithFormat:@"[aerial5prefs] could NOT write the copy of the user's settings to %@: Aerial's settings are left alone", backupPrefs]);
        return;   // (also with an older copy there: what the user changed since is not in it, 647)
    }
    if (![fm fileExistsAtPath:backupPrefs]) return;   // never overwrite anything without a copy to give back
    NSMutableArray *emptied = [NSMutableArray array];
    for (NSString *name in toEmpty) { [@[] writeToFile:[kA5DataDir stringByAppendingPathComponent:name] atomically:YES]; [emptied addObject:[NSString stringWithFormat:@"%@ (%lu apps)", name, (unsigned long)toEmpty[name].count]]; }
    NSDictionary *markNow = MSBDA5MarkValues(user);   // (the copy is this build's now: given back with it, the folder goes)
    if (!marked || ![[NSDictionary dictionaryWithContentsOfFile:mark] isEqualToDictionary:markNow]) [markNow writeToFile:mark atomically:YES];
    NSMutableArray *held = [NSMutableArray array];
    for (NSString *k in wanted) if (![cur[k] isEqual:wanted[k]]) { DMA5SetPref(k, wanted[k]); [held addObject:[NSString stringWithFormat:@"%@ %@->%@", k, cur[k] ?: @"(default)", wanted[k]]]; }
    for (NSString *k in cur) if (DMA5IsPerAppKey(k)) { DMA5SetPref(k, nil); [held addObject:[NSString stringWithFormat:@"%@ removed", k]]; }
    if (held.count) {
        CFPreferencesAppSynchronize(kA5Domain);
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), CFSTR("jp.uzra.aerial/ReloadPrefs"), NULL, NULL, true);
    }
    DMLog([NSString stringWithFormat:@"[aerial5prefs] %@: %@%@%@", why, held.count ? [NSString stringWithFormat:@"held %@", [held componentsJoinedByString:@", "]] : @"all of Aerial's settings already at ours",
           recorded.count ? [NSString stringWithFormat:@"; user's own new values kept for later: %@", [recorded componentsJoinedByString:@", "]] : @"",
           emptied.count ? [NSString stringWithFormat:@"; emptied %@ (Aerial reads it when SpringBoard starts)", [emptied componentsJoinedByString:@", "]] : @""]);
}
static void DMAerial5GiveBackPrefs(NSString *why) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *backupPrefs = [kA5BackupDir stringByAppendingPathComponent:@"jp.uzra.aerial.plist"];
    if (![fm fileExistsAtPath:backupPrefs]) return;
    NSDictionary *user = [NSDictionary dictionaryWithContentsOfFile:backupPrefs];
    if (!user) { DMLog(@"[aerial5prefs] the copy of the user's Aerial settings is unreadable: left as it is"); return; }
    // (the copy goes only when all of it was written where it belongs, 647: with the disk full it went all the same, and the user's settings with it.
    //  Written once more itself, it tells of the settings too: iPadOS writes those later and never says that it could not)
    NSDictionary *cur = DMA5CurrentPrefs();
    for (NSString *k in cur) if (!user[k]) DMA5SetPref(k, nil);
    for (NSString *k in user) if (![cur[k] isEqual:user[k]]) DMA5SetPref(k, user[k]);
    CFPreferencesAppSynchronize(kA5Domain);
    BOOL written = [user writeToFile:backupPrefs atomically:YES];
    for (NSString *name in DMA5ListFiles()) {
        NSString *path = [kA5DataDir stringByAppendingPathComponent:name];
        NSArray *saved = [NSArray arrayWithContentsOfFile:[kA5BackupDir stringByAppendingPathComponent:name]];
        if (!saved) [fm removeItemAtPath:path error:nil];
        else if (![saved writeToFile:path atomically:YES]) written = NO;
    }
    if (written) [fm removeItemAtPath:kA5BackupDir error:nil];
    else DMLog(@"[aerial5prefs] not all of the user's Aerial settings could be written: the copy stays, and is given back at the next start");
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), CFSTR("jp.uzra.aerial/ReloadPrefs"), NULL, NULL, true);
    DMLog([NSString stringWithFormat:@"[aerial5prefs] %@: the user's own Aerial settings are back (%lu keys; Aerial reads its per-app lists when SpringBoard starts)", why, (unsigned long)user.count]);
}
static void DMA5ReloadPrefsCallback(CFNotificationCenterRef c, void *o, CFStringRef n, const void *obj, CFDictionaryRef info) {
    static BOOL pending = NO;
    if (pending) return;
    pending = YES;   // Aerial's Settings page may write several keys in a row: one pass a moment later
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        pending = NO;
        if (gA5PrefsState == 1) DMAerial5SwallowPrefs(@"Aerial reloaded its settings");
    });
}
// Every tick: hold while Aerial 5.0 is our engine; give back once it has not been for 10 s in a row (not during startup, before the engine is known).
static void DMAerial5PrefsWatch(void) {
    if (DMStockBarPending()) return;   // (given back for the stock status bar: nothing held until the respring, see DMStockPendingChanged)
    static BOOL observing = NO;
    if (!observing) { observing = YES; CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), NULL, DMA5ReloadPrefsCallback, CFSTR("jp.uzra.aerial/ReloadPrefs"), NULL, CFNotificationSuspensionBehaviorDeliverImmediately); }
    static CFTimeInterval notSince = 0;
    BOOL engaged = gAerialFlavor == 5 && DMActiveEngine() == DMEngineAerial;
    if (engaged) {
        notSince = 0;
        if (gA5PrefsState != 1 && !DMTestFlag("/tmp/msb-a5-heldoff")) { gA5PrefsState = 1; DMAerial5SwallowPrefs(@"Aerial 5.0 is our engine"); }
        return;
    }
    if (gA5PrefsState == 2 || (gAerialFlavor < 0 && objc_getClass("AerialCore"))) return;
    CFTimeInterval now = CACurrentMediaTime();
    if (notSince == 0) { notSince = now; return; }
    if (now - notSince < 10.0) return;
    gA5PrefsState = 2;
    DMAerial5GiveBackPrefs(@"Aerial 5.0 is not our engine any more");
}
// Zetsu and MilkyWay4, same rule as Aerial 5.0 above: while one of them is our engine, its own customisations are held at the values our
// integration is built and tested for, and the user's values are kept in a copy and given back when it stops being our engine (another engine picked,
// windowing off) -- 10 s later, like Aerial's. Both engines keep their settings in plain preference domains (Dopamine stores them under
// /var/jb/var/mobile/Library/Preferences):
//  - Zetsu (jp.dcsyhi.zetsu): kEnabled on (our Settings is what switches engines now; Zetsu's own "Enabled" off would leave the picked engine dead),
//    every other key at Zetsu's default -- that is kMenuStyle Style1 (1.6.4 added "Stage" as a third menu style: off), menu bar size/space/move/buttons,
//    split view, gestures, screenshot hiding (1.6.1). Its per-app state (kAPP_STATE, the per-app "hide menu bar" list) lives in jp.dcsyhi.zetsuothers,
//    which is emptied except kWelcome (so its welcome screen does not come back). Zetsu re-reads on jp.dcsyhi.zetsuprefs/prefsupdated.
//  - MilkyWay4 (jp.akusio.milkyway4.scalemode): TweakEnable on, darkmode on (the look our MilkyWay integration was built with), and the per-app lists
//    isScalingMode and isMedusa ("Force resize and rotate") emptied. MilkyWay reads them when SpringBoard starts, so they are held from %ctor too
//    (MacStatusBar loads before MilkyWay4 and Zetsu: alphabetical).
// Debug: /tmp/msb-engine-noprefs leaves both alone.
typedef struct { NSString *tag, *domain, *notify; } DMEngineDomain;
static NSString *DMEnginePrefsBackupDir(NSString *tag) { return [NSString stringWithFormat:@"/var/jb/var/mobile/Library/Preferences/MacStatusBar-%@UserSettings", tag]; }
static NSDictionary *DMDomainPrefs(NSString *domain) {
    CFPreferencesAppSynchronize((__bridge CFStringRef)domain);
    CFDictionaryRef d = CFPreferencesCopyMultiple(NULL, (__bridge CFStringRef)domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    return d ? (__bridge_transfer NSDictionary *)d : @{};
}
// Zetsu (and MilkyWay4) read their preference FILE directly (Zetsu: +dictionaryWithContentsOfFile: of its jbroot path, in its constructor -- and only
// install their hooks when kEnabled is on), and cfprefsd writes a CFPreferences change to disk only a little later: at a SpringBoard start the engine
// read the old file (Zetsu stayed disabled although kEnabled had just been set). So the file is written straight away too, with the same contents.
static BOOL DMWriteDomainFile(NSString *domain, NSDictionary *contents) {
    NSString *path = [NSString stringWithFormat:@"/var/jb/var/mobile/Library/Preferences/%@.plist", domain];
    BOOL ok = [contents writeToFile:path atomically:YES];
    if (!ok) DMLog([NSString stringWithFormat:@"[engineprefs] could not write %@", path]);
    return ok;
}
// Hold `domain` at exactly `wanted` (every key not in it removed = the engine's default), recording the user's values in the backup first.
static void DMEngineHoldDomain(NSString *tag, NSString *domain, NSDictionary *wanted, NSString *notify, NSString *why) {
    if (DMTestFlag("/tmp/msb-engine-noprefs")) return;
    if (DMBeingSwitchedOff()) return;   // (see DMBeingSwitchedOff)
    if (access("/var/jb/Library/MobileSubstrate/DynamicLibraries/MacStatusBar.dylib", F_OK) != 0) return;   // being removed: hands off
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *dir = DMEnginePrefsBackupDir(tag), *backup = [dir stringByAppendingPathComponent:[domain stringByAppendingPathExtension:@"plist"]];
    NSDictionary *cur = DMDomainPrefs(domain);
    BOOL haveBackup = [fm fileExistsAtPath:backup];
    NSMutableDictionary *user = haveBackup ? [[NSDictionary dictionaryWithContentsOfFile:backup] mutableCopy] : nil;
    if (!user) { user = [cur mutableCopy]; haveBackup = NO; }
    NSMutableArray *recorded = [NSMutableArray array];
    if (haveBackup) for (NSString *k in cur) {   // a value that is not ours was set in the engine's own Settings since: that is the user's value now
        if (wanted[k] && [cur[k] isEqual:wanted[k]]) continue;
        if (![user[k] isEqual:cur[k]]) { user[k] = cur[k]; [recorded addObject:k]; }
    }
    if (!haveBackup || recorded.count) {   // (the copy is written only when it is new or changed, not on every pass)
        [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
        if (![user writeToFile:backup atomically:YES]) { DMLog([NSString stringWithFormat:@"[engineprefs] %@: could NOT keep a copy of the user's %@: left alone", tag, domain]); return; }
    }
    if (![fm fileExistsAtPath:backup]) { DMLog([NSString stringWithFormat:@"[engineprefs] %@: no copy of the user's %@: left alone", tag, domain]); return; }
    NSMutableArray *held = [NSMutableArray array];
    for (NSString *k in cur) if (!wanted[k]) { CFPreferencesSetAppValue((__bridge CFStringRef)k, NULL, (__bridge CFStringRef)domain); [held addObject:[NSString stringWithFormat:@"%@ removed", k]]; }
    for (NSString *k in wanted) if (![cur[k] isEqual:wanted[k]]) { CFPreferencesSetAppValue((__bridge CFStringRef)k, (__bridge CFPropertyListRef)wanted[k], (__bridge CFStringRef)domain); [held addObject:[NSString stringWithFormat:@"%@ %@->%@", k, cur[k] ?: @"(default)", wanted[k]]]; }
    if (held.count) {
        CFPreferencesAppSynchronize((__bridge CFStringRef)domain);
        DMWriteDomainFile(domain, wanted);
        if (notify) CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), (__bridge CFStringRef)notify, NULL, NULL, true);
    }
    if (held.count || recorded.count) DMLog([NSString stringWithFormat:@"[engineprefs] %@ %@ (%@): %@%@", tag, domain, why, held.count ? [held componentsJoinedByString:@", "] : @"already ours", recorded.count ? [NSString stringWithFormat:@"; user's new values kept for later: %@", [recorded componentsJoinedByString:@", "]] : @""]);
}
static BOOL DMEngineGiveBackDomain(NSString *tag, NSString *domain, NSString *notify) {
    NSString *backup = [DMEnginePrefsBackupDir(tag) stringByAppendingPathComponent:[domain stringByAppendingPathExtension:@"plist"]];
    if (![[NSFileManager defaultManager] fileExistsAtPath:backup]) return NO;
    NSDictionary *user = [NSDictionary dictionaryWithContentsOfFile:backup];
    if (!user) { DMLog([NSString stringWithFormat:@"[engineprefs] %@: the copy of the user's %@ is unreadable: left as it is", tag, domain]); return NO; }
    NSDictionary *cur = DMDomainPrefs(domain);
    for (NSString *k in cur) if (!user[k]) CFPreferencesSetAppValue((__bridge CFStringRef)k, NULL, (__bridge CFStringRef)domain);
    for (NSString *k in user) if (![cur[k] isEqual:user[k]]) CFPreferencesSetAppValue((__bridge CFStringRef)k, (__bridge CFPropertyListRef)user[k], (__bridge CFStringRef)domain);
    CFPreferencesAppSynchronize((__bridge CFStringRef)domain);
    if (DMWriteDomainFile(domain, user)) [[NSFileManager defaultManager] removeItemAtPath:backup error:nil];   // (not written: the copy stays for the next start, 647)
    if (notify) CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), (__bridge CFStringRef)notify, NULL, NULL, true);
    DMLog([NSString stringWithFormat:@"[engineprefs] %@: the user's own %@ is back (%lu keys)", tag, domain, (unsigned long)user.count]);
    return YES;
}
static void DMZetsuHoldPrefs(NSString *why) {
    DMEngineHoldDomain(@"Zetsu", @"jp.dcsyhi.zetsu", @{@"kEnabled": @YES}, @"jp.dcsyhi.zetsuprefs/prefsupdated", why);
    NSDictionary *others = DMDomainPrefs(@"jp.dcsyhi.zetsuothers");
    DMEngineHoldDomain(@"Zetsu", @"jp.dcsyhi.zetsuothers", others[@"kWelcome"] ? @{@"kWelcome": others[@"kWelcome"]} : @{}, @"jp.dcsyhi.zetsuprefs/prefsupdated", why);
}
static void DMMilkyWayHoldPrefs(NSString *why) {
    DMEngineHoldDomain(@"MilkyWay", @"jp.akusio.milkyway4.scalemode", @{@"TweakEnable": @YES, @"darkmode": @YES}, nil, why);
}
static void DMEnginePrefsGiveBack(NSString *engineTag, NSString *why) {
    BOOL any = NO;
    if ([engineTag isEqualToString:@"Zetsu"]) { any |= DMEngineGiveBackDomain(@"Zetsu", @"jp.dcsyhi.zetsu", @"jp.dcsyhi.zetsuprefs/prefsupdated"); any |= DMEngineGiveBackDomain(@"Zetsu", @"jp.dcsyhi.zetsuothers", @"jp.dcsyhi.zetsuprefs/prefsupdated"); }
    else any |= DMEngineGiveBackDomain(@"MilkyWay", @"jp.akusio.milkyway4.scalemode", nil);
    if (any) { rmdir(DMEnginePrefsBackupDir(engineTag).fileSystemRepresentation); DMLog([NSString stringWithFormat:@"[engineprefs] %@ settings given back: %@", engineTag, why]); }
}
static long long DMPrefsFileSig(NSString *domain) {   // (the preference file's identity: inode, size and modification time)
    struct stat st;
    if (stat([NSString stringWithFormat:@"/var/jb/var/mobile/Library/Preferences/%@.plist", domain].fileSystemRepresentation, &st) != 0) return 0;
    return (long long)st.st_ino * 1000003LL + (long long)st.st_size * 7919LL + (long long)st.st_mtimespec.tv_sec * 1000LL + st.st_mtimespec.tv_nsec / 1000000;
}
// Every tick, like DMAerial5PrefsWatch: hold while that engine is ours (a tested build), give back after 10 s of not being ours. Nothing is decided in
// the first 12 s after SpringBoard starts (the engine libraries and the Aerial guard settle first).
static void DMEnginePrefsWatch(void) {
    if (DMStockBarPending()) return;   // (the same as DMAerial5PrefsWatch)
    if (CACurrentMediaTime() < 0) return;
    static CFTimeInterval started = 0;
    if (!started) started = CACurrentMediaTime();
    if (CACurrentMediaTime() - started < 12.0) return;
    DMEngine e = DMActiveEngine();
    static CFTimeInterval zNot = 0, mNot = 0, lastHold = 0;
    CFTimeInterval now = CACurrentMediaTime();
    BOOL z = e == DMEngineZetsu, m = e == DMEngineMilkyWay;
    // Every 5 s, but the full pass (cfprefsd reads, compare, writes only on a difference) only when the engine's preference file changed since the
    // last pass (its own Settings writes it) or once a minute as a safety net; otherwise one stat per file.
    if ((z || m) && now - lastHold > 5.0) {
        lastHold = now;
        static CFTimeInterval lastFull = 0; static long long lastSig = 0;
        long long sig = z ? DMPrefsFileSig(@"jp.dcsyhi.zetsu") * 31 + DMPrefsFileSig(@"jp.dcsyhi.zetsuothers") : DMPrefsFileSig(@"jp.akusio.milkyway4.scalemode");
        sig = sig * 2 + z;
        if (sig != lastSig || now - lastFull > 60.0) {
            lastSig = sig; lastFull = now;
            if (z) DMZetsuHoldPrefs(@"Zetsu is our engine"); else DMMilkyWayHoldPrefs(@"MilkyWay4 is our engine");
            lastSig = z ? DMPrefsFileSig(@"jp.dcsyhi.zetsu") * 31 + DMPrefsFileSig(@"jp.dcsyhi.zetsuothers") : DMPrefsFileSig(@"jp.akusio.milkyway4.scalemode");   // (after our own write)
            lastSig = lastSig * 2 + z;
        }
    }
    if (z) zNot = 0; else { if (!zNot) zNot = now; else if (now - zNot > 10.0 && zNot > 0) { zNot = -1; DMEnginePrefsGiveBack(@"Zetsu", @"Zetsu is not our engine"); } }
    if (m) mNot = 0; else { if (!mNot) mNot = now; else if (now - mNot > 10.0 && mNot > 0) { mNot = -1; DMEnginePrefsGiveBack(@"MilkyWay", @"MilkyWay4 is not our engine"); } }
}
#include "AerialTurn.h"
// (UIKit's setters, not a class of Aerial's: AerialTurn.h has the why. Debug /tmp/msb-a5-noturnkeep: Aerial's writes as they are.)
static BOOL DMA5TurnFadeNow(UIWindow *w) {
    static Class a, k;
    if (!a) { a = objc_getClass("AerialWindow"); k = objc_getClass("AerialKeyboardWindow"); }
    Class c = object_getClass(w);
    if (!c || (c != a && c != k)) return NO;
    return gEnvMode == 2 || CACurrentMediaTime() - gEnvLeftSwitcherAt < 1.5;
}
static void (*o_DMA5WindowTransform)(id, SEL, CGAffineTransform);
static void DMA5WindowTransform(UIWindow *self, SEL _cmd, CGAffineTransform t) {
    if (DMA5TurnFadeNow(self)) {
        long o = DMRealInterfaceOrientation();
        if (MSBDA5KeepsTurn(YES, o, t.a, t.b, t.c, t.d) && !DMTestFlag("/tmp/msb-a5-noturnkeep")) {
            double a, b, c, d; MSBDA5TurnFor(o, &a, &b, &c, &d);
            CGAffineTransform now = self.transform;
            DM_FEATURE_MARK("aerial-window-turn-kept");
            if (MSBDA5SameTransform(now.a, now.b, now.c, now.d, a, b, c, d)) return;
            t = CGAffineTransformMake(a, b, c, d, 0, 0);
        }
    }
    o_DMA5WindowTransform(self, _cmd, t);
}
static void (*o_DMA5WindowFrame)(id, SEL, CGRect);
static BOOL gA5WindowTurns = NO;   // (16 and later: Aerial 5 turns its window with a transform; 15: no turn, its frame only: AerialTurn.h)
static void DMA5WindowFrame(UIWindow *self, SEL _cmd, CGRect f) {
    if (DMA5TurnFadeNow(self) && !DMTestFlag("/tmp/msb-a5-noturnkeep")) {
        if (gA5WindowTurns) {
            CGSize sc = [UIScreen mainScreen].bounds.size;
            if (!MSBDA5FrameGoes(YES, DMRealInterfaceOrientation(), f.origin.x, f.origin.y, f.size.width, f.size.height, MIN(sc.width, sc.height), MAX(sc.width, sc.height))) return;
        } else {
            CGAffineTransform t = self.transform; CGSize bs = self.bounds.size;
            if (!MSBDA5FrameGoesNoTurn(YES, t.a, t.b, t.c, t.d, f.origin.x, f.origin.y, f.size.width, f.size.height, bs.width, bs.height)) {
                DM_FEATURE_MARK("aerial-window-frame-kept-in-fade");
                if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[aerial5] %@: frame %@ not written under its fade's scale %.2f", NSStringFromClass(object_getClass(self)), NSStringFromCGRect(f), t.a]);
                return;
            }
        }
    }
    o_DMA5WindowFrame(self, _cmd, f);
}
static void DMA5TurnKeepInstall(void) {
    gA5WindowTurns = [NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 16;
    Class w = [UIWindow class];
    MSHookMessageEx(w, @selector(setFrame:), (IMP)DMA5WindowFrame, (IMP *)&o_DMA5WindowFrame);
    if (gA5WindowTurns) MSHookMessageEx(w, @selector(setTransform:), (IMP)DMA5WindowTransform, (IMP *)&o_DMA5WindowTransform);
    DMLog(gA5WindowTurns ? @"[aerial5] its windows keep their turn while it fades them around the App Switcher" : @"[aerial5] its window keeps its frame while it fades it around the App Switcher");
}
// Aerial 5.0 on iOS 16 ("new rotation method") turns its own windows (AerialWindow, AerialKeyboardWindow) with a transform: bounds in the screen's shape,
// turn 0 / +90 / -90 / 180 deg for orientation 1 / 3 / 4 / 2 (read live in all four). Once, after a SpringBoard start in landscape 3, AerialWindow came up
// with landscape bounds but NO turn, so every window was drawn sideways (raw capture; 1 of 9 landscape starts). If a window's turn disagrees with the
// screen for more than 1.5 s, and the screen has not turned in the last 2 s (Aerial animates the turn itself), the turn Aerial would have set is set.
static void DMAerial5CheckWindowTurn(void) {
    if (gAerialFlavor != 5 || [NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 16) return;
    static long lastO = 0; static CFTimeInterval orientChanged = 0, wrongSince = 0;
    long o = DMRealInterfaceOrientation();
    CFTimeInterval now = CACurrentMediaTime();
    if (o != lastO) { lastO = o; orientChanged = now; wrongSince = 0; return; }
    if (now - orientChanged < 2.0) return;
    CGAffineTransform want = o == 3 ? CGAffineTransformMake(0, 1, -1, 0, 0, 0) : (o == 4 ? CGAffineTransformMake(0, -1, 1, 0, 0, 0) : (o == 2 ? CGAffineTransformMake(-1, 0, 0, -1, 0, 0) : CGAffineTransformIdentity));
    CGSize screen = [UIScreen mainScreen].bounds.size;
    NSMutableArray<UIWindow *> *wrong = [NSMutableArray array];
    for (UIWindow *w in DMAllWindows()) {
        NSString *cn = NSStringFromClass([w class]);
        if (![cn isEqualToString:@"AerialWindow"] && ![cn isEqualToString:@"AerialKeyboardWindow"]) continue;
        CGSize b = w.bounds.size;
        if (fabs(b.width - screen.width) > 2.0 || fabs(b.height - screen.height) > 2.0) continue;   // bounds not in the screen's shape: not this case, left alone
        CGAffineTransform t = w.transform;
        if (fabs(t.a - want.a) > 0.01 || fabs(t.b - want.b) > 0.01 || fabs(t.c - want.c) > 0.01 || fabs(t.d - want.d) > 0.01) [wrong addObject:w];
    }
    if (!wrong.count) { wrongSince = 0; return; }
    if (wrongSince == 0) { wrongSince = now; return; }
    if (now - wrongSince < 1.5) return;
    wrongSince = 0;
    for (UIWindow *w in wrong) {
        DMLog([NSString stringWithFormat:@"[aerial5] %@ is not turned for orientation %ld (transform %@, frame %@): given Aerial's turn %@", NSStringFromClass([w class]), o, NSStringFromCGAffineTransform(w.transform), NSStringFromCGRect(w.frame), NSStringFromCGAffineTransform(want)]);
        w.transform = want;
    }
}
static void DMAerial5Watch(void);
void DMAerial5WatchNow(void) { DMAerial5Watch(); }
static const void *kA5BornKey = &kA5BornKey;   // when a new Aerial 5.0 window was first seen (CACurrentMediaTime)
static BOOL gA5CatchOn = NO;   // Aerial 5.0 is our engine and themed: the pre-commit catcher runs (set by DMAerial5Watch)
// How visible a new window already was when we first saw it: its on-screen (presentation) opacity and frame. Seen before its first commit there is no
// presentation layer yet -- nothing of Aerial's own look was ever on screen. (Debug log; the measure for "the theme shows up late".)
static void DMA5LogCatch(UIView *stage, NSString *how) {
    if (!DMTestFlag("/tmp/macstatusbar-debug")) return;
    CALayer *pl = stage.layer.presentationLayer;
    DMLog([NSString stringWithFormat:@"[a5catch] %@ first seen by the %@: on screen %@ (presentation opacity %.2f, model alpha %.2f, hidden %d) frame %@",
           DMStageBundle(stage), how, pl ? @"ALREADY" : @"not yet", pl ? pl.opacity : -1.0, stage.alpha, stage.hidden, NSStringFromCGRect(stage.frame)]);
}
// A new Aerial 5.0 window: seen once, placed, themed. Called from the pre-commit catcher (DMA5CatchNewStages, the same Core Animation transaction
// that added the stage, so its first frame on screen already has our look) and, as a fallback, from the 0.2 s watcher.
// ---- a window that never got its app's picture (Aerial 5.x) ----
// Aerial makes a window the moment it is asked for one and puts the app's picture (its scene) in it once the scene exists -- but it waits only so
// long, about 15 s. After a respring several apps start at once and some take longer: Settings' and Weather's scenes came 15 and 16 s after their
// windows, which then stayed black for good (the restore after a respring, iPad 2, Aerial 5.1, 24 Oct 2026). Closed and asked for again, such a
// window shows the scene at once. So every new window is watched: when its app has drawn its first frame and the window still holds no scene picture
// at all a second later, it is opened again in place -- the same frame, its Fit to Window tile kept (not a close for Fit) -- once per app and minute.
static NSMutableDictionary<NSString *, NSDictionary *> *gA5Reopen;   // bundle -> @{frame, until}: opened again, the new window goes there
static NSMutableDictionary<NSString *, NSNumber *> *gA5ReopenedAt;   // bundle -> when it was last opened again (once a minute at most)
BOOL DMA5ReopenKeepsFrame(NSString *bundleID) {
    NSDictionary *r = bundleID.length ? gA5Reopen[bundleID] : nil;
    if (!r) return NO;
    if (CACurrentMediaTime() > [r[@"until"] doubleValue]) { [gA5Reopen removeObjectForKey:bundleID]; return NO; }
    return YES;
}
static BOOL DMA5HasSceneHostView(UIView *stage) {   // (any scene picture in the window, whatever its scene)
    NSMutableArray *q = [NSMutableArray arrayWithObject:stage]; int n = 0;
    while (q.count && n < 400) {
        UIView *v = q.firstObject; [q removeObjectAtIndex:0]; n++;
        NSString *cn = NSStringFromClass([v class]);
        if ([cn containsString:@"SceneLayerHost"] || [cn containsString:@"ScenePresentationView"] || [cn containsString:@"SceneHostView"]) return YES;
        [q addObjectsFromArray:v.subviews];
    }
    return NO;
}
// A restored (or re-opened) window is kept nearly invisible until its app's picture is in and drawn, then fades in -- shown anyway after 20 s: windows
// appear as their apps get ready instead of standing black for up to 15 s after a respring (KT / the release coordinator, 24 Oct 2026). Not at 0:
// a window at 0 is skipped by touches, which then went through to whatever was behind it; at 0.02 it still takes them. Its frame and Fit tile are
// unchanged meanwhile. Kill switch: /tmp/msb-a5-nohideempty.
static const void *kA5WaitShowKey = &kA5WaitShowKey;   // (when the window began to wait for its picture)
static void DMA5HideUntilShown(UIView *stage) {
    if (DMTestFlag("/tmp/msb-a5-nohideempty") || stage.alpha < 0.01 || objc_getAssociatedObject(stage, kA5WaitShowKey)) return;   // (kept invisible already: a minimized one the restore brings back)
    DM_FEATURE_MARK("aerial-hide-until-drawn");
    objc_setAssociatedObject(stage, kA5WaitShowKey, @(CACurrentMediaTime()), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    stage.alpha = 0.02;
}
static void DMA5ShowNow(UIView *stage, NSString *why) {
    NSNumber *since = objc_getAssociatedObject(stage, kA5WaitShowKey);
    if (!since) return;
    objc_setAssociatedObject(stage, kA5WaitShowKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (stage.alpha < 0.01 || DMStageMinimized(stage)) return;   // (minimized or hidden meanwhile: left to that)
    DMLog([NSString stringWithFormat:@"[aerial5] %@: shown, %@ (%.1f s after it opened)", DMStageBundle(stage), why, CACurrentMediaTime() - since.doubleValue]);
    [UIView animateWithDuration:MSBReduceMotion() ? kMSBRMDuration : 0.25 delay:0 options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState animations:^{ stage.alpha = 1.0; } completion:nil];
}
static long long DMA5SceneContent(NSString *bundle) {   // (the app's scene: -1 none, else FrontBoard's content state -- 2 = the app has drawn its first frame)
    id sc = DMFrontBoardSceneForBundle(bundle);
    if (!sc || !DMSceneAlive(sc)) return -1;
    return [sc respondsToSelector:NSSelectorFromString(@"contentState")] ? ((long long (*)(id, SEL))objc_msgSend)(sc, NSSelectorFromString(@"contentState")) : 2;
}
static void DMA5WatchSceneHost(UIView *stage, NSString *bundle, int tick, CFTimeInterval readyAt) {
    if (gAerialFlavor != 5 || !bundle.length) return;
    // (the app's window now: among every desktop's windows -- DMStageForBundle leaves out one of another Mac Switcher desktop -- and the last of them, back to front --
    //  a window opened again comes while the one it replaces is still on its way out. Only a close ends the watch here: nothing else shows a window kept invisible.
    //  Ended by this lookup it stayed at 0.02 for good, a restored window of another desktop after any respring and a reopened one, M1 5 Nov)
    UIView *mine = nil;
    for (UIView *s in DMAerialStagesAll()) if ([DMStageBundle(s) isEqualToString:bundle]) mine = s;
    if (!stage.superview || [objc_getAssociatedObject(stage, kStageClosingKey) boolValue]) return;   // (closed)
    BOOL fakeEmpty = NO;
#if DEBUG
    static double feUsed = 0;   // (the file's change time once it has been used: one reopen per writing of the file)
    {   // (debug: /tmp/msb-a5-fakeempty holding a bundle id -- that app's next new window counts as empty, to test the reopen; used once per writing)
        struct stat fst;
        if (stat("/tmp/msb-a5-fakeempty", &fst) == 0 && (double)fst.st_mtime != feUsed) {
            NSString *fe = [[NSString stringWithContentsOfFile:@"/tmp/msb-a5-fakeempty" encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            if ([fe isEqualToString:bundle]) fakeEmpty = YES;
        }
    }
#endif
    __weak UIView *ws = stage;
    CFTimeInterval now = CACurrentMediaTime();
    long long content = DMA5SceneContent(bundle);
    if (!fakeEmpty && DMA5HasSceneHostView(stage)) {   // (its picture is in: shown once the app has drawn, then done)
        NSNumber *since = objc_getAssociatedObject(stage, kA5WaitShowKey);
        if (!since) return;
        if (content == 2 || now - since.doubleValue > 20.0) { DMA5ShowNow(stage, content == 2 ? @"its app's picture is in and drawn" : @"20 s without its app's drawing"); return; }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ UIView *st = ws; if (st) DMA5WatchSceneHost(st, bundle, tick, readyAt); });
        return;
    }
    { NSNumber *since = objc_getAssociatedObject(stage, kA5WaitShowKey); if (since && now - since.doubleValue > 20.0) DMA5ShowNow(stage, @"20 s without its app's picture"); }
    BOOL away = mine != stage || DMStageMinimized(stage) || [objc_getAssociatedObject(stage, kMSWAwayKey) boolValue] || stage.alpha < 0.01;
    // (another window of its app in front of it -- the one it replaces, raised on its way out by what still finds it first: DMFinishRestore, a Dock tap: review 1.8.1.2,
    //  finding 3 --, minimized, on another desktop or kept invisible by the restore: looked at again once it is back)
    if (away) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ UIView *st = ws; if (st) DMA5WatchSceneHost(st, bundle, tick, readyAt); });
        return;
    }
    if (tick > 240) { DMA5ShowNow(stage, @"its app never drew"); return; }   // (60 s of watching: nothing to put in)
    // Opened again only once the app has DRAWN its first frame (FrontBoard's content state 2) a second ago: closing its window earlier, while the
    // app was still starting, sent it to the background mid-start and FrontBoard's scene-create watchdog ended it (Weather, 0x8BADF00D, iPad 2).
    if (content == 2 && !readyAt) readyAt = now;
    NSNumber *last = gA5ReopenedAt[bundle];
    if (readyAt && now - readyAt >= 1.0 && (!last || now - last.doubleValue > 60.0) && !DMTestFlag("/tmp/msb-a5-noreopen")) {
        NSValue *intent = objc_getAssociatedObject(stage, kStageIntentKey);
        CGRect f = intent ? intent.CGRectValue : stage.frame;
        if (DMFitEnabled() && [gFitGroup containsObject:bundle]) { CGRect slot = DMSlotFrame(bundle); if (!CGRectIsNull(slot)) f = slot; }
        if (!gA5Reopen) gA5Reopen = [NSMutableDictionary dictionary];
        if (!gA5ReopenedAt) gA5ReopenedAt = [NSMutableDictionary dictionary];
        gA5Reopen[bundle] = @{ @"frame": [NSValue valueWithCGRect:f], @"until": @(now + 10.0), @"hidden": @(objc_getAssociatedObject(stage, kA5WaitShowKey) != nil) };
        gA5ReopenedAt[bundle] = @(now);
        DM_FEATURE_MARK("aerial-reopen-empty-window");
#if DEBUG
        if (fakeEmpty) { struct stat fst; if (stat("/tmp/msb-a5-fakeempty", &fst) == 0) feUsed = (double)fst.st_mtime; unlink("/tmp/msb-a5-fakeempty"); }
#endif
        DMLog([NSString stringWithFormat:@"[aerial5] %@: its app has drawn for %.1f s and the window (%.0f s old) still shows nothing: opened again in place at %@", bundle, now - readyAt, tick * 0.25, NSStringFromCGRect(f)]);
        ((void (*)(id, SEL, id))objc_msgSend)((id)objc_getClass("AerialCore"), NSSelectorFromString(@"closeAerialForBundle:"), bundle);   // (no full-frame guard: it is windowed again at once)
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMAerialTrigger(bundle, f); });
        return;
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ UIView *st = ws; if (st) DMA5WatchSceneHost(st, bundle, tick + 1, readyAt); });
}
static void DMAerial5AdoptNewStage(UIView *stage) {
    if ([objc_getAssociatedObject(stage, kA5SeenKey) boolValue]) return;
    NSString *bundle = DMStageBundle(stage);
    DMMSWNewStage(stage, bundle);   // (Mac Switcher: a window of another desktop is hidden in this same transaction, before its first frame)
    objc_setAssociatedObject(stage, kA5SeenKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(stage, kA5BornKey, @(CACurrentMediaTime()), OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    if (bundle.length && [gFullFrameGuardBundle isEqualToString:bundle]) gFullFrameGuardBundle = nil;   // the app is being windowed again
    { extern BOOL DMRestoreWantsHidden(NSString *); if (DMRestoreWantsHidden(bundle)) {   // (brought back minimized by the restore: never shown)
        stage.alpha = 0.0;
        __weak UIView *ws = stage;   // (safety: visible again after 3 s if it was not minimized meanwhile)
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ UIView *st = ws; if (st && st.alpha < 0.01 && !DMStageMinimized(st)) st.alpha = 1.0; });
    } }
    DMLog([NSString stringWithFormat:@"[aerial5] new window: %@", bundle]);
#if MSBD_EXT15
    // (the iPadOS 15 TV desktop: Safari lived on the TV, a URL was opened in it, and Aerial made it a NEW iPad window for the same scene -- one scene
    //  drawn on both displays, both copies flashing, and the TV render thread later crashed in its backdrop pass. An app living on the TV gets no iPad
    //  window: hidden in this very transaction, the TV window comes forward)
    if (DM_EXT15 && MSBExt15BundleOnTV(bundle)) {
        stage.alpha = 0.0; stage.hidden = YES;
        objc_setAssociatedObject(stage, kStageHiddenKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMLog([NSString stringWithFormat:@"[ext15] %@ lives on the TV: its new iPad window is hidden at once, the TV window comes forward", bundle]);
        NSString *tvBundle = bundle; dispatch_async(dispatch_get_main_queue(), ^{ MSBExt15SurfaceOnTV(tvBundle); DMApplyWindowLevel(); });
    }
#endif
    if (DMA5ReopenKeepsFrame(bundle)) {   // (opened again because the first window never got its app's picture: exactly where that one was, DMA5WatchSceneHost)
        CGRect f = [gA5Reopen[bundle][@"frame"] CGRectValue]; [gA5Reopen removeObjectForKey:bundle];
        objc_setAssociatedObject(stage, kStageCascadedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(stage, kA5AttachedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMSetStageIntent(stage, f);
        if (!CGRectEqualToRect(CGRectIntegral(stage.frame), CGRectIntegral(f))) { gMoveKeepsOrder = YES; DMAerialMoveStage(stage, f, nil); gMoveKeepsOrder = NO; }
        DMLog([NSString stringWithFormat:@"[aerial5] %@: opened again in place at %@", bundle, NSStringFromCGRect(f)]);
        DMA5HideUntilShown(stage);   // (fades in once its app's picture is in)
        __weak UIView *wn = stage;
        for (int i = 1; i <= 20; i++) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(i * 0.03 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ UIView *st = wn; if (st) { DMAerial5Lights(); DMAerial5Theme(st); } });
        DMA5WatchSceneHost(stage, bundle, 0, 0);
        return;
    }
    DMA5WatchSceneHost(stage, bundle, 0, 0);
#if DEBUG
    MSBDDebugArmNextStageTrace(stage.layer);
#endif
    __weak UIView *weakNew = stage;   // a few quick passes while it fades in, so it never shows Aerial's own look first
    for (int i = 1; i <= 20; i++) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(i * 0.03 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ UIView *st = weakNew; if (st) { DMAerial5Lights(); DMAerial5Theme(st); } });
    if (gRestoringWindowsFlag()) {
        objc_setAssociatedObject(stage, kA5AttachedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // restored windows go back where they were
        DMRestoreVeil(stage, bundle);   // (1.8.9.8: invisible until the restored windows are shown together -- they faded in one by one, iPadOS 15.6.1, 9 Dec)
        if (!DMA5HasSceneHostView(stage)) DMA5HideUntilShown(stage);   // (and appear once their app's picture is in: DMA5WatchSceneHost; not when veiled)
    }
    else if (!stage.hidden && DMA5MacGeometry() && gVeilSnap && gStageCover && CACurrentMediaTime() - gVeilColorTime < 6.0) {   // out of the full-screen app
        // (green with no place of its own: placed as any new window first -- Fit to Window's tile, or kept off the other windows --, and it flies in
        //  to that place, which the entrance then holds: DMAerialGreenOpensNew)
        if (DMAerialGreenOpensNew(bundle)) { DM_FEATURE_MARK("aerial-green-new-window"); DMCascadeStage(stage); }
        DMAerial5BeginEntrance(stage);
        DMFitRejoinAfterFullScreen(bundle);   // the other tiles make room at the same time
    }
    else if (!stage.hidden) DMCascadeStage(stage);   // placed right away, while it fades in (see DMCascadeStage)
    if (DMFrontApp() && !stage.hidden) { gWindowsPinnedForward = YES; DMApplyWindowLevel(); DMLog(@"[lights] a new Aerial stage opened over a full-screen app: windows brought forward"); }
    DMAerial5HideLeftovers(stage);
    DMAerial5Theme(stage);
    // (the app's square top corners and its place under our title bar come from the per-frame mask sync, which only knew the stages of the last
    // 0.2 s tick: a new window showed Aerial's rounded app corners for ~0.35 s -- measured frame by frame with a5burst)
    if (!gA5StageCache) gA5StageCache = [NSHashTable weakObjectsHashTable];
    [gA5StageCache addObject:stage];
    DMA5SyncHostMask(stage);
    DMAerial5Lights();
}
// A window the restore brought back is ready to be shown (1.8.9.8, MSBDWindowCore.x DMRestoreReveal): its app has drawn its first frame (FrontBoard's
// content state 2, as Aerial 5's DMA5WatchSceneHost waits for), Aerial 5's stage has the app's picture in it, MilkyWay4's cover over a window still
// laying out is gone (DMShowMilkyWayVeil) and its app's picture is at the window's size (DMMilkyWayContentAtSize). One kept away by the Mac Switcher
// (another desktop) or minimized waits for nothing.
// MilkyWay4 (iPadOS 15.6.1, 9 Dec, 5 of 5 resprings): the app of a window brought back first draws at MilkyWay's default window size, then at its saved
// place's. The veil's own check (DMMilkyWayContentCaughtUp) lets a window whose app has no layer host yet through -- right for the veil, too early
// here: Tips' picture sat smaller in the window's bottom right and jumped to the whole window 0.1-0.23 s after the reveal. Now the app's layer host
// must be inside the window's content view, as large as it and at its origin; at most 1.5 s from the first look (an app that never fills its window
// is shown as it is then, with the others).
static const void *kMWSizeWaitKey = &kMWSizeWaitKey;
static BOOL DMMilkyWayContentAtSize(UIView *window, NSString **geo) {
    UIView *content = nil;
    @try { content = [window valueForKey:@"contentView"]; } @catch (id e) {}
    if (![content isKindOfClass:[UIView class]]) return YES;   // (no such view: nothing to wait for)
    CGRect want = content.bounds;
    NSMutableArray *hosts = [NSMutableArray array];
    DMCollectContextLayerHosts(content, hosts);
    NSMutableString *g = [NSMutableString stringWithFormat:@"content %.0f x %.0f, %lu layer host(s)", want.size.width, want.size.height, (unsigned long)hosts.count];
    BOOL ok = hosts.count > 0;
    for (UIView *h in hosts) {
        CGRect r = [h convertRect:h.bounds toView:content];
        [g appendFormat:@" %@", NSStringFromCGRect(r)];
        if (fabs(CGRectGetMinX(r) - CGRectGetMinX(want)) > 2.0 || fabs(CGRectGetMinY(r) - CGRectGetMinY(want)) > 2.0 || fabs(r.size.width - want.size.width) > 2.0 || fabs(r.size.height - want.size.height) > 2.0) ok = NO;
    }
    if (geo) *geo = g;
    return ok;
}
MSBD_INTERNAL BOOL DMRestoreWindowReady(UIView *stage) {
    if (!stage) return YES;
    if ([objc_getAssociatedObject(stage, kMSWAwayKey) boolValue] || DMStageMinimized(stage)) return YES;
    NSString *bundle = DMStageBundle(stage);
    if (!bundle.length) return YES;
    if (DMA5SceneContent(bundle) != 2) return NO;
    if (gAerialFlavor == 5 && DMActiveEngine() == DMEngineAerial && !DMA5HasSceneHostView(stage)) return NO;
    UIView *mwVeil = objc_getAssociatedObject(stage, kMWVeilViewKey);
    if (mwVeil.superview && mwVeil.alpha > 0.01) return NO;
    if (DMActiveEngine() == DMEngineMilkyWay && gFlexResize) {
        NSString *geo = nil;
        BOOL atSize = DMMilkyWayContentAtSize(stage, &geo);
        NSNumber *since = objc_getAssociatedObject(stage, kMWSizeWaitKey);
        CFTimeInterval now = CACurrentMediaTime();
        if (!atSize && !since) {
            objc_setAssociatedObject(stage, kMWSizeWaitKey, @(now), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            DMLog([NSString stringWithFormat:@"[restore] %@: waits for its app's picture at the window's size (%@)", bundle, geo]);
            return NO;
        }
        if (!atSize && now - since.doubleValue < 1.5) return NO;
        if (!since || since.doubleValue > 0) {
            objc_setAssociatedObject(stage, kMWSizeWaitKey, @(-1.0), OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (logged once)
            DMLog(since ? [NSString stringWithFormat:@"[restore] %@: %@ after %.2f s (%@)", bundle, atSize ? @"its app's picture is at the window's size" : @"shown as it is", now - since.doubleValue, geo]
                        : [NSString stringWithFormat:@"[restore] %@: its app's picture is at the window's size at the first look (%@)", bundle, geo]);
        }
    }
    return YES;
}
// iPad 2 (2026-09-24, requirement: "Aerial's own look shows first, then ours is applied, clearly visible"): the 0.2 s watcher found a new window up to 0.2 s
// after Aerial added it, so its first frames were drawn with Aerial's own chrome. This run-loop observer runs right before Core Animation commits
// (order 1999000, just ahead of CA's own 2000000), finds a stage Aerial has just added and adopts/themes it in that same transaction, so the first
// frame on screen is already ours. For its first 0.6 s it is themed again before every commit (Aerial builds its chrome over several turns).
// No hook on Aerial's classes (Aerial 5.0 kills SpringBoard if they are hooked). Cheap: the Aerial window is cached and only its top 4 levels are walked.
// Off switch: /tmp/msb-a5-nocatch.
// Aerial's app holder while the app is still coming up: DMStageInnerView() only knows it once the scene's layer host is inside, but Aerial shows it
// (rounded 30 pt on all corners, filled black by our theme) from the window's first frame, ~0.5 s before that. Found by shape: a plain clipped, rounded
// UIView directly in the stage, not one of ours, covering the stage's app area.
static UIView *DMA5EarlyHolder(UIView *stage) {
    UIView *in = DMStageInnerView(stage);
    if (in) return in;
    CGSize S = stage.bounds.size;
    for (UIView *v in stage.subviews) {
        if (![NSStringFromClass([v class]) isEqualToString:@"UIView"] || [v.accessibilityIdentifier hasPrefix:@"MSB"]) continue;
        if (!v.clipsToBounds || v.layer.cornerRadius < 5.0) continue;
        if (v.bounds.size.width < S.width - 40.0 || v.bounds.size.height < S.height - 60.0) continue;
        return v;
    }
    return nil;
}
// A young window (its first 0.6 s): the app area in our shape -- Aerial's own rounding disarmed (no corners masked, as 3b of the theme does) and our
// corners (square top, 12 pt bottom: the mask on a holder with no app picture yet, early one included, then the picture's own clip).
static void DMA5FixYoungStage(UIView *stage) {
    UIView *h = DMA5EarlyHolder(stage);
    if (!h || DMStageMinimized(stage)) return;
    if (h.layer.maskedCorners != 0) { [CATransaction begin]; [CATransaction setDisableActions:YES]; h.layer.maskedCorners = 0; [CATransaction commit]; }
    DMA5SyncHostMaskFor(stage, h);
}
// The watcher stands still while every window is minimized. A window that shows again (a restore, or Aerial showing one we keep minimized) is
// seen before its first frame is drawn, here (before every commit): the watcher's pass runs at once (it hides a window we keep minimized again
// and catches Aerial's round icon), then the watcher runs again while a window is on screen.
static void DMA5WakeFrameWatcher(void) {
    CADisplayLink *link = gA5FrameLink;
    if (!link || !link.paused || gDMScreenOff || !gA5StageCache.count) return;
    BOOL any = NO;
    for (UIView *st in gA5StageCache.allObjects) if (!st.hidden) { any = YES; break; }
    if (!any) return;
    static BOOL keepOverlay = NO; static CFTimeInterval checkedAt = -10;   // (before every commit: the flag is read once a second)
    CFTimeInterval now = CACurrentMediaTime();
    if (now - checkedAt > 1.0) { checkedAt = now; keepOverlay = DMTestFlag("/tmp/msb-a5-keepoverlay"); }
#if DEBUG
    const char *by = gA5MaskBy; gA5MaskBy = "the paused watcher's pass before the commit";
#endif
    [gA5FrameWatcher frameBody:link keep:keepOverlay];
#if DEBUG
    gA5MaskBy = by;
#endif
    if (gA5IdlePaused) {   // (idle: a pass before this commit; the link runs again only when something moves or the pass changed something)
        if (!DMA5NoteActivity()) return;
        gA5IdlePaused = NO;
    }
    if (DMA5AnyStageShowing()) { link.paused = NO; gA5LastActive = now; }
}
// Aerial 5.x's fit-to-screen pass (A5FitPass.h) answered before the commit that would draw it. On Aerial 3.0 the hook on the pass puts every window
// back where it was put (DMEnforceStageFrame); 5.x cannot be hooked, and since every layout reaches the screen's edges (1.7.2) Fill, Top and Bottom
// are wider than the pass allows: it shrank them, centred, whenever it ran -- another window opening, the Mac Switcher opening (M1 15.6.1, Aerial
// 5.1, 31 Oct: Fill 1206 -> 1154 wide, and so it stayed after the Mac Switcher closed). A window the pass has made exactly that of its place -- not
// a size or place of the user's, not a turn's (the place is kept per screen shape) -- goes back to it, and Aerial's remembered frame with it. A pass
// that keeps coming back is not fought over: 6 put-backs in 2 s for a window, then none for it for 10 s.
// Only what was put back is counted (1.8.8, H2 row 3 on Aerial 5.1): a window DMEnforceStageFrame keeps nothing for -- minimized into the Dock
// (H2's DMFitPlaceAway gives it its tile out of sight), closing, flying in, under a hand -- is left as it is, and every commit then saw the same
// shrunk frame. Counted, six commits in a moment made "a pass that keeps coming back" with no fight at all, again every 10 s while it stayed
// minimized, so the commit that showed it again was one of the 10 s left alone: Settings closed up to Fill while minimized came out of its Dock icon
// at the pass's 96 % and grew to Fill up to 10 s later. Now that commit puts it back before it is drawn, as for a window minimized at Fill.
static const void *kA5FitBackTimesKey = &kA5FitBackTimesKey, *kA5FitBackOffUntilKey = &kA5FitBackOffUntilKey;
static void DMA5AnswerFitPass(UIView *stage, CFTimeInterval now) {
    NSValue *intent = objc_getAssociatedObject(stage, kStageIntentKey);
    if (!intent) return;
    CGRect cur = stage.frame; cur.origin.y -= DMAutoHideShiftOf(stage);
    if (!MSBDA5FitShrank(intent.CGRectValue, cur, [UIScreen mainScreen].bounds.size)) return;   // (the ordinary commit stops here)
    if (DMA5ChipFlag(stage) || !CGAffineTransformIsIdentity(stage.transform) || DMAerial5GestureLive(stage) || [gA5HeldStages containsObject:stage]) return;
    NSNumber *offUntil = objc_getAssociatedObject(stage, kA5FitBackOffUntilKey);
    if (offUntil && now < offUntil.doubleValue) return;
    NSMutableArray<NSNumber *> *times = objc_getAssociatedObject(stage, kA5FitBackTimesKey);
    if (!times) { times = [NSMutableArray array]; objc_setAssociatedObject(stage, kA5FitBackTimesKey, times, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    while (times.count && now - times.firstObject.doubleValue > 2.0) [times removeObjectAtIndex:0];
    if (times.count >= 6) {
        [times removeAllObjects];
        objc_setAssociatedObject(stage, kA5FitBackOffUntilKey, @(now + 10.0), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMLog([NSString stringWithFormat:@"[aerial5] %@: Aerial's fit-to-screen pass keeps shrinking it: left to it for 10 s (not fought over)", DMStageBundle(stage)]);
        return;
    }
    CGRect was = stage.frame;
    DMEnforceStageFrame(stage, @"Aerial 5's fit-to-screen pass, before it is drawn");
    if (CGRectEqualToRect(stage.frame, was)) return;   // (nothing put back: no fight to count)
    [times addObject:@(now)];
    DMAerial5SyncState(stage, intent.CGRectValue);   // (its remembered frame for this orientation is the one the pass works from)
}
static void DMA5CatchNewStagesPass(void) {
    DMA5WakeFrameWatcher();
    if (gDMScreenOff) return;   // (1.9.5.2: nothing of a commit is seen; the first one with the screen on looks again)
    if (gA5PicStages.count) DMA5PictureCheck();   // (a corner drag that ended without its end reaching the handle's target)
    if (gA5HeldStages) {   // (nil when no window is held: nothing is allocated on the ordinary commit)
        NSArray *held = gA5HeldStages.allObjects;
        for (UIView *st in held) DMA5HoldEntranceFrame(st);
        if (!gA5HeldStages.allObjects.count) gA5HeldStages = nil;
    }   // (its own list: the stage walk below can miss a new window)
    if (!gA5CatchOn) return;
    static __weak UIWindow *aw = nil; static CFTimeInterval lookedAt = 0, switchCheckedAt = 0; static BOOL off = NO;
    CFTimeInterval now = CACurrentMediaTime();
    static BOOL debug = NO; static int passes = 0; static double spent = 0; static CFTimeInterval tallyAt = 0;
    if (now - switchCheckedAt > 1.0) { switchCheckedAt = now; off = DMTestFlag("/tmp/msb-a5-nocatch"); debug = DMTestFlag("/tmp/macstatusbar-debug"); }
    if (off) return;
    if (debug) {   // (debug: what the catcher costs, every 30 s)
        if (tallyAt == 0) tallyAt = now;
        if (now - tallyAt > 30.0) { DMLog([NSString stringWithFormat:@"[a5catch] cost: %d passes in %.0f s, %.2f ms in total (%.1f us each)", passes, now - tallyAt, spent * 1000.0, passes ? spent * 1e6 / passes : 0]); passes = 0; spent = 0; tallyAt = now; }
        passes++;
    }
    CFTimeInterval began = now;
    @try {
    UIWindow *w = aw;
    if (!w) { if (now - lookedAt < 0.5) return; lookedAt = now; w = aw = DMAerialWindow(); if (!w) return; }
    // (layering audit F12) Aerial 5.0 cannot be hooked, and it puts its window back to 1033 when it rebuilds it (a new window, the return from the
    // App Switcher): the tick corrected that up to 0.25 s later, meanwhile the windows sat over an open Dock menu or a full-screen app they belong
    // behind. Checked here, before the commit that would show it: one comparison.
    if (gLayerLevelWant >= 0 && fabs(w.windowLevel - gLayerLevelWant) > 0.01) {
        static int told = 0; if (told++ < 20) DMLog([NSString stringWithFormat:@"[aerial5] window layer at %.1f, wanted %.1f: put back before the frame is shown", w.windowLevel, gLayerLevelWant]);
        DMApplyWindowLevel();
    }
    NSMutableArray *stages = [NSMutableArray array], *young = [NSMutableArray array];
    {   // the stages in the Aerial window's top 4 levels (DMCollectStages, with the class compared by pointer instead of by name: this runs before every commit)
        static Class stageClass = Nil; if (!stageClass) stageClass = objc_getClass("AerialStage");
        if (!stageClass) return;
        NSMutableArray *q = [NSMutableArray arrayWithObject:w]; NSMutableArray *next = [NSMutableArray array];
        for (int depth = 0; depth <= 4 && q.count; depth++) {
            for (UIView *v in q) { if ([v class] == stageClass) [stages addObject:v]; else if (depth < 4) [next addObjectsFromArray:v.subviews]; }
            NSMutableArray *t = q; q = next; next = t; [next removeAllObjects];
        }
    }
    for (UIView *st in stages) {
        DMA5HidePlaceholder(st, @"before a commit");   // (one ivar read: Aerial's resize placeholder is never drawn, whichever of its moves put it in)
        if (![objc_getAssociatedObject(st, kA5SeenKey) boolValue]) { DMA5LogCatch(st, @"pre-commit catcher"); DMAerial5AdoptNewStage(st); DMA5FixYoungStage(st); [young addObject:st]; continue; }
        NSNumber *born = objc_getAssociatedObject(st, kA5BornKey);
        if (born && now - born.doubleValue < 0.6) { DMAerial5HideLeftovers(st); DMAerial5Theme(st); DMA5FixYoungStage(st); [young addObject:st]; }
        else DMA5AnswerFitPass(st, now);
    }
    // Aerial rounds the holder again inside the commit's own layout pass, after this observer: where Core Animation offers it, the young windows are
    // put right once more after layout, just before the commit is rendered (a pre-commit handler of this transaction).
    static BOOL hasHandlers = NO, checked = NO;
    if (!checked) { checked = YES; hasHandlers = [CATransaction respondsToSelector:NSSelectorFromString(@"addCommitHandler:forPhase:")]; DMLog([NSString stringWithFormat:@"[aerial5] pre-commit handlers %@", hasHandlers ? @"available" : @"not available"]); }
    if (young.count && hasHandlers) {
        NSArray *list = [young copy];
        void (^handler)(void) = ^{ for (UIView *st in list) DMA5FixYoungStage(st); };
        ((void (*)(id, SEL, id, int))objc_msgSend)([CATransaction class], NSSelectorFromString(@"addCommitHandler:forPhase:"), handler, 1);   // 1 = kCATransactionPhasePreCommit
    }
    } @catch (NSException *e) { static int told = 0; if (told++ < 3) DMLog([NSString stringWithFormat:@"[a5catch] exception %@", e]); }
    if (debug) spent += CACurrentMediaTime() - began;
}
// ---- Aerial 5's corner masks as the commit draws them (1.8.7.9) ----
// Before every Core Animation commit, after the pass above and its put-backs: the corners of each shown Aerial 5 window are put right -- a scene
// host view that came into a holder is clipped there and then (DMA5ClipHosts), and a mask still on a holder with no app picture yet is set from
// that holder, so a mask and its holder are never committed at two sizes. The frame watcher keeps them in step on display frames only, and its pass
// before a commit runs first in the pass above (DMA5WakeFrameWatcher), before the put-backs. Anything else that changes a holder between two ticks
// -- a put-back, Aerial's own passes, our Fit re-tiles (KT 18 Nov: a window behind briefly smaller as another is minimized or closed) -- was
// drawn for a frame with the mask of the size before. Only a mask whose size differs from its holder's is set (two compares per shown window
// otherwise). When a shown window or a view above it still needs layout, the holder can change in the commit's own layout pass, after this
// observer: then, and only then (never on every turn), one pre-commit handler puts the corners right again after that layout -- a mask to its
// holder's new size, and a clipped window back to the mask when that layout moved its app's picture off the holder's bounds (Aerial's trim crops
// the app that way), gave its holder a second picture, or filled its holder again: a clip follows a change of the picture's size by itself, not
// those, and it was committed square at the bottom corners for that frame. Aerial 5 with our theme only (DMA5MacGeometry): Aerial 3.0, Zetsu,
// MilkyWay4 and Stage Manager have no such corners.
static BOOL DMA5MaskStale(UIView *stage) {   // (our mask is on the holder, at another size; or the clip is not as it should be)
    UIView *in = DMStageInnerView(stage);
    UIView *host = in ? DMA5ClipHostOf(in) : nil;
    if (host) return DMA5ClipsStale(in, host);
    if (in && DMA5HolderClipped(in)) return YES;   // (clipped, and now the mask's: a second picture came, or the picture is laid out otherwise)
    CALayer *m = in ? objc_getAssociatedObject(in, kA5MaskKey) : nil;
    if (!m || in.layer.mask != m) return NO;
    CGSize b = in.layer.bounds.size, s = m.bounds.size;
    return fabs(s.width - b.width) > 0.01 || fabs(s.height - b.height) > 0.01;
}
static void DMA5MasksSync(const char *by) {
    for (UIView *st in gA5StageCache.allObjects) if (!st.hidden && st.window && DMA5MaskStale(st)) DMA5SyncHostMaskBy(st, by);
}
#if DEBUG
// The trace's check of what each commit carried (/tmp/msb-a5-masktrace): after the commit, a shown window whose holder and mask differ by more than
// 0.5 pt was drawn with its app cut (a COMMITTED line, a count per minute); the key window's changes, whose order against the put-back lines names
// what started Aerial's pass. And what this costs, every 30 s with /tmp/macstatusbar-debug.
static void DMA5MaskDebugAtCommit(void) {
    if (!DMTestFlag("/tmp/msb-a5-masktrace")) return;
    static BOOL keyWatch = NO;
    if (!keyWatch) {
        keyWatch = YES;
        [[NSNotificationCenter defaultCenter] addObserverForName:UIWindowDidBecomeKeyNotification object:nil queue:nil usingBlock:^(NSNotification *n) {
            if (DMTestFlag("/tmp/msb-a5-masktrace")) DMLog([NSString stringWithFormat:@"[a5mask] key window %@", NSStringFromClass([n.object class])]);
        }];
    }
    if (![CATransaction respondsToSelector:NSSelectorFromString(@"addCommitHandler:forPhase:")]) return;
    void (^check)(void) = ^{
        static int bands = 0; static CFTimeInterval since = 0;
        CFTimeInterval now = CACurrentMediaTime();
        if (!since) since = now;
        for (UIView *st in gA5StageCache.allObjects) {
            if (st.hidden || !st.window) continue;
            UIView *in = DMStageInnerView(st);
            if (in && DMA5HolderClipped(in)) {   // (a clipped holder whose picture is not one, at its bounds, clipped and filled: its corners are not the mask's)
                UIView *host = DMA5ClipHostOf(in);
                if (!host || !DMA5HostClipped(host, DMA5HolderFill()) || in.layer.mask || in.layer.backgroundColor) {
                    bands++;
                    NSMutableString *pics = [NSMutableString string];
                    for (UIView *v in in.subviews) if (DMA5IsSceneHost(v)) [pics appendFormat:@" %@%@", NSStringFromCGRect(v.frame), DMA5HostClipped(v, DMA5HolderFill()) ? @" clipped" : @" NOT clipped"];
                    DMLog([NSString stringWithFormat:@"[a5mask] COMMITTED %@: holder %@ clipped but its pictures are%@%@%@", DMStageBundle(st), NSStringFromCGRect(in.bounds), pics.length ? pics : @" none",
                           in.layer.mask ? @", a mask on it" : @"", in.layer.backgroundColor ? @", its fill on it" : @""]);
                }
                continue;
            }
            CALayer *m = in ? objc_getAssociatedObject(in, kA5MaskKey) : nil;
            if (!m || in.layer.mask != m) continue;
            CGSize b = in.layer.bounds.size, k = m.bounds.size;
            if (fabs(k.width - b.width) <= 0.5 && fabs(k.height - b.height) <= 0.5) continue;
            bands++;
            DMLog([NSString stringWithFormat:@"[a5mask] COMMITTED %@: holder %@ mask %@ (the app cut %.1f x %.1f pt in this frame)", DMStageBundle(st), NSStringFromCGSize(b), NSStringFromCGSize(k), b.width - k.width, b.height - k.height]);
        }
        if (now - since > 60.0) { DMLog([NSString stringWithFormat:@"[a5mask] %d committed band(s) in the last minute", bands]); bands = 0; since = now; }
    };
    ((void (*)(id, SEL, id, int))objc_msgSend)([CATransaction class], NSSelectorFromString(@"addCommitHandler:forPhase:"), check, 2);   // 2 = kCATransactionPhasePostCommit
}
static void DMA5MaskCost(double spent, BOOL handler) {
    static int passes = 0, handlers = 0; static double total = 0; static CFTimeInterval tallyAt = 0;
    if (!DMTestFlag("/tmp/macstatusbar-debug")) return;
    CFTimeInterval now = CACurrentMediaTime();
    if (!tallyAt) tallyAt = now;
    passes++; total += spent; handlers += handler;
    if (now - tallyAt > 30.0) {
        DMLog([NSString stringWithFormat:@"[a5mask] cost: %d passes in %.0f s, %.2f ms in total (%.1f us each), %d after-layout handler(s)", passes, now - tallyAt, total * 1000.0, total * 1e6 / passes, handlers]);
        passes = 0; handlers = 0; total = 0; tallyAt = now;
    }
}
#endif
static void DMA5MasksAtCommit(void) {
    if (!DMA5MacGeometry() || gDMScreenOff || !gA5StageCache.count) return;
#if DEBUG
    DMA5MaskDebugAtCommit();
#endif
    if (DMA5MaskOld()) return;
#if DEBUG
    CFTimeInterval began = CACurrentMediaTime();
#endif
    BOOL layoutLater = NO;
    for (UIView *st in gA5StageCache.allObjects) {
        if (st.hidden || !st.window) continue;
        if (DMA5MaskStale(st)) DMA5SyncHostMaskBy(st, "the end of the pass before the commit");
        for (UIView *v = st; v && !layoutLater; v = v.superview) layoutLater = v.layer.needsLayout;   // (a clipped window too: its layout can move or add its app's picture)
    }
    static int handlers = -1;
    if (handlers < 0) handlers = [CATransaction respondsToSelector:NSSelectorFromString(@"addCommitHandler:forPhase:")];
    if (layoutLater && handlers) {
        void (^afterLayout)(void) = ^{ DMA5MasksSync("the commit's layout"); };
        ((void (*)(id, SEL, id, int))objc_msgSend)([CATransaction class], NSSelectorFromString(@"addCommitHandler:forPhase:"), afterLayout, 1);   // 1 = kCATransactionPhasePreCommit
    }
#if DEBUG
    DMA5MaskCost(CACurrentMediaTime() - began, layoutLater && handlers);
#endif
}
static void DMA5CatchNewStages(void) {   // (before every commit: the pass, then the masks as that commit will draw them)
    DMA5CatchNewStagesPass();
    DMA5MasksAtCommit();
}
static void DMA5InstallCatcher(void) {
    static CFRunLoopObserverRef obs = NULL;
    if (obs) return;
    obs = CFRunLoopObserverCreateWithHandler(kCFAllocatorDefault, kCFRunLoopBeforeWaiting | kCFRunLoopExit, true, 1999000, ^(CFRunLoopObserverRef o, CFRunLoopActivity a) { DMA5CatchNewStages(); });
    if (obs) { CFRunLoopAddObserver(CFRunLoopGetMain(), obs, kCFRunLoopCommonModes); DMLog(@"[aerial5] new windows are themed before their first frame (pre-commit catcher)"); }
}
// (perf step 9) The theme pass on the 0.25 s tick is skipped for a window whose look can't have changed: same size, same light/dark, same
// minimized state, same app view and number of subviews, same lights setting, same hidden state. It still runs fully at least once a second
// (Aerial re-sets some of its properties behind our back: those come back within a second at worst; the per-minute "property re-applies"
// count shows how often), for every window in its first 2 s, and with /tmp/msb-a5-themefull (debug builds, for comparisons).
static const void *kA5ThemeSigKey = &kA5ThemeSigKey, *kA5ThemeAtKey = &kA5ThemeAtKey;
static void DMAerial5ThemeIfChanged(UIView *stage) {
    CFTimeInterval now = CACurrentMediaTime();
    NSNumber *born = objc_getAssociatedObject(stage, kA5BornKey), *at = objc_getAssociatedObject(stage, kA5ThemeAtKey);
    CGSize S = stage.bounds.size; UIView *in = DMStageInnerView(stage);
    BOOL found = NO, minimized = DMBoolIvar(stage, "_isMinimized", &found);
    UIView *hl = DMStageValue(stage, @[@"_handleBL"]), *hr = DMStageValue(stage, @[@"_handleBR"]), *hm = DMStageValue(stage, @[@"_minusHandle"]);   // (our grips follow Aerial's handles)
    NSString *sig = [NSString stringWithFormat:@"%.1f %.1f %d %d %p %lu %lu %d %d %d %d %d", S.width, S.height, DMSystemInterfaceStyle() == UIUserInterfaceStyleDark, minimized,
                     in, (unsigned long)stage.subviews.count, (unsigned long)in.subviews.count, gShowWindowButtons, stage.hidden,
                     [hl isKindOfClass:[UIView class]] ? (int)hl.hidden : 2, [hr isKindOfClass:[UIView class]] ? (int)hr.hidden : 2,
                     [hm isKindOfClass:[UIView class]] ? ((int)hm.hidden * 2 + (int)hm.userInteractionEnabled) : 4];
    BOOL young = !born || now - born.doubleValue < 2.0;
    if (!young && at && now - at.doubleValue < 1.0 - MSBD_IDLE_SLACK && [sig isEqualToString:objc_getAssociatedObject(stage, kA5ThemeSigKey)] && !DMTestFlag("/tmp/msb-a5-themefull")) return;
    objc_setAssociatedObject(stage, kA5ThemeSigKey, sig, OBJC_ASSOCIATION_COPY_NONATOMIC);
    objc_setAssociatedObject(stage, kA5ThemeAtKey, @(now), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    DMAerial5Theme(stage);
}
// A window left shrunk: Aerial 5.0 remembers each app's window as a frame AND a transform, and brings both back when the app opens again.
// A window moved while it still zoomed open from its Dock icon (at ~0.3x) once got ~3.3x its size, and Aerial saved that with the 0.3x
// transform: from then on it reopened the app like that every time (2026-09-26, M1: Twitter drawn at window size but laid out for
// 3139 x 2207, so tiny and distorted, traffic lights too; its StageStates.plist entry: 3151 x 2232 at 0.299). A settled window that is
// bigger than the screen and scaled down to fit is given its real size at scale 1, and Aerial's remembered state is set to that too,
// so the saved state heals itself. (Aerial's own scaled apps are scaled UP or by a few percent, never a giant size scaled down.)
static const void *kScaledSinceKey = &kScaledSinceKey;
static void DMRepairShrunkenStage(UIView *stage) {
    if (gAerialFlavor != 5 || !stage || DMTestFlag("/tmp/msb-noshrunkfix")) return;
    CGAffineTransform t = stage.transform;
    CGSize b = stage.bounds.size, sc = [UIScreen mainScreen].bounds.size;
    CGFloat big = MAX(sc.width, sc.height) * 1.02;
    BOOL shrunk = !stage.hidden && fabs(t.b) < 0.001 && fabs(t.c) < 0.001 && fabs(t.a - t.d) < 0.001 && t.a > 0.05 && t.a < 0.9
                  && (b.width > big || b.height > big) && b.width * t.a <= sc.width + 1.0 && b.height * t.a <= sc.height + 1.0
                  && !DMStageMinimized(stage) && ![objc_getAssociatedObject(stage, kStageHiddenKey) boolValue] && ![objc_getAssociatedObject(stage, kStageClosingKey) boolValue];
    for (NSString *busy in @[@"_isMinimized", @"_isClosing", @"_isRemovingStage"]) {   // Aerial's own minimize / close animations: not ours to touch
        if (!shrunk) break;
        Ivar iv = class_getInstanceVariable([stage class], busy.UTF8String);
        const char *ty = iv ? ivar_getTypeEncoding(iv) : NULL;
        if (ty && (ty[0] == 'B' || ty[0] == 'c') && *((uint8_t *)(__bridge void *)stage + ivar_getOffset(iv))) shrunk = NO;
    }
    if (!shrunk || stage.layer.animationKeys.count) { if (!shrunk) objc_setAssociatedObject(stage, kScaledSinceKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); return; }
    CFTimeInterval now = CACurrentMediaTime();
    NSNumber *since = objc_getAssociatedObject(stage, kScaledSinceKey);
    if (!since) { objc_setAssociatedObject(stage, kScaledSinceKey, @(now), OBJC_ASSOCIATION_RETAIN_NONATOMIC); return; }
    if (now - since.doubleValue < 0.3) return;   // (still so, with nothing animating, a moment later: settled, not mid-zoom)
    objc_setAssociatedObject(stage, kScaledSinceKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSValue *intent = objc_getAssociatedObject(stage, kStageIntentKey);
    CGPoint c = stage.center;
    CGRect want = intent ? intent.CGRectValue : CGRectMake(c.x - b.width * t.a / 2.0, c.y - b.height * t.a / 2.0, b.width * t.a, b.height * t.a);
    if (!intent) want = DMFitInto(CGRectIntegral(want), DMLayoutFrame(@"fill"));
    DMLog([NSString stringWithFormat:@"[aerial5] %@: window left shrunk (size %@ at scale %.3f, Aerial's remembered state) -- set to %@ at scale 1",
           DMStageBundle(stage), NSStringFromCGSize(b), t.a, NSStringFromCGRect(want)]);
    DMAerial5SyncState(stage, want);   // (Aerial's remembered frame + transform: saved clean from now on)
    gStageFrameBypass = YES;
    [UIView performWithoutAnimation:^{
        stage.transform = CGAffineTransformIdentity;
        stage.frame = want;
        [stage layoutIfNeeded];
    }];
    gStageFrameBypass = NO;
    DMSetStageIntent(stage, want);
    SEL fit = DMAerialSel(@"adjustContentScaleToHost");
    if ([stage respondsToSelector:fit]) ((void (*)(id, SEL))objc_msgSend)(stage, fit);
    DMRefitStageScene(stage);
}
#include "A5EdgeMemory.h"   // (a window at a screen side: Aerial's remembered frame kept at its place, 385)
static void DMAerial5Watch(void) {
    if (gAerialFlavor != 5 || DMActiveEngine() != DMEngineAerial) { gA5CatchOn = NO; return; }
    gA5ThemeOff = DMTestFlag("/tmp/msb-a5-notheme");
    gA5CatchOn = !gA5ThemeOff;
    DMA5InstallCatcher();
    static CFTimeInterval lastReport = 0;
    if (CACurrentMediaTime() - lastReport > 60.0) { if (lastReport > 0) DMLog([NSString stringWithFormat:@"[aerial5] theme: %d property re-applies in the last minute", gA5Rewrites]); gA5Rewrites = 0; lastReport = CACurrentMediaTime(); }
    if (!DMTestFlag("/tmp/msb-a5-nolockrestore")) DM_PERF("a5w-lock", DMAerial5WatchLock());
    DM_PERF("a5w-frame", DMAerial5StartFrameWatcher());
    if (!gA5StageCache) gA5StageCache = [NSHashTable weakObjectsHashTable];
    // Idle trim (2026-09-25): with no window (DMWindowWorkNeeded: none for 3 s, so the passes that see the last window go have run) the per-window
    // part below rests, and the window turn check (~0.33 ms, most of this watcher's idle cost on the iPad 2) runs once a second instead of 4x: a
    // wrong turn after a start is then put right after ~2 s instead of 1.5 s, still before a window shows. The lock watch and the catcher run as
    // before. /tmp/msb-nowindowgate: every pass as before.
    BOOL windowWork = DMWindowWorkNeeded();
    static double turnLooked = -1.0;
    if (windowWork || MSBDIdleEvery(&turnLooked, CACurrentMediaTime(), 0.85)) DM_PERF("a5w-turn", DMAerial5CheckWindowTurn());
    if (!windowWork) return;
    [gA5StageCache removeAllObjects];
    for (UIView *st in DMAerialStages()) {
        [gA5StageCache addObject:st];
        DMRepairCollapsedStage(st);
        DMRepairShrunkenStage(st);
        // Aerial pulls a stage that starts left of the screen back to x 0 when the screen's traits change (light/dark, a turn). With the 3.0 shape a
        // window at the left edge has its stage 6 pt off screen on purpose (the invisible margin): such a small nudge of an unchanged size is put back.
        NSValue *intent = objc_getAssociatedObject(st, kStageIntentKey);
        if (DMA5MacGeometry() && intent && !DMAerial5GestureLive(st)) {
            CGRect want = intent.CGRectValue, f0 = st.frame;
            f0.origin.y -= DMAutoHideShiftOf(st);   // (the auto-hiding status bar's move is not a nudge)
            // (a sub-point difference is float rounding of the frame, not a nudge: it was "put back" 4 times a second forever -- iPad 2, y 30.666...664 vs ...686)
            BOOL nudged = fabs(f0.size.width - want.size.width) < 0.5 && fabs(f0.size.height - want.size.height) < 0.5 && (fabs(f0.origin.x - want.origin.x) > 0.01 || fabs(f0.origin.y - want.origin.y) > 0.01)
                          && fabs(f0.origin.x - want.origin.x) <= gA5Insets.left + 0.5 && fabs(f0.origin.y - want.origin.y) <= 0.5;
            if (nudged) { DMEnforceStageFrame(st, @"Aerial's pull back onto the screen"); f0 = st.frame; f0.origin.y -= DMAutoHideShiftOf(st); }
            // (and Aerial's remembered frame set to that place: it remembered x 0, and every raise slid the window there in an animation before this
            //  put it back -- the window shook at each switch, 385, A5EdgeMemory.h. A window at its place past a side by the margin, shown and still)
            if (!st.hidden && CGAffineTransformIsIdentity(st.transform) && !DMStageMinimized(st) && ![objc_getAssociatedObject(st, kStageClosingKey) boolValue]
                && MSBDA5EdgeKeepsMemory(want, f0, [UIScreen mainScreen].bounds.size, MAX(gA5Insets.left, gA5Insets.right)))
                DMAerial5SyncState(st, want);
        }
        CGRect f = st.frame;
        if (!DMA5ChipFlag(st) && !st.hidden && f.size.width >= 150.0 && f.size.height >= 150.0 && CGAffineTransformIsIdentity(st.transform) && ![objc_getAssociatedObject(st, kA5ChipHiddenKey) boolValue])
            objc_setAssociatedObject(st, kA5GoodFrameKey, [NSValue valueWithCGRect:f], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    UIWindow *layer = DMAerialWindow();
    if (layer && layer.windowLevel != DMDesiredWindowLevel()) DMApplyWindowLevel();
    NSMutableSet<NSString *> *now = [NSMutableSet set];
    // (every window, the ones on other desktops too: an away window is not gone -- counted as gone, its app's scene was given the full screen
    //  and it left Fit to Window, M1 3 Oct)
    for (UIView *stage in DMAerialStagesAll()) {
        NSString *bundle = DMStageBundle(stage);
        if (bundle.length) [now addObject:bundle];
        if (![objc_getAssociatedObject(stage, kA5SeenKey) boolValue]) {
            DMA5LogCatch(stage, @"0.2 s watcher");
            DMAerial5AdoptNewStage(stage);
        }
        DM_PERF("a5-leftovers", DMAerial5HideLeftovers(stage));
        DM_PERF("a5-theme", DMAerial5ThemeIfChanged(stage));
        if (!DMTestFlag("/tmp/msb-a5-dragall")) DM_PERF("a5-dragguard", DMAerial5DragGuard(stage));
        if (DMStageInnerView(stage) && ![objc_getAssociatedObject(stage, kA5AttachedKey) boolValue]) {
            objc_setAssociatedObject(stage, kA5AttachedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            __weak UIView *weakStage = stage;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ UIView *s = weakStage; if (s && !s.hidden) DMCascadeStage(s); });
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                UIView *s = weakStage;
                if (s && !objc_getAssociatedObject(s, kStageIntentKey)) DMRememberStageFrame(s);   // its first settled place is the one to keep
            });
        }
        BOOL live = DMAerial5HandGestureLive(stage), was = [objc_getAssociatedObject(stage, kA5GestureKey) boolValue];   // (a locked window's drag: none by hand)
        if (live && !was) {
            objc_setAssociatedObject(stage, kA5GestureKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(stage, kStageGestureKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        } else if (!live && was) {
            objc_setAssociatedObject(stage, kA5GestureKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(stage, kStageGestureKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            DMRememberStageFrame(stage);
            DMFitGroupForget(bundle);   // placed by hand: no longer tiled
            DMSaveWindowState();
            DMLog([NSString stringWithFormat:@"[aerial5] %@ moved/resized by hand to %@: remembered", bundle, NSStringFromCGRect(stage.frame)]);
        }
    }
    if (gA5Bundles) for (NSString *gone in gA5Bundles) if (![now containsObject:gone]) {
        if ([gone isEqualToString:gGoingFullBundle]) gGoingFullUntil = MIN(gGoingFullUntil, CACurrentMediaTime() + 1.0);   // (DMKeepGoingFullForeground: its window has gone)
        if (DMA5ReopenKeepsFrame(gone)) { DMLog([NSString stringWithFormat:@"[aerial5] window of %@ went away to be opened again in place: it keeps its tile", gone]); continue; }
        DMLog([NSString stringWithFormat:@"[aerial5] window of %@ went away: its app gets the full screen back", gone]);
        DMFitGroupForget(gone);
        DMResetSceneFrameForBundle(gone);
    }
    gA5Bundles = now;
}
// Aerial 5.0: our traffic lights on its windows WITHOUT any hook (Aerial kills SpringBoard when its classes are hooked). Each tick the stages are
// found through the view hierarchy and given the same DMStageLights view the 3.0 styling uses, as a plain subview in the thin strip above the
// app (Aerial 5.0 leaves 13 pt there; its own "..." menu sits in the middle of it and stays). Being a subview, the lights move, resize and
// disappear with the window by themselves; the tick only (re)places them and hides them while the window is minimized or too small.
static const CGFloat kA5LightsX = 18.0;   // clear of the window's rounded top-left corner
static void DMAerial5Lights(void) {
    if (gAerialFlavor != 5 || DMActiveEngine() != DMEngineAerial || !DMWindowWorkNeeded()) return;
    for (UIView *stage in DMAerialStages()) {
        DMStageLights *lights = objc_getAssociatedObject(stage, kStageLightsKey);
        if (!gShowWindowButtons) { lights.hidden = YES; continue; }
        if (!lights) {
            lights = [[DMStageLights alloc] initWithStage:stage];
            objc_setAssociatedObject(stage, kStageLightsKey, lights, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            [stage addSubview:lights];
            DMLog([NSString stringWithFormat:@"[aerial5] traffic lights added to %@", DMStageBundle(stage)]);
        }
        if (lights.superview != stage) [stage addSubview:lights];
        CGSize size = stage.bounds.size;
        UIView *inner = DMStageInnerView(stage);
        CGFloat top = inner ? inner.frame.origin.y : 13.0;   // the strip above the app
        // Only real changes are written: this runs every tick, and a write here marked Aerial's stage as needing layout, whose layout pass sends the
        // app its scene settings again -- every windowed app was woken about 4 times a second for nothing (log on iPad 2: [scene-upd] every 0.26 s,
        // traced to this function).
        BOOL hide = size.width < 160.0 || size.height < 120.0 || DMStageMinimized(stage) || [objc_getAssociatedObject(stage, kStageClosingKey) boolValue];
        if (lights.hidden != hide) lights.hidden = hide;
        CGRect f = DMA5MacGeometry() ? CGRectMake(gA5Insets.left + 4.0, top - kStageBarHeight, 3 * kLightCell, kStageBarHeight)   // in the title bar, where Aerial 3.0 has them
                                     : CGRectMake(kA5LightsX, top / 2.0 - kStageBarHeight / 2.0, 3 * kLightCell, kStageBarHeight), cur = lights.frame;
        f.origin.y += DMAutoHideTitleShiftOf(stage);   // (the auto-hiding status bar has slid this title bar down for a moment)
        if (fabs(cur.origin.x - f.origin.x) > 0.25 || fabs(cur.origin.y - f.origin.y) > 0.25 || fabs(cur.size.width - f.size.width) > 0.25 || fabs(cur.size.height - f.size.height) > 0.25) lights.frame = f;
        if (stage.subviews.lastObject != lights && DMA5ViewCovered(stage, lights)) [stage bringSubviewToFront:lights];   // (see DMA5ViewCovered)
        DMPinSyncAerial5Stage(stage, f, hide);
    }
}
// ---- an installed window engine that cannot be used: tell the user once (2026-09-24) ----
// For each window engine whose library is installed: a build we have not tested (its Mach-O UUIDs are not on our lists), or MilkyWay4 on iPadOS 16
// (it only works on 15). Such an engine runs plain, without any of our window features, so a stock-looking alert says exactly what to do. Shown once per
// engine + version (the acknowledgement is kept in our preferences, key acknowledgedEngineWarnings), a few seconds after SpringBoard starts, once the
// screen is unlocked. Debug: /tmp/msb-enginewarn-test (an engine name) treats that installed engine as untested.
static NSString *DMEngineWarningText(NSString *lib, NSString *version, BOOL *needed) {
    *needed = NO;
    NSString *file = [NSString stringWithFormat:@"/var/jb/usr/lib/TweakInject/%@.dylib", lib];
    if (access(file.fileSystemRepresentation, F_OK) != 0) return nil;
    BOOL ios16 = [[NSProcessInfo processInfo] isOperatingSystemAtLeastVersion:(NSOperatingSystemVersion){16, 0, 0}];
#if DEBUG
    NSString *forced = [[NSString stringWithContentsOfFile:@"/tmp/msb-enginewarn-test" encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
#else
    NSString *forced = nil;
#endif
    if ([lib isEqualToString:@"MilkyWay4"] && ios16) {
        *needed = YES;
        return [NSString stringWithFormat:@"MilkyWay4 only works on iPadOS 15, so MacStatusBar&Dock can't use it on this iPad. Uninstall MilkyWay4 in Sileo, and choose Aerial or Zetsu in %@.", MSBDWindowEngineSettingsPath()];   // (1.6.0: the picker is on the Windows & Multitasking page, common/SettingsRoot.h)
    }
    BOOL tested;
    if ([lib isEqualToString:@"Aerial"]) tested = MSBDEngineFileTested(@"Aerial", file);
    else tested = DMEngineBuildTested(lib);
    if ([forced isEqualToString:lib]) tested = NO;
    if (tested) return nil;
    *needed = YES;
    NSString *name = [lib isEqualToString:@"MilkyWay4"] ? @"MilkyWay4" : lib;
    NSString *want = [lib isEqualToString:@"Aerial"] ? @"Aerial 3.0 or 5.0" : ([lib isEqualToString:@"Zetsu"] ? @"Zetsu 1.6.6 or 1.6.2" : @"MilkyWay4 0.1.1");
    return [NSString stringWithFormat:@"%@ %@ hasn't been tested with MacStatusBar&Dock, so its windows won't get the Mac window features. Install %@ in Sileo, or choose another engine in %@.",
            name, version.length ? version : @"(this version)", want, MSBDWindowEngineSettingsPath()];
}
static UIWindow *gEngineWarningWindow;
static BOOL gEngineRespringAsk = NO;   // two engines loaded at start AND the root helper has just switched the extra one off (see DMTickBody)
static BOOL gEngineAskWaiting = NO;    // two engines loaded: waiting (up to 40 s) for the helper to say whether it changed anything
static BOOL gEngineAskNone = NO;       // no engine loaded at start although windowing is on (the helper may switch the default one on: asked the same way)
static BOOL gEngineAskSMBack = NO;     // Stage Manager picked and usable again, the stand-in engine still loaded (the helper switches it off: asked the same way)
static BOOL gEngineAskCC = NO;         // BigSurCenter loaded but another Control Center Style chosen, or chosen but not loaded (1.8.0, CCStyleSB.h: asked the same way)
static BOOL gEngineAskBanners = NO;    // Destra loaded but another Banner Style chosen, or chosen but not loaded (1.8.0, BannerStyleSB.h: asked the same way)
static unsigned gEngineAskWhat = 0;    // what the helper's answer switched of what this start found: 1 the engines, 2 BigSurCenter, 4 Destra (any of them: one question)
// The root helper (MacSettings' sshtoggled) is installed, so its answer will come: its executable is there, read from the file's own mode, not asked
// with access(X_OK) -- SpringBoard's sandbox answers that exec check with EPERM on 18.5 for the Charge Limit's job in the same folder (BatteryMenu.h
// DMBattChargeJob, 1.7.9), which here would leave the respring question unasked after the helper switched an engine on or off.
static BOOL DMEngineHelperInstalled(void) { struct stat st; return stat("/var/jb/usr/libexec/sshtoggled", &st) == 0 && S_ISREG(st.st_mode) && (st.st_mode & S_IXUSR); }
static void DMCheckEngineWarnings(void) {
    static BOOL done = NO; static CFTimeInterval started = 0;
    if (done || gEngineWarningWindow) return;
    if (!started) started = CACurrentMediaTime();
    if (CACurrentMediaTime() - started < 8.0 || !DMScreenOnAndUnlocked() || MSBDAlertLockedOrCovered()) return;   // (never shown over the Lock Screen or Notification Center)
    NSArray *acked = (__bridge_transfer NSArray *)CFPreferencesCopyValue(CFSTR("acknowledgedEngineWarnings"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (![acked isKindOfClass:[NSArray class]]) acked = @[];
    NSDictionary *packages = @{@"Aerial": @"jp.uzra.aerial", @"Zetsu": @"jp.dcsyhi.zetsu", @"MilkyWay4": @"jp.akusio.milkyway4"};
    static NSMutableDictionary<NSString *, NSString *> *versions = nil; static struct timespec statusTime;   // (dpkg's status file read once per change)
    struct stat st; struct timespec nowTime = stat("/var/jb/var/lib/dpkg/status", &st) == 0 ? st.st_mtimespec : (struct timespec){0, 0};
    if (!versions || nowTime.tv_sec != statusTime.tv_sec || nowTime.tv_nsec != statusTime.tv_nsec) { versions = [NSMutableDictionary dictionary]; statusTime = nowTime; }
    for (NSString *lib in @[@"Aerial", @"Zetsu", @"MilkyWay4"]) {
        if (access([NSString stringWithFormat:@"/var/jb/usr/lib/TweakInject/%@.dylib", lib].fileSystemRepresentation, F_OK) != 0) continue;   // (not installed: nothing to warn about, dpkg not read)
        if (!versions[lib]) versions[lib] = DMPackageVersion(packages[lib]) ?: @"";
        NSString *version = versions[lib];
        NSString *key = [NSString stringWithFormat:@"%@ %@", lib, version];
        BOOL needed = NO;
        NSString *text = DMEngineWarningText(lib, version, &needed);
        if (!needed || [acked containsObject:key]) continue;
        if (MSBDAlertBusy(nil)) return;   // (another alert of ours is up: this one waits its turn, AlertQueue.h)
        UIWindow *w = MSBDMakeAlertWindow(UIWindowLevelAlert + 10.0); DMSnapInvalidate();
        gEngineWarningWindow = w;
        UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"%@ Can't Be Used", [lib isEqualToString:@"MilkyWay4"] ? @"MilkyWay4" : lib] message:text preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:^(UIAlertAction *act) {
            NSArray *now = (__bridge_transfer NSArray *)CFPreferencesCopyValue(CFSTR("acknowledgedEngineWarnings"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            NSMutableArray *m = [now isKindOfClass:[NSArray class]] ? [now mutableCopy] : [NSMutableArray array];
            if (![m containsObject:key]) [m addObject:key];
            CFPreferencesSetValue(CFSTR("acknowledgedEngineWarnings"), (__bridge CFArrayRef)m, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            DMLog([NSString stringWithFormat:@"[enginewarn] %@: acknowledged", key]);
            gEngineWarningWindow.hidden = YES; gEngineWarningWindow = nil;   // (the next warning, if any, on a later tick)
        }]];
        [w.rootViewController presentViewController:a animated:YES completion:nil];
        MSBDAlertCloseOnLock(w, ^{   // (never over the Lock Screen: put away, and shown again after the unlock -- it was not acknowledged)
            if (gEngineWarningWindow == w) gEngineWarningWindow = nil;
            DMLog([NSString stringWithFormat:@"[enginewarn] %@: put away for the Lock Screen (again after the unlock)", key]);
        });
        DMLog([NSString stringWithFormat:@"[enginewarn] %@: shown (%@)", key, text]);
        return;
    }
    if (gEngineRespringAsk) {   // (two engines loaded at start; MacSettings' helper has just switched the extra one off in Choicy or iCleaner Pro)
        if (MSBDAlertBusy(nil)) return;   // (another alert of ours is up: this one waits its turn)
        gEngineRespringAsk = NO;
        UIWindow *w = MSBDMakeAlertWindow(UIWindowLevelAlert + 10.0); DMSnapInvalidate();
        gEngineWarningWindow = w;
        BOOL choicy = access("/var/jb/usr/lib/TweakInject/ChoicySB.dylib", F_OK) == 0 || access("/var/jb/usr/lib/TweakInject/Choicy.dylib", F_OK) == 0;
        BOOL smUnsupported = [gEnginePref isEqualToString:@"stagemanager"] && gSMCheckDone && !gSMCheckOK;   // (picked, but its self-check failed here)
        NSString *msg = gEngineAskSMBack ? [NSString stringWithFormat:@"Stage Manager can be the window engine on this iPadOS version now. The engine that stood in for it is switched off in %@; Stage Manager takes over after a respring.", choicy ? @"Choicy" : @"iCleaner Pro"]
                      : gEngineAskNone && DMWindowingEnabled() && smUnsupported ? [NSString stringWithFormat:@"Stage Manager can't be the window engine on this iPadOS version yet. The default engine is now switched on in %@ and loads after a respring.", choicy ? @"Choicy" : @"iCleaner Pro"]
                      : gEngineAskNone && DMWindowingEnabled() ? [NSString stringWithFormat:@"No window engine was loaded. The one to use is now switched on in %@ and loads after a respring.", choicy ? @"Choicy" : @"iCleaner Pro"]
                      : DMWindowingEnabled() ? [NSString stringWithFormat:@"More than one window engine loaded. The extra one is now switched off in %@ and stops loading after a respring.", choicy ? @"Choicy" : @"iCleaner Pro"]
                                             : [NSString stringWithFormat:@"Windowing is off, so the window engines are now switched off in %@ and stop loading after a respring.", choicy ? @"Choicy" : @"iCleaner Pro"];
        NSString *title = @"Respring to Finish Switching Engines";
        if (gEngineAskWhat & 2) {   // (BigSurCenter switched for the Control Center Style, 1.8.0: its own words; with the engines', one question)
            NSString *cc = DMCCStyleSwitchText(choicy ? @"Choicy" : @"iCleaner Pro");
            msg = gEngineAskWhat & 1 ? [NSString stringWithFormat:@"%@ %@", msg, cc] : cc;
            title = gEngineAskWhat & 1 ? @"Respring to Finish Switching" : @"Respring to Finish Switching Control Center";
        }
        if (gEngineAskWhat & 4) {   // (Destra switched for the Banner Style, 1.8.0: its own words; with the others', one question)
            NSString *bn = DMBannerStyleSwitchText(choicy ? @"Choicy" : @"iCleaner Pro");
            msg = gEngineAskWhat & 3 ? [NSString stringWithFormat:@"%@ %@", msg, bn] : bn;
            title = gEngineAskWhat & 3 ? @"Respring to Finish Switching" : @"Respring to Finish Switching Banners";
        }
        UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"Later" style:UIAlertActionStyleCancel handler:^(UIAlertAction *act) { gEngineWarningWindow.hidden = YES; gEngineWarningWindow = nil; }]];
        [a addAction:[UIAlertAction actionWithTitle:@"Respring" style:UIAlertActionStyleDefault handler:^(UIAlertAction *act) { gEngineWarningWindow.hidden = YES; gEngineWarningWindow = nil; DMRespringChecked(); }]];
        [w.rootViewController presentViewController:a animated:YES completion:nil];
        MSBDAlertCloseOnLock(w, ^{   // (its Respring button must never work over the Lock Screen: put away, and asked again after the unlock)
            if (gEngineWarningWindow == w) gEngineWarningWindow = nil;
            gEngineRespringAsk = YES;
            DMLog(@"[engine] respring question put away for the Lock Screen (asked again after the unlock)");
        });
        DMLog(gEngineAskWhat == 2 ? @"[ccstyle] BigSurCenter loaded the wrong way and the helper switched it: asked to respring"
              : gEngineAskWhat == 4 ? @"[bannerstyle] Destra loaded the wrong way and the helper switched it: asked to respring"
              : gEngineAskNone ? @"[engine] no engine loaded and the helper switched one on: asked to respring" : @"[engine] two engines loaded and the helper switched one off: asked to respring");
        return;
    }
    if (gEngineAskWaiting && CACurrentMediaTime() - started < 40.0) return;   // (the helper's answer may still come)
    done = YES;
}
// ===== end legacy window engines =====

// ==== the trampolines the rest of MacStatusBarCore calls (MSBDLegacyEngines.h) =====================================================
#if DEBUG
MSBD_INTERNAL UIPanGestureRecognizer *MSBDLeg_DMA5AerialDrag(UIView *stage) { return DMA5AerialDrag(stage); }
#endif
MSBD_INTERNAL UIView *MSBDLeg_DMA5ComingBackTop(void) { return DMA5ComingBackTop(); }
MSBD_INTERNAL CGPoint *MSBDLeg_DMA5CornerOffsetAt(UIView *stage) { return DMA5CornerOffsetAt(stage); }
#if DEBUG
MSBD_INTERNAL void MSBDLeg_DMA5CornersInfo(void) { DMA5CornersInfo(); }
#endif
MSBD_INTERNAL BOOL MSBDLeg_DMA5DragAllowedAt(UIView *stage, CGPoint p) { return DMA5DragAllowedAt(stage, p); }
MSBD_INTERNAL void MSBDLeg_DMA5HoldStageAt(UIView *stage, CGRect target, CFTimeInterval until) { DMA5HoldStageAt(stage, target, until); }
MSBD_INTERNAL BOOL MSBDLeg_DMA5MacGeometry(void) { return DMA5MacGeometry(); }
MSBD_INTERNAL void MSBDLeg_DMA5NoteProvisionalPlace(UIView *stage, CGRect placed) { DMA5NoteProvisionalPlace(stage, placed); }
MSBD_INTERNAL id MSBDLeg_DMA5PicCompletion(id scene, id settings, id completion) { return DMA5PicCompletion(scene, settings, completion); }
#if DEBUG
MSBD_INTERNAL void MSBDLeg_DMA5PictureLeakTest(UIView *stage) { DMA5PictureLeakTest(stage); }
#endif
MSBD_INTERNAL CGRect *MSBDLeg_DMA5ResizeStartAt(UIView *stage) { return DMA5ResizeStartAt(stage); }
MSBD_INTERNAL CGRect MSBDLeg_DMA5StageFromWindow(CGRect r) { return DMA5StageFromWindow(r); }
MSBD_INTERNAL void MSBDLeg_DMA5SyncHostMaskBy(UIView *stage, const char *by) { DMA5SyncHostMaskBy(stage, by); }
#if DEBUG
MSBD_INTERNAL void MSBDLeg_DMA5WakeTraceStart(NSString *why) { DMA5WakeTraceStart(why); }
#endif
MSBD_INTERNAL CGRect MSBDLeg_DMA5WindowFromStage(CGRect f) { return DMA5WindowFromStage(f); }
MSBD_INTERNAL SBApplication *MSBDLeg_DMActiveApp(void) { return DMActiveAppForParts(); }   // (291c: the launch name and the Stage Manager Home rule)
MSBD_INTERNAL void MSBDLeg_DMAerial30NoteDown(UIView *stage, UITouch *touch) { DMAerial30NoteDown(stage, touch); }
MSBD_INTERNAL void MSBDLeg_DMAerial5GiveBackPrefs(NSString *why) { DMAerial5GiveBackPrefs(why); }
MSBD_INTERNAL void MSBDLeg_DMAerial5Lights(void) { DMAerial5Lights(); }
MSBD_INTERNAL void MSBDLeg_DMAerial5PrefsWatch(void) { DMAerial5PrefsWatch(); }
MSBD_INTERNAL void MSBDLeg_DMAerial5StartFrameWatcher(void) { DMAerial5StartFrameWatcher(); }
MSBD_INTERNAL void MSBDLeg_DMAerial5SwallowPrefs(NSString *why) { DMAerial5SwallowPrefs(why); }
MSBD_INTERNAL void MSBDLeg_DMAerial5Watch(void) { DMAerial5Watch(); }
MSBD_INTERNAL BOOL MSBDLeg_DMAerialInstalled(void) { return DMAerialInstalled(); }
MSBD_INTERNAL void MSBDLeg_DMAerialMarkWorking(void) { DMAerialMarkWorking(); }
MSBD_INTERNAL BOOL MSBDLeg_DMAerialStageLocked(UIView *stage) { return DMAerialStageLocked(stage); }
MSBD_INTERNAL BOOL MSBDLeg_DMAerialToggleOn(void) { return DMAerialToggleOn(); }
MSBD_INTERNAL void MSBDLeg_DMAerialTrigger(NSString *bundleID, CGRect frame) { DMAerialTrigger(bundleID, frame); }
MSBD_INTERNAL UIWindow *MSBDLeg_DMAerialWindow(void) { return DMAerialWindow(); }
MSBD_INTERNAL CGRect MSBDLeg_DMAerialOpeningFor(NSString *bundleID, CGRect usable) { return DMAerialOpeningFor(bundleID, usable); }
MSBD_INTERNAL void MSBDLeg_DMAppExitPlacesTick(void) { DMAppExitPlacesTick(); }
MSBD_INTERNAL BOOL MSBDLeg_DMAppJustExited(NSString *b) { return DMAppJustExited(b); }
MSBD_INTERNAL void MSBDLeg_DMInstallAppExitForget(void) { DMInstallAppExitForget(); }
MSBD_INTERNAL __typeof__(gAppExitedAt) *MSBDLeg_gAppExitedAt_ref(void) { return &gAppExitedAt; }
MSBD_INTERNAL void MSBDLeg_DMApplyGroupSlots(UIView *fresh) { DMApplyGroupSlots(fresh); }
MSBD_INTERNAL void MSBDLeg_DMApplySideChoice(UIView *stage, NSString *newBundle, NSString *leftBundle, NSString *rightBundle, NSString *side) { DMApplySideChoice(stage, newBundle, leftBundle, rightBundle, side); }
MSBD_INTERNAL void MSBDLeg_DMApplyWindowLevel(void) { DMApplyWindowLevel(); }
MSBD_INTERNAL BOOL MSBDLeg_DMBeingSwitchedOff(void) { return DMBeingSwitchedOff(); }
MSBD_INTERNAL BOOL MSBDLeg_DMBringFullScreenAppForward(NSString *bundleID) { return DMBringFullScreenAppForward(bundleID); }
MSBD_INTERNAL void MSBDLeg_DMCheckEngineWarnings(void) { DMCheckEngineWarnings(); }
MSBD_INTERNAL void MSBDLeg_DMCollectStages(UIView *v, int depth, NSMutableArray *out) { DMCollectStages(v, depth, out); }
MSBD_INTERNAL CGFloat MSBDLeg_DMDesiredWindowLevel(void) { return DMDesiredWindowLevel(); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDLeg_DMDockIconMenuOpen(void) { return DMDockIconMenuOpen(); }
#endif
MSBD_INTERNAL CGRect MSBDLeg_DMDockTargetFor(NSString *bundle, NSString **what) { return DMDockTargetFor(bundle, what); }
MSBD_INTERNAL BOOL MSBDLeg_DMEngineHelperInstalled(void) { return DMEngineHelperInstalled(); }
MSBD_INTERNAL void MSBDLeg_DMEnginePrefsGiveBack(NSString *engineTag, NSString *why) { DMEnginePrefsGiveBack(engineTag, why); }
MSBD_INTERNAL void MSBDLeg_DMEnginePrefsWatch(void) { DMEnginePrefsWatch(); }
MSBD_INTERNAL void MSBDLeg_DMEngineStyleWatch(void) { DMEngineStyleWatch(); }
#if DEBUG
MSBD_INTERNAL NSString *MSBDLeg_DMEngineWarningText(NSString *lib, NSString *version, BOOL *needed) { return DMEngineWarningText(lib, version, needed); }
#endif
MSBD_INTERNAL CGSize MSBDLeg_DMEngineWindowMin(void) { return DMEngineWindowMin(); }
MSBD_INTERNAL BOOL MSBDLeg_DMEnlargeNewWindow(UIView *window) { return DMEnlargeNewWindow(window); }
MSBD_INTERNAL void MSBDLeg_DMFitForgetFullScreenTile(NSString *bundleID, NSString *why) { DMFitForgetFullScreenTile(bundleID, why); }
MSBD_INTERNAL void MSBDLeg_DMFitForgetFullScreenWayBack(NSString *bundleID, NSString *why) { DMFitForgetFullScreenWayBack(bundleID, why); }
MSBD_INTERNAL void MSBDLeg_DMFitFullScreenBackFree(NSString *bundleID) { DMFitFullScreenBackFree(bundleID); }
MSBD_INTERNAL BOOL MSBDLeg_DMFitOpensBesideMinimized(UIView *stage, NSString *me, NSMutableArray<NSString *> *group, NSArray<NSString *> *loose) { return DMFitOpensBesideMinimized(stage, me, group, loose); }
MSBD_INTERNAL void MSBDLeg_DMFitRejoinAfterFullScreen(NSString *bundleID) { DMFitRejoinAfterFullScreen(bundleID); }
MSBD_INTERNAL void MSBDLeg_DMFitShownAgain(NSString *bundleID) { DMFitShownAgain(bundleID); }
#if DEBUG
MSBD_INTERNAL void MSBDLeg_DMFitWindowContent(UIView *window, BOOL swapForLandscape) { DMFitWindowContent(window, swapForLandscape); }
#endif
#if DEBUG
MSBD_INTERNAL id MSBDLeg_DMFloatingDockController(void) { return DMFloatingDockController(); }
#endif
MSBD_INTERNAL SBApplication *MSBDLeg_DMForceQuitTargetApp(void) { return DMForceQuitTargetApp(); }
MSBD_INTERNAL BOOL MSBDLeg_DMFullScreenAppInFront(void) { return DMFullScreenAppInFront(); }
MSBD_INTERNAL BOOL MSBDLeg_DMFullScreenAppTyping(void) { return DMFullScreenAppTyping(); }
MSBD_INTERNAL void MSBDLeg_DMHomeFolderMovedOn(NSString *what) { DMHomeFolderMovedOn(what); }
MSBD_INTERNAL BOOL MSBDLeg_DMHomeFolderOpenNow(void) { return DMHomeFolderOpenNow(); }
MSBD_INTERNAL BOOL MSBDLeg_DMHomeFolderShowing(void) { return DMHomeFolderShowing(); }
MSBD_INTERNAL BOOL MSBDLeg_DMIconMenuOpen(void) { return DMIconMenuOpen(); }
MSBD_INTERNAL NSString *MSBDLeg_DMIconViewApp(id iconView) { return DMIconViewApp(iconView); }
MSBD_INTERNAL void MSBDLeg_DMInitSwitcherLog(void) { DMInitSwitcherLog(); }
MSBD_INTERNAL void MSBDLeg_DMInstallIconMenuFilter(void) { DMInstallIconMenuFilter(); }
MSBD_INTERNAL BOOL MSBDLeg_DMIsZetsuWindow(id v) { return DMIsZetsuWindow(v); }
MSBD_INTERNAL void MSBDLeg_DMLibraryTransitionInstall(void) { DMLibraryTransitionInstall(); }
MSBD_INTERNAL BOOL MSBDLeg_DMLibraryVisible(void) { return DMLibraryVisible(); }
MSBD_INTERNAL void MSBDLeg_DMMilkyWayAskFrame(NSString *bundleID, CGRect frame) { DMMilkyWayAskFrame(bundleID, frame); }
MSBD_INTERNAL void MSBDLeg_DMMilkyWayHoldPrefs(NSString *why) { DMMilkyWayHoldPrefs(why); }
MSBD_INTERNAL UIWindow *MSBDLeg_DMMilkyWayLayer(void) { return DMMilkyWayLayer(); }
MSBD_INTERNAL void MSBDLeg_DMMilkyWayToFullScreen(AXWindowView *window, NSString *bundleID, id sender) { DMMilkyWayToFullScreen(window, bundleID, sender); }
MSBD_INTERNAL NSUInteger MSBDLeg_DMMilkyWayWindowCount(void) { return DMMilkyWayWindowCount(); }
MSBD_INTERNAL void MSBDLeg_DMMinimizeStage(UIView *stage) { DMMinimizeStage(stage); }
MSBD_INTERNAL void MSBDLeg_DMMinimizeWindow(UIView *window) { DMMinimizeWindow(window); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDLeg_DMOpensAtOwnPlace(NSString *bundleID) { return DMOpensAtOwnPlace(bundleID); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDLeg_DMRecordDockRecents(double seconds) { DMRecordDockRecents(seconds); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDLeg_DMRecordStages(double seconds) { DMRecordStages(seconds); }
#endif
MSBD_INTERNAL void MSBDLeg_DMRestoreAnimate(UIView *window) { DMRestoreAnimate(window); }
MSBD_INTERNAL void MSBDLeg_DMRestoreStage(UIView *stage) { DMRestoreStage(stage); }
MSBD_INTERNAL NSDictionary<NSString *, NSString *> *MSBDLeg_DMSMLayoutsNow(void) { return DMSMLayoutsNow(); }
MSBD_INTERNAL void MSBDLeg_DMSMRoomWaitLift(void) { DMSMRoomWaitLift(); }
MSBD_INTERNAL NSDictionary<NSString *, NSString *> *MSBDLeg_DMSMRoomWaitMerged(NSDictionary<NSString *, NSString *> *notes) { return DMSMRoomWaitMerged(notes); }
MSBD_INTERNAL NSString *MSBDLeg_DMSMShapeKey(CGSize s) { return DMSMShapeKey(s); }
MSBD_INTERNAL BOOL MSBDLeg_DMSMSpotlightHolds(void) { return DMSMSpotlightHolds(); }
MSBD_INTERNAL void MSBDLeg_DMSMTurnForget(NSSet<NSString *> *keys, NSString *why) { DMSMTurnForget(keys, why); }
MSBD_INTERNAL void MSBDLeg_DMSMTurnForgetOpening(NSString *opening) { DMSMTurnForgetOpening(opening); }
MSBD_INTERNAL NSMutableDictionary<NSString *, NSString *> *MSBDLeg_DMSMTurnLayouts(void) { return DMSMTurnLayouts(); }
MSBD_INTERNAL void MSBDLeg_DMSMWatchTurn(void) { DMSMWatchTurn(); }
MSBD_INTERNAL NSSet<NSString *> *MSBDLeg_DMSMWindowKeysIn(NSArray *stages) { return DMSMWindowKeysIn(stages); }
MSBD_INTERNAL void MSBDLeg_DMShowMilkyWayVeil(UIView *window) { DMShowMilkyWayVeil(window); }
MSBD_INTERNAL void MSBDLeg_DMShrinkCoverInto(UIView *window) { DMShrinkCoverInto(window); }
MSBD_INTERNAL CGRect MSBDLeg_DMSideChoiceFrame(NSString *newBundle, NSString *leftBundle, NSString *rightBundle, NSString *side) { return DMSideChoiceFrame(newBundle, leftBundle, rightBundle, side); }
MSBD_INTERNAL CGFloat MSBDLeg_DMSpringBoardDockHeight(void) { return DMSpringBoardDockHeight(); }
MSBD_INTERNAL UIView *MSBDLeg_DMStageInnerView(UIView *stage) { return DMStageInnerView(stage); }
MSBD_INTERNAL void MSBDLeg_DMStageLightAction(UIView *stage, NSInteger which) { DMStageLightAction(stage, which); }
MSBD_INTERNAL BOOL MSBDLeg_DMStageStillZooming(UIView *stage) { return DMStageStillZooming(stage); }
MSBD_INTERNAL BOOL MSBDLeg_DMSurfaceWindowForApp(NSString *bundleID) { return DMSurfaceWindowForApp(bundleID); }
MSBD_INTERNAL BOOL MSBDLeg_DMThirdWindowSides(NSString *bundleID, NSString **leftOut, NSString **rightOut) { return DMThirdWindowSides(bundleID, leftOut, rightOut); }
MSBD_INTERNAL void MSBDLeg_DMUpdateFocusCatchers(void) { DMUpdateFocusCatchers(); }
MSBD_INTERNAL NSUInteger MSBDLeg_DMVisibleWindowCount(void) { return DMVisibleWindowCount(); }
#if DEBUG
MSBD_INTERNAL void MSBDLeg_DMWatchBrightness(double seconds) { DMWatchBrightness(seconds); }
#endif
MSBD_INTERNAL void MSBDLeg_DMWatchDockChanges(void) { DMWatchDockChanges(); }
MSBD_INTERNAL void MSBDLeg_DMWatchFitToggle(void) { DMWatchFitToggle(); }
MSBD_INTERNAL void MSBDLeg_DMWatchSofaScore(void) { DMWatchSofaScore(); }
#if DEBUG
MSBD_INTERNAL void MSBDLeg_DMWatchWhite(double seconds) { DMWatchWhite(seconds); }
#endif
MSBD_INTERNAL void MSBDLeg_DMWatchZetsu(void) { DMWatchZetsu(); }
MSBD_INTERNAL UIWindow *MSBDLeg_DMWindowLayer(void) { return DMWindowLayer(); }
MSBD_INTERNAL BOOL MSBDLeg_DMWindowMinimized(UIView *window) { return DMWindowMinimized(window); }
MSBD_INTERNAL NSArray<UIWindow *> *MSBDLeg_DMZetsuAllWindows(void) { return DMZetsuAllWindows(); }
MSBD_INTERNAL void MSBDLeg_DMZetsuApplyLevels(void) { DMZetsuApplyLevels(); }
MSBD_INTERNAL void MSBDLeg_DMZetsuAskFrame(NSString *bundleID, CGRect frame) { DMZetsuAskFrame(bundleID, frame); }
MSBD_INTERNAL BOOL MSBDLeg_DMZetsuCannotHost(NSString *bundleID) { return DMZetsuCannotHost(bundleID); }
MSBD_INTERNAL void MSBDLeg_DMZetsuClose(UIWindow *w) { DMZetsuClose(w); }
MSBD_INTERNAL id MSBDLeg_DMZetsuController(UIWindow *w) { return DMZetsuController(w); }
#if DEBUG
MSBD_INTERNAL NSString *MSBDLeg_DMZetsuDescribe(UIWindow *w) { return DMZetsuDescribe(w); }
#endif
MSBD_INTERNAL void MSBDLeg_DMZetsuFixScale(UIWindow *w) { DMZetsuFixScale(w); }
MSBD_INTERNAL void MSBDLeg_DMZetsuHoldPrefs(NSString *why) { DMZetsuHoldPrefs(why); }
MSBD_INTERNAL BOOL MSBDLeg_DMZetsuInstalled(void) { return DMZetsuInstalled(); }
#if DEBUG
MSBD_INTERNAL void MSBDLeg_DMZetsuKeyboardOut(NSString *why) { DMZetsuKeyboardOut(why); }
#endif
MSBD_INTERNAL void MSBDLeg_DMZetsuLaunch(NSString *bundleID) { DMZetsuLaunch(bundleID); }
MSBD_INTERNAL void MSBDLeg_DMZetsuMove(UIWindow *w, CGRect target, BOOL animated, void (^done)(void)) { DMZetsuMove(w, target, animated, done); }
MSBD_INTERNAL NSArray<UIWindow *> *MSBDLeg_DMZetsuOrdered(void) { return DMZetsuOrdered(); }
MSBD_INTERNAL void MSBDLeg_DMZetsuRaise(UIWindow *w) { DMZetsuRaise(w); }
MSBD_INTERNAL void MSBDLeg_DMZetsuSurface(UIWindow *w) { DMZetsuSurface(w); }
MSBD_INTERNAL void MSBDLeg_DMZetsuTap(UIWindow *w) { DMZetsuTap(w); }
MSBD_INTERNAL NSString *MSBDLeg_DMZetsuWindowBundle(UIWindow *w) { return DMZetsuWindowBundle(w); }
MSBD_INTERNAL UIWindow *MSBDLeg_DMZetsuWindowFor(NSString *bundleID) { return DMZetsuWindowFor(bundleID); }
MSBD_INTERNAL BOOL MSBDLeg_DMZetsuWindowOnItsWay(NSString *bundleID) { return DMZetsuWindowOnItsWay(bundleID); }
MSBD_INTERNAL NSArray<UIWindow *> *MSBDLeg_DMZetsuWindows(void) { return DMZetsuWindows(); }
#if DEBUG
MSBD_INTERNAL __typeof__(gA5FrameLink) *MSBDLeg_gA5FrameLink_ref(void) { return &gA5FrameLink; }
#endif
MSBD_INTERNAL __typeof__(gA5Insets) *MSBDLeg_gA5Insets_ref(void) { return &gA5Insets; }
MSBD_INTERNAL __typeof__(gA5PicStages) *MSBDLeg_gA5PicStages_ref(void) { return &gA5PicStages; }
#if DEBUG
MSBD_INTERNAL __typeof__(gA5StageCache) *MSBDLeg_gA5StageCache_ref(void) { return &gA5StageCache; }
#endif
MSBD_INTERNAL __typeof__(gAerialNotWorking) *MSBDLeg_gAerialNotWorking_ref(void) { return &gAerialNotWorking; }
MSBD_INTERNAL __typeof__(gAerialNotePending) *MSBDLeg_gAerialNotePending_ref(void) { return &gAerialNotePending; }
MSBD_INTERNAL __typeof__(gAerialSeenWindow) *MSBDLeg_gAerialSeenWindow_ref(void) { return &gAerialSeenWindow; }
MSBD_INTERNAL __typeof__(gBarOverHidingApp) *MSBDLeg_gBarOverHidingApp_ref(void) { return &gBarOverHidingApp; }
MSBD_INTERNAL __typeof__(gCtxAskedAt) *MSBDLeg_gCtxAskedAt_ref(void) { return &gCtxAskedAt; }
MSBD_INTERNAL __typeof__(gDMDockGen) *MSBDLeg_gDMDockGen_ref(void) { return &gDMDockGen; }
MSBD_INTERNAL __typeof__(gDMDockPlaceGen) *MSBDLeg_gDMDockPlaceGen_ref(void) { return &gDMDockPlaceGen; }
MSBD_INTERNAL __typeof__(gDockMenuOpen) *MSBDLeg_gDockMenuOpen_ref(void) { return &gDockMenuOpen; }
MSBD_INTERNAL __typeof__(gDockMenuWindow) *MSBDLeg_gDockMenuWindow_ref(void) { return &gDockMenuWindow; }
MSBD_INTERNAL __typeof__(gEngineAskBanners) *MSBDLeg_gEngineAskBanners_ref(void) { return &gEngineAskBanners; }
MSBD_INTERNAL __typeof__(gEngineAskCC) *MSBDLeg_gEngineAskCC_ref(void) { return &gEngineAskCC; }
MSBD_INTERNAL __typeof__(gEngineAskNone) *MSBDLeg_gEngineAskNone_ref(void) { return &gEngineAskNone; }
MSBD_INTERNAL __typeof__(gEngineAskSMBack) *MSBDLeg_gEngineAskSMBack_ref(void) { return &gEngineAskSMBack; }
MSBD_INTERNAL __typeof__(gEngineAskWaiting) *MSBDLeg_gEngineAskWaiting_ref(void) { return &gEngineAskWaiting; }
MSBD_INTERNAL __typeof__(gEngineAskWhat) *MSBDLeg_gEngineAskWhat_ref(void) { return &gEngineAskWhat; }
MSBD_INTERNAL __typeof__(gEngineRespringAsk) *MSBDLeg_gEngineRespringAsk_ref(void) { return &gEngineRespringAsk; }
MSBD_INTERNAL __typeof__(gEngineWarningWindow) *MSBDLeg_gEngineWarningWindow_ref(void) { return &gEngineWarningWindow; }
MSBD_INTERNAL __typeof__(gEnvMode) *MSBDLeg_gEnvMode_ref(void) { return &gEnvMode; }
MSBD_INTERNAL __typeof__(gFSFitBundle) *MSBDLeg_gFSFitBundle_ref(void) { return &gFSFitBundle; }
#if DEBUG
MSBD_INTERNAL __typeof__(gFSFitGroup) *MSBDLeg_gFSFitGroup_ref(void) { return &gFSFitGroup; }
#endif
MSBD_INTERNAL __typeof__(gFSFitLeft) *MSBDLeg_gFSFitLeft_ref(void) { return &gFSFitLeft; }
MSBD_INTERNAL __typeof__(gFlexResize) *MSBDLeg_gFlexResize_ref(void) { return &gFlexResize; }
MSBD_INTERNAL __typeof__(gForceFullScreenLaunch) *MSBDLeg_gForceFullScreenLaunch_ref(void) { return &gForceFullScreenLaunch; }
MSBD_INTERNAL __typeof__(gFullScreenActivatedBundle) *MSBDLeg_gFullScreenActivatedBundle_ref(void) { return &gFullScreenActivatedBundle; }
MSBD_INTERNAL __typeof__(gFullScreenRaised) *MSBDLeg_gFullScreenRaised_ref(void) { return &gFullScreenRaised; }
MSBD_INTERNAL __typeof__(gHomeFolder) *MSBDLeg_gHomeFolder_ref(void) { return &gHomeFolder; }
MSBD_INTERNAL __typeof__(gHomeMenuOpen) *MSBDLeg_gHomeMenuOpen_ref(void) { return &gHomeMenuOpen; }
MSBD_INTERNAL __typeof__(gIconTapLaunch) *MSBDLeg_gIconTapLaunch_ref(void) { return &gIconTapLaunch; }
MSBD_INTERNAL __typeof__(gLibraryDismissing) *MSBDLeg_gLibraryDismissing_ref(void) { return &gLibraryDismissing; }
MSBD_INTERNAL __typeof__(gLibraryDismissingAt) *MSBDLeg_gLibraryDismissingAt_ref(void) { return &gLibraryDismissingAt; }
MSBD_INTERNAL __typeof__(gLibraryFadeIn) *MSBDLeg_gLibraryFadeIn_ref(void) { return &gLibraryFadeIn; }
MSBD_INTERNAL __typeof__(gLibraryFadeOut) *MSBDLeg_gLibraryFadeOut_ref(void) { return &gLibraryFadeOut; }
MSBD_INTERNAL __typeof__(gMSWAwayCount) *MSBDLeg_gMSWAwayCount_ref(void) { return &gMSWAwayCount; }
MSBD_INTERNAL __typeof__(gNextSceneFrameDone) *MSBDLeg_gNextSceneFrameDone_ref(void) { return &gNextSceneFrameDone; }
MSBD_INTERNAL __typeof__(gPendingWindowFrame) *MSBDLeg_gPendingWindowFrame_ref(void) { return &gPendingWindowFrame; }
MSBD_INTERNAL __typeof__(gPreSide) *MSBDLeg_gPreSide_ref(void) { return &gPreSide; }
MSBD_INTERNAL __typeof__(gPreSideBundle) *MSBDLeg_gPreSideBundle_ref(void) { return &gPreSideBundle; }
MSBD_INTERNAL __typeof__(gPreSideFrame) *MSBDLeg_gPreSideFrame_ref(void) { return &gPreSideFrame; }
MSBD_INTERNAL __typeof__(gPreSideUntil) *MSBDLeg_gPreSideUntil_ref(void) { return &gPreSideUntil; }
MSBD_INTERNAL __typeof__(gSMTurnAt) *MSBDLeg_gSMTurnAt_ref(void) { return &gSMTurnAt; }
MSBD_INTERNAL __typeof__(gSMTurnFrames) *MSBDLeg_gSMTurnFrames_ref(void) { return &gSMTurnFrames; }
#if DEBUG
MSBD_INTERNAL __typeof__(gSMTurnLayout) *MSBDLeg_gSMTurnLayout_ref(void) { return &gSMTurnLayout; }
#endif
MSBD_INTERNAL __typeof__(gSMTurnLayoutWritten) *MSBDLeg_gSMTurnLayoutWritten_ref(void) { return &gSMTurnLayoutWritten; }
MSBD_INTERNAL __typeof__(gSMTurnPlaced) *MSBDLeg_gSMTurnPlaced_ref(void) { return &gSMTurnPlaced; }
MSBD_INTERNAL __typeof__(gSMTurnStartSettled) *MSBDLeg_gSMTurnStartSettled_ref(void) { return &gSMTurnStartSettled; }
MSBD_INTERNAL __typeof__(gSMTurns) *MSBDLeg_gSMTurns_ref(void) { return &gSMTurns; }
MSBD_INTERNAL __typeof__(gSceneFullOrientation) *MSBDLeg_gSceneFullOrientation_ref(void) { return &gSceneFullOrientation; }
MSBD_INTERNAL __typeof__(gSoftKeyboardH) *MSBDLeg_gSoftKeyboardH_ref(void) { return &gSoftKeyboardH; }
MSBD_INTERNAL __typeof__(gStageFrameBypass) *MSBDLeg_gStageFrameBypass_ref(void) { return &gStageFrameBypass; }
MSBD_INTERNAL __typeof__(gStatusLightsDotY) *MSBDLeg_gStatusLightsDotY_ref(void) { return &gStatusLightsDotY; }
MSBD_INTERNAL __typeof__(gStatusLightsFrame) *MSBDLeg_gStatusLightsFrame_ref(void) { return &gStatusLightsFrame; }
MSBD_INTERNAL __typeof__(gStatusLightsTime) *MSBDLeg_gStatusLightsTime_ref(void) { return &gStatusLightsTime; }
MSBD_INTERNAL __typeof__(gSwitcherEventAt) *MSBDLeg_gSwitcherEventAt_ref(void) { return &gSwitcherEventAt; }
MSBD_INTERNAL __typeof__(gWindowsBehindApps) *MSBDLeg_gWindowsBehindApps_ref(void) { return &gWindowsBehindApps; }
MSBD_INTERNAL __typeof__(gWindowsHiddenForLibrary) *MSBDLeg_gWindowsHiddenForLibrary_ref(void) { return &gWindowsHiddenForLibrary; }
MSBD_INTERNAL __typeof__(gWindowsPinnedForward) *MSBDLeg_gWindowsPinnedForward_ref(void) { return &gWindowsPinnedForward; }
#if DEBUG
MSBD_INTERNAL __typeof__(gZetsuClosed) *MSBDLeg_gZetsuClosed_ref(void) { return &gZetsuClosed; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gZetsuOrder) *MSBDLeg_gZetsuOrder_ref(void) { return &gZetsuOrder; }
#endif
MSBD_INTERNAL __typeof__(gZetsuReopenedAt) *MSBDLeg_gZetsuReopenedAt_ref(void) { return &gZetsuReopenedAt; }
MSBD_INTERNAL __typeof__(kA5BornKey) *MSBDLeg_kA5BornKey_ref(void) { return &kA5BornKey; }
MSBD_INTERNAL __typeof__(kA5EntranceTargetKey) *MSBDLeg_kA5EntranceTargetKey_ref(void) { return &kA5EntranceTargetKey; }
MSBD_INTERNAL __typeof__(kA5MinWatchedKey) *MSBDLeg_kA5MinWatchedKey_ref(void) { return &kA5MinWatchedKey; }
MSBD_INTERNAL __typeof__(kFitSizeKey) *MSBDLeg_kFitSizeKey_ref(void) { return &kFitSizeKey; }
MSBD_INTERNAL __typeof__(kMSWAwayKey) *MSBDLeg_kMSWAwayKey_ref(void) { return &kMSWAwayKey; }
MSBD_INTERNAL __typeof__(kMilkyWayBackLevel) *MSBDLeg_kMilkyWayBackLevel_ref(void) { return &kMilkyWayBackLevel; }
MSBD_INTERNAL __typeof__(kMinimizedKey) *MSBDLeg_kMinimizedKey_ref(void) { return &kMinimizedKey; }
MSBD_INTERNAL __typeof__(kStageBarHeight) *MSBDLeg_kStageBarHeight_ref(void) { return &kStageBarHeight; }
MSBD_INTERNAL __typeof__(kStageCascadedKey) *MSBDLeg_kStageCascadedKey_ref(void) { return &kStageCascadedKey; }
MSBD_INTERNAL __typeof__(kStageClosingKey) *MSBDLeg_kStageClosingKey_ref(void) { return &kStageClosingKey; }
MSBD_INTERNAL __typeof__(kStageEnteringKey) *MSBDLeg_kStageEnteringKey_ref(void) { return &kStageEnteringKey; }
MSBD_INTERNAL __typeof__(kStageGoingFullKey) *MSBDLeg_kStageGoingFullKey_ref(void) { return &kStageGoingFullKey; }
MSBD_INTERNAL __typeof__(kStageGripBLKey) *MSBDLeg_kStageGripBLKey_ref(void) { return &kStageGripBLKey; }
MSBD_INTERNAL __typeof__(kStageGripBRKey) *MSBDLeg_kStageGripBRKey_ref(void) { return &kStageGripBRKey; }
MSBD_INTERNAL __typeof__(kStageHiddenKey) *MSBDLeg_kStageHiddenKey_ref(void) { return &kStageHiddenKey; }
MSBD_INTERNAL __typeof__(kStageIntentKey) *MSBDLeg_kStageIntentKey_ref(void) { return &kStageIntentKey; }
MSBD_INTERNAL __typeof__(kStageLightsKey) *MSBDLeg_kStageLightsKey_ref(void) { return &kStageLightsKey; }
MSBD_INTERNAL __typeof__(kZetsuAdoptTimeKey) *MSBDLeg_kZetsuAdoptTimeKey_ref(void) { return &kZetsuAdoptTimeKey; }
MSBD_INTERNAL __typeof__(kZetsuAdoptedKey) *MSBDLeg_kZetsuAdoptedKey_ref(void) { return &kZetsuAdoptedKey; }
MSBD_INTERNAL __typeof__(kZetsuBarStartKey) *MSBDLeg_kZetsuBarStartKey_ref(void) { return &kZetsuBarStartKey; }
MSBD_INTERNAL __typeof__(kZetsuFrontLevel) *MSBDLeg_kZetsuFrontLevel_ref(void) { return &kZetsuFrontLevel; }
MSBD_INTERNAL __typeof__(kZetsuGripLKey) *MSBDLeg_kZetsuGripLKey_ref(void) { return &kZetsuGripLKey; }
MSBD_INTERNAL __typeof__(kZetsuGripRKey) *MSBDLeg_kZetsuGripRKey_ref(void) { return &kZetsuGripRKey; }
MSBD_INTERNAL __typeof__(kZetsuLevelKey) *MSBDLeg_kZetsuLevelKey_ref(void) { return &kZetsuLevelKey; }
#if DEBUG
MSBD_INTERNAL __typeof__(kZetsuLightsKey) *MSBDLeg_kZetsuLightsKey_ref(void) { return &kZetsuLightsKey; }
#endif
MSBD_INTERNAL __typeof__(kZetsuLockPillKey) *MSBDLeg_kZetsuLockPillKey_ref(void) { return &kZetsuLockPillKey; }
#if DEBUG
MSBD_INTERNAL __typeof__(o_ZGAddBlock) *MSBDLeg_o_ZGAddBlock_ref(void) { return &o_ZGAddBlock; }
#endif
#if DEBUG
MSBD_INTERNAL NSHashTable * __strong *MSBDLeg_gMSBDZetsuHosts_ref(void) { return &gMSBDZetsuHosts; }
#endif
