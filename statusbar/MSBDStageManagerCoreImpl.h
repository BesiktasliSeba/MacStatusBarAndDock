// MSBDStageManagerCoreImpl.h -- included at the end of StatusBar.x only: the hidden trampolines MSBDStageManager.h declares.
#pragma once
#import "MSBDStageManager.h"

MSBD_INTERNAL DMEngine MSBDStageCore_DMActiveEngine(void) { return DMActiveEngine(); }
MSBD_INTERNAL NSArray<UIView *> * MSBDStageCore_DMAerialStagesAll(void) { return DMAerialStagesAll(); }
MSBD_INTERNAL NSArray<UIWindow *> * MSBDStageCore_DMAllWindows(void) { return DMAllWindows(); }
MSBD_INTERNAL BOOL MSBDStageCore_DMAppNeedsFullScreen(NSString *bundleID) { return DMAppNeedsFullScreen(bundleID); }
MSBD_INTERNAL int MSBDStageCore_DMAppSizeOf(NSString *bundle) { return DMAppSizeOf(bundle); }
MSBD_INTERNAL void MSBDStageCore_DMApplyControlCenterScale(void) { DMApplyControlCenterScale(); }
MSBD_INTERNAL void MSBDStageCore_DMApplyWindowLevel(void) { DMApplyWindowLevel(); }
MSBD_INTERNAL BOOL MSBDStageCore_DMAutoHideLayout(void) { return DMAutoHideLayout(); }
MSBD_INTERNAL BOOL MSBDStageCore_DMButtonPointerEffects(void) { return DMButtonPointerEffects(); }
MSBD_INTERNAL id MSBDStageCore_DMCall(id obj, NSString *name) { return DMCall(obj, name); }
MSBD_INTERNAL CGFloat MSBDStageCore_DMCenterTopFor(CGSize screen) { return DMCenterTopFor(screen); }
MSBD_INTERNAL void MSBDStageCore_DMCloseMenuIfOrientationStale(void) { DMCloseMenuIfOrientationStale(); }
MSBD_INTERNAL void MSBDStageCore_DMCloseOverlay(void) { DMCloseOverlay(); }
MSBD_INTERNAL BOOL MSBDStageCore_DMControlCenterActive(void) { return DMControlCenterActive(); }
MSBD_INTERNAL void MSBDStageCore_DMCoverSheetPutAway(NSString *bundleID) { DMCoverSheetPutAway(bundleID); }
MSBD_INTERNAL BOOL MSBDStageCore_DMCoverSheetShown(void) { return DMCoverSheetShown(); }
MSBD_INTERNAL NSArray<NSString *> * MSBDStageCore_DMDefaultSlotNames(NSUInteger n) { return DMDefaultSlotNames(n); }
MSBD_INTERNAL BOOL MSBDStageCore_DMDesktopTypingNow(void) { return DMDesktopTypingNow(); }
MSBD_INTERNAL void MSBDStageCore_DMDismissLibraryForWindow(NSString *bundleID) { DMDismissLibraryForWindow(bundleID); }
MSBD_INTERNAL void MSBDStageCore_DMDismissSpotlightSoon(void) { DMDismissSpotlightSoon(); }
MSBD_INTERNAL BOOL MSBDStageCore_DMDockAutoHideAnyTakenOn(void) { return DMDockAutoHideAnyTakenOn(); }
MSBD_INTERNAL void MSBDStageCore_DMDockAutoHideSMPass(void) { DMDockAutoHideSMPass(); }
MSBD_INTERNAL void MSBDStageCore_DMDockAutoHideSMTick(BOOL smOn) { DMDockAutoHideSMTick(smOn); }
MSBD_INTERNAL BOOL MSBDStageCore_DMDockAutoHides(void) { return DMDockAutoHides(); }
MSBD_INTERNAL BOOL MSBDStageCore_DMDockAutoHidesForIdentity(id identity) { return DMDockAutoHidesForIdentity(identity); }
MSBD_INTERNAL BOOL MSBDStageCore_DMDockAutoHidesOn(UIScreen *s) { return DMDockAutoHidesOn(s); }
MSBD_INTERNAL BOOL MSBDStageCore_DMDockAutoHidesOnSize(CGSize size) { return DMDockAutoHidesOnSize(size); }
MSBD_INTERNAL void MSBDStageCore_DMDockPositionMoved(NSDictionary<NSString *, NSString *> *layouts) { DMDockPositionMoved(layouts); }
MSBD_INTERNAL int MSBDStageCore_DMDockRoomNow(void) { return DMDockRoomNow(); }
MSBD_INTERNAL int MSBDStageCore_DMDockRoomSaved(void) { return DMDockRoomSaved(); }
MSBD_INTERNAL CGRect MSBDStageCore_DMDockSideDesktopOf(CGSize shape, int side) { return DMDockSideDesktopOf(shape, side); }
MSBD_INTERNAL int MSBDStageCore_DMDockSideNow(CGSize screen) { return DMDockSideNow(screen); }
MSBD_INTERNAL CGRect MSBDStageCore_DMDockTargetFor(NSString *bundle, NSString **what) { return DMDockTargetFor(bundle, what); }
MSBD_INTERNAL BOOL MSBDStageCore_DMFitEnabled(void) { return DMFitEnabled(); }
MSBD_INTERNAL void MSBDStageCore_DMForceQuitBundle(NSString *bundleID) { DMForceQuitBundle(bundleID); }
MSBD_INTERNAL SBApplication * MSBDStageCore_DMFrontApp(void) { return DMFrontApp(); }
MSBD_INTERNAL BOOL MSBDStageCore_DMGARefuses(NSString *what) { return DMGARefuses(what); }
MSBD_INTERNAL BOOL MSBDStageCore_DMHasHomeIcon(NSString *bundleID) { return DMHasHomeIcon(bundleID); }
MSBD_INTERNAL BOOL MSBDStageCore_DMHasWindowFor(NSString *bundleID) { return DMHasWindowFor(bundleID); }
MSBD_INTERNAL BOOL MSBDStageCore_DMHomeAdaptMinimizes(int *pointer) { return DMHomeAdaptMinimizes(pointer); }
MSBD_INTERNAL BOOL MSBDStageCore_DMHomeFolderOpenNow(void) { return DMHomeFolderOpenNow(); }
MSBD_INTERNAL BOOL MSBDStageCore_DMHomeFolderShowing(void) { return DMHomeFolderShowing(); }
MSBD_INTERNAL BOOL MSBDStageCore_DMHomeFromKeys(void) { return DMHomeFromKeys(); }
MSBD_INTERNAL BOOL MSBDStageCore_DMHomeIsOurs(void) { return DMHomeIsOurs(); }
MSBD_INTERNAL NSString * MSBDStageCore_DMIconViewApp(id iconView) { return DMIconViewApp(iconView); }
MSBD_INTERNAL void MSBDStageCore_DMInitSwitcherLog(void) { DMInitSwitcherLog(); }
MSBD_INTERNAL id MSBDStageCore_DMKBSceneForApp(NSString *app) { return DMKBSceneForApp(app); }
MSBD_INTERNAL BOOL MSBDStageCore_DMKBUserFocusRequest(id kfc, id scene, NSString *why) { return DMKBUserFocusRequest(kfc, scene, why); }
MSBD_INTERNAL void MSBDStageCore_DMKeepKeyboardFocusOnWindowAfterTurn(void) { DMKeepKeyboardFocusOnWindowAfterTurn(); }
MSBD_INTERNAL BOOL MSBDStageCore_DMRemoteKeyboardRects(CGRect *f, CGRect *g) { return DMRemoteKeyboardRects(f, g); }
MSBD_INTERNAL void MSBDStageCore_DMKeyboardFocusBehindWindows(void) { DMKeyboardFocusBehindWindows(); }
MSBD_INTERNAL id MSBDStageCore_DMKeyboardFocusController(void) { return DMKeyboardFocusController(); }
MSBD_INTERNAL void MSBDStageCore_DMKeyboardFocusFollowsFrontWindow(void) { DMKeyboardFocusFollowsFrontWindow(); }
MSBD_INTERNAL CGRect MSBDStageCore_DMLayoutFrameInArea(NSString *name, CGRect u, CGSize screen) { return DMLayoutFrameInArea(name, u, screen); }
MSBD_INTERNAL BOOL MSBDStageCore_DMLibraryVisible(void) { return DMLibraryVisible(); }
MSBD_INTERNAL DMLightGroup * MSBDStageCore_DMLightGroupAttach(UIView *container, NSArray<UIControl *> *buttons, NSArray<UIView *> *dots, NSString *(^bundle)(void)) { return DMLightGroupAttach(container, buttons, dots, bundle); }
MSBD_INTERNAL void MSBDStageCore_DMLightGroupsRefresh(void) { DMLightGroupsRefresh(); }
MSBD_INTERNAL BOOL MSBDStageCore_DMLockUp(id mgr) { return DMLockUp(mgr); }
MSBD_INTERNAL id MSBDStageCore_DMMainSwitcherContent(void) { return DMMainSwitcherContent(); }
MSBD_INTERNAL BOOL MSBDStageCore_DMMainSwitcherVisible(void) { return DMMainSwitcherVisible(); }
MSBD_INTERNAL UIView * MSBDStageCore_DMMakeLightDot(NSInteger i, BOOL inward, UIImageView **glyphOut) { return DMMakeLightDot(i, inward, glyphOut); }
MSBD_INTERNAL UIView * MSBDStageCore_DMMakeResizeGrip(void) { return DMMakeResizeGrip(); }
MSBD_INTERNAL CGFloat MSBDStageCore_DMMenuBarHeight(void) { return DMMenuBarHeight(); }
MSBD_INTERNAL UIView * MSBDStageCore_DMMenuHost(void) { return DMMenuHost(); }
MSBD_INTERNAL void MSBDStageCore_DMMinimize(void) { DMMinimize(); }
MSBD_INTERNAL NSUInteger MSBDStageCore_DMMinimizeAllWindowsOn(UIScreen *screen) { return DMMinimizeAllWindowsOn(screen); }
MSBD_INTERNAL void MSBDStageCore_DMNativeTick(void) { DMNativeTick(); }
MSBD_INTERNAL BOOL MSBDStageCore_DMNewOS(void) { return DMNewOS(); }
MSBD_INTERNAL void MSBDStageCore_DMNoteAppQuitting(NSString *bid) { DMNoteAppQuitting(bid); }
MSBD_INTERNAL void MSBDStageCore_DMOpenApp(NSString *bundleID) { DMOpenApp(bundleID); }
MSBD_INTERNAL void MSBDStageCore_DMOpenStatusBarSettings(uint32_t target) { DMOpenStatusBarSettings(target); }
MSBD_INTERNAL void MSBDStageCore_DMOpenURL(NSString *urlString, NSString *tag) { DMOpenURL(urlString, tag); }
MSBD_INTERNAL NSString * MSBDStageCore_DMOriginName(id origin) { return DMOriginName(origin); }
MSBD_INTERNAL BOOL MSBDStageCore_DMPinHomeSkipped(void) { return DMPinHomeSkipped(); }
MSBD_INTERNAL BOOL MSBDStageCore_DMPinKeyKeepsAtHomeOnMain(NSString *pk) { return DMPinKeyKeepsAtHomeOnMain(pk); }
MSBD_INTERNAL void MSBDStageCore_DMPinSyncBarButton(UIView *bar, NSString *pinKey, BOOL lightsOnRight, BOOL activeLook) { DMPinSyncBarButton(bar, pinKey, lightsOnRight, activeLook); }
MSBD_INTERNAL void MSBDStageCore_DMPlaceKeyboardPill(void) { DMPlaceKeyboardPill(); }
MSBD_INTERNAL void MSBDStageCore_DMPrewarmQuitAdd(NSString *bundleID) { DMPrewarmQuitAdd(bundleID); }
MSBD_INTERNAL double MSBDStageCore_DMProcessAge(void) { return DMProcessAge(); }
MSBD_INTERNAL void MSBDStageCore_DMPromptForSideApply(UIView *stage, NSString *newBundle, NSString *leftBundle, NSString *rightBundle, void (^apply)(NSString *side)) { DMPromptForSideApply(stage, newBundle, leftBundle, rightBundle, apply); }
MSBD_INTERNAL long MSBDStageCore_DMRealInterfaceOrientation(void) { return DMRealInterfaceOrientation(); }
MSBD_INTERNAL void MSBDStageCore_DMRefitTopDone(int part) { DMRefitTopDone(part); }
MSBD_INTERNAL BOOL MSBDStageCore_DMRefitTopWanted(int part) { return DMRefitTopWanted(part); }
MSBD_INTERNAL void MSBDStageCore_DMReleaseStatusBarCopy(UIView *fg) { DMReleaseStatusBarCopy(fg); }
MSBD_INTERNAL UIColor * MSBDStageCore_DMResizeGripColor(BOOL dark) { return DMResizeGripColor(dark); }
MSBD_INTERNAL UIColor * MSBDStageCore_DMResizeGripColorFor(NSString *bundleID, BOOL dark) { return DMResizeGripColorFor(bundleID, dark); }
MSBD_INTERNAL Class MSBDStageCore_DMSBClass(const char *uikitName) { return DMSBClass(uikitName); }
MSBD_INTERNAL id MSBDStageCore_DMSBManager(const char *cls) { return DMSBManager(cls); }
MSBD_INTERNAL NSString * MSBDStageCore_DMSBName(const char *uikitName) { return DMSBName(uikitName); }
MSBD_INTERNAL BOOL MSBDStageCore_DMSBUseSTUI(void) { return DMSBUseSTUI(); }
MSBD_INTERNAL void MSBDStageCore_DMSMRoomWaitLift(void) { DMSMRoomWaitLift(); }
MSBD_INTERNAL NSDictionary<NSString *, NSString *> * MSBDStageCore_DMSMRoomWaitMerged(NSDictionary<NSString *, NSString *> *notes) { return DMSMRoomWaitMerged(notes); }
MSBD_INTERNAL UIScreen * MSBDStageCore_DMSMScreenOfSize(CGSize size) { return DMSMScreenOfSize(size); }
MSBD_INTERNAL NSString * MSBDStageCore_DMSMShapeKey(CGSize s) { return DMSMShapeKey(s); }
MSBD_INTERNAL BOOL MSBDStageCore_DMSMSpotlightHolds(void) { return DMSMSpotlightHolds(); }
MSBD_INTERNAL void MSBDStageCore_DMSMTurnForget(NSSet<NSString *> *keys, NSString *why) { DMSMTurnForget(keys, why); }
MSBD_INTERNAL void MSBDStageCore_DMSMTurnForgetOpening(NSString *opening) { DMSMTurnForgetOpening(opening); }
MSBD_INTERNAL void MSBDStageCore_DMInstallAppExitForget(void) { DMInstallAppExitForget(); }
MSBD_INTERNAL void MSBDStageCore_DMAppExitPlacesTick(void) { DMAppExitPlacesTick(); }
MSBD_INTERNAL NSSet<NSString *> * MSBDStageCore_DMLiveRunningBundleIDs(void) { return DMLiveRunningBundleIDs(); }
MSBD_INTERNAL NSMutableDictionary<NSString *, NSNumber *> * __strong *MSBDStageCore_gAppExitedAt_ref(void) { return &gAppExitedAt; }
MSBD_INTERNAL NSMutableDictionary<NSString *, NSString *> * MSBDStageCore_DMSMTurnLayouts(void) { return DMSMTurnLayouts(); }
MSBD_INTERNAL void MSBDStageCore_DMSMWatchTurn(void) { DMSMWatchTurn(); }
MSBD_INTERNAL NSSet<NSString *> * MSBDStageCore_DMSMWindowKeysIn(NSArray *stages) { return DMSMWindowKeysIn(stages); }
MSBD_INTERNAL BOOL MSBDStageCore_DMScreenOnAndUnlocked(void) { return DMScreenOnAndUnlocked(); }
MSBD_INTERNAL void MSBDStageCore_DMShowResizeHandlesFollow(void) { DMShowResizeHandlesFollow(); }
MSBD_INTERNAL void MSBDStageCore_DMShowResizeHandlesSyncSMCards(void) { DMShowResizeHandlesSyncSMCards(); }
MSBD_INTERNAL BOOL MSBDStageCore_DMShowResizeHandlesTickNeeded(void) { return DMShowResizeHandlesTickNeeded(); }
MSBD_INTERNAL CGRect MSBDStageCore_DMSnapFrameFor(NSString *who, CGRect window, unsigned how, const CGRect *others, int n, CGRect area) { return DMSnapFrameFor(who, window, how, others, n, area); }
MSBD_INTERNAL void MSBDStageCore_DMSnapInvalidate(void) { DMSnapInvalidate(); }
MSBD_INTERNAL BOOL MSBDStageCore_DMSnapOff(void) { return DMSnapOff(); }
MSBD_INTERNAL UIScreen * MSBDStageCore_DMSnapScreenOf(UIView *v) { return DMSnapScreenOf(v); }
MSBD_INTERNAL BOOL MSBDStageCore_DMSpotlightShown(void) { return DMSpotlightShown(); }
MSBD_INTERNAL BOOL MSBDStageCore_DMSpotlightShownOn(UIWindowScene *scene) { return DMSpotlightShownOn(scene); }
MSBD_INTERNAL NSString * MSBDStageCore_DMStageBundle(UIView *stage) { return DMStageBundle(stage); }
MSBD_INTERNAL id MSBDStageCore_DMSwitcherController(void) { return DMSwitcherController(); }
MSBD_INTERNAL BOOL MSBDStageCore_DMSwitcherVisible(void) { return DMSwitcherVisible(); }
MSBD_INTERNAL UIUserInterfaceStyle MSBDStageCore_DMSystemInterfaceStyle(void) { return DMSystemInterfaceStyle(); }
MSBD_INTERNAL CGFloat MSBDStageCore_DMTVBarHeight(void) { return DMTVBarHeight(); }
MSBD_INTERNAL int MSBDStageCore_DMTVBarSizeNow(void) { return DMTVBarSizeNow(); }
MSBD_INTERNAL void MSBDStageCore_DMTitleTapAttach(UIView *bar, int kind) { DMTitleTapAttach(bar, kind); }
MSBD_INTERNAL CGFloat MSBDStageCore_DMTopLimit(void) { return DMTopLimit(); }
MSBD_INTERNAL void MSBDStageCore_DMUpdateFocusCatchers(void) { DMUpdateFocusCatchers(); }
MSBD_INTERNAL CGRect MSBDStageCore_DMUsableArea(void) { return DMUsableArea(); }
MSBD_INTERNAL void MSBDStageCore_DMWatchBarOverHidingApp(void) { DMWatchBarOverHidingApp(); }
MSBD_INTERNAL void MSBDStageCore_DMWatchDockChanges(void) { DMWatchDockChanges(); }
MSBD_INTERNAL void MSBDStageCore_DMWatchFitClosures(void) { DMWatchFitClosures(); }
MSBD_INTERNAL void MSBDStageCore_DMWatchFitToggle(void) { DMWatchFitToggle(); }
MSBD_INTERNAL void MSBDStageCore_DMWatchGuidedAccess(void) { DMWatchGuidedAccess(); }
MSBD_INTERNAL void MSBDStageCore_DMWatchLock(void) { DMWatchLock(); }
MSBD_INTERNAL void MSBDStageCore_DMWatchOrientation(void) { DMWatchOrientation(); }
MSBD_INTERNAL void MSBDStageCore_DMWatchSofaScore(void) { DMWatchSofaScore(); }
MSBD_INTERNAL void MSBDStageCore_DMWatchSwitcher(void) { DMWatchSwitcher(); }
MSBD_INTERNAL void MSBDStageCore_DMWatchZetsu(void) { DMWatchZetsu(); }
MSBD_INTERNAL NSString * MSBDStageCore_DMWelcomeBlocker(void) { return DMWelcomeBlocker(); }
MSBD_INTERNAL BOOL MSBDStageCore_DMWelcomePref(CFStringRef key) { return DMWelcomePref(key); }
MSBD_INTERNAL void MSBDStageCore_DMWelcomeSetPref(CFStringRef key, CFPropertyListRef value) { DMWelcomeSetPref(key, value); }
MSBD_INTERNAL UIWindow * MSBDStageCore_DMWindowLayer(void) { return DMWindowLayer(); }
MSBD_INTERNAL void MSBDStageCore_DMWindowPinOnBundleClosed(NSString *bundle) { DMWindowPinOnBundleClosed(bundle); }
MSBD_INTERNAL void MSBDStageCore_DMWindowPinOnKeyLifecycle(NSString *key, BOOL closedOrQuit, BOOL enteredFullScreen) { DMWindowPinOnKeyLifecycle(key, closedOrQuit, enteredFullScreen); }
MSBD_INTERNAL BOOL MSBDStageCore_DMWindowWorkNeeded(void) { return DMWindowWorkNeeded(); }
MSBD_INTERNAL BOOL MSBDStageCore_DMWindowedLaunchOn(void) { return DMWindowedLaunchOn(); }
MSBD_INTERNAL BOOL MSBDStageCore_DMWindowingEnabled(void) { return DMWindowingEnabled(); }
MSBD_INTERNAL NSArray<UIWindow *> * MSBDStageCore_DMZetsuAllWindows(void) { return DMZetsuAllWindows(); }
MSBD_INTERNAL BOOL *MSBDStageCore_gAerialNotePending_ref(void) { return &gAerialNotePending; }
MSBD_INTERNAL NSHashTable * __strong *MSBDStageCore_gAllBarCopies_ref(void) { return &gAllBarCopies; }
MSBD_INTERNAL NSHashTable * __strong *MSBDStageCore_gCopies_ref(void) { return &gCopies; }
MSBD_INTERNAL int *MSBDStageCore_gDMBarSize_ref(void) { return &gDMBarSize; }
MSBD_INTERNAL int *MSBDStageCore_gDMDockAutoHideTaken_ref(void) { return &gDMDockAutoHideTaken; }
MSBD_INTERNAL int *MSBDStageCore_gDMDockPosition_ref(void) { return &gDMDockPosition; }
MSBD_INTERNAL BOOL *MSBDStageCore_gDMHoldOwnAlpha_ref(void) { return &gDMHoldOwnAlpha; }
MSBD_INTERNAL CGFloat *MSBDStageCore_gDMMenuBarH_ref(void) { return &gDMMenuBarH; }
MSBD_INTERNAL BOOL *MSBDStageCore_gDMScreenOff_ref(void) { return &gDMScreenOff; }
MSBD_INTERNAL MSBDStageShowHandlesCardFn *MSBDStageCore_gDMShowHandlesSMCardFn_ref(void) { return &gDMShowHandlesSMCardFn; }
MSBD_INTERNAL int *MSBDStageCore_gDMSnapDepth_ref(void) { return &gDMSnapDepth; }
MSBD_INTERNAL id __strong *MSBDStageCore_gDMSnapSMShown_ref(void) { return &gDMSnapSMShown; }
MSBD_INTERNAL BOOL *MSBDStageCore_gDMSnapSMShownKnown_ref(void) { return &gDMSnapSMShownKnown; }
MSBD_INTERNAL int *MSBDStageCore_gDMWindowsRoomPending_ref(void) { return &gDMWindowsRoomPending; }
MSBD_INTERNAL NSString * __strong *MSBDStageCore_gEnginePref_ref(void) { return &gEnginePref; }
MSBD_INTERNAL UIWindow * __strong *MSBDStageCore_gEngineWarningWindow_ref(void) { return &gEngineWarningWindow; }
MSBD_INTERNAL long long *MSBDStageCore_gEnvMode_ref(void) { return &gEnvMode; }
MSBD_INTERNAL BOOL *MSBDStageCore_gForceFullScreenLaunch_ref(void) { return &gForceFullScreenLaunch; }
MSBD_INTERNAL MSBDHomeFolderState *MSBDStageCore_gHomeFolder_ref(void) { return &gHomeFolder; }
MSBD_INTERNAL BOOL *MSBDStageCore_gHomeMenuOpen_ref(void) { return &gHomeMenuOpen; }
MSBD_INTERNAL double *MSBDStageCore_gLibraryFadeIn_ref(void) { return &gLibraryFadeIn; }
MSBD_INTERNAL double *MSBDStageCore_gLibraryFadeOut_ref(void) { return &gLibraryFadeOut; }
MSBD_INTERNAL UIWindow * __strong *MSBDStageCore_gMenuWindow_ref(void) { return &gMenuWindow; }
MSBD_INTERNAL BOOL *MSBDStageCore_gNewWindowsFill_ref(void) { return &gNewWindowsFill; }
MSBD_INTERNAL UIView * __strong *MSBDStageCore_gOverlay_ref(void) { return &gOverlay; }
MSBD_INTERNAL BOOL *MSBDStageCore_gRestoringWindows_ref(void) { return &gRestoringWindows; }
MSBD_INTERNAL BOOL *MSBDStageCore_gSMAppleHandles_ref(void) { return &gSMAppleHandles; }
MSBD_INTERNAL NSMutableSet<NSString *> * __strong *MSBDStageCore_gSMBehindDock_ref(void) { return &gSMBehindDock; }
MSBD_INTERNAL NSMutableDictionary<NSString *, NSNumber *> * __strong *MSBDStageCore_gSMDockHeightBySize_ref(void) { return &gSMDockHeightBySize; }
MSBD_INTERNAL NSMutableSet<NSString *> * __strong *MSBDStageCore_gSMFitLoose_ref(void) { return &gSMFitLoose; }
MSBD_INTERNAL NSMutableDictionary<NSString *, NSNumber *> * __strong *MSBDStageCore_gSMFitPending_ref(void) { return &gSMFitPending; }
MSBD_INTERNAL NSMutableDictionary<NSString *, NSString *> * __strong *MSBDStageCore_gSMFitSlots_ref(void) { return &gSMFitSlots; }
MSBD_INTERNAL NSMutableSet<NSString *> * __strong *MSBDStageCore_gSMFreeWindows_ref(void) { return &gSMFreeWindows; }
MSBD_INTERNAL int *MSBDStageCore_gSMIPadDesktopScope_ref(void) { return &gSMIPadDesktopScope; }
MSBD_INTERNAL CGRect *MSBDStageCore_gSMKeyboardFrame_ref(void) { return &gSMKeyboardFrame; }
MSBD_INTERNAL BOOL *MSBDStageCore_gSMKeyboardShown_ref(void) { return &gSMKeyboardShown; }
MSBD_INTERNAL NSMutableDictionary<NSString *, UIView *> * __strong *MSBDStageCore_gSMMinPictures_ref(void) { return &gSMMinPictures; }
MSBD_INTERNAL NSMutableDictionary<NSString *, NSNumber *> * __strong *MSBDStageCore_gSMMinWidthBySize_ref(void) { return &gSMMinWidthBySize; }
MSBD_INTERNAL int *MSBDStageCore_gSMRetopPending_ref(void) { return &gSMRetopPending; }
MSBD_INTERNAL NSMutableDictionary<NSString *, NSNumber *> * __strong *MSBDStageCore_gSMRetopTries_ref(void) { return &gSMRetopTries; }
MSBD_INTERNAL BOOL *MSBDStageCore_gSMStripSwipe_ref(void) { return &gSMStripSwipe; }
MSBD_INTERNAL CFTimeInterval *MSBDStageCore_gSMTurnAt_ref(void) { return &gSMTurnAt; }
MSBD_INTERNAL NSMutableDictionary<NSString *, NSDictionary<NSString *, NSValue *> *> * __strong *MSBDStageCore_gSMTurnFrames_ref(void) { return &gSMTurnFrames; }
MSBD_INTERNAL NSDictionary<NSString *, NSString *> * __strong *MSBDStageCore_gSMTurnLayoutWritten_ref(void) { return &gSMTurnLayoutWritten; }
MSBD_INTERNAL NSMutableDictionary<NSString *, NSValue *> * __strong *MSBDStageCore_gSMTurnPlaced_ref(void) { return &gSMTurnPlaced; }
MSBD_INTERNAL BOOL *MSBDStageCore_gSMTurnStartSettled_ref(void) { return &gSMTurnStartSettled; }
MSBD_INTERNAL unsigned *MSBDStageCore_gSMTurns_ref(void) { return &gSMTurns; }
MSBD_INTERNAL NSMutableDictionary * __strong *MSBDStageCore_gSidePromptCtx_ref(void) { return &gSidePromptCtx; }
MSBD_INTERNAL CFTimeInterval *MSBDStageCore_gSwitcherEventAt_ref(void) { return &gSwitcherEventAt; }
MSBD_INTERNAL BOOL *MSBDStageCore_gTintGrips_ref(void) { return &gTintGrips; }
MSBD_INTERNAL UIWindow * __strong *MSBDStageCore_gWelcomeWindow_ref(void) { return &gWelcomeWindow; }
MSBD_INTERNAL int *MSBDStageCore_gWindowSizeChoice_ref(void) { return &gWindowSizeChoice; }
MSBD_INTERNAL BOOL *MSBDStageCore_gWindowsHiddenForLibrary_ref(void) { return &gWindowsHiddenForLibrary; }
MSBD_INTERNAL BOOL *MSBDStageCore_gWindowsPinnedForward_ref(void) { return &gWindowsPinnedForward; }
MSBD_INTERNAL const void * MSBDStageCore_kA5GripBLKey(void) { return kA5GripBLKey; }
MSBD_INTERNAL const void * MSBDStageCore_kA5GripBRKey(void) { return kA5GripBRKey; }
MSBD_INTERNAL const void * MSBDStageCore_kHoldKey(void) { return kHoldKey; }
MSBD_INTERNAL const void * MSBDStageCore_kHoldWantAlphaKey(void) { return kHoldWantAlphaKey; }
MSBD_INTERNAL const void * MSBDStageCore_kLightGroupKey(void) { return kLightGroupKey; }
MSBD_INTERNAL const void * MSBDStageCore_kLogoKey(void) { return kLogoKey; }
MSBD_INTERNAL const void * MSBDStageCore_kMWGripKey(void) { return kMWGripKey; }
MSBD_INTERNAL const void * MSBDStageCore_kNoClockLayoutKey(void) { return kNoClockLayoutKey; }
MSBD_INTERNAL const void * MSBDStageCore_kSMBarKey(void) { return kSMBarKey; }
MSBD_INTERNAL const void * MSBDStageCore_kStageGripBLKey(void) { return kStageGripBLKey; }
MSBD_INTERNAL const void * MSBDStageCore_kStageGripBRKey(void) { return kStageGripBRKey; }
MSBD_INTERNAL const void * MSBDStageCore_kZetsuGripLKey(void) { return kZetsuGripLKey; }
MSBD_INTERNAL const void * MSBDStageCore_kZetsuGripRKey(void) { return kZetsuGripRKey; }
#if DEBUG
MSBD_INTERNAL int *MSBDStageCore_gDMDockHideTVTest_ref(void) { return &gDMDockHideTVTest; }
#endif
#if DEBUG
MSBD_INTERNAL BOOL *MSBDStageCore_gDMRefitTopAgain_ref(void) { return &gDMRefitTopAgain; }
#endif
#if DEBUG
MSBD_INTERNAL long long *MSBDStageCore_gDMSMDisplayHomeMode_ref(void) { return &gDMSMDisplayHomeMode; }
#endif
