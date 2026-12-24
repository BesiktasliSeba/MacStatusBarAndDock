// MSBDMenuBarCoreImpl.h -- Included at the end of StatusBar.x only: hidden trampolines declared in MSBDMenuBarCore.h.
// Wave 2 M04 mechanical move from StatusBar.x and AppMenus.h / MenuStrip.h / EditMenuRoom.h / BarReveal.h.
#pragma once
#include "MSBDMenuBarCore.h"
_Static_assert(MSBD_SCROLL_MENUS_SHIPPED == MSBD_MENU_SCROLL_MENUS_SHIPPED, "keep MSBD_MENU_SCROLL_MENUS_SHIPPED in sync with MSBD_SCROLL_MENUS_SHIPPED");

MSBD_INTERNAL BOOL MSBDMenuCore_DMButtonPointerEffects(void) { return DMButtonPointerEffects(); }
MSBD_INTERNAL __typeof__(gDMInCtor) *MSBDMenuCore_gDMInCtor_ref(void) { return &gDMInCtor; }
MSBD_INTERNAL __typeof__(kLightsKey) *MSBDMenuCore_kLightsKey_ref(void) { return &kLightsKey; }
MSBD_INTERNAL __typeof__(kLogoKey) *MSBDMenuCore_kLogoKey_ref(void) { return &kLogoKey; }
MSBD_INTERNAL __typeof__(kButtonKey) *MSBDMenuCore_kButtonKey_ref(void) { return &kButtonKey; }
MSBD_INTERNAL __typeof__(kPillKey) *MSBDMenuCore_kPillKey_ref(void) { return &kPillKey; }
MSBD_INTERNAL __typeof__(kShiftedKey) *MSBDMenuCore_kShiftedKey_ref(void) { return &kShiftedKey; }
MSBD_INTERNAL __typeof__(kTrailShiftKey) *MSBDMenuCore_kTrailShiftKey_ref(void) { return &kTrailShiftKey; }
MSBD_INTERNAL __typeof__(kClockShiftKey) *MSBDMenuCore_kClockShiftKey_ref(void) { return &kClockShiftKey; }
MSBD_INTERNAL __typeof__(kTabularFontKey) *MSBDMenuCore_kTabularFontKey_ref(void) { return &kTabularFontKey; }
MSBD_INTERNAL __typeof__(kIntendedAlphaKey) *MSBDMenuCore_kIntendedAlphaKey_ref(void) { return &kIntendedAlphaKey; }
MSBD_INTERNAL __typeof__(kDateProxyKey) *MSBDMenuCore_kDateProxyKey_ref(void) { return &kDateProxyKey; }
MSBD_INTERNAL __typeof__(kBarDateOffKey) *MSBDMenuCore_kBarDateOffKey_ref(void) { return &kBarDateOffKey; }
MSBD_INTERNAL __typeof__(gDMBarDateTurn) *MSBDMenuCore_gDMBarDateTurn_ref(void) { return &gDMBarDateTurn; }
MSBD_INTERNAL __typeof__(gDMDockPosition) *MSBDMenuCore_gDMDockPosition_ref(void) { return &gDMDockPosition; }
#if MSBD_MENU_SCROLL_MENUS_SHIPPED
MSBD_INTERNAL __typeof__(gScrollMenus) *MSBDMenuCore_gScrollMenus_ref(void) { return &gScrollMenus; }
#endif
#if DEBUG || MSBD_MENU_SCROLL_MENUS_SHIPPED
MSBD_INTERNAL __typeof__(kStripHandlerKey) *MSBDMenuCore_kStripHandlerKey_ref(void) { return &kStripHandlerKey; }
#endif
MSBD_INTERNAL __typeof__(kStripStateKey) *MSBDMenuCore_kStripStateKey_ref(void) { return &kStripStateKey; }
MSBD_INTERNAL __typeof__(kStripPrevButtonKey) *MSBDMenuCore_kStripPrevButtonKey_ref(void) { return &kStripPrevButtonKey; }
MSBD_INTERNAL __typeof__(kStripPrevIconKey) *MSBDMenuCore_kStripPrevIconKey_ref(void) { return &kStripPrevIconKey; }
MSBD_INTERNAL __typeof__(kStripNextButtonKey) *MSBDMenuCore_kStripNextButtonKey_ref(void) { return &kStripNextButtonKey; }
MSBD_INTERNAL __typeof__(kStripNextIconKey) *MSBDMenuCore_kStripNextIconKey_ref(void) { return &kStripNextIconKey; }
MSBD_INTERNAL __typeof__(kClockButtonKey) *MSBDMenuCore_kClockButtonKey_ref(void) { return &kClockButtonKey; }
MSBD_INTERNAL __typeof__(kSpotIconKey) *MSBDMenuCore_kSpotIconKey_ref(void) { return &kSpotIconKey; }
MSBD_INTERNAL __typeof__(kSpotLockHidKey) *MSBDMenuCore_kSpotLockHidKey_ref(void) { return &kSpotLockHidKey; }
MSBD_INTERNAL __typeof__(kHoldKey) *MSBDMenuCore_kHoldKey_ref(void) { return &kHoldKey; }
MSBD_INTERNAL __typeof__(kHoldWantAlphaKey) *MSBDMenuCore_kHoldWantAlphaKey_ref(void) { return &kHoldWantAlphaKey; }
MSBD_INTERNAL __typeof__(kNoClockLayoutKey) *MSBDMenuCore_kNoClockLayoutKey_ref(void) { return &kNoClockLayoutKey; }
MSBD_INTERNAL __typeof__(kClockSuppressedKey) *MSBDMenuCore_kClockSuppressedKey_ref(void) { return &kClockSuppressedKey; }
MSBD_INTERNAL __typeof__(kSpotButtonKey) *MSBDMenuCore_kSpotButtonKey_ref(void) { return &kSpotButtonKey; }
MSBD_INTERNAL __typeof__(kEditLabelKey) *MSBDMenuCore_kEditLabelKey_ref(void) { return &kEditLabelKey; }
MSBD_INTERNAL __typeof__(kEditButtonKey) *MSBDMenuCore_kEditButtonKey_ref(void) { return &kEditButtonKey; }
MSBD_INTERNAL __typeof__(kEditPillKey) *MSBDMenuCore_kEditPillKey_ref(void) { return &kEditPillKey; }
MSBD_INTERNAL __typeof__(kGoLabelKey) *MSBDMenuCore_kGoLabelKey_ref(void) { return &kGoLabelKey; }
MSBD_INTERNAL __typeof__(kGoButtonKey) *MSBDMenuCore_kGoButtonKey_ref(void) { return &kGoButtonKey; }
MSBD_INTERNAL __typeof__(kGoPillKey) *MSBDMenuCore_kGoPillKey_ref(void) { return &kGoPillKey; }
MSBD_INTERNAL __typeof__(kWinLabelKey) *MSBDMenuCore_kWinLabelKey_ref(void) { return &kWinLabelKey; }
MSBD_INTERNAL __typeof__(kWinButtonKey) *MSBDMenuCore_kWinButtonKey_ref(void) { return &kWinButtonKey; }
MSBD_INTERNAL __typeof__(kWinPillKey) *MSBDMenuCore_kWinPillKey_ref(void) { return &kWinPillKey; }
MSBD_INTERNAL __typeof__(kDispLabelKey) *MSBDMenuCore_kDispLabelKey_ref(void) { return &kDispLabelKey; }
MSBD_INTERNAL __typeof__(kDispButtonKey) *MSBDMenuCore_kDispButtonKey_ref(void) { return &kDispButtonKey; }
MSBD_INTERNAL __typeof__(kDispPillKey) *MSBDMenuCore_kDispPillKey_ref(void) { return &kDispPillKey; }
MSBD_INTERNAL __typeof__(kAudioLabelKey) *MSBDMenuCore_kAudioLabelKey_ref(void) { return &kAudioLabelKey; }
MSBD_INTERNAL __typeof__(kAudioButtonKey) *MSBDMenuCore_kAudioButtonKey_ref(void) { return &kAudioButtonKey; }
MSBD_INTERNAL __typeof__(kFileLabelKey) *MSBDMenuCore_kFileLabelKey_ref(void) { return &kFileLabelKey; }
MSBD_INTERNAL __typeof__(kFileButtonKey) *MSBDMenuCore_kFileButtonKey_ref(void) { return &kFileButtonKey; }
MSBD_INTERNAL __typeof__(kFilePillKey) *MSBDMenuCore_kFilePillKey_ref(void) { return &kFilePillKey; }
MSBD_INTERNAL __typeof__(kViewLabelKey) *MSBDMenuCore_kViewLabelKey_ref(void) { return &kViewLabelKey; }
MSBD_INTERNAL __typeof__(kViewButtonKey) *MSBDMenuCore_kViewButtonKey_ref(void) { return &kViewButtonKey; }
MSBD_INTERNAL __typeof__(kViewPillKey) *MSBDMenuCore_kViewPillKey_ref(void) { return &kViewPillKey; }
MSBD_INTERNAL __typeof__(gAMButtonKeys) *MSBDMenuCore_gAMButtonKeys_ref(void) { return &gAMButtonKeys; }
MSBD_INTERNAL __typeof__(gAMLabelKeys) *MSBDMenuCore_gAMLabelKeys_ref(void) { return &gAMLabelKeys; }
MSBD_INTERNAL __typeof__(gAMPillKeys) *MSBDMenuCore_gAMPillKeys_ref(void) { return &gAMPillKeys; }
MSBD_INTERNAL __typeof__(kAudioPillKey) *MSBDMenuCore_kAudioPillKey_ref(void) { return &kAudioPillKey; }
MSBD_INTERNAL __typeof__(kHoverHandlerKey) *MSBDMenuCore_kHoverHandlerKey_ref(void) { return &kHoverHandlerKey; }
MSBD_INTERNAL __typeof__(kBackgroundKey) *MSBDMenuCore_kBackgroundKey_ref(void) { return &kBackgroundKey; }
MSBD_INTERNAL __typeof__(kAppLabelKey) *MSBDMenuCore_kAppLabelKey_ref(void) { return &kAppLabelKey; }
MSBD_INTERNAL __typeof__(kAppButtonKey) *MSBDMenuCore_kAppButtonKey_ref(void) { return &kAppButtonKey; }
MSBD_INTERNAL __typeof__(kAppPillKey) *MSBDMenuCore_kAppPillKey_ref(void) { return &kAppPillKey; }
MSBD_INTERNAL BOOL MSBDMenuCore_DMBarRTL(UIView *v) { return DMBarRTL(v); }
MSBD_INTERNAL CGRect MSBDMenuCore_DMBarRect(UIView *fg, BOOL rtl, CGRect r) { return DMBarRect(fg, rtl, r); }
MSBD_INTERNAL CGRect MSBDMenuCore_DMBarSnapRect(UIView *fg, BOOL rtl, CGRect r) { return DMBarSnapRect(fg, rtl, r); }
MSBD_INTERNAL CGFloat MSBDMenuCore_DMBarLead(UIView *fg, BOOL rtl, CGRect r) { return DMBarLead(fg, rtl, r); }
MSBD_INTERNAL CGFloat MSBDMenuCore_DMBarTrail(UIView *fg, BOOL rtl, CGRect r) { return DMBarTrail(fg, rtl, r); }
MSBD_INTERNAL CGAffineTransform MSBDMenuCore_DMBarShift(BOOL rtl, CGFloat dx) { return DMBarShift(rtl, dx); }
MSBD_INTERNAL CGFloat MSBDMenuCore_DMBarShiftOf(BOOL rtl, CGAffineTransform t) { return DMBarShiftOf(rtl, t); }
MSBD_INTERNAL __typeof__(gDMLocaleGen) *MSBDMenuCore_gDMLocaleGen_ref(void) { return &gDMLocaleGen; }
MSBD_INTERNAL CGRect MSBDMenuCore_DMBarUntransformed(UIView *v) { return DMBarUntransformed(v); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDMenuCore_DMKeyLogHides(UIPress *p) { return DMKeyLogHides(p); }
#endif
MSBD_INTERNAL __typeof__(gSMFitSlots) *MSBDMenuCore_gSMFitSlots_ref(void) { return &gSMFitSlots; }
MSBD_INTERNAL __typeof__(gDMScreenOff) *MSBDMenuCore_gDMScreenOff_ref(void) { return &gDMScreenOff; }
MSBD_INTERNAL void MSBDMenuCore_DMGateTimer(NSTimer *t) { DMGateTimer(t); }
MSBD_INTERNAL __typeof__(gStockBar) *MSBDMenuCore_gStockBar_ref(void) { return &gStockBar; }
MSBD_INTERNAL id MSBDMenuCore_DMCall(id obj, NSString *name) { return DMCall(obj, name); }
MSBD_INTERNAL id MSBDMenuCore_DMSBManager(const char *cls) { return DMSBManager(cls); }
MSBD_INTERNAL NSString *MSBDMenuCore_DMBoolStr(id obj, NSString *name) { return DMBoolStr(obj, name); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMControlCenterActive(void) { return DMControlCenterActive(); }
MSBD_INTERNAL NSString *MSBDMenuCore_DMDateString(void) { return DMDateString(); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMGARefuses(NSString *what) { return DMGARefuses(what); }
MSBD_INTERNAL void MSBDMenuCore_DMEnterSafeMode(void) { DMEnterSafeMode(); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMRespringNeedsVPNWarning(void) { return DMRespringNeedsVPNWarning(); }
MSBD_INTERNAL __typeof__(gOwnRespringAt) *MSBDMenuCore_gOwnRespringAt_ref(void) { return &gOwnRespringAt; }
MSBD_INTERNAL void MSBDMenuCore_DMRespringWarnThen(dispatch_block_t go) { DMRespringWarnThen(go); }
MSBD_INTERNAL void MSBDMenuCore_DMRespringChecked(void) { DMRespringChecked(); }
MSBD_INTERNAL void MSBDMenuCore_DMLock(void) { DMLock(); }
MSBD_INTERNAL void MSBDMenuCore_DMSleep(void) { DMSleep(); }
MSBD_INTERNAL void MSBDMenuCore_DMShutDown(void) { DMShutDown(); }
MSBD_INTERNAL void MSBDMenuCore_DMOpenURL(NSString *urlString, NSString *tag) { DMOpenURL(urlString, tag); }
MSBD_INTERNAL void MSBDMenuCore_DMAppStoreUpdates(void) { DMAppStoreUpdates(); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMAppNeedsFullScreen(NSString *bundleID) { return DMAppNeedsFullScreen(bundleID); }
MSBD_INTERNAL void MSBDMenuCore_DMOpenAppSettings(SBApplication *app) { DMOpenAppSettings(app); }
MSBD_INTERNAL void MSBDMenuCore_DMPrewarmQuitClear(NSString *bundleID) { DMPrewarmQuitClear(bundleID); }
MSBD_INTERNAL void MSBDMenuCore_DMForceQuit(SBApplication *app) { DMForceQuit(app); }
MSBD_INTERNAL SBApplication *MSBDMenuCore_DMFrontApp(void) { return DMFrontApp(); }
MSBD_INTERNAL void MSBDMenuCore_DMOwnHome(void (^home)(void)) { DMOwnHome(home); }
MSBD_INTERNAL void MSBDMenuCore_DMMinimize(void) { DMMinimize(); }
MSBD_INTERNAL __typeof__(gStatusTextColor) *MSBDMenuCore_gStatusTextColor_ref(void) { return &gStatusTextColor; }
MSBD_INTERNAL __typeof__(gSSHActive) *MSBDMenuCore_gSSHActive_ref(void) { return &gSSHActive; }
MSBD_INTERNAL __typeof__(kSSHButtonKey) *MSBDMenuCore_kSSHButtonKey_ref(void) { return &kSSHButtonKey; }
MSBD_INTERNAL __typeof__(kSSHIconKey) *MSBDMenuCore_kSSHIconKey_ref(void) { return &kSSHIconKey; }
MSBD_INTERNAL __typeof__(gVPNActive) *MSBDMenuCore_gVPNActive_ref(void) { return &gVPNActive; }
MSBD_INTERNAL __typeof__(gVPNAppBundleID) *MSBDMenuCore_gVPNAppBundleID_ref(void) { return &gVPNAppBundleID; }
MSBD_INTERNAL __typeof__(gVPNAppName) *MSBDMenuCore_gVPNAppName_ref(void) { return &gVPNAppName; }
MSBD_INTERNAL __typeof__(gVPNConfigName) *MSBDMenuCore_gVPNConfigName_ref(void) { return &gVPNConfigName; }
MSBD_INTERNAL __typeof__(gVPNManager) *MSBDMenuCore_gVPNManager_ref(void) { return &gVPNManager; }
MSBD_INTERNAL __typeof__(kVPNButtonKey) *MSBDMenuCore_kVPNButtonKey_ref(void) { return &kVPNButtonKey; }
MSBD_INTERNAL __typeof__(kVPNIconKey) *MSBDMenuCore_kVPNIconKey_ref(void) { return &kVPNIconKey; }
#if DEBUG
MSBD_INTERNAL __typeof__(gVPNFakeProvider) *MSBDMenuCore_gVPNFakeProvider_ref(void) { return &gVPNFakeProvider; }
#endif
MSBD_INTERNAL __typeof__(gWiFiMenuOn) *MSBDMenuCore_gWiFiMenuOn_ref(void) { return &gWiFiMenuOn; }
MSBD_INTERNAL __typeof__(kWiFiButtonKey) *MSBDMenuCore_kWiFiButtonKey_ref(void) { return &kWiFiButtonKey; }
MSBD_INTERNAL __typeof__(kWiFiIconKey) *MSBDMenuCore_kWiFiIconKey_ref(void) { return &kWiFiIconKey; }
MSBD_INTERNAL __typeof__(kBattButtonKey) *MSBDMenuCore_kBattButtonKey_ref(void) { return &kBattButtonKey; }
MSBD_INTERNAL __typeof__(kCCButtonKey) *MSBDMenuCore_kCCButtonKey_ref(void) { return &kCCButtonKey; }
MSBD_INTERNAL __typeof__(kCCIconKey) *MSBDMenuCore_kCCIconKey_ref(void) { return &kCCIconKey; }
MSBD_INTERNAL __typeof__(kCCPillKey) *MSBDMenuCore_kCCPillKey_ref(void) { return &kCCPillKey; }
MSBD_INTERNAL __typeof__(gAirPodsMenuOn) *MSBDMenuCore_gAirPodsMenuOn_ref(void) { return &gAirPodsMenuOn; }
MSBD_INTERNAL __typeof__(kAirPodsButtonKey) *MSBDMenuCore_kAirPodsButtonKey_ref(void) { return &kAirPodsButtonKey; }
MSBD_INTERNAL __typeof__(kAirPodsIconKey) *MSBDMenuCore_kAirPodsIconKey_ref(void) { return &kAirPodsIconKey; }
#if DEBUG
MSBD_INTERNAL __typeof__(gDMIconsUpdatedCalls) *MSBDMenuCore_gDMIconsUpdatedCalls_ref(void) { return &gDMIconsUpdatedCalls; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gDMIconsUpdatedLayouts) *MSBDMenuCore_gDMIconsUpdatedLayouts_ref(void) { return &gDMIconsUpdatedLayouts; }
#endif
MSBD_INTERNAL __typeof__(gShowMuteIcon) *MSBDMenuCore_gShowMuteIcon_ref(void) { return &gShowMuteIcon; }
MSBD_INTERNAL __typeof__(gMuteIconShown) *MSBDMenuCore_gMuteIconShown_ref(void) { return &gMuteIconShown; }
MSBD_INTERNAL __typeof__(kMuteIconKey) *MSBDMenuCore_kMuteIconKey_ref(void) { return &kMuteIconKey; }
MSBD_INTERNAL __typeof__(kIconsRecheckKey) *MSBDMenuCore_kIconsRecheckKey_ref(void) { return &kIconsRecheckKey; }
MSBD_INTERNAL __typeof__(kIconsStartKey) *MSBDMenuCore_kIconsStartKey_ref(void) { return &kIconsStartKey; }
MSBD_INTERNAL __typeof__(kIconsBornKey) *MSBDMenuCore_kIconsBornKey_ref(void) { return &kIconsBornKey; }
MSBD_INTERNAL __typeof__(kIconsSlowLookKey) *MSBDMenuCore_kIconsSlowLookKey_ref(void) { return &kIconsSlowLookKey; }
MSBD_INTERNAL __typeof__(gStatusIconsLeft) *MSBDMenuCore_gStatusIconsLeft_ref(void) { return &gStatusIconsLeft; }
MSBD_INTERNAL __typeof__(gAerialFlavor) *MSBDMenuCore_gAerialFlavor_ref(void) { return &gAerialFlavor; }
MSBD_INTERNAL NSString *MSBDMenuCore_DMAerialImageUUID(void) { return DMAerialImageUUID(); }
MSBD_INTERNAL double MSBDMenuCore_DMProcessAge(void) { return DMProcessAge(); }
MSBD_INTERNAL CGRect MSBDMenuCore_DMAerialOpeningFor(NSString *bundleID, CGRect usable) { return DMAerialOpeningFor(bundleID, usable); }
MSBD_INTERNAL void MSBDMenuCore_DMAerialTrigger(NSString *bundleID, CGRect frame) { DMAerialTrigger(bundleID, frame); }
MSBD_INTERNAL DMEngine MSBDMenuCore_DMActiveEngine(void) { return DMActiveEngine(); }
MSBD_INTERNAL NSString *MSBDMenuCore_DMSMNormEncoding(const char *e) { return DMSMNormEncoding(e); }
MSBD_INTERNAL NSString *MSBDMenuCore_DMSMSigOfMethod(Method m) { return DMSMSigOfMethod(m); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDMenuCore_DMSMCardIsFullSize(UIView *card) { return DMSMCardIsFullSize(card); }
#endif
MSBD_INTERNAL BOOL MSBDMenuCore_DMSMInFullScreenCard(UIView *v) { return DMSMInFullScreenCard(v); }
MSBD_INTERNAL UIView *MSBDMenuCore_DMSMMainBarOn(UIScreen *scr, UIView *strip) { return DMSMMainBarOn(scr, strip); }
MSBD_INTERNAL void MSBDMenuCore_DMSMMainBarChanged(UIView *fg) { DMSMMainBarChanged(fg); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMSMStripIsMenuBar(UIView *strip) { return DMSMStripIsMenuBar(strip); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMSMStripHidden(UIView *strip) { return DMSMStripHidden(strip); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMSMEngine(void) { return DMSMEngine(); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMFitEnabled(void) { return DMFitEnabled(); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMWindowedLaunchOn(void) { return DMWindowedLaunchOn(); }
MSBD_INTERNAL void MSBDMenuCore_DMDismissLibraryForWindow(NSString *bundleID) { DMDismissLibraryForWindow(bundleID); }
MSBD_INTERNAL void MSBDMenuCore_DMLaunchAsWindow(NSString *bundleID) { DMLaunchAsWindow(bundleID); }
MSBD_INTERNAL UIWindow *MSBDMenuCore_DMStatusBarWindow(void) { return DMStatusBarWindow(); }
MSBD_INTERNAL void MSBDMenuCore_DMCoverShowFor(double hold) { DMCoverShowFor(hold); }
MSBD_INTERNAL void MSBDMenuCore_DMCoverFadeOut(NSTimeInterval delay) { DMCoverFadeOut(delay); }
MSBD_INTERNAL void MSBDMenuCore_DMWaitFor(BOOL (^condition)(void), int tries, void (^done)(BOOL ok)) { DMWaitFor(condition, tries, done); }
MSBD_INTERNAL __typeof__(kMilkyWayBackLevel) *MSBDMenuCore_kMilkyWayBackLevel_ref(void) { return &kMilkyWayBackLevel; }
MSBD_INTERNAL __typeof__(gDockMenuOpen) *MSBDMenuCore_gDockMenuOpen_ref(void) { return &gDockMenuOpen; }
MSBD_INTERNAL __typeof__(gDockMenuWindow) *MSBDMenuCore_gDockMenuWindow_ref(void) { return &gDockMenuWindow; }
MSBD_INTERNAL __typeof__(gHomeMenuOpen) *MSBDMenuCore_gHomeMenuOpen_ref(void) { return &gHomeMenuOpen; }
MSBD_INTERNAL BOOL MSBDMenuCore_DMIconMenuOpen(void) { return DMIconMenuOpen(); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDMenuCore_DMDockIconMenuOpen(void) { return DMDockIconMenuOpen(); }
#endif
MSBD_INTERNAL __typeof__(gFullScreenActivatedBundle) *MSBDMenuCore_gFullScreenActivatedBundle_ref(void) { return &gFullScreenActivatedBundle; }
MSBD_INTERNAL NSUInteger MSBDMenuCore_DMMilkyWayWindowCount(void) { return DMMilkyWayWindowCount(); }
MSBD_INTERNAL NSUInteger MSBDMenuCore_DMVisibleWindowCount(void) { return DMVisibleWindowCount(); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMFullScreenAppInFront(void) { return DMFullScreenAppInFront(); }
MSBD_INTERNAL CGFloat MSBDMenuCore_DMDesiredWindowLevel(void) { return DMDesiredWindowLevel(); }
MSBD_INTERNAL UIWindow *MSBDMenuCore_DMWindowLayer(void) { return DMWindowLayer(); }
MSBD_INTERNAL void MSBDMenuCore_DMApplyWindowLevel(void) { DMApplyWindowLevel(); }
MSBD_INTERNAL __typeof__(gWindowsHiddenForLibrary) *MSBDMenuCore_gWindowsHiddenForLibrary_ref(void) { return &gWindowsHiddenForLibrary; }
MSBD_INTERNAL __typeof__(gBarOverHidingApp) *MSBDMenuCore_gBarOverHidingApp_ref(void) { return &gBarOverHidingApp; }
MSBD_INTERNAL BOOL MSBDMenuCore_DMSwitcherVisible(void) { return DMSwitcherVisible(); }
MSBD_INTERNAL void MSBDMenuCore_DMSyncWindowFade(void) { DMSyncWindowFade(); }
MSBD_INTERNAL __typeof__(gForceFullScreenLaunch) *MSBDMenuCore_gForceFullScreenLaunch_ref(void) { return &gForceFullScreenLaunch; }
MSBD_INTERNAL void MSBDMenuCore_DMMinimizeWindow(UIView *window) { DMMinimizeWindow(window); }
MSBD_INTERNAL void MSBDMenuCore_DMMinimizeStage(UIView *stage) { DMMinimizeStage(stage); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMSurfaceWindowForApp(NSString *bundleID) { return DMSurfaceWindowForApp(bundleID); }
MSBD_INTERNAL __typeof__(gIconTapLaunch) *MSBDMenuCore_gIconTapLaunch_ref(void) { return &gIconTapLaunch; }
MSBD_INTERNAL BOOL MSBDMenuCore_DMBringFullScreenAppForward(NSString *bundleID) { return DMBringFullScreenAppForward(bundleID); }
MSBD_INTERNAL __typeof__(gPendingWindowFrame) *MSBDMenuCore_gPendingWindowFrame_ref(void) { return &gPendingWindowFrame; }
MSBD_INTERNAL __typeof__(gLastWindowFrames) *MSBDMenuCore_gLastWindowFrames_ref(void) { return &gLastWindowFrames; }
MSBD_INTERNAL UIView *MSBDMenuCore_DMTopWindow(void) { return DMTopWindow(); }
MSBD_INTERNAL SBApplication *MSBDMenuCore_DMAppForBundle(NSString *bundleID) { return DMAppForBundle(bundleID); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMWindowsInFront(void) { return DMWindowsInFront(); }
MSBD_INTERNAL void MSBDMenuCore_DMZetsuLaunch(NSString *bundleID) { DMZetsuLaunch(bundleID); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMZetsuWindowOnItsWay(NSString *bundleID) { return DMZetsuWindowOnItsWay(bundleID); }
MSBD_INTERNAL __typeof__(kZetsuFrontLevel) *MSBDMenuCore_kZetsuFrontLevel_ref(void) { return &kZetsuFrontLevel; }
MSBD_INTERNAL id MSBDMenuCore_DMZetsuController(UIWindow *w) { return DMZetsuController(w); }
MSBD_INTERNAL __typeof__(kZetsuBarStartKey) *MSBDMenuCore_kZetsuBarStartKey_ref(void) { return &kZetsuBarStartKey; }
MSBD_INTERNAL SBApplication *MSBDMenuCore_DMActiveApp(void) { return DMActiveApp(); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMSceneIsStageScene(id scene, NSString *bundle) { return DMSceneIsStageScene(scene, bundle); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMScreenOnAndUnlocked(void) { return DMScreenOnAndUnlocked(); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMSceneFrameIsCanvas(CGRect f) { return DMSceneFrameIsCanvas(f); }
#if DEBUG
MSBD_INTERNAL void MSBDMenuCore_DMSymbolize(unsigned long long a) { DMSymbolize(a); }
#endif
MSBD_INTERNAL BOOL MSBDMenuCore_DMLockUp(id mgr) { return DMLockUp(mgr); }
MSBD_INTERNAL __typeof__(kBarLaidOutLockedKey) *MSBDMenuCore_kBarLaidOutLockedKey_ref(void) { return &kBarLaidOutLockedKey; }
#if DEBUG
MSBD_INTERNAL __typeof__(gDMBarForceLockedOnce) *MSBDMenuCore_gDMBarForceLockedOnce_ref(void) { return &gDMBarForceLockedOnce; }
#endif
MSBD_INTERNAL __typeof__(gDMCSPullPending) *MSBDMenuCore_gDMCSPullPending_ref(void) { return &gDMCSPullPending; }
MSBD_INTERNAL __typeof__(gDMCSPullAt) *MSBDMenuCore_gDMCSPullAt_ref(void) { return &gDMCSPullAt; }
MSBD_INTERNAL BOOL MSBDMenuCore_DMBarLockedNow(void) { return DMBarLockedNow(); }
MSBD_INTERNAL void MSBDMenuCore_DMBarCoverLeaving(void) { DMBarCoverLeaving(); }
MSBD_INTERNAL void MSBDMenuCore_DMRelayoutUnattachedBars(NSString *why) { DMRelayoutUnattachedBars(why); }
MSBD_INTERNAL void MSBDMenuCore_DMHideAppBarItemsOf(UIView *fg) { DMHideAppBarItemsOf(fg); }
MSBD_INTERNAL void MSBDMenuCore_DMHideAppBarItemsNow(void) { DMHideAppBarItemsNow(); }
MSBD_INTERNAL void MSBDMenuCore_DMSnapInvalidate(void) { DMSnapInvalidate(); }
MSBD_INTERNAL void MSBDMenuCore_DMSnapBegin(void) { DMSnapBegin(); }
MSBD_INTERNAL void MSBDMenuCore_DMSnapEnd(void) { DMSnapEnd(); }
MSBD_INTERNAL NSArray<UIWindow *> *MSBDMenuCore_DMAllWindows(void) { return DMAllWindows(); }
MSBD_INTERNAL NSArray<UIView *> *MSBDMenuCore_DMAerialStages(void) { return DMAerialStages(); }
MSBD_INTERNAL NSArray<UIView *> *MSBDMenuCore_DMAerialStagesAll(void) { return DMAerialStagesAll(); }
MSBD_INTERNAL NSString *MSBDMenuCore_DMStageBundle(UIView *stage) { return DMStageBundle(stage); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMStageMinimized(UIView *stage) { return DMStageMinimized(stage); }
MSBD_INTERNAL UIView *MSBDMenuCore_DMTopStage(void) { return DMTopStage(); }
MSBD_INTERNAL UIView *MSBDMenuCore_DMStageForBundle(NSString *bundleID) { return DMStageForBundle(bundleID); }
MSBD_INTERNAL void MSBDMenuCore_DMAerialMoveStage(UIView *stage, CGRect target, void (^done)(void)) { DMAerialMoveStage(stage, target, done); }
MSBD_INTERNAL CGRect MSBDMenuCore_DMSnapWindowOf(UIView *st) { return DMSnapWindowOf(st); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMA5MacGeometry(void) { return DMA5MacGeometry(); }
MSBD_INTERNAL int MSBDMenuCore_DMDockSideNow(CGSize screen) { return DMDockSideNow(screen); }
MSBD_INTERNAL CGRect MSBDMenuCore_DMUsableArea(void) { return DMUsableArea(); }
MSBD_INTERNAL CGRect MSBDMenuCore_DMLayoutFrame(NSString *name) { return DMLayoutFrame(name); }
MSBD_INTERNAL CGRect MSBDMenuCore_DMNewWindowFrame(void) { return DMNewWindowFrame(); }
MSBD_INTERNAL CGRect MSBDMenuCore_DMOpeningWindowFrameFor(NSString *bundle) { return DMOpeningWindowFrameFor(bundle); }
MSBD_INTERNAL __typeof__(gFitGroup) *MSBDMenuCore_gFitGroup_ref(void) { return &gFitGroup; }
MSBD_INTERNAL void MSBDMenuCore_DMOpenFullScreen(NSString *bundleID) { DMOpenFullScreen(bundleID); }
MSBD_INTERNAL __typeof__(gCtxAskedAt) *MSBDMenuCore_gCtxAskedAt_ref(void) { return &gCtxAskedAt; }
MSBD_INTERNAL __typeof__(kStageBarHeight) *MSBDMenuCore_kStageBarHeight_ref(void) { return &kStageBarHeight; }
MSBD_INTERNAL __typeof__(kStageLightsKey) *MSBDMenuCore_kStageLightsKey_ref(void) { return &kStageLightsKey; }
MSBD_INTERNAL __typeof__(kStageClosingKey) *MSBDMenuCore_kStageClosingKey_ref(void) { return &kStageClosingKey; }
MSBD_INTERNAL UIView *MSBDMenuCore_DMStageInnerView(UIView *stage) { return DMStageInnerView(stage); }
MSBD_INTERNAL __typeof__(gStatusLightsFrame) *MSBDMenuCore_gStatusLightsFrame_ref(void) { return &gStatusLightsFrame; }
MSBD_INTERNAL __typeof__(gStatusLightsDotY) *MSBDMenuCore_gStatusLightsDotY_ref(void) { return &gStatusLightsDotY; }
MSBD_INTERNAL __typeof__(gStatusLightsTime) *MSBDMenuCore_gStatusLightsTime_ref(void) { return &gStatusLightsTime; }
MSBD_INTERNAL void MSBDMenuCore_DMApplyGroupSlots(UIView *fresh) { DMApplyGroupSlots(fresh); }
MSBD_INTERNAL __typeof__(kStageGestureKey) *MSBDMenuCore_kStageGestureKey_ref(void) { return &kStageGestureKey; }
MSBD_INTERNAL BOOL MSBDMenuCore_DMHardwareKeyboardAttached(void) { return DMHardwareKeyboardAttached(); }
MSBD_INTERNAL __typeof__(gRestoringWindows) *MSBDMenuCore_gRestoringWindows_ref(void) { return &gRestoringWindows; }
MSBD_INTERNAL id MSBDMenuCore_DMKeyboardFocusController(void) { return DMKeyboardFocusController(); }
MSBD_INTERNAL NSString *MSBDMenuCore_DMBundleOfSceneID(id scene) { return DMBundleOfSceneID(scene); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMThirdWindowSides(NSString *bundleID, NSString **leftOut, NSString **rightOut) { return DMThirdWindowSides(bundleID, leftOut, rightOut); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMAppSupportsMultipleScenes(NSString *bundleID) { return DMAppSupportsMultipleScenes(bundleID); }
MSBD_INTERNAL NSArray *MSBDMenuCore_DMUserRunningApps(void) { return DMUserRunningApps(); }
MSBD_INTERNAL void MSBDMenuCore_DMForceQuitAll(void) { DMForceQuitAll(); }
MSBD_INTERNAL void MSBDMenuCore_DMShowForceQuitList(UIView *host) { DMShowForceQuitList(host); }
MSBD_INTERNAL NSSet<NSString *> *MSBDMenuCore_DMLiveRunningBundleIDs(void) { return DMLiveRunningBundleIDs(); }
MSBD_INTERNAL void MSBDMenuCore_DMNativeStepBackForOpen(NSString *what) { DMNativeStepBackForOpen(what); }
MSBD_INTERNAL void MSBDMenuCore_DMNoteOwnPasteboardCopy(void) { DMNoteOwnPasteboardCopy(); }
MSBD_INTERNAL CGFloat MSBDMenuCore_DMMemMonLayoutIcon(UIView *fg, CGFloat left, CGFloat midY, UIFont *barFont, CGFloat k) { return DMMemMonLayoutIcon(fg, left, midY, barFont, k); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMWPBarBackdrop(UIView *fg, MSBDWPTop *top) { return DMWPBarBackdrop(fg, top); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMCCPanelOwnsCCBars(void) { return DMCCPanelOwnsCCBars(); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMCCPanelEscape(NSSet<UIPress *> *presses) { return DMCCPanelEscape(presses); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMCCPanelLeavesDesktop(void) { return DMCCPanelLeavesDesktop(); }
MSBD_INTERNAL dispatch_block_t MSBDMenuCore_DMCCTCloseThen(dispatch_block_t action) { return DMCCTCloseThen(action); }
MSBD_INTERNAL void MSBDMenuCore_DMCCTScreenOff(void) { DMCCTScreenOff(); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMCC18PanelEscape(NSSet<UIPress *> *presses) { return DMCC18PanelEscape(presses); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMCC18OwnsCCBars(void) { return DMCC18OwnsCCBars(); }
MSBD_INTERNAL void MSBDMenuCore_DMPromptBeforeLaunch(NSString *newBundle, NSString *leftBundle, NSString *rightBundle, void (^launch)(CGRect frame)) { DMPromptBeforeLaunch(newBundle, leftBundle, rightBundle, launch); }
MSBD_INTERNAL DMRow *MSBDMenuCore_DMMinimizeAllRowFor(UIView *barItem) { return DMMinimizeAllRowFor(barItem); }
MSBD_INTERNAL void MSBDMenuCore_DMOpenWindowMenu(UIButton *btn) { DMOpenWindowMenu(btn); }
MSBD_INTERNAL __typeof__(gShowSeconds) *MSBDMenuCore_gShowSeconds_ref(void) { return &gShowSeconds; }
MSBD_INTERNAL __typeof__(gShowWindowButtons) *MSBDMenuCore_gShowWindowButtons_ref(void) { return &gShowWindowButtons; }
MSBD_INTERNAL __typeof__(gHideMultitaskingDots) *MSBDMenuCore_gHideMultitaskingDots_ref(void) { return &gHideMultitaskingDots; }
MSBD_INTERNAL __typeof__(gDotsAffordance) *MSBDMenuCore_gDotsAffordance_ref(void) { return &gDotsAffordance; }
MSBD_INTERNAL __typeof__(gDotsOwnChange) *MSBDMenuCore_gDotsOwnChange_ref(void) { return &gDotsOwnChange; }
MSBD_INTERNAL __typeof__(kDotsWantAlphaKey) *MSBDMenuCore_kDotsWantAlphaKey_ref(void) { return &kDotsWantAlphaKey; }
MSBD_INTERNAL __typeof__(kDotsWantHiddenKey) *MSBDMenuCore_kDotsWantHiddenKey_ref(void) { return &kDotsWantHiddenKey; }
MSBD_INTERNAL __typeof__(kDotsHolderKey) *MSBDMenuCore_kDotsHolderKey_ref(void) { return &kDotsHolderKey; }
MSBD_INTERNAL __typeof__(kDotsTouchOffKey) *MSBDMenuCore_kDotsTouchOffKey_ref(void) { return &kDotsTouchOffKey; }
MSBD_INTERNAL __typeof__(gDotsViews) *MSBDMenuCore_gDotsViews_ref(void) { return &gDotsViews; }
MSBD_INTERNAL __typeof__(gShowSpotlight) *MSBDMenuCore_gShowSpotlight_ref(void) { return &gShowSpotlight; }
MSBD_INTERNAL __typeof__(gClockOpensToday) *MSBDMenuCore_gClockOpensToday_ref(void) { return &gClockOpensToday; }
MSBD_INTERNAL void MSBDMenuCore_DMTodayGiveBack(NSString *why) { DMTodayGiveBack(why); }
MSBD_INTERNAL void MSBDMenuCore_DMToggleTodayViewFrom(UIButton *clockBtn) { DMToggleTodayViewFrom(clockBtn); }
MSBD_INTERNAL void MSBDMenuCore_DMOpenAppFullScreenThen(NSString *bundleID, void (^then)(void)) { DMOpenAppFullScreenThen(bundleID, then); }
MSBD_INTERNAL void MSBDMenuCore_DMOpenAppFullScreen(NSString *bundleID) { DMOpenAppFullScreen(bundleID); }
MSBD_INTERNAL void MSBDMenuCore_DMOpenSettingsLinkAs(NSString *link, BOOL windowed, int attempt) { DMOpenSettingsLinkAs(link, windowed, attempt); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMCoverSheetShown(void) { return DMCoverSheetShown(); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMSMWindowAction(NSString *key, NSString *name) { return DMSMWindowAction(key, name); }
MSBD_INTERNAL NSString *MSBDMenuCore_DMSMFullScreenBundle(void) { return DMSMFullScreenBundle(); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMSMFrontIsFullScreen(void) { return DMSMFrontIsFullScreen(); }
#if DEBUG
MSBD_INTERNAL NSString *MSBDMenuCore_DMSMCardBundle(UIView *card) { return DMSMCardBundle(card); }
#endif
MSBD_INTERNAL BOOL MSBDMenuCore_DMSMTitleBarAtScreenPoint(CGPoint p, UIScreen *screen, UIView *hit) { return DMSMTitleBarAtScreenPoint(p, screen, hit); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMSMScreenInSwitcher(UIScreen *screen) { return DMSMScreenInSwitcher(screen); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMSMCardGoesHome(UIView *card) { return DMSMCardGoesHome(card); }
MSBD_INTERNAL UIView *MSBDMenuCore_DMSMCardOfView(UIView *v) { return DMSMCardOfView(v); }
MSBD_INTERNAL void MSBDMenuCore_DMSMFitTick(BOOL force) { DMSMFitTick(force); }
MSBD_INTERNAL void MSBDMenuCore_DMAutoHideSMSlideBars(BOOL show, CGFloat h, BOOL animated) { DMAutoHideSMSlideBars(show, h, animated); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMSMFree(void) { return DMSMFree(); }
MSBD_INTERNAL void MSBDMenuCore_DMAutoHideSMRetop(BOOL layout, BOOL active, BOOL modeChanged) { DMAutoHideSMRetop(layout, active, modeChanged); }
MSBD_INTERNAL BOOL MSBDMenuCore_DMAutoHideSMPressHolds(void) { return DMAutoHideSMPressHolds(); }
MSBD_INTERNAL DMRow *MSBDMenuCore_DMWindowPinMenuRow(NSString *barKey, BOOL otherBar) { return DMWindowPinMenuRow(barKey, otherBar); }
MSBD_INTERNAL UIView *MSBDMenuCore_DMKeepCoveredActive(UIView *top) { return DMKeepCoveredActive(top); }
