// MSBDCoreInitCore.h -- the core's types, macros and functions that MSBDCoreInit.x uses (Wave 2 M02).
// Each core function or static variable is reached through a hidden trampoline written out at the end of StatusBar.x;
// inside MSBDCoreInit.x the macros below keep the moved code's exact names.
// Mechanical move from StatusBar.x (Wave 2 M02); behaviour-preserving.
#pragma once

// (the %init wrappers the %ctor calls are declared by their own modules' headers: MSBDMenuBar.h, MSBDWindowCore.h, ...)
@class AXWindowView, DMWeakScene;   // (classes the trampolines' prototypes name)

#ifdef MSBD_CORE_INIT_TU
#if DEBUG
#define DMCtorSkip(step) MSBDCtorSkip(step)   // (StatusBar.x's /tmp/msb-ctorskip reader, MSBDCoreInternal.h)
#else
#define DMCtorSkip(step) 0
#endif
@interface UIResponder (DMNativeFirst)
+ (BOOL)dm_currentFirstResponderIsIn:(UIWindow *)w;
@end
#define gNativeActive (*MSBDNativeActivePtr())
#define gFD (*MSBDFinderDragPtr())
#define MSBD_LA_KEY        "liveActivities"             // (com.besiktasliseba.macstatusbar) the switch
#define MSBD_LA_NP_KEY     "liveActivitiesNowPlaying"   // the page's four kinds
#define MSBD_LA_TIMERS_KEY "liveActivitiesTimers"
#define MSBD_LA_CALLS_KEY  "liveActivitiesCalls"
#define MSBD_LA_APPS_KEY   "liveActivitiesApps"
#define MSBD_AIRPODS_MENU_KEY "airpodsMenu"   // (com.besiktasliseba.macstatusbar)
#define gAboutStyleClassic (*MSBDAboutStyleClassicPtr())
#define gDMAudioCheckNow (*MSBDAudioCheckNowPtr())
#define DMLAApplyPrefs MSBDLAApplyPrefs
typedef BOOL (*MSBDStageShowHandlesCardFn)(UIView *);
#define MSBD_DMSMATTRIBUTEDSIZE_DECLARED 1
#define MSBD_KSMBARH_DECLARED 1
#define DMCheckAerialNote MSBDStage_DMCheckAerialNote
#define DMCheckSMEngineNotice MSBDStage_DMCheckSMEngineNotice
#define DMCheckStageManagerNote MSBDStage_DMCheckStageManagerNote
#define DMSMAttrsFullScreen MSBDStage_DMSMAttrsFullScreen
#define DMSMCheckReadOnly MSBDStage_DMSMCheckReadOnly
#define DMSMEngine MSBDStage_DMSMEngine
#define DMSMEngineInit MSBDStage_DMSMEngineInit
#define DMSMEnginePicked MSBDStage_DMSMEnginePicked
#define DMSMGestureLive MSBDStage_DMSMGestureLive
#define DMSMHookNotForThisOS MSBDStage_DMSMHookNotForThisOS
#define DMSMItemFor MSBDStage_DMSMItemFor
#define DMSMSetMinimized MSBDStage_DMSMSetMinimized
#define DMSMShownByGesture MSBDStage_DMSMShownByGesture
#define DMSMStageOf MSBDStage_DMSMStageOf
#define DMSMStripClearSlowEnd MSBDStage_DMSMStripClearSlowEnd
#define DMSMToggleZoom MSBDStage_DMSMToggleZoom
#define DMSMWorkspaceBusy MSBDStage_DMSMWorkspaceBusy
#if DM_LOCK_BYPASS
#define DMSkipLockTick MSBDStage_DMSkipLockTick
#endif
#define DMSwitcherDefaults MSBDStage_DMSwitcherDefaults
#define DMSyncWindowFade MSBDStage_DMSyncWindowFade
#define gSMCheckOK (*MSBDStage_gSMCheckOK_ref())
#define DMActiveEngine MSBDStageCore_DMActiveEngine
#define DMAllWindows MSBDStageCore_DMAllWindows
#define DMApplyWindowLevel MSBDStageCore_DMApplyWindowLevel
#define DMCloseOverlay MSBDStageCore_DMCloseOverlay
#define DMFrontApp MSBDStageCore_DMFrontApp
#define DMLibraryVisible MSBDStageCore_DMLibraryVisible
#define DMLightGroupsRefresh MSBDStageCore_DMLightGroupsRefresh
#define DMNewOS MSBDStageCore_DMNewOS
#define DMOpenStatusBarSettings MSBDStageCore_DMOpenStatusBarSettings
#define DMProcessAge MSBDStageCore_DMProcessAge
#define DMSBUseSTUI MSBDStageCore_DMSBUseSTUI
#define DMScreenOnAndUnlocked MSBDStageCore_DMScreenOnAndUnlocked
#define DMSnapInvalidate MSBDStageCore_DMSnapInvalidate
#define DMSpotlightShown MSBDStageCore_DMSpotlightShown
#define DMStageBundle MSBDStageCore_DMStageBundle
#define DMSwitcherVisible MSBDStageCore_DMSwitcherVisible
#define DMWindowWorkNeeded MSBDStageCore_DMWindowWorkNeeded
#define DMWindowedLaunchOn MSBDStageCore_DMWindowedLaunchOn
#define DMWindowingEnabled MSBDStageCore_DMWindowingEnabled
#define gAllBarCopies (*MSBDStageCore_gAllBarCopies_ref())
#define gCopies (*MSBDStageCore_gCopies_ref())
#define gDMShowHandlesSMCardFn (*MSBDStageCore_gDMShowHandlesSMCardFn_ref())
#define gEnginePref (*MSBDStageCore_gEnginePref_ref())
#define gEngineWarningWindow (*MSBDStageCore_gEngineWarningWindow_ref())
#define gEnvMode (*MSBDStageCore_gEnvMode_ref())
#define gHomeMenuOpen (*MSBDStageCore_gHomeMenuOpen_ref())
#define gMenuWindow (*MSBDStageCore_gMenuWindow_ref())
#define gNewWindowsFill (*MSBDStageCore_gNewWindowsFill_ref())
#define gOverlay (*MSBDStageCore_gOverlay_ref())
#define gRestoringWindows (*MSBDStageCore_gRestoringWindows_ref())
#define gSMAppleHandles (*MSBDStageCore_gSMAppleHandles_ref())
#define gSMStripSwipe (*MSBDStageCore_gSMStripSwipe_ref())
#define gTintGrips (*MSBDStageCore_gTintGrips_ref())
#define gWindowSizeChoice (*MSBDStageCore_gWindowSizeChoice_ref())
#define gWindowsPinnedForward (*MSBDStageCore_gWindowsPinnedForward_ref())
#if DEBUG
#define DMA5WakeTraceStart MSBDLeg_DMA5WakeTraceStart
#endif
#define DMActiveApp MSBDLeg_DMActiveApp
#define DMAerial5GiveBackPrefs MSBDLeg_DMAerial5GiveBackPrefs
#define DMAerial5Lights MSBDLeg_DMAerial5Lights
#define DMAerial5PrefsWatch MSBDLeg_DMAerial5PrefsWatch
#define DMAerial5StartFrameWatcher MSBDLeg_DMAerial5StartFrameWatcher
#define DMAerial5SwallowPrefs MSBDLeg_DMAerial5SwallowPrefs
#define DMAerial5Watch MSBDLeg_DMAerial5Watch
#define DMAppJustExited MSBDLeg_DMAppJustExited
#define DMCheckEngineWarnings MSBDLeg_DMCheckEngineWarnings
#define DMEngineHelperInstalled MSBDLeg_DMEngineHelperInstalled
#define DMEnginePrefsGiveBack MSBDLeg_DMEnginePrefsGiveBack
#define DMEnginePrefsWatch MSBDLeg_DMEnginePrefsWatch
#define DMEngineStyleWatch MSBDLeg_DMEngineStyleWatch
#define DMInstallIconMenuFilter MSBDLeg_DMInstallIconMenuFilter
#define DMLibraryTransitionInstall MSBDLeg_DMLibraryTransitionInstall
#define DMMilkyWayHoldPrefs MSBDLeg_DMMilkyWayHoldPrefs
#define DMMilkyWayToFullScreen MSBDLeg_DMMilkyWayToFullScreen
#define DMStageLightAction MSBDLeg_DMStageLightAction
#define DMWindowMinimized MSBDLeg_DMWindowMinimized
#define DMZetsuHoldPrefs MSBDLeg_DMZetsuHoldPrefs
#define gDockMenuOpen (*MSBDLeg_gDockMenuOpen_ref())
#define gDockMenuWindow (*MSBDLeg_gDockMenuWindow_ref())
#define gEngineAskBanners (*MSBDLeg_gEngineAskBanners_ref())
#define gEngineAskCC (*MSBDLeg_gEngineAskCC_ref())
#define gEngineAskNone (*MSBDLeg_gEngineAskNone_ref())
#define gEngineAskSMBack (*MSBDLeg_gEngineAskSMBack_ref())
#define gEngineAskWaiting (*MSBDLeg_gEngineAskWaiting_ref())
#define gEngineAskWhat (*MSBDLeg_gEngineAskWhat_ref())
#define gEngineRespringAsk (*MSBDLeg_gEngineRespringAsk_ref())
#define gFlexResize (*MSBDLeg_gFlexResize_ref())
#define gFullScreenActivatedBundle (*MSBDLeg_gFullScreenActivatedBundle_ref())
#define gFullScreenRaised (*MSBDLeg_gFullScreenRaised_ref())
#define gSoftKeyboardH (*MSBDLeg_gSoftKeyboardH_ref())
#define gWindowsBehindApps (*MSBDLeg_gWindowsBehindApps_ref())
#define kStageClosingKey (*MSBDLeg_kStageClosingKey_ref())
@interface UIWindow (DMPrivateEarly)
+ (NSArray *)allWindowsIncludingInternalWindows:(BOOL)internal onlyVisibleWindows:(BOOL)visible;
@end
@interface DMWeakScene : NSObject
@property (nonatomic, weak) id scene;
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
#define DMAerialBuildTested MSBDWin_DMAerialBuildTested
#define DMAerialStages MSBDWin_DMAerialStages
#define DMAppSizesLoad MSBDWin_DMAppSizesLoad
#define DMCollectClassNames MSBDWin_DMCollectClassNames
#define DMCornerGrabApply MSBDWin_DMCornerGrabApply
#define DMEngineBuildTested MSBDWin_DMEngineBuildTested
#define DMHomeAwayHookDismissTap MSBDWin_DMHomeAwayHookDismissTap
#define DMHomeAwayHookKeys MSBDWin_DMHomeAwayHookKeys
#define DMHomeAwayScanKeys MSBDWin_DMHomeAwayScanKeys
#define DMIdleWindowFrontInit MSBDWin_DMIdleWindowFrontInit
#define DMIdleWindowFrontTick MSBDWin_DMIdleWindowFrontTick
#define DMInvalidateEngineCache MSBDWin_DMInvalidateEngineCache
#define DMInvalidateFitCache MSBDWin_DMInvalidateFitCache
#define DMKeepCoveredReset MSBDWin_DMKeepCoveredReset
#define DMKeepCoveredTick MSBDWin_DMKeepCoveredTick
#define DMKeyboardPresentingHost MSBDWin_DMKeyboardPresentingHost
#define DMLiveRunningBundleIDs MSBDWin_DMLiveRunningBundleIDs
#define DMNoteAppInFront MSBDWin_DMNoteAppInFront
#define DMOpenFullScreen MSBDWin_DMOpenFullScreen
#define DMPrewarmAppsSet MSBDWin_DMPrewarmAppsSet
#define DMPrewarmBlockOff MSBDWin_DMPrewarmBlockOff
#define DMPrewarmQuitClear MSBDWin_DMPrewarmQuitClear
#define DMPrewarmQuitLoad MSBDWin_DMPrewarmQuitLoad
#define DMPrewarmQuitPublish MSBDWin_DMPrewarmQuitPublish
#define DMResignWindowedKeyboards MSBDWin_DMResignWindowedKeyboards
#define DMRestoreWindows MSBDWin_DMRestoreWindows
#define DMRunHeldForBack MSBDWin_DMRunHeldForBack
#define DMSaveWindowState MSBDWin_DMSaveWindowState
#define DMShowResizeHandlesForSMCard MSBDWin_DMShowResizeHandlesForSMCard
#define DMShowResizeHandlesLoadPref MSBDWin_DMShowResizeHandlesLoadPref
#define DMSnapBegin MSBDWin_DMSnapBegin
#define DMSnapEnd MSBDWin_DMSnapEnd
#define DMStageForBundle MSBDWin_DMStageForBundle
#define DMStartSwitcherGCTimer MSBDWin_DMStartSwitcherGCTimer
#define DMSwitcherHooksInit MSBDWin_DMSwitcherHooksInit
#define DMSyncMinimizedScenes MSBDWin_DMSyncMinimizedScenes
#define DMSyncWindowsForLibrary MSBDWin_DMSyncWindowsForLibrary
#define DMTitleTapSettingChanged MSBDWin_DMTitleTapSettingChanged
#define DMTopStage MSBDWin_DMTopStage
#define DMTopWindow MSBDWin_DMTopWindow
#define DMTryHookWindowLaunch MSBDWin_DMTryHookWindowLaunch
#define DMWakeAllStages MSBDWin_DMWakeAllStages
#define DMWindowPinTick MSBDWin_DMWindowPinTick
#define DMWindowsOwnStatusBar MSBDWin_DMWindowsOwnStatusBar
#define gA5PrefsState (*MSBDWin_gA5PrefsState_ref())
#define gAccessibilitySceneFrame (*MSBDWin_gAccessibilitySceneFrame_ref())
#define gCCScale (*MSBDWin_gCCScale_ref())
#define gHomeAdapt (*MSBDWin_gHomeAdapt_ref())
#define gHomeMinimizes (*MSBDWin_gHomeMinimizes_ref())
#define gPrewarmQuitSet (*MSBDWin_gPrewarmQuitSet_ref())
#define gKeepCoveredInFront (*MSBDWin_gKeepCoveredInFront_ref())
#define gKeepFgFlood (*MSBDWin_gKeepFgFlood_ref())
#define gLibraryTransitionHooked (*MSBDWin_gLibraryTransitionHooked_ref())
#define gLightMagnify (*MSBDWin_gLightMagnify_ref())
#define gLightTapStays (*MSBDWin_gLightTapStays_ref())
#define gSSHActive (*MSBDWin_gSSHActive_ref())
#define gSaneSceneFrames (*MSBDWin_gSaneSceneFrames_ref())
#define gSceneByID (*MSBDWin_gSceneByID_ref())
#define gSceneUpdateTime (*MSBDWin_gSceneUpdateTime_ref())
#define gShowMuteIcon (*MSBDWin_gShowMuteIcon_ref())
#define gSnapWindows (*MSBDWin_gSnapWindows_ref())
#define gStageCover (*MSBDWin_gStageCover_ref())
#define gStyleMilkyWay (*MSBDWin_gStyleMilkyWay_ref())
#define gTidyKeyboardPill (*MSBDWin_gTidyKeyboardPill_ref())
#define gTitleDoubleTap (*MSBDWin_gTitleDoubleTap_ref())
#define gVeilColorTime (*MSBDWin_gVeilColorTime_ref())
#define gVeilSnap (*MSBDWin_gVeilSnap_ref())
#define gWindowKeysOn (*MSBDWin_gWindowKeysOn_ref())
typedef NS_ENUM(int, DMBackgroundMode) { DMBackgroundAuto = 0, DMBackgroundOn = 1, DMBackgroundOff = 2 };
#define kDMTerminalToken @"@terminal"
#define kDMGoAppsSeed (@[@"com.apple.mobilecal", kDMTerminalToken, @"com.apple.Maps", @"com.minh-ton.Reynard"])
#define DMAMApplyPref MSBDMenu_DMAMApplyPref
#define DMPill16ApplyPref MSBDMenu_DMPill16ApplyPref
#define DMPill16Publish MSBDMenu_DMPill16Publish
#define DMAutoHideRefreshTimerIfStarted MSBDMenu_DMAutoHideRefreshTimerIfStarted
#define DMAutoHideStart MSBDMenu_DMAutoHideStart
#define DMBarForegroundInit MSBDMenu_DMBarForegroundInit
#define DMBarRevealInit MSBDMenu_DMBarRevealInit
#define DMBarSizeInit MSBDMenu_DMBarSizeInit
#define DMCCRegionInit MSBDMenu_DMCCRegionInit
#define DMCloseMenusForSwitcher MSBDMenu_DMCloseMenusForSwitcher
#define DMCloseOverlaysForScreenOff MSBDMenu_DMCloseOverlaysForScreenOff
#define DMOverlayStyleFollow MSBDMenu_DMOverlayStyleFollow
#define DMBarMenuOpen MSBDMenu_DMBarMenuOpen
#define DMCoverSheetLeavingInit MSBDMenu_DMCoverSheetLeavingInit
#define DMCoverSheetPullInit MSBDMenu_DMCoverSheetPullInit
#define DMCreateMenuWindow MSBDMenu_DMCreateMenuWindow
#define DMEditMenuRoomInit MSBDMenu_DMEditMenuRoomInit
#define DMEnsureLogo MSBDMenu_DMEnsureLogo
#define DMFirstStringView MSBDMenu_DMFirstStringView
#define DMInstallOverlayEsc MSBDMenu_DMInstallOverlayEsc
#define DMLeadingContainer MSBDMenu_DMLeadingContainer
#define DMMenuKeyboardOrder MSBDMenu_DMMenuKeyboardOrder
#define DMParseHexColor MSBDMenu_DMParseHexColor
#define DMRefreshVPNState MSBDMenu_DMRefreshVPNState
#define DMRinger18Init MSBDMenu_DMRinger18Init
#define DMSBDiagFlush MSBDMenu_DMSBDiagFlush
#define DMSBNameC MSBDMenu_DMSBNameC
#define DMSSHOn MSBDMenu_DMSSHOn
#define DMStartClockBalanceIfNeeded MSBDMenu_DMStartClockBalanceIfNeeded
#define DMStartStartupWatcher MSBDMenu_DMStartStartupWatcher
#define DMStockVPNInit MSBDMenu_DMStockVPNInit
#define DMStockWiFiInit MSBDMenu_DMStockWiFiInit
#define DMTimeString MSBDMenu_DMTimeString
#define DMTopEdgeTitleBarInit MSBDMenu_DMTopEdgeTitleBarInit
#define DMTouchFixInit MSBDMenu_DMTouchFixInit
#define gBgColor (*MSBDMenu_gBgColor_ref())
#define gBgColorLight (*MSBDMenu_gBgColorLight_ref())
#define gBgMode (*MSBDMenu_gBgMode_ref())
#define gBgOpacity (*MSBDMenu_gBgOpacity_ref())
#define gBgRGB (*MSBDMenu_gBgRGB_ref())
#define gBgTextDark (*MSBDMenu_gBgTextDark_ref())
#define gKbLowered (*MSBDMenu_gKbLowered_ref())
#define gLastFront (*MSBDMenu_gLastFront_ref())
#define gLastSecond (*MSBDMenu_gLastSecond_ref())
#define gOverlayOpenedOverCover (*MSBDMenu_gOverlayOpenedOverCover_ref())
#define gOverlayOpenedOverSpotlight (*MSBDMenu_gOverlayOpenedOverSpotlight_ref())
#define gSBItemHooks (*MSBDMenu_gSBItemHooks_ref())
#define MSBD_SCROLL_MENUS_SHIPPED 0
#endif

MSBD_INTERNAL int MSBDInitCore_MSBDLASwitchOn(int isBool, int value);
MSBD_INTERNAL int MSBDInitCore_MSBDAirPodsMenuOn(int isBool, int value);
MSBD_INTERNAL int MSBDInitCore_MSBDAboutStyleIsClassic(const char *prefValue);
MSBD_INTERNAL void MSBDInitCore_DMWiFiApplyPref(BOOL want);
MSBD_INTERNAL BOOL MSBDInitCore_DMWiFiSupported(void);
MSBD_INTERNAL void MSBDInitCore_DMBattApplyPref(BOOL on);
MSBD_INTERNAL void MSBDInitCore_DMBattCCLight(BOOL lit);
MSBD_INTERNAL void MSBDInitCore_DMBattInsideApplyPref(BOOL on);
MSBD_INTERNAL void MSBDInitCore_DMAirPodsApplyPref(BOOL on);
MSBD_INTERNAL void MSBDInitCore_DMLAScreenOn(void);
MSBD_INTERNAL void MSBDInitCore_DMAudioRepublishSaved(void);
MSBD_INTERNAL int MSBDInitCore_MSBDPrewarmAppsStored(CFTypeRef v);
MSBD_INTERNAL int MSBDInitCore_MSBDPrewarmAppsOn(int stored, unsigned long long ramBytes);
MSBD_INTERNAL unsigned long long MSBDInitCore_MSBDPrewarmRAM(void);
MSBD_INTERNAL int MSBDInitCore_MSBDSpotlightCameUp(int shownNow, int shownWhenOpened);
MSBD_INTERNAL int MSBDInitCore_MSBDSpotlightStillFromOpen(int shownNow, int shownWhenOpened);
MSBD_INTERNAL int MSBDInitCore_MSBDCoverSheetCameUp(int shownNow, int shownWhenOpened);
MSBD_INTERNAL int MSBDInitCore_MSBDCoverSheetStillFromOpen(int shownNow, int shownWhenOpened);
MSBD_INTERNAL int MSBDInitCore_MSBDMenuClosesOnFront(int barMenuOpen, int onIPadScreen, int frontChanged);
MSBD_INTERNAL BOOL (*MSBDInitCore_gDMInCtor_ref(void));
MSBD_INTERNAL const void * (*MSBDInitCore_kLogoKey_ref(void));
MSBD_INTERNAL const void * (*MSBDInitCore_kTabularFontKey_ref(void));
MSBD_INTERNAL const void * (*MSBDInitCore_kIntendedAlphaKey_ref(void));
MSBD_INTERNAL BOOL (*MSBDInitCore_gScrollMenus_ref(void));
#if DEBUG
MSBD_INTERNAL void MSBDInitCore_DMTestFlagTurnsInit(void);
#endif
MSBD_INTERNAL BOOL MSBDInitCore_DMSkipLockWanted(void);
MSBD_INTERNAL BOOL MSBDInitCore_DMNoPasscodeSet(void);
MSBD_INTERNAL BOOL MSBDInitCore_DMLockUp(id mgr);
MSBD_INTERNAL BOOL MSBDInitCore_DMTryUnlockMode2(id mgr, int n);
MSBD_INTERNAL void MSBDInitCore_DMHideAppBarItemsOf(UIView *fg);
MSBD_INTERNAL UIWindow * __strong (*MSBDInitCore_gWelcomeWindow_ref(void));

#ifdef MSBD_CORE_INIT_TU
#define MSBDLASwitchOn MSBDInitCore_MSBDLASwitchOn
#define MSBDAirPodsMenuOn MSBDInitCore_MSBDAirPodsMenuOn
#define MSBDAboutStyleIsClassic MSBDInitCore_MSBDAboutStyleIsClassic
#define DMWiFiApplyPref MSBDInitCore_DMWiFiApplyPref
#define DMWiFiSupported MSBDInitCore_DMWiFiSupported
#define DMBattApplyPref MSBDInitCore_DMBattApplyPref
#define DMBattCCLight MSBDInitCore_DMBattCCLight
#define DMBattInsideApplyPref MSBDInitCore_DMBattInsideApplyPref
#define DMAirPodsApplyPref MSBDInitCore_DMAirPodsApplyPref
#define DMLAScreenOn MSBDInitCore_DMLAScreenOn
#define DMAudioRepublishSaved MSBDInitCore_DMAudioRepublishSaved
#define MSBDPrewarmAppsStored MSBDInitCore_MSBDPrewarmAppsStored
#define MSBDPrewarmAppsOn MSBDInitCore_MSBDPrewarmAppsOn
#define MSBDPrewarmRAM MSBDInitCore_MSBDPrewarmRAM
#define MSBDSpotlightCameUp MSBDInitCore_MSBDSpotlightCameUp
#define MSBDSpotlightStillFromOpen MSBDInitCore_MSBDSpotlightStillFromOpen
#define MSBDCoverSheetCameUp MSBDInitCore_MSBDCoverSheetCameUp
#define MSBDCoverSheetStillFromOpen MSBDInitCore_MSBDCoverSheetStillFromOpen
#define MSBDMenuClosesOnFront MSBDInitCore_MSBDMenuClosesOnFront
#define gDMInCtor (*MSBDInitCore_gDMInCtor_ref())
#define kLogoKey (*MSBDInitCore_kLogoKey_ref())
#define kTabularFontKey (*MSBDInitCore_kTabularFontKey_ref())
#define kIntendedAlphaKey (*MSBDInitCore_kIntendedAlphaKey_ref())
#define gScrollMenus (*MSBDInitCore_gScrollMenus_ref())
#if DEBUG
#define DMTestFlagTurnsInit MSBDInitCore_DMTestFlagTurnsInit
#endif
#define DMSkipLockWanted MSBDInitCore_DMSkipLockWanted
#define DMNoPasscodeSet MSBDInitCore_DMNoPasscodeSet
#define DMLockUp MSBDInitCore_DMLockUp
// DMTryUnlock with the mode in the bridge's name: the start-up calls it with mode 2 only (an unlock request). With the mode passed through, the
// release binary kept modes 1 / 3 / 4 too, which only the debug trigger unlocktry_ uses; in one unit clang folded them
// away. Another mode here, or a mode in a variable, does not compile: add its own bridge then.
#define DMTryUnlock(mgr, mode, n) MSBDInitCore_DMTryUnlockMode##mode(mgr, n)
#define DMHideAppBarItemsOf MSBDInitCore_DMHideAppBarItemsOf
#define gWelcomeWindow (*MSBDInitCore_gWelcomeWindow_ref())
MSBD_PUBLISHED_EXPORT NSString *DMSMFrontWindowKey(void);
MSBD_PUBLISHED_EXPORT void DMSMRefreshBars(void);
MSBD_PUBLISHED_EXPORT void DMZetsuAfterUnlock(void);
MSBD_INTERNAL BOOL *MSBDAboutStyleClassicPtr(void);
MSBD_INTERNAL BOOL *MSBDAudioCheckNowPtr(void);
MSBD_INTERNAL void MSBDLAApplyPrefs(BOOL on, BOOL np, BOOL timers, BOOL calls, BOOL apps);
MSBD_INTERNAL void MSBDStageManagerMainHooksInit(void);
MSBD_INTERNAL void MSBDStage_DMCheckAerialNote(void);
MSBD_INTERNAL void MSBDStage_DMCheckSMEngineNotice(void);
MSBD_INTERNAL void MSBDStage_DMCheckStageManagerNote(void);
MSBD_INTERNAL BOOL MSBDStage_DMSMAttrsFullScreen(id attrs);
MSBD_INTERNAL void MSBDStage_DMSMCheckReadOnly(void);
MSBD_INTERNAL BOOL MSBDStage_DMSMEngine(void);
MSBD_INTERNAL void MSBDStage_DMSMEngineInit(void);
MSBD_INTERNAL BOOL MSBDStage_DMSMEnginePicked(void);
MSBD_INTERNAL BOOL MSBDStage_DMSMGestureLive(void);
MSBD_INTERNAL BOOL MSBDStage_DMSMHookNotForThisOS(const char *cls, const char *sel);
MSBD_INTERNAL id MSBDStage_DMSMItemFor(id stage, NSString *key, id *attrsOut);
MSBD_INTERNAL void MSBDStage_DMSMSetMinimized(NSString *key, BOOL on);
MSBD_INTERNAL void MSBDStage_DMSMShownByGesture(NSSet<NSString *> *keys);
MSBD_INTERNAL id MSBDStage_DMSMStageOf(NSString *key);
MSBD_INTERNAL void MSBDStage_DMSMStripClearSlowEnd(void);
MSBD_INTERNAL BOOL MSBDStage_DMSMToggleZoom(NSString *key);
MSBD_INTERNAL BOOL MSBDStage_DMSMWorkspaceBusy(void);
#if DM_LOCK_BYPASS
MSBD_INTERNAL void MSBDStage_DMSkipLockTick(int n);
#endif
MSBD_INTERNAL id MSBDStage_DMSwitcherDefaults(void);
MSBD_INTERNAL void MSBDStage_DMSyncWindowFade(void);
MSBD_INTERNAL BOOL *MSBDStage_gSMCheckOK_ref(void);
MSBD_INTERNAL DMEngine MSBDStageCore_DMActiveEngine(void);
MSBD_INTERNAL NSArray<UIWindow *> * MSBDStageCore_DMAllWindows(void);
MSBD_INTERNAL void MSBDStageCore_DMApplyWindowLevel(void);
MSBD_INTERNAL void MSBDStageCore_DMCloseOverlay(void);
MSBD_INTERNAL SBApplication * MSBDStageCore_DMFrontApp(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMLibraryVisible(void);
MSBD_INTERNAL void MSBDStageCore_DMLightGroupsRefresh(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMNewOS(void);
MSBD_INTERNAL void MSBDStageCore_DMOpenStatusBarSettings(uint32_t target);
MSBD_INTERNAL double MSBDStageCore_DMProcessAge(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMSBUseSTUI(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMScreenOnAndUnlocked(void);
MSBD_INTERNAL void MSBDStageCore_DMSnapInvalidate(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMSpotlightShown(void);
MSBD_INTERNAL NSString * MSBDStageCore_DMStageBundle(UIView *stage);
MSBD_INTERNAL BOOL MSBDStageCore_DMSwitcherVisible(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMWindowWorkNeeded(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMWindowedLaunchOn(void);
MSBD_INTERNAL BOOL MSBDStageCore_DMWindowingEnabled(void);
MSBD_INTERNAL NSHashTable * __strong *MSBDStageCore_gAllBarCopies_ref(void);
MSBD_INTERNAL NSHashTable * __strong *MSBDStageCore_gCopies_ref(void);
MSBD_INTERNAL MSBDStageShowHandlesCardFn *MSBDStageCore_gDMShowHandlesSMCardFn_ref(void);
MSBD_INTERNAL NSString * __strong *MSBDStageCore_gEnginePref_ref(void);
MSBD_INTERNAL UIWindow * __strong *MSBDStageCore_gEngineWarningWindow_ref(void);
MSBD_INTERNAL long long *MSBDStageCore_gEnvMode_ref(void);
MSBD_INTERNAL BOOL *MSBDStageCore_gHomeMenuOpen_ref(void);
MSBD_INTERNAL UIWindow * __strong *MSBDStageCore_gMenuWindow_ref(void);
MSBD_INTERNAL BOOL *MSBDStageCore_gNewWindowsFill_ref(void);
MSBD_INTERNAL UIView * __strong *MSBDStageCore_gOverlay_ref(void);
MSBD_INTERNAL BOOL *MSBDStageCore_gRestoringWindows_ref(void);
MSBD_INTERNAL BOOL *MSBDStageCore_gSMAppleHandles_ref(void);
MSBD_INTERNAL BOOL *MSBDStageCore_gSMStripSwipe_ref(void);
MSBD_INTERNAL BOOL *MSBDStageCore_gTintGrips_ref(void);
MSBD_INTERNAL int *MSBDStageCore_gWindowSizeChoice_ref(void);
MSBD_INTERNAL BOOL *MSBDStageCore_gWindowsPinnedForward_ref(void);
MSBD_INTERNAL void DMTryHookAerial(int attempt);
MSBD_INTERNAL void DMTryHookMilkyWay(int attempt);
MSBD_INTERNAL void DMTryHookZetsu(int attempt);
#if DEBUG
MSBD_INTERNAL void MSBDLeg_DMA5WakeTraceStart(NSString *why);
#endif
MSBD_INTERNAL SBApplication *MSBDLeg_DMActiveApp(void);
MSBD_INTERNAL void MSBDLeg_DMAerial5GiveBackPrefs(NSString *why);
MSBD_INTERNAL void MSBDLeg_DMAerial5Lights(void);
MSBD_INTERNAL void MSBDLeg_DMAerial5PrefsWatch(void);
MSBD_INTERNAL void MSBDLeg_DMAerial5StartFrameWatcher(void);
MSBD_INTERNAL void MSBDLeg_DMAerial5SwallowPrefs(NSString *why);
MSBD_INTERNAL void MSBDLeg_DMAerial5Watch(void);
MSBD_INTERNAL BOOL MSBDLeg_DMAppJustExited(NSString *b);
MSBD_INTERNAL void MSBDLeg_DMCheckEngineWarnings(void);
MSBD_INTERNAL BOOL MSBDLeg_DMEngineHelperInstalled(void);
MSBD_INTERNAL void MSBDLeg_DMEnginePrefsGiveBack(NSString *engineTag, NSString *why);
MSBD_INTERNAL void MSBDLeg_DMEnginePrefsWatch(void);
MSBD_INTERNAL void MSBDLeg_DMEngineStyleWatch(void);
MSBD_INTERNAL void MSBDLeg_DMInstallIconMenuFilter(void);
MSBD_INTERNAL void MSBDLeg_DMLibraryTransitionInstall(void);
MSBD_INTERNAL void MSBDLeg_DMMilkyWayHoldPrefs(NSString *why);
MSBD_INTERNAL void MSBDLeg_DMMilkyWayToFullScreen(AXWindowView *window, NSString *bundleID, id sender);
MSBD_INTERNAL void MSBDLeg_DMStageLightAction(UIView *stage, NSInteger which);
MSBD_INTERNAL BOOL MSBDLeg_DMWindowMinimized(UIView *window);
MSBD_INTERNAL void MSBDLeg_DMZetsuHoldPrefs(NSString *why);
extern MSBD_INTERNAL BOOL (*MSBDLeg_gDockMenuOpen_ref(void));
extern MSBD_INTERNAL __weak UIWindow * (*MSBDLeg_gDockMenuWindow_ref(void));
extern MSBD_INTERNAL BOOL (*MSBDLeg_gEngineAskBanners_ref(void));
extern MSBD_INTERNAL BOOL (*MSBDLeg_gEngineAskCC_ref(void));
extern MSBD_INTERNAL BOOL (*MSBDLeg_gEngineAskNone_ref(void));
extern MSBD_INTERNAL BOOL (*MSBDLeg_gEngineAskSMBack_ref(void));
extern MSBD_INTERNAL BOOL (*MSBDLeg_gEngineAskWaiting_ref(void));
extern MSBD_INTERNAL unsigned (*MSBDLeg_gEngineAskWhat_ref(void));
extern MSBD_INTERNAL BOOL (*MSBDLeg_gEngineRespringAsk_ref(void));
extern MSBD_INTERNAL BOOL (*MSBDLeg_gFlexResize_ref(void));
extern MSBD_INTERNAL NSString * __strong (*MSBDLeg_gFullScreenActivatedBundle_ref(void));
extern MSBD_INTERNAL BOOL (*MSBDLeg_gFullScreenRaised_ref(void));
extern MSBD_INTERNAL CGFloat (*MSBDLeg_gSoftKeyboardH_ref(void));
extern MSBD_INTERNAL BOOL (*MSBDLeg_gWindowsBehindApps_ref(void));
extern MSBD_INTERNAL const void * (*MSBDLeg_kStageClosingKey_ref(void));
#if DEBUG
extern MSBD_INTERNAL id (**MSBDLeg_o_ZGAddBlock_ref(void))(id, SEL, NSString *, id, NSOperationQueue *, id);
#endif
MSBD_INTERNAL void MSBDWindowCoreMainHooksInit(void);
MSBD_INTERNAL void MSBDWin_EngineMedusaInit(void);
MSBD_INTERNAL void MSBDWin_EngineDockTurnInit(void);
MSBD_INTERNAL void MSBDWin_SceneFollowInit(void);
MSBD_INTERNAL void MSBDWin_WindowingOffInit(void);
MSBD_INTERNAL void MSBDWin_SceneMonitorGuardInit(void);
MSBD_INTERNAL BOOL MSBDWin_DMAerialBuildTested(void);
MSBD_INTERNAL NSArray<UIView *> *MSBDWin_DMAerialStages(void);
MSBD_INTERNAL void MSBDWin_DMAppSizesLoad(void);
MSBD_INTERNAL void MSBDWin_DMCollectClassNames(UIView *v, int depth, NSMutableArray *out);
MSBD_INTERNAL void MSBDWin_DMCornerGrabApply(BOOL on);
MSBD_INTERNAL BOOL MSBDWin_DMEngineBuildTested(NSString *lib);
MSBD_INTERNAL void MSBDWin_DMHomeAwayHookDismissTap(void);
MSBD_INTERNAL void MSBDWin_DMHomeAwayHookKeys(void);
MSBD_INTERNAL void MSBDWin_DMHomeAwayScanKeys(void);
MSBD_INTERNAL void MSBDWin_DMIdleWindowFrontInit(void);
MSBD_INTERNAL void MSBDWin_DMIdleWindowFrontTick(BOOL windowsOwnBar, NSString *activeBundle);
MSBD_INTERNAL void MSBDWin_DMInvalidateEngineCache(void);
MSBD_INTERNAL void MSBDWin_DMInvalidateFitCache(void);
MSBD_INTERNAL void MSBDWin_DMKeepCoveredReset(void);
MSBD_INTERNAL void MSBDWin_DMKeepCoveredTick(void);
MSBD_INTERNAL UIView *MSBDWin_DMKeyboardPresentingHost(void);
MSBD_INTERNAL NSSet<NSString *> *MSBDWin_DMLiveRunningBundleIDs(void);
MSBD_INTERNAL void MSBDWin_DMNoteAppInFront(NSString *bid);
MSBD_INTERNAL void MSBDWin_DMOpenFullScreen(NSString *bundleID);
MSBD_INTERNAL void MSBDWin_DMPrewarmAppsSet(BOOL on);
MSBD_INTERNAL void MSBDWin_DMPrewarmBlockOff(NSString *why);
MSBD_INTERNAL void MSBDWin_DMPrewarmQuitClear(NSString *bundleID);
MSBD_INTERNAL void MSBDWin_DMPrewarmQuitLoad(void);
MSBD_INTERNAL void MSBDWin_DMPrewarmQuitPublish(void);
MSBD_INTERNAL void MSBDWin_DMResignWindowedKeyboards(NSString *exceptBundle);
MSBD_INTERNAL void MSBDWin_DMRestoreWindows(int attempt);
MSBD_INTERNAL void MSBDWin_DMRunHeldForBack(void);
MSBD_INTERNAL void MSBDWin_DMSaveWindowState(void);
MSBD_INTERNAL BOOL MSBDWin_DMShowResizeHandlesForSMCard(UIView *card);
MSBD_INTERNAL void MSBDWin_DMShowResizeHandlesLoadPref(void);
MSBD_INTERNAL void MSBDWin_DMSnapBegin(void);
MSBD_INTERNAL void MSBDWin_DMSnapEnd(void);
MSBD_INTERNAL UIView *MSBDWin_DMStageForBundle(NSString *bundleID);
MSBD_INTERNAL void MSBDWin_DMStartSwitcherGCTimer(void);
MSBD_INTERNAL void MSBDWin_DMSwitcherHooksInit(void);
MSBD_INTERNAL void MSBDWin_DMSyncMinimizedScenes(void);
MSBD_INTERNAL void MSBDWin_DMSyncWindowsForLibrary(void);
MSBD_INTERNAL void MSBDWin_DMTitleTapSettingChanged(void);
MSBD_INTERNAL UIView *MSBDWin_DMTopStage(void);
MSBD_INTERNAL UIView *MSBDWin_DMTopWindow(void);
MSBD_INTERNAL void MSBDWin_DMTryHookWindowLaunch(int attempt);
MSBD_INTERNAL void MSBDWin_DMWakeAllStages(NSString *why);
MSBD_INTERNAL void MSBDWin_DMWindowPinTick(void);
MSBD_INTERNAL BOOL MSBDWin_DMWindowsOwnStatusBar(void);
MSBD_INTERNAL void MSBDWin_DMWindowingNoteStart(void);
extern MSBD_INTERNAL int (*MSBDWin_gA5PrefsState_ref(void));
extern MSBD_INTERNAL NSMutableDictionary<NSString *, NSValue *> * __strong (*MSBDWin_gAccessibilitySceneFrame_ref(void));
extern MSBD_INTERNAL CGFloat (*MSBDWin_gCCScale_ref(void));
extern MSBD_INTERNAL BOOL (**MSBDWin_gDMShowHandlesSMCardFn_ref(void))(UIView *);
extern MSBD_INTERNAL BOOL (*MSBDWin_gHomeAdapt_ref(void));
extern MSBD_INTERNAL BOOL (*MSBDWin_gHomeMinimizes_ref(void));
extern MSBD_INTERNAL NSMutableArray<NSString *> * __strong (*MSBDWin_gPrewarmQuitSet_ref(void));
extern MSBD_INTERNAL BOOL (*MSBDWin_gKeepCoveredInFront_ref(void));
extern MSBD_INTERNAL NSMutableDictionary<NSString *, NSMutableArray *> * __strong (*MSBDWin_gKeepFgFlood_ref(void));
extern MSBD_INTERNAL BOOL (*MSBDWin_gLibraryTransitionHooked_ref(void));
extern MSBD_INTERNAL BOOL (*MSBDWin_gLightMagnify_ref(void));
extern MSBD_INTERNAL BOOL (*MSBDWin_gLightTapStays_ref(void));
extern MSBD_INTERNAL BOOL (*MSBDWin_gSSHActive_ref(void));
extern MSBD_INTERNAL NSMutableDictionary<NSString *, NSValue *> * __strong (*MSBDWin_gSaneSceneFrames_ref(void));
extern MSBD_INTERNAL NSMutableDictionary<NSString *, DMWeakScene *> * __strong (*MSBDWin_gSceneByID_ref(void));
extern MSBD_INTERNAL NSMutableDictionary<NSString *, NSNumber *> * __strong (*MSBDWin_gSceneUpdateTime_ref(void));
extern MSBD_INTERNAL BOOL (*MSBDWin_gShowMuteIcon_ref(void));
extern MSBD_INTERNAL BOOL (*MSBDWin_gSnapWindows_ref(void));
extern MSBD_INTERNAL UIView * __strong (*MSBDWin_gStageCover_ref(void));
extern MSBD_INTERNAL BOOL (*MSBDWin_gStyleMilkyWay_ref(void));
extern MSBD_INTERNAL BOOL (*MSBDWin_gTidyKeyboardPill_ref(void));
extern MSBD_INTERNAL int (*MSBDWin_gTitleDoubleTap_ref(void));
extern MSBD_INTERNAL CFTimeInterval (*MSBDWin_gVeilColorTime_ref(void));
extern MSBD_INTERNAL UIView * __strong (*MSBDWin_gVeilSnap_ref(void));
extern MSBD_INTERNAL BOOL (*MSBDWin_gWindowKeysOn_ref(void));
MSBD_INTERNAL void MSBDMenuBarMainHooksInit(void);
MSBD_INTERNAL void MSBDMenuBar_SBClockBackInit(void);
MSBD_INTERNAL void MSBDMenuBar_SBAttach17Init(void);
MSBD_INTERNAL void MSBDMenuBarContextMenusInit(BOOL stockBar);
MSBD_INTERNAL void MSBDMenu_DMAMApplyPref(BOOL on);
MSBD_INTERNAL void MSBDMenu_DMPill16ApplyPref(BOOL on);
MSBD_INTERNAL void MSBDMenu_DMPill16Publish(void);
MSBD_INTERNAL void MSBDMenu_DMAutoHideRefreshTimerIfStarted(void);
MSBD_INTERNAL void MSBDMenu_DMAutoHideStart(void);
MSBD_INTERNAL void MSBDMenu_DMBarForegroundInit(void);
MSBD_INTERNAL void MSBDMenu_DMBarRevealInit(void);
MSBD_INTERNAL void MSBDMenu_DMBarSizeInit(void);
MSBD_INTERNAL void MSBDMenu_DMCCRegionInit(void);
MSBD_INTERNAL BOOL MSBDMenu_DMCloseMenusForSwitcher(NSString *which);
MSBD_INTERNAL void MSBDMenu_DMCloseOverlaysForScreenOff(void);
MSBD_INTERNAL void MSBDMenu_DMOverlayStyleFollow(void);
MSBD_INTERNAL int MSBDMenu_DMBarMenuOpen(void);
MSBD_INTERNAL void MSBDMenu_DMCoverSheetLeavingInit(void);
MSBD_INTERNAL void MSBDMenu_DMCoverSheetPullInit(void);
MSBD_INTERNAL void MSBDMenu_DMCreateMenuWindow(void);
MSBD_INTERNAL void MSBDMenu_DMEditMenuRoomInit(void);
MSBD_INTERNAL void MSBDMenu_DMEnsureLogo(int attempt);
MSBD_INTERNAL UIView *MSBDMenu_DMFirstStringView(UIView *container);
MSBD_INTERNAL void MSBDMenu_DMInstallOverlayEsc(void);
MSBD_INTERNAL UIView *MSBDMenu_DMLeadingContainer(UIView *fg);
MSBD_INTERNAL void MSBDMenu_DMMenuKeyboardOrder(void);
MSBD_INTERNAL UIColor *MSBDMenu_DMParseHexColor(NSString *text);
MSBD_INTERNAL void MSBDMenu_DMRefreshVPNState(void);
MSBD_INTERNAL void MSBDMenu_DMRinger18Init(void);
MSBD_INTERNAL void MSBDMenu_DMSBDiagFlush(void);
MSBD_INTERNAL const char *MSBDMenu_DMSBNameC(const char *uikitName);
MSBD_INTERNAL BOOL MSBDMenu_DMSSHOn(void);
MSBD_INTERNAL void MSBDMenu_DMStartClockBalanceIfNeeded(void);
MSBD_INTERNAL void MSBDMenu_DMStartStartupWatcher(void);
MSBD_INTERNAL void MSBDMenu_DMStockVPNInit(void);
MSBD_INTERNAL void MSBDMenu_DMStockWiFiInit(void);
MSBD_INTERNAL NSString *MSBDMenu_DMTimeString(void);
MSBD_INTERNAL void MSBDMenu_DMTopEdgeTitleBarInit(void);
MSBD_INTERNAL void MSBDMenu_DMTouchFixInit(void);
extern MSBD_INTERNAL UIColor * __strong (*MSBDMenu_gBgColor_ref(void));
extern MSBD_INTERNAL BOOL (*MSBDMenu_gBgColorLight_ref(void));
extern MSBD_INTERNAL int (*MSBDMenu_gBgMode_ref(void));
extern MSBD_INTERNAL CGFloat (*MSBDMenu_gBgOpacity_ref(void));
extern MSBD_INTERNAL double (*MSBDMenu_gBgRGB_ref(void))[3];
extern MSBD_INTERNAL BOOL (*MSBDMenu_gBgTextDark_ref(void));
extern MSBD_INTERNAL __weak UIWindow * (*MSBDMenu_gKbLowered_ref(void));
extern MSBD_INTERNAL NSString * __strong (*MSBDMenu_gLastFront_ref(void));
extern MSBD_INTERNAL long (*MSBDMenu_gLastSecond_ref(void));
extern MSBD_INTERNAL BOOL (*MSBDMenu_gOverlayOpenedOverCover_ref(void));
extern MSBD_INTERNAL BOOL (*MSBDMenu_gOverlayOpenedOverSpotlight_ref(void));
extern MSBD_INTERNAL unsigned (*MSBDMenu_gSBItemHooks_ref(void));
void MSBDChargeQuietInit(void);
static inline void DMFinderApplyPref(void) { MSBDFinderApplyPref(); }
static inline void DMNativeSetActive(DMNativeWindow *w) { MSBDNativeSetActive(w); }
static inline void DMFinderICleanAfterTick(void) { MSBDFinderICleanAfterTick(); }
#endif
