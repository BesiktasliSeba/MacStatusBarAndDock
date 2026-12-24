// MSBDLegacyEngines.h -- the Legacy Window Engines (Aerial 3/5, Zetsu, MilkyWay4) module's interface to MacStatusBarCore (Wave 2 M09: MSBDLegacyEngines.x).
// Each module function or static the core uses is reached through a hidden trampoline (MSBDLeg_<name>, at the end of MSBDLegacyEngines.x);
// in the core TU the macros below preserve the moved code's exact names.
#pragma once
#include "../common/CrossPartAPI.h"
#include "../common/HomeFolderRule.h"

#ifdef MSBD_CORE_MONOLITH_TU
static const CGFloat kBelowDockLevel = 24.0;
#endif
@class AXPassthroughWindow, AXWindowView, DMA5GripBox, DMStageLights, DMWeakTouchBox, DMZetsuClosedWindow, SBWorkspaceApplicationSceneTransitionContext;

MSBD_INTERNAL void DMTryHookAerial(int attempt);
MSBD_INTERNAL void DMTryHookMilkyWay(int attempt);
MSBD_INTERNAL void DMTryHookZetsu(int attempt);
#if DEBUG
MSBD_INTERNAL NSHashTable * __strong *MSBDLeg_gMSBDZetsuHosts_ref(void);
#endif
#if DEBUG
MSBD_INTERNAL UIPanGestureRecognizer *MSBDLeg_DMA5AerialDrag(UIView *stage);
#endif
MSBD_INTERNAL UIView *MSBDLeg_DMA5ComingBackTop(void);
MSBD_INTERNAL CGPoint *MSBDLeg_DMA5CornerOffsetAt(UIView *stage);
#if DEBUG
MSBD_INTERNAL void MSBDLeg_DMA5CornersInfo(void);
#endif
MSBD_INTERNAL BOOL MSBDLeg_DMA5DragAllowedAt(UIView *stage, CGPoint p);
MSBD_INTERNAL void MSBDLeg_DMA5HoldStageAt(UIView *stage, CGRect target, CFTimeInterval until);
MSBD_INTERNAL BOOL MSBDLeg_DMA5MacGeometry(void);
MSBD_INTERNAL void MSBDLeg_DMA5NoteProvisionalPlace(UIView *stage, CGRect placed);
MSBD_INTERNAL id MSBDLeg_DMA5PicCompletion(id scene, id settings, id completion);
#if DEBUG
MSBD_INTERNAL void MSBDLeg_DMA5PictureLeakTest(UIView *stage);
#endif
MSBD_INTERNAL CGRect *MSBDLeg_DMA5ResizeStartAt(UIView *stage);
MSBD_INTERNAL CGRect MSBDLeg_DMA5StageFromWindow(CGRect r);
MSBD_INTERNAL void MSBDLeg_DMA5SyncHostMaskBy(UIView *stage, const char *by);
#if DEBUG
MSBD_INTERNAL void MSBDLeg_DMA5WakeTraceStart(NSString *why);
#endif
MSBD_INTERNAL CGRect MSBDLeg_DMA5WindowFromStage(CGRect f);
MSBD_INTERNAL SBApplication *MSBDLeg_DMActiveApp(void);
MSBD_INTERNAL void MSBDLeg_DMAerial30NoteDown(UIView *stage, UITouch *touch);
MSBD_INTERNAL void MSBDLeg_DMAerial5GiveBackPrefs(NSString *why);
MSBD_INTERNAL void MSBDLeg_DMAerial5Lights(void);
MSBD_INTERNAL void MSBDLeg_DMAerial5PrefsWatch(void);
MSBD_INTERNAL void MSBDLeg_DMAerial5StartFrameWatcher(void);
MSBD_INTERNAL void MSBDLeg_DMAerial5SwallowPrefs(NSString *why);
MSBD_INTERNAL void MSBDLeg_DMAerial5Watch(void);
MSBD_INTERNAL BOOL MSBDLeg_DMAerialInstalled(void);
MSBD_INTERNAL void MSBDLeg_DMAerialMarkWorking(void);
MSBD_INTERNAL BOOL MSBDLeg_DMAerialStageLocked(UIView *stage);
MSBD_INTERNAL BOOL MSBDLeg_DMAerialToggleOn(void);
MSBD_INTERNAL void MSBDLeg_DMAerialTrigger(NSString *bundleID, CGRect frame);
MSBD_INTERNAL UIWindow *MSBDLeg_DMAerialWindow(void);
MSBD_INTERNAL CGRect MSBDLeg_DMAerialOpeningFor(NSString *bundleID, CGRect usable);
MSBD_INTERNAL void MSBDLeg_DMAppExitPlacesTick(void);
MSBD_INTERNAL BOOL MSBDLeg_DMAppJustExited(NSString *b);
MSBD_INTERNAL void MSBDLeg_DMInstallAppExitForget(void);
MSBD_INTERNAL NSMutableDictionary<NSString *, NSNumber *> * __strong (*MSBDLeg_gAppExitedAt_ref(void));
MSBD_INTERNAL void MSBDLeg_DMApplyGroupSlots(UIView *fresh);
MSBD_INTERNAL void MSBDLeg_DMApplySideChoice(UIView *stage, NSString *newBundle, NSString *leftBundle, NSString *rightBundle, NSString *side);
MSBD_INTERNAL void MSBDLeg_DMApplyWindowLevel(void);
MSBD_INTERNAL BOOL MSBDLeg_DMBeingSwitchedOff(void);
MSBD_INTERNAL BOOL MSBDLeg_DMBringFullScreenAppForward(NSString *bundleID);
MSBD_INTERNAL void MSBDLeg_DMCheckEngineWarnings(void);
MSBD_INTERNAL void MSBDLeg_DMCollectStages(UIView *v, int depth, NSMutableArray *out);
MSBD_INTERNAL CGFloat MSBDLeg_DMDesiredWindowLevel(void);
MSBD_INTERNAL BOOL MSBDLeg_DMDockIconMenuOpen(void);
MSBD_INTERNAL CGRect MSBDLeg_DMDockTargetFor(NSString *bundle, NSString **what);
MSBD_INTERNAL BOOL MSBDLeg_DMEngineHelperInstalled(void);
MSBD_INTERNAL void MSBDLeg_DMEnginePrefsGiveBack(NSString *engineTag, NSString *why);
MSBD_INTERNAL void MSBDLeg_DMEnginePrefsWatch(void);
MSBD_INTERNAL void MSBDLeg_DMEngineStyleWatch(void);
#if DEBUG
MSBD_INTERNAL NSString *MSBDLeg_DMEngineWarningText(NSString *lib, NSString *version, BOOL *needed);
#endif
MSBD_INTERNAL CGSize MSBDLeg_DMEngineWindowMin(void);
MSBD_INTERNAL BOOL MSBDLeg_DMEnlargeNewWindow(UIView *window);
MSBD_INTERNAL void MSBDLeg_DMFitForgetFullScreenTile(NSString *bundleID, NSString *why);
MSBD_INTERNAL void MSBDLeg_DMFitForgetFullScreenWayBack(NSString *bundleID, NSString *why);
MSBD_INTERNAL void MSBDLeg_DMFitFullScreenBackFree(NSString *bundleID);
MSBD_INTERNAL BOOL MSBDLeg_DMFitOpensBesideMinimized(UIView *stage, NSString *me, NSMutableArray<NSString *> *group, NSArray<NSString *> *loose);
MSBD_INTERNAL void MSBDLeg_DMFitRejoinAfterFullScreen(NSString *bundleID);
MSBD_INTERNAL void MSBDLeg_DMFitShownAgain(NSString *bundleID);
#if DEBUG
MSBD_INTERNAL void MSBDLeg_DMFitWindowContent(UIView *window, BOOL swapForLandscape);
#endif
#if DEBUG
MSBD_INTERNAL id MSBDLeg_DMFloatingDockController(void);
#endif
MSBD_INTERNAL SBApplication *MSBDLeg_DMForceQuitTargetApp(void);
MSBD_INTERNAL BOOL MSBDLeg_DMFullScreenAppInFront(void);
MSBD_INTERNAL BOOL MSBDLeg_DMFullScreenAppTyping(void);
MSBD_INTERNAL void MSBDLeg_DMHomeFolderMovedOn(NSString *what);
MSBD_INTERNAL BOOL MSBDLeg_DMHomeFolderOpenNow(void);
MSBD_INTERNAL BOOL MSBDLeg_DMHomeFolderShowing(void);
MSBD_INTERNAL BOOL MSBDLeg_DMIconMenuOpen(void);
MSBD_INTERNAL NSString *MSBDLeg_DMIconViewApp(id iconView);
MSBD_INTERNAL void MSBDLeg_DMInitSwitcherLog(void);
MSBD_INTERNAL void MSBDLeg_DMInstallIconMenuFilter(void);
MSBD_INTERNAL BOOL MSBDLeg_DMIsZetsuWindow(id v);
MSBD_INTERNAL void MSBDLeg_DMLibraryTransitionInstall(void);
MSBD_INTERNAL BOOL MSBDLeg_DMLibraryVisible(void);
MSBD_INTERNAL void MSBDLeg_DMMilkyWayAskFrame(NSString *bundleID, CGRect frame);
MSBD_INTERNAL void MSBDLeg_DMMilkyWayHoldPrefs(NSString *why);
MSBD_INTERNAL UIWindow *MSBDLeg_DMMilkyWayLayer(void);
MSBD_INTERNAL void MSBDLeg_DMMilkyWayToFullScreen(AXWindowView *window, NSString *bundleID, id sender);
MSBD_INTERNAL NSUInteger MSBDLeg_DMMilkyWayWindowCount(void);
MSBD_INTERNAL void MSBDLeg_DMMinimizeStage(UIView *stage);
MSBD_INTERNAL void MSBDLeg_DMMinimizeWindow(UIView *window);
#if DEBUG
MSBD_INTERNAL BOOL MSBDLeg_DMOpensAtOwnPlace(NSString *bundleID);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDLeg_DMRecordDockRecents(double seconds);
#endif
#if DEBUG
MSBD_INTERNAL void MSBDLeg_DMRecordStages(double seconds);
#endif
MSBD_INTERNAL void MSBDLeg_DMRestoreAnimate(UIView *window);
MSBD_INTERNAL void MSBDLeg_DMRestoreStage(UIView *stage);
MSBD_INTERNAL NSDictionary<NSString *, NSString *> *MSBDLeg_DMSMLayoutsNow(void);
MSBD_INTERNAL void MSBDLeg_DMSMRoomWaitLift(void);
MSBD_INTERNAL NSDictionary<NSString *, NSString *> *MSBDLeg_DMSMRoomWaitMerged(NSDictionary<NSString *, NSString *> *notes);
MSBD_INTERNAL NSString *MSBDLeg_DMSMShapeKey(CGSize s);
MSBD_INTERNAL BOOL MSBDLeg_DMSMSpotlightHolds(void);
MSBD_INTERNAL void MSBDLeg_DMSMTurnForget(NSSet<NSString *> *keys, NSString *why);
MSBD_INTERNAL void MSBDLeg_DMSMTurnForgetOpening(NSString *opening);
MSBD_INTERNAL NSMutableDictionary<NSString *, NSString *> *MSBDLeg_DMSMTurnLayouts(void);
MSBD_INTERNAL void MSBDLeg_DMSMWatchTurn(void);
MSBD_INTERNAL NSSet<NSString *> *MSBDLeg_DMSMWindowKeysIn(NSArray *stages);
MSBD_INTERNAL void MSBDLeg_DMShowMilkyWayVeil(UIView *window);
MSBD_INTERNAL void MSBDLeg_DMShrinkCoverInto(UIView *window);
MSBD_INTERNAL CGRect MSBDLeg_DMSideChoiceFrame(NSString *newBundle, NSString *leftBundle, NSString *rightBundle, NSString *side);
MSBD_INTERNAL CGFloat MSBDLeg_DMSpringBoardDockHeight(void);
MSBD_INTERNAL UIView *MSBDLeg_DMStageInnerView(UIView *stage);
MSBD_INTERNAL void MSBDLeg_DMStageLightAction(UIView *stage, NSInteger which);
MSBD_INTERNAL BOOL MSBDLeg_DMStageStillZooming(UIView *stage);
MSBD_INTERNAL BOOL MSBDLeg_DMSurfaceWindowForApp(NSString *bundleID);
MSBD_INTERNAL BOOL MSBDLeg_DMThirdWindowSides(NSString *bundleID, NSString **leftOut, NSString **rightOut);
MSBD_INTERNAL void MSBDLeg_DMUpdateFocusCatchers(void);
MSBD_INTERNAL NSUInteger MSBDLeg_DMVisibleWindowCount(void);
#if DEBUG
MSBD_INTERNAL void MSBDLeg_DMWatchBrightness(double seconds);
#endif
MSBD_INTERNAL void MSBDLeg_DMWatchDockChanges(void);
MSBD_INTERNAL void MSBDLeg_DMWatchFitToggle(void);
MSBD_INTERNAL void MSBDLeg_DMWatchSofaScore(void);
#if DEBUG
MSBD_INTERNAL void MSBDLeg_DMWatchWhite(double seconds);
#endif
MSBD_INTERNAL void MSBDLeg_DMWatchZetsu(void);
MSBD_INTERNAL UIWindow *MSBDLeg_DMWindowLayer(void);
MSBD_INTERNAL BOOL MSBDLeg_DMWindowMinimized(UIView *window);
MSBD_INTERNAL NSArray<UIWindow *> *MSBDLeg_DMZetsuAllWindows(void);
MSBD_INTERNAL void MSBDLeg_DMZetsuApplyLevels(void);
MSBD_INTERNAL void MSBDLeg_DMZetsuAskFrame(NSString *bundleID, CGRect frame);
MSBD_INTERNAL BOOL MSBDLeg_DMZetsuCannotHost(NSString *bundleID);
MSBD_INTERNAL void MSBDLeg_DMZetsuClose(UIWindow *w);
MSBD_INTERNAL id MSBDLeg_DMZetsuController(UIWindow *w);
#if DEBUG
MSBD_INTERNAL NSString *MSBDLeg_DMZetsuDescribe(UIWindow *w);
#endif
MSBD_INTERNAL void MSBDLeg_DMZetsuFixScale(UIWindow *w);
MSBD_INTERNAL void MSBDLeg_DMZetsuHoldPrefs(NSString *why);
MSBD_INTERNAL BOOL MSBDLeg_DMZetsuInstalled(void);
#if DEBUG
MSBD_INTERNAL void MSBDLeg_DMZetsuKeyboardOut(NSString *why);
#endif
MSBD_INTERNAL void MSBDLeg_DMZetsuLaunch(NSString *bundleID);
MSBD_INTERNAL void MSBDLeg_DMZetsuMove(UIWindow *w, CGRect target, BOOL animated, void (^done)(void));
MSBD_INTERNAL NSArray<UIWindow *> *MSBDLeg_DMZetsuOrdered(void);
MSBD_INTERNAL void MSBDLeg_DMZetsuRaise(UIWindow *w);
MSBD_INTERNAL void MSBDLeg_DMZetsuSurface(UIWindow *w);
MSBD_INTERNAL void MSBDLeg_DMZetsuTap(UIWindow *w);
MSBD_INTERNAL NSString *MSBDLeg_DMZetsuWindowBundle(UIWindow *w);
MSBD_INTERNAL UIWindow *MSBDLeg_DMZetsuWindowFor(NSString *bundleID);
MSBD_INTERNAL BOOL MSBDLeg_DMZetsuWindowOnItsWay(NSString *bundleID);
MSBD_INTERNAL NSArray<UIWindow *> *MSBDLeg_DMZetsuWindows(void);
#if DEBUG
MSBD_INTERNAL CADisplayLink * __strong (*MSBDLeg_gA5FrameLink_ref(void));
#endif
MSBD_INTERNAL UIEdgeInsets (*MSBDLeg_gA5Insets_ref(void));
MSBD_INTERNAL NSHashTable<UIView *> * __strong (*MSBDLeg_gA5PicStages_ref(void));
#if DEBUG
MSBD_INTERNAL NSHashTable<UIView *> * __strong (*MSBDLeg_gA5StageCache_ref(void));
#endif
MSBD_INTERNAL BOOL (*MSBDLeg_gAerialNotWorking_ref(void));
MSBD_INTERNAL BOOL (*MSBDLeg_gAerialNotePending_ref(void));
MSBD_INTERNAL BOOL (*MSBDLeg_gAerialSeenWindow_ref(void));
MSBD_INTERNAL NSString * __strong (*MSBDLeg_gBarOverHidingApp_ref(void));
MSBD_INTERNAL CFTimeInterval (*MSBDLeg_gCtxAskedAt_ref(void));
MSBD_INTERNAL unsigned (*MSBDLeg_gDMDockGen_ref(void));
MSBD_INTERNAL unsigned (*MSBDLeg_gDMDockPlaceGen_ref(void));
MSBD_INTERNAL BOOL (*MSBDLeg_gDockMenuOpen_ref(void));
MSBD_INTERNAL __weak UIWindow * (*MSBDLeg_gDockMenuWindow_ref(void));
MSBD_INTERNAL BOOL (*MSBDLeg_gEngineAskBanners_ref(void));
MSBD_INTERNAL BOOL (*MSBDLeg_gEngineAskCC_ref(void));
MSBD_INTERNAL BOOL (*MSBDLeg_gEngineAskNone_ref(void));
MSBD_INTERNAL BOOL (*MSBDLeg_gEngineAskSMBack_ref(void));
MSBD_INTERNAL BOOL (*MSBDLeg_gEngineAskWaiting_ref(void));
MSBD_INTERNAL unsigned (*MSBDLeg_gEngineAskWhat_ref(void));
MSBD_INTERNAL BOOL (*MSBDLeg_gEngineRespringAsk_ref(void));
MSBD_INTERNAL UIWindow * __strong (*MSBDLeg_gEngineWarningWindow_ref(void));
MSBD_INTERNAL long long (*MSBDLeg_gEnvMode_ref(void));
MSBD_INTERNAL NSString * __strong (*MSBDLeg_gFSFitBundle_ref(void));
#if DEBUG
MSBD_INTERNAL NSArray<NSString *> * __strong (*MSBDLeg_gFSFitGroup_ref(void));
#endif
MSBD_INTERNAL BOOL (*MSBDLeg_gFSFitLeft_ref(void));
MSBD_INTERNAL BOOL (*MSBDLeg_gFlexResize_ref(void));
MSBD_INTERNAL BOOL (*MSBDLeg_gForceFullScreenLaunch_ref(void));
MSBD_INTERNAL NSString * __strong (*MSBDLeg_gFullScreenActivatedBundle_ref(void));
MSBD_INTERNAL BOOL (*MSBDLeg_gFullScreenRaised_ref(void));
MSBD_INTERNAL MSBDHomeFolderState (*MSBDLeg_gHomeFolder_ref(void));
MSBD_INTERNAL BOOL (*MSBDLeg_gHomeMenuOpen_ref(void));
MSBD_INTERNAL BOOL (*MSBDLeg_gIconTapLaunch_ref(void));
MSBD_INTERNAL BOOL (*MSBDLeg_gLibraryDismissing_ref(void));
MSBD_INTERNAL CFTimeInterval (*MSBDLeg_gLibraryDismissingAt_ref(void));
MSBD_INTERNAL double (*MSBDLeg_gLibraryFadeIn_ref(void));
MSBD_INTERNAL double (*MSBDLeg_gLibraryFadeOut_ref(void));
MSBD_INTERNAL NSUInteger (*MSBDLeg_gMSWAwayCount_ref(void));
typedef void (^MSBDBlock_gNextSceneFrameDone_t)(void);
MSBD_INTERNAL MSBDBlock_gNextSceneFrameDone_t __strong *MSBDLeg_gNextSceneFrameDone_ref(void);
MSBD_INTERNAL CGRect (*MSBDLeg_gPendingWindowFrame_ref(void));
MSBD_INTERNAL NSString * __strong (*MSBDLeg_gPreSide_ref(void));
MSBD_INTERNAL NSString * __strong (*MSBDLeg_gPreSideBundle_ref(void));
MSBD_INTERNAL CGRect (*MSBDLeg_gPreSideFrame_ref(void));
MSBD_INTERNAL CFTimeInterval (*MSBDLeg_gPreSideUntil_ref(void));
MSBD_INTERNAL CFTimeInterval (*MSBDLeg_gSMTurnAt_ref(void));
MSBD_INTERNAL NSMutableDictionary<NSString *, NSDictionary<NSString *, NSValue *> *> * __strong (*MSBDLeg_gSMTurnFrames_ref(void));
#if DEBUG
MSBD_INTERNAL NSMutableDictionary<NSString *, NSString *> * __strong (*MSBDLeg_gSMTurnLayout_ref(void));
#endif
MSBD_INTERNAL NSDictionary<NSString *, NSString *> * __strong (*MSBDLeg_gSMTurnLayoutWritten_ref(void));
MSBD_INTERNAL NSMutableDictionary<NSString *, NSValue *> * __strong (*MSBDLeg_gSMTurnPlaced_ref(void));
MSBD_INTERNAL BOOL (*MSBDLeg_gSMTurnStartSettled_ref(void));
MSBD_INTERNAL unsigned (*MSBDLeg_gSMTurns_ref(void));
MSBD_INTERNAL long (*MSBDLeg_gSceneFullOrientation_ref(void));
MSBD_INTERNAL CGFloat (*MSBDLeg_gSoftKeyboardH_ref(void));
MSBD_INTERNAL BOOL (*MSBDLeg_gStageFrameBypass_ref(void));
MSBD_INTERNAL CGFloat (*MSBDLeg_gStatusLightsDotY_ref(void));
MSBD_INTERNAL CGRect (*MSBDLeg_gStatusLightsFrame_ref(void));
MSBD_INTERNAL CFTimeInterval (*MSBDLeg_gStatusLightsTime_ref(void));
MSBD_INTERNAL CFTimeInterval (*MSBDLeg_gSwitcherEventAt_ref(void));
MSBD_INTERNAL BOOL (*MSBDLeg_gWindowsBehindApps_ref(void));
MSBD_INTERNAL BOOL (*MSBDLeg_gWindowsHiddenForLibrary_ref(void));
MSBD_INTERNAL BOOL (*MSBDLeg_gWindowsPinnedForward_ref(void));
#if DEBUG
MSBD_INTERNAL NSMutableDictionary<NSString *, DMZetsuClosedWindow *> * __strong (*MSBDLeg_gZetsuClosed_ref(void));
#endif
#if DEBUG
MSBD_INTERNAL NSMutableArray<NSString *> * __strong (*MSBDLeg_gZetsuOrder_ref(void));
#endif
MSBD_INTERNAL CFTimeInterval (*MSBDLeg_gZetsuReopenedAt_ref(void));
MSBD_INTERNAL const void * (*MSBDLeg_kA5BornKey_ref(void));
MSBD_INTERNAL const void * (*MSBDLeg_kA5EntranceTargetKey_ref(void));
MSBD_INTERNAL char (*MSBDLeg_kA5MinWatchedKey_ref(void));
MSBD_INTERNAL const void * (*MSBDLeg_kFitSizeKey_ref(void));
MSBD_INTERNAL const void * (*MSBDLeg_kMSWAwayKey_ref(void));
MSBD_INTERNAL const CGFloat (*MSBDLeg_kMilkyWayBackLevel_ref(void));
MSBD_INTERNAL const void * (*MSBDLeg_kMinimizedKey_ref(void));
MSBD_INTERNAL const CGFloat (*MSBDLeg_kStageBarHeight_ref(void));
MSBD_INTERNAL const void * (*MSBDLeg_kStageCascadedKey_ref(void));
MSBD_INTERNAL const void * (*MSBDLeg_kStageClosingKey_ref(void));
MSBD_INTERNAL const void * (*MSBDLeg_kStageEnteringKey_ref(void));
MSBD_INTERNAL const void * (*MSBDLeg_kStageGoingFullKey_ref(void));
MSBD_INTERNAL const void * (*MSBDLeg_kStageGripBLKey_ref(void));
MSBD_INTERNAL const void * (*MSBDLeg_kStageGripBRKey_ref(void));
MSBD_INTERNAL const void * (*MSBDLeg_kStageHiddenKey_ref(void));
MSBD_INTERNAL const void * (*MSBDLeg_kStageIntentKey_ref(void));
MSBD_INTERNAL const void * (*MSBDLeg_kStageLightsKey_ref(void));
MSBD_INTERNAL const void * (*MSBDLeg_kZetsuAdoptTimeKey_ref(void));
MSBD_INTERNAL const void * (*MSBDLeg_kZetsuAdoptedKey_ref(void));
MSBD_INTERNAL const void * (*MSBDLeg_kZetsuBarStartKey_ref(void));
MSBD_INTERNAL const CGFloat (*MSBDLeg_kZetsuFrontLevel_ref(void));
MSBD_INTERNAL const void * (*MSBDLeg_kZetsuGripLKey_ref(void));
MSBD_INTERNAL const void * (*MSBDLeg_kZetsuGripRKey_ref(void));
MSBD_INTERNAL const void * (*MSBDLeg_kZetsuLevelKey_ref(void));
#if DEBUG
MSBD_INTERNAL const void * (*MSBDLeg_kZetsuLightsKey_ref(void));
#endif
MSBD_INTERNAL const void * (*MSBDLeg_kZetsuLockPillKey_ref(void));
#if DEBUG
MSBD_INTERNAL id (**MSBDLeg_o_ZGAddBlock_ref(void))(id, SEL, NSString *, id, NSOperationQueue *, id);
#endif

#ifndef LEGACY_ENGINES_MODULE_TU
#if DEBUG
#define gMSBDZetsuHosts (*MSBDLeg_gMSBDZetsuHosts_ref())
#endif
@interface DMWeakTouchBox : NSObject
@property (nonatomic, weak) UITouch *touch;
+ (instancetype)boxWithTouch:(UITouch *)t;
@end
#if DEBUG
#define DMA5AerialDrag MSBDLeg_DMA5AerialDrag
#endif
#define DMA5ComingBackTop MSBDLeg_DMA5ComingBackTop
#define DMA5CornerOffsetAt MSBDLeg_DMA5CornerOffsetAt
#if DEBUG
#define DMA5CornersInfo MSBDLeg_DMA5CornersInfo
#endif
#define DMA5DragAllowedAt MSBDLeg_DMA5DragAllowedAt
#define DMA5HoldStageAt MSBDLeg_DMA5HoldStageAt
#define DMA5MacGeometry MSBDLeg_DMA5MacGeometry
#define DMA5NoteProvisionalPlace MSBDLeg_DMA5NoteProvisionalPlace
#define DMA5PicCompletion MSBDLeg_DMA5PicCompletion
#if DEBUG
#define DMA5PictureLeakTest MSBDLeg_DMA5PictureLeakTest
#endif
#define DMA5ResizeStartAt MSBDLeg_DMA5ResizeStartAt
#define DMA5StageFromWindow MSBDLeg_DMA5StageFromWindow
#define DMA5SyncHostMaskBy MSBDLeg_DMA5SyncHostMaskBy
#if DEBUG
#define DMA5WakeTraceStart MSBDLeg_DMA5WakeTraceStart
#endif
#define DMA5WindowFromStage MSBDLeg_DMA5WindowFromStage
#define DMActiveApp MSBDLeg_DMActiveApp
#define DMAerial30NoteDown MSBDLeg_DMAerial30NoteDown
#define DMAerial5GiveBackPrefs MSBDLeg_DMAerial5GiveBackPrefs
#define DMAerial5Lights MSBDLeg_DMAerial5Lights
#define DMAerial5PrefsWatch MSBDLeg_DMAerial5PrefsWatch
#define DMAerial5StartFrameWatcher MSBDLeg_DMAerial5StartFrameWatcher
#define DMAerial5SwallowPrefs MSBDLeg_DMAerial5SwallowPrefs
#define DMAerial5Watch MSBDLeg_DMAerial5Watch
#define DMAerialInstalled MSBDLeg_DMAerialInstalled
#define DMAerialMarkWorking MSBDLeg_DMAerialMarkWorking
#define DMAerialStageLocked MSBDLeg_DMAerialStageLocked
#define DMAerialToggleOn MSBDLeg_DMAerialToggleOn
#define DMAerialTrigger MSBDLeg_DMAerialTrigger
#define DMAerialWindow MSBDLeg_DMAerialWindow
#define DMAerialOpeningFor MSBDLeg_DMAerialOpeningFor
#define DMAppExitPlacesTick MSBDLeg_DMAppExitPlacesTick
#define DMAppJustExited MSBDLeg_DMAppJustExited
#define DMInstallAppExitForget MSBDLeg_DMInstallAppExitForget
#define gAppExitedAt (*MSBDLeg_gAppExitedAt_ref())
#define DMApplyGroupSlots MSBDLeg_DMApplyGroupSlots
#define DMApplySideChoice MSBDLeg_DMApplySideChoice
#define DMApplyWindowLevel MSBDLeg_DMApplyWindowLevel
#define DMBeingSwitchedOff MSBDLeg_DMBeingSwitchedOff
#define DMBringFullScreenAppForward MSBDLeg_DMBringFullScreenAppForward
#define DMCheckEngineWarnings MSBDLeg_DMCheckEngineWarnings
#define DMCollectStages MSBDLeg_DMCollectStages
#define DMDesiredWindowLevel MSBDLeg_DMDesiredWindowLevel
#define DMDockIconMenuOpen MSBDLeg_DMDockIconMenuOpen
#define DMDockTargetFor MSBDLeg_DMDockTargetFor
#define DMEngineHelperInstalled MSBDLeg_DMEngineHelperInstalled
#define DMEnginePrefsGiveBack MSBDLeg_DMEnginePrefsGiveBack
#define DMEnginePrefsWatch MSBDLeg_DMEnginePrefsWatch
#define DMEngineStyleWatch MSBDLeg_DMEngineStyleWatch
#if DEBUG
#define DMEngineWarningText MSBDLeg_DMEngineWarningText
#endif
#define DMEngineWindowMin MSBDLeg_DMEngineWindowMin
#define DMEnlargeNewWindow MSBDLeg_DMEnlargeNewWindow
#define DMFitForgetFullScreenTile MSBDLeg_DMFitForgetFullScreenTile
#define DMFitForgetFullScreenWayBack MSBDLeg_DMFitForgetFullScreenWayBack
#define DMFitFullScreenBackFree MSBDLeg_DMFitFullScreenBackFree
#define DMFitOpensBesideMinimized MSBDLeg_DMFitOpensBesideMinimized
#define DMFitRejoinAfterFullScreen MSBDLeg_DMFitRejoinAfterFullScreen
#define DMFitShownAgain MSBDLeg_DMFitShownAgain
#if DEBUG
#define DMFitWindowContent MSBDLeg_DMFitWindowContent
#endif
#if DEBUG
#define DMFloatingDockController MSBDLeg_DMFloatingDockController
#endif
#define DMForceQuitTargetApp MSBDLeg_DMForceQuitTargetApp
#define DMFullScreenAppInFront MSBDLeg_DMFullScreenAppInFront
#define DMFullScreenAppTyping MSBDLeg_DMFullScreenAppTyping
#define DMHomeFolderMovedOn MSBDLeg_DMHomeFolderMovedOn
#define DMHomeFolderOpenNow MSBDLeg_DMHomeFolderOpenNow
#define DMHomeFolderShowing MSBDLeg_DMHomeFolderShowing
#define DMIconMenuOpen MSBDLeg_DMIconMenuOpen
#define DMIconViewApp MSBDLeg_DMIconViewApp
#define DMInitSwitcherLog MSBDLeg_DMInitSwitcherLog
#define DMInstallIconMenuFilter MSBDLeg_DMInstallIconMenuFilter
#define DMIsZetsuWindow MSBDLeg_DMIsZetsuWindow
#define DMLibraryTransitionInstall MSBDLeg_DMLibraryTransitionInstall
#define DMLibraryVisible MSBDLeg_DMLibraryVisible
#define DMMilkyWayAskFrame MSBDLeg_DMMilkyWayAskFrame
#define DMMilkyWayHoldPrefs MSBDLeg_DMMilkyWayHoldPrefs
#define DMMilkyWayLayer MSBDLeg_DMMilkyWayLayer
#define DMMilkyWayToFullScreen MSBDLeg_DMMilkyWayToFullScreen
#define DMMilkyWayWindowCount MSBDLeg_DMMilkyWayWindowCount
#define DMMinimizeStage MSBDLeg_DMMinimizeStage
#define DMMinimizeWindow MSBDLeg_DMMinimizeWindow
#if DEBUG
#define DMOpensAtOwnPlace MSBDLeg_DMOpensAtOwnPlace
#endif
#if DEBUG
#define DMRecordDockRecents MSBDLeg_DMRecordDockRecents
#endif
#if DEBUG
#define DMRecordStages MSBDLeg_DMRecordStages
#endif
#define DMRestoreAnimate MSBDLeg_DMRestoreAnimate
#define DMRestoreStage MSBDLeg_DMRestoreStage
#define DMSMLayoutsNow MSBDLeg_DMSMLayoutsNow
#define DMSMRoomWaitLift MSBDLeg_DMSMRoomWaitLift
#define DMSMRoomWaitMerged MSBDLeg_DMSMRoomWaitMerged
#define DMSMShapeKey MSBDLeg_DMSMShapeKey
#define DMSMSpotlightHolds MSBDLeg_DMSMSpotlightHolds
#define DMSMTurnForget MSBDLeg_DMSMTurnForget
#define DMSMTurnForgetOpening MSBDLeg_DMSMTurnForgetOpening
#define DMSMTurnLayouts MSBDLeg_DMSMTurnLayouts
#define DMSMWatchTurn MSBDLeg_DMSMWatchTurn
#define DMSMWindowKeysIn MSBDLeg_DMSMWindowKeysIn
#define DMShowMilkyWayVeil MSBDLeg_DMShowMilkyWayVeil
#define DMShrinkCoverInto MSBDLeg_DMShrinkCoverInto
#define DMSideChoiceFrame MSBDLeg_DMSideChoiceFrame
#define DMSpringBoardDockHeight MSBDLeg_DMSpringBoardDockHeight
#define DMStageInnerView MSBDLeg_DMStageInnerView
#define DMStageLightAction MSBDLeg_DMStageLightAction
#define DMStageStillZooming MSBDLeg_DMStageStillZooming
#define DMSurfaceWindowForApp MSBDLeg_DMSurfaceWindowForApp
#define DMThirdWindowSides MSBDLeg_DMThirdWindowSides
#define DMUpdateFocusCatchers MSBDLeg_DMUpdateFocusCatchers
#define DMVisibleWindowCount MSBDLeg_DMVisibleWindowCount
#if DEBUG
#define DMWatchBrightness MSBDLeg_DMWatchBrightness
#endif
#define DMWatchDockChanges MSBDLeg_DMWatchDockChanges
#define DMWatchFitToggle MSBDLeg_DMWatchFitToggle
#define DMWatchSofaScore MSBDLeg_DMWatchSofaScore
#if DEBUG
#define DMWatchWhite MSBDLeg_DMWatchWhite
#endif
#define DMWatchZetsu MSBDLeg_DMWatchZetsu
#define DMWindowLayer MSBDLeg_DMWindowLayer
#define DMWindowMinimized MSBDLeg_DMWindowMinimized
#define DMZetsuAllWindows MSBDLeg_DMZetsuAllWindows
#define DMZetsuApplyLevels MSBDLeg_DMZetsuApplyLevels
#define DMZetsuAskFrame MSBDLeg_DMZetsuAskFrame
#define DMZetsuCannotHost MSBDLeg_DMZetsuCannotHost
#define DMZetsuClose MSBDLeg_DMZetsuClose
#define DMZetsuController MSBDLeg_DMZetsuController
#if DEBUG
#define DMZetsuDescribe MSBDLeg_DMZetsuDescribe
#endif
#define DMZetsuFixScale MSBDLeg_DMZetsuFixScale
#define DMZetsuHoldPrefs MSBDLeg_DMZetsuHoldPrefs
#define DMZetsuInstalled MSBDLeg_DMZetsuInstalled
#if DEBUG
#define DMZetsuKeyboardOut MSBDLeg_DMZetsuKeyboardOut
#endif
#define DMZetsuLaunch MSBDLeg_DMZetsuLaunch
#define DMZetsuMove MSBDLeg_DMZetsuMove
#define DMZetsuOrdered MSBDLeg_DMZetsuOrdered
#define DMZetsuRaise MSBDLeg_DMZetsuRaise
#define DMZetsuSurface MSBDLeg_DMZetsuSurface
#define DMZetsuTap MSBDLeg_DMZetsuTap
#define DMZetsuWindowBundle MSBDLeg_DMZetsuWindowBundle
#define DMZetsuWindowFor MSBDLeg_DMZetsuWindowFor
#define DMZetsuWindowOnItsWay MSBDLeg_DMZetsuWindowOnItsWay
#define DMZetsuWindows MSBDLeg_DMZetsuWindows
#if DEBUG
#define gA5FrameLink (*MSBDLeg_gA5FrameLink_ref())
#endif
#define gA5Insets (*MSBDLeg_gA5Insets_ref())
#define gA5PicStages (*MSBDLeg_gA5PicStages_ref())
#if DEBUG
#define gA5StageCache (*MSBDLeg_gA5StageCache_ref())
#endif
#define gAerialNotWorking (*MSBDLeg_gAerialNotWorking_ref())
#define gAerialNotePending (*MSBDLeg_gAerialNotePending_ref())
#define gAerialSeenWindow (*MSBDLeg_gAerialSeenWindow_ref())
#define gBarOverHidingApp (*MSBDLeg_gBarOverHidingApp_ref())
#define gCtxAskedAt (*MSBDLeg_gCtxAskedAt_ref())
#define gDMDockGen (*MSBDLeg_gDMDockGen_ref())
#define gDMDockPlaceGen (*MSBDLeg_gDMDockPlaceGen_ref())
#define gDockMenuOpen (*MSBDLeg_gDockMenuOpen_ref())
#define gDockMenuWindow (*MSBDLeg_gDockMenuWindow_ref())
#define gEngineAskBanners (*MSBDLeg_gEngineAskBanners_ref())
#define gEngineAskCC (*MSBDLeg_gEngineAskCC_ref())
#define gEngineAskNone (*MSBDLeg_gEngineAskNone_ref())
#define gEngineAskSMBack (*MSBDLeg_gEngineAskSMBack_ref())
#define gEngineAskWaiting (*MSBDLeg_gEngineAskWaiting_ref())
#define gEngineAskWhat (*MSBDLeg_gEngineAskWhat_ref())
#define gEngineRespringAsk (*MSBDLeg_gEngineRespringAsk_ref())
#define gEngineWarningWindow (*MSBDLeg_gEngineWarningWindow_ref())
#define gEnvMode (*MSBDLeg_gEnvMode_ref())
#define gFSFitBundle (*MSBDLeg_gFSFitBundle_ref())
#if DEBUG
#define gFSFitGroup (*MSBDLeg_gFSFitGroup_ref())
#endif
#define gFSFitLeft (*MSBDLeg_gFSFitLeft_ref())
#define gFlexResize (*MSBDLeg_gFlexResize_ref())
#define gForceFullScreenLaunch (*MSBDLeg_gForceFullScreenLaunch_ref())
#define gFullScreenActivatedBundle (*MSBDLeg_gFullScreenActivatedBundle_ref())
#define gFullScreenRaised (*MSBDLeg_gFullScreenRaised_ref())
#define gHomeFolder (*MSBDLeg_gHomeFolder_ref())
#define gHomeMenuOpen (*MSBDLeg_gHomeMenuOpen_ref())
#define gIconTapLaunch (*MSBDLeg_gIconTapLaunch_ref())
#define gLibraryDismissing (*MSBDLeg_gLibraryDismissing_ref())
#define gLibraryDismissingAt (*MSBDLeg_gLibraryDismissingAt_ref())
#define gLibraryFadeIn (*MSBDLeg_gLibraryFadeIn_ref())
#define gLibraryFadeOut (*MSBDLeg_gLibraryFadeOut_ref())
#define gMSWAwayCount (*MSBDLeg_gMSWAwayCount_ref())
#define gNextSceneFrameDone (*MSBDLeg_gNextSceneFrameDone_ref())
#define gPendingWindowFrame (*MSBDLeg_gPendingWindowFrame_ref())
#define gPreSide (*MSBDLeg_gPreSide_ref())
#define gPreSideBundle (*MSBDLeg_gPreSideBundle_ref())
#define gPreSideFrame (*MSBDLeg_gPreSideFrame_ref())
#define gPreSideUntil (*MSBDLeg_gPreSideUntil_ref())
#define gSMTurnAt (*MSBDLeg_gSMTurnAt_ref())
#define gSMTurnFrames (*MSBDLeg_gSMTurnFrames_ref())
#if DEBUG
#define gSMTurnLayout (*MSBDLeg_gSMTurnLayout_ref())
#endif
#define gSMTurnLayoutWritten (*MSBDLeg_gSMTurnLayoutWritten_ref())
#define gSMTurnPlaced (*MSBDLeg_gSMTurnPlaced_ref())
#define gSMTurnStartSettled (*MSBDLeg_gSMTurnStartSettled_ref())
#define gSMTurns (*MSBDLeg_gSMTurns_ref())
#define gSceneFullOrientation (*MSBDLeg_gSceneFullOrientation_ref())
#define gSoftKeyboardH (*MSBDLeg_gSoftKeyboardH_ref())
#define gStageFrameBypass (*MSBDLeg_gStageFrameBypass_ref())
#define gStatusLightsDotY (*MSBDLeg_gStatusLightsDotY_ref())
#define gStatusLightsFrame (*MSBDLeg_gStatusLightsFrame_ref())
#define gStatusLightsTime (*MSBDLeg_gStatusLightsTime_ref())
#define gSwitcherEventAt (*MSBDLeg_gSwitcherEventAt_ref())
#define gWindowsBehindApps (*MSBDLeg_gWindowsBehindApps_ref())
#define gWindowsHiddenForLibrary (*MSBDLeg_gWindowsHiddenForLibrary_ref())
#define gWindowsPinnedForward (*MSBDLeg_gWindowsPinnedForward_ref())
#if DEBUG
#define gZetsuClosed (*MSBDLeg_gZetsuClosed_ref())
#endif
#if DEBUG
#define gZetsuOrder (*MSBDLeg_gZetsuOrder_ref())
#endif
#define gZetsuReopenedAt (*MSBDLeg_gZetsuReopenedAt_ref())
#define kA5BornKey (*MSBDLeg_kA5BornKey_ref())
#define kA5EntranceTargetKey (*MSBDLeg_kA5EntranceTargetKey_ref())
#define kA5MinWatchedKey (*MSBDLeg_kA5MinWatchedKey_ref())
#define kFitSizeKey (*MSBDLeg_kFitSizeKey_ref())
#define kMSWAwayKey (*MSBDLeg_kMSWAwayKey_ref())
#define kMilkyWayBackLevel (*MSBDLeg_kMilkyWayBackLevel_ref())
#define kMinimizedKey (*MSBDLeg_kMinimizedKey_ref())
#define kStageBarHeight (*MSBDLeg_kStageBarHeight_ref())
#define kStageCascadedKey (*MSBDLeg_kStageCascadedKey_ref())
#define kStageClosingKey (*MSBDLeg_kStageClosingKey_ref())
#define kStageEnteringKey (*MSBDLeg_kStageEnteringKey_ref())
#define kStageGoingFullKey (*MSBDLeg_kStageGoingFullKey_ref())
#define kStageGripBLKey (*MSBDLeg_kStageGripBLKey_ref())
#define kStageGripBRKey (*MSBDLeg_kStageGripBRKey_ref())
#define kStageHiddenKey (*MSBDLeg_kStageHiddenKey_ref())
#define kStageIntentKey (*MSBDLeg_kStageIntentKey_ref())
#define kStageLightsKey (*MSBDLeg_kStageLightsKey_ref())
#define kZetsuAdoptTimeKey (*MSBDLeg_kZetsuAdoptTimeKey_ref())
#define kZetsuAdoptedKey (*MSBDLeg_kZetsuAdoptedKey_ref())
#define kZetsuBarStartKey (*MSBDLeg_kZetsuBarStartKey_ref())
#define kZetsuFrontLevel (*MSBDLeg_kZetsuFrontLevel_ref())
#define kZetsuGripLKey (*MSBDLeg_kZetsuGripLKey_ref())
#define kZetsuGripRKey (*MSBDLeg_kZetsuGripRKey_ref())
#define kZetsuLevelKey (*MSBDLeg_kZetsuLevelKey_ref())
#if DEBUG
#define kZetsuLightsKey (*MSBDLeg_kZetsuLightsKey_ref())
#endif
#define kZetsuLockPillKey (*MSBDLeg_kZetsuLockPillKey_ref())
#if DEBUG
#define o_ZGAddBlock (*MSBDLeg_o_ZGAddBlock_ref())
#endif
#endif
