// MSBDLegacyEnginesCore.h -- the core's types, macros and functions that MSBDLegacyEngines.x uses (Wave 2 M09).
// Each core function or static variable is reached through a hidden trampoline defined at the end of StatusBar.x
// (MSBDLegacyEnginesCoreImpl.h); inside MSBDLegacyEngines.x the macros below preserve the moved code's exact names.
#pragma once
#include "../common/CrossPartAPI.h"
#include "../common/HomeFolderRule.h"

#ifdef LEGACY_ENGINES_MODULE_TU
#define MSBD_SMOOTH_MAX_AGE     1.5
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
@interface AXWindowView : UIView
- (NSString *)bundleIdentifier;
- (void)closeButtonAction:(id)sender;
- (void)updateLayers;
@end
@interface AXPassthroughWindow : UIWindow
@end
@interface SBLockScreenManager : NSObject
+ (instancetype)sharedInstance;
- (void)lockUIFromSource:(int)source withOptions:(id)options;
@end
typedef enum { DMEngineNone = 0, DMEngineMilkyWay, DMEngineAerial, DMEngineZetsu } DMEngine;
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
@interface UIWindow (DMPrivate)
+ (NSArray *)allWindowsIncludingInternalWindows:(BOOL)internal onlyVisibleWindows:(BOOL)visible;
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
#define gDesktop (MSBDDesktopForDisplay(nil))
static inline CGFloat DMNativeFrontLevel(void) { return MSBDNativeFrontLevel(); }
static inline void DMNativeApplyLevel(void) { MSBDNativeApplyLevel(); }
static inline DMNativeWindow *DMNativeActiveApp(void) { return MSBDNativeActiveApp(); }
static inline void DMNativeSetActive(DMNativeWindow *w) { MSBDNativeSetActive(w); }
static inline CGRect DMNativeDesktop(void) { return MSBDNativeDesktop(); }
static inline id DMFFMenuFolder(UIView *iconView) { return MSBDFinderFFMenuFolder(iconView); }
static inline UIMenu *DMFFMenuWithRow(UIMenu *m, id folderIcon) { return MSBDFinderFFMenuWithRow(m, folderIcon); }
static inline void DMFFDebugMenu(UIMenu *m, UIView *iconView) { MSBDFinderFFDebugMenu(m, iconView); }
MSBD_INTERNAL NSString *MSBDPackageVersionLookup(NSString *package);
static inline NSString *DMPackageVersion(NSString *package) { return MSBDPackageVersionLookup(package); }
#if DEBUG
#define DMCtorSkip(step) MSBDCtorSkip(step)
#else
#define DMCtorSkip(step) 0
#endif
@class FBScene;
#endif

MSBD_INTERNAL void MSBDLegCore_FBSceneOrigUpdateSettings(id scene, SEL sel, id settings, id ctx);
MSBD_INTERNAL NSString *MSBDLegCore_MSBDWindowEngineSettingsPath(void);
MSBD_INTERNAL NSString *MSBDLegCore_MSBDFocusBareTypes(Method m);
MSBD_INTERNAL double MSBDLegCore_MSBDSmoothMaxBefore(bool sameSingleTouch, double dt);
MSBD_INTERNAL double MSBDLegCore_MSBDSmoothAdvance(double prevCaught, double sinceX, double sinceY, double beforeX, double beforeY, bool ended);
MSBD_INTERNAL BOOL MSBDLegCore_DMButtonPointerEffects(void);
MSBD_INTERNAL int (*MSBDLegCore_gDMDockPosition_ref(void));
MSBD_INTERNAL int (*MSBDLegCore_gDMWindowsRoomPending_ref(void));
MSBD_INTERNAL int (*MSBDLegCore_gSMIPadDesktopScope_ref(void));
MSBD_INTERNAL const CGFloat (*MSBDLegCore_kMilkyWayCorner_ref(void));
MSBD_INTERNAL BOOL (*MSBDLegCore_gStyleMilkyWay_ref(void));
MSBD_INTERNAL UIView *MSBDLegCore_DMMakeLightDot(NSInteger i, BOOL inward, UIImageView **glyphOut);
MSBD_INTERNAL DMLightGroup *MSBDLegCore_DMLightGroupAttach(UIView *container, NSArray<UIControl *> *buttons, NSArray<UIView *> *dots, NSString *(^bundle)(void));
MSBD_INTERNAL NSMutableDictionary * __strong (*MSBDLegCore_gSidePromptCtx_ref(void));
MSBD_INTERNAL NSMutableDictionary<NSString *, NSString *> * __strong (*MSBDLegCore_gSMFitSlots_ref(void));
MSBD_INTERNAL NSMutableSet<NSString *> * __strong (*MSBDLegCore_gSMFreeWindows_ref(void));
MSBD_INTERNAL NSMutableSet<NSString *> * __strong (*MSBDLegCore_gSMBehindDock_ref(void));
MSBD_INTERNAL const CGFloat (*MSBDLegCore_kSMBarH_ref(void));
MSBD_INTERNAL BOOL (*MSBDLegCore_gDMScreenOff_ref(void));
MSBD_INTERNAL CFTimeInterval (*MSBDLegCore_gDMScreenOffAt_ref(void));
MSBD_INTERNAL BOOL (*MSBDLegCore_gStockBar_ref(void));
MSBD_INTERNAL BOOL MSBDLegCore_DMStockBarPending(void);
MSBD_INTERNAL BOOL MSBDLegCore_DMAutoHideTopEdgeTouch(UITouch *touch);
MSBD_INTERNAL BOOL (*MSBDLegCore_gKbBarOnly_ref(void));
MSBD_INTERNAL void MSBDLegCore_DMTitleRecordHandEnded(UIView *v, UIGestureRecognizerState s);
MSBD_INTERNAL id MSBDLegCore_DMCall(id obj, NSString *name);
MSBD_INTERNAL id MSBDLegCore_DMSBManager(const char *cls);
MSBD_INTERNAL NSString *MSBDLegCore_DMBoolStr(id obj, NSString *name);
MSBD_INTERNAL BOOL MSBDLegCore_DMGARefuses(NSString *what);
MSBD_INTERNAL void MSBDLegCore_DMRespringChecked(void);
MSBD_INTERNAL BOOL MSBDLegCore_DMAppNeedsFullScreen(NSString *bundleID);
MSBD_INTERNAL BOOL MSBDLegCore_DMWaitForContextMenu(NSString *key, dispatch_block_t again);
MSBD_INTERNAL void MSBDLegCore_DMPrewarmQuitClear(NSString *bundleID);
MSBD_INTERNAL void MSBDLegCore_DMQuitOpenedAgain(NSString *bundleID);
MSBD_INTERNAL void MSBDLegCore_DMForceQuitBundle(NSString *bundleID);
MSBD_INTERNAL SBApplication *MSBDLegCore_DMFrontApp(void);
MSBD_INTERNAL BOOL MSBDLegCore_DMEngineBuildTested(NSString *lib);
MSBD_INTERNAL BOOL MSBDLegCore_DMMilkyWayInstalled(void);
MSBD_INTERNAL NSString * __strong (*MSBDLegCore_gEnginePref_ref(void));
MSBD_INTERNAL int (*MSBDLegCore_gAerialFlavor_ref(void));
MSBD_INTERNAL int (*MSBDLegCore_gA5PrefsState_ref(void));
MSBD_INTERNAL NSMutableDictionary<NSString *, NSString *> * __strong (*MSBDLegCore_gAerialSelMap_ref(void));
MSBD_INTERNAL BOOL (*MSBDLegCore_gAerialMinimizeTakesTransform_ref(void));
MSBD_INTERNAL BOOL MSBDLegCore_DMAerialResolveObfuscated(NSMutableArray<NSString *> *missing);
MSBD_INTERNAL SEL MSBDLegCore_DMAerialSel(NSString *name);
MSBD_INTERNAL void MSBDLegCore_DMInstallDeathLog(void);
MSBD_INTERNAL BOOL MSBDLegCore_DMAerialBuildTested(void);
MSBD_INTERNAL BOOL (*MSBDLegCore_gAerialGuardWaiting_ref(void));
MSBD_INTERNAL BOOL MSBDLegCore_DMSpringBoardCrashedSince(time_t since);
MSBD_INTERNAL double MSBDLegCore_DMProcessAge(void);
MSBD_INTERNAL BOOL MSBDLegCore_DMWindowingEnabled(void);
MSBD_INTERNAL void MSBDLegCore_DMInvalidateEngineCache(void);
MSBD_INTERNAL DMEngine MSBDLegCore_DMActiveEngine(void);
MSBD_INTERNAL NSSet<NSString *> *MSBDLegCore_DMSMFitClosedKeys(id<NSFastEnumeration> keys, NSSet<NSString *> *present, NSSet<NSString *> *pending);
MSBD_INTERNAL BOOL (*MSBDLegCore_gSMCheckOK_ref(void));
MSBD_INTERNAL BOOL (*MSBDLegCore_gSMCheckDone_ref(void));
MSBD_INTERNAL NSString *MSBDLegCore_DMSMNormEncoding(const char *e);
MSBD_INTERNAL NSString *MSBDLegCore_DMSMSigOfMethod(Method m);
MSBD_INTERNAL NSArray *MSBDLegCore_DMSMRecentStages(void);
MSBD_INTERNAL NSDictionary *MSBDLegCore_DMSMStageItemsMap(id stage);
MSBD_INTERNAL NSString *MSBDLegCore_DMSMItemBundle(id item);
MSBD_INTERNAL BOOL MSBDLegCore_DMSMGestureLive(void);
MSBD_INTERNAL BOOL MSBDLegCore_DMSMEngine(void);
MSBD_INTERNAL BOOL MSBDLegCore_DMFitEnabled(void);
MSBD_INTERNAL BOOL (*MSBDLegCore_gLibraryTransitionHooked_ref(void));
MSBD_INTERNAL void MSBDLegCore_DMDismissLibraryForWindow(NSString *bundleID);
MSBD_INTERNAL void MSBDLegCore_DMLaunchAsWindow(NSString *bundleID);
MSBD_INTERNAL UIView * __strong (*MSBDLegCore_gCover_ref(void));
MSBD_INTERNAL UIWindow *MSBDLegCore_DMStatusBarWindow(void);
MSBD_INTERNAL void MSBDLegCore_DMCoverRemove(void);
MSBD_INTERNAL void MSBDLegCore_DMCoverFadeOut(NSTimeInterval delay);
MSBD_INTERNAL UIView *MSBDLegCore_DMFindMilkyWayWindow(NSString *bundleID);
MSBD_INTERNAL void MSBDLegCore_DMWaitFor(BOOL (^condition)(void), int tries, void (^done)(BOOL ok));
MSBD_INTERNAL BOOL MSBDLegCore_DMSwitcherVisible(void);
MSBD_INTERNAL BOOL (*MSBDLegCore_gWindowsUnderCover_ref(void));
MSBD_INTERNAL BOOL MSBDLegCore_DMSMStageManagerOnNow(void);
MSBD_INTERNAL BOOL (*MSBDLegCore_gMilkyWayHiddenForSwitcher_ref(void));
MSBD_INTERNAL void MSBDLegCore_DMSyncWindowFade(void);
MSBD_INTERNAL NSMutableDictionary<NSString *, NSValue *> * __strong (*MSBDLegCore_gLastWindowFrames_ref(void));
MSBD_INTERNAL UIView *MSBDLegCore_DMTopWindow(void);
MSBD_INTERNAL SBApplication *MSBDLegCore_DMAppForBundle(NSString *bundleID);
MSBD_INTERNAL NSString * __strong (*MSBDLegCore_gPendingFrontBundle_ref(void));
MSBD_INTERNAL CFTimeInterval (*MSBDLegCore_gPendingFrontUntil_ref(void));
MSBD_INTERNAL BOOL MSBDLegCore_DMWindowsOwnStatusBar(void);
MSBD_INTERNAL NSMutableDictionary<NSString *, NSValue *> * __strong (*MSBDLegCore_gZetsuFlexFrames_ref(void));
MSBD_INTERNAL NSMutableDictionary<NSString *, NSNumber *> * __strong (*MSBDLegCore_gSceneUpdateTime_ref(void));
MSBD_INTERNAL BOOL MSBDLegCore_DMSceneAlive(id scene);
MSBD_INTERNAL id MSBDLegCore_DMStageScene(UIView *stage, NSString *bundle);
MSBD_INTERNAL BOOL MSBDLegCore_DMSceneIsStageScene(id scene, NSString *bundle);
MSBD_INTERNAL id MSBDLegCore_DMSceneForBundle(NSString *bundleID);
MSBD_INTERNAL id MSBDLegCore_DMFrontBoardSceneForBundle(NSString *bundleID);
MSBD_INTERNAL UIColor * __strong (*MSBDLegCore_gVeilColor_ref(void));
MSBD_INTERNAL CFTimeInterval (*MSBDLegCore_gVeilColorTime_ref(void));
MSBD_INTERNAL UIView * __strong (*MSBDLegCore_gCoverSnap_ref(void));
MSBD_INTERNAL UIView * __strong (*MSBDLegCore_gStageCover_ref(void));
MSBD_INTERNAL UIView * __strong (*MSBDLegCore_gVeilSnap_ref(void));
MSBD_INTERNAL void MSBDLegCore_DMStageCoverRemove(void);
MSBD_INTERNAL UIView *MSBDLegCore_DMScreenStillCopy(UIView *still, CGRect bounds);
MSBD_INTERNAL void MSBDLegCore_DMStageCoverPrepare(BOOL forEntrance);
MSBD_INTERNAL NSString * __strong (*MSBDLegCore_gFullFrameGuardBundle_ref(void));
MSBD_INTERNAL CFTimeInterval (*MSBDLegCore_gFullFrameGuardUntil_ref(void));
MSBD_INTERNAL NSString * __strong (*MSBDLegCore_gGoingFullBundle_ref(void));
MSBD_INTERNAL CFTimeInterval (*MSBDLegCore_gGoingFullUntil_ref(void));
MSBD_INTERNAL void MSBDLegCore_DMAerialClose(NSString *bundleID);
MSBD_INTERNAL BOOL MSBDLegCore_DMScreenOnAndUnlocked(void);
MSBD_INTERNAL BOOL MSBDLegCore_DMKeepWindowedApp(id app, NSString *what);
MSBD_INTERNAL long MSBDLegCore_DMWantedSceneOrientationOf(id scene, long current);
MSBD_INTERNAL id MSBDLegCore_DMPortraitWindowSettings(id scene, id settings);
#if DEBUG
MSBD_INTERNAL int (*MSBDLegCore_gSwitcherStackLogs_ref(void));
#endif
MSBD_INTERNAL BOOL MSBDLegCore_DMSetSceneFrame(id scene, CGRect frame);
MSBD_INTERNAL BOOL MSBDLegCore_DMLockUp(id mgr);
MSBD_INTERNAL void MSBDLegCore_DMSnapInvalidate(void);
MSBD_INTERNAL NSArray<UIWindow *> *MSBDLegCore_DMAllWindows(void);
MSBD_INTERNAL NSArray<UIView *> *MSBDLegCore_DMAerialStages(void);
MSBD_INTERNAL NSArray<UIView *> *MSBDLegCore_DMAerialStagesAll(void);
MSBD_INTERNAL BOOL MSBDLegCore_DMWindowWorkNeeded(void);
MSBD_INTERNAL id MSBDLegCore_DMStageValue(UIView *stage, NSArray<NSString *> *keys);
MSBD_INTERNAL NSString *MSBDLegCore_DMStageBundle(UIView *stage);
MSBD_INTERNAL BOOL MSBDLegCore_DMBoolIvar(id obj, const char *name, BOOL *found);
MSBD_INTERNAL BOOL MSBDLegCore_DMStageMinimized(UIView *stage);
MSBD_INTERNAL UIView *MSBDLegCore_DMTopStage(void);
MSBD_INTERNAL UIView *MSBDLegCore_DMStageForBundle(NSString *bundleID);
MSBD_INTERNAL NSMutableSet<NSString *> * __strong (*MSBDLegCore_gFreeWindows_ref(void));
MSBD_INTERNAL BOOL MSBDLegCore_DMStageTakesPartInFit(UIView *s);
MSBD_INTERNAL BOOL MSBDLegCore_DMFitKeepsTile(UIView *s);
MSBD_INTERNAL NSMutableArray<NSString *> *MSBDLegCore_DMFitLeftAtCloseUp(NSArray<NSString *> *candidates);
MSBD_INTERNAL const void * (*MSBDLegCore_kStageFitAloneKey_ref(void));
MSBD_INTERNAL BOOL (*MSBDLegCore_gMoveKeepsOrder_ref(void));
MSBD_INTERNAL void MSBDLegCore_DMAerial5SyncState(UIView *stage, CGRect frame);
MSBD_INTERNAL void MSBDLegCore_DMRepairCollapsedStage(UIView *stage);
MSBD_INTERNAL void MSBDLegCore_DMSetStageFrameSafe(UIView *stage, CGRect f);
MSBD_INTERNAL void MSBDLegCore_DMAerialMoveStage(UIView *stage, CGRect target, void (^done)(void));
MSBD_INTERNAL BOOL MSBDLegCore_DMSnapOff(void);
MSBD_INTERNAL UIScreen *MSBDLegCore_DMSnapScreenOf(UIView *v);
MSBD_INTERNAL CGRect MSBDLegCore_DMDockSideKept(CGRect window, unsigned how);
MSBD_INTERNAL CGRect MSBDLegCore_DMSnapEngineWindow(UIView *st, CGRect window, unsigned how);
MSBD_INTERNAL void MSBDLegCore_DMBehindDockSet(NSString *bundle, BOOL behind, NSString *why);
MSBD_INTERNAL void MSBDLegCore_DMBehindDockMoveEnded(UIView *st);
MSBD_INTERNAL void MSBDLegCore_DMSnapMoveEnded(UIView *st);
MSBD_INTERNAL void MSBDLegCore_DMAttachWindowFocus(UIView *window);
MSBD_INTERNAL int MSBDLegCore_DMDockPositionRead(void);
MSBD_INTERNAL int MSBDLegCore_DMDockSideNow(CGSize screen);
MSBD_INTERNAL BOOL MSBDLegCore_DMDockAutoHideLive(BOOL *loaded);
MSBD_INTERNAL int (*MSBDLegCore_gDMDockAutoHideTaken_ref(void));
MSBD_INTERNAL void MSBDLegCore_DMDockAutoHideForgetDisplays(void);
MSBD_INTERNAL BOOL MSBDLegCore_DMDockRoomChangedSinceSave(void);
MSBD_INTERNAL int MSBDLegCore_DMDockAutoHideStoredOn(void);
MSBD_INTERNAL NSString *MSBDLegCore_DMSMNewestKeyIn(id stage);
MSBD_INTERNAL void MSBDLegCore_DMDockAutoHideSMPass(void);
MSBD_INTERNAL void MSBDLegCore_DMDockAutoHideDisplaysFollow(int ipadWant, NSString *why);
MSBD_INTERNAL void MSBDLegCore_DMDockAutoHideSyncSM(NSString *why);
MSBD_INTERNAL CGRect MSBDLegCore_DMUsableArea(void);
MSBD_INTERNAL BOOL MSBDLegCore_DMDockOnScreen(void);
MSBD_INTERNAL CGFloat MSBDLegCore_DMDockCenterX(void);
MSBD_INTERNAL CGRect MSBDLegCore_DMLayoutFrame(NSString *name);
MSBD_INTERNAL CGRect MSBDLegCore_DMLayoutFrameInArea(NSString *name, CGRect u, CGSize screen);
MSBD_INTERNAL CGRect MSBDLegCore_DMWindowSlotInArea(NSString *name, CGRect u, CGSize screen);
MSBD_INTERNAL int (*MSBDLegCore_gWindowSizeChoice_ref(void));
MSBD_INTERNAL BOOL (*MSBDLegCore_gNewWindowsFill_ref(void));
MSBD_INTERNAL int MSBDLegCore_DMAppSizeOf(NSString *bundle);
MSBD_INTERNAL CGRect MSBDLegCore_DMNewWindowFrame(void);
MSBD_INTERNAL CGRect MSBDLegCore_DMOpeningWindowFrameFor(NSString *bundle);
MSBD_INTERNAL NSMutableArray<NSString *> * __strong (*MSBDLegCore_gFitGroup_ref(void));
MSBD_INTERNAL NSMutableArray<NSString *> * __strong (*MSBDLegCore_gPrewarmQuitSet_ref(void));
MSBD_INTERNAL NSMutableDictionary<NSString *, NSString *> * __strong (*MSBDLegCore_gFitSlots_ref(void));
MSBD_INTERNAL void MSBDLegCore_DMFitGroupForget(NSString *bundleID);
MSBD_INTERNAL void MSBDLegCore_DMAssignDefaultSlots(void);
MSBD_INTERNAL void MSBDLegCore_DMAssignTilesKeepingPlaces(NSString *fresh);
MSBD_INTERNAL NSString *MSBDLegCore_DMTilesText(NSArray<NSString *> *order, NSDictionary<NSString *, NSString *> *slots);
MSBD_INTERNAL CGRect MSBDLegCore_DMSlotFrame(NSString *bundleID);
MSBD_INTERNAL NSString *MSBDLegCore_DMSlotNameForFrame(CGRect f);
MSBD_INTERNAL NSString * __strong (*MSBDLegCore_gA5EntranceBundle_ref(void));
MSBD_INTERNAL CGRect (*MSBDLegCore_gA5EntranceFrame_ref(void));
MSBD_INTERNAL CFTimeInterval (*MSBDLegCore_gA5EntranceAt_ref(void));
MSBD_INTERNAL BOOL MSBDLegCore_DMAerialAskedPlaceTake(NSString *bundle, CGRect *frame);
MSBD_INTERNAL BOOL MSBDLegCore_DMAerialGreenOpensNew(NSString *bundle);
MSBD_INTERNAL BOOL MSBDLegCore_DMWorkspaceIdle(void);
MSBD_INTERNAL void MSBDLegCore_DMOpenFullScreen(NSString *bundleID);
MSBD_INTERNAL NSString *MSBDLegCore_DMActiveBundleForLights(void);
MSBD_INTERNAL UIView *MSBDLegCore_DMMakeResizeGrip(void);
MSBD_INTERNAL UIColor *MSBDLegCore_DMResizeGripColorFor(NSString *bundleID, BOOL dark);
MSBD_INTERNAL const void * (*MSBDLegCore_kMWMinToldKey_ref(void));
MSBD_INTERNAL const void * (*MSBDLegCore_kMWDragTopLeftKey_ref(void));
MSBD_INTERNAL const void * (*MSBDLegCore_kMWDragStartSizeKey_ref(void));
MSBD_INTERNAL void MSBDLegCore_DMMWKeepMinSize(UIView *win);
MSBD_INTERNAL void MSBDLegCore_DMMWKeepStepRecord(UIView *win);
MSBD_INTERNAL void MSBDLegCore_DMRestyleWindowButtons(AXWindowView *w);
MSBD_INTERNAL CFTimeInterval (*MSBDLegCore_gLockingUntil_ref(void));
MSBD_INTERNAL const void * (*MSBDLegCore_kStageGestureKey_ref(void));
MSBD_INTERNAL const void * (*MSBDLegCore_kStageIntentSizeKey_ref(void));
MSBD_INTERNAL void MSBDLegCore_DMStageSetLayoutNote(UIView *st, id saved);
MSBD_INTERNAL void MSBDLegCore_DMSetStageIntent(UIView *stage, CGRect frame);
MSBD_INTERNAL void MSBDLegCore_DMDockPositionMoved(NSDictionary<NSString *, NSString *> *layouts);
MSBD_INTERNAL void MSBDLegCore_DMRememberStageFrame(UIView *stage);
MSBD_INTERNAL BOOL MSBDLegCore_DMA5MaskOld(void);
MSBD_INTERNAL void MSBDLegCore_DMStagePutBack(UIView *stage, CGRect frame);
MSBD_INTERNAL void MSBDLegCore_DMEnforceStageFrame(UIView *stage, NSString *why);
MSBD_INTERNAL CGRect MSBDLegCore_DMFitInto(CGRect f, CGRect usable);
MSBD_INTERNAL void MSBDLegCore_DMLayoutNoteHold(CFTimeInterval seconds);
MSBD_INTERNAL BOOL MSBDLegCore_DMLayoutNotesHeld(void);
MSBD_INTERNAL CGPoint MSBDLegCore_DMScreenToNative(CGPoint s, long orientation, CGSize native);
MSBD_INTERNAL CGFloat MSBDLegCore_DMKeyboardQuarterTurn(long appSide, long screenSide);
MSBD_INTERNAL long MSBDLegCore_DMSceneSide(id scene);
MSBD_INTERNAL void MSBDLegCore_DMAerialKeyboardOut(NSString *why);
MSBD_INTERNAL void MSBDLegCore_DMSpreadFitGroup(void);
MSBD_INTERNAL void MSBDLegCore_DMResignWindowedKeyboards(NSString *exceptBundle);
MSBD_INTERNAL void MSBDLegCore_DMAttachOutsideTaps(void);
MSBD_INTERNAL void MSBDLegCore_DMRegisterTouchListeners(void);
MSBD_INTERNAL void MSBDLegCore_DMSendWindowSize(NSString *bundleID, CGSize size);
MSBD_INTERNAL void MSBDLegCore_DMPublishWindowSizes(void);
MSBD_INTERNAL void MSBDLegCore_DMSaveWindowState(void);
MSBD_INTERNAL NSMutableDictionary<NSString *, NSArray<NSValue *> *> * __strong (*MSBDLegCore_gA5ProvisionalLast_ref(void));
MSBD_INTERNAL id MSBDLegCore_DMKeyboardHostOwningScene(UIView *host);
MSBD_INTERNAL NSString *MSBDLegCore_DMBundleOfSceneID(id scene);
MSBD_INTERNAL void MSBDLegCore_DMStageTrace(NSString *what, UIView *stage);
MSBD_INTERNAL void MSBDLegCore_DMAerialMinimizeBody(UIView *stage);
MSBD_INTERNAL const void * (*MSBDLegCore_kAerialHandStartKey_ref(void));
MSBD_INTERNAL void MSBDLegCore_DMAerialHandStart(UIView *stage, UIGestureRecognizer *g);
MSBD_INTERNAL void MSBDLegCore_DMAerialLockedNote(UIView *stage);
MSBD_INTERNAL BOOL MSBDLegCore_DMAerialPanBefore(UIView *stage, UIPanGestureRecognizer *g);
MSBD_INTERNAL void MSBDLegCore_DMAerialGestureAfter(UIView *stage, UIGestureRecognizer *g, BOOL wasPan);
MSBD_INTERNAL NSString *MSBDLegCore_DMCCStyleSwitchText(NSString *how);
MSBD_INTERNAL NSString *MSBDLegCore_DMBannerStyleSwitchText(NSString *how);
MSBD_INTERNAL BOOL MSBDLegCore_DMHasWindowFor(NSString *bundleID);
MSBD_INTERNAL BOOL MSBDLegCore_DMSpotlightShown(void);
MSBD_INTERNAL UIView * __strong (*MSBDLegCore_gOverlay_ref(void));
MSBD_INTERNAL long MSBDLegCore_DMRealInterfaceOrientation(void);
MSBD_INTERNAL void MSBDLegCore_DMSwitcherEnvCloseMenus(long long mode);
MSBD_INTERNAL UIUserInterfaceStyle MSBDLegCore_DMSystemInterfaceStyle(void);
MSBD_INTERNAL NSSet<NSString *> *MSBDLegCore_DMLiveRunningBundleIDs(void);
MSBD_INTERNAL void MSBDLegCore_DMLaunchIntoTile(NSString *bundleID, CGRect frame);
MSBD_INTERNAL void MSBDLegCore_DMDesktopTypingSwitcherEvent(long long mode);
MSBD_INTERNAL void MSBDLegCore_DMPromptForSide(UIView *stage, NSString *newBundle, NSString *leftBundle, NSString *rightBundle);
MSBD_INTERNAL void MSBDLegCore_DMPromptBeforeLaunch(NSString *newBundle, NSString *leftBundle, NSString *rightBundle, void (^launch)(CGRect frame));
MSBD_INTERNAL BOOL (*MSBDLegCore_gShowWindowButtons_ref(void));
MSBD_INTERNAL BOOL MSBDLegCore_DMTopEdgeTitleBarTouch(UITouch *t);
MSBD_INTERNAL const void * (*MSBDLegCore_kA5AttachedKey_ref(void));
MSBD_INTERNAL const void * (*MSBDLegCore_kA5GestureKey_ref(void));
MSBD_INTERNAL const void * (*MSBDLegCore_kA5SeenKey_ref(void));
MSBD_INTERNAL NSMutableSet<NSString *> * __strong (*MSBDLegCore_gA5Bundles_ref(void));
MSBD_INTERNAL const void * (*MSBDLegCore_kA5RimKey_ref(void));
MSBD_INTERNAL const void * (*MSBDLegCore_kA5ChromeKey_ref(void));
MSBD_INTERNAL const void * (*MSBDLegCore_kA5GripBLKey_ref(void));
MSBD_INTERNAL const void * (*MSBDLegCore_kA5GripBRKey_ref(void));
MSBD_INTERNAL const void * (*MSBDLegCore_kA5VeilKey_ref(void));
MSBD_INTERNAL int (*MSBDLegCore_gA5Rewrites_ref(void));
MSBD_INTERNAL void MSBDLegCore_DMA5Set(UIView *v, BOOL hidden, CGFloat alpha);
MSBD_INTERNAL BOOL MSBDLegCore_DMA5ViewCovered(UIView *stage, UIView *v);
MSBD_INTERNAL BOOL MSBDLegCore_DMWelcomePref(CFStringRef key);
MSBD_INTERNAL void MSBDLegCore_DMWelcomeSetPref(CFStringRef key, CFPropertyListRef value);
MSBD_INTERNAL void MSBDLegCore_DMWelcomeDismissForLock(void);
MSBD_INTERNAL BOOL MSBDLegCore_DMCoverSheetShown(void);
MSBD_INTERNAL CGFloat MSBDLegCore_DMTopLimit(void);
MSBD_INTERNAL CGFloat MSBDLegCore_DMAutoHideTitleShiftOf(UIView *stage);
MSBD_INTERNAL void MSBDLegCore_DMAutoHideBeforeRetile(void);
MSBD_INTERNAL void MSBDLegCore_DMAutoHideAfterRetile(void);
MSBD_INTERNAL CGFloat MSBDLegCore_DMAutoHideShiftOf(UIView *stage);
MSBD_INTERNAL NSString *MSBDLegCore_DMSMStatePath(void);
MSBD_INTERNAL void MSBDLegCore_DMSMStateWrite(void);
MSBD_INTERNAL void MSBDLegCore_DMSMMinimizedLook(void);
MSBD_INTERNAL void MSBDLegCore_DMSMSeenLook(BOOL now);
MSBD_INTERNAL void MSBDLegCore_DMSMClosedLook(NSString *app);
MSBD_INTERNAL void MSBDLegCore_DMSMClosedPlaceForgetApp(NSString *bundle, NSString *why);
MSBD_INTERNAL UIView *MSBDLegCore_DMSMDockIconViewFor(NSString *bundle);
MSBD_INTERNAL UIView *MSBDLegCore_DMSMDockViewForTarget(void);
MSBD_INTERNAL id MSBDLegCore_DMSMStageOf(NSString *key);
MSBD_INTERNAL id MSBDLegCore_DMSMShownMainStage(void);
MSBD_INTERNAL NSString *MSBDLegCore_DMSMItemKey(id item);
MSBD_INTERNAL id MSBDLegCore_DMSMItemFor(id stage, NSString *key, id *attrsOut);
MSBD_INTERNAL void MSBDLegCore_DMSMFitHiddenStages(id onScreen, NSDictionary<NSString *, NSString *> *layouts, NSDictionary<NSString *, NSDictionary *> *places);
MSBD_INTERNAL BOOL MSBDLegCore_DMSMSetFullScreenInStage(NSString *key, BOOL front);
MSBD_INTERNAL BOOL MSBDLegCore_DMSMAttrsFullScreen(id attrs);
MSBD_INTERNAL BOOL MSBDLegCore_DMSMPreZoomHas(NSString *key);
MSBD_INTERNAL NSString *MSBDLegCore_DMSMFullScreenBundle(void);
MSBD_INTERNAL BOOL MSBDLegCore_DMSMFrontIsFullScreen(void);
MSBD_INTERNAL void MSBDLegCore_DMSMBarsForEnvironment(long long mode);
MSBD_INTERNAL NSArray<NSString *> *MSBDLegCore_DMSMWindowKeys(void);
MSBD_INTERNAL id MSBDLegCore_DMSMWorkingStage(void);
MSBD_INTERNAL id MSBDLegCore_DMSMIPadStageShown(void);
MSBD_INTERNAL id MSBDLegCore_DMSMStageDisplayIdentity(id stage);
MSBD_INTERNAL BOOL MSBDLegCore_DMSMIsMainIdentity(id identity);
MSBD_INTERNAL NSDictionary<NSString *, NSValue *> *MSBDLegCore_DMSMOpenWindowFrames(void);
MSBD_INTERNAL CGRect MSBDLegCore_DMSMUsableAreaForIdentity(id identity, CGSize *screenOut);
MSBD_INTERNAL BOOL MSBDLegCore_DMSMApplyLayouts(NSDictionary<NSString *, NSString *> *keyToLayout);
MSBD_INTERNAL BOOL MSBDLegCore_DMSMApplyPlacesMarkedIn(NSDictionary<NSString *, id> *bundleToLayout, id stage, NSSet<NSString *> *placedByUser);
MSBD_INTERNAL BOOL MSBDLegCore_DMSMWorkspaceBusy(void);
MSBD_INTERNAL void MSBDLegCore_DMSMBarsSettleSoon(NSString *why);
MSBD_INTERNAL BOOL MSBDLegCore_DMSMTurnSettling(void);
MSBD_INTERNAL void MSBDLegCore_DMSMSpreadFit(int tries);
MSBD_INTERNAL BOOL MSBDLegCore_DMSMDeskIsFaded(void);
MSBD_INTERNAL void MSBDLegCore_DMSMDeskSyncFade(void);
MSBD_INTERNAL void MSBDLegCore_DMSMCardsSwitcherEnv(long long mode);
MSBD_INTERNAL void MSBDLegCore_DMSMHookBottomInsets17(void);
MSBD_INTERNAL void MSBDLegCore_DMDockNotePositionResetForBarSync(void);
MSBD_INTERNAL void MSBDLegCore_DMTitleTapAttach(UIView *bar, int kind);
MSBD_INTERNAL void MSBDLegCore_DMEngineRaise(UIView *stage, NSString *why);
MSBD_INTERNAL NSString *MSBDLegCore_DMPinStageKeyForBundle(NSString *bundle);
MSBD_INTERNAL void MSBDLegCore_DMPinSyncBarButton(UIView *bar, NSString *pinKey, BOOL lightsOnRight, BOOL activeLook);
MSBD_INTERNAL void MSBDLegCore_DMPinSyncAerial5Stage(UIView *stage, CGRect lightsFrame, BOOL hide);
MSBD_INTERNAL BOOL MSBDLegCore_DMWindowPinHasVisibleStageOnEngine(void);
MSBD_INTERNAL UIView *MSBDLegCore_DMWindowPinActiveStage(UIView *top);
MSBD_INTERNAL void MSBDLegCore_DMWindowPinApplyZetsuLevels(NSArray<UIWindow *> *ordered, CGFloat unpinnedTop);
MSBD_INTERNAL BOOL MSBDLegCore_DMShowResizeHandlesForStage(UIView *w);
MSBD_INTERNAL UIView *MSBDLegCore_DMKeepCoveredActive(UIView *top);
MSBD_INTERNAL void MSBDLegCore_DMKeepCoveredByHand(UIView *v);

#ifdef LEGACY_ENGINES_MODULE_TU
#define _logos_orig$_ungrouped$FBScene$updateSettings$withTransitionContext$ MSBDLegCore_FBSceneOrigUpdateSettings
#define MSBDWindowEngineSettingsPath MSBDLegCore_MSBDWindowEngineSettingsPath
#define MSBDFocusBareTypes MSBDLegCore_MSBDFocusBareTypes
#define MSBDSmoothMaxBefore MSBDLegCore_MSBDSmoothMaxBefore
#define MSBDSmoothAdvance MSBDLegCore_MSBDSmoothAdvance
#define DMButtonPointerEffects MSBDLegCore_DMButtonPointerEffects
#define gDMDockPosition (*MSBDLegCore_gDMDockPosition_ref())
#define gDMWindowsRoomPending (*MSBDLegCore_gDMWindowsRoomPending_ref())
#define gSMIPadDesktopScope (*MSBDLegCore_gSMIPadDesktopScope_ref())
#define kMilkyWayCorner (*MSBDLegCore_kMilkyWayCorner_ref())
#define gStyleMilkyWay (*MSBDLegCore_gStyleMilkyWay_ref())
#define DMMakeLightDot MSBDLegCore_DMMakeLightDot
#define DMLightGroupAttach MSBDLegCore_DMLightGroupAttach
#define gSidePromptCtx (*MSBDLegCore_gSidePromptCtx_ref())
#define gSMFitSlots (*MSBDLegCore_gSMFitSlots_ref())
#define gSMFreeWindows (*MSBDLegCore_gSMFreeWindows_ref())
#define gSMBehindDock (*MSBDLegCore_gSMBehindDock_ref())
#define kSMBarH (*MSBDLegCore_kSMBarH_ref())
#define gDMScreenOff (*MSBDLegCore_gDMScreenOff_ref())
#define gDMScreenOffAt (*MSBDLegCore_gDMScreenOffAt_ref())
#define gStockBar (*MSBDLegCore_gStockBar_ref())
#define DMStockBarPending MSBDLegCore_DMStockBarPending
#define DMAutoHideTopEdgeTouch MSBDLegCore_DMAutoHideTopEdgeTouch
#define gKbBarOnly (*MSBDLegCore_gKbBarOnly_ref())
#define DMTitleRecordHandEnded MSBDLegCore_DMTitleRecordHandEnded
#define DMCall MSBDLegCore_DMCall
#define DMSBManager MSBDLegCore_DMSBManager
#define DMBoolStr MSBDLegCore_DMBoolStr
#define DMGARefuses MSBDLegCore_DMGARefuses
#define DMRespringChecked MSBDLegCore_DMRespringChecked
#define DMAppNeedsFullScreen MSBDLegCore_DMAppNeedsFullScreen
#define DMWaitForContextMenu MSBDLegCore_DMWaitForContextMenu
#define DMPrewarmQuitClear MSBDLegCore_DMPrewarmQuitClear
#define DMQuitOpenedAgain MSBDLegCore_DMQuitOpenedAgain
#define DMForceQuitBundle MSBDLegCore_DMForceQuitBundle
#define DMFrontApp MSBDLegCore_DMFrontApp
#define DMEngineBuildTested MSBDLegCore_DMEngineBuildTested
#define DMMilkyWayInstalled MSBDLegCore_DMMilkyWayInstalled
#define gEnginePref (*MSBDLegCore_gEnginePref_ref())
#define gAerialFlavor (*MSBDLegCore_gAerialFlavor_ref())
#define gA5PrefsState (*MSBDLegCore_gA5PrefsState_ref())
#define gAerialSelMap (*MSBDLegCore_gAerialSelMap_ref())
#define gAerialMinimizeTakesTransform (*MSBDLegCore_gAerialMinimizeTakesTransform_ref())
#define DMAerialResolveObfuscated MSBDLegCore_DMAerialResolveObfuscated
#define DMAerialSel MSBDLegCore_DMAerialSel
#define DMInstallDeathLog MSBDLegCore_DMInstallDeathLog
#define DMAerialBuildTested MSBDLegCore_DMAerialBuildTested
#define gAerialGuardWaiting (*MSBDLegCore_gAerialGuardWaiting_ref())
#define DMSpringBoardCrashedSince MSBDLegCore_DMSpringBoardCrashedSince
#define DMProcessAge MSBDLegCore_DMProcessAge
#define DMWindowingEnabled MSBDLegCore_DMWindowingEnabled
#define DMInvalidateEngineCache MSBDLegCore_DMInvalidateEngineCache
#define DMActiveEngine MSBDLegCore_DMActiveEngine
#define DMSMFitClosedKeys MSBDLegCore_DMSMFitClosedKeys
#define gSMCheckOK (*MSBDLegCore_gSMCheckOK_ref())
#define gSMCheckDone (*MSBDLegCore_gSMCheckDone_ref())
#define DMSMNormEncoding MSBDLegCore_DMSMNormEncoding
#define DMSMSigOfMethod MSBDLegCore_DMSMSigOfMethod
#define DMSMRecentStages MSBDLegCore_DMSMRecentStages
#define DMSMStageItemsMap MSBDLegCore_DMSMStageItemsMap
#define DMSMItemBundle MSBDLegCore_DMSMItemBundle
#define DMSMGestureLive MSBDLegCore_DMSMGestureLive
#define DMSMEngine MSBDLegCore_DMSMEngine
#define DMFitEnabled MSBDLegCore_DMFitEnabled
#define gLibraryTransitionHooked (*MSBDLegCore_gLibraryTransitionHooked_ref())
#define DMDismissLibraryForWindow MSBDLegCore_DMDismissLibraryForWindow
#define DMLaunchAsWindow MSBDLegCore_DMLaunchAsWindow
#define gCover (*MSBDLegCore_gCover_ref())
#define DMStatusBarWindow MSBDLegCore_DMStatusBarWindow
#define DMCoverRemove MSBDLegCore_DMCoverRemove
#define DMCoverFadeOut MSBDLegCore_DMCoverFadeOut
#define DMFindMilkyWayWindow MSBDLegCore_DMFindMilkyWayWindow
#define DMWaitFor MSBDLegCore_DMWaitFor
#define DMSwitcherVisible MSBDLegCore_DMSwitcherVisible
#define gWindowsUnderCover (*MSBDLegCore_gWindowsUnderCover_ref())
#define DMSMStageManagerOnNow MSBDLegCore_DMSMStageManagerOnNow
#define gMilkyWayHiddenForSwitcher (*MSBDLegCore_gMilkyWayHiddenForSwitcher_ref())
#define DMSyncWindowFade MSBDLegCore_DMSyncWindowFade
#define gLastWindowFrames (*MSBDLegCore_gLastWindowFrames_ref())
#define DMTopWindow MSBDLegCore_DMTopWindow
#define DMAppForBundle MSBDLegCore_DMAppForBundle
#define gPendingFrontBundle (*MSBDLegCore_gPendingFrontBundle_ref())
#define gPendingFrontUntil (*MSBDLegCore_gPendingFrontUntil_ref())
#define DMWindowsOwnStatusBar MSBDLegCore_DMWindowsOwnStatusBar
#define gZetsuFlexFrames (*MSBDLegCore_gZetsuFlexFrames_ref())
#define gSceneUpdateTime (*MSBDLegCore_gSceneUpdateTime_ref())
#define DMSceneAlive MSBDLegCore_DMSceneAlive
#define DMStageScene MSBDLegCore_DMStageScene
#define DMSceneIsStageScene MSBDLegCore_DMSceneIsStageScene
#define DMSceneForBundle MSBDLegCore_DMSceneForBundle
#define DMFrontBoardSceneForBundle MSBDLegCore_DMFrontBoardSceneForBundle
#define gVeilColor (*MSBDLegCore_gVeilColor_ref())
#define gVeilColorTime (*MSBDLegCore_gVeilColorTime_ref())
#define gCoverSnap (*MSBDLegCore_gCoverSnap_ref())
#define gStageCover (*MSBDLegCore_gStageCover_ref())
#define gVeilSnap (*MSBDLegCore_gVeilSnap_ref())
#define DMStageCoverRemove MSBDLegCore_DMStageCoverRemove
#define DMScreenStillCopy MSBDLegCore_DMScreenStillCopy
#define DMStageCoverPrepare MSBDLegCore_DMStageCoverPrepare
#define gFullFrameGuardBundle (*MSBDLegCore_gFullFrameGuardBundle_ref())
#define gFullFrameGuardUntil (*MSBDLegCore_gFullFrameGuardUntil_ref())
#define gGoingFullBundle (*MSBDLegCore_gGoingFullBundle_ref())
#define gGoingFullUntil (*MSBDLegCore_gGoingFullUntil_ref())
#define DMAerialClose MSBDLegCore_DMAerialClose
#define DMScreenOnAndUnlocked MSBDLegCore_DMScreenOnAndUnlocked
#define DMKeepWindowedApp MSBDLegCore_DMKeepWindowedApp
#define DMWantedSceneOrientationOf MSBDLegCore_DMWantedSceneOrientationOf
#define DMPortraitWindowSettings MSBDLegCore_DMPortraitWindowSettings
#if DEBUG
#define gSwitcherStackLogs (*MSBDLegCore_gSwitcherStackLogs_ref())
#endif
#define DMSetSceneFrame MSBDLegCore_DMSetSceneFrame
#define DMLockUp MSBDLegCore_DMLockUp
#define DMSnapInvalidate MSBDLegCore_DMSnapInvalidate
#define DMAllWindows MSBDLegCore_DMAllWindows
#define DMAerialStages MSBDLegCore_DMAerialStages
#define DMAerialStagesAll MSBDLegCore_DMAerialStagesAll
#define DMWindowWorkNeeded MSBDLegCore_DMWindowWorkNeeded
#define DMStageValue MSBDLegCore_DMStageValue
#define DMStageBundle MSBDLegCore_DMStageBundle
#define DMBoolIvar MSBDLegCore_DMBoolIvar
#define DMStageMinimized MSBDLegCore_DMStageMinimized
#define DMTopStage MSBDLegCore_DMTopStage
#define DMStageForBundle MSBDLegCore_DMStageForBundle
#define gFreeWindows (*MSBDLegCore_gFreeWindows_ref())
#define DMStageTakesPartInFit MSBDLegCore_DMStageTakesPartInFit
#define DMFitKeepsTile MSBDLegCore_DMFitKeepsTile
#define DMFitLeftAtCloseUp MSBDLegCore_DMFitLeftAtCloseUp
#define kStageFitAloneKey (*MSBDLegCore_kStageFitAloneKey_ref())
#define gMoveKeepsOrder (*MSBDLegCore_gMoveKeepsOrder_ref())
#define DMAerial5SyncState MSBDLegCore_DMAerial5SyncState
#define DMRepairCollapsedStage MSBDLegCore_DMRepairCollapsedStage
#define DMSetStageFrameSafe MSBDLegCore_DMSetStageFrameSafe
#define DMAerialMoveStage MSBDLegCore_DMAerialMoveStage
#define DMSnapOff MSBDLegCore_DMSnapOff
#define DMSnapScreenOf MSBDLegCore_DMSnapScreenOf
#define DMDockSideKept MSBDLegCore_DMDockSideKept
#define DMSnapEngineWindow MSBDLegCore_DMSnapEngineWindow
#define DMBehindDockSet MSBDLegCore_DMBehindDockSet
#define DMBehindDockMoveEnded MSBDLegCore_DMBehindDockMoveEnded
#define DMSnapMoveEnded MSBDLegCore_DMSnapMoveEnded
#define DMAttachWindowFocus MSBDLegCore_DMAttachWindowFocus
#define DMDockPositionRead MSBDLegCore_DMDockPositionRead
#define DMDockSideNow MSBDLegCore_DMDockSideNow
#define DMDockAutoHideLive MSBDLegCore_DMDockAutoHideLive
#define gDMDockAutoHideTaken (*MSBDLegCore_gDMDockAutoHideTaken_ref())
#define DMDockAutoHideForgetDisplays MSBDLegCore_DMDockAutoHideForgetDisplays
#define DMDockRoomChangedSinceSave MSBDLegCore_DMDockRoomChangedSinceSave
#define DMDockAutoHideStoredOn MSBDLegCore_DMDockAutoHideStoredOn
#define DMSMNewestKeyIn MSBDLegCore_DMSMNewestKeyIn
#define DMDockAutoHideSMPass MSBDLegCore_DMDockAutoHideSMPass
#define DMDockAutoHideDisplaysFollow MSBDLegCore_DMDockAutoHideDisplaysFollow
#define DMDockAutoHideSyncSM MSBDLegCore_DMDockAutoHideSyncSM
#define DMUsableArea MSBDLegCore_DMUsableArea
#define DMDockOnScreen MSBDLegCore_DMDockOnScreen
#define DMDockCenterX MSBDLegCore_DMDockCenterX
#define DMLayoutFrame MSBDLegCore_DMLayoutFrame
#define DMLayoutFrameInArea MSBDLegCore_DMLayoutFrameInArea
#define DMWindowSlotInArea MSBDLegCore_DMWindowSlotInArea
#define gWindowSizeChoice (*MSBDLegCore_gWindowSizeChoice_ref())
#define gNewWindowsFill (*MSBDLegCore_gNewWindowsFill_ref())
#define DMAppSizeOf MSBDLegCore_DMAppSizeOf
#define DMNewWindowFrame MSBDLegCore_DMNewWindowFrame
#define DMOpeningWindowFrameFor MSBDLegCore_DMOpeningWindowFrameFor
#define gFitGroup (*MSBDLegCore_gFitGroup_ref())
#define gPrewarmQuitSet (*MSBDLegCore_gPrewarmQuitSet_ref())
#define gFitSlots (*MSBDLegCore_gFitSlots_ref())
#define DMFitGroupForget MSBDLegCore_DMFitGroupForget
#define DMAssignDefaultSlots MSBDLegCore_DMAssignDefaultSlots
#define DMAssignTilesKeepingPlaces MSBDLegCore_DMAssignTilesKeepingPlaces
#define DMTilesText MSBDLegCore_DMTilesText
#define DMSlotFrame MSBDLegCore_DMSlotFrame
#define DMSlotNameForFrame MSBDLegCore_DMSlotNameForFrame
#define gA5EntranceBundle (*MSBDLegCore_gA5EntranceBundle_ref())
#define gA5EntranceFrame (*MSBDLegCore_gA5EntranceFrame_ref())
#define gA5EntranceAt (*MSBDLegCore_gA5EntranceAt_ref())
#define DMAerialAskedPlaceTake MSBDLegCore_DMAerialAskedPlaceTake
#define DMAerialGreenOpensNew MSBDLegCore_DMAerialGreenOpensNew
#define DMWorkspaceIdle MSBDLegCore_DMWorkspaceIdle
#define DMOpenFullScreen MSBDLegCore_DMOpenFullScreen
#define DMActiveBundleForLights MSBDLegCore_DMActiveBundleForLights
#define DMMakeResizeGrip MSBDLegCore_DMMakeResizeGrip
#define DMResizeGripColorFor MSBDLegCore_DMResizeGripColorFor
#define kMWMinToldKey (*MSBDLegCore_kMWMinToldKey_ref())
#define kMWDragTopLeftKey (*MSBDLegCore_kMWDragTopLeftKey_ref())
#define kMWDragStartSizeKey (*MSBDLegCore_kMWDragStartSizeKey_ref())
#define DMMWKeepMinSize MSBDLegCore_DMMWKeepMinSize
#define DMMWKeepStepRecord MSBDLegCore_DMMWKeepStepRecord
#define DMRestyleWindowButtons MSBDLegCore_DMRestyleWindowButtons
#define gLockingUntil (*MSBDLegCore_gLockingUntil_ref())
#define kStageGestureKey (*MSBDLegCore_kStageGestureKey_ref())
#define kStageIntentSizeKey (*MSBDLegCore_kStageIntentSizeKey_ref())
#define DMStageSetLayoutNote MSBDLegCore_DMStageSetLayoutNote
#define DMSetStageIntent MSBDLegCore_DMSetStageIntent
#define DMDockPositionMoved MSBDLegCore_DMDockPositionMoved
#define DMRememberStageFrame MSBDLegCore_DMRememberStageFrame
#define DMA5MaskOld MSBDLegCore_DMA5MaskOld
#define DMStagePutBack MSBDLegCore_DMStagePutBack
#define DMEnforceStageFrame MSBDLegCore_DMEnforceStageFrame
#define DMFitInto MSBDLegCore_DMFitInto
#define DMLayoutNoteHold MSBDLegCore_DMLayoutNoteHold
#define DMLayoutNotesHeld MSBDLegCore_DMLayoutNotesHeld
#define DMScreenToNative MSBDLegCore_DMScreenToNative
#define DMKeyboardQuarterTurn MSBDLegCore_DMKeyboardQuarterTurn
#define DMSceneSide MSBDLegCore_DMSceneSide
#define DMAerialKeyboardOut MSBDLegCore_DMAerialKeyboardOut
#define DMSpreadFitGroup MSBDLegCore_DMSpreadFitGroup
#define DMResignWindowedKeyboards MSBDLegCore_DMResignWindowedKeyboards
#define DMAttachOutsideTaps MSBDLegCore_DMAttachOutsideTaps
#define DMRegisterTouchListeners MSBDLegCore_DMRegisterTouchListeners
#define DMSendWindowSize MSBDLegCore_DMSendWindowSize
#define DMPublishWindowSizes MSBDLegCore_DMPublishWindowSizes
#define DMSaveWindowState MSBDLegCore_DMSaveWindowState
#define gA5ProvisionalLast (*MSBDLegCore_gA5ProvisionalLast_ref())
#define DMKeyboardHostOwningScene MSBDLegCore_DMKeyboardHostOwningScene
#define DMBundleOfSceneID MSBDLegCore_DMBundleOfSceneID
#define DMStageTrace MSBDLegCore_DMStageTrace
#define DMAerialMinimizeBody MSBDLegCore_DMAerialMinimizeBody
#define kAerialHandStartKey (*MSBDLegCore_kAerialHandStartKey_ref())
#define DMAerialHandStart MSBDLegCore_DMAerialHandStart
#define DMAerialLockedNote MSBDLegCore_DMAerialLockedNote
#define DMAerialPanBefore MSBDLegCore_DMAerialPanBefore
#define DMAerialGestureAfter MSBDLegCore_DMAerialGestureAfter
#define DMCCStyleSwitchText MSBDLegCore_DMCCStyleSwitchText
#define DMBannerStyleSwitchText MSBDLegCore_DMBannerStyleSwitchText
#define DMHasWindowFor MSBDLegCore_DMHasWindowFor
#define DMSpotlightShown MSBDLegCore_DMSpotlightShown
#define gOverlay (*MSBDLegCore_gOverlay_ref())
#define DMRealInterfaceOrientation MSBDLegCore_DMRealInterfaceOrientation
#define DMSwitcherEnvCloseMenus MSBDLegCore_DMSwitcherEnvCloseMenus
#define DMSystemInterfaceStyle MSBDLegCore_DMSystemInterfaceStyle
#define DMLiveRunningBundleIDs MSBDLegCore_DMLiveRunningBundleIDs
#define DMLaunchIntoTile MSBDLegCore_DMLaunchIntoTile
#define DMDesktopTypingSwitcherEvent MSBDLegCore_DMDesktopTypingSwitcherEvent
#define DMPromptForSide MSBDLegCore_DMPromptForSide
#define DMPromptBeforeLaunch MSBDLegCore_DMPromptBeforeLaunch
#define gShowWindowButtons (*MSBDLegCore_gShowWindowButtons_ref())
#define DMTopEdgeTitleBarTouch MSBDLegCore_DMTopEdgeTitleBarTouch
#define kA5AttachedKey (*MSBDLegCore_kA5AttachedKey_ref())
#define kA5GestureKey (*MSBDLegCore_kA5GestureKey_ref())
#define kA5SeenKey (*MSBDLegCore_kA5SeenKey_ref())
#define gA5Bundles (*MSBDLegCore_gA5Bundles_ref())
#define kA5RimKey (*MSBDLegCore_kA5RimKey_ref())
#define kA5ChromeKey (*MSBDLegCore_kA5ChromeKey_ref())
#define kA5GripBLKey (*MSBDLegCore_kA5GripBLKey_ref())
#define kA5GripBRKey (*MSBDLegCore_kA5GripBRKey_ref())
#define kA5VeilKey (*MSBDLegCore_kA5VeilKey_ref())
#define gA5Rewrites (*MSBDLegCore_gA5Rewrites_ref())
#define DMA5Set MSBDLegCore_DMA5Set
#define DMA5ViewCovered MSBDLegCore_DMA5ViewCovered
#define DMWelcomePref MSBDLegCore_DMWelcomePref
#define DMWelcomeSetPref MSBDLegCore_DMWelcomeSetPref
#define DMWelcomeDismissForLock MSBDLegCore_DMWelcomeDismissForLock
#define DMCoverSheetShown MSBDLegCore_DMCoverSheetShown
#define DMTopLimit MSBDLegCore_DMTopLimit
#define DMAutoHideTitleShiftOf MSBDLegCore_DMAutoHideTitleShiftOf
#define DMAutoHideBeforeRetile MSBDLegCore_DMAutoHideBeforeRetile
#define DMAutoHideAfterRetile MSBDLegCore_DMAutoHideAfterRetile
#define DMAutoHideShiftOf MSBDLegCore_DMAutoHideShiftOf
#define DMSMStatePath MSBDLegCore_DMSMStatePath
#define DMSMStateWrite MSBDLegCore_DMSMStateWrite
#define DMSMMinimizedLook MSBDLegCore_DMSMMinimizedLook
#define DMSMSeenLook MSBDLegCore_DMSMSeenLook
#define DMSMClosedLook MSBDLegCore_DMSMClosedLook
#define DMSMClosedPlaceForgetApp MSBDLegCore_DMSMClosedPlaceForgetApp
#define DMSMDockIconViewFor MSBDLegCore_DMSMDockIconViewFor
#define DMSMDockViewForTarget MSBDLegCore_DMSMDockViewForTarget
#define DMSMStageOf MSBDLegCore_DMSMStageOf
#define DMSMShownMainStage MSBDLegCore_DMSMShownMainStage
#define DMSMItemKey MSBDLegCore_DMSMItemKey
#define DMSMItemFor MSBDLegCore_DMSMItemFor
#define DMSMFitHiddenStages MSBDLegCore_DMSMFitHiddenStages
#define DMSMSetFullScreenInStage MSBDLegCore_DMSMSetFullScreenInStage
#define DMSMAttrsFullScreen MSBDLegCore_DMSMAttrsFullScreen
#define DMSMPreZoomHas MSBDLegCore_DMSMPreZoomHas
#define DMSMFullScreenBundle MSBDLegCore_DMSMFullScreenBundle
#define DMSMFrontIsFullScreen MSBDLegCore_DMSMFrontIsFullScreen
#define DMSMBarsForEnvironment MSBDLegCore_DMSMBarsForEnvironment
#define DMSMWindowKeys MSBDLegCore_DMSMWindowKeys
#define DMSMWorkingStage MSBDLegCore_DMSMWorkingStage
#define DMSMIPadStageShown MSBDLegCore_DMSMIPadStageShown
#define DMSMStageDisplayIdentity MSBDLegCore_DMSMStageDisplayIdentity
#define DMSMIsMainIdentity MSBDLegCore_DMSMIsMainIdentity
#define DMSMOpenWindowFrames MSBDLegCore_DMSMOpenWindowFrames
#define DMSMUsableAreaForIdentity MSBDLegCore_DMSMUsableAreaForIdentity
#define DMSMApplyLayouts MSBDLegCore_DMSMApplyLayouts
#define DMSMApplyPlacesMarkedIn MSBDLegCore_DMSMApplyPlacesMarkedIn
#define DMSMWorkspaceBusy MSBDLegCore_DMSMWorkspaceBusy
#define DMSMBarsSettleSoon MSBDLegCore_DMSMBarsSettleSoon
#define DMSMTurnSettling MSBDLegCore_DMSMTurnSettling
#define DMSMSpreadFit MSBDLegCore_DMSMSpreadFit
#define DMSMDeskIsFaded MSBDLegCore_DMSMDeskIsFaded
#define DMSMDeskSyncFade MSBDLegCore_DMSMDeskSyncFade
#define DMSMCardsSwitcherEnv MSBDLegCore_DMSMCardsSwitcherEnv
#define DMSMHookBottomInsets17 MSBDLegCore_DMSMHookBottomInsets17
#define DMDockNotePositionResetForBarSync MSBDLegCore_DMDockNotePositionResetForBarSync
#define DMTitleTapAttach MSBDLegCore_DMTitleTapAttach
#define DMEngineRaise MSBDLegCore_DMEngineRaise
#define DMPinStageKeyForBundle MSBDLegCore_DMPinStageKeyForBundle
#define DMPinSyncBarButton MSBDLegCore_DMPinSyncBarButton
#define DMPinSyncAerial5Stage MSBDLegCore_DMPinSyncAerial5Stage
#define DMWindowPinHasVisibleStageOnEngine MSBDLegCore_DMWindowPinHasVisibleStageOnEngine
#define DMWindowPinActiveStage MSBDLegCore_DMWindowPinActiveStage
#define DMWindowPinApplyZetsuLevels MSBDLegCore_DMWindowPinApplyZetsuLevels
#define DMShowResizeHandlesForStage MSBDLegCore_DMShowResizeHandlesForStage
#define DMKeepCoveredActive MSBDLegCore_DMKeepCoveredActive
#define DMKeepCoveredByHand MSBDLegCore_DMKeepCoveredByHand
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
