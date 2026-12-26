// FEATURE: system-menus
// MSBDSystemMenus.m -- Wave 1 M05 module: Wi-Fi menu, Battery menu + charge-hold plug + battery-%-inside,
// AirPods menu, Live Activities pills & hosted app activities, Modern/Classic About This iPad + About App,
// Audio menu + single-source + calls guard, and Silent Mode Mute icon.
#define MSBD_SYSTEMMENUS_TU 1
#define MSBD_MEM_MODEL_NO_IMPL 1

#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <IOKit/IOKitLib.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <dlfcn.h>
#include <notify.h>
#include <unistd.h>
#include <sys/stat.h>
#include <sys/sysctl.h>
#include <sys/utsname.h>
#include <mach/mach.h>
#ifndef MSBD_M05_UNIT_TEST
extern void MSHookMessageEx(Class _class, SEL message, IMP hook, IMP *old);
#else
__attribute__((unused)) static inline void MSHookMessageEx(Class _c, SEL _s, IMP _h, IMP *_o) {
    Method _m = class_getInstanceMethod(_c, _s);
    if (_o) *_o = _m ? method_getImplementation(_m) : NULL;
    if (_m) method_setImplementation(_m, _h);
}
#endif

#import "MSBDSystemMenus.h"
#import "MSBDNativeWindowFinder.h"
#include "DriveStyle.h"
#include "JailbreakInfo.h"
#include "../common/StandardRenderer.h"
#include "../common/MemoryPressure.h"
#include "../common/Composing.h"   // (an input method's own keys)
#include "../common/CommandKey.h"   // (which key a Command letter means in the layout in use, 770)
#include "../common/BatteryMenu.h"
#include "../common/ChargeEstimate.h"         // (the time until full, 1.8.9.6: Jikan's estimator, GPL-3.0, ported by Poyrik -- see its notice)
#include "../common/ChargeEstimateTarget.h"
#include <mach/mach_time.h>
#include "../common/BatteryInside.h"
#include "../common/BatteryHealthLink.h"
#include "../common/SleepGuard.h"
#include "../common/AXText.h"
#include "../common/AirPodsMenu.h"
#include "../common/LiveActivities.h"
#include "../common/AppIconFormat.h"   // (E33: the pill's app icon from the small size)
#include "../common/AboutWindow.h"
#include "../common/AboutClassicRule.h"
#include "../common/SmoothDrag.h"
#include "../common/MemoryMonitorModel.h"
#include "../common/CrashExplain.h"
#include "../common/CrashGuard.h"
#include "../common/IconThemeIDs.h"
#include "../common/AppIconClip.h"
#include "../common/OtherTweaks.h"
#include "../common/ShotMode.h"
#include "../common/AudioTitle.h"
#include "../common/MenuBarHeight.h"
#include "../common/Hypervisor.h"
#include "../common/ReduceMotion.h"
#include "../common/LightFeel.h"   // (1.8.9.7: About This iPad's red light: its x fades in and out as a window's lights' symbols do)
#include "../common/SettingsRoot.h"
#include "../common/AlertQueue.h"
#include "../common/CCController.h"
#import "../common/FocusLock.h"

static void DMOpenWiFiMenu(UIButton *btn);
static void DMWiFiMenuGone(NSString *why);
static void DMOpenBatteryMenu(UIButton *btn);
static void DMBattOpenControlCenter(UIButton *btn);
static void DMBattMenuGone(NSString *why);
static void DMBattCCLight(BOOL lit);
__attribute__((noinline)) static void DMAirPodsMenuGone(NSString *why);
MSBD_INTERNAL void MSBDIdleWakeAll(void);   // (MSBDCoreInit.x: the timers look at once and keep their full pace)
static void DMLAMenuGone(NSString *why);

// ---- Local inline bridges to MSBDCoreInternal.h ----
#define gDMBarSize (*MSBDCoreBarSizePtr())
#define gCopies (MSBDCoreCopiesTable())
#define gAllBarCopies (MSBDCoreAllBarCopiesTable())
#define gDMScreenOff (*MSBDCoreScreenOffPtr())
#define gWiFiMenuOn (*MSBDCoreWiFiMenuOnPtr())
#define gBattMenuOn (*MSBDCoreBattMenuOnPtr())
#define gAirPodsMenuOn (*MSBDCoreAirPodsMenuOnPtr())
#define gShowMuteIcon (*MSBDCoreShowMuteIconPtr())
#define gRingerMuted (*MSBDCoreRingerMutedPtr())
#define gSBItemHooks (*MSBDCoreSBItemHooksPtr())
#define gOverlay (MSBDCoreOverlayView())
#define gMenuWindow (MSBDCoreMenuWindow())
#define gMenuRotator (MSBDCoreMenuRotator())
#define kOverlayEscapeKey (MSBDCoreOverlayEscapeKey())
#define kLogoKey (MSBDCoreLogoKey())
#define kClockButtonKey (MSBDCoreClockButtonKey())
#define kHoldKey (MSBDCoreHoldKey())
#define kNoClockLayoutKey (MSBDCoreNoClockLayoutKey())
#define kAudioLabelKey (MSBDCoreAudioLabelKey())
#define kAudioPillKey (MSBDCoreAudioPillKey())
#define kWiFiIconKey (MSBDCoreWiFiIconKey())
#define kWiFiButtonKey (MSBDCoreWiFiButtonKey())
#define kBattButtonKey (MSBDCoreBattButtonKey())
#define kCCIconKey (MSBDCoreCCIconKey())
#define kCCButtonKey (MSBDCoreCCButtonKey())
#define kCCPillKey (MSBDCoreCCPillKey())
#define kAirPodsButtonKey (MSBDCoreAirPodsButtonKey())
#define kAirPodsIconKey (MSBDCoreAirPodsIconKey())
#define kMuteIconKey (MSBDCoreMuteIconKey())
#if DEBUG
#define gDMIconsUpdatedCalls (*MSBDCoreIconsUpdatedCallsPtr())
#define gDMIconsUpdatedLayouts (*MSBDCoreIconsUpdatedLayoutsPtr())
static inline void DMSymbolize(unsigned long long a) { MSBDCoreSymbolize(a); }
#endif

static inline BOOL DMCtorSkip(const char *step) { return MSBDCtorSkip(step); }
static inline id DMCall(id obj, NSString *name) { return MSBDCall(obj, name); }
static inline id DMSBManager(const char *cls) { return MSBDSBManager(cls); }
static inline SBApplication *DMFrontApp(void) { return MSBDFrontApp(); }
static inline void DMOpenApp(NSString *bundleID) { MSBDOpenApp(bundleID); }
static inline NSArray<UIWindow *> *DMAllWindows(void) { return MSBDCoreAllWindows(); }
static inline void DMCloseOverlay(void) { MSBDCoreCloseOverlay(); }
static inline dispatch_block_t DMCloseThen(dispatch_block_t action) { return MSBDCoreCloseThen(action); }
static inline UIButton *DMDialogButton(NSString *title, BOOL bold, UIColor *color, CGRect frame, dispatch_block_t action) { return MSBDCoreDialogButton(title, bold, color, frame, action); }
static inline BOOL DMGARefuses(NSString *what) { return MSBDCoreGARefuses(what); }
static inline UIVisualEffectView *DMMakeBlur(CGFloat radius) { return MSBDCoreMakeBlur(radius); }
static inline UIControl *DMMakeOverlay(UIView *host, CGFloat dimAlpha) { return MSBDCoreMakeOverlay(host, dimAlpha); }
static inline double DMProcessAge(void) { return MSBDCoreProcessAge(); }
static inline id DMProxyForBundle(NSString *bundleID) { return MSBDCoreProxyForBundle(bundleID); }
static inline NSString *DMStageBundle(UIView *stage) { return MSBDCoreStageBundle(stage); }

static inline void DMAbout(void) { MSBDCoreAbout(); }
static inline UIImage *DMAppIcon(NSString *bundleID) { return MSBDCoreAppIcon(bundleID); }
static inline void DMAttachMenuHover(UIControl *overlay, UIView *fg, UIView *host, UIButton *currentButton) { MSBDCoreAttachMenuHover(overlay, fg, host, currentButton); }
static inline CGFloat DMBarCopyHeight(UIView *fg) { return MSBDCoreBarCopyHeight(fg); }
static inline CGFloat DMBarItemScale(UIView *fg) { return MSBDCoreBarItemScale(fg); }
static inline CGFloat DMBarLead(UIView *fg, BOOL rtl, CGRect r) { return MSBDCoreBarLead(fg, rtl, r); }
static inline BOOL DMBarRTL(UIView *v) { return MSBDCoreBarRTL(v); }
static inline CGRect DMBarRect(UIView *fg, BOOL rtl, CGRect r) { return MSBDCoreBarRect(fg, rtl, r); }
static inline CGRect DMBarSnapRect(UIView *fg, BOOL rtl, CGRect r) { return MSBDCoreBarSnapRect(fg, rtl, r); }
static inline CGFloat DMBarTrail(UIView *fg, BOOL rtl, CGRect r) { return MSBDCoreBarTrail(fg, rtl, r); }
static inline void DMBattHoldHookInit(void) { MSBDCoreBattHoldHookInit(); }
static inline BOOL DMButtonPointerEffects(void) { return MSBDCoreButtonPointerEffects(); }
static inline BOOL DMCCPanelWanted(void) { return MSBDCoreCCPanelWanted(); }
static inline NSString *DMCCTFrameworkString(const char *framework, const char *symbol) { return MSBDCoreCCTFrameworkString(framework, symbol); }
static inline UIImage *DMCCTSymbol(NSString *name, CGFloat pt, UIImageSymbolWeight w) { return MSBDCoreCCTSymbol(name, pt, w); }
static inline void DMCCTWiFiListChanged(void) { MSBDCoreCCTWiFiListChanged(); }
static inline BOOL DMCCTWiFiPageShown(void) { return MSBDCoreCCTWiFiPageShown(); }
#define DMControlCenterActive MSBDCoreControlCenterActive
static inline id DMControlCenterController(void) { return MSBDCoreControlCenterController(); }
static inline CGRect DMConvertToHost(UIView *view, CGRect rect, UIView *host) { return MSBDCoreConvertToHost(view, rect, host); }
static inline BOOL DMCoverSheetShown(void) { return MSBDCoreCoverSheetShown(); }
static inline void DMDispSettingsOpenIPad(NSString *display) { MSBDCoreDispSettingsOpenIPad(display); }
static inline CGFloat DMEffectiveAlpha(UIView *v) { return MSBDCoreEffectiveAlpha(v); }
MSBD_INTERNAL UIScreen *MSBDDisp_DMExternalScreenOf(UIView *v);   // (MSBDDisplayRegistry.h)
static inline UIScreen *DMExternalScreenOf(UIView *v) { return MSBDDisp_DMExternalScreenOf(v); }
static inline BOOL DMFocusLock18OK(void) { return MSBDCoreFocusLock18OK(); }
static inline uint64_t DMFootprintBytes(int pid) { return MSBDCoreFootprintBytes(pid); }
static inline void DMForceLeftToRight(UIView *v, int depth) { MSBDCoreForceLeftToRight(v, depth); }
static inline void DMGateTimer(NSTimer *t) { MSBDCoreGateTimer(t); }
static inline BOOL DMHardwareKeyboardAttached(void) { return MSBDCoreHardwareKeyboardAttached(); }
static inline UIView *DMHostFor(UIView *fg) { return MSBDCoreHostFor(fg); }
static inline CGRect DMImageInkRect(UIImage *img) { return MSBDCoreImageInkRect(img); }
static inline BOOL DMIsMenuWindowHost(UIView *host) { return MSBDCoreIsMenuWindowHost(host); }
static inline UIColor *DMLightColor(NSInteger i) { return MSBDCoreLightColor(i); }
static inline void DMLoadPrefs(void) { MSBDCoreLoadPrefs(); }
static inline BOOL DMLockUp(id mgr) { return MSBDCoreLockUp(mgr); }
static inline UIControl *DMMakeOverlayFor(UIView *host, CGFloat dimAlpha, BOOL menu) { return MSBDCoreMakeOverlayFor(host, dimAlpha, menu); }
static inline UIView *DMMakePanelLike(NSArray *items, UIView *old) { return MSBDCoreMakePanelLike(items, old); }
static inline CGFloat DMMenuBarHeightHere(void) { return MSBDCoreMenuBarHeightHere(); }
static inline UIColor *DMMenuDividerColor(void) { return MSBDCoreMenuDividerColor(); }
static inline CGFloat DMMenuHostWidth(UIView *host) { return MSBDCoreMenuHostWidth(host); }
static inline CGFloat DMMenuHostHeight(UIView *host) { return MSBDCoreMenuHostHeight(host); }
static inline CGFloat DMMenuRowH(void) { return MSBDCoreMenuRowH(); }
static inline CGFloat DMMenuScreenHeight(void) { return MSBDCoreMenuScreenHeight(); }
static inline CGFloat DMMenuSepH(void) { return MSBDCoreMenuSepH(); }
static inline int DMMenuSize(void) { return MSBDCoreMenuSize(); }
static inline CGFloat DMMenuTextPt(void) { return MSBDCoreMenuTextPt(); }
static inline BOOL DMNewOS(void) { return MSBDCoreNewOS(); }
static inline void DMOpenURL(NSString *urlString, NSString *tag) { MSBDCoreOpenURL(urlString, tag); }
static inline int DMPidForApp(SBApplication *app) { return MSBDCorePidForApp(app); }
static inline void DMPresentMenu(UIButton *btn, const void *labelKey, const void *pillKey, NSArray *items) { MSBDCorePresentMenu(btn, labelKey, pillKey, items); }
static inline void DMRemoveOverlayNow(void) { MSBDCoreRemoveOverlayNow(); }
static inline BOOL DMRowsHostLocked(void) { return MSBDCoreRowsHostLocked(); }
static inline void DMSBDiagFlush(void) { MSBDCoreSBDiagFlush(); }
static inline BOOL DMSBUseSTUI(void) { return MSBDCoreSBUseSTUI(); }
static inline BOOL DMStockVPNRecheck(UIView *fg) { return MSBDCoreStockVPNRecheck(fg); }
static inline BOOL DMTitleTapWithMenuOpen(UIButton *btn) { return MSBDCoreTitleTapWithMenuOpen(btn); }
static inline UIView *DMTopStage(void) { return MSBDCoreTopStage(); }
static inline UIView *DMTrailingContainer(UIView *fg) { return MSBDCoreTrailingContainer(fg); }
static inline NSArray *DMUserRunningApps(void) { return MSBDCoreUserRunningApps(); }
static inline BOOL DMWindowsOwnStatusBar(void) { return MSBDCoreWindowsOwnStatusBar(); }
static inline UIImage *DMDrivePictureInStyle(int kind, CGFloat side, int style) { return MSBDDrivePictureInStyle(kind, side, style); }
static inline int DMDriveIconStyleStored(void) { return MSBDDriveIconStyleStored(); }
static inline NSSet<NSString *> *DMFinderHiddenApps(void) { return MSBDFinderHiddenApps(); }

// ==== SECTION: WiFiMenu ====
// WiFiMenu.h -- the Wi-Fi menu (2 Oct 2026), included into StatusBar.x. Settings > Status Bar > Wi-Fi Menu (pref wifiMenu, on unless switched off where the iPad supports it (DMWiFiSupported);
// iPadOS 15/16, and 17 (DMWiFiOSOK)): our own Wi-Fi icon in the menu bar, nearest the status icons (iOS's own Wi-Fi item is left out of our bars then, see
// DMHideStockWiFi), and a Mac-style drop-down: the Wi-Fi switch, the current network (tick, lock, bars), the networks nearby (a known one is
// joined; an unknown secured one opens its page in Settings), Other Networks… and Wi-Fi Settings….
// The list comes from WiFiKit's WFNetworkListController, the same list Control Center's own Wi-Fi module drives (CCUIWiFiMenuModuleViewController):
// our DMWiFiListing plays its view controller. It scans only while the menu is open; every close path stops it (DMWiFiMenuGone), and a watchdog
// stops it 30 s after the menu was opened. Logs never name a network: "<ssid>" or a short hash only.

static const void *kWiFiMenuLabelKey = &kWiFiMenuLabelKey, *kWiFiMenuPillKey = &kWiFiMenuPillKey;
#include "../common/StandardRenderer.h"
#include "../common/MemoryPressure.h"
static const CGFloat kWiFiHeaderH = 24.0;
static NSMutableArray<NSString *> *gWiFiMenuOrder = nil;   // (the nearby networks in the order the open menu shows them, DMWiFiMenuItems)
static NSArray<NSString *> *gWiFiLastOrder = nil;          // (the order the last menu built showed them)

// Where the Wi-Fi menu runs: iPadOS 15/16 (tested), and 17 (every class and call below is in iPadOS 17's own WiFiKit and SpringBoard with the same
// types, the stock Wi-Fi item is SystemStatusUI's STUIStatusBarWifiItem through DMSBClass -- it still takes -canEnableDisplayItem:fromData: from
// its superclass --, and the password sheet's keyboard focus lock is the iPadOS 16 call). 18+ (1.6.0, 18.5): where SpringBoard's typed keyboard
// focus lock is there for the password sheet (StatusBar.x DMFocusLock18OK; the 16 call is gone on 18 and the new one asserts on a string reason).
static BOOL DMFocusLock18OK(void);   // (StatusBar.x)
static BOOL DMWiFiOSOK(void) { return [NSProcessInfo processInfo].operatingSystemVersion.majorVersion <= 17 || DMFocusLock18OK(); }

// ---- untested iPadOS (17): what the Wi-Fi menu found, for the StatusBar diagnostic record (StatusBar.x DMSBDiagFlush, common/Diag.h) -- so a
// tester's Report a Problem says how far the menu got without a debug build. Numbers, booleans and Apple's own selector names only, never a
// network's name. 15/16: nothing is recorded (DMNewOS). ----
static struct { int scans, sheets, sheetField, sheetKey, sheetLock, errors, joins; long lastErrorCode; } gWiFiDiag;
static NSMutableArray<NSString *> *gWiFiDiagUnanswered;   // (what WiFiKit sent that we do not answer -- how its protocols changed on this iOS)
static void DMSBDiagFlush(void);   // (StatusBar.x)
static void DMWiFiDiagUnanswered(SEL sel) {
    if (!DMNewOS() || !sel) return;
    NSString *s = NSStringFromSelector(sel);
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!gWiFiDiagUnanswered) gWiFiDiagUnanswered = [NSMutableArray array];
        if ([gWiFiDiagUnanswered containsObject:s]) return;
        if (gWiFiDiagUnanswered.count >= 6) [gWiFiDiagUnanswered removeObjectAtIndex:0];
        [gWiFiDiagUnanswered addObject:s];
    });
}

// A short hash of a network's name, for the log (FNV-1a, 32 bits).
static NSString *DMWiFiTag(NSString *ssid) {
    if (!ssid.length) return @"<none>";
    uint32_t h = 2166136261u;
    const char *u = ssid.UTF8String;
    if (u) for (const char *p = u; *p; p++) { h ^= (uint8_t)*p; h *= 16777619u; }
    else for (NSUInteger i = 0; i < ssid.length; i++) {   // (no UTF-8 form -- a lone surrogate --: its UTF-16 units)
        unichar c = [ssid characterAtIndex:i];
        h ^= (uint8_t)(c & 0xff); h *= 16777619u; h ^= (uint8_t)(c >> 8); h *= 16777619u;
    }
    return [NSString stringWithFormat:@"<ssid %08x>", h];
}

// ---- SpringBoard's own Wi-Fi state (cached values, cheap on the main thread) ----
static id DMWiFiSB(void) {
    Class c = objc_getClass("SBWiFiManager");
    return [c respondsToSelector:@selector(sharedInstance)] ? ((id (*)(id, SEL))objc_msgSend)(c, @selector(sharedInstance)) : nil;
}
#if DEBUG
static int gWiFiFakeState = 0;   // (tests: wififakestate_<n> -- 1 shown as off, 2 as on but not joined, 3/4 joined with one/two bars; 0 the real state. Nothing is switched.)
#endif
static BOOL DMWiFiSBBool(NSString *sel) {
    id sb = DMWiFiSB(); SEL s = NSSelectorFromString(sel);
    return [sb respondsToSelector:s] && ((BOOL (*)(id, SEL))objc_msgSend)(sb, s);
}
static BOOL DMWiFiPowered(void) {
#if DEBUG
    if (gWiFiFakeState == 1) return NO;
#endif
    return DMWiFiSBBool(@"isPowered");
}
static BOOL DMWiFiAssociated(void) {
#if DEBUG
    if (gWiFiFakeState == 2) return NO;
#endif
    return DMWiFiPowered() && DMWiFiSBBool(@"isAssociated");
}
static NSInteger DMWiFiBars(void) {
#if DEBUG
    if (gWiFiFakeState >= 3) return gWiFiFakeState - 2;   // (wififakestate_3 / _4: one / two bars)
#endif
    id sb = DMWiFiSB(); SEL s = NSSelectorFromString(@"signalStrengthBars");
    NSInteger b = [sb respondsToSelector:s] ? ((int (*)(id, SEL))objc_msgSend)(sb, s) : 3;
    return MAX(1, MIN(3, b));   // (associated: at least one bar, like the stock icon)
}
static NSString *DMWiFiCurrentName(void) {
    id n = DMCall(DMWiFiSB(), @"currentNetworkName");
    return [n isKindOfClass:[NSString class]] ? n : nil;
}
static id DMWiFiClient(void) {
    Class c = objc_getClass("WFClient");
    return [c respondsToSelector:@selector(sharedInstance)] ? ((id (*)(id, SEL))objc_msgSend)(c, @selector(sharedInstance)) : nil;
}

// ---- a scan record (WFNetworkScanRecord, or a test record from wififake_): every property asked defensively ----
static BOOL DMWiFiRecBool(id r, NSString *sel) {
    SEL s = NSSelectorFromString(sel);
    return [r respondsToSelector:s] && ((BOOL (*)(id, SEL))objc_msgSend)(r, s);
}
static NSString *DMWiFiRecSSID(id r) { id s = DMCall(r, @"ssid"); return [s isKindOfClass:[NSString class]] ? s : nil; }
// A name that shows nothing (only spaces, control characters or NULs: some access points hide their name that way, and iPadOS 16 lists them)
// is treated like no name: no blank row in the menu.
static BOOL DMWiFiNameBlank(NSString *n) {
    static NSCharacterSet *invisible = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSMutableCharacterSet *set = [NSMutableCharacterSet whitespaceAndNewlineCharacterSet];
        [set formUnionWithCharacterSet:[NSCharacterSet controlCharacterSet]];
        [set addCharactersInString:@"\u200B\u200C\u200D\u2060\uFEFF"];   // (zero-width characters)
        invisible = set;
    });
    return [n stringByTrimmingCharactersInSet:invisible].length == 0;
}
static BOOL DMWiFiRecSecure(id r) { return DMWiFiRecBool(r, @"isSecure") || DMWiFiRecBool(r, @"isEnterprise"); }
static BOOL DMWiFiRecKnown(id r) { return DMWiFiRecBool(r, @"isKnown") || DMCall(r, @"matchingKnownNetworkProfile") != nil; }
static float DMWiFiRecScaled(id r) {
    return [r respondsToSelector:@selector(scaledRSSI)] ? ((float (*)(id, SEL))objc_msgSend)(r, @selector(scaledRSSI)) : 0.0f;
}
static NSInteger DMWiFiRecBars(id r) {
    // (WFNetworkScanRecord -signalBars, 1-3; otherwise from the scaled strength, 0...1, as Control Center's menu does)
    SEL s = NSSelectorFromString(@"signalBars");
    if ([r respondsToSelector:s]) return MAX(1, MIN(3, ((long long (*)(id, SEL))objc_msgSend)(r, s)));
    float f = DMWiFiRecScaled(r);
    return f >= 0.66f ? 3 : (f >= 0.33f ? 2 : 1);
}

#if DEBUG
// (tests: wififake_<n> -- n made-up networks, for the layout without the radio; tapping one only logs)
@interface DMWiFiFakeRecord : NSObject
@property (nonatomic, copy) NSString *ssid;
@property (nonatomic, assign) BOOL isSecure, isKnown, isEnterprise, isCaptive;
@property (nonatomic, assign) long long signalBars;
@property (nonatomic, assign) float scaledRSSI;
@end
@implementation DMWiFiFakeRecord
@end
static NSArray *gWiFiFake = nil;
@interface DMWiFiFakeErrorContext : NSObject   // (tests: wifictxerror -- what the error report reads)
@property (nonatomic, strong) NSError *error;
@property (nonatomic, strong) id network;
@end
@implementation DMWiFiFakeErrorContext
- (void)cancel { DMLog(@"[wifictx] the test error was dismissed (-cancel)"); }
@end
#endif

static id DMWiFiCredentialsRequested(id ctx);   // (the password sheet, below)
static void DMWiFiErrorReported(id ctx);
// ---- the listing: WFNetworkListController's "view controller" (never shown). Only what Control Center's module answers is implemented. ----
static void DMWiFiListChanged(void);
@implementation DMWiFiListing
- (id)currentNetwork { return self.current; }
- (void)setCurrentNetwork:(id)n { dispatch_async(dispatch_get_main_queue(), ^{ self.current = n; DMWiFiListChanged(); }); }
- (float)currentNetworkScaledRSSI { return self.scaledRSSI; }
- (void)setCurrentNetworkScaledRSSI:(float)v { self.scaledRSSI = v; }
- (unsigned long long)currentNetworkSignalBars { return self.signalBars; }
- (void)setCurrentNetworkSignalBars:(unsigned long long)b { dispatch_async(dispatch_get_main_queue(), ^{ self.signalBars = b; DMWiFiListChanged(); }); }
- (long long)currentNetworkState { return self.networkState; }
- (void)setCurrentNetworkState:(long long)s { self.networkState = s; }
- (long long)deviceCapability { return self.capability; }
- (void)setDeviceCapability:(long long)c { self.capability = c; }
- (BOOL)showOtherNetwork { return self.showOther; }
- (void)setShowOtherNetwork:(BOOL)b { self.showOther = b; }
- (void)powerStateDidChange:(BOOL)on { dispatch_async(dispatch_get_main_queue(), ^{ self.hasPower = on; DMWiFiListChanged(); }); }
- (void)setScanning:(BOOL)on { dispatch_async(dispatch_get_main_queue(), ^{ self.isScanning = on; }); }
- (void)refresh { dispatch_async(dispatch_get_main_queue(), ^{ DMWiFiListChanged(); }); }
- (void)setNetworks:(id)networks {
    NSArray *list = [networks isKindOfClass:[NSSet class]] ? [(NSSet *)networks allObjects] : ([networks isKindOfClass:[NSArray class]] ? networks : @[]);
    dispatch_async(dispatch_get_main_queue(), ^{ self.records = list; self.everScanned = YES; DMWiFiListChanged(); });
}
// (the view provider: a password the controller asks for is typed in our own sheet, DMWiFiCredentialsRequested; an error goes into that sheet)
- (id)credentialsViewControllerWithContext:(id)ctx { return DMWiFiCredentialsRequested(ctx); }
- (id)certificateViewControllerWithContext:(id)ctx { DMLog(@"[wifi] the list asks for a certificate sheet: Settings opened instead"); DMOpenURL(@"prefs:root=WIFI", @"wifi settings (certificate)"); return [UIViewController new]; }
- (id)networkErrorViewControllerWithContext:(id)ctx { DMWiFiErrorReported(ctx); return [UIViewController new]; }
- (id)networkDetailsViewControllerWithContext:(id)ctx { DMLog([NSString stringWithFormat:@"[wifi] the list asks for a details page (%@)", NSStringFromClass([ctx class])]); return [UIViewController new]; }
- (void)presentNetworkViewController:(id)vc forContext:(id)ctx { DMLog([NSString stringWithFormat:@"[wifi] the list wants to show %@ (not shown)", NSStringFromClass([ctx class])]); }
- (void)dismissNetworkViewController:(id)vc forContext:(id)ctx {}
// Anything else the controller sends without asking first: logged, answered with zero (an unanswered selector would end SpringBoard).
- (NSMethodSignature *)methodSignatureForSelector:(SEL)sel {
    NSMethodSignature *sig = [super methodSignatureForSelector:sel];
    if (sig) return sig;
    for (NSString *pn in @[@"WFNetworkListing", @"WFNetworkViewProvider"]) {
        Protocol *p = objc_getProtocol(pn.UTF8String);
        if (!p) continue;
        for (int req = 0; req < 2; req++) {
            struct objc_method_description d = protocol_getMethodDescription(p, sel, req == 0, YES);
            if (d.types) return [NSMethodSignature signatureWithObjCTypes:d.types];
        }
    }
    return [NSMethodSignature signatureWithObjCTypes:"v@:"];
}
- (void)forwardInvocation:(NSInvocation *)inv {
    DMLog([NSString stringWithFormat:@"[wifi] the list sent %@, not answered", NSStringFromSelector(inv.selector)]);
    DMWiFiDiagUnanswered(inv.selector);   // (17+: for the diagnostic record)
    NSUInteger n = inv.methodSignature.methodReturnLength;
    if (n) { void *zero = calloc(1, n); [inv setReturnValue:zero]; free(zero); }
}
@end

// ---- the list controller: made at the first menu, kept; scanning only while the menu is open ----
static DMWiFiListing *gWiFiListing = nil;
static id gWiFiList = nil;   // WFNetworkListController
static BOOL gWiFiScanning = NO;
static CFTimeInterval gWiFiOpenedAt = 0;
static NSTimer *gWiFiWatchdog = nil;
static __weak UIView *gWiFiPanel = nil;   // the open Wi-Fi menu's panel (nil: none open)
static id DMWiFiListController(void) {
    if (gWiFiList) return gWiFiList;
    static BOOL tried = NO;
    if (tried) return nil;
    tried = YES;
    Class lc = objc_getClass("WFNetworkListController");
    id client = DMWiFiClient();
    SEL init3 = NSSelectorFromString(@"initWithViewController:viewProvider:client:");
    if (!lc || !client || ![lc instancesRespondToSelector:init3]) { DMLog(@"[wifi] WFNetworkListController not usable: the menu shows the state only"); return nil; }
    gWiFiListing = [DMWiFiListing new];
    gWiFiListing.hasPower = DMWiFiPowered();
    for (NSString *pn in @[@"WFNetworkListing", @"WFNetworkViewProvider"]) { Protocol *p = objc_getProtocol(pn.UTF8String); if (p) class_addProtocol([DMWiFiListing class], p); }
    @try { gWiFiList = ((id (*)(id, SEL, id, id, id))objc_msgSend)([lc alloc], init3, gWiFiListing, gWiFiListing, client); }
    @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[wifi] list controller failed: %@", e.name]); gWiFiList = nil; }
    DMLog([NSString stringWithFormat:@"[wifi] list controller %@", gWiFiList ? @"made" : @"NOT made"]);
    return gWiFiList;
}
static void DMWiFiStopScanning(NSString *why) {
    [gWiFiWatchdog invalidate]; gWiFiWatchdog = nil;
    if (!gWiFiScanning) return;
    gWiFiScanning = NO;
    if ([gWiFiList respondsToSelector:@selector(stopScanning)]) ((void (*)(id, SEL))objc_msgSend)(gWiFiList, @selector(stopScanning));
    DMLog([NSString stringWithFormat:@"[wifi] scanning stopped (%@)", why]);
}
static void DMWiFiStartScanning(void) {
    gWiFiOpenedAt = CACurrentMediaTime();
    id list = DMWiFiListController();
    if (!gWiFiScanning && [list respondsToSelector:@selector(startScanning)] && DMWiFiPowered()) {
        ((void (*)(id, SEL))objc_msgSend)(list, @selector(startScanning));
        gWiFiScanning = YES;
        if (DMNewOS()) gWiFiDiag.scans++;
        DMLog(@"[wifi] scanning started");
    }
    // the watchdog: a scan never outlives its menu (a close path missed) -- or our own Control Center's Wi-Fi page, which shows the same rows
    // (CCTiles.h) --, and never runs longer than 30 s after it was opened
    if (!gWiFiWatchdog) {
        gWiFiWatchdog = [NSTimer timerWithTimeInterval:2.0 repeats:YES block:^(NSTimer *t) {
            if (!gWiFiPanel.window && !DMCCTWiFiPageShown()) { DMWiFiStopScanning(@"watchdog: the menu is gone"); return; }
            if (CACurrentMediaTime() - gWiFiOpenedAt > 30.0) DMWiFiStopScanning(@"watchdog: 30 s");
        }];
        gWiFiWatchdog.tolerance = 0.5;
        [[NSRunLoop mainRunLoop] addTimer:gWiFiWatchdog forMode:NSRunLoopCommonModes];
        DMGateTimer(gWiFiWatchdog);   // (with the screen off it waits: the menu and the page close then anyway)
    }
}
// Every menu close comes here (DMCloseOverlay, DMRemoveOverlayNow -- another title, the screen going off, ...): the Wi-Fi menu's scan stops with it.
static void DMWiFiSheetDropped(NSString *why);   // (the password sheet, below)
static void DMWiFiMenuGone(NSString *why) {
    DMWiFiSheetDropped(why);
    gWiFiMenuOrder = nil;
    if (!gWiFiPanel && !gWiFiScanning) return;
    gWiFiPanel = nil;
    DMWiFiStopScanning([@"menu " stringByAppendingString:why]);
    if (DMNewOS()) dispatch_async(dispatch_get_main_queue(), ^{ DMSBDiagFlush(); });   // (untested iPadOS: the record says how far this menu got)
}

// ---- the glyphs ----
// The Wi-Fi fan, 0-3 bars lit (unlit bars faint), as a template image: the rows' signal glyph, and the menu bar icon if iOS's own signal view is missing.
static UIImage *DMWiFiFanImage(NSInteger bars, CGFloat height) {
    static NSMutableDictionary<NSString *, UIImage *> *cache = nil;
    if (!cache) {
        cache = [NSMutableDictionary dictionary];
#ifdef MSBD_HAS_MEMORY_PRESSURE
        MSBDOnMemoryPressure(^{ [cache removeAllObjects]; });
#endif
    }
    NSString *key = [NSString stringWithFormat:@"%ld/%.1f", (long)bars, height];
    if (cache[key]) return cache[key];
    if (cache.count >= 24) [cache removeAllObjects];
    CGFloat R = height - 1.0, w = ceil(R * 2.0 * 0.7071) + 2.0;
    CGSize size = CGSizeMake(w, height);
#ifdef MSBD_HAS_STANDARD_RENDERER
    UIGraphicsImageRenderer *ren = MSBDStandardImageRenderer(size);
#else
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
    fmt.preferredRange = UIGraphicsImageRendererFormatRangeStandard;
    fmt.opaque = NO;
    UIGraphicsImageRenderer *ren = [[UIGraphicsImageRenderer alloc] initWithSize:size format:fmt];
#endif
    UIImage *img = [ren imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        CGPoint c = CGPointMake(w / 2.0, height - 0.5);
        CGFloat a0 = M_PI * 1.25, a1 = M_PI * 1.75;
        CGFloat edges[3][2] = { { 0.0, 0.36 }, { 0.48, 0.68 }, { 0.80, 1.0 } };
        for (int i = 0; i < 3; i++) {
            UIBezierPath *p = [UIBezierPath bezierPath];
            CGFloat ri = edges[i][0] * R, ro = edges[i][1] * R;
            if (ri <= 0.0) { [p moveToPoint:c]; [p addArcWithCenter:c radius:ro startAngle:a0 endAngle:a1 clockwise:YES]; [p closePath]; }
            else { [p addArcWithCenter:c radius:ro startAngle:a0 endAngle:a1 clockwise:YES]; [p addArcWithCenter:c radius:ri startAngle:a1 endAngle:a0 clockwise:NO]; [p closePath]; }
            [[UIColor colorWithWhite:0.0 alpha:(i < bars ? 1.0 : 0.25)] setFill];
            [p fill];
        }
    }];
    img = [img imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    cache[key] = img;
    return img;
}

// ---- the menu bar icon: the Wi-Fi fan, drawn (DMWiFiFanImage) at the stock icon's size (14 x 10 pt on the iPad's bar), tinted like the other
// icons: the lit bars when joined, every bar faint when Wi-Fi is off or not joined (the Mac's empty fan). (iOS's own _UIStatusBarWifiSignalView
// was tried first: outside a status bar item it never redrew after its bars or colours changed -- seen on the M1.) ----
static const CGFloat kWiFiIconH = 10.0;   // (the fan's height in the bar; its ink is 1 pt less: DMWiFiFanImage keeps half a point above and below)
// (Menu Bar Size, 1.7.3: x our items' scale on that bar, StatusBar.x DMBarItemScale -- 10 pt at Small, 11.5 Medium, 12.5 Large -- in half points)
static CGFloat DMWiFiIconHeight(CGFloat k) { return round(2.0 * kWiFiIconH * k) / 2.0; }
static UIView *DMWiFiMakeIcon(void) {
    UIImageView *iv = [UIImageView new];
    iv.contentMode = UIViewContentModeScaleAspectFit;
    iv.userInteractionEnabled = NO;
    return iv;
}
static CGSize DMWiFiApplyIconState(UIView *icon, CGFloat k) {   // (its colour: with every other item of the bar, StatusBar.x DMApplyBarItemColor)
    UIImageView *iv = (UIImageView *)icon;
    UIImage *img = DMWiFiFanImage(DMWiFiAssociated() ? DMWiFiBars() : 0, DMWiFiIconHeight(k));
    if (iv.image != img) iv.image = img;
    return img.size;
}
// Places our Wi-Fi icon just left of `left` (where the status icons start) in a status bar copy, and returns the new left edge. Hidden while
// the Wi-Fi Menu switch is off: the bar is then exactly as before. (`left` in leading coordinates, DMBarRTL: right of the icons right-to-left; k: our
// items' scale on that bar, DMBarItemScale.)
static CGFloat DMWiFiLayoutIcon(UIView *fg, CGFloat left, CGFloat midY, CGFloat k) {
    UIView *icon = objc_getAssociatedObject(fg, kWiFiIconKey);
    UIButton *btn = objc_getAssociatedObject(fg, kWiFiButtonKey);
    if (!gWiFiMenuOn || left == CGFLOAT_MAX) { icon.hidden = btn.hidden = YES; return left; }
    if (!icon) {
        icon = DMWiFiMakeIcon();
        [fg addSubview:icon];
        objc_setAssociatedObject(fg, kWiFiIconKey, icon, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMAXButton *wb = [DMAXButton buttonWithType:UIButtonTypeCustom];
        wb.pointerInteractionEnabled = DMButtonPointerEffects();   // (iPadOS's highlight and pull only with its own pointer, StatusBar.x)
        // (assistive features, 1.3.7 audit M-3: "Wi-Fi, <network>, signal strength 2 of 3 bars" -- or Off / Not connected --, read when asked)
        wb.accessibilityLabel = @"Wi-Fi";
        wb.axValue = ^NSString *{
            if (!DMWiFiPowered()) return @"Off";
            if (!DMWiFiAssociated()) return @"Not connected";
            return MSBDAXJoin(@[DMWiFiCurrentName() ?: @"", MSBDAXWiFiDetails(NO, DMWiFiBars(), 3) ?: @""]) ?: @"Connected";
        };
        wb.accessibilityHint = @"Opens the Wi-Fi menu.";
        btn = wb;
        __weak UIButton *weakBtn = btn;
        [btn addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { if (weakBtn) DMOpenWiFiMenu(weakBtn); }] forControlEvents:UIControlEventTouchUpInside];
        [fg addSubview:btn];
        objc_setAssociatedObject(fg, kWiFiButtonKey, btn, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    CGSize s = DMWiFiApplyIconState(icon, k);
    CGFloat w = ceil(s.width), h = ceil(s.height);
    left -= 8.0 * k + w;
    BOOL rtl = DMBarRTL(fg);
    icon.frame = DMBarSnapRect(fg, rtl, CGRectMake(left, midY - h / 2.0, w, h));
    btn.frame = DMBarRect(fg, rtl, CGRectMake(left - 6.0 * k, 0, w + 12.0 * k, DMBarCopyHeight(fg)));
    icon.hidden = btn.hidden = NO;
    [fg bringSubviewToFront:icon]; [fg bringSubviewToFront:btn];
    return left;
}
// (the Lock Screen layout only moves our icons along: the bars are brought up to date here)
static void DMWiFiRefreshIcon(UIView *fg) {
    UIView *icon = objc_getAssociatedObject(fg, kWiFiIconKey);
    if (!icon || icon.hidden) return;
    if (!gWiFiMenuOn) { icon.hidden = YES; ((UIView *)objc_getAssociatedObject(fg, kWiFiButtonKey)).hidden = YES; return; }
    DMWiFiApplyIconState(icon, DMBarItemScale(fg));
}

// ---- the menu's own rows ----
@interface DMRow (DMWiFiRow)
- (void)refresh;
- (void)fire:(id)sender forEvent:(UIEvent *)event;
@end
// A section heading ("Known Networks"): small, grey, not a tap target.
@implementation DMWiFiHeaderRow
- (instancetype)initWithTitle:(NSString *)title {
    self = [super initWithTitle:title enabled:NO handler:nil];
    if (self) self.label.font = [UIFont systemFontOfSize:MSBDMenuTextScaled(DMMenuSize(), 12.0) weight:UIFontWeightSemibold];
    return self;
}
- (CGFloat)dmRowHeight { return MSBDMenuRowScaled(DMMenuSize(), kWiFiHeaderH); }   // (Menu Bar Size, 1.7.3: with the menu's rows)
- (void)refresh { [super refresh]; self.label.textColor = [UIColor secondaryLabelColor]; }
- (UIAccessibilityTraits)accessibilityTraits { return UIAccessibilityTraitHeader; }   // (a heading, not a dimmed button: 1.3.7, audit M-3)
@end
// "Wi-Fi" with its switch, like the first row of a Mac's Wi-Fi menu.
@interface DMWiFiSwitchRow : UIView
@property (nonatomic, strong) UILabel *label;
@property (nonatomic, strong) UISwitch *toggle;
@end
@implementation DMWiFiSwitchRow
- (instancetype)initWithOn:(BOOL)on enabled:(BOOL)enabled onChange:(void (^)(BOOL))onChange {
    self = [super initWithFrame:CGRectZero];
    if (!self) return nil;
    _label = [UILabel new];
    _label.text = @"Wi-Fi";
    _label.font = [UIFont systemFontOfSize:DMMenuTextPt() weight:UIFontWeightSemibold];
    _label.textColor = [UIColor labelColor];
    _label.isAccessibilityElement = NO;   // (the switch carries the name: "Wi-Fi, switch button, on" -- 1.3.7, audit M-3)
    [self addSubview:_label];
    _toggle = [UISwitch new];
    _toggle.accessibilityLabel = @"Wi-Fi";
    _toggle.on = on;
    _toggle.enabled = enabled;   // (off when a profile or restriction locks Wi-Fi: WFClient -isPowerModificationDisabled)
    _toggle.onTintColor = [UIColor systemBlueColor];
    _toggle.transform = CGAffineTransformMakeScale(0.72, 0.72);
    void (^change)(BOOL) = [onChange copy];
    __weak UISwitch *weakToggle = _toggle;
    [_toggle addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { if (weakToggle && change) change(weakToggle.on); }] forControlEvents:UIControlEventValueChanged];
    [self addSubview:_toggle];
    return self;
}
- (CGFloat)dmRowHeight { return MSBDMenuRowScaled(DMMenuSize(), kWiFiSwitchRowH); }
- (void)layoutSubviews {
    [super layoutSubviews];
    CGSize s = self.toggle.bounds.size;   // (unscaled; the transform shrinks it around its centre)
    self.toggle.center = CGPointMake(self.bounds.size.width - 12.0 - s.width * 0.72 / 2.0, self.bounds.size.height / 2.0);
    self.label.frame = CGRectMake(16.0, 0.0, self.bounds.size.width - 32.0 - s.width * 0.72, self.bounds.size.height);
}
@end
// A network: its name (a tick when it is the current one), a lock when it is secured, and its signal bars at the right.
@implementation DMWiFiNetworkRow
- (instancetype)initWithName:(NSString *)name secure:(BOOL)secure bars:(NSInteger)bars handler:(dispatch_block_t)handler {
    self = [super initWithTitle:MSBDShotWiFiName(name) enabled:YES handler:handler];   // (the screenshot mode's neutral name: debug builds only, ShotMode.h)
    if (!self) return nil;
    self.label.lineBreakMode = NSLineBreakByTruncatingTail;
    _logTag = DMWiFiTag(name);
    _axSecure = secure; _axBars = bars;   // (read aloud with the name: "Secure network, signal strength 2 of 3 bars" -- 1.3.7, audit M-3)
    if (secure) {
        static UIImage *lock;   // (made once, for every row: a symbol is read from the system's glyphs each time one is made)
        if (!lock) lock = [UIImage systemImageNamed:@"lock.fill" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:9.0 weight:UIImageSymbolWeightSemibold]];
        _lockView = [[UIImageView alloc] initWithImage:lock];
        _lockView.contentMode = UIViewContentModeCenter;
        _lockView.userInteractionEnabled = NO;
        [self addSubview:_lockView];
    }
    _barsView = [[UIImageView alloc] initWithImage:DMWiFiFanImage(bars, 10.0)];
    _barsView.contentMode = UIViewContentModeCenter;
    _barsView.userInteractionEnabled = NO;
    [self addSubview:_barsView];
    [self refresh];
    return self;
}
- (NSString *)accessibilityValue { return MSBDAXWiFiDetails(self.axSecure, self.axBars, 3); }
// (DMRow logs the tapped row's title; a network's name never goes to the log)
- (void)fire:(id)sender forEvent:(UIEvent *)event {
    DMLog([NSString stringWithFormat:@"[wifi] network row tapped %@", self.logTag]);
    if (self.handler) self.handler();
}
- (void)refresh {
    [super refresh];
    BOOL lit = self.enabled && (self.hovering || self.highlighted);
    UIColor *c = lit ? [UIColor whiteColor] : [UIColor secondaryLabelColor];
    self.lockView.tintColor = c;
    self.barsView.tintColor = lit ? [UIColor whiteColor] : [UIColor labelColor];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat H = self.bounds.size.height, x = self.bounds.size.width - 14.0;
    CGSize bs = self.barsView.image.size;
    x -= bs.width; self.barsView.frame = CGRectMake(x, (H - bs.height) / 2.0, bs.width, bs.height);
    if (self.lockView) { x -= 6.0 + 9.0; self.lockView.frame = CGRectMake(x, 0.0, 9.0, H); }
    CGRect f = self.label.frame;
    f.size.width = MAX(20.0, x - 8.0 - f.origin.x);
    self.label.frame = f;
}
@end

// ---- actions ----
static void DMWiFiOpenSettings(NSString *ssid) {
    if (!ssid.length) { DMOpenURL(@"prefs:root=WIFI", @"wifi settings"); return; }
    NSMutableCharacterSet *allowed = [[NSCharacterSet URLQueryAllowedCharacterSet] mutableCopy];
    [allowed removeCharactersInString:@"&=+#?/"];
    NSString *enc = [ssid stringByAddingPercentEncodingWithAllowedCharacters:allowed];
    DMOpenURL(enc.length ? [@"prefs:root=WIFI&path=" stringByAppendingString:enc] : @"prefs:root=WIFI", [NSString stringWithFormat:@"wifi settings for %@", DMWiFiTag(ssid)]);
}
// Joining: exactly what a tap in Control Center's list does (the controller joins with the saved password, or opens nothing for an open network).
static void DMWiFiJoin(id record) {
#if DEBUG
    if ([record isKindOfClass:[DMWiFiFakeRecord class]]) { DMLog([NSString stringWithFormat:@"[wifi] test network %@ tapped: nothing joined", DMWiFiTag(DMWiFiRecSSID(record))]); return; }
#endif
    SEL tap = NSSelectorFromString(@"networkListViewController:didTapRecord:");
    id list = DMWiFiListController();
    if (![list respondsToSelector:tap]) { DMLog(@"[wifi] join: the list controller cannot join here, Settings opened"); DMWiFiOpenSettings(DMWiFiRecSSID(record)); return; }
    DMLog([NSString stringWithFormat:@"[wifi] joining %@ (known %d, secure %d)", DMWiFiTag(DMWiFiRecSSID(record)), DMWiFiRecKnown(record), DMWiFiRecSecure(record)]);
    if (DMNewOS()) gWiFiDiag.joins++;
    ((void (*)(id, SEL, id, id))objc_msgSend)(list, tap, gWiFiListing, record);
}
// The switch: the list's own power switch (the one Settings' Wi-Fi switch uses -- real on/off, not Control Center's "disconnect until tomorrow").
// Without the list controller, SpringBoard's own manager does it; that is a synchronous call to the Wi-Fi daemon, so it goes off the main thread.
static void DMWiFiSetPower(BOOL on) {
    DMLog([NSString stringWithFormat:@"[wifi] Wi-Fi switched %@ from the menu", on ? @"on" : @"off"]);
    id list = DMWiFiListController();
    SEL power = NSSelectorFromString(@"networkListViewController:userDidChangePower:");
    if ([list respondsToSelector:power]) { ((void (*)(id, SEL, id, BOOL))objc_msgSend)(list, power, gWiFiListing, on); return; }
    static dispatch_queue_t q; static dispatch_once_t once;
    dispatch_once(&once, ^{ q = dispatch_queue_create("com.besiktasliseba.macstatusbar.wifipower", DISPATCH_QUEUE_SERIAL); });
    dispatch_async(q, ^{
        id sb = DMWiFiSB(); SEL s = NSSelectorFromString(@"setWiFiEnabled:");
        if ([sb respondsToSelector:s]) ((void (*)(id, SEL, BOOL))objc_msgSend)(sb, s, on);
        else DMLog(@"[wifi] no way to switch Wi-Fi found");
    });
}


// ---- what a tap on a network does ----
// Known (or open): joined at once, as Control Center does -- an open network that signs in through a web page (a captive network: hotel, cafe)
// gets iOS's own sign-in sheet from the system's captive network support (captiveagent), whoever joined it. Unknown and secured: our password
// sheet. Enterprise (802.1X: a user name, certificates): Settings, which has the forms for that.
typedef NS_ENUM(NSInteger, DMWiFiRoute) { DMWiFiRouteNone, DMWiFiRouteJoin, DMWiFiRoutePassword, DMWiFiRouteSettings };
static BOOL DMWiFiRecEnterprise(id r) { return DMWiFiRecBool(r, @"isEnterprise"); }
static BOOL DMWiFiRecCaptive(id r) { return DMWiFiRecBool(r, @"isCaptive") || DMWiFiRecBool(DMCall(r, @"matchingKnownNetworkProfile"), @"isCaptive"); }
static DMWiFiRoute DMWiFiRouteFor(id r, BOOL current) {
    if (current) return DMWiFiRouteNone;
    if (DMWiFiRecKnown(r)) return DMWiFiRouteJoin;
    if (DMWiFiRecEnterprise(r)) return DMWiFiRouteSettings;
    return DMWiFiRecSecure(r) ? DMWiFiRoutePassword : DMWiFiRouteJoin;
}
static NSString *DMWiFiRouteName(DMWiFiRoute k) { return @[@"nothing (current)", @"join", @"password sheet", @"Settings (enterprise)"][k]; }

// ---- the password sheet: a Mac-style "join this network" dialog in the menu window ----
// Joining goes through the list controller exactly as SpringBoard's own Wi-Fi picker does (WiFiKit's WFPickerViewProvider, read on the M1):
// a tap on the network (-networkListViewController:didTapRecord:) makes the controller ask its view provider for a password with a
// WFCredentialsContext; the answer is an object with -password / -username / -TLSIdentity (the context's provider), then
// -gatherCredentials:nil; Cancel is -cancel. The controller then joins and saves the network like any other join. A wrong password comes back as
// an error context (its message -- "Incorrect password" -- is shown in the sheet; -cancel dismisses it, as the picker's alert does) or as a new
// password request; the sheet stays for another try.
// The password lives here only until the context has read it (-gatherCredentials: reads it at once): then it is cleared, and on every way
// the sheet ends; the field's own text goes with the sheet.
@interface DMWiFiCredentials : UIViewController
@property (nonatomic, copy) NSString *password, *username;
@property (nonatomic, assign) BOOL passwordRead;
@end
@implementation DMWiFiCredentials
- (NSString *)password { if (_password) _passwordRead = YES; return _password; }
- (struct __SecIdentity *)TLSIdentity { return NULL; }
- (void)resetFirstResponder {}
- (void)setActivityString:(id)s {}
- (NSMethodSignature *)methodSignatureForSelector:(SEL)sel { return [super methodSignatureForSelector:sel] ?: [NSMethodSignature signatureWithObjCTypes:"v@:"]; }
- (void)forwardInvocation:(NSInvocation *)inv {
    DMLog([NSString stringWithFormat:@"[wifi] the password request sent %@, not answered", NSStringFromSelector(inv.selector)]);
    DMWiFiDiagUnanswered(inv.selector);   // (17+: for the diagnostic record)
    NSUInteger n = inv.methodSignature.methodReturnLength;
    if (n) { void *zero = calloc(1, n); [inv setReturnValue:zero]; free(zero); }
}
@end

@interface DMWiFiPasswordField : UITextField
@property (nonatomic, copy) dispatch_block_t onEscape;
@end
@implementation DMWiFiPasswordField
- (NSArray<UIKeyCommand *> *)keyCommands {   // (Esc = Cancel with a hardware keyboard; Return is the field's own return key = Join)
    if (MSBDComposing(self)) return @[];   // (the password shown: an input method can be at work, Composing.h)
    UIKeyCommand *esc = [UIKeyCommand keyCommandWithInput:UIKeyInputEscape modifierFlags:0 action:@selector(dm_escape)];
    if (@available(iOS 15.0, *)) esc.wantsPriorityOverSystemBehavior = YES;
    return @[esc];
}
- (void)dm_escape { if (self.onEscape) self.onEscape(); }
@end

@interface DMWiFiPasswordSheet : NSObject <UITextFieldDelegate>
@property (nonatomic, strong) id record;                    // the network (a WFNetworkScanRecord, or a test record)
@property (nonatomic, copy) NSString *ssid;
@property (nonatomic, strong) id context;                   // the controller's WFCredentialsContext waiting for an answer (nil: none yet)
@property (nonatomic, strong) DMWiFiCredentials *credentials;
@property (nonatomic, copy) NSString *pending;              // typed and Join pressed, waiting for the controller to ask
@property (nonatomic, assign) BOOL joining;
@property (nonatomic, assign) int attempt;
@property (nonatomic, weak) UIView *overlay;
@property (nonatomic, strong) UIView *box;
@property (nonatomic, strong) DMWiFiPasswordField *field;
@property (nonatomic, strong) UILabel *errorLabel, *statusLabel;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, strong) UIButton *joinButton, *cancelButton, *showButton;
@property (nonatomic, weak) UIWindow *previousKey;          // (the key window before the sheet: it gets the keys back)
@property (nonatomic, strong) id focusLock;                 // (SpringBoard's hold on the keyboard focus while the sheet is up, DMWiFiSheetFocus)
@property (nonatomic, assign) BOOL fake;                    // (tests: wifipwsheet -- the first try is "wrong", the second joins; nothing is sent)
@end
static DMWiFiPasswordSheet *gWiFiSheet = nil;
// The keys come to a field in SpringBoard only while SpringBoard holds the keyboard focus; with an app in front the app holds it (iPad 2,
// Stage Manager, Settings in front: the focus target was Settings' scene). The focus is held while the sheet is up, the way Finder's windows
// and the desktop's rename hold it (common/FocusLock.h: -lockFocusToSpringBoardWindowScene:forReason: on iPadOS 16/17, -lockFocusToSpringBoardForReason:
// on 15, the typed -focusLockSpringBoardWindowScene:forReason: on 18); given back when it closes (measured: the focus went back to Settings). (A secure field's keyboard is left out of screen captures: a capture
// of the sheet shows no keyboard although it is up -- with "Show password" ticked it shows.)
static void DMWiFiSheetFocus(DMWiFiPasswordSheet *sh, UIWindow *win, BOOL take) {
    if (!take) {
        id l = sh.focusLock; sh.focusLock = nil;
        MSBDFocusUnlock(l);
        return;
    }
    if (sh.focusLock) return;
    NSString *how = nil;
    sh.focusLock = MSBDFocusLock(win.windowScene, @"MacStatusBar Wi-Fi password", &how);   // (common/FocusLock.h: 15, 16/17, 18)
    DMLog([NSString stringWithFormat:@"[wifi] password sheet: keyboard focus to SpringBoard: %@%@", sh.focusLock ? NSStringFromClass([sh.focusLock class]) : @"no lock", how ? [NSString stringWithFormat:@" (the %@ call)", how] : @""]);
}
static void DMWiFiSheetClose(NSString *why, BOOL cancelContext);
static BOOL DMWiFiMenuWindowKeyable(id self, SEL _cmd) { return gWiFiSheet != nil; }   // (the menu window takes the keys only while the sheet is up)
@implementation DMWiFiPasswordSheet
- (void)dm_refreshButtons {
    BOOL can = !self.joining && self.field.text.length > 0;
    self.joinButton.enabled = can;
    self.joinButton.alpha = can ? 1.0 : 0.45;
    self.field.enabled = !self.joining;
    self.showButton.enabled = !self.joining;
    self.statusLabel.hidden = !self.joining;
    if (self.joining) [self.spinner startAnimating]; else [self.spinner stopAnimating];
}
- (void)dm_showError:(NSString *)text {
    self.joining = NO;
    self.errorLabel.text = text;
    self.errorLabel.hidden = !text.length;
    [self dm_refreshButtons];
    if (self.overlay.window) { [self.field becomeFirstResponder]; [self.field selectAll:nil]; }
    // (a little shake, like a Mac's password field)
    CAKeyframeAnimation *shake = [CAKeyframeAnimation animationWithKeyPath:@"transform.translation.x"];
    shake.values = @[@0, @-8, @8, @-6, @6, @-3, @3, @0]; shake.duration = 0.35;
    if (text.length && !MSBReduceMotion()) [self.box.layer addAnimation:shake forKey:@"shake"];   // (Reduce Motion: no shake, the message says it -- 1.3.3, audit L-5)
}
- (void)dm_toggleShow {
    BOOL show = self.field.secureTextEntry;
    self.field.secureTextEntry = !show;
    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:13.0 weight:UIImageSymbolWeightRegular];
    [self.showButton setImage:[UIImage systemImageNamed:show ? @"checkmark.square.fill" : @"square" withConfiguration:cfg] forState:UIControlStateNormal];
}
- (void)dm_join {
    NSString *pw = self.field.text;
    if (self.joining || !pw.length) return;
    self.attempt++;
    self.joining = YES;
    self.errorLabel.hidden = YES;
    [self dm_refreshButtons];
    DMLog([NSString stringWithFormat:@"[wifi] password sheet: join %@ (try %d)", DMWiFiTag(self.ssid), self.attempt]);
    if (self.fake) {
        int a = self.attempt;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (gWiFiSheet != self) return;
            if (a == 1) { DMLog(@"[wifi] password sheet test: wrong password"); [self dm_showError:@"Incorrect password"]; }
            else DMWiFiSheetClose(@"test join done", NO);
        });
        return;
    }
    // a password request already waiting (a retry): answered now; otherwise the network is tapped and the request answered when it comes
    if (self.context) [self dm_answer:self.context password:pw];
    else { self.pending = pw; DMWiFiJoin(self.record); }
    int a = self.attempt;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(45 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (gWiFiSheet == self && self.joining && self.attempt == a) { DMLog(@"[wifi] password sheet: no answer in 45 s"); self.pending = nil; self.credentials.password = nil; [self dm_showError:@"Couldn't join this network."]; }
    });
}
- (void)dm_answer:(id)ctx password:(NSString *)pw {
    self.context = nil;
    self.pending = nil;
    self.credentials.passwordRead = NO;
    self.credentials.password = pw;
    if (DMCall(ctx, @"provider") != self.credentials && [ctx respondsToSelector:NSSelectorFromString(@"setProvider:")])   // (where the context reads the password)
        ((void (*)(id, SEL, id))objc_msgSend)(ctx, NSSelectorFromString(@"setProvider:"), self.credentials);
    SEL gather = NSSelectorFromString(@"gatherCredentials:");
    if (![ctx respondsToSelector:gather]) { DMLog(@"[wifi] password sheet: the request cannot take a password here"); [self dm_showError:@"Couldn't join this network."]; return; }
    // (its argument is an optional callback block; the picker passes nil -- `mov x2, #0` before the call, 15.6.1 -- and so do we: the result
    // comes back as a new request, an error context, or the iPad on the network)
    ((void (*)(id, SEL, id))objc_msgSend)(ctx, gather, nil);
    // (kept until the sheet ends -- joined, Cancel, error, timeout -- not cleared after the first read: WiFiKit may read it again while it joins
    //  and saves the network, and a join must never fail for it; the sheet's every end clears it, 1.3 logic re-check R1)
    DMLog([NSString stringWithFormat:@"[wifi] password sheet: password handed to the list controller (%@)", self.credentials.passwordRead ? @"read" : @"not read yet"]);
}
- (void)dm_cancel { DMWiFiSheetClose(@"Cancel", YES); }
- (BOOL)textFieldShouldReturn:(UITextField *)tf { [self dm_join]; return NO; }
- (BOOL)textField:(UITextField *)tf shouldChangeCharactersInRange:(NSRange)r replacementString:(NSString *)str {
    dispatch_async(dispatch_get_main_queue(), ^{ if (!self.errorLabel.hidden && !self.joining) self.errorLabel.hidden = YES; [self dm_refreshButtons]; });
    return YES;
}
@end
static UIView *DMWiFiSheetHost(void) {
    for (UIView *fg in gCopies.allObjects) {
#if MSBD_EXT15
        if (DM_EXT15 && MSBExt15IsTVView(fg)) continue;   // (the iPadOS 15 TV desktop's bar: SpringBoard's typing never reaches a window there -- the sheet is the iPad's, whichever bar the network was picked in)
#endif
        if (DMExternalScreenOf(fg)) continue;   // (16 and later, the same: on 18 what was typed there went into the app in front, and without a hardware keyboard nobody could type at all)
        UIButton *b = objc_getAssociatedObject(fg, kWiFiButtonKey);
        if (b && !b.hidden && fg.window && !fg.window.hidden) return DMHostFor(fg);
    }
    for (UIView *fg in gCopies.allObjects) {
#if MSBD_EXT15
        if (DM_EXT15 && MSBExt15IsTVView(fg)) continue;
#endif
        if (!DMExternalScreenOf(fg) && fg.window && !fg.window.hidden && objc_getAssociatedObject(fg, kLogoKey)) return DMHostFor(fg);
    }
    return nil;   // (no bar of the iPad's on the screen: Settings opens, DMWiFiShowPasswordSheet)
}
static void DMWiFiSheetClose(NSString *why, BOOL cancelContext) {
    DMWiFiPasswordSheet *sh = gWiFiSheet;
    if (!sh) return;
    if (!cancelContext && sh.context && !sh.joining) cancelContext = YES;   // (a request still waiting is never left open)
    gWiFiSheet = nil;
    sh.credentials.password = nil; sh.pending = nil; sh.field.text = nil;   // (the password goes with the sheet)
    id ctx = sh.context; sh.context = nil;
    if (cancelContext && ctx && [ctx respondsToSelector:@selector(cancel)]) ((void (*)(id, SEL))objc_msgSend)(ctx, @selector(cancel));
    [sh.field resignFirstResponder];
    DMWiFiSheetFocus(sh, nil, NO);
    UIWindow *back = sh.previousKey;
    if (back && !back.hidden && !back.isKeyWindow) [back makeKeyWindow];
    if (sh.overlay && sh.overlay == gOverlay) DMCloseOverlay();
    DMLog([NSString stringWithFormat:@"[wifi] password sheet closed (%@)", why]);
}
// Its overlay went another way (the screen off, another menu...): the sheet goes with it; a password request still waiting is cancelled.
static void DMWiFiSheetDropped(NSString *why) {
    DMWiFiPasswordSheet *sh = gWiFiSheet;
    if (!sh || (sh.overlay && sh.overlay != gOverlay)) return;
    gWiFiSheet = nil;
    sh.credentials.password = nil; sh.pending = nil; sh.field.text = nil;   // (the password goes with the sheet)
    id ctx = sh.context; sh.context = nil;
    if (ctx && !sh.joining && [ctx respondsToSelector:@selector(cancel)]) ((void (*)(id, SEL))objc_msgSend)(ctx, @selector(cancel));
    [sh.field resignFirstResponder];
    DMWiFiSheetFocus(sh, nil, NO);
    UIWindow *back = sh.previousKey;
    if (back && !back.hidden && !back.isKeyWindow) [back makeKeyWindow];
    DMLog([NSString stringWithFormat:@"[wifi] password sheet closed with its overlay (%@)", why]);
}
// iPadOS 16: the menu window is not turned with the screen, and DMMenuHost builds menus in a container turned back (gMenuRotator). Once the
// window is the key window, SpringBoard does turn it (measured, iPad 2 landscape: the window went from 768x1024 to 1024x768 after
// -makeKeyWindow), and the container then turned the sheet a second time, out of view (only the keyboard was seen). While the sheet is up the
// container is fitted again to how the window lies now, measured as DMMenuHost measures it, at once and whenever the window lays out.
static void DMWiFiRefitMenuRotator(void) {
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 16) return;   // (iPadOS 15: the window always turns itself, no container)
    UIView *r = gMenuRotator; UIWindow *w = gMenuWindow;
    if (!r || !w || r.superview != w || !r.subviews.count) return;
    CGSize screen = [UIScreen mainScreen].bounds.size, win = w.bounds.size;
    id<UICoordinateSpace> scr = [UIScreen mainScreen].coordinateSpace;
    CGPoint o = [w convertPoint:CGPointZero toCoordinateSpace:scr], x = [w convertPoint:CGPointMake(100, 0) toCoordinateSpace:scr];
    if (hypot(x.x - o.x, x.y - o.y) < 50.0) return;
    CGFloat angle = -round(atan2(x.y - o.y, x.x - o.x) / M_PI_2) * M_PI_2;
    CGFloat now = atan2(r.transform.b, r.transform.a);
    BOOL same = fabs(remainder(now - angle, 2.0 * M_PI)) < 0.01 && CGSizeEqualToSize(r.bounds.size, screen) && hypot(r.center.x - win.width / 2.0, r.center.y - win.height / 2.0) < 0.5;
    if (same) return;
    r.transform = CGAffineTransformIdentity;
    r.bounds = CGRectMake(0, 0, screen.width, screen.height);
    r.center = CGPointMake(win.width / 2.0, win.height / 2.0);
    r.transform = CGAffineTransformMakeRotation(angle);
    DMLog([NSString stringWithFormat:@"[wifi] password sheet: the menu window lies differently now (window %@, turn %.0f deg): its container fitted again, frame %@",
           NSStringFromCGSize(win), angle * 180.0 / M_PI, NSStringFromCGRect(r.frame)]);
}
static void DMWiFiMenuWindowLayout(UIWindow *self, SEL _cmd) {
    struct objc_super sup = { self, class_getSuperclass(objc_getClass("MSBMenuWindow")) };
    ((void (*)(struct objc_super *, SEL))objc_msgSendSuper)(&sup, _cmd);
    if (gWiFiSheet) DMWiFiRefitMenuRotator();
}
// The sheet over everything, like the confirm dialogs (the menu window), its field focused: the hardware keyboard types into it, or the
// on-screen keyboard comes up (the menu window is made the key window, as Finder's sheets do with theirs).
static void DMWiFiShowPasswordSheet(id record, BOOL fake) {
    UIView *host = DMWiFiSheetHost();
    if (!host) { DMLog(@"[wifi] password sheet: no menu bar on the screen, Settings opened"); DMWiFiOpenSettings(DMWiFiRecSSID(record)); return; }
    { id lm = DMSBManager("SBLockScreenManager"); if (DMLockUp(lm)) { DMLog(@"[wifi] password sheet: locked, not shown"); return; } }
    if (DMGARefuses(@"Wi-Fi password sheet")) return;   // (the request is cancelled, as when locked: 1.3.7, audit M-7)
    DMWiFiSheetClose(@"replaced", YES);
#if DEBUG
    if ([record isKindOfClass:[DMWiFiFakeRecord class]]) fake = YES;   // (a test network from wififake_: nothing is ever sent)
#endif
    DMWiFiPasswordSheet *sh = [DMWiFiPasswordSheet new];
    sh.record = record; sh.ssid = DMWiFiRecSSID(record) ?: @""; sh.fake = fake;
    sh.credentials = [DMWiFiCredentials new];
    UIControl *o = DMMakeOverlay(host, 0.30);   // (dimmed; a tap outside does nothing, like the confirm dialogs)
    sh.overlay = o;
    { __weak DMWiFiPasswordSheet *weakSh = sh; objc_setAssociatedObject(o, kOverlayEscapeKey, ^{ [weakSh dm_cancel]; }, OBJC_ASSOCIATION_COPY_NONATOMIC); }   // (the escape gesture = Cancel, as Esc)

    const CGFloat W = 320.0, pad = 20.0;
    UIVisualEffectView *box = DMMakeBlur(14.0);
    CGFloat y = 18.0;
    UIImageView *icon = [[UIImageView alloc] initWithImage:DMWiFiFanImage(3, 24.0)];
    icon.tintColor = [UIColor systemBlueColor];
    icon.frame = CGRectMake((W - icon.image.size.width) / 2.0, y, icon.image.size.width, icon.image.size.height);
    [box.contentView addSubview:icon]; y = CGRectGetMaxY(icon.frame) + 10.0;
    UILabel *t = [UILabel new];
    t.text = MSBDShotWiFiName(sh.ssid); t.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightSemibold]; t.textColor = [UIColor labelColor];
    t.textAlignment = NSTextAlignmentCenter; t.numberOfLines = 2; t.lineBreakMode = NSLineBreakByTruncatingMiddle;
    CGFloat th = ceil([t sizeThatFits:CGSizeMake(W - 2 * pad, 60)].height);
    t.frame = CGRectMake(pad, y, W - 2 * pad, th); [box.contentView addSubview:t]; y += th + 4.0;
    UILabel *m = [UILabel new];
    m.text = @"Enter the password for this Wi-Fi network."; m.font = [UIFont systemFontOfSize:12.0]; m.textColor = [UIColor secondaryLabelColor];
    m.textAlignment = NSTextAlignmentCenter; m.numberOfLines = 0;
    CGFloat mh = ceil([m sizeThatFits:CGSizeMake(W - 2 * pad, 60)].height);
    m.frame = CGRectMake(pad, y, W - 2 * pad, mh); [box.contentView addSubview:m]; y += mh + 14.0;

    DMWiFiPasswordField *f = [DMWiFiPasswordField new];
    f.placeholder = @"Password"; f.secureTextEntry = YES; f.borderStyle = UITextBorderStyleRoundedRect; f.font = [UIFont systemFontOfSize:13.0];
    f.autocorrectionType = UITextAutocorrectionTypeNo; f.autocapitalizationType = UITextAutocapitalizationTypeNone; f.spellCheckingType = UITextSpellCheckingTypeNo;
    f.textContentType = UITextContentTypePassword; f.returnKeyType = UIReturnKeyJoin; f.enablesReturnKeyAutomatically = YES; f.delegate = sh;
    __weak DMWiFiPasswordSheet *weakSheet = sh;
    f.onEscape = ^{ [weakSheet dm_cancel]; };
    f.frame = CGRectMake(pad, y, W - 2 * pad, 28.0); [box.contentView addSubview:f]; y += 28.0 + 8.0;
    sh.field = f;

    UIButton *show = [UIButton buttonWithType:UIButtonTypeSystem];
    [show setTitle:@" Show password" forState:UIControlStateNormal];
    show.titleLabel.font = [UIFont systemFontOfSize:12.0];
    [show setTitleColor:[UIColor labelColor] forState:UIControlStateNormal];
    show.tintColor = [UIColor systemBlueColor];
    [show setImage:[UIImage systemImageNamed:@"square" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:13.0 weight:UIImageSymbolWeightRegular]] forState:UIControlStateNormal];
    show.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    show.frame = CGRectMake(pad, y, 150.0, 22.0);
    [show addTarget:sh action:@selector(dm_toggleShow) forControlEvents:UIControlEventTouchUpInside];
    [box.contentView addSubview:show]; sh.showButton = show; y += 22.0 + 6.0;

    UILabel *err = [UILabel new];
    err.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightMedium]; err.textColor = [UIColor systemRedColor]; err.numberOfLines = 2;
    err.frame = CGRectMake(pad, y, W - 2 * pad, 30.0); err.hidden = YES; [box.contentView addSubview:err]; sh.errorLabel = err;
    UIActivityIndicatorView *spin = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    spin.hidesWhenStopped = YES; spin.frame = CGRectMake(pad, y + 5.0, 20.0, 20.0); [box.contentView addSubview:spin]; sh.spinner = spin;
    UILabel *st = [UILabel new];
    st.text = @"Joining…"; st.font = [UIFont systemFontOfSize:12.0]; st.textColor = [UIColor secondaryLabelColor];
    st.frame = CGRectMake(pad + 26.0, y, W - 2 * pad - 26.0, 30.0); st.hidden = YES; [box.contentView addSubview:st]; sh.statusLabel = st;
    y += 30.0 + 8.0;

    CGFloat bw = (W - 2 * pad - 10.0) / 2.0;
    UIButton *cancel = [UIButton buttonWithType:UIButtonTypeSystem], *join = [UIButton buttonWithType:UIButtonTypeSystem];
    [cancel setTitle:@"Cancel" forState:UIControlStateNormal]; [join setTitle:@"Join" forState:UIControlStateNormal];
    for (UIButton *b in @[cancel, join]) { b.titleLabel.font = [UIFont systemFontOfSize:13.0 weight:b == join ? UIFontWeightSemibold : UIFontWeightRegular]; b.layer.cornerRadius = 6.0; b.clipsToBounds = YES; [box.contentView addSubview:b]; }
    cancel.backgroundColor = [UIColor tertiarySystemFillColor]; [cancel setTitleColor:[UIColor labelColor] forState:UIControlStateNormal];
    join.backgroundColor = [UIColor systemBlueColor]; [join setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    cancel.frame = CGRectMake(pad, y, bw, 28.0); join.frame = CGRectMake(pad + bw + 10.0, y, bw, 28.0);
    [cancel addTarget:sh action:@selector(dm_cancel) forControlEvents:UIControlEventTouchUpInside];
    [join addTarget:sh action:@selector(dm_join) forControlEvents:UIControlEventTouchUpInside];
    sh.cancelButton = cancel; sh.joinButton = join;
    y += 28.0 + 18.0;

    // (near the top, so the on-screen keyboard never covers it)
    box.frame = CGRectMake(round((o.bounds.size.width - W) / 2.0), MIN(110.0, MAX(40.0, o.bounds.size.height * 0.12)), W, y);
    box.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    [o addSubview:box];
    sh.box = box;
    gWiFiSheet = sh;
    [sh dm_refreshButtons];
    box.alpha = 0.0;
    [UIView animateWithDuration:0.15 animations:^{ box.alpha = 1.0; }];
    UIWindow *win = o.window;
    // (the menu window's class -- SpringBoard's orientation window -- refuses to become the key window, and a field in a window that isn't key
    //  never gets the keys: it is allowed to, as Finder's layer window is, but only while the sheet is up)
    Class wc = object_getClass(win);
    if (win && [NSStringFromClass(wc) hasPrefix:@"MSB"]) {
        class_addMethod(wc, @selector(canBecomeKeyWindow), (IMP)DMWiFiMenuWindowKeyable, "B@:");
        class_addMethod(wc, NSSelectorFromString(@"_canBecomeKeyWindow"), (IMP)DMWiFiMenuWindowKeyable, "B@:");
        if ([NSStringFromClass(wc) isEqualToString:@"MSBMenuWindow"]) class_addMethod(wc, @selector(layoutSubviews), (IMP)DMWiFiMenuWindowLayout, "v@:");
    }
    for (UIWindow *w in DMAllWindows()) if (w.isKeyWindow && w != win) { sh.previousKey = w; break; }
    if (win && !win.isKeyWindow) [win makeKeyWindow];
    DMWiFiRefitMenuRotator();
    DMWiFiSheetFocus(sh, win, YES);
    BOOL focused = [f becomeFirstResponder];
    if (DMNewOS() && !fake) { gWiFiDiag.sheets++; gWiFiDiag.sheetField = focused; gWiFiDiag.sheetKey = win.isKeyWindow; gWiFiDiag.sheetLock = sh.focusLock != nil; }
    DMLog([NSString stringWithFormat:@"[wifi] password sheet shown for %@ (field focused %d, key window %d, focus lock %@, hardware keyboard %d)%@", DMWiFiTag(sh.ssid), focused, win.isKeyWindow,
           sh.focusLock ? NSStringFromClass([sh.focusLock class]) : @"none", DMHardwareKeyboardAttached(), fake ? @" -- test" : @""]);
}
// The controller asks for a password (after a tap on an unknown secured network, or a known one whose password no longer works).
static id DMWiFiCredentialsRequested(id ctx) {
    if (![NSThread isMainThread]) {   // (never seen: the controller asks on the main thread; handled there, its provider set when the password is handed over)
        dispatch_async(dispatch_get_main_queue(), ^{ DMWiFiCredentialsRequested(ctx); });
        return [UIViewController new];
    }
    id net = DMCall(ctx, @"network");
    NSString *ssid = DMWiFiRecSSID(net);
    if (DMWiFiRecBool(ctx, @"isEnterprise") || DMWiFiRecEnterprise(net)) {   // (a user name, certificates: Settings has the forms)
        DMLog([NSString stringWithFormat:@"[wifi] %@ is an enterprise network: Settings opened", DMWiFiTag(ssid)]);
        DMWiFiSheetClose(@"enterprise", NO);
        dispatch_async(dispatch_get_main_queue(), ^{ if ([ctx respondsToSelector:@selector(cancel)]) ((void (*)(id, SEL))objc_msgSend)(ctx, @selector(cancel)); DMWiFiOpenSettings(ssid); });
        return [UIViewController new];
    }
    DMWiFiPasswordSheet *sh = gWiFiSheet;
    if (!sh || ![sh.ssid isEqualToString:ssid ?: @""]) {   // (no sheet for it yet: shown now, waiting for the password)
        DMWiFiShowPasswordSheet(net, NO);
        sh = gWiFiSheet;
        if (!sh) { if ([ctx respondsToSelector:@selector(cancel)]) dispatch_async(dispatch_get_main_queue(), ^{ ((void (*)(id, SEL))objc_msgSend)(ctx, @selector(cancel)); }); return [UIViewController new]; }
        sh.context = ctx;
        DMLog([NSString stringWithFormat:@"[wifi] the list asks for the password of %@", DMWiFiTag(ssid)]);
        return sh.credentials;
    }
    if (sh.pending) {   // Join was pressed: answered right after the controller has finished presenting it (as the picker does, from the main queue)
        NSString *pw = sh.pending;
        DMLog([NSString stringWithFormat:@"[wifi] the list asks for the password of %@: answered with the typed one", DMWiFiTag(ssid)]);
        dispatch_async(dispatch_get_main_queue(), ^{ if (gWiFiSheet == sh) [sh dm_answer:ctx password:pw]; });
        return sh.credentials;
    }
    // asked again while joining: the password was not accepted
    sh.context = ctx;
    DMLog([NSString stringWithFormat:@"[wifi] the list asks again for the password of %@ (joining %d)", DMWiFiTag(ssid), sh.joining]);
    if (sh.joining) [sh dm_showError:@"Incorrect password"];
    return sh.credentials;
}
// The controller reports a failed join: shown in the sheet when it is about the sheet's network, then dismissed (-cancel) as the picker's alert does.
static void DMWiFiErrorReported(id ctx) {
    dispatch_async(dispatch_get_main_queue(), ^{
        NSError *e = DMCall(ctx, @"error");
        NSString *ssid = DMWiFiRecSSID(DMCall(ctx, @"network"));
        DMLog([NSString stringWithFormat:@"[wifi] join error for %@: domain %@ code %ld", DMWiFiTag(ssid), [e isKindOfClass:[NSError class]] ? e.domain : @"?", [e isKindOfClass:[NSError class]] ? (long)e.code : 0L]);
        if (DMNewOS()) { gWiFiDiag.errors++; gWiFiDiag.lastErrorCode = [e isKindOfClass:[NSError class]] ? (long)e.code : 0L; }
        DMWiFiPasswordSheet *sh = gWiFiSheet;
        if (sh && (!ssid.length || [sh.ssid isEqualToString:ssid])) {
            NSString *text = [e isKindOfClass:[NSError class]] && e.localizedDescription.length < 80 ? e.localizedDescription : nil;
            sh.pending = nil; sh.context = nil; sh.credentials.password = nil;
            [sh dm_showError:text.length ? text : @"Incorrect password"];
        }
        if ([ctx respondsToSelector:@selector(cancel)]) ((void (*)(id, SEL))objc_msgSend)(ctx, @selector(cancel));
    });
}
// (joined: the sheet goes once the iPad is on the network it was for)
static void DMWiFiSheetCheckJoined(void) {
    DMWiFiPasswordSheet *sh = gWiFiSheet;
    if (!sh || !sh.joining || sh.fake) return;
    if (DMWiFiAssociated() && [DMWiFiCurrentName() isEqualToString:sh.ssid]) DMWiFiSheetClose(@"joined", NO);
}

// ---- the menu ----
static NSArray *DMWiFiRecords(void) {
#if DEBUG
    if (gWiFiFake) return gWiFiFake;
#endif
    return gWiFiListing.records ?: @[];
}
static NSString *gWiFiMenuSignature = nil;   // (what the open menu shows: rebuilt only when this changes)
static NSArray *DMWiFiMenuItems(NSString **signatureOut) {
    NSMutableArray *items = [NSMutableArray array];
    NSMutableString *sig = [NSMutableString string];
    BOOL powered = DMWiFiPowered();
#if DEBUG
    if (gWiFiFake && gWiFiFakeState != 1) powered = YES;
#endif
    BOOL locked = DMWiFiRecBool(DMWiFiClient(), @"isPowerModificationDisabled");
    [items addObject:[[DMWiFiSwitchRow alloc] initWithOn:powered enabled:!locked onChange:^(BOOL on) { DMWiFiSetPower(on); }]];
    [sig appendFormat:@"p%d%d|", powered, locked];
    if (powered) {
        // the current network: the controller's record (it knows the lock), else SpringBoard's own name and bars
        NSString *curName = nil; BOOL curSecure = NO; NSInteger curBars = 0;
        if (DMWiFiAssociated()) {
            id rec = gWiFiListing.current ?: DMCall(DMWiFiClient(), @"currentNetwork");
            curName = DMWiFiRecSSID(rec) ?: DMWiFiCurrentName();
            curSecure = rec ? DMWiFiRecSecure(rec) : NO;
            curBars = DMWiFiBars();
        }
#if DEBUG
        if (gWiFiFake.count) { id f = gWiFiFake.firstObject; curName = DMWiFiRecSSID(f); curSecure = DMWiFiRecSecure(f); curBars = DMWiFiRecBars(f); }
#endif
        if (curName.length) {
            [items addObject:[NSNull null]];
            DMWiFiNetworkRow *row = [[DMWiFiNetworkRow alloc] initWithName:curName secure:curSecure bars:curBars handler:DMCloseThen(^{})];   // (the current one: like a Mac, nothing to do)
            row.checked = YES;
            [items addObject:row];
            [sig appendFormat:@"c%@%d%ld|", curName, curSecure, (long)curBars];
        }
        // the networks nearby (not the current one; one row per name, the strongest; hidden or nameless ones left out), strongest first
        NSMutableDictionary<NSString *, id> *best = [NSMutableDictionary dictionary];
        for (id r in DMWiFiRecords()) {
            NSString *n = DMWiFiRecSSID(r);
            if (DMWiFiNameBlank(n) || [n isEqualToString:curName] || DMWiFiRecBool(r, @"isHidden") || DMWiFiRecBool(r, @"isUnconfiguredAccessory")) continue;
            if (!best[n] || DMWiFiRecScaled(r) > DMWiFiRecScaled(best[n])) best[n] = r;
        }
        NSArray *sorted = [best.allValues sortedArrayUsingComparator:^NSComparisonResult(id a, id b) {
            float fa = DMWiFiRecScaled(a), fb = DMWiFiRecScaled(b);
            if (fa != fb) return fa > fb ? NSOrderedAscending : NSOrderedDescending;
            return [DMWiFiRecSSID(a) localizedCaseInsensitiveCompare:DMWiFiRecSSID(b)];
        }];
        // (while the menu is open its rows keep the order it first showed -- signal changes update a row in place, a network that appears is added
        //  at the end --: the scan's results arrive in parts, and a row that moved between seeing and tapping it joined another network)
        if (gWiFiMenuOrder) {
            NSMutableArray<NSString *> *order = gWiFiMenuOrder;
            for (id r in sorted) { NSString *n = DMWiFiRecSSID(r); if (![order containsObject:n]) [order addObject:n]; }
            sorted = [sorted sortedArrayUsingComparator:^NSComparisonResult(id a, id b) {
                NSUInteger ia = [order indexOfObject:DMWiFiRecSSID(a)], ib = [order indexOfObject:DMWiFiRecSSID(b)];
                return ia < ib ? NSOrderedAscending : ia > ib ? NSOrderedDescending : NSOrderedSame;
            }];
        }
        NSMutableArray *names = [NSMutableArray array]; for (id r in sorted) [names addObject:DMWiFiRecSSID(r)];
        gWiFiLastOrder = names;
        NSMutableArray *known = [NSMutableArray array], *other = [NSMutableArray array];
        for (id r in sorted) [(DMWiFiRecKnown(r) ? known : other) addObject:r];
        // (as many rows as fit on the screen under the menu bar: the rest are in Settings, "Other Networks…". Menu Bar Size, 1.7.3: under the
        //  bar's height at Medium and Large -- 40 = a 24 pt bar + 16 at Small, as before --, with the menu's taller rows. 1.8.7: the screen the menu
        //  is on and the size of its bar, a TV's own -- audit R4)
        CGFloat rowH = DMMenuRowH(), sepH = DMMenuSepH();
        CGFloat room = DMMenuScreenHeight() - (MSBDMenuBarFixedSite(DMMenuSize(), DMMenuBarHeightHere()) + 16.0) - 12.0 - 2.0 * kPanelPad - MSBDMenuRowScaled(DMMenuSize(), kWiFiSwitchRowH) - 2.0 * sepH - 2.0 * rowH - (curName.length ? rowH + sepH : 0.0);
        NSInteger fit = MAX(2, (NSInteger)floor((room - 2.0 * MSBDMenuRowScaled(DMMenuSize(), kWiFiHeaderH)) / rowH));
        if (known.count + other.count > (NSUInteger)fit) {
            NSUInteger k = MIN(known.count, (NSUInteger)MAX(1, fit / 2));
            if (other.count < (NSUInteger)(fit - k)) k = MIN(known.count, (NSUInteger)fit - other.count);
            [known removeObjectsInRange:NSMakeRange(k, known.count - k)];
            if (other.count > (NSUInteger)(fit - k)) [other removeObjectsInRange:NSMakeRange(fit - k, other.count - (fit - k))];
        }
        if (known.count || other.count) [items addObject:[NSNull null]];
        for (int section = 0; section < 2; section++) {
            NSArray *list = section == 0 ? known : other;
            if (!list.count) continue;
            [items addObject:[[DMWiFiHeaderRow alloc] initWithTitle:section == 0 ? @"Known Networks" : @"Nearby Networks"]];
            for (id r in list) {
                NSString *n = DMWiFiRecSSID(r);
                BOOL secure = DMWiFiRecSecure(r), isKnown = DMWiFiRecKnown(r);
                NSInteger bars = DMWiFiRecBars(r);
                // (DMWiFiRouteFor: joined, the password sheet, or Settings for an enterprise network)
                DMWiFiRoute route = DMWiFiRouteFor(r, NO);
                dispatch_block_t act = route == DMWiFiRoutePassword ? ^{ DMWiFiShowPasswordSheet(r, NO); }
                                     : route == DMWiFiRouteSettings ? ^{ DMLog([NSString stringWithFormat:@"[wifi] %@ is an enterprise network: Settings opened", DMWiFiTag(n)]); DMWiFiOpenSettings(n); }
                                     : ^{ DMWiFiJoin(r); };
                (void)isKnown;
                DMWiFiNetworkRow *row = [[DMWiFiNetworkRow alloc] initWithName:n secure:secure bars:bars handler:DMCloseThen(act)];
                if (route != DMWiFiRouteJoin && DMRowsHostLocked()) { row.enabled = NO; [row refresh]; }   // (our Control Center on the Lock Screen: the sheet and Settings need the iPad unlocked)
                [items addObject:row];
                [sig appendFormat:@"%d%@%d%ld|", section, n, secure, (long)bars];
            }
        }
        if (!known.count && !other.count && !gWiFiListing.everScanned && gWiFiList) {
            [items addObject:[NSNull null]];
            [items addObject:[[DMRow alloc] initWithTitle:@"Scanning…" enabled:NO handler:nil]];
            [sig appendString:@"s|"];
        }
    }
    [items addObject:[NSNull null]];
    if (powered) [items addObject:[[DMRow alloc] initWithTitle:@"Other Networks…" enabled:!DMRowsHostLocked() handler:DMCloseThen(^{ DMWiFiOpenSettings(nil); })]];
    [items addObject:[[DMRow alloc] initWithTitle:@"Wi-Fi Settings…" enabled:!DMRowsHostLocked() handler:DMCloseThen(^{ DMWiFiOpenSettings(nil); })]];
    if (signatureOut) *signatureOut = sig;
    return items;
}
static void DMWiFiLogMenu(NSString *what) {
    NSArray *recs = DMWiFiRecords();
    NSUInteger secure = 0, known = 0;
    for (id r in recs) { if (DMWiFiRecSecure(r)) secure++; if (DMWiFiRecKnown(r)) known++; }
    DMLog([NSString stringWithFormat:@"[wifi] menu %@: powered %d, associated %d, bars %ld, %lu nearby (%lu secure, %lu known), scanning %d", what, DMWiFiPowered(),
           DMWiFiAssociated(), (long)(DMWiFiAssociated() ? DMWiFiBars() : 0), (unsigned long)recs.count, (unsigned long)secure, (unsigned long)known, gWiFiScanning]);
}
// The open menu is rebuilt in place when what it shows changes (a scan's results arrive in parts: at most once per 0.3 s), at the same place.
static BOOL gWiFiRebuildPending = NO;
static void DMWiFiRebuildOpenMenu(void) {
    UIView *old = gWiFiPanel;
    if (!old.window || !old.superview) return;
    // (Wi-Fi switched on from the menu: the scan starts now, within the open menu's 30 s)
    if (!gWiFiScanning && DMWiFiPowered() && CACurrentMediaTime() - gWiFiOpenedAt < 30.0 && [gWiFiList respondsToSelector:@selector(startScanning)]) {
        ((void (*)(id, SEL))objc_msgSend)(gWiFiList, @selector(startScanning));
        gWiFiScanning = YES;
        if (DMNewOS()) gWiFiDiag.scans++;
        DMLog(@"[wifi] scanning started (Wi-Fi on)");
    }
    NSString *sig = nil;
    NSArray *items = DMWiFiMenuItems(&sig);
    if ([sig isEqualToString:gWiFiMenuSignature]) return;
    gWiFiMenuSignature = sig;
    UIView *panel = DMMakePanelLike(items, old);   // (fitted to the room the open one had: StatusBar.x DMMakeFitPanel)
    CGRect f = panel.frame; f.origin = old.frame.origin;
    if ([UIApplication sharedApplication].userInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft) f.origin.x = CGRectGetMaxX(old.frame) - f.size.width;   // (hung from its title's right edge: that edge stays)
    panel.frame = f;
    panel.accessibilityLabel = old.accessibilityLabel; panel.accessibilityContainerType = old.accessibilityContainerType;   // (assistive features: still the "Wi-Fi menu" group)
    [old.superview insertSubview:panel aboveSubview:old];
    [old removeFromSuperview];
    gWiFiPanel = panel;
    DMWiFiLogMenu(@"updated");
}
static void DMWiFiListChanged(void) {
    DMWiFiSheetCheckJoined();
    for (UIView *fg in gCopies.allObjects) if (objc_getAssociatedObject(fg, kWiFiIconKey)) [fg setNeedsLayout];
    DMCCTWiFiListChanged();   // (our own Control Center's Wi-Fi row and page: CCTiles.h)
    if (!gWiFiPanel || gWiFiRebuildPending) return;
    gWiFiRebuildPending = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ gWiFiRebuildPending = NO; DMWiFiRebuildOpenMenu(); });
}
static void DMOpenWiFiMenu(UIButton *btn) {
    if (DMTitleTapWithMenuOpen(btn)) return;
    DM_FEATURE_MARK("wifi-menu");
    DMWiFiListController();   // (made at the first menu: its cached results show at once)
    if (!gWiFiListing.records.count && [DMCall(gWiFiList, @"networks") isKindOfClass:[NSSet class]]) gWiFiListing.records = [DMCall(gWiFiList, @"networks") allObjects];
    gWiFiMenuOrder = nil; gWiFiLastOrder = nil;
    NSString *sig = nil;
    NSArray *items = DMWiFiMenuItems(&sig);
    DMPresentMenu(btn, kWiFiMenuLabelKey, kWiFiMenuPillKey, items);
    UIView *panel = gOverlay.subviews.lastObject;
    if (!gOverlay || !panel) return;   // (not opened: the Lock Screen)
    gWiFiPanel = panel;
    gWiFiMenuSignature = sig;
    gWiFiMenuOrder = [gWiFiLastOrder mutableCopy] ?: [NSMutableArray array];   // (strongest first as it opened; kept while it is open)
    DMWiFiStartScanning();
    DMWiFiLogMenu(@"opened");
}

// ---- the switch (DMLoadPrefs) and keeping the icon current ----
// What the menu needs from this iPad: SpringBoard's Wi-Fi manager and WiFiKit's network list controller with the calls Control Center's own Wi-Fi
// list makes (checked once, nothing created). The Wi-Fi Menu is on by default only where all of them are there (owner, 3 Oct: "on if it works
// on the installed device"); elsewhere iOS's own Wi-Fi item stays.
static BOOL DMWiFiSupported(void) {
    static BOOL supported = NO;   // (only a yes is kept: a no is asked again, in case WiFiKit was not loaded yet)
    if (supported) return YES;
    // (iPadOS 17+: WiFiKit is opened here if SpringBoard has not loaded it yet -- the order SpringBoard loads it in was only seen on 15/16;
    //  the same call Control Center's own Wi-Fi module makes when it loads; 15/16 unchanged)
    if (DMNewOS() && !objc_getClass("WFNetworkListController")) dlopen("/System/Library/PrivateFrameworks/WiFiKit.framework/WiFiKit", RTLD_LAZY);
    Class sb = objc_getClass("SBWiFiManager"), lc = objc_getClass("WFNetworkListController");
    BOOL ok = sb && [sb respondsToSelector:@selector(sharedInstance)] && lc && objc_getClass("WFClient");
    for (NSString *sel in @[@"initWithViewController:viewProvider:client:", @"startScanning", @"stopScanning", @"networkListViewController:didTapRecord:", @"networkListViewController:userDidChangePower:"])
        if (ok && ![lc instancesRespondToSelector:NSSelectorFromString(sel)]) { ok = NO; DMLog([NSString stringWithFormat:@"[wifi] not supported here: WFNetworkListController lacks %@", sel]); }
    if (!ok) DMLog([NSString stringWithFormat:@"[wifi] not supported here (Wi-Fi manager %d, list controller %d, client %d)", sb != Nil, lc != Nil, objc_getClass("WFClient") != Nil]);
    supported = ok;
    return ok;
}
static void DMWiFiApplyPref(BOOL want) {
    BOOL on = want && DMWiFiOSOK();   // (iPadOS 15/16, and 17; 18+: stock behaviour)
    if (on == gWiFiMenuOn) return;
    gWiFiMenuOn = on;
    DMLog([NSString stringWithFormat:@"[wifi] Wi-Fi Menu %@", on ? @"on" : @"off"]);
    static BOOL observing = NO;
    if (on && !observing) {
        observing = YES;
        // (SpringBoard's Wi-Fi manager posts these from its own thread: the views are touched on the main thread)
        for (NSString *n in @[@"SBWifiManagerLinkDidChangeNotification", @"SBWifiManagerPowerStateDidChangeNotification"])
            [[NSNotificationCenter defaultCenter] addObserverForName:n object:nil queue:nil usingBlock:^(NSNotification *note) {
                dispatch_async(dispatch_get_main_queue(), ^{ if (gWiFiMenuOn) DMWiFiListChanged(); });
            }];
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!gWiFiMenuOn) DMWiFiSheetClose(@"Wi-Fi Menu off", YES);   // (the password sheet too, its request cancelled)
        if (!gWiFiMenuOn && gWiFiPanel) DMCloseOverlay();
        for (UIView *fg in gCopies.allObjects) {
            if (objc_getAssociatedObject(fg, kLogoKey)) DMStockVPNRecheck(fg);   // (iOS's own Wi-Fi item asked again: out, or back)
            [fg setNeedsLayout];
        }
    });
}
// The StatusBar diagnostic record's Wi-Fi line (untested iPadOS: StatusBar.x DMSBDiagFlush). Compact, no spaces (the report's link):
// on/supported/stock item left out (the hook went on), list controller made, scans started, the last scan's networks (secure, known: counts only),
// joined now, password sheets shown (field focused, window key, keyboard focus lock -- the last one), joins asked, join errors (the last code),
// and the selectors WiFiKit sent unanswered.
static NSString *DMWiFiDiagLine(void) {
    NSArray *recs = gWiFiListing.records ?: @[];
    NSUInteger secure = 0, known = 0;
    for (id r in recs) { if (DMWiFiRecSecure(r)) secure++; if (DMWiFiRecKnown(r)) known++; }
    return [NSString stringWithFormat:@"wifi on%d,sup%d,item%d,list%d,scans%d,nets%lu/%lu/%lu,joined%d,sheets%d(f%dk%dl%d),joins%d,err%d(%ld),unans:%@",
            gWiFiMenuOn, DMWiFiSupported(), (gSBItemHooks & 16) != 0, gWiFiList != nil, gWiFiDiag.scans, (unsigned long)recs.count, (unsigned long)secure,
            (unsigned long)known, DMWiFiAssociated(), gWiFiDiag.sheets, gWiFiDiag.sheetField, gWiFiDiag.sheetKey, gWiFiDiag.sheetLock, gWiFiDiag.joins,
            gWiFiDiag.errors, gWiFiDiag.lastErrorCode, gWiFiDiagUnanswered.count ? [gWiFiDiagUnanswered componentsJoinedByString:@","] : @"-"];
}

#if DEBUG
// ---- debug triggers (wifiprobe, wifimenu, wifidump, wifiscan, wifiscanstop, wififake_<n>, wifipref_<on|off>, wifisettings[_current]) ----
static BOOL DMWiFiTrigger(NSString *cmd) {
    if ([cmd isEqualToString:@"wifiprobe"]) {   // which of the private calls this iPadOS has (names and booleans only)
        NSMutableString *o = [NSMutableString stringWithString:@"[wifiprobe]"];
        NSDictionary *sels = @{
            @"WFNetworkListController": @[@"initWithViewController:viewProvider:client:", @"startScanning", @"stopScanning", @"networks", @"networkListViewController:didTapRecord:", @"networkListViewController:userDidChangePower:", @"networkListViewControllerDidAppear:"],
            @"WFNetworkScanRecord": @[@"ssid", @"isSecure", @"isEnterprise", @"isKnown", @"matchingKnownNetworkProfile", @"signalBars", @"scaledRSSI", @"isHidden", @"isUnconfiguredAccessory"],
            @"WFClient": @[@"currentNetwork", @"isPowerModificationDisabled", @"powered", @"interface"],
            @"WFCredentialsContext": @[@"network", @"provider", @"setProvider:", @"gatherCredentials:", @"cancel", @"isEnterprise", @"finishWithError:forNetwork:profile:"],
            @"WFErrorContext": @[@"error", @"network", @"cancel"],
            @"WFNetworkProfile": @[@"isCaptive"],
            @"WFPasswordPromptOperation": @[@"password", @"username", @"TLSIdentity", @"credentialsProviderContext"],
            @"SBWiFiManager": @[@"isPowered", @"isAssociated", @"signalStrengthBars", @"currentNetworkName", @"setWiFiEnabled:", @"wiFiEnabled"],
            @"_UIStatusBarWifiSignalView": @[@"setNumberOfBars:", @"setNumberOfActiveBars:", @"setActiveColor:", @"setInactiveColor:", @"setSignalMode:", @"setIconSize:", @"iconSize"],
        };
        for (NSString *cn in sels) {
            Class c = objc_getClass(cn.UTF8String);
            [o appendFormat:@"\n  %@ %@:", cn, c ? @"present" : @"MISSING"];
            for (NSString *s in sels[cn]) {
                Method m = class_getInstanceMethod(c, NSSelectorFromString(s));
                [o appendFormat:@" %@=%@", s, m ? [NSString stringWithUTF8String:method_getTypeEncoding(m)] : @"NO"];
            }
        }
        for (NSString *pn in @[@"WFNetworkListing", @"WFNetworkViewProvider"]) {
            Protocol *p = objc_getProtocol(pn.UTF8String);
            [o appendFormat:@"\n  protocol %@ %@:", pn, p ? @"present" : @"MISSING"];
            for (int req = 1; req >= 0 && p; req--) {
                unsigned n = 0; struct objc_method_description *d = protocol_copyMethodDescriptionList(p, req, YES, &n);
                [o appendFormat:@" [%@]", req ? @"required" : @"optional"];
                for (unsigned i = 0; i < n; i++) [o appendFormat:@" %@=%s%@", NSStringFromSelector(d[i].name), d[i].types, [DMWiFiListing instancesRespondToSelector:d[i].name] ? @"" : @"(not answered)"];
                free(d);
            }
        }
        Class cc = objc_getClass("CCUIWiFiMenuModuleViewController");
        for (NSString *s in @[@"setCurrentNetworkScaledRSSI:", @"setCurrentNetworkSignalBars:", @"setCurrentNetworkState:", @"powerStateDidChange:", @"setScanning:", @"setNetworks:", @"setDeviceCapability:"]) {
            Method m = class_getInstanceMethod(cc, NSSelectorFromString(s));
            [o appendFormat:@"\n  Control Center's %@ = %s", s, m ? method_getTypeEncoding(m) : "none"];
        }
        // iOS's own Wi-Fi signal views in our bars (size class, bars, size)
        Class sv = objc_getClass("_UIStatusBarWifiSignalView");
        for (UIView *fg in gCopies.allObjects) {
            NSMutableArray *pending = [NSMutableArray arrayWithObject:fg];
            while (pending.count) {
                UIView *v = pending.lastObject; [pending removeLastObject]; [pending addObjectsFromArray:v.subviews];
                if (!sv || ![v isKindOfClass:sv]) continue;
                [o appendFormat:@"\n  signal view in %p: size %@ intrinsic %@ hidden %d window %d", fg,
                    NSStringFromCGSize(v.bounds.size), NSStringFromCGSize(v.intrinsicContentSize), v.hidden, v.window != nil];
                if ([v respondsToSelector:@selector(iconSize)]) [o appendFormat:@" iconSize=%lld", ((long long (*)(id, SEL))objc_msgSend)(v, @selector(iconSize))];
                if ([v respondsToSelector:NSSelectorFromString(@"numberOfActiveBars")]) [o appendFormat:@" active=%lld", ((long long (*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"numberOfActiveBars"))];
                if ([v respondsToSelector:NSSelectorFromString(@"signalMode")]) [o appendFormat:@" mode=%lld", ((long long (*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"signalMode"))];
            }
        }
        [o appendFormat:@"\n  Wi-Fi Menu %d, client %d, list %d", gWiFiMenuOn, DMWiFiClient() != nil, gWiFiList != nil];
        DMLog(o);
        return YES;
    }
    if ([cmd isEqualToString:@"wifimenu"]) {   // open the Wi-Fi menu from the visible status bar
        for (UIView *fg in gCopies.allObjects) {
            UIButton *b = objc_getAssociatedObject(fg, kWiFiButtonKey);
            if (b && !b.hidden && fg.window && !fg.window.hidden) { DMOpenWiFiMenu(b); return YES; }
        }
        DMLog(@"[wifi] wifimenu: no Wi-Fi icon on the screen (switch off?)");
        return YES;
    }
    if ([cmd isEqualToString:@"wifidump"]) {   // the state, network names hashed
        id cur = gWiFiListing.current ?: DMCall(DMWiFiClient(), @"currentNetwork");
        NSMutableString *o = [NSMutableString stringWithFormat:@"[wifidump] menu on %d, powered %d, associated %d, bars %ld, current %@ (secure %d known %d), list %d, listing current %d, power %d, scanning %d (list says %d), panel open %d, icons:",
            gWiFiMenuOn, DMWiFiPowered(), DMWiFiAssociated(), (long)DMWiFiBars(), DMWiFiTag(DMWiFiCurrentName()), DMWiFiRecSecure(cur), DMWiFiRecKnown(cur), gWiFiList != nil,
            gWiFiListing.current != nil, gWiFiListing.hasPower, gWiFiScanning, gWiFiListing.isScanning, gWiFiPanel.window != nil];
        for (UIView *fg in gCopies.allObjects) {
            UIView *icon = objc_getAssociatedObject(fg, kWiFiIconKey);
            if (icon) [o appendFormat:@" %p %@ %@ hidden %d;", fg, NSStringFromClass([icon class]), NSStringFromCGRect(icon.frame), icon.hidden];
        }
        for (id r in DMWiFiRecords()) [o appendFormat:@"\n  %@ secure %d known %d bars %ld scaled %.2f hidden %d blank %d length %lu", DMWiFiTag(DMWiFiRecSSID(r)), DMWiFiRecSecure(r), DMWiFiRecKnown(r), (long)DMWiFiRecBars(r), DMWiFiRecScaled(r), DMWiFiRecBool(r, @"isHidden"), DMWiFiNameBlank(DMWiFiRecSSID(r)), (unsigned long)DMWiFiRecSSID(r).length];
        DMLog(o);
        return YES;
    }
    if ([cmd isEqualToString:@"wifiscan"]) {   // a 10 s scan without the menu, then the counts
        DMWiFiListController();
        BOOL was = gWiFiScanning;
        if (!was && [gWiFiList respondsToSelector:@selector(startScanning)]) { ((void (*)(id, SEL))objc_msgSend)(gWiFiList, @selector(startScanning)); gWiFiScanning = YES; gWiFiOpenedAt = CACurrentMediaTime(); }
        DMLog([NSString stringWithFormat:@"[wifi] test scan started (list %d)", gWiFiList != nil]);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(10 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            DMWiFiLogMenu(@"test scan, after 10 s");
            if (!gWiFiPanel) DMWiFiStopScanning(@"test scan over");
        });
        return YES;
    }
    if ([cmd isEqualToString:@"wifiscanstop"]) {   // is a scan still running?
        DMLog([NSString stringWithFormat:@"[wifi] scanning now: ours %d, the list says %d, watchdog %d, menu open %d", gWiFiScanning, gWiFiListing.isScanning, gWiFiWatchdog != nil, gWiFiPanel.window != nil]);
        return YES;
    }
    if ([cmd hasPrefix:@"wififake_"]) {   // wififake_<n>: n made-up networks (long names, every bar count, locks); wififake_0 back to the real ones
        int n = [[cmd substringFromIndex:9] intValue];
        if (n <= 0) gWiFiFake = nil;
        else {
            NSMutableArray *fake = [NSMutableArray array];
            for (int i = 0; i < n; i++) {
                DMWiFiFakeRecord *r = [DMWiFiFakeRecord new];
                r.ssid = i % 7 == 3 ? [NSString stringWithFormat:@"Test Network With A Very Long Name Number %d", i] : [NSString stringWithFormat:@"Test Network %d", i];
                r.isSecure = i % 3 != 2; r.isKnown = i % 4 == 0; r.signalBars = 1 + i % 3; r.scaledRSSI = 1.0f - i * 0.02f;
                r.isEnterprise = i % 5 == 1 && r.isSecure && !r.isKnown;   // (every fifth: an 802.1X network)
                r.isCaptive = i % 3 == 2;                                    // (the open ones sign in through a web page)
                if (r.isEnterprise) r.ssid = [r.ssid stringByAppendingString:@" Enterprise"];
                if (r.isCaptive) r.ssid = [r.ssid stringByAppendingString:@" Open"];
                [fake addObject:r];
            }
            gWiFiFake = fake;
        }
        DMLog([NSString stringWithFormat:@"[wifi] test networks: %d", n]);
        DMWiFiListChanged();
        return YES;
    }
    if ([cmd isEqualToString:@"wifiroute"]) {   // what a tap on each listed network would do (no tap is made)
        NSMutableString *o = [NSMutableString stringWithString:@"[wifiroute]"];
        for (id r in DMWiFiRecords()) [o appendFormat:@"\n  %@ secure %d known %d enterprise %d captive %d -> %@", DMWiFiTag(DMWiFiRecSSID(r)), DMWiFiRecSecure(r), DMWiFiRecKnown(r), DMWiFiRecEnterprise(r), DMWiFiRecCaptive(r), DMWiFiRouteName(DMWiFiRouteFor(r, NO))];
        DMLog(o);
        return YES;
    }
    if ([cmd isEqualToString:@"wifipwsheet"]) {   // the password sheet for a test network: the first Join is "wrong", the second "joins" (nothing is sent)
        DMWiFiFakeRecord *r = [DMWiFiFakeRecord new]; r.ssid = @"Test Network"; r.isSecure = YES; r.signalBars = 3; r.scaledRSSI = 0.9f;
        DMWiFiShowPasswordSheet(r, YES);
        return YES;
    }
    if ([cmd hasPrefix:@"wifipwerror"]) {   // the open sheet shows a join error (wifipwerror: the wrong-password text)
        [gWiFiSheet dm_showError:@"Incorrect password"];
        return YES;
    }
    if ([cmd isEqualToString:@"wifictxtest"]) {   // a real WFCredentialsContext, as the controller makes it, for an unknown secured network of the last scan.
        // Its completion handler is our own and only logs what the controller would read through the context (the typed password's length):
        // nothing is joined, the radio is not used. (WFNetworkScanRecord cannot be made by hand: -init throws -- 2 Oct, M1.)
        @try {
            id rec = nil;
            for (id r in gWiFiListing.records) if (DMWiFiRouteFor(r, NO) == DMWiFiRoutePassword) { rec = r; break; }
            Class cc = objc_getClass("WFCredentialsContext");
            SEL init = NSSelectorFromString(@"initWithNetwork:profile:");
            if (!rec || ![cc instancesRespondToSelector:init]) { DMLog(@"[wifictx] no unknown secured network in the last scan (open the menu first)"); return YES; }
            id profile = [objc_getClass("WFNetworkProfile") instancesRespondToSelector:@selector(initWithNetwork:)] ? ((id (*)(id, SEL, id))objc_msgSend)([objc_getClass("WFNetworkProfile") alloc], @selector(initWithNetwork:), rec) : nil;   // (as the controller makes one for a network it doesn't know)
            id ctx = ((id (*)(id, SEL, id, id))objc_msgSend)([cc alloc], init, rec, profile);
            __weak id weakCtx = ctx;
            void (^done)(void *, void *, void *) = ^(void *a, void *b, void *c) {
                id p = DMCall(weakCtx, @"provider");
                DMLog([NSString stringWithFormat:@"[wifictx] completion handler called (args %d %d): provider is our credentials %d, password set %d", a != NULL, b != NULL,
                       [p isKindOfClass:[DMWiFiCredentials class]], [DMCall(p, @"password") length] > 0]);
            };
            void (^cancelled)(void) = ^{ DMLog(@"[wifictx] cancellation handler called"); };
            ((void (*)(id, SEL, id))objc_msgSend)(ctx, NSSelectorFromString(@"setCompletionHandler:"), done);
            ((void (*)(id, SEL, id))objc_msgSend)(ctx, NSSelectorFromString(@"setCancellationHandler:"), cancelled);
            id vc = [gWiFiListing credentialsViewControllerWithContext:ctx];                          // (as the controller asks)
            ((void (*)(id, SEL, id))objc_msgSend)(ctx, NSSelectorFromString(@"setProvider:"), vc);     // (and then sets, see -_promptCredentialsForNetwork:profile:)
            if (gWiFiSheet) gWiFiSheet.fake = NO;
            objc_setAssociatedObject([DMWiFiListing class], &kWiFiMenuLabelKey, ctx, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (kept alive for the test)
            DMLog([NSString stringWithFormat:@"[wifictx] context made for %@, answered with %@", DMWiFiTag(DMWiFiRecSSID(rec)), NSStringFromClass([vc class])]);
        } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[wifictx] exception %@", e.name]); }
        return YES;
    }
    if ([cmd isEqualToString:@"wifictxerror"]) {   // the controller's error report for the sheet's network, with a stand-in context (error, network, cancel)
        @try {
            DMWiFiFakeErrorContext *ctx = [DMWiFiFakeErrorContext new];
            ctx.error = [NSError errorWithDomain:@"WFTestDomain" code:1 userInfo:@{NSLocalizedDescriptionKey: @"Incorrect password"}];
            ctx.network = gWiFiSheet.record;
            [gWiFiListing ?: [DMWiFiListing new] networkErrorViewControllerWithContext:ctx];
        } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[wifictx] exception %@", e.name]); }
        return YES;
    }
    if ([cmd isEqualToString:@"wifipwtap_show"]) { [gWiFiSheet dm_toggleShow]; return YES; }   // (the Show password box, as a tap does)
    if ([cmd isEqualToString:@"wifikbwins"]) {   // every window's level and render state (context id, layer hidden / opacity, scene): where the keyboard went (read-only)
        NSMutableString *o = [NSMutableString stringWithString:@"[wifikbwins]"];
        for (UIWindow *w in DMAllWindows()) {
            unsigned ctx = [w respondsToSelector:NSSelectorFromString(@"_contextId")] ? ((unsigned (*)(id, SEL))objc_msgSend)(w, NSSelectorFromString(@"_contextId")) : 0;
            [o appendFormat:@"\n  %@ level %.1f hidden %d alpha %.2f layer hidden %d opacity %.2f context %u scene %p screen %p key %d", NSStringFromClass([w class]), w.windowLevel, w.hidden, w.alpha,
                w.layer.hidden, w.layer.opacity, ctx, w.windowScene, w.screen, w.isKeyWindow];
        }
        DMLog(o);
        return YES;
    }
    if ([cmd isEqualToString:@"wifisheetstate"]) {   // the sheet as it is now (never its text)
        DMWiFiPasswordSheet *sh = gWiFiSheet;
        UIResponder *first = nil; @try { first = [sh.field.window valueForKey:@"firstResponder"]; } @catch (id e) {}
        DMLog(sh ? [NSString stringWithFormat:@"[wifisheet] %@: %lu characters typed, hidden %d, joining %d, error shown %d, join enabled %d, field focused %d, window key %d, waiting request %d, test %d",
                    DMWiFiTag(sh.ssid), (unsigned long)sh.field.text.length, sh.field.secureTextEntry, sh.joining, !sh.errorLabel.hidden, sh.joinButton.enabled, sh.field.isFirstResponder, sh.field.window.isKeyWindow, sh.context != nil, sh.fake]
                 : @"[wifisheet] no sheet");
        (void)first;
        return YES;
    }
    if ([cmd hasPrefix:@"wififakestate_"]) {   // wififakestate_<0|1|2>: draw the icon and menu as real / Wi-Fi off / on but not joined (the radio is not touched)
        gWiFiFakeState = [[cmd substringFromIndex:14] intValue];
        DMLog([NSString stringWithFormat:@"[wifi] test state %d", gWiFiFakeState]);
        DMWiFiListChanged();
        return YES;
    }
    if ([cmd hasPrefix:@"wifipref_"]) {   // wifipref_on / wifipref_off: the Settings switch, as Settings writes it
        BOOL on = [cmd hasSuffix:@"on"];
        CFPreferencesSetValue(CFSTR("wifiMenu"), on ? kCFBooleanTrue : kCFBooleanFalse, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        notify_post("com.besiktasliseba.macstatusbar/prefsChanged");
        return YES;
    }
    if ([cmd hasPrefix:@"wifiurl_"]) {   // wifiurl_<path|current>[_handle]: how WiFiKit's own URL handling reads prefs:root=WIFI&path=<path> (keys only; _handle also runs it on our list)
        NSArray *q = [[cmd substringFromIndex:8] componentsSeparatedByString:@"_"];
        NSString *path = [q[0] isEqualToString:@"current"] ? (DMWiFiCurrentName() ?: @"") : q[0];
        NSString *enc = [path stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLQueryAllowedCharacterSet]] ?: @"";
        NSURL *url = [NSURL URLWithString:[@"prefs:root=WIFI&path=" stringByAppendingString:enc]];
        id list = DMWiFiListController();
        SEL kv = NSSelectorFromString(@"keyValueDictionaryForURL:"), hu = NSSelectorFromString(@"handleURL:");
        id dict = [list respondsToSelector:kv] ? ((id (*)(id, SEL, id))objc_msgSend)(list, kv, url) : nil;
        NSMutableString *o = [NSMutableString stringWithFormat:@"[wifiurl] path %@: dictionary %@ with", [q[0] isEqualToString:@"current"] ? DMWiFiTag(path) : path, NSStringFromClass([dict class])];
        if ([dict isKindOfClass:[NSDictionary class]]) for (id k in dict) [o appendFormat:@" %@=%@", k, [dict[k] isEqual:path] ? @"<the path>" : ([dict[k] isKindOfClass:[NSString class]] ? DMWiFiTag(dict[k]) : NSStringFromClass([dict[k] class]))];
        DMLog(o);
        if (q.count > 1 && [q[1] isEqualToString:@"handle"] && [list respondsToSelector:hu]) {
            ((void (*)(id, SEL, id))objc_msgSend)(list, hu, url);
            DMLog(@"[wifiurl] handleURL: sent to our list");
        }
        return YES;
    }
    if ([cmd isEqualToString:@"wifisettings"]) { DMWiFiOpenSettings(nil); return YES; }   // Wi-Fi Settings…
    if ([cmd isEqualToString:@"wifisettings_current"]) { DMWiFiOpenSettings(DMWiFiCurrentName()); return YES; }   // the current network's page (path=<name>)
    return NO;
}
#endif

// ==== END SECTION: WiFiMenu ====

// ==== SECTION: BatteryMenu ====
// BatteryMenu.h -- the battery menu and the Control Center icon (2 Nov 2026, MacStatusBar&Dock 1.7.9 items 1-2), included into StatusBar.x.
// Settings > Status Bar > Battery Menu (pref batteryMenu, on unless switched off -- updaters too: DMBattApplyPref):
//  - the battery in the menu bar opens a Mac-style battery menu, to a finger or the pointer: our own button over iOS's battery item, its glyph and
//    its percentage (DMBattItemViews), so the status icons' region action -- Control Center, for a click -- is not run there (StatusBar.x
//    DMPointOverOurControl);
//  - a Control Center icon left of the clock (two switches, a Mac's; DMBattCCLayout) opens Control Center, as a click on the status icons does.
// Off: the battery is iOS's again (a click on it opens Control Center; a finger's tap there does nothing, as on a stock iPad) and there is no icon.
// The pull from the top-right edge opens Control Center either way (a system gesture, not the bar's). The menu, in a Mac's order: Battery with the
// level; the time until full while charging (1.8.9.6, below); the power source; what the Charge Limit's job does now, or why iPad is not charging on the adapter (1.8.8.1: DMBattWhyRead); Low Power
// Mode, iPadOS's own, switched as Control Center's toggle switches it
// (DMBattSetLowPower); our battery settings -- Charge Limit and Charge to Full Now where the job is installed (common/ChargeLimit.h), Sleep Guard's
// state (common/SleepGuard.h) --; Battery Settings….
// Where the two items go and the job's words: common/BatteryMenu.h (plain C, tools/test-batterymenu.sh).
// Not in it: a Mac's "Using Significant Energy". iPadOS keeps the apps' energy only in powerlog's database (root's, summed per hour for Settings'
// Battery page); a live list from here would be a CPU sample called energy.

#import <IOKit/IOKitLib.h>   // (the battery read from the battery service, DMBattNow and DMBattWhyRead; IOKit is linked)
#include "../common/StandardRenderer.h"
static UIView *DMTrailingContainer(UIView *fg);   // (StatusBar.x: the status icons' region of a bar copy)
static const void *kBattMenuLabelKey = &kBattMenuLabelKey, *kBattMenuPillKey = &kBattMenuPillKey;   // (DMPresentMenu: no title label or pill, as the Wi-Fi menu)
static const void *kBattAXWasKey = &kBattAXWasKey;   // (an iOS battery view under our button: its own accessibility element setting, given back)
static const CGFloat kBattSwitchRowH = 34.0;         // (the Low Power Mode row: the Wi-Fi menu's switch row's height, at Small)
static __weak UIView *gBattPanel = nil;   // the open battery menu's panel (nil: none open)
static NSString *gBattMenuSignature = nil;   // (what the open menu shows: rebuilt only when this changes)
static NSTimer *gBattTimer = nil;   // (while it is open: the battery read again every 3 s)
#define MSBD_SG_CHECK   "com.besiktasliseba.sleepguard.check"     // (as Settings' Battery Use group, macsettings/BatteryUse.x: the helper looks again,
#define MSBD_SG_UPDATED "com.besiktasliseba.sleepguard.updated"   //  and says when it has written its state -- sshtoggled/SleepGuardDaemon.h)
#if DEBUG
static uint64_t gBattFakeWord = 0;   // (tests: battmenu_word_<hex> -- the Charge Limit job's state word shown as if the job had published it; 0: the real one)
#endif

// A method of exactly these types here (every private call of this file is made only with the types it was read with).
static BOOL DMBattTypes(id obj, NSString *sel, const char *types) {
    Method m = obj ? class_getInstanceMethod(object_getClass(obj), NSSelectorFromString(sel)) : NULL;
    return m && !strcmp(method_getTypeEncoding(m) ?: "", types);
}
static const char *DMBattTypesOf(id obj, NSString *sel) {   // (what a method's types are here: the probe and the fallbacks' logs)
    Method m = obj ? class_getInstanceMethod(object_getClass(obj), NSSelectorFromString(sel)) : NULL;
    return m ? (method_getTypeEncoding(m) ?: "?") : "none";
}

// ---- the battery: its level, on the power adapter or not, charging or not -- for the menu, the battery's VoiceOver value (DMBattAXValue) and the
// number in the icon (DMBattInsideNow). Read from the battery service itself (IOPMPowerSource: AppleSmartBattery, else AppleARMPMUCharger, found as
// the Charge Limit's job and ChargeQuiet.x find it), one key at a time, each only with its type: CurrentCapacity and MaxCapacity (numbers),
// ExternalConnected and IsCharging (flags). These are the keys SpringBoard's SBUIController is fed with (-batteryCapacityAsPercentage, -isOnAC,
// -isBatteryCharging: what the menu read up to 1.8.7.5), so they say what it said. Its feed is UIKit's battery monitoring, one switch for the whole
// process with no count (UIDevice batteryMonitoringEnabled): code in SpringBoard that switches it off -- another tweak reading the level, say --
// stops it, and SBUIController kept its level and "Battery" until a respring, while the bar's battery, drawn from BatteryCenter's own feed, not
// from SBUIController, moved on (issue #15). The level is CurrentCapacity, the bar's own number (79 there and in the bar while IOKit's power sources
// said 80, 17.5.1, 2 Nov), scaled where MaxCapacity is not 100 (100 on all four iPads). On the adapter is ExternalConnected, not the cable: 0
// during the Charge Limit job's adapter cut on every iPad (the PMU iPads keep AppleRawExternalConnected 1), so the menu says "Power Source:
// Battery" there, as -isOnAC did ("Using Battery Until 80%" under it, the 17.5, 1.8.7), and "Power Adapter" during its hold. A read that fails (a
// key missing, or not of its type) looks the service up once more; then IOKit's power sources (IOPSCopyPowerSourcesInfo, whose level can be a
// point off the bar's: 80 there, 79 in the bar, 17.5.1); SBUIController's stored state last, with the types it was read with. Asked when the
// menu is built (opened, its 3 s refresh, the power sources note), when the battery is read aloud, and by the number in the icon (every 5 s at
// most): never on a timer of its own.
typedef struct { int percent; BOOL onAC, charging, known; } DMBattInfo;
typedef enum { kDMBattFromNone = 0, kDMBattFromService, kDMBattFromPowerSources, kDMBattFromSBUI } DMBattFrom;
static DMBattFrom gBattFrom = kDMBattFromNone;   // (where DMBattNow's last answer came from: the probe, the debug log)
static io_service_t gBattService = MACH_PORT_NULL;
static BOOL gBattServiceLooked = NO, gBattServicePMU = NO;
static io_service_t DMBattService(BOOL *pmu) {   // (looked up once; again after a read that failed: DMBattServiceForget)
    if (!gBattServiceLooked) {
        gBattServiceLooked = YES;
        gBattService = IOServiceGetMatchingService(MACH_PORT_NULL, IOServiceMatching("AppleSmartBattery"));
        gBattServicePMU = NO;
        if (!gBattService) { gBattService = IOServiceGetMatchingService(MACH_PORT_NULL, IOServiceMatching("AppleARMPMUCharger")); gBattServicePMU = gBattService != MACH_PORT_NULL; }
        static int told = -1; int found = gBattService ? (gBattServicePMU ? 2 : 1) : 0;   // (said when what is found changes, not at each look)
        if (found != told) { told = found; DMLog([NSString stringWithFormat:@"[battmenu] the battery service: %@", @[@"none found", @"AppleSmartBattery", @"AppleARMPMUCharger"][found]]); }
    }
    if (pmu) *pmu = gBattServicePMU;
    return gBattService;
}
static void DMBattServiceForget(void) {
    if (gBattService) IOObjectRelease(gBattService);
    gBattService = MACH_PORT_NULL; gBattServiceLooked = NO;
}
static id DMBattProp(io_service_t s, NSString *key) { return s ? (__bridge_transfer id)IORegistryEntryCreateCFProperty(s, (__bridge CFStringRef)key, kCFAllocatorDefault, 0) : nil; }
// One key of the service, only with its type: a number is a CFNumber with an integer value (not a flag); a flag a CFBoolean, or a CFNumber.
static BOOL DMBattReadKey(io_service_t s, NSString *key, BOOL flag, int *out) {
    id v = DMBattProp(s, key);
    CFTypeID t = v ? CFGetTypeID((__bridge CFTypeRef)v) : 0;
    if (flag && t == CFBooleanGetTypeID()) { *out = CFBooleanGetValue((__bridge CFBooleanRef)v) ? 1 : 0; return YES; }
    long long n = 0;
    if (!v || t != CFNumberGetTypeID() || !CFNumberGetValue((__bridge CFNumberRef)v, kCFNumberLongLongType, &n)) return NO;
    if (flag) { *out = n != 0; return YES; }
    if (n < -1000000 || n > 1000000) return NO;
    *out = (int)n;
    return YES;
}
// The battery as the service says it now. NO: a key not read (*why says which).
static BOOL DMBattServiceRead(io_service_t s, DMBattInfo *b, NSString **why) {
    int cur = 0, max = 0, ext = 0, chg = 0;
    NSString *bad = !s ? @"no service" : !DMBattReadKey(s, @"CurrentCapacity", NO, &cur) ? @"CurrentCapacity" : !DMBattReadKey(s, @"MaxCapacity", NO, &max) ? @"MaxCapacity"
                  : !DMBattReadKey(s, @"ExternalConnected", YES, &ext) ? @"ExternalConnected" : !DMBattReadKey(s, @"IsCharging", YES, &chg) ? @"IsCharging" : nil;
    int p = max > 0 && max != 100 ? (int)MIN(100L, lround(100.0 * cur / max)) : cur;
    if (!bad && (cur < 0 || p < 0 || p > 100)) bad = [NSString stringWithFormat:@"CurrentCapacity %d of %d", cur, max];
    if (bad) { if (why) *why = bad; return NO; }
    *b = (DMBattInfo){ p, ext != 0, chg != 0, YES };
    return YES;
}
static DMBattInfo DMBattSBUI(void) {   // (SBUIController's stored state, with the types it was read with: 16.7.7, 17.5.1)
    DMBattInfo b = { -1, NO, NO, NO };
    id ui = DMSBManager("SBUIController");
    if (DMBattTypes(ui, @"batteryCapacityAsPercentage", "i16@0:8") && DMBattTypes(ui, @"isOnAC", "B16@0:8") && DMBattTypes(ui, @"isBatteryCharging", "B16@0:8")) {
        b.percent = ((int (*)(id, SEL))objc_msgSend)(ui, NSSelectorFromString(@"batteryCapacityAsPercentage"));
        b.onAC = ((BOOL (*)(id, SEL))objc_msgSend)(ui, NSSelectorFromString(@"isOnAC"));
        b.charging = ((BOOL (*)(id, SEL))objc_msgSend)(ui, NSSelectorFromString(@"isBatteryCharging"));
        b.known = b.percent >= 0 && b.percent <= 100;
    }
    return b;
}
static DMBattInfo DMBattPowerSources(void) {   // (IOKit's power sources: the internal battery's description)
    DMBattInfo b = { -1, NO, NO, NO };
    static CFTypeRef (*copyInfo)(void); static CFArrayRef (*copyList)(CFTypeRef); static CFDictionaryRef (*describe)(CFTypeRef, CFTypeRef);
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        void *h = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
        if (h) { copyInfo = dlsym(h, "IOPSCopyPowerSourcesInfo"); copyList = dlsym(h, "IOPSCopyPowerSourcesList"); describe = dlsym(h, "IOPSGetPowerSourceDescription"); }
    });
    CFTypeRef info = copyInfo && copyList && describe ? copyInfo() : NULL;
    CFArrayRef list = info ? copyList(info) : NULL;
    for (CFIndex i = 0; list && i < CFArrayGetCount(list); i++) {
        NSDictionary *d = (__bridge NSDictionary *)describe(info, CFArrayGetValueAtIndex(list, i));
        if (![d isKindOfClass:[NSDictionary class]] || ![d[@"Type"] isEqual:@"InternalBattery"]) continue;
        int cur = [d[@"Current Capacity"] respondsToSelector:@selector(intValue)] ? [d[@"Current Capacity"] intValue] : -1;
        int max = [d[@"Max Capacity"] respondsToSelector:@selector(intValue)] ? [d[@"Max Capacity"] intValue] : 0;
        if (cur < 0) continue;
        b.percent = max > 0 && max != 100 ? (int)lround(100.0 * cur / max) : cur;
        b.onAC = [d[@"Power Source State"] isEqual:@"AC Power"];
        b.charging = [d[@"Is Charging"] respondsToSelector:@selector(boolValue)] && [d[@"Is Charging"] boolValue];
        b.known = YES;
        break;
    }
    if (list) CFRelease(list);
    if (info) CFRelease(info);
    return b;
}
#if DEBUG
// (debug) Where the battery was read from, said when that changes; and SBUIController's stored state apart from the service's for more than 60 s
// -- its feed stopped (issue #15) --, said once until the two agree again.
static void DMBattFromSaid(DMBattFrom from, NSString *why, DMBattInfo b) {
    static int told = -1;
    if ((int)from == told) return;
    told = from;
    NSString *what = [NSString stringWithFormat:@"%d%%, on AC %d, charging %d", b.percent, b.onAC, b.charging];
    if (from == kDMBattFromService) DMLog([NSString stringWithFormat:@"[battmenu] the battery read from the battery service (%@): %@", gBattServicePMU ? @"AppleARMPMUCharger" : @"AppleSmartBattery", what]);
    else if (from == kDMBattFromPowerSources) DMLog([NSString stringWithFormat:@"[battmenu] the battery read from iPadOS's power sources (the battery service: %@): %@", why ?: @"?", what]);
    else if (from == kDMBattFromSBUI) DMLog([NSString stringWithFormat:@"[battmenu] the battery read from SBUIController's stored state (the battery service: %@; no power sources): %@", why ?: @"?", what]);
    else DMLog([NSString stringWithFormat:@"[battmenu] the battery could not be read (the battery service: %@; no power sources; no SBUIController)", why ?: @"?"]);
}
static void DMBattSBUIApart(DMBattInfo svc) {
    static CFTimeInterval apartSince = 0; static BOOL told = NO;
    DMBattInfo ui = DMBattSBUI();
    if (!ui.known || (ui.percent == svc.percent && ui.onAC == svc.onAC && ui.charging == svc.charging)) { apartSince = 0; told = NO; return; }
    CFTimeInterval now = CACurrentMediaTime();
    if (apartSince <= 0) { apartSince = now; return; }
    if (told || now - apartSince <= 60.0) return;
    told = YES;
    DMLog([NSString stringWithFormat:@"[battmenu] SBUIController's stored battery has differed from the battery service for %.0f s: %d%%, on AC %d, charging %d there; %d%%, on AC %d, charging %d in the service (its feed stopped: UIDevice battery monitoring switched off in SpringBoard?)",
           now - apartSince, ui.percent, ui.onAC, ui.charging, svc.percent, svc.onAC, svc.charging]);
}
#endif
static DMBattInfo DMBattNow(void) {
    DMBattInfo b = { -1, NO, NO, NO };
    NSString *why = nil;
    DMBattFrom from = kDMBattFromService;
    if (!DMBattServiceRead(DMBattService(NULL), &b, &why)) {
        DMBattServiceForget();   // (once more: a service that went away and came back is another object)
        if (!DMBattServiceRead(DMBattService(NULL), &b, &why)) {
            b = DMBattPowerSources(); from = kDMBattFromPowerSources;
            if (!b.known) { b = DMBattSBUI(); from = b.known ? kDMBattFromSBUI : kDMBattFromNone; }
        }
    }
    gBattFrom = from;
#if DEBUG
    DMBattFromSaid(from, why, b);
    if (from == kDMBattFromService) DMBattSBUIApart(b);
#endif
    return b;
}
static NSString *DMBattPercentText(DMBattInfo b) { return b.known ? [NSString stringWithFormat:@"%d%%", b.percent] : @""; }   // (our menus are English: "82%")
// What the battery button says when it is read (VoiceOver and the other assistive features): the level, and charging or on the adapter.
static NSString *DMBattAXValue(void) {
    DMBattInfo b = DMBattNow();
    if (!b.known) return nil;
    return MSBDAXJoin(@[DMBattPercentText(b), b.charging ? @"Charging" : (b.onAC ? @"Power Adapter" : @"")]);
}

// ---- Low Power Mode: iPadOS's own, switched the way Control Center's toggle switches it. LowPowerMode.framework's _PMLowPowerMode (powerd's own
// client) -setPowerMode:fromSource:withCompletion: with Control Center's source, the framework's kPMLPMSourceControlCenter; where only
// -setPowerMode:fromSource: is there, that; else CoreDuet's _CDBatterySaver -setPowerMode:error:. Each only with the types it was read with
// (DMBattLPMHow), on a queue of its own (the calls go to powerd). The state is the public one (NSProcessInfo -isLowPowerModeEnabled).
typedef enum { kDMBattLPMNone = 0, kDMBattLPMCompletion, kDMBattLPMSource, kDMBattLPMSaver } DMBattLPMWay;
static DMBattLPMWay DMBattLPMHow(id *target, NSString **source) {
    static DMBattLPMWay way = kDMBattLPMNone; static id who = nil; static NSString *src = nil; static BOOL looked = NO;
    if (!looked) {
        looked = YES;
        if (!objc_getClass("_PMLowPowerMode")) dlopen("/System/Library/PrivateFrameworks/LowPowerMode.framework/LowPowerMode", RTLD_LAZY);
        Class pm = objc_getClass("_PMLowPowerMode");
        id lpm = [pm respondsToSelector:@selector(sharedInstance)] ? ((id (*)(id, SEL))objc_msgSend)(pm, @selector(sharedInstance)) : nil;
        CFStringRef *cc = (CFStringRef *)dlsym(RTLD_DEFAULT, "kPMLPMSourceControlCenter");
        src = cc && *cc && CFGetTypeID(*cc) == CFStringGetTypeID() ? (__bridge NSString *)*cc : nil;
        if (lpm && src && DMBattTypes(lpm, @"setPowerMode:fromSource:withCompletion:", "v40@0:8q16@24@?32")) { way = kDMBattLPMCompletion; who = lpm; }
        else if (lpm && src && DMBattTypes(lpm, @"setPowerMode:fromSource:", "B32@0:8q16@24")) { way = kDMBattLPMSource; who = lpm; }
        else {
            if (!objc_getClass("_CDBatterySaver")) dlopen("/System/Library/PrivateFrameworks/CoreDuet.framework/CoreDuet", RTLD_LAZY);
            Class cd = objc_getClass("_CDBatterySaver");
            id saver = [cd respondsToSelector:NSSelectorFromString(@"batterySaver")] ? ((id (*)(id, SEL))objc_msgSend)(cd, NSSelectorFromString(@"batterySaver")) : nil;
            if (saver && DMBattTypes(saver, @"setPowerMode:error:", "B32@0:8q16^@24")) { way = kDMBattLPMSaver; who = saver; }
        }
        DMLog([NSString stringWithFormat:@"[battmenu] Low Power Mode is switched through %@ (source %@)", @[@"nothing: the switch is left out", @"_PMLowPowerMode -setPowerMode:fromSource:withCompletion:",
               @"_PMLowPowerMode -setPowerMode:fromSource:", @"_CDBatterySaver -setPowerMode:error:"][way], src ?: @"-"]);
    }
    if (target) *target = who;
    if (source) *source = src;
    return way;
}
static BOOL DMBattLowPowerOn(void) { return [NSProcessInfo processInfo].isLowPowerModeEnabled; }
static void DMBattMenuChanged(void);
static void DMBattSetLowPower(BOOL on) {
    id who = nil; NSString *src = nil;
    DMBattLPMWay way = DMBattLPMHow(&who, &src);
    if (way == kDMBattLPMNone) return;
    DM_FEATURE_MARK("battery-menu-low-power");
    DMLog([NSString stringWithFormat:@"[battmenu] Low Power Mode switched %@ from the menu", on ? @"on" : @"off"]);
    static dispatch_queue_t q; static dispatch_once_t once;
    dispatch_once(&once, ^{ q = dispatch_queue_create("com.besiktasliseba.macstatusbar.lowpower", DISPATCH_QUEUE_SERIAL); });
    dispatch_async(q, ^{
        BOOL ok = YES; NSError *err = nil;
        if (way == kDMBattLPMCompletion) {
            void (^done)(BOOL, NSError *) = ^(BOOL success, NSError *error) {
                if (!success || error) DMLog([NSString stringWithFormat:@"[battmenu] Low Power Mode: powerd refused (%@)", error.localizedDescription ?: @"no reason"]);
                dispatch_async(dispatch_get_main_queue(), ^{ DMBattMenuChanged(); });   // (the real state shown, whatever the answer)
            };
            ((void (*)(id, SEL, long long, id, id))objc_msgSend)(who, NSSelectorFromString(@"setPowerMode:fromSource:withCompletion:"), on ? 1 : 0, src, done);
            return;
        }
        if (way == kDMBattLPMSource) ok = ((BOOL (*)(id, SEL, long long, id))objc_msgSend)(who, NSSelectorFromString(@"setPowerMode:fromSource:"), on ? 1 : 0, src);
        else ok = ((BOOL (*)(id, SEL, long long, NSError **))objc_msgSend)(who, NSSelectorFromString(@"setPowerMode:error:"), on ? 1 : 0, &err);
        if (!ok) DMLog([NSString stringWithFormat:@"[battmenu] Low Power Mode: refused (%@)", err.localizedDescription ?: @"no reason"]);
        dispatch_async(dispatch_get_main_queue(), ^{ DMBattMenuChanged(); });
    });
}

// ---- the Charge Limit's job (only where it is part of the build: common/BatteryMenu.h MSBD_BATT_CHARGE), from what it publishes: its state word
// (notify state MSBD_CHARGE_STATE) and the setting it reads (chargeLimit); its rows only while it is installed, as Settings' Charging group.
#if MSBD_BATT_CHARGE
// Installed: its executable is there. Read from the file's own mode, not asked with access(X_OK): SpringBoard's sandbox answers that exec check with
// EPERM on 18.5 (the file there, mode 755, F_OK and stat fine: no charge rows in the menu on the A12Z with the job running, 2 Nov).
static BOOL DMBattChargeJob(void) { struct stat st; return stat(MSBD_BATT_CHARGE_JOB, &st) == 0 && S_ISREG(st.st_mode) && (st.st_mode & S_IXUSR); }
static uint64_t DMBattChargeWord(void) {
#if DEBUG
    if (gBattFakeWord) return gBattFakeWord;
#endif
    static int token; static BOOL registered = NO;
    if (!registered) registered = notify_register_check(MSBD_CHARGE_STATE, &token) == NOTIFY_STATUS_OK;
    uint64_t w = 0;
    if (registered) notify_get_state(token, &w);
    return w;
}
static int DMBattChargeLimitPref(void) {
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(MSBD_CHARGE_LIMIT_KEY), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    int n = kMSBDChargeLimitOff;
    if (v && CFGetTypeID(v) == CFNumberGetTypeID()) CFNumberGetValue((CFNumberRef)v, kCFNumberIntType, &n);
    if (v) CFRelease(v);
    return n;
}
#endif

// ---- why iPad is not charging on the adapter (1.8.8.1 BATTWHY, KT 15 Nov; the rule: common/ChargeWhy.h MSBDBattWhyDecide, the line: common/
// BatteryMenu.h MSBDBattMenuLine). SBUIController's charging flag cannot say it (iPadOS draws its bolt on a hold too: DMBattHoldBar), so the battery
// service itself is read: the one DMBattNow reads the level from (DMBattService, looked up again after a read that failed), one key at a time
// (never its whole dictionary). Charging or not is DMBattNow's (the service's IsCharging; where the service cannot be read, iPadOS's power sources'
// or SBUIController's); the rest only on the adapter while it does not charge, and only when the menu is built (and on the open menu's 3 s
// refresh). How long it has not charged, and has given 100 mA or more: stamped by the power sources note the menu already listens to
// (DMBattApplyPref: DMBattNow's read, and one key more -- the current -- only while it does not charge under 95 % with no hold of the job's; no
// timer, no new note) and by the menu's own read; after a respring not known until then (nothing said meanwhile). When the job's own hold or cut
// ends: its state note (also DMBattApplyPref's) and the menu's read of its word (common/ChargeWhy.h MSBDBattWhyClock, as the job keeps it). Where
// SpringBoard cannot read the service: "Not Charging" after 3 minutes, or iPadOS's own hold where its power sources say so; never a guessed reason.
static MSBDBattWhyClock gBattWhyClock;   // (CACurrentMediaTime)
#if DEBUG
static BOOL gBattFakeWhyOn = NO;   // (tests: battmenu_why_... -- the battery service read as given, and how long it has not charged at that current)
static MSBDBattWhyIn gBattFakeWhy, gBattWhyLast;   // (... and what the menu read last, for its log)
#endif
static int DMBattPropInt(id v, int *known) {   // (a number of the service: its value, *known 1; anything else: 0, *known 0)
    BOOL k = [v isKindOfClass:[NSNumber class]];
    if (known) *known = k;
    return k ? [v intValue] : 0;
}
// IOPS's "Optimized Battery Charging Engaged" of the internal battery: 1, 0, -1 not there (read only when the battery's own statements say nothing).
static int DMBattOBC(void) {
    static CFTypeRef (*copyInfo)(void); static CFArrayRef (*copyList)(CFTypeRef); static CFDictionaryRef (*describe)(CFTypeRef, CFTypeRef);
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        void *h = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
        if (h) { copyInfo = dlsym(h, "IOPSCopyPowerSourcesInfo"); copyList = dlsym(h, "IOPSCopyPowerSourcesList"); describe = dlsym(h, "IOPSGetPowerSourceDescription"); }
    });
    CFTypeRef info = copyInfo && copyList && describe ? copyInfo() : NULL;
    CFArrayRef list = info ? copyList(info) : NULL;
    int obc = -1;
    for (CFIndex i = 0; list && i < CFArrayGetCount(list); i++) {
        NSDictionary *d = (__bridge NSDictionary *)describe(info, CFArrayGetValueAtIndex(list, i));
        if (![d isKindOfClass:[NSDictionary class]] || ![d[@"Type"] isEqual:@"InternalBattery"]) continue;
        id v = d[@"Optimized Battery Charging Engaged"];
        if ([v isKindOfClass:[NSNumber class]]) obc = [v boolValue] ? 1 : 0;
        break;
    }
    if (list) CFRelease(list);
    if (info) CFRelease(info);
    return obc;
}
static void DMBattEstSeen(DMBattInfo b);   // (the time until full: this note's reading, below; nothing read again)
// The power sources changed (DMBattApplyPref's note, Battery Menu on): the stamps, from DMBattNow's read, the current too only where it can give
// a reason (read from the battery service, not charging, under 95 %, no hold of the job's); nothing more read off the adapter.
static void DMBattWhyNote(void) {
    if (!gBattMenuOn) { gBattWhyClock.notChargingSince = gBattWhyClock.drainingSince = 0; return; }
    DMBattInfo b = DMBattNow();
    DMBattEstSeen(b);
    if (!b.known || !b.onAC) { MSBDBattWhyTick(&gBattWhyClock, CACurrentMediaTime(), 0, 0); return; }
    int notCharging = !b.charging, draining = -1;
    if (gBattFrom == kDMBattFromService && notCharging && b.percent < 95 && !gBattWhyClock.ours) { int k = 0, amp = DMBattPropInt(DMBattProp(DMBattService(NULL), @"Amperage"), &k); draining = k ? amp <= MSBD_WHY_DRAIN_MA : -1; }
    MSBDBattWhyTick(&gBattWhyClock, CACurrentMediaTime(), notCharging, draining);
}
// What the menu decides from (b: DMBattNow; the job's own hold, now or just ended: gBattWhyClock, MSBDBattWhyOurs before this).
static MSBDBattWhyIn DMBattWhyRead(DMBattInfo b) {
    double now = CACurrentMediaTime();
    MSBDBattWhyIn in = { .onAdapter = b.known && b.onAC, .charging = -1, .full = -1, .soc = b.known ? b.percent : -1, .ext = -1, .raw = -1,
                         .inhibit = -1, .obc = -1, .notChargingFor = -1, .drainingFor = -1 };
#if DEBUG
    if (gBattFakeWhyOn) {
        MSBDBattWhyIn f = gBattFakeWhy;
        MSBDBattWhyTimes(&gBattWhyClock, now, &f);
        f.onAdapter = in.onAdapter; f.soc = in.soc; f.notChargingFor = gBattFakeWhy.notChargingFor; f.drainingFor = gBattFakeWhy.drainingFor;   // (how long: as given)
        gBattWhyLast = f;
        return f;
    }
#endif
    if (!in.onAdapter) {
        MSBDBattWhyTick(&gBattWhyClock, now, 0, 0);
        MSBDBattWhyTimes(&gBattWhyClock, now, &in);
#if DEBUG
        gBattWhyLast = in;
#endif
        return in;
    }
    BOOL pmu = NO; io_service_t s = gBattFrom == kDMBattFromService ? DMBattService(&pmu) : MACH_PORT_NULL;   // (nothing more where the service was not read)
    int k = 0;
    in.charging = b.charging ? 1 : 0;   // (DMBattNow's: the service's IsCharging, read just now)
    in.amp = DMBattPropInt(DMBattProp(s, @"Amperage"), &in.ampKnown);
    MSBDBattWhyTick(&gBattWhyClock, now, MSBDBattWhyCharging(in) ? 0 : 1, in.ampKnown ? in.amp <= MSBD_WHY_DRAIN_MA : -1);
    MSBDBattWhyTimes(&gBattWhyClock, now, &in);
    if (!MSBDBattWhyCharging(in)) {   // (charging: nothing more to read)
        in.pmu = pmu;
        in.full = DMBattPropInt(DMBattProp(s, @"FullyCharged"), &k); if (!k) in.full = -1;
        in.ext = DMBattPropInt(DMBattProp(s, @"ExternalConnected"), &k); if (!k) in.ext = -1;
        in.raw = DMBattPropInt(DMBattProp(s, @"AppleRawExternalConnected"), &k); if (!k) in.raw = -1;
        NSDictionary *ad = DMBattProp(s, @"AdapterDetails"), *cd = DMBattProp(s, @"ChargerData");
        in.watts = [ad isKindOfClass:[NSDictionary class]] ? DMBattPropInt(ad[@"Watts"], NULL) : 0;
        if (in.watts < 0) in.watts = 0;
        id ncr = [cd isKindOfClass:[NSDictionary class]] ? cd[@"NotChargingReason"] : nil, inhibit = [cd isKindOfClass:[NSDictionary class]] ? cd[@"ChargerInhibitReason"] : nil;
        if ([ncr isKindOfClass:[NSNumber class]]) { in.ncrKnown = 1; in.ncr = [ncr unsignedLongLongValue]; }
        in.inhibit = [inhibit isKindOfClass:[NSNumber class]] ? [inhibit longLongValue] : -1;
        in.tempCC = DMBattPropInt(DMBattProp(s, @"Temperature"), &in.tempKnown);
        if (MSBDBattWhyFirst(in) < 0) in.obc = DMBattOBC();
    }
#if DEBUG
    gBattWhyLast = in;
#endif
    return in;
}

// ---- Sleep Guard (sshtoggled, common/SleepGuard.h): its switch (sleepGuard, on unless switched off) and the helper's state file, as Settings'
// Battery Use group shows them: "iPad Can't Sleep" only while something is stuck and the guard will not or could not clear it.
static BOOL DMBattSleepGuardOn(void) {
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(MSBD_SG_KEY), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL on = !(v && CFGetTypeID(v) == CFBooleanGetTypeID()) || CFBooleanGetValue(v);
    if (v) CFRelease(v);
    return on;
}
static NSString *DMBattCantSleep(void) {   // (nil: nothing stuck; else the row's value, as Settings': "Since 3:12 AM" / "Sleep Guard Off")
    NSDictionary *st = [NSDictionary dictionaryWithContentsOfFile:@MSBD_SG_STATE];
    if (![st isKindOfClass:[NSDictionary class]]) return nil;
    static time_t asked = 0;   // (an old state: the helper looks -- once a minute at most, the open menu is read again every 3 s; MSBD_SG_UPDATED rebuilds it)
    if (time(NULL) - [st[@"checked"] doubleValue] > 60 && time(NULL) - asked > 60) { asked = time(NULL); notify_post(MSBD_SG_CHECK); }
    if (![st[@"cantSleep"] boolValue] || [st[@"stuck"] intValue] <= 0) return nil;
    NSString *why = [st[@"why"] isKindOfClass:[NSString class]] ? st[@"why"] : @"";
    double since = [st[@"stuckSince"] doubleValue];
    if ([why isEqualToString:@"Sleep Guard is off"]) return @"Sleep Guard Off";
    if (since > 0) return [@"Since " stringByAppendingString:[NSDateFormatter localizedStringFromDate:[NSDate dateWithTimeIntervalSince1970:since] dateStyle:NSDateFormatterNoStyle timeStyle:NSDateFormatterShortStyle]];
    return @"";
}
// Our battery settings live on Settings > Battery > Battery Health (Battery Health & Charging from 16; macsettings/BatteryHealth.x's Charging
// group, BatteryUse.x's Battery Use group), an iPhone page our Settings part opens on iPad: their rows open it at their group, by the link our
// Settings part takes to the page's row (common/BatteryHealthLink.h, macsettings/BatteryHealthLink.x). Battery Settings… opens the page itself, at
// its top (1.8.8.1 BATTSETTINGS, KT 15 Nov: "clicking battery settings in the menu should launch into the battery health settings directly"; it
// opened Settings > Battery): Battery Health on 15, Battery Health & Charging on 16-18 (where the Charge Limit is, and on 18 iPadOS's own charging
// options), the same link on all, as the rows' without a group. Where Settings has no Battery Health row (our page not built there), the link stays
// on Battery, as before.
static void DMBattOpenSettings(NSString *group, NSString *why) { DMOpenURL(MSBDBatteryHealthLink(group), why); }

// ---- the menu's own rows ----
// "Battery" and the level, a Mac menu's heading: not a tap target.
@interface DMBattHeaderRow : DMRow
@end
@implementation DMBattHeaderRow
- (instancetype)initWithLevel:(NSString *)level {
    self = [super initWithTitle:@"Battery" enabled:NO handler:nil];
    if (!self) return nil;
    self.label.font = [UIFont systemFontOfSize:DMMenuTextPt() weight:UIFontWeightSemibold];
    self.hint = level;
    return self;
}
- (void)refresh { [super refresh]; self.label.textColor = [UIColor labelColor]; self.hintLabel.textColor = [UIColor secondaryLabelColor]; }
- (NSString *)accessibilityValue { return self.hint; }
- (UIAccessibilityTraits)accessibilityTraits { return UIAccessibilityTraitHeader; }
@end
// A line that only says something ("Power Source: Battery", "Charging On Hold at 80%"): grey, not a tap target.
@interface DMBattInfoRow : DMRow
@end
@implementation DMBattInfoRow
- (instancetype)initWithText:(NSString *)text { return [super initWithTitle:text enabled:NO handler:nil]; }
- (void)refresh { [super refresh]; self.label.textColor = [UIColor secondaryLabelColor]; }
@end
// One of our settings with its value at the right ("Charge Limit  80%"): opens Settings' Battery Health page at its group (DMBattOpenSettings). Read
// as the setting and its value.
@interface DMBattValueRow : DMRow
@end
@implementation DMBattValueRow
- (instancetype)initWithTitle:(NSString *)title value:(NSString *)value handler:(dispatch_block_t)handler {
    self = [super initWithTitle:title enabled:YES handler:handler];
    if (self) self.hint = value;
    return self;
}
- (NSString *)accessibilityValue { return self.hint; }
@end
// "Low Power Mode" with its switch, like the Wi-Fi menu's first row.
@interface DMBattSwitchRow : UIView
@property (nonatomic, strong) UILabel *label;
@property (nonatomic, strong) UISwitch *toggle;
@end
@implementation DMBattSwitchRow
- (instancetype)initWithTitle:(NSString *)title on:(BOOL)on onChange:(void (^)(BOOL))onChange {
    self = [super initWithFrame:CGRectZero];
    if (!self) return nil;
    _label = [UILabel new];
    _label.text = title;
    _label.font = [UIFont systemFontOfSize:DMMenuTextPt()];
    _label.textColor = [UIColor labelColor];
    _label.isAccessibilityElement = NO;   // (the switch carries the name: "Low Power Mode, switch button, off")
    [self addSubview:_label];
    _toggle = [UISwitch new];
    _toggle.accessibilityLabel = title;
    _toggle.on = on;
    _toggle.onTintColor = [UIColor systemBlueColor];
    _toggle.transform = CGAffineTransformMakeScale(0.72, 0.72);
    void (^change)(BOOL) = [onChange copy];
    __weak UISwitch *weakToggle = _toggle;
    [_toggle addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { if (weakToggle && change) change(weakToggle.on); }] forControlEvents:UIControlEventValueChanged];
    [self addSubview:_toggle];
    return self;
}
- (CGFloat)dmRowHeight { return MSBDMenuRowScaled(DMMenuSize(), kBattSwitchRowH); }
- (void)layoutSubviews {
    [super layoutSubviews];
    CGSize s = self.toggle.bounds.size;   // (unscaled; the transform shrinks it around its centre)
    self.toggle.center = CGPointMake(self.bounds.size.width - 12.0 - s.width * 0.72 / 2.0, self.bounds.size.height / 2.0);
    self.label.frame = CGRectMake(16.0, 0.0, self.bounds.size.width - 32.0 - s.width * 0.72, self.bounds.size.height);
}
@end

// ---- the menu ----
// ---- The time until full (1.8.9.6; contributed by Poyrik, pull request #25; the estimate is Jikan's, common/ChargeEstimate.h): while the iPad charges
// toward its target (common/ChargeEstimateTarget.h: 100%, or the Charge Limit it charges to), each whole percent is timed on a clock that keeps
// counting while the iPad sleeps (DMBattEstClock) and learned into a history kept in our own folder (MSBD_EST_PATH: never a preferences domain), and
// the menu adds up what is left, at its top: under Battery and the level, above the power source, where a Mac's battery menu shows its time until
// fully charged (macOS 15's ControlCenter Battery strings, Apple's Mac User Guide). Plugged in and not gaining (1.9.1: no charge going in for 3
// minutes, or the level falling; iPadOS's charging flag alone reads 1 then): one plain "Not Charging" line in that place until the level really
// rises, and the job's "Charging to 80%" left out under it; a shorter pause keeps the percent under way timed, a fall is never learned
// (common/ChargeEstimate.h MSBDEstObserve). No time to say yet: "Calculating Time Until Full…", never an empty place (1.9.5.2). A hold, a reason why the iPad is not charging, or the target reached: no line, and the watch starts
// over. A part of the battery menu with no switch of its own (1.9.5.2, KT 24 Dec: built in, as on a Mac): on with Battery Menu (DMBattApplyPref); the
// switch it had until then counts for nothing; what was stored for it is not read and stays as it is, so 1.9.5 put back finds the choice. After a
// crash in it the crash guard keeps it off as a piece (MSBD_EST_PIECE, tools/crashmap-rules.txt) until Turn Back On or the next install
// (macsettings/sshtoggled/main.m PiecesBackAtInstall).
// Off, nothing is timed, read or written. Its state lives on the main queue only; the file is read and written on its own queue,
// from a copy made on the main queue.
#define MSBD_EST_PIECE "batteryTimeUntilFull"   // (the crash guard's name for it; until 1.9.5 also the switch's key)
#define MSBD_EST_PATH "/var/jb/var/mobile/Library/Caches/com.besiktasliseba.macstatusbar/ChargeEstimateHistory.plist"
static BOOL gBattEstOn = NO, gBattEstLoaded = NO;   // (main queue)
static unsigned gBattEstGen = 0;                    // (moves on at each switch: a read of the file that comes back late is dropped)
static MSBDEstHistory gBattEst;
static MSBDEstTracker gBattEstTrack = MSBD_EST_TRACKER_INIT;
static dispatch_queue_t DMBattEstQueue(void) {
    static dispatch_queue_t q;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ q = dispatch_queue_create("com.besiktasliseba.macstatusbar.chargeestimate", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0)); });
    return q;
}
// Seconds of a clock that counts sleep: mach_continuous_time ("like mach_absolute_time, but advances during sleep", mach/mach_time.h). PR #25 timed
// with CACurrentMediaTime (mach_absolute_time), which stops while the iPad sleeps: a percent charged while locked was learned far too short.
static double DMBattEstClock(void) {
    static mach_timebase_info_data_t tb;
    if (!tb.denom) mach_timebase_info(&tb);
    return tb.denom ? (double)mach_continuous_time() * (double)tb.numer / (double)tb.denom / 1e9 : NAN;
}
static void DMBattEstLoad(void) {   // (main: the history read on its queue, taken only if still wanted)
    unsigned gen = gBattEstGen;
    dispatch_async(DMBattEstQueue(), ^{
        MSBDEstHistory h;
        memset(&h, 0, sizeof h);
        NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:@MSBD_EST_PATH];
        NSArray *s = [d isKindOfClass:[NSDictionary class]] && [d[@"secs"] isKindOfClass:[NSArray class]] ? d[@"secs"] : nil;
        NSArray *c = [d isKindOfClass:[NSDictionary class]] && [d[@"count"] isKindOfClass:[NSArray class]] ? d[@"count"] : nil;
        for (NSUInteger i = 0; i < 100 && i < s.count && i < c.count; i++) {
            if (![s[i] isKindOfClass:[NSNumber class]] || ![c[i] isKindOfClass:[NSNumber class]]) continue;
            double v = [s[i] doubleValue];
            long n = [c[i] longValue];
            if (MSBDEstStoredOK(v, n)) { h.secs[i] = v; h.count[i] = (int)n; }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!gBattEstOn || gen != gBattEstGen) return;
            gBattEst = h; gBattEstLoaded = YES;
            DMBattMenuChanged();
        });
    });
}
static void DMBattEstSave(void) {   // (main: the history as it is now, written on its queue in one go)
    NSMutableArray *s = [NSMutableArray arrayWithCapacity:100], *c = [NSMutableArray arrayWithCapacity:100];
    for (int i = 0; i < 100; i++) { [s addObject:@(gBattEst.secs[i])]; [c addObject:@(gBattEst.count[i])]; }
    NSDictionary *d = @{ @"secs": [s copy], @"count": [c copy] };
    dispatch_async(DMBattEstQueue(), ^{
        [[NSFileManager defaultManager] createDirectoryAtPath:[@MSBD_EST_PATH stringByDeletingLastPathComponent] withIntermediateDirectories:YES attributes:nil error:NULL];
        [d writeToFile:@MSBD_EST_PATH atomically:YES];
    });
}
// With Battery Menu (any thread, the constructor too): the state changes on the main queue only; the file is read there after, never in the constructor.
static void DMBattEstApplyPref(BOOL menuOn) {
    dispatch_async(dispatch_get_main_queue(), ^{
        static int skipped = -1;   // (read once per SpringBoard, as the loaders read the crash guard's list)
        if (skipped < 0) skipped = MSBDCrashSkipped(MSBD_EST_PIECE) ? 1 : 0;
        BOOL on = menuOn && !skipped;
        if (on == gBattEstOn) return;
        gBattEstOn = on; gBattEstLoaded = NO; gBattEstGen++;
        MSBDEstTrackerReset(&gBattEstTrack);
        memset(&gBattEst, 0, sizeof gBattEst);
        DMLog([NSString stringWithFormat:@"[battmenu] the time until full %@", on ? @"on" : @"off"]);
        if (on) DMBattEstLoad();
        DMBattMenuChanged();
    });
}
// What a percent takes at the current going in now (seconds; NAN without the battery service, or nothing going in), and whether charge goes in
// (*gain, common/ChargeEstimate.h MSBDEstGain: from the current where the service has it, else the charging flag). The current first; the
// capacities only while charge goes in: the raw ones where the battery service has them, else (PMU iPads) the design capacity filled to the
// level shown. Read one key at a time through the level's own read (DMBattReadKey: integers only), as the rest of the battery menu reads the service.
static double DMBattEstLive(DMBattInfo b, int *gain) {
    *gain = MSBDEstGain(0, 0, b.charging);
    if (gBattFrom != kDMBattFromService) return NAN;
    io_service_t s = DMBattService(NULL);
    int rawMax = 0, rawCur = 0, amp = 0;
    BOOL cur = (DMBattReadKey(s, @"InstantAmperage", NO, &amp) && amp != 0) || DMBattReadKey(s, @"Amperage", NO, &amp);
    if (cur) *gain = MSBDEstGain(1, amp, b.charging);
    if (!cur || amp <= 0) return NAN;
    BOOL raw = DMBattReadKey(s, @"AppleRawMaxCapacity", NO, &rawMax) && rawMax > 0 && DMBattReadKey(s, @"AppleRawCurrentCapacity", NO, &rawCur) && rawCur < rawMax;   // (at its raw full with the level shown below 100: by the level)
    if (!raw) {
        if (!DMBattReadKey(s, @"DesignCapacity", NO, &rawMax) || rawMax <= 0) return NAN;
        rawCur = (int)lround(rawMax * b.percent / 100.0);
    }
    return MSBDEstLiveSecondsPerPercent(rawMax, rawCur, amp, b.percent);
}
// The target now (0: the estimate's place closed, nothing timed) and a reading fed to the watch: a whole percent toward the target is learned and kept.
static int DMBattEstTarget(DMBattInfo b, uint64_t word, int whyNow) {
    return MSBDEstTarget(gBattEstOn, b.known, b.onAC, b.percent, whyNow, MSBDBattOurHold(word), word);
}
static void DMBattEstFeed(DMBattInfo b, int target, int gain, double live) {
    if (!gBattEstOn || !gBattEstLoaded) return;
    if (MSBDEstObserve(&gBattEstTrack, &gBattEst, target > 0, gain, b.charging, live, b.percent, DMBattEstClock())) DMBattEstSave();
}
// The power sources' note (main queue; it comes as the level moves, locked too), with the reading DMBattWhyNote just made: nothing read again,
// nothing at all while off. No reason and no current read here: the level and the charging flag only (common/ChargeEstimate.h MSBDEstGain: the
// flag 0 says no charge goes in, 1 says nothing, as it reads 1 while the battery gives charge out); the job's word for its target and its hold.
static void DMBattEstSeen(DMBattInfo b) {
    if (!gBattEstOn) return;
    uint64_t word = 0;
#if MSBD_BATT_CHARGE
    if (b.known && b.onAC && DMBattChargeJob()) word = DMBattChargeWord();
#endif
    DMBattEstFeed(b, DMBattEstTarget(b, word, kMSBDWhyNone), MSBDEstGain(0, 0, b.charging), NAN);
}
// The estimate's place with the menu built (common/ChargeEstimateTarget.h MSBDEstSlotLine: the time until the target, "Calculating…", "Not Charging", or none),
// this reading fed to the watch first; the current read only while the place is open.
static int DMBattEstSlot(DMBattInfo b, int target, char *buf, size_t n) {
    if (!gBattEstOn || !gBattEstLoaded) return kMSBDEstSlotNone;
    int gain = MSBDEstGain(0, 0, b.charging);
    double live = target > 0 ? DMBattEstLive(b, &gain) : NAN;
    DMBattEstFeed(b, target, gain, live);
    return MSBDEstSlotLine(&gBattEst, &gBattEstTrack, b.percent, live, target, buf, n);
}

static NSArray *DMBattMenuItems(NSString **signatureOut) {
    NSMutableArray *items = [NSMutableArray array];
    NSMutableString *sig = [NSMutableString string];
    DMBattInfo b = DMBattNow();
    [items addObject:[[DMBattHeaderRow alloc] initWithLevel:DMBattPercentText(b)]];
    [items addObject:[[DMBattInfoRow alloc] initWithText:b.onAC ? @"Power Source: Power Adapter" : @"Power Source: Battery"]];
    [sig appendFormat:@"%d%d%d|", b.percent, b.onAC, b.known];
    BOOL job = NO; uint64_t word = 0;
#if MSBD_BATT_CHARGE
    job = DMBattChargeJob();
    word = job ? DMBattChargeWord() : 0;
    int limitPref = job ? DMBattChargeLimitPref() : kMSBDChargeLimitOff;
#endif
    // the job's line, or why iPad is not charging in its place (1.8.8.1), with or without the job; none under its hold and for 3 minutes after it
    MSBDBattWhyOurs(&gBattWhyClock, CACurrentMediaTime(), MSBDBattOurHold(word));
    MSBDBattWhyIn why = DMBattWhyRead(b);
    char line[96] = "", after[96] = "", est[96] = "";
    int whyNow = MSBDBattWhyDecide(why);
    // The time until full (1.8.9.6): at the top, right under Battery and the level, above the power source (a Mac's place for it); "Not Charging"
    // there while plugged in and not gaining (1.9.1), and then no "Charging to 80%" under it (MSBDEstJobLineStays); none while held, for a reason,
    // or at the target
    int target = DMBattEstTarget(b, word, whyNow);
    int slot = DMBattEstSlot(b, target, est, sizeof est);
    if (MSBDEstJobLineStays(slot, word) && MSBDBattMenuLine(word, b.percent, whyNow, why.watts, line, sizeof line)) [items addObject:[[DMBattInfoRow alloc] initWithText:@(line)]];
    if (MSBDBattMenuLineAfter(word, b.percent, whyNow, why.watts, after, sizeof after)) [items addObject:[[DMBattInfoRow alloc] initWithText:@(after)]];   // ("Charging Can't Be Paused" after its reason)
    [sig appendFormat:@"%d%s|%s|", job, line, after];
    if (slot != kMSBDEstSlotNone) {
        DM_FEATURE_MARK("battery-time-until-full");
        [items insertObject:[[DMBattInfoRow alloc] initWithText:@(est)] atIndex:1];   // ("1 hour 20 minutes until 100%", "45 minutes until 80%", "Calculating Time Until Full…", "Not Charging")
    }
    [sig appendFormat:@"e%s|", est];
    if (DMBattLPMHow(NULL, NULL) != kDMBattLPMNone) {
        BOOL lpm = DMBattLowPowerOn();
        [items addObject:[NSNull null]];
        [items addObject:[[DMBattSwitchRow alloc] initWithTitle:@"Low Power Mode" on:lpm onChange:^(BOOL on) { DMBattSetLowPower(on); }]];
        [sig appendFormat:@"l%d|", lpm];
    }
    // our battery settings: Charge Limit and Charge to Full Now where the job is installed, Sleep Guard's state
    [items addObject:[NSNull null]];
#if MSBD_BATT_CHARGE
    if (job) {
        char value[32]; MSBDBattChargeLimitValue(word, limitPref, value, sizeof value);
        [items addObject:[[DMBattValueRow alloc] initWithTitle:@"Charge Limit" value:@(value) handler:DMCloseThen(^{ DMBattOpenSettings(@MSBD_BH_CHARGING_GROUP, @"battery settings (charge limit)"); })]];
        BOOL full = MSBDChargeOffersFullNow(word, limitPref);
        if (full) [items addObject:[[DMRow alloc] initWithTitle:@"Charge to Full Now" enabled:YES handler:DMCloseThen(^{
            notify_post(MSBD_CHARGE_FULL_NOW);   // (the job charges to 100 % until the cable comes out, as Settings' button asks)
            DMLog(@"[battmenu] Charge to Full Now asked from the menu");
        })]];
        [sig appendFormat:@"c%s%d|", value, full];
    }
#endif
    BOOL guardOn = DMBattSleepGuardOn();
    [items addObject:[[DMBattValueRow alloc] initWithTitle:@"Sleep Guard" value:guardOn ? @"On" : @"Off" handler:DMCloseThen(^{ DMBattOpenSettings(@MSBD_BH_BATTERY_USE_GROUP, @"battery settings (sleep guard)"); })]];
    NSString *cant = DMBattCantSleep();
    if (cant) [items addObject:[[DMBattValueRow alloc] initWithTitle:@"iPad Can't Sleep" value:cant handler:DMCloseThen(^{ DMBattOpenSettings(@MSBD_BH_BATTERY_USE_GROUP, @"battery settings (can't sleep)"); })]];
    [sig appendFormat:@"g%d%@|", guardOn, cant ?: @"-"];
    [items addObject:[NSNull null]];
    [items addObject:[[DMRow alloc] initWithTitle:@"Battery Settings…" enabled:YES handler:DMCloseThen(^{ DMBattOpenSettings(nil, @"battery settings"); })]];
    if (signatureOut) *signatureOut = sig;
    return items;
}
static void DMBattLogMenu(NSString *what, NSArray *items) {
#if DEBUG
    NSMutableArray *rows = [NSMutableArray array];
    for (id it in items) {
        if (it == [NSNull null]) { [rows addObject:@"--"]; continue; }
        if ([it isKindOfClass:[DMBattSwitchRow class]]) { [rows addObject:[NSString stringWithFormat:@"%@ [%@]", ((DMBattSwitchRow *)it).label.text, ((DMBattSwitchRow *)it).toggle.on ? @"on" : @"off"]]; continue; }
        DMRow *r = it;
        [rows addObject:r.hint.length ? [NSString stringWithFormat:@"%@ = %@", r.label.text, r.hint] : r.label.text];
    }
    MSBDBattWhyIn w = gBattWhyLast;   // (why it is not charging, from what was read: -1 unknown)
    DMLog([NSString stringWithFormat:@"[battmenu] menu %@: %@ (not charging: %s%@; on the adapter %d, charging %d, %@ mA, full %d, %d %%, connected %d / %d, %d W, reasons %@ / %lld, %@ C, %@, iPadOS's optimized charging %d, ours %d, not charging for %.0f s, the battery giving 100 mA or more for %.0f s)",
           what, [rows componentsJoinedByString:@" | "], MSBDBattWhyName(MSBDBattWhyDecide(w)), gBattFakeWhyOn ? @" (test readings)" : @"", w.onAdapter, w.charging, w.ampKnown ? (id)@(w.amp) : @"-", w.full, w.soc, w.ext, w.raw,
           w.watts, w.ncrKnown ? [NSString stringWithFormat:@"0x%llx", w.ncr] : @"-", w.inhibit, w.tempKnown ? [NSString stringWithFormat:@"%.2f", w.tempCC / 100.0] : @"-", w.pmu ? @"PMU" : @"SMC",
           w.obc, w.ourHold, w.notChargingFor, w.drainingFor]);
#endif
}
// The open menu is rebuilt in place when what it shows changes (the level, the source, Low Power Mode, the job, the guard: at most once per 0.3 s).
static void DMBattRebuildOpenMenu(void) {
    UIView *old = gBattPanel;
    if (!old.window || !old.superview) return;
    NSString *sig = nil;
    NSArray *items = DMBattMenuItems(&sig);
    if ([sig isEqualToString:gBattMenuSignature]) return;
    gBattMenuSignature = sig;
    UIView *panel = DMMakePanelLike(items, old);   // (fitted to the room the open one had: StatusBar.x DMMakeFitPanel)
    CGRect f = panel.frame; f.origin = old.frame.origin;
    if ([UIApplication sharedApplication].userInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft) f.origin.x = CGRectGetMaxX(old.frame) - f.size.width;   // (hung from its right edge then: that edge stays)
    panel.frame = f;
    panel.accessibilityLabel = old.accessibilityLabel; panel.accessibilityContainerType = old.accessibilityContainerType;   // (still the "Battery menu" group)
    [old.superview insertSubview:panel aboveSubview:old];
    [old removeFromSuperview];
    gBattPanel = panel;
    DMBattLogMenu(@"updated", items);
}
static BOOL gBattRebuildPending = NO;
static void DMBattMenuChanged(void) {
    if (!gBattPanel || gBattRebuildPending) return;
    gBattRebuildPending = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ gBattRebuildPending = NO; DMBattRebuildOpenMenu(); });
}
static void DMBattMenuGone(NSString *why) {
    if (!gBattPanel && !gBattTimer) return;
    gBattPanel = nil;
    [gBattTimer invalidate]; gBattTimer = nil;
    DMLog([NSString stringWithFormat:@"[battmenu] menu %@", why]);
}
static void DMOpenBatteryMenu(UIButton *btn) {
    if (DMTitleTapWithMenuOpen(btn)) return;
    DM_FEATURE_MARK("battery-menu");
    NSString *sig = nil;
    NSArray *items = DMBattMenuItems(&sig);
    DMPresentMenu(btn, kBattMenuLabelKey, kBattMenuPillKey, items);
    UIView *panel = gOverlay.subviews.lastObject;
    if (!gOverlay || !panel) return;   // (not opened: the Lock Screen, Guided Access)
    gBattPanel = panel;
    gBattMenuSignature = sig;
    [gBattTimer invalidate];
    gBattTimer = [NSTimer scheduledTimerWithTimeInterval:3.0 repeats:YES block:^(NSTimer *t) { if (!gBattPanel) { [t invalidate]; if (gBattTimer == t) gBattTimer = nil; return; } DMBattMenuChanged(); }];
    DMGateTimer(gBattTimer);   // (with the screen off it waits: every menu closes then anyway)
    DMBattLogMenu(@"opened", items);
}

// ---- the battery's button in a bar copy ----
// The battery item's views, as the bar's own regions list them (each region's display items, each with its item and its view -- 15/16 UIKit's,
// 17+ SystemStatusUI's, the same calls): the glyph and the percentage come together, and a Bluetooth device's battery (another item) is not
// taken. Where a bar lists nothing that way: the battery glyph alone (_UIBatteryView's family) in the status icons' region. Shown views only.
static Class DMBattItemClass(void) { return objc_getClass(DMSBUseSTUI() ? "STUIStatusBarBatteryItem" : "_UIStatusBarBatteryItem"); }
static BOOL DMBattViewShown(UIView *v, UIView *fg) {
    if (v.bounds.size.width < 1.0 || ![v isDescendantOfView:fg]) return NO;
    for (UIView *x = v; x && x != fg; x = x.superview) if (x.hidden || x.alpha < 0.05) return NO;
    return YES;
}
static NSArray<UIView *> *DMBattItemViews(UIView *fg) {
    static SEL sRegions, sItems, sItem, sView;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ sRegions = NSSelectorFromString(@"regions"); sItems = NSSelectorFromString(@"displayItems"); sItem = NSSelectorFromString(@"item"); sView = NSSelectorFromString(@"view"); });
    NSMutableArray<UIView *> *views = [NSMutableArray array];
    UIView *bar = fg.superview;
    Class ic = DMBattItemClass();
    id regions = ic && [bar respondsToSelector:sRegions] ? ((id (*)(id, SEL))objc_msgSend)(bar, sRegions) : nil;
    if ([regions isKindOfClass:[NSDictionary class]]) for (id r in [(NSDictionary *)regions allValues]) {
        id list = [r respondsToSelector:sItems] ? ((id (*)(id, SEL))objc_msgSend)(r, sItems) : nil;
        if (![list conformsToProtocol:@protocol(NSFastEnumeration)]) continue;
        for (id di in list) {
            id it = [di respondsToSelector:sItem] ? ((id (*)(id, SEL))objc_msgSend)(di, sItem) : nil;
            if (![it isKindOfClass:ic]) continue;
            id v = [di respondsToSelector:sView] ? ((id (*)(id, SEL))objc_msgSend)(di, sView) : nil;
            if ([v isKindOfClass:[UIView class]] && DMBattViewShown(v, fg)) [views addObject:v];
        }
    }
    if (views.count) return views;
    Class glyph = objc_getClass("_UIBatteryView");
    NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithArray:DMTrailingContainer(fg).subviews ?: @[]];
    for (NSUInteger i = 0; i < todo.count && i < 64; i++) {
        UIView *v = todo[i];
        if (glyph && [v isKindOfClass:glyph]) { if (DMBattViewShown(v, fg)) [views addObject:v]; continue; }
        [todo addObjectsFromArray:v.subviews];
    }
    return views;
}
static CGRect DMBattItemRect(UIView *fg, NSArray<UIView *> *views) {
    CGRect u = CGRectNull;
    for (UIView *v in views) u = CGRectUnion(u, [v convertRect:v.bounds toView:fg]);   // (the status icons' shift included)
    return u;
}
// iOS's battery views under our button are not read a second time by VoiceOver (as the clock's: StatusBar.x, kClockButtonKey): their own setting
// is kept on each and given back when the button goes.
static void DMBattCoverAX(UIView *fg, NSArray<UIView *> *views, BOOL cover) {
    static const void *kCoveredKey = &kCoveredKey;
    NSHashTable<UIView *> *was = objc_getAssociatedObject(fg, kCoveredKey);
    for (UIView *v in was.allObjects) {
        if (cover && [views containsObject:v]) continue;
        NSNumber *own = objc_getAssociatedObject(v, kBattAXWasKey);
        if (own) v.isAccessibilityElement = own.boolValue;
        objc_setAssociatedObject(v, kBattAXWasKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [was removeObject:v];
    }
    if (!cover) return;
    if (!was) { was = [NSHashTable weakObjectsHashTable]; objc_setAssociatedObject(fg, kCoveredKey, was, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    for (UIView *v in views) {
        if ([was containsObject:v]) continue;
        objc_setAssociatedObject(v, kBattAXWasKey, @(v.isAccessibilityElement), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        v.isAccessibilityElement = NO;
        [was addObject:v];
    }
}
// Places the battery's button over iOS's battery item in a status bar copy (Battery Menu on; hidden otherwise, the bar then exactly as before).
// `left`: where the status icons start (leading coordinates, DMBarRTL); our Wi-Fi icon's button ends 2 pt (x k) before it. The full bar's height,
// as our other icons' buttons; 4 pt (x k) past the item at each side (common/BatteryMenu.h MSBDBattButtonSpan).
// ---- the battery percentage inside the icon (Settings > Status Bar, 1.8.4.2; off by default; the rules: common/BatteryInside.h) ------------------
// Our number on top of the battery view, on every iPadOS: iPadOS's own showsPercentage drew nothing on the static battery view of 17.5.1 and 18.5, and on 16.7.7 the bar's own
// update took it back after a Low Power Mode change or a respring (device pass, 9 Nov). Read at each bar layout and when the power state changes. The inline charging bolt, which sits
// where the number goes, is switched off while the number shows wherever the view has that switch; where it hasn't, the bolt wins while charging.
// Two-tone, split exactly at the fill's edge, as iPadOS draws its own number in the icon (1.8.7.4 round 2, KT 14 Nov: one colour for all of it
// left part of the number unreadable at most levels): two copies of the number, the same font, text and frame so their glyphs fall on the same
// pixels, the one on top masked to the fill's rect as the battery view draws it now (its own fill layer) and the other to the rest; their
// colours: common/BatteryInside.h MSBDBattInsideInksFor, from the icon's colour and the fill's as iPadOS draws it (red, green, yellow).
static BOOL gBattInsideOn = NO;
static const void *kBattInsideLabelKey = &kBattInsideLabelKey, *kBattInsideBoltKey = &kBattInsideBoltKey, *kBattInsideFillLabelKey = &kBattInsideFillLabelKey, *kBattInsideToldKey = &kBattInsideToldKey, *kBattInsideStateKey = &kBattInsideStateKey, *kBattInsideGlyphKey = &kBattInsideGlyphKey;
typedef struct { double w, h; int percent; BOOL bolt, split, restDark, fillDark, hasFill; MSBDBattInsideBox part; } DMBattInsideApplied;
static CFTimeInterval gBattInsideReadAt = -100;   // (set back by the power state's changes, DMBattInsideApplyPref)
static DMBattInfo DMBattInsideNow(void) {   // (a bar is laid out often: asked once every 5 s, or when the power state says so)
    static DMBattInfo cached;
    CFTimeInterval now = CACurrentMediaTime();
    if (now - gBattInsideReadAt > 5.0) { cached = DMBattNow(); gBattInsideReadAt = now; }
    return cached;
}
static UILabel *DMBattInsideLabel(UIView *v) {   // (one copy of the number, masked to its side of the fill's edge: DMBattInsideOne)
    UILabel *label = [UILabel new]; label.textAlignment = NSTextAlignmentCenter; label.adjustsFontSizeToFitWidth = YES; label.minimumScaleFactor = 0.7; label.baselineAdjustment = UIBaselineAdjustmentAlignCenters;
    label.userInteractionEnabled = NO; label.isAccessibilityElement = NO;
    [v addSubview:label];
    return label;
}
static CGPathRef DMBattInsideBoltPath(CGRect r) {   // (a sharp charging bolt beside the number inside r: top slant, middle step, bottom point)
    CGMutablePathRef p = CGPathCreateMutable();
    CGFloat x = r.origin.x, y = r.origin.y, w = r.size.width, h = r.size.height;
    CGPathMoveToPoint(p, NULL, x + w * 0.58, y);
    CGPathAddLineToPoint(p, NULL, x + w * 0.04, y + h * 0.54);
    CGPathAddLineToPoint(p, NULL, x + w * 0.46, y + h * 0.54);
    CGPathAddLineToPoint(p, NULL, x + w * 0.40, y + h);
    CGPathAddLineToPoint(p, NULL, x + w * 0.96, y + h * 0.46);
    CGPathAddLineToPoint(p, NULL, x + w * 0.54, y + h * 0.46);
    CGPathCloseSubpath(p);
    return p;
}
static void DMBattInsideBolt(UILabel *label, CGPathRef path, UIColor *colour) {   // (drawn inside each copy's layer so its fill/empty mask splits the bolt too)
    CAShapeLayer *s = objc_getAssociatedObject(label, kBattInsideGlyphKey);
    if (!path) { if (s) s.hidden = YES; return; }
    if (!s) {
        s = [CAShapeLayer layer];
        objc_setAssociatedObject(label, kBattInsideGlyphKey, s, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [label.layer addSublayer:s];
    }
    s.frame = label.layer.bounds;
    s.path = path;
    s.fillColor = colour.CGColor;
    s.hidden = NO;
}
static CAShapeLayer *DMBattInsideSide(UILabel *label, CGPathRef path) {   // (its mask: the fill's rect, or the rest -- the label's bounds less that rect; nil when unsplit)
    if (!path) { if (label.layer.mask) label.layer.mask = nil; return nil; }
    CAShapeLayer *m = (CAShapeLayer *)label.layer.mask;
    if (![m isKindOfClass:[CAShapeLayer class]]) { m = [CAShapeLayer layer]; m.fillRule = kCAFillRuleEvenOdd; label.layer.mask = m; }
    m.frame = label.layer.bounds; m.path = path;
    return m;
}
// iPadOS's fill of this battery as drawn now (_UIBatteryView's -fillLayer, both kinds: the shape layers' and the static battery's image; its frame
// is the body's inner left .. inner left + inner width x the level), its types read and in this battery's own layers; nil where it isn't.
static CALayer *DMBattInsideFillLayer(UIView *v) {
    if (!DMBattTypes(v, @"fillLayer", "@16@0:8")) return nil;
    CALayer *fill = ((CALayer *(*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"fillLayer"));
    if (![fill isKindOfClass:[CALayer class]]) return nil;
    for (CALayer *l = fill.superlayer; l; l = l.superlayer) if (l == v.layer) return fill;
    return nil;
}
static void DMBattInsideRGBA(UIColor *c, UITraitCollection *traits, double rgba[4]) {   // (a colour as drawn in this battery: for its traits; none: white)
    CGFloat r = 1, g = 1, b = 1, a = 1, w = 1;
    UIColor *k = c && traits ? [c resolvedColorWithTraitCollection:traits] : c;
    if (![k getRed:&r green:&g blue:&b alpha:&a] && [k getWhite:&w alpha:&a]) r = g = b = w;
    rgba[0] = r; rgba[1] = g; rgba[2] = b; rgba[3] = a;
}
__attribute__((noinline)) static void DMBattInsideOne(UIView *v, BOOL shown, DMBattInfo b) {
    static NSString *const boltSet = @"setShowsInlineChargingIndicator:", *const boltGet = @"showsInlineChargingIndicator";
    UILabel *label = objc_getAssociatedObject(v, kBattInsideLabelKey), *onFill = objc_getAssociatedObject(v, kBattInsideFillLabelKey);
    BOOL canHideBolt = DMBattTypes(v, boltSet, "v20@0:8B16") && DMBattTypes(v, boltGet, "B16@0:8");
    BOOL show = b.known && MSBDBattInsideShows(shown, 0, 0, 1, b.charging && !canHideBolt);
    if (canHideBolt) {   // (the bolt back as it was once the number goes; off while it shows, again at each read: the bar's own updates may put it back)
        NSNumber *was = objc_getAssociatedObject(v, kBattInsideBoltKey);
        BOOL now = ((BOOL (*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(boltGet));
        if (show && now) { if (!was) objc_setAssociatedObject(v, kBattInsideBoltKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC); ((void (*)(id, SEL, BOOL))objc_msgSend)(v, NSSelectorFromString(boltSet), NO); }
        else if (!show && was) { objc_setAssociatedObject(v, kBattInsideBoltKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); ((void (*)(id, SEL, BOOL))objc_msgSend)(v, NSSelectorFromString(boltSet), YES); }
    }
    if (!show) { label.hidden = YES; onFill.hidden = YES; return; }
    if (!label || !onFill) {
        [label removeFromSuperview];
        objc_setAssociatedObject(v, kBattInsideStateKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        label = DMBattInsideLabel(v); onFill = DMBattInsideLabel(v);   // (the copy over the fill on top)
        objc_setAssociatedObject(v, kBattInsideLabelKey, label, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(v, kBattInsideFillLabelKey, onFill, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMLog([NSString stringWithFormat:@"[battinside] %@: our number on top of it", NSStringFromClass([v class])]);
    }
    CGSize size = v.bounds.size;
    double level = b.percent / 100.0;
    BOOL bolt = canHideBolt && (DMBattTypes(v, @"chargingState", "q16@0:8")
        ? (((long long (*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"chargingState")) != 0) : b.charging);
    char text[8]; MSBDBattInsideText(level, text, sizeof text);
    NSString *number = [NSString stringWithUTF8String:text];
    double bodyW = size.width * MSBD_BATT_INSIDE_BODY_SHARE, baseFontSize = MAX(6.0, size.height * MSBD_BATT_INSIDE_FONT_SHARE);
    UIFont *font = [UIFont systemFontOfSize:baseFontSize weight:UIFontWeightBold];
    MSBDBattInsideBoltLayout boltBox = { 1, 0, 0, 0, 0, 0, 0 };
    CGFloat shiftX = 0, boltInLabelX = 0;
    if (bolt && bodyW > 0 && size.height > 0) {
        CGFloat rawW = [number sizeWithAttributes:@{ NSFontAttributeName: font }].width;
        boltBox = MSBDBattInsideBoltPlace(bodyW, size.height, rawW);
        if (boltBox.scale < 0.9999) font = [UIFont systemFontOfSize:MAX(5.0, baseFontSize * boltBox.scale) weight:UIFontWeightBold];
        CGFloat stw = [number sizeWithAttributes:@{ NSFontAttributeName: font }].width;
        shiftX = -(CGFloat)((boltBox.gap + boltBox.boltW) / 2.0);
        boltInLabelX = (CGFloat)(bodyW / 2.0 + stw / 2.0 + boltBox.gap);
    }
    UIColor *icon = DMBattTypes(v, @"fillColor", "@16@0:8") ? ((UIColor *(*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"fillColor")) : v.tintColor;
    UIColor *fillColour = DMBattTypes(v, @"_batteryFillColor", "@16@0:8") ? ((UIColor *(*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"_batteryFillColor")) : nil;   // (the fill's, as iPadOS draws it)
    double ic[4], fc[4];
    DMBattInsideRGBA(icon, v.traitCollection, ic); DMBattInsideRGBA(fillColour ?: icon, v.traitCollection, fc);
    MSBDBattInsideInks inks = MSBDBattInsideInksFor(ic[0], ic[1], ic[2], fc[0], fc[1], fc[2], fc[3]);
    CGRect frame = CGRectMake(shiftX, 0, bodyW, size.height);
    // the fill's rect in the number's coordinates (right to left too: the battery draws its fill from the right there), its corners as the battery
    // rounds them (on the static battery they are drawn into its image, not set on the layer)
    CALayer *fill = DMBattInsideFillLayer(v);
    MSBDBattInsideBox part = { 0, 0, 0, 0, 0 };
    if (fill && !fill.hidden) {
        if (!CGRectEqualToRect(label.frame, frame)) label.frame = frame;
        CGRect r = [label.layer convertRect:fill.bounds fromLayer:fill], own = CGRectZero;
        double radius = fill.cornerRadius;
        if (DMBattTypes(v, @"_fillLayerFrame:cornerRadius:", "v32@0:8^{CGRect={CGPoint=dd}{CGSize=dd}}16^d24")) ((void (*)(id, SEL, CGRect *, double *))objc_msgSend)(v, NSSelectorFromString(@"_fillLayerFrame:cornerRadius:"), &own, &radius);
        part = MSBDBattInsideFillPart((MSBDBattInsideBox){ r.origin.x, r.origin.y, r.size.width, r.size.height, radius }, frame.size.width, frame.size.height);
    }
    BOOL split = part.w > 0, restDark = fill ? inks.emptyDark : MSBDBattInsideOneInk(level, inks);   // (no fill to read: one colour, by the level)
    DMBattInsideApplied cur = { size.width, size.height, b.percent, bolt, split, restDark, (BOOL)inks.fillDark, fill != nil, part };
    NSValue *prevVal = objc_getAssociatedObject(v, kBattInsideStateKey);
    DMBattInsideApplied prev;
    BOOL same = NO;
    if (prevVal && strcmp(prevVal.objCType, @encode(DMBattInsideApplied)) == 0) {
        [prevVal getValue:&prev];
        same = prev.percent == cur.percent && prev.bolt == cur.bolt && prev.split == cur.split && prev.restDark == cur.restDark && prev.fillDark == cur.fillDark && prev.hasFill == cur.hasFill
            && fabs(prev.w - cur.w) < 1e-4 && fabs(prev.h - cur.h) < 1e-4
            && (!cur.split || (fabs(prev.part.x - cur.part.x) < 1e-4 && fabs(prev.part.y - cur.part.y) < 1e-4 && fabs(prev.part.w - cur.part.w) < 1e-4 && fabs(prev.part.h - cur.part.h) < 1e-4 && fabs(prev.part.r - cur.part.r) < 1e-4))
            && !label.hidden && onFill.hidden == !split && (!split || (label.layer.mask != nil && onFill.layer.mask != nil));
    }
    if (!same) {
        for (UILabel *l in @[label, onFill]) { l.font = font; l.text = number; l.frame = frame; }
        label.textColor = restDark ? [UIColor blackColor] : [UIColor whiteColor];
        onFill.textColor = inks.fillDark ? [UIColor blackColor] : [UIColor whiteColor];
        CGPathRef boltPath = bolt && boltBox.boltW > 0 ? DMBattInsideBoltPath(CGRectMake(boltInLabelX, (CGFloat)boltBox.boltY, (CGFloat)boltBox.boltW, (CGFloat)boltBox.boltH)) : NULL;
        CGPathRef over = split ? CGPathCreateWithRoundedRect(CGRectMake(part.x, part.y, part.w, part.h), part.r, part.r, NULL) : NULL;
        CGMutablePathRef rest = split ? CGPathCreateMutable() : NULL;
        if (rest) {
            CGPathAddRect(rest, NULL, CGRectMake(0, 0, frame.size.width, frame.size.height));
            CGPathAddPath(rest, NULL, over);   // (even-odd: the fill's rect left out)
        }
        [CATransaction begin]; [CATransaction setDisableActions:YES];   // (the masks are layers of their own: no animation of theirs)
        DMBattInsideSide(label, rest); DMBattInsideSide(onFill, over);
        DMBattInsideBolt(label, boltPath, label.textColor); DMBattInsideBolt(onFill, boltPath, onFill.textColor);
        [CATransaction commit];
        if (boltPath) CGPathRelease(boltPath);
        if (rest) CGPathRelease(rest);
        if (over) CGPathRelease(over);
        label.hidden = NO; onFill.hidden = !split;
        objc_setAssociatedObject(v, kBattInsideStateKey, [NSValue valueWithBytes:&cur objCType:@encode(DMBattInsideApplied)], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    int told = (fill ? 1 : 0) | (split ? 2 : 0) | (inks.fillDark ? 4 : 0) | (restDark ? 8 : 0) | (bolt ? 16 : 0);   // (each change of how it is drawn, once)
    NSNumber *was = objc_getAssociatedObject(v, kBattInsideToldKey);
    if (was && was.intValue == told) return;
    objc_setAssociatedObject(v, kBattInsideToldKey, @(told), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!fill) DMLog([NSString stringWithFormat:@"[battinside] %@ at %d %%%@: no fill layer as read (-fillLayer %s): the number in one colour, %@", NSStringFromClass([v class]), b.percent, bolt ? @" (bolt)" : @"", DMBattTypesOf(v, @"fillLayer"), restDark ? @"black" : @"white"]);
    else DMLog([NSString stringWithFormat:@"[battinside] %@ at %d %%%@: %@ over the fill (%.2f %.2f %.2f), %@ over the rest, split at %.1f of %.1f pt", NSStringFromClass([v class]), b.percent, bolt ? @" (bolt)" : @"",
                inks.fillDark ? @"black" : @"white", fc[0], fc[1], fc[2], inks.emptyDark ? @"black" : @"white", split ? part.x + part.w : 0.0, frame.size.width]);
}
// One switch (1.8.7.4 round 2, KT 14 Nov: "currently I have to toggle it on first and then turn off the battery percentage in the battery
// settings"): while it is on, iPadOS's own number beside the icon (Settings > Battery > Battery Percentage, and the one Low Power Mode shows) is
// left out of our bars and ours is inside the icon whatever iPadOS's setting says (common/BatteryInside.h MSBDBattInsideOwnLeftOut). At its
// source, as iOS's own Wi-Fi item is (StatusBar.x DMHideStockWiFi): at every data update a bar asks each item whether each of its display items
// may show (-canEnableDisplayItem:fromData:; the display item's state takes its data enability from the answer), and for the battery item's
// percentage (+percentDisplayIdentifier) in a bar of ours the answer is no, so the bar lays the battery out alone and the items beside it close
// up, with no gap. The battery item does not answer that itself (its methods as read in 15.5's and 16.4's UIKit and 17.6.1's and 18.2's
// SystemStatusUI: its superclass answers, from its data entries; the 17.6.1 and 18.2 code shows its own -applyUpdate:toDisplayItem: only ever
// turning the percentage off, when iPadOS's setting is off), so the method is added to it, calling the superclass's, as for the Wi-Fi item. Added the first time the switch is on; iPadOS's setting is never written. A change of the
// switch asks our bars again at once (DMStockVPNRecheck): switched off, the item's own answer stands again and the number beside the icon is
// back exactly as iPadOS's setting says. Our bars: dressed (kLogoKey), being set up (kHoldKey) -- as for iOS's VPN badge and Wi-Fi item -- and
// laid out the Lock Screen's way while that is their layout (StatusBar.x kNoClockLayoutKey: a copy that comes up on the Lock Screen, after a
// respring, never has the clock layout until an unlock; held while iPadOS fills it, it had iPadOS's number left out and no layout of ours put our
// number in) -- the copies the hold itself takes for ours (released as ours by their layout pass). Not a copy laid out without its clock while
// unlocked (one still being built, held, ours only while held: Control Center's header copy with iPadOS's own Control Center) nor one the hold
// gave up on (left to iOS from now on, DMBattInsideLeftToIOS). Kill switch /tmp/msb-stockbattpercent.
static BOOL gBattInsideOwnHook = NO;   // (the method went on: our bars leave iPadOS's number out while the switch is on)
static Class gBattInsideOwnItem = Nil;   // (the battery item's class it went on)
static id gBattInsideOwnID = nil;   // (that class's +percentDisplayIdentifier)
static BOOL DMBattInsideOwnCan(void) { return gBattInsideOwnHook && !DMTestFlag("/tmp/msb-stockbattpercent"); }   // (the bar's rule and the item's answer alike)
static BOOL DMBattInsideBarOurs(UIView *fg) {   // (a bar of ours: dressed, being set up, or laid out the Lock Screen's way now)
    return objc_getAssociatedObject(fg, kLogoKey) || [objc_getAssociatedObject(fg, kHoldKey) boolValue] || objc_getAssociatedObject(fg, kNoClockLayoutKey);
}
static BOOL DMBattInsideOwnOut(id item, id displayItem) {   // (iPadOS's number beside the icon: left out of this item's bar now)
    if (!gBattInsideOn || !DMBattInsideOwnCan()) return NO;
    id ident = DMBattTypes(displayItem, @"identifier", "@16@0:8") ? ((id (*)(id, SEL))objc_msgSend)(displayItem, NSSelectorFromString(@"identifier")) : nil;
    if (!ident || !(ident == gBattInsideOwnID || [ident isEqual:gBattInsideOwnID])) return NO;
    UIView *fg = DMCall(DMCall(item, @"statusBar"), @"foregroundView");
    return [fg isKindOfClass:[UIView class]] && MSBDBattInsideOwnLeftOut(gBattInsideOn, DMBattInsideOwnCan(), DMBattInsideBarOurs(fg));
}
static BOOL DMBattInsideCanEnable(id self, SEL _cmd, id displayItem, id data) {
    if (DMBattInsideOwnOut(self, displayItem)) return NO;
    BOOL (*orig)(id, SEL, id, id) = (BOOL (*)(id, SEL, id, id))class_getMethodImplementation(class_getSuperclass(gBattInsideOwnItem), _cmd);
    return orig ? orig(self, _cmd, displayItem, data) : YES;
}
static void DMBattInsideOwnHookInit(void) {   // (the first time the switch is on)
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class c = DMBattItemClass();
    SEL sel = NSSelectorFromString(@"canEnableDisplayItem:fromData:");
    Method m = c ? class_getInstanceMethod(c, sel) : NULL;
    id ident = c && DMBattTypes(c, @"percentDisplayIdentifier", "@16@0:8") ? ((id (*)(id, SEL))objc_msgSend)(c, NSSelectorFromString(@"percentDisplayIdentifier")) : nil;
    BOOL asRead = m && ident && !strcmp(method_getTypeEncoding(m) ?: "", "B32@0:8@16@24");
    if (asRead) { gBattInsideOwnItem = c; gBattInsideOwnID = ident; }   // (before the method goes on: it reads them)
    if (!asRead || !class_addMethod(c, sel, (IMP)DMBattInsideCanEnable, method_getTypeEncoding(m))) {   // (not added where the class answers it itself)
        DMLog([NSString stringWithFormat:@"[battinside] %s: -canEnableDisplayItem:fromData: %s, +percentDisplayIdentifier %s, not added: iPadOS's own number stays beside the icon where its setting is on, and ours is not shown there",
               c ? class_getName(c) : "no battery item", m ? (method_getTypeEncoding(m) ?: "?") : "none", ident ? "read" : "none"]);
        return;
    }
    gBattInsideOwnHook = YES;
    DMLog([NSString stringWithFormat:@"[battinside] iPadOS's own number beside the icon is left out of our bars while the switch is on (%s -canEnableDisplayItem:fromData: added)", class_getName(c)]);
}
static void DMBattInsideOwnAskAgain(void) {   // (the switch changed: our bars' items asked again now -- iPadOS's number beside the icon out, or back)
    if (!gBattInsideOwnHook) return;   // (a held copy is asked again at its release: DMReleaseStatusBarCopy)
    for (UIView *fg in gAllBarCopies.allObjects) {
        if (!objc_getAssociatedObject(fg, kLogoKey) && !objc_getAssociatedObject(fg, kNoClockLayoutKey)) continue;
        DMStockVPNRecheck(fg);
        [fg setNeedsLayout];
    }
}
__attribute__((noinline)) static void DMBattInsideBar(UIView *fg);
// Our layout of a copy without its clock (StatusBar.x -dm_layoutLogoBody, after its record kNoClockLayoutKey: the Lock Screen's way, or a copy
// still being built): our number goes in the icon at this layout (DMBattInsideBar; the full layout places it at its own pass). Whether the bar is
// ours comes from that record with the rest (DMBattInsideBarOurs); one that this layout made ours, or not ours, without a hold to release (a copy
// the hold gave up on, laid out on the Lock Screen) has its items asked again after this layout -- iPadOS's number beside the icon out, or back
// -- and the number follows.
__attribute__((noinline)) static void DMBattInsideLockLayout(UIView *fg, BOOL wasOurs) {
    if (DMBattInsideBarOurs(fg) != wasOurs && gBattInsideOn && DMBattInsideOwnCan()) {
        __weak UIView *weakFg = fg;
        dispatch_async(dispatch_get_main_queue(), ^{ UIView *f = weakFg; if (f) { DMStockVPNRecheck(f); DMBattInsideBar(f); } });
    }
    DMBattInsideBar(fg);
}
__attribute__((noinline)) static void DMBattInsideBar(UIView *fg) {
    static BOOL everOn = NO;
    if (gBattInsideOn) everOn = YES;
    if (!everOn) return;   // (never switched on since this start: nothing of ours is on any battery)
    NSArray<UIView *> *views = DMBattItemViews(fg);
    BOOL iosOwn = NO;
    for (UIView *v in views) if ([v isKindOfClass:[UILabel class]]) iosOwn = YES;
    DMBattInfo b = DMBattInsideNow();
    BOOL shown = MSBDBattInsideShows(gBattInsideOn, iosOwn, MSBDBattInsideOwnLeftOut(gBattInsideOn, DMBattInsideOwnCan(), DMBattInsideBarOurs(fg)), 0, b.charging);
    for (UIView *v in views) if (![v isKindOfClass:[UILabel class]]) DMBattInsideOne(v, shown, b);
}
static void DMBattInsideEveryBar(void) {
    for (NSHashTable *copies in @[gCopies ?: [NSHashTable weakObjectsHashTable], gAllBarCopies ?: [NSHashTable weakObjectsHashTable]]) for (UIView *fg in copies.allObjects) DMBattInsideBar(fg);
}
// The hold gave up on this copy (StatusBar.x DMHoldSafetyCheck: left to iOS from now on): no longer ours (no hold, no record of our layouts), so
// iPadOS's number beside the icon is back where its setting is on -- the release asks the items again (DMReleaseStatusBarCopy, queued first) --
// and our number in the icon follows after that, as in any bar not ours: then, and at the layout that places iPadOS's number.
static void DMBattInsideLeftToIOS(UIView *fg) {
    if (!gBattInsideOwnHook) return;   // (iPadOS's number never left out of a bar: nothing to follow)
    __weak UIView *weakFg = fg;
    dispatch_async(dispatch_get_main_queue(), ^{ UIView *f = weakFg; if (!f) return; DMBattInsideBar(f); [f setNeedsLayout]; });
}
// Our number shown in a battery of this bar while the switch leaves iPadOS's out (StatusBar.x DMCopyHasStockText: it stands for the battery
// percentage, iPadOS's text item that a copy being set up no longer has -- the only one of a copy without its time, the Lock Screen's or Control
// Center's header copy -- so the hold still sees that iPadOS has filled the copy).
static BOOL DMBattInsideNumberIn(UIView *fg) {
    if (!gBattInsideOn || !DMBattInsideOwnCan()) return NO;
    for (UIView *v in DMBattItemViews(fg)) {
        UILabel *l = objc_getAssociatedObject(v, kBattInsideLabelKey);
        if (l && !l.hidden && l.superview == v && l.text.length) return YES;
    }
    return NO;
}
// The power state changed (the level, charging, Low Power Mode): every bar's number now, and once more 1 s later. iPadOS's bars take the same
// change from SpringBoard and redraw their batteries (the fill's width and colour) on their own, with no layout of a bar, and that may come after
// us: the number's split and colours follow the fill then (a level change: the fill's edge moves; Low Power Mode on a light bar: the fill turns
// from black to yellow, the number over it from white to black).
static void DMBattInsidePowerChanged(void) {
    gBattInsideReadAt = -100; DMBattInsideEveryBar();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ gBattInsideReadAt = -100; DMBattInsideEveryBar(); });
}
static void DMBattInsideApplyPref(BOOL on) {
    static BOOL first = YES, observing = NO;
    if (on == gBattInsideOn && !first) return;
    BOOL logIt = !first || on;
    first = NO; gBattInsideOn = on;
    if (logIt) DMLog([NSString stringWithFormat:@"[battinside] Battery Percentage in Icon %@", on ? @"on" : @"off"]);
    if (on) DMBattInsideOwnHookInit();
    if (on && !observing) {
        observing = YES;
        int t = 0;
        notify_register_dispatch("com.apple.system.powersources", &t, dispatch_get_main_queue(), ^(int tok) { DMBattInsidePowerChanged(); });
        [[NSNotificationCenter defaultCenter] addObserverForName:NSProcessInfoPowerStateDidChangeNotification object:nil queue:nil usingBlock:^(NSNotification *note) { dispatch_async(dispatch_get_main_queue(), ^{ DMBattInsidePowerChanged(); }); }];
    }
    dispatch_async(dispatch_get_main_queue(), ^{ DMBattInsideOwnAskAgain(); DMBattInsideEveryBar(); });
}

// ---- the battery glyph during a charge hold (1.8.6; the rule: common/BatteryMenu.h MSBDBattHoldPlug) ------------------------------------------------
// iOS draws its charging bolt (and the green fill) for every state but 0 (on battery) -- on a hold too, since iPadOS reads the adapter as charging:
// the bolt said "charging" while the battery stayed at 80 %. While the Charge Limit's job holds (or uses the battery down to the limit, or Run on Power
// Adapter holds), our bars' batteries are kept at state 0 -- iOS's own look on battery -- and get a plug where the bolt goes, cut through the fill with
// a gap around it as iOS cuts its bolt: a Mac's "on the power adapter, not charging". The state iOS sets meanwhile is kept and given back when the hold
// ends. Only the batteries of our bars (DMBattItemViews of our copies, the TV's too); with the number inside the icon (Battery Percentage in Icon), the
// number takes the plug's place as it takes the bolt's.
#if MSBD_BATT_CHARGE
static BOOL gBattHoldPlug = NO;
static const void *kBattHoldMarkKey = &kBattHoldMarkKey, *kBattHoldOwnKey = &kBattHoldOwnKey, *kBattHoldPlugKey = &kBattHoldPlugKey, *kBattHoldMaskKey = &kBattHoldMaskKey;
static void DMBattHoldHookInit(void);   // (StatusBar.x: the battery's -setChargingState: hook, made the first time a hold is seen)
static BOOL DMBattHoldCan(UIView *v) {
    return DMBattTypes(v, @"setChargingState:", "v24@0:8q16") && DMBattTypes(v, @"chargingState", "q16@0:8");
}
// 1.8.9.8 (179): while the Charge Limit is on, our bars' batteries take a power that flaps steadily (common/BatteryMenu.h MSBDBattPowerTake): iOS's
// own state kept on the battery, given to it once it may be shown (looked at again then), the one shown meanwhile.
static const void *kBattSteadyKey = &kBattSteadyKey, *kBattSteadyOwnKey = &kBattSteadyOwnKey, *kBattSteadyWalkKey = &kBattSteadyWalkKey;
static BOOL gBattSteady;   // the Charge Limit on (MSBDBattPowerSteadyOn): our bars' batteries marked (DMBattHoldBar)
static MSBDBattPowerDeb gBattPowerDeb = MSBD_BATT_POWER_DEB_INIT;
static void DMBattSteadyApply(void);
static void DMBattSteadyAgainIn(double delay) {
    static BOOL pending = NO;
    if (pending) return;   // (one look at a time: it asks for the next itself)
    pending = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(((delay > 0 ? delay : 0) + 0.05) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ pending = NO; DMBattSteadyApply(); });
}
static BOOL DMBattSteadyTakes(id battery, long long *state) {
    if (!gBattSteady || !objc_getAssociatedObject(battery, kBattSteadyKey)) return NO;
    objc_setAssociatedObject(battery, kBattSteadyOwnKey, @(*state), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    double again = 0, t = CACurrentMediaTime();
    if (MSBDBattPowerTake(&gBattPowerDeb, *state != 0, t, &again)) return NO;
    long long shown = ((long long (*)(id, SEL))objc_msgSend)(battery, NSSelectorFromString(@"chargingState"));
    if ((shown != 0) == (*state != 0)) return NO;
    static BOOL told = NO;
    if (!told) { told = YES; DMLog(@"[battplug] the power flaps: the bar's battery changes only once it holds (5 s on power, 10 s on battery)"); }
    *state = shown;
    DMBattSteadyAgainIn(again - t);
    return YES;
}
// The hook's question: a battery we keep at state 0 takes `state` as iOS's own (given back later) and is set to 0 instead.
static BOOL gBattHoldSettingZero = NO;
static BOOL DMBattHoldTakes(id battery, long long *state) {
    if (gBattHoldSettingZero) return NO;   // (our own setChargingState:0 when a hold begins: never overwrites kBattHoldOwnKey or gBattPowerDeb)
    if (!objc_getAssociatedObject(battery, kBattHoldMarkKey)) return DMBattSteadyTakes(battery, state);
    objc_setAssociatedObject(battery, kBattHoldOwnKey, @(*state), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    *state = 0;
    return YES;
}
static UIBezierPath *DMBattPlugPath(CGRect r) {   // a plug lying towards the pin: its cord, its body, two prongs (unit 1.5 x 1)
    CGFloat u = r.size.height, x = r.origin.x, y = r.origin.y;
    UIBezierPath *p = [UIBezierPath bezierPathWithRect:CGRectMake(x, y + u * 0.42, u * 0.36, u * 0.16)];
    [p appendPath:[UIBezierPath bezierPathWithRoundedRect:CGRectMake(x + u * 0.3, y + u * 0.1, u * 0.75, u * 0.8) cornerRadius:u * 0.18]];
    [p appendPath:[UIBezierPath bezierPathWithRect:CGRectMake(x + u * 1.05, y + u * 0.24, u * 0.45, u * 0.14)]];
    [p appendPath:[UIBezierPath bezierPathWithRect:CGRectMake(x + u * 1.05, y + u * 0.62, u * 0.45, u * 0.14)]];
    return p;
}
static void DMBattHoldUnmask(UIView *v) {
    CALayer *m = objc_getAssociatedObject(v, kBattHoldMaskKey);
    if (m) { if (v.layer.mask == m) v.layer.mask = nil; objc_setAssociatedObject(v, kBattHoldMaskKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }   // (only ours)
    CAShapeLayer *plug = objc_getAssociatedObject(v, kBattHoldPlugKey);
    plug.hidden = YES;
}
// YES: it changed the battery's charging state -- and so the fill's colour, which iPadOS draws from it (green while charging, the icon's colour at
// state 0): the number inside the icon takes its inks from that colour (DMBattInsideOne), so the bar's number is placed again (DMBattHoldBar).
__attribute__((noinline)) static BOOL DMBattHoldOne(UIView *v, BOOL hold) {
    if (!DMBattHoldCan(v)) {
        static BOOL told = NO;
        if (hold && !told) { told = YES; DMLog([NSString stringWithFormat:@"[battplug] %@: -chargingState / -setChargingState: are %s / %s here, not as read: iOS's bolt stays", NSStringFromClass([v class]), DMBattTypesOf(v, @"chargingState"), DMBattTypesOf(v, @"setChargingState:")]); }
        return NO;
    }
    SEL get = NSSelectorFromString(@"chargingState"), set = NSSelectorFromString(@"setChargingState:");
    BOOL marked = objc_getAssociatedObject(v, kBattHoldMarkKey) != nil;
    if (!hold) {
        if (!marked) return NO;
        NSNumber *own = objc_getAssociatedObject(v, kBattHoldOwnKey);
        objc_setAssociatedObject(v, kBattHoldMarkKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(v, kBattHoldOwnKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMBattHoldUnmask(v);
        long long back = own ? own.longLongValue : 0;
        BOOL changed = ((long long (*)(id, SEL))objc_msgSend)(v, get) != back;
        ((void (*)(id, SEL, long long))objc_msgSend)(v, set, back);   // (iOS's state back: its bolt, if it charges now)
        [v setNeedsLayout];
        return changed;
    }
    if (!marked) {
        DMBattHoldHookInit();
        objc_setAssociatedObject(v, kBattHoldOwnKey, @(((long long (*)(id, SEL))objc_msgSend)(v, get)), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(v, kBattHoldMarkKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    BOOL changed = NO;
    if (((long long (*)(id, SEL))objc_msgSend)(v, get) != 0) { long long s = 0; gBattHoldSettingZero = YES; ((void (*)(id, SEL, long long))objc_msgSend)(v, set, s); gBattHoldSettingZero = NO; [v layoutIfNeeded]; changed = YES; }
    UILabel *number = objc_getAssociatedObject(v, kBattInsideLabelKey);
    CGSize size = v.bounds.size;
    MSBDBattPlugBox b = MSBDBattPlugPlace(size.width, size.height);
    if ((number && !number.hidden) || b.w <= 0) { DMBattHoldUnmask(v); return changed; }   // (the number inside the icon takes the plug's place)
    CGRect plugRect = CGRectMake(b.x, b.y, b.w, b.h);
    CGFloat scale = v.window.screen.scale ?: 2.0;
    // Cache the plug path and 32-bit standard-range cutout mask across bar layouts (up to 4 geometry/scale slots for iPad + external display bars).
    typedef struct { CGSize size; CGFloat scale; MSBDBattPlugBox b; UIBezierPath *path; UIImage *img; } DMBattHoldCacheSlot;
    static DMBattHoldCacheSlot holdCache[4];
    static int holdNext = 0;
    UIBezierPath *path = nil;
    UIImage *img = nil;
    for (int i = 0; i < 4; i++) {
        if (holdCache[i].img && fabs(holdCache[i].size.width - size.width) < 1e-4 && fabs(holdCache[i].size.height - size.height) < 1e-4 && fabs(holdCache[i].scale - scale) < 1e-4) {
            path = holdCache[i].path;
            img = holdCache[i].img;
            break;
        }
    }
    if (!img) {
        path = DMBattPlugPath(plugRect);
        UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
        fmt.scale = scale; fmt.opaque = NO; fmt.preferredRange = UIGraphicsImageRendererFormatRangeStandard;
        img = [[[UIGraphicsImageRenderer alloc] initWithSize:size format:fmt] imageWithActions:^(UIGraphicsImageRendererContext *c) {
            [[UIColor whiteColor] setFill]; UIRectFill(CGRectMake(0, 0, size.width, size.height));
            UIBezierPath *cut = DMBattPlugPath(plugRect);
            cut.lineWidth = b.halo * 2; cut.lineJoinStyle = kCGLineJoinRound;
            CGContextSetBlendMode(c.CGContext, kCGBlendModeClear);
            [[UIColor whiteColor] setStroke]; [cut stroke];   // (the band, on both sides of the outline...)
            CGContextSetBlendMode(c.CGContext, kCGBlendModeNormal);
            [cut fill];                                       // (... the plug's inside back: the band stays only outside it)
        }];
        holdCache[holdNext] = (DMBattHoldCacheSlot){ size, scale, b, path, img };
        holdNext = (holdNext + 1) & 3;
    }
    CAShapeLayer *plug = objc_getAssociatedObject(v, kBattHoldPlugKey);
    if (!plug) {
        plug = [CAShapeLayer layer];
        objc_setAssociatedObject(v, kBattHoldPlugKey, plug, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMLog([NSString stringWithFormat:@"[battplug] %@: a plug where the bolt goes while the battery is on hold", NSStringFromClass([v class])]);
    }
    UIColor *icon = DMBattTypes(v, @"fillColor", "@16@0:8") ? ((UIColor *(*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"fillColor")) : v.tintColor;
    CGColorRef wantFill = (icon ?: [UIColor whiteColor]).CGColor;
    if (!plug.fillColor || !CGColorEqualToColor(plug.fillColor, wantFill)) plug.fillColor = wantFill;
    if (plug.path != path.CGPath) plug.path = path.CGPath;
    if (!CGRectEqualToRect(plug.frame, v.layer.bounds)) plug.frame = v.layer.bounds;
    if (fabs(plug.contentsScale - scale) > 1e-4) plug.contentsScale = scale;
    if (plug.hidden) plug.hidden = NO;
    if (plug.superlayer != v.layer || v.layer.sublayers.lastObject != plug) [v.layer addSublayer:plug];   // (on top of iOS's layers)
    // the gap: one mask on the battery view's own layer -- everything shown but a band around the plug, the plug itself kept -- so it outlives iOS's
    // redraws of its own layers (a level change dropped masks set on them: the plug, the fill's colour, disappeared into the fill at 83 %, iPad 2)
    CALayer *m = objc_getAssociatedObject(v, kBattHoldMaskKey);
    if (v.layer.mask && v.layer.mask != m) { DMBattHoldUnmask(v); return changed; }   // (a mask of iOS's own on the view: left as it is, no plug)
    if (!m) { m = [CALayer layer]; objc_setAssociatedObject(v, kBattHoldMaskKey, m, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    id wantContents = (__bridge id)img.CGImage;
    if (!CGRectEqualToRect(m.frame, v.layer.bounds)) m.frame = v.layer.bounds;
    if (m.contents != wantContents) m.contents = wantContents;
    if (fabs(m.contentsScale - scale) > 1e-4) m.contentsScale = scale;
    if (v.layer.mask != m) v.layer.mask = m;
    return changed;
}
static void DMBattHoldWatch(void);
static CFTimeInterval gBattHoldJobAt = -100; static BOOL gBattHoldJob = NO;
__attribute__((noinline)) static void DMBattHoldBar(UIView *fg) {
    CFTimeInterval now = CACurrentMediaTime();
    // (turned off by the crash guard after a crash in it -- a piece of the status bar, CrashStep.h: on its skip list until Turn Back On clears the
    //  guard's note; read once per SpringBoard, as the loaders read the list -- iOS's battery as it is then)
    static int skipped = -1;
    if (skipped < 0) skipped = MSBDCrashSkipped(MSBD_BATT_HOLD_PIECE);
    if (skipped) return;
    if (now - gBattHoldJobAt > 10.0) { gBattHoldJob = DMBattChargeJob(); gBattHoldJobAt = now; }   // (installed or not: read every 10 s at most)
    if (gBattHoldJob) DMBattHoldWatch();
    uint64_t word = gBattHoldJob ? DMBattChargeWord() : 0;
    BOOL hold = gBattHoldJob && MSBDBattHoldPlug(word);
    // (1.8.9.8: the Charge Limit on -- our bars' batteries marked for a flapping power, the hook in; off -- iOS's own state given back)
    BOOL steady = gBattHoldJob && MSBDBattPowerSteadyOn(word);
    NSNumber *walked = steady ? objc_getAssociatedObject(fg, kBattSteadyWalkKey) : nil;
    if (steady && (!gBattSteady || !walked || now - walked.doubleValue >= 2.0)) {   // (each bar's batteries looked for at most every 2 s)
        objc_setAssociatedObject(fg, kBattSteadyWalkKey, @(now), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMBattHoldHookInit();
        for (UIView *v in DMBattItemViews(fg))
            if (![v isKindOfClass:[UILabel class]] && !objc_getAssociatedObject(v, kBattSteadyKey) && DMBattHoldCan(v)) objc_setAssociatedObject(v, kBattSteadyKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (steady != gBattSteady) { gBattSteady = steady; if (!steady) DMBattSteadyApply(); }
    if (hold != gBattHoldPlug) {
        gBattHoldPlug = hold;
        DMLog([NSString stringWithFormat:@"[battplug] %@", hold ? @"on the adapter, not charging: the bars' batteries show a plug" : @"no hold: iOS's battery as it is"]);
    }
    static BOOL everOn = NO;
    if (hold) everOn = YES;
    if (!everOn) return;   // (no hold since this start: nothing of ours on any battery)
    BOOL changed = NO;
    for (UIView *v in DMBattItemViews(fg)) if (![v isKindOfClass:[UILabel class]]) changed |= DMBattHoldOne(v, hold);
    // (the hold changed a battery's state, so its fill's colour: the number inside the icon placed again, its inks for that fill -- whether this
    //  runs from the job's notification or from the bar's layout, where the number's own pass came first)
    if (changed) DMBattInsideBar(fg);
}
static void DMBattHoldEveryBar(void) {
    for (NSHashTable *copies in @[gCopies ?: [NSHashTable weakObjectsHashTable], gAllBarCopies ?: [NSHashTable weakObjectsHashTable]]) for (UIView *fg in copies.allObjects) DMBattHoldBar(fg);
}
static void DMBattSteadyApply(void) {   // (iOS's own state given to our bars' batteries again: taken now if it may be shown, else looked at again later)
    for (NSHashTable *copies in @[gCopies ?: [NSHashTable weakObjectsHashTable], gAllBarCopies ?: [NSHashTable weakObjectsHashTable]]) for (UIView *fg in copies.allObjects)
        for (UIView *v in DMBattItemViews(fg)) {
            NSNumber *own = objc_getAssociatedObject(v, kBattSteadyOwnKey);
            if (!own || objc_getAssociatedObject(v, kBattHoldMarkKey) || !DMBattHoldCan(v)) continue;
            if (((long long (*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"chargingState")) != own.longLongValue)
                ((void (*)(id, SEL, long long))objc_msgSend)(v, NSSelectorFromString(@"setChargingState:"), own.longLongValue);
        }
}
static void DMBattHoldWatch(void) {   // (the job's state changes: every bar at once, not at its next layout)
    static BOOL watching = NO;
    if (watching) return;
    watching = YES;
    int t = 0;
    notify_register_dispatch(MSBD_CHARGE_STATE, &t, dispatch_get_main_queue(), ^(int tok) { DMBattHoldEveryBar(); });
    notify_register_dispatch("com.apple.system.powersources", &t, dispatch_get_main_queue(), ^(int tok) { DMBattHoldEveryBar(); });
}
#endif

static void DMBattLayoutButton(UIView *fg, CGFloat left, CGFloat k) {
    UIButton *btn = objc_getAssociatedObject(fg, kBattButtonKey);
    NSArray<UIView *> *views = gBattMenuOn && left < CGFLOAT_MAX ? DMBattItemViews(fg) : @[];
    CGRect r = DMBattItemRect(fg, views);
    BOOL rtl = DMBarRTL(fg);
    double a = 0, b = 0;
    if (CGRectIsNull(r) || !MSBDBattButtonSpan(DMBarLead(fg, rtl, r), DMBarTrail(fg, rtl, r), 4.0 * k, left - 2.0 * k, &a, &b)) {
        btn.hidden = YES;
        DMBattCoverAX(fg, @[], NO);
        return;
    }
    if (!btn) {
        DMAXButton *bb = [DMAXButton buttonWithType:UIButtonTypeCustom];
        bb.pointerInteractionEnabled = DMButtonPointerEffects();   // (iPadOS's highlight and pull only with its own pointer, StatusBar.x)
        bb.accessibilityLabel = @"Battery";
        bb.axValue = ^NSString *{ return DMBattAXValue(); };
        bb.accessibilityHint = @"Opens the battery menu.";
        btn = bb;
        __weak UIButton *weakBtn = btn;
        [btn addAction:[UIAction actionWithHandler:^(__kindof UIAction *x) { if (weakBtn) DMOpenBatteryMenu(weakBtn); }] forControlEvents:UIControlEventTouchUpInside];
        [fg addSubview:btn];
        objc_setAssociatedObject(fg, kBattButtonKey, btn, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    btn.frame = DMBarRect(fg, rtl, CGRectMake(a, 0, b - a, DMBarCopyHeight(fg)));
    btn.hidden = NO;
    [fg bringSubviewToFront:btn];
    DMBattCoverAX(fg, views, YES);
}

// The Lock Screen's layout of a copy (StatusBar.x DMLayoutWithoutClock: only passive icons there): the battery is iOS's own -- no menu on the Lock
// Screen -- and the Control Center icon goes, as the Spotlight icon does; both come back with the unlocked look's layout. (Battery Percentage in
// Icon's part comes after the layout's record of what it was: DMBattInsideLockLayout, from -dm_layoutLogoBody.)
static void DMBattLockLayout(UIView *fg) {
    for (NSValue *k in @[[NSValue valueWithPointer:kCCIconKey], [NSValue valueWithPointer:kCCButtonKey], [NSValue valueWithPointer:kCCPillKey], [NSValue valueWithPointer:kBattButtonKey]])
        ((UIView *)objc_getAssociatedObject(fg, k.pointerValue)).hidden = YES;
    DMBattCoverAX(fg, @[], NO);
}

// ---- the Control Center icon ----
// SF Symbols' switch.2 (two switches: a Mac's Control Center icon) at the Spotlight icon's size and weight (the time's size + 0.5, semibold: the bar's
// size, Menu Bar Size, comes with the time's font), tinted with the bar's other items (StatusBar.x DMApplyBarItemColor), mirrored in a
// right-to-left language with the bar.
static UIImage *DMBattCCGlyph(CGFloat timePt) {
    UIImage *g = [UIImage systemImageNamed:@"switch.2" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:timePt + 0.5 weight:UIImageSymbolWeightSemibold]];
    return [[g imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate] imageFlippedForRightToLeftLayoutDirection];
}
// Opens Control Center the way a click on the status icons does: their region's action runs -[SpringBoard handleStatusBarHoverActionForRegion:]
// 1, which asks Control Center's controller for -handleIndirectStatusBarAction, which presents it (-presentAnimated:completion:; read on 16.7.7 and
// 17.5.1, 2 Nov) -- BigSurCenter's panel comes down in its place where it is installed. The call takes nothing; what it returns (nothing, or
// whether it acted) is not needed. Where it is not there with those types, -presentAnimated:.
// Up already (the icon is under it then, so only from a test): put away. Not on the Lock Screen or the Cover Sheet (the icon is not there then)
// or in Guided Access.
static void DMBattOpenControlCenter(UIButton *btn) {
    { id lm = DMSBManager("SBLockScreenManager"); if (DMLockUp(lm) || DMCoverSheetShown()) { DMLog(@"[battmenu] the Lock Screen or Cover Sheet is up: Control Center not opened"); return; } }
    if (DMGARefuses(@"Control Center")) return;
    DM_FEATURE_MARK("control-center-icon");
#if MSBD_EXT15
    if (DM_EXT15 && btn && MSBExt15IsTVView(btn)) { MSBExt15ShowControlCenter(); return; }   // (the iPadOS 15 TV desktop's bar: Control Center on the TV, as a click on the status icons there; it opened on the iPad)
#endif
    id cc = DMControlCenterController();
    BOOL up = DMControlCenterActive();
    if (!up && (DMBattTypes(cc, @"handleIndirectStatusBarAction", "v16@0:8") || DMBattTypes(cc, @"handleIndirectStatusBarAction", "B16@0:8"))) {
        DMLog(@"[battmenu] Control Center icon: opened (-handleIndirectStatusBarAction)");
        ((void (*)(id, SEL))objc_msgSend)(cc, NSSelectorFromString(@"handleIndirectStatusBarAction"));
        return;
    }
    NSArray *names = up ? @[@"dismissAnimated:", @"dismissAnimated:completion:"] : @[@"presentAnimated:", @"presentAnimated:completion:"];
    for (NSString *n in names) {
        SEL sel = NSSelectorFromString(n);
        if (![cc respondsToSelector:sel]) continue;
        DMLog([NSString stringWithFormat:@"[battmenu] Control Center icon: %@ (%@; -handleIndirectStatusBarAction: %s)", up ? @"put away" : @"opened", n, DMBattTypesOf(cc, @"handleIndirectStatusBarAction")]);
        if ([n hasSuffix:@"completion:"]) ((void (*)(id, SEL, BOOL, id))objc_msgSend)(cc, sel, YES, nil); else ((void (*)(id, SEL, BOOL))objc_msgSend)(cc, sel, YES);
        return;
    }
    DMLog(@"[battmenu] Control Center icon: no way to open Control Center here");
}
// The icon is lit while Control Center is open, as a Mac's menu bar item is while its menu is: a rounded highlight behind it, the bar items' colour
// at the menus' 25 % (the title pills', DMLayoutTitle), from Control Center's -_willPresent to its -_didDismiss (StatusBar.x, CCPresentSeen) --
// whichever Control Center Style shows (Apple's covers the bar with its backdrop; ours and BigSurCenter's hang under it). A tap on the icon while
// Control Center is open lands on Control Center's window, which closes it (a tap outside its panel): the icon toggles it.
static BOOL gCCIconLit = NO;
static void DMBattCCLightCopy(UIView *fg) {
    UIView *pill = objc_getAssociatedObject(fg, kCCPillKey);
    UIImageView *icon = objc_getAssociatedObject(fg, kCCIconKey);
    if (!pill) return;
    BOOL on = gCCIconLit && icon && !icon.hidden;
    if (on) pill.backgroundColor = [icon.tintColor ?: [UIColor whiteColor] colorWithAlphaComponent:0.25];
    if (pill.hidden == on) pill.hidden = !on;
}
static void DMBattCCLight(BOOL lit) {
    if (lit == gCCIconLit) return;
    gCCIconLit = lit;
    for (UIView *fg in gCopies.allObjects) DMBattCCLightCopy(fg);
}
// Lays out the bar's right end left of the clock (common/BatteryMenu.h MSBDBattRightSideLayout): the Control Center icon (Battery Menu on, or our
// own Control Center the style in force: KT 3 Nov, it is how a Mac opens it) and, for the caller, where the Spotlight icon and its button go and
// where the status icons end. clockEdge: where the clock (and anything drawn with it) starts, leading coordinates. The icon's picture is made once
// per copy (Menu Bar Size applies after a respring).
static MSBDBattRightSide DMBattCCLayout(UIView *fg, BOOL rtl, CGFloat clockEdge, CGFloat midY, UIFont *timeFont, CGFloat k, BOOL spot, CGFloat spotW, CGFloat spotSlop, CGFloat gap) {
    UIImageView *icon = objc_getAssociatedObject(fg, kCCIconKey);
    UIButton *btn = objc_getAssociatedObject(fg, kCCButtonKey);
    UIView *pill = objc_getAssociatedObject(fg, kCCPillKey);
    BOOL want = gBattMenuOn || DMCCPanelWanted();
    if (want && !icon) {
        pill = [UIView new];
        pill.userInteractionEnabled = NO; pill.hidden = YES;
        pill.layer.cornerCurve = kCACornerCurveContinuous;
        [fg addSubview:pill];
        objc_setAssociatedObject(fg, kCCPillKey, pill, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        icon = [UIImageView new];
        icon.contentMode = UIViewContentModeScaleAspectFit;
        icon.userInteractionEnabled = NO;
        icon.image = DMBattCCGlyph(timeFont.pointSize);
        [fg addSubview:icon];
        objc_setAssociatedObject(fg, kCCIconKey, icon, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMAXButton *cb = [DMAXButton buttonWithType:UIButtonTypeCustom];
        cb.pointerInteractionEnabled = DMButtonPointerEffects();
        cb.accessibilityLabel = @"Control Center";
        cb.accessibilityHint = @"Opens Control Center.";
        btn = cb;
        __weak UIButton *weakBtn = btn;
        [btn addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMBattOpenControlCenter(weakBtn); }] forControlEvents:UIControlEventTouchUpInside];
        [fg addSubview:btn];
        objc_setAssociatedObject(fg, kCCButtonKey, btn, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    BOOL show = want && icon.image != nil;
    CGFloat w = show ? ceil(icon.image.size.width) : 0.0, h = show ? ceil(icon.image.size.height) : 0.0;
    MSBDBattRightSide side = MSBDBattRightSideLayout(clockEdge, show, w, spot, spotW, gap, spotSlop);
    icon.hidden = btn.hidden = !show;
    if (show) {
        icon.frame = DMBarSnapRect(fg, rtl, CGRectMake(side.ccLead, midY - h / 2.0, w, h));
        btn.frame = DMBarRect(fg, rtl, CGRectMake(side.ccBtnLead, 0, side.ccBtnTrail - side.ccBtnLead, DMBarCopyHeight(fg)));
        // (the highlight: the glyph and 5 pt at each side, the bar's height less 3 pt top and bottom -- a title pill's insets -- x Menu Bar Size)
        pill.frame = DMBarSnapRect(fg, rtl, CGRectMake(side.ccLead - 5.0 * k, 3.0 * k, w + 10.0 * k, MAX(0.0, DMBarCopyHeight(fg) - 6.0 * k)));
        pill.layer.cornerRadius = 5.0 * k;
        [fg bringSubviewToFront:pill]; [fg bringSubviewToFront:icon]; [fg bringSubviewToFront:btn];
    }
    DMBattCCLightCopy(fg);
    return side;
}

// ---- the switch (StatusBar.x DMLoadPrefs) ----
static void DMBattApplyPref(BOOL on) {
    DMBattEstApplyPref(on);   // (the time until full: a part of the battery menu, 1.9.5.2)
    if (on == gBattMenuOn) return;
    gBattMenuOn = on;
    DMLog([NSString stringWithFormat:@"[battmenu] Battery Menu %@", on ? @"on: the battery opens its menu, the Control Center icon shows" : @"off: the battery opens Control Center"]);
    static BOOL observing = NO;
    if (on && !observing) {
        observing = YES;
        // (what the open menu shows: Low Power Mode -- posted on another thread --, the battery's power sources, the job's state, the guard's)
        [[NSNotificationCenter defaultCenter] addObserverForName:NSProcessInfoPowerStateDidChangeNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
            dispatch_async(dispatch_get_main_queue(), ^{ DMBattMenuChanged(); });
        }];
        int t = 0;
        // (and how long the battery has not charged on the adapter: DMBattWhyNote, one key read per note on the adapter -- what the menu says why from)
        notify_register_dispatch("com.apple.system.powersources", &t, dispatch_get_main_queue(), ^(int tok) { DMBattWhyNote(); DMBattMenuChanged(); });
        notify_register_dispatch(MSBD_SG_UPDATED, &t, dispatch_get_main_queue(), ^(int tok) { DMBattMenuChanged(); });
#if MSBD_BATT_CHARGE
        // (and when the job's own hold or cut ends: no reason decided for 3 minutes after it, MSBDBattWhyOursEnded -- seen as its word changes)
        MSBDBattWhyOurs(&gBattWhyClock, CACurrentMediaTime(), MSBDBattOurHold(DMBattChargeWord()));
        notify_register_dispatch(MSBD_CHARGE_STATE, &t, dispatch_get_main_queue(), ^(int tok) {
            MSBDBattWhyOurs(&gBattWhyClock, CACurrentMediaTime(), MSBDBattOurHold(DMBattChargeWord()));
            DMBattMenuChanged();
        });
#endif
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!gBattMenuOn && gBattPanel) DMCloseOverlay();
        for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout];
    });
}

#if DEBUG
// ---- debug triggers (battmenu, battmenu_cc, battmenu_pref_<on|off>, battmenu_probe, battmenu_lpm_<0|1>, battmenu_lpmwatch, battmenu_word_<hex>,
// battmenu_why_<ncr hex>_<mA>_<W>_<centi-C>_<s>[_<full>] / battmenu_why_off, battmenu_size_<0|1|2>, battmenu_ax, battmenu_ccstack_<0|1>, battmenu_monitor_<0|1>) ----
static BOOL gBattLPMWatch = NO;
static void (*o_BattPMSet)(id, SEL, long long, id, id);
static void DMBattPMSet(id self, SEL _cmd, long long mode, id source, id done) {
    DMLog([NSString stringWithFormat:@"[lpmwatch] -[%@ setPowerMode:%lld fromSource:%@ withCompletion:] on %@", NSStringFromClass([self class]), mode, source, [NSThread isMainThread] ? @"the main thread" : @"another thread"]);
    NSArray<NSNumber *> *ret = [NSThread callStackReturnAddresses]; for (NSUInteger i = 1; i < ret.count && i < 9; i++) DMSymbolize(ret[i].unsignedLongLongValue);
    o_BattPMSet(self, _cmd, mode, source, done);
}
static BOOL (*o_BattPMSet2)(id, SEL, long long, id);
static BOOL DMBattPMSet2(id self, SEL _cmd, long long mode, id source) {
    DMLog([NSString stringWithFormat:@"[lpmwatch] -[%@ setPowerMode:%lld fromSource:%@] on %@", NSStringFromClass([self class]), mode, source, [NSThread isMainThread] ? @"the main thread" : @"another thread"]);
    NSArray<NSNumber *> *ret = [NSThread callStackReturnAddresses]; for (NSUInteger i = 1; i < ret.count && i < 9; i++) DMSymbolize(ret[i].unsignedLongLongValue);
    return o_BattPMSet2(self, _cmd, mode, source);
}
static BOOL (*o_BattCDSet)(id, SEL, long long, NSError **);
static BOOL DMBattCDSet(id self, SEL _cmd, long long mode, NSError **err) {
    DMLog([NSString stringWithFormat:@"[lpmwatch] -[%@ setPowerMode:%lld error:]", NSStringFromClass([self class]), mode]);
    NSArray<NSNumber *> *ret = [NSThread callStackReturnAddresses]; for (NSUInteger i = 1; i < ret.count && i < 9; i++) DMSymbolize(ret[i].unsignedLongLongValue);
    return o_BattCDSet(self, _cmd, mode, err);
}
static NSString *DMBattMethods(Class c, NSArray<NSString *> *words, BOOL meta) {   // (the methods whose names have one of the words, with their types)
    NSMutableString *o = [NSMutableString string];
    unsigned n = 0; Method *ms = c ? class_copyMethodList(meta ? object_getClass((id)c) : c, &n) : NULL;
    for (unsigned i = 0; i < n; i++) {
        NSString *s = NSStringFromSelector(method_getName(ms[i]));
        for (NSString *w in words) if ([s rangeOfString:w options:NSCaseInsensitiveSearch].location != NSNotFound) { [o appendFormat:@" %c%@=%s", meta ? '+' : '-', s, method_getTypeEncoding(ms[i])]; break; }
    }
    free(ms);
    return o;
}
static BOOL DMBattTrigger(NSString *cmd) {
    if ([cmd isEqualToString:@"battmenu"]) {   // open the battery menu from the visible status bar
        for (UIView *fg in gCopies.allObjects) {
            UIButton *b = objc_getAssociatedObject(fg, kBattButtonKey);
            if (b && !b.hidden && fg.window && !fg.window.hidden && DMEffectiveAlpha(fg) > 0.5) { DMOpenBatteryMenu(b); return YES; }
        }
        DMLog(@"[battmenu] battmenu: no battery button on the screen (switch off?)");
        return YES;
    }
    if ([cmd isEqualToString:@"battmenu_cc"]) {   // what the Control Center icon's tap does
        for (UIView *fg in gCopies.allObjects) {
            UIButton *b = objc_getAssociatedObject(fg, kCCButtonKey);
            if (b && !b.hidden && fg.window && !fg.window.hidden && DMEffectiveAlpha(fg) > 0.5) { DMBattOpenControlCenter(b); return YES; }
        }
        DMLog(@"[battmenu] battmenu_cc: no Control Center icon on the screen (switch off?)");
        return YES;
    }
    if ([cmd hasPrefix:@"battmenu_pref_"]) {   // battmenu_pref_on / _off / _delete: the Settings switch, as Settings writes it (delete: never set)
        NSString *w = [cmd substringFromIndex:14];
        CFPreferencesSetValue(CFSTR(MSBD_BATT_MENU_KEY), [w isEqualToString:@"delete"] ? NULL : ([w isEqualToString:@"on"] ? kCFBooleanTrue : kCFBooleanFalse), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        notify_post("com.besiktasliseba.macstatusbar/prefsChanged");
        DMLog([NSString stringWithFormat:@"[battmenu] pref %@", w]);
        return YES;
    }
    if ([cmd hasPrefix:@"battmenu_size_"]) {   // battmenu_size_<0|1|2>: Menu Bar Size as Settings writes it (Small / Medium / Large: applies after a respring)
        int s = [[cmd substringFromIndex:14] intValue];
        CFPreferencesSetValue(CFSTR(kMSBDMenuBarSizeKey), (__bridge CFNumberRef)@(MAX(0, MIN(2, s))), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        DMLog([NSString stringWithFormat:@"[battmenu] Menu Bar Size stored: %d (now %d until a respring)", s, gDMBarSize]);
        return YES;
    }
    if ([cmd hasPrefix:@"battmenu_lpm_"]) { DMBattSetLowPower([[cmd substringFromIndex:13] boolValue]); return YES; }   // battmenu_lpm_<0|1>: as the menu's switch
    if ([cmd hasPrefix:@"battmenu_monitor_"]) {   // battmenu_monitor_<0|1>: UIDevice battery monitoring in SpringBoard switched as another tweak would (0: SBUIController's feed stops, issue #15; 1 or a respring: back)
        BOOL on = [[cmd substringFromIndex:17] boolValue];
        [UIDevice currentDevice].batteryMonitoringEnabled = on;
        DMLog([NSString stringWithFormat:@"[battmenu] UIDevice battery monitoring switched %@ in SpringBoard (now %d): SBUIController's feed %@", on ? @"on" : @"off",
               [UIDevice currentDevice].batteryMonitoringEnabled, on ? @"back" : @"stops"]);
        return YES;
    }
    if ([cmd hasPrefix:@"battmenu_lpmraw_"]) {   // battmenu_lpmraw_<0|1>: Low Power Mode switched as Settings' switch does, nothing of the menu's own (an open menu follows by itself)
        Class pm = objc_getClass("_PMLowPowerMode");
        id lpm = [pm respondsToSelector:@selector(sharedInstance)] ? ((id (*)(id, SEL))objc_msgSend)(pm, @selector(sharedInstance)) : nil;
        CFStringRef *src = (CFStringRef *)dlsym(RTLD_DEFAULT, "kPMLPMSourceSettings");
        if (lpm && src && *src && DMBattTypes(lpm, @"setPowerMode:fromSource:withCompletion:", "v40@0:8q16@24@?32"))
            ((void (*)(id, SEL, long long, id, id))objc_msgSend)(lpm, NSSelectorFromString(@"setPowerMode:fromSource:withCompletion:"), [[cmd substringFromIndex:16] longLongValue], (__bridge NSString *)*src, ^(BOOL ok, NSError *e) {});
        DMLog([NSString stringWithFormat:@"[battmenu] Low Power Mode %@ (as Settings, %@)", [[cmd substringFromIndex:16] boolValue] ? @"on" : @"off", lpm ? @"sent" : @"no _PMLowPowerMode"]);
        return YES;
    }
    if ([cmd hasPrefix:@"battmenu_appearance_"]) {   // battmenu_appearance_<1|2>: the system's Light (1) / Dark (2) appearance, as Control Center's Dark Mode toggle sets it (put it back)
        Class m = objc_getClass("UISUserInterfaceStyleMode");
        if (!m) { dlopen("/System/Library/PrivateFrameworks/UIKitServices.framework/UIKitServices", RTLD_LAZY); m = objc_getClass("UISUserInterfaceStyleMode"); }
        SEL init = NSSelectorFromString(@"initWithDelegate:"), set = NSSelectorFromString(@"setModeValue:");
        id mode = [m instancesRespondToSelector:init] ? ((id (*)(id, SEL, id))objc_msgSend)([m alloc], init, nil) : nil;
        if ([mode respondsToSelector:set]) ((void (*)(id, SEL, long long))objc_msgSend)(mode, set, [[cmd substringFromIndex:20] longLongValue]);
        DMLog([NSString stringWithFormat:@"[battmenu] appearance %@ (%@)", [cmd substringFromIndex:20], mode ? @"set" : @"no UISUserInterfaceStyleMode"]);
        return YES;
    }
    if ([cmd hasPrefix:@"battmenu_word_"]) {   // battmenu_word_<hex>: the job's state word shown as if published (0: the real one)
        gBattFakeWord = strtoull([[cmd substringFromIndex:14] UTF8String], NULL, 16);
        DMLog([NSString stringWithFormat:@"[battmenu] test state word %llx", gBattFakeWord]);
        DMBattMenuChanged();
#if MSBD_BATT_CHARGE
        DMBattHoldEveryBar();   // (the bars' batteries as with that word: the plug, 1.8.6)
#endif
        return YES;
    }
    if ([cmd hasPrefix:@"battmenu_why_"]) {   // battmenu_why_<NotChargingReason hex>_<Amperage mA>_<Watts>_<Temperature, centi-C>_<s not charging>[_<FullyCharged>]: the battery
                                              // service read as these (connected, not charging, no inhibit, that current for as long; the bar's level and power source real);
                                              // battmenu_why_off: as read
        NSArray<NSString *> *p = [[cmd substringFromIndex:13] componentsSeparatedByString:@"_"];
        gBattFakeWhyOn = p.count >= 5;
        if (gBattFakeWhyOn) {
            BOOL pmu = NO; DMBattService(&pmu);
            gBattFakeWhy = (MSBDBattWhyIn){ .charging = 0, .ampKnown = 1, .amp = p[1].intValue, .full = p.count > 5 ? p[5].intValue : 0, .ext = 1, .raw = 1, .watts = p[2].intValue,
                                            .ncrKnown = 1, .ncr = strtoull(p[0].UTF8String, NULL, 16), .inhibit = 0, .tempKnown = 1, .tempCC = p[3].intValue, .pmu = pmu, .obc = 0,
                                            .notChargingFor = p[4].doubleValue, .drainingFor = p[4].doubleValue };
        }
        DMLog(gBattFakeWhyOn ? [NSString stringWithFormat:@"[battmenu] test readings: reasons 0x%llx, %d mA, %d W, %.2f C, not charging for %.0f s, full %d (%@)", gBattFakeWhy.ncr, gBattFakeWhy.amp,
                                gBattFakeWhy.watts, gBattFakeWhy.tempCC / 100.0, gBattFakeWhy.notChargingFor, gBattFakeWhy.full, gBattFakeWhy.pmu ? @"PMU" : @"SMC"] : @"[battmenu] the battery service as read again");
        DMBattMenuChanged();
        return YES;
    }
    if ([cmd isEqualToString:@"battmenu_rows"]) { DMBattLogMenu(@"now", DMBattMenuItems(NULL)); return YES; }   // what the menu would show now
    if ([cmd hasPrefix:@"battmenu_ccstack_"]) {   // battmenu_ccstack_<0|1>: log who presents Control Center (StatusBar.x's -_willPresent hook)
        BOOL on = [[cmd substringFromIndex:17] boolValue];
        if (on) { FILE *f = fopen("/tmp/msb-ccstack", "w"); if (f) fclose(f); } else unlink("/tmp/msb-ccstack");
        DMLog([NSString stringWithFormat:@"[battmenu] Control Center presenters %@", on ? @"logged" : @"not logged"]);
        return YES;
    }
    if ([cmd isEqualToString:@"battmenu_lpmwatch"]) {   // log every Low Power Mode change made through the framework calls (Control Center's toggle, ours)
        if (gBattLPMWatch) return YES;
        gBattLPMWatch = YES;
        DMBattLPMHow(NULL, NULL);
        Class pm = objc_getClass("_PMLowPowerMode"), cd = objc_getClass("_CDBatterySaver");
        SEL a = NSSelectorFromString(@"setPowerMode:fromSource:withCompletion:"), b = NSSelectorFromString(@"setPowerMode:fromSource:"), c = NSSelectorFromString(@"setPowerMode:error:");
        Method ma = pm ? class_getInstanceMethod(pm, a) : NULL, mb = pm ? class_getInstanceMethod(pm, b) : NULL, mc = cd ? class_getInstanceMethod(cd, c) : NULL;
        if (ma && !strcmp(method_getTypeEncoding(ma), "v40@0:8q16@24@?32")) MSHookMessageEx(pm, a, (IMP)DMBattPMSet, (IMP *)&o_BattPMSet);
        if (mb && !strcmp(method_getTypeEncoding(mb), "B32@0:8q16@24")) MSHookMessageEx(pm, b, (IMP)DMBattPMSet2, (IMP *)&o_BattPMSet2);
        if (mc && !strcmp(method_getTypeEncoding(mc), "B32@0:8q16^@24")) MSHookMessageEx(cd, c, (IMP)DMBattCDSet, (IMP *)&o_BattCDSet);
        DMLog([NSString stringWithFormat:@"[lpmwatch] watching: completion %d, source %d, battery saver %d", o_BattPMSet != NULL, o_BattPMSet2 != NULL, o_BattCDSet != NULL]);
        return YES;
    }
    if ([cmd isEqualToString:@"battmenu_probe"]) {   // read-only: the calls and classes this menu uses, on this iPadOS
        NSMutableString *o = [NSMutableString stringWithString:@"[battprobe]"];
        id who = nil; NSString *src = nil; DMBattLPMWay way = DMBattLPMHow(&who, &src);
        [o appendFormat:@"\n  low power: way %d target %@ source %@, on %d; Control Center's -handleIndirectStatusBarAction: %s", way, who ? NSStringFromClass([who class]) : @"-", src,
            DMBattLowPowerOn(), DMBattTypesOf(DMControlCenterController(), @"handleIndirectStatusBarAction")];
#if MSBD_BATT_CHARGE
        {   // (the Charge Limit's job as the menu looks for it, and the ways a process can see the file)
            errno = 0; int x = access(MSBD_BATT_CHARGE_JOB, X_OK), ex = errno;
            errno = 0; int f = access(MSBD_BATT_CHARGE_JOB, F_OK), ef = errno;
            struct stat st; errno = 0; int sr = stat(MSBD_BATT_CHARGE_JOB, &st), es = errno;
            [o appendFormat:@"\n  charge job %s: access X_OK %d (errno %d), F_OK %d (errno %d), stat %d (errno %d, mode %o); job %d, word %llx", MSBD_BATT_CHARGE_JOB, x, ex, f, ef, sr, es,
                sr == 0 ? (unsigned)st.st_mode : 0u, DMBattChargeJob(), DMBattChargeWord()];
        }
#endif
        for (NSString *cn in @[@"_PMLowPowerMode", @"_CDBatterySaver", @"SBUIController", @"_UIStatusBarBatteryItem", @"STUIStatusBarBatteryItem"]) {
            Class c = objc_getClass(cn.UTF8String);
            [o appendFormat:@"\n  %@ %@:%@%@", cn, c ? @"present" : @"MISSING", DMBattMethods(c, @[@"PowerMode", @"batterySaver", @"sharedInstance", @"attery", @"OnAC", @"Charg"], YES),
                DMBattMethods(c, @[@"PowerMode", @"setMode", @"getMode", @"attery", @"OnAC", @"Charg", @"Display"], NO)];
            unsigned ni = 0; Ivar *iv = c ? class_copyIvarList(c, &ni) : NULL;
            if (ni) { [o appendString:@" ivars:"]; for (unsigned i = 0; i < ni; i++) [o appendFormat:@" %s=%s", ivar_getName(iv[i]), ivar_getTypeEncoding(iv[i])]; }
            free(iv);
        }
        for (NSString *sym in @[@"kPMLPMSourceControlCenter", @"kPMLPMSourceSettings", @"kPMLPMSourceSpringBoardAlert"]) {
            CFStringRef *p = (CFStringRef *)dlsym(RTLD_DEFAULT, sym.UTF8String);
            [o appendFormat:@"\n  %@ = %@", sym, p && *p ? (__bridge NSString *)*p : @"(no symbol)"];
        }
        DMBattInfo b = DMBattNow();
        [o appendFormat:@"\n  the menu's battery: known %d, %d%%, on AC %d, charging %d, from %@;", b.known, b.percent, b.onAC, b.charging,
            @[@"nothing", @"the battery service", @"iPadOS's power sources", @"SBUIController"][gBattFrom]];
        {   // (the battery service's keys as SpringBoard reads them here, raw)
            BOOL pmu = NO; io_service_t s = DMBattService(&pmu);
            [o appendFormat:@" service %@:", s ? (pmu ? @"AppleARMPMUCharger" : @"AppleSmartBattery") : @"none"];
            for (NSString *k in @[@"CurrentCapacity", @"MaxCapacity", @"ExternalConnected", @"IsCharging", @"AppleRawExternalConnected"]) {
                id v = DMBattProp(s, k);
                [o appendFormat:@" %@ %@ (%@);", k, v ?: @"-", v ? NSStringFromClass([v class]) : @"not read"];
            }
            // (1.8.8.1 BATTWHY: the keys why iPad is not charging is read from, whether SpringBoard may read them -- on battery too, A-B1 on 18.5)
            for (NSString *k in @[@"Amperage", @"FullyCharged", @"Temperature", @"AdapterDetails", @"ChargerData"]) {
                id v = DMBattProp(s, k);
                NSString *shown = ![v isKindOfClass:[NSDictionary class]] ? [NSString stringWithFormat:@"%@", v ?: @"-"]
                                : [NSString stringWithFormat:@"%lu keys, Watts %@, NotChargingReason %@, ChargerInhibitReason %@", (unsigned long)[v count], v[@"Watts"] ?: @"-",
                                   v[@"NotChargingReason"] ?: @"-", v[@"ChargerInhibitReason"] ?: @"-"];
                [o appendFormat:@" %@ %@ (%@);", k, shown, v ? NSStringFromClass([v class]) : @"not read"];
            }
            [o appendFormat:@" UIDevice battery monitoring %d;", [UIDevice currentDevice].batteryMonitoringEnabled];
        }
        id ui = DMSBManager("SBUIController");
        for (NSString *s in @[@"batteryCapacityAsPercentage", @"isOnAC", @"isBatteryCharging", @"batteryCapacity"]) {
            SEL sel = NSSelectorFromString(s); Method m = ui ? class_getInstanceMethod(object_getClass(ui), sel) : NULL;
            if (!m) { [o appendFormat:@" SBUIController -%@: none;", s]; continue; }
            const char *t = method_getTypeEncoding(m);
            if (t[0] == 'B' || t[0] == 'c') [o appendFormat:@" -%@ = %d;", s, ((BOOL (*)(id, SEL))objc_msgSend)(ui, sel)];
            else if (t[0] == 'i' || t[0] == 'q' || t[0] == 'l') [o appendFormat:@" -%@ = %lld;", s, (long long)((long long (*)(id, SEL))objc_msgSend)(ui, sel)];
            else if (t[0] == 'f' || t[0] == 'd') [o appendFormat:@" -%@ (%s);", s, t];
            else [o appendFormat:@" -%@ (%s);", s, t];
        }
        UIImage *g = [UIImage systemImageNamed:@"switch.2"];
        [o appendFormat:@"\n  switch.2: %@", g ? NSStringFromCGSize(g.size) : @"MISSING"];
        Class glyph = objc_getClass("_UIBatteryView");
        for (UIView *fg in gCopies.allObjects) {
            if (!fg.window || fg.window.hidden || fg.bounds.size.width < 300.0) continue;
            NSArray *views = DMBattItemViews(fg);
            [o appendFormat:@"\n  copy %p in %@ (alpha %.2f): battery views %lu, rect %@, button %@ hidden %d; regions:", fg, NSStringFromClass([fg.window class]), DMEffectiveAlpha(fg), (unsigned long)views.count,
                NSStringFromCGRect(DMBattItemRect(fg, views)), NSStringFromCGRect(((UIView *)objc_getAssociatedObject(fg, kBattButtonKey)).frame), ((UIView *)objc_getAssociatedObject(fg, kBattButtonKey)).hidden];
            id regions = DMCall(fg.superview, @"regions");
            if ([regions isKindOfClass:[NSDictionary class]]) for (id rid in regions) {
                id list = DMCall(regions[rid], @"displayItems");
                [o appendFormat:@"\n    region %@ (%@):", rid, NSStringFromClass([list class])];
                if ([list conformsToProtocol:@protocol(NSFastEnumeration)]) for (id di in list) {
                    id it = DMCall(di, @"item"), v = DMCall(di, @"view"), iid = DMCall(di, @"identifier");
                    [o appendFormat:@" %@<%@ %@ %@>", iid, it ? NSStringFromClass([it class]) : @"-", v ? NSStringFromClass([v class]) : @"-",
                        [v isKindOfClass:[UIView class]] ? NSStringFromCGRect([(UIView *)v convertRect:((UIView *)v).bounds toView:fg]) : @"-"];
                }
            }
            NSMutableArray *todo = [NSMutableArray arrayWithArray:DMTrailingContainer(fg).subviews ?: @[]];
            [o appendString:@"\n    trailing:"];
            for (NSUInteger i = 0; i < todo.count && i < 40; i++) {
                UIView *v = todo[i];
                [o appendFormat:@" %@%@ %@ ax %d;", NSStringFromClass([v class]), glyph && [v isKindOfClass:glyph] ? @"(battery)" : @"", NSStringFromCGRect([v convertRect:v.bounds toView:fg]), v.isAccessibilityElement];
                [todo addObjectsFromArray:v.subviews];
            }
            break;
        }
        DMLog(o);
        return YES;
    }
    if ([cmd isEqualToString:@"battmenu_ax"]) {   // the bar's accessibility elements as VoiceOver gets them (labels and values only; read-only)
        for (UIView *fg in gCopies.allObjects) {
            if (!fg.window || fg.window.hidden || fg.bounds.size.width < 300.0 || DMEffectiveAlpha(fg) < 0.5) continue;
            NSMutableString *o = [NSMutableString stringWithFormat:@"[battmenu] accessibility of copy %p:", fg];
            NSMutableArray *todo = [NSMutableArray arrayWithObject:fg.superview ?: fg];
            for (NSUInteger i = 0; i < todo.count && i < 200; i++) {
                id e = todo[i];
                if ([e isAccessibilityElement]) [o appendFormat:@" [%@: %@ / %@]", NSStringFromClass([e class]), [e accessibilityLabel], [e accessibilityValue]];
                NSArray *kids = [e accessibilityElements];
                if (kids.count) [todo addObjectsFromArray:kids];
                else if ([e isKindOfClass:[UIView class]] && ![e isAccessibilityElement]) [todo addObjectsFromArray:((UIView *)e).subviews];
            }
            DMLog(o);
            break;
        }
        return YES;
    }
    return NO;
}
#endif

// ==== END SECTION: BatteryMenu ====

// ==== SECTION: AirPodsMenu ====
// AirPodsMenu.h -- the AirPods menu (MacStatusBar&Dock 1.8.8.1; plans/airpods-menu.md, design v2 and its check), included into StatusBar.x right
// after CC18Tiles.h. Settings > Status Bar > AirPods Menu (pref airpodsMenu, on unless switched off, updaters too: DMAirPodsApplyPref).
//  - An invisible button of ours sits over iPadOS's own AirPods item in the menu bar (its Bluetooth item, whenever it shows headphones: their
//    glyph alone, as iPadOS 17/18 show AirPods, or the glyph with their level; 1.8.8.1.1), found through the bar's own regions as the battery's
//    views are (DMAPItemViews). iPadOS keeps drawing the item. A pointer click or a finger tap on it opens a Mac-style menu under it instead of
//    the status icons' region action (StatusBar.x DMPointOverOurControl). A Bluetooth indicator that is not headphones' gets no button
//    (common/AirPodsMenu.h MSBDAirPodsItemIsHeadphones). The button never overlaps the battery's own (MSBDAirPodsButtonSpan).
//  - Where iPadOS draws no item for connected headphones (15.6.1 with real AirPods; 1.8.8.2), the bar draws a headphones icon of its own where
//    the status icons start, the same button over it (MSBDAirPodsOwnIcon, DMAirPodsLayoutOwnIcon): never two icons. On 15/16 only, a moment
//    after the headphones come (17/18 draw their own glyph for them).
//  - The menu, in macOS's order: the headphones' name; their battery as BatteryCenter gives it (Left and Right as one level when it merges them,
//    apart when it splits them, and the Case), or one level at the heading's right; Noise Control with only the modes they offer, while they are
//    the audio output; Disconnect; Bluetooth Settings…. Two sets: a block each. They drop while it is open: Not Connected and Connect.
//  - The data, three caches: the headphones (BluetoothManager, main thread: read at the menu's open, when VoiceOver asks for the button's value
//    and on Bluetooth's notifications while it is open); the battery records (BatteryCenter, pushed to an observer of ours on our own queue, as
//    SpringBoard's own accessory battery monitor gets them: never a power-source read on the main thread); the route (MediaRemote's system route,
//    Control Center's own path: read at the open, on its notification and after a mode change). No timer.
//  - Every private call is asked first through a table of the exact types (kDMAPNeeds, DMAPCheck) and again on the object's own class before it
//    is made; a part whose rows are not all there is never called and its rows are hidden; a throw turns its part off until the next respring.
//    Never called: BatteryCenter's shared instance and its notification name (neither exists from 15 on), BluetoothDevice's battery status
//    struct call (its size changed between 15 and 18), the leader device getter (a void pointer on 15), key-value reads.
//  - Its rules are plain C in common/AirPodsMenu.h (Mac-tested, tools/test-airpodsmenu.sh); the Objective-C side only reads, turns rows into
//    views and acts. Apple's private calls are made only from functions named DMAP..., so a crash there is blamed on the AirPods Menu.
// Logs never name a device: a short hash (DMWiFiTag), counts, parts bits, levels and mode strings.
#import "../common/AirPodsMenu.h"

static const void *kAPMenuLabelKey = &kAPMenuLabelKey, *kAPMenuPillKey = &kAPMenuPillKey;   // (DMPresentMenu: no title label or pill, as the battery menu)
static const void *kAPAXWasKey = &kAPAXWasKey, *kAPCoveredKey = &kAPCoveredKey, *kAPShownKey = &kAPShownKey;
static const CGFloat kAPStripRowH = 34.0, kAPSectionRowH = 24.0;   // (at Small: the battery menu's switch row's and the Wi-Fi menu's heading's)
#define DMAP_BM "/System/Library/PrivateFrameworks/BluetoothManager.framework/BluetoothManager"
#define DMAP_BC "/System/Library/PrivateFrameworks/BatteryCenter.framework/BatteryCenter"
#define DMAP_MP "/System/Library/Frameworks/MediaPlayer.framework/MediaPlayer"
#define DMAP_MR "/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote"

// ---- the type table: what the menu asks, with the types read in the iPadOS 17.6.1 and 18.2 decompiles and on this Mac (BOOL is B on arm64);
// D0 reads them on all four iPads (podmenu_probe) ----
typedef struct { const char *cls, *sel, *enc; BOOL meta; int part; } DMAPNeedRow;
enum { kDMAPPartHeadset = 0, kDMAPPartParts, kDMAPPartNoise, kDMAPParts };
static const DMAPNeedRow kDMAPNeeds[] = {
    { "BluetoothManager", "sharedInstance", "@16@0:8", YES, kDMAPPartHeadset },
    { "BluetoothManager", "connectedDevices", "@16@0:8", NO, kDMAPPartHeadset },
    { "BluetoothDevice", "name", "@16@0:8", NO, kDMAPPartHeadset },
    { "BluetoothDevice", "address", "@16@0:8", NO, kDMAPPartHeadset },
    { "BluetoothDevice", "connected", "B16@0:8", NO, kDMAPPartHeadset },
    { "BluetoothDevice", "connect", "v16@0:8", NO, kDMAPPartHeadset },
    { "BluetoothDevice", "disconnect", "v16@0:8", NO, kDMAPPartHeadset },
    { "BluetoothDevice", "supportsBatteryLevel", "B16@0:8", NO, kDMAPPartHeadset },
    { "BluetoothDevice", "batteryLevel", "i16@0:8", NO, kDMAPPartHeadset },
    { "BluetoothDevice", "productId", "I16@0:8", NO, kDMAPPartHeadset },
    { "BluetoothDevice", "isAppleAudioDevice", "B16@0:8", NO, kDMAPPartHeadset },
    { "BCBatteryDeviceController", "init", "@16@0:8", NO, kDMAPPartParts },
    { "BCBatteryDeviceController", "addBatteryDeviceObserver:queue:", "v32@0:8@16@24", NO, kDMAPPartParts },
    { "BCBatteryDeviceController", "removeBatteryDeviceObserver:", "v24@0:8@16", NO, kDMAPPartParts },
    { "BCBatteryDevice", "parts", "Q16@0:8", NO, kDMAPPartParts },
    { "BCBatteryDevice", "percentCharge", "q16@0:8", NO, kDMAPPartParts },
    { "BCBatteryDevice", "isCharging", "B16@0:8", NO, kDMAPPartParts },
    { "BCBatteryDevice", "isInternal", "B16@0:8", NO, kDMAPPartParts },
    { "BCBatteryDevice", "groupName", "@16@0:8", NO, kDMAPPartParts },
    { "BCBatteryDevice", "matchIdentifier", "@16@0:8", NO, kDMAPPartParts },
    { "BCBatteryDevice", "productIdentifier", "q16@0:8", NO, kDMAPPartParts },
    { "MPAVRoutingController", "systemRoute", "@16@0:8", YES, kDMAPPartNoise },
    { "MPAVEndpointRoute", "endpointObject", "@16@0:8", NO, kDMAPPartNoise },
    { "MRAVEndpoint", "outputDevices", "@16@0:8", NO, kDMAPPartNoise },
    { "MRAVEndpoint", "setListeningMode:outputDeviceUID:queue:completion:", "v48@0:8@16@24@32@?40", NO, kDMAPPartNoise },
    { "MRAVOutputDevice", "uid", "@16@0:8", NO, kDMAPPartNoise },
    { "MRAVOutputDevice", "deviceType", "I16@0:8", NO, kDMAPPartNoise },
    { "MRAVOutputDevice", "currentBluetoothListeningMode", "@16@0:8", NO, kDMAPPartNoise },
    { "MRAVOutputDevice", "availableBluetoothListeningModes", "@16@0:8", NO, kDMAPPartNoise },
};
static BOOL gAPPart[kDMAPParts];
static BOOL gAPChecked = NO, gAPSourcesStarted = NO;
static NSString *gAPRouteNote = nil;   // (MediaPlayer's own route change notification name, from its constant; nil: not observed)
static BOOL DMAPRowOK(const DMAPNeedRow *r) {
    Class c = objc_getClass(r->cls);
    Method m = !c ? NULL : r->meta ? class_getClassMethod(c, sel_registerName(r->sel)) : class_getInstanceMethod(c, sel_registerName(r->sel));
    const char *t = m ? method_getTypeEncoding(m) : NULL;
    return t && !strcmp(t, r->enc);
}
static NSString *DMAPFrameworkString(const char *framework, const char *symbol) {   // (an exported NSString constant, nil where it is not)
    void *h = dlopen(framework, RTLD_LAZY | RTLD_NOLOAD) ?: dlopen(framework, RTLD_LAZY);
    void **p = h ? dlsym(h, symbol) : NULL;
    id s = p ? (__bridge id)*p : nil;
    return [s isKindOfClass:[NSString class]] ? s : nil;
}
// Once, on the main thread, the first time a button is placed (outside the layout pass) or the menu opens: a framework whose class is missing is
// opened then, never earlier and never from a constructor.
static void DMAPCheck(void) {
    if (gAPChecked) return;
    gAPChecked = YES;
    if (!objc_getClass("BluetoothManager")) dlopen(DMAP_BM, RTLD_LAZY);
    if (!objc_getClass("BCBatteryDeviceController")) dlopen(DMAP_BC, RTLD_LAZY);
    if (!objc_getClass("MPAVRoutingController")) dlopen(DMAP_MP, RTLD_LAZY);
    if (!objc_getClass("MRAVEndpoint")) dlopen(DMAP_MR, RTLD_LAZY);
    for (int p = 0; p < kDMAPParts; p++) gAPPart[p] = YES;
    NSMutableArray *missing = [NSMutableArray array];
    for (size_t i = 0; i < sizeof(kDMAPNeeds) / sizeof(kDMAPNeeds[0]); i++) {
        if (DMAPRowOK(&kDMAPNeeds[i])) continue;
        gAPPart[kDMAPNeeds[i].part] = NO;
        [missing addObject:[NSString stringWithFormat:@"%c[%s %s]", kDMAPNeeds[i].meta ? '+' : '-', kDMAPNeeds[i].cls, kDMAPNeeds[i].sel]];
    }
    gAPRouteNote = DMAPFrameworkString(DMAP_MP, "MPAVRouteDidChangeNotification");
    DMLog([NSString stringWithFormat:@"[podmenu] API: headphones %d, battery records %d, noise control %d (route notification %@)%@", gAPPart[kDMAPPartHeadset],
        gAPPart[kDMAPPartParts], gAPPart[kDMAPPartNoise], gAPRouteNote ? @"found" : @"none",
        missing.count ? [@"; missing: " stringByAppendingString:[missing componentsJoinedByString:@", "]] : @""]);
}
static void DMAPPartFailed(int part, NSException *e) {   // (a throw: that part off until the next respring, said once)
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!gAPPart[part]) return;
        gAPPart[part] = NO;
        DMLog([NSString stringWithFormat:@"[podmenu] part %d threw (%@): off until the next respring", part, e.name]);
    });
}
// A method of exactly these types on this object's own class (the objects are subclasses: concrete and distant endpoints and devices).
static BOOL DMAPTypes(id obj, SEL sel, const char *types) {
    Method m = obj ? class_getInstanceMethod(object_getClass(obj), sel) : NULL;
    const char *t = m ? method_getTypeEncoding(m) : NULL;
    return t && !strcmp(t, types);
}
static id DMAPObj(id obj, SEL sel) { return DMAPTypes(obj, sel, "@16@0:8") ? ((id (*)(id, SEL))objc_msgSend)(obj, sel) : nil; }
static NSString *DMAPStr(id obj, SEL sel) { id s = DMAPObj(obj, sel); return [s isKindOfClass:[NSString class]] ? s : nil; }
static void DMAPCopyStr(char *dst, size_t n, NSString *s) {   // (cut, if it must be, before a whole UTF-8 character: a name always comes back as a string)
    const char *u = s.UTF8String ?: "";
    size_t l = strlen(u);
    if (!n) return;
    if (l >= n) { l = n - 1; while (l > 0 && ((unsigned char)u[l] & 0xC0) == 0x80) l--; }
    memcpy(dst, u, l); dst[l] = 0;
}

// ---- the headphones (BluetoothManager: SpringBoard's own shared instance, main thread only) ----
@interface DMAPHeadsetRec : NSObject
@property (nonatomic, copy) NSString *name, *address;
@property (nonatomic) long long productId;
@property (nonatomic) int level;
@property (nonatomic) BOOL apple, connected, fake;
@property (nonatomic) BOOL phones;   // (headphones: common/AirPodsMenu.h MSBDAirPodsCountsAsHeadphones -- our own icon's, 1.8.8.2)
@property (nonatomic, strong) id device;   // (the BluetoothDevice: Connect and Disconnect; nil for a test device)
@end
@implementation DMAPHeadsetRec
@end
// The route's output devices (main thread), as plain values.
@interface DMAPRouteRec : NSObject
@property (nonatomic, copy) NSString *uid;
@property (nonatomic) unsigned type, modes;
@property (nonatomic) int current;
@end
@implementation DMAPRouteRec
@end
#if DEBUG
static int gAPFake = 0;   // (tests: podfake_<kind> -- the three caches made up, iPadOS's item shown through sbfakebt_; 0: the real state)
static NSMutableArray<DMAPHeadsetRec *> *gAPFakeHeadsets;
static NSData *gAPFakeParts;
static NSMutableArray<DMAPRouteRec *> *gAPFakeRoute;
static BOOL gAPFakeErr = NO;   // (podfake_err: the next mode change fails)
static unsigned gAPFakePartsOff = 0;   // (podfake_part_<h|p|n>_<0|1>: a part shown as missing, for the rows of each part off)
static BOOL gAPFakeGlyphOnly = NO;   // (podfake_bar_<glyph|level>: iPadOS's item for the made-up headphones as the glyph alone, or with their level)
static BOOL gAPFakeNoItem = NO;   // (podfake_bar_none, 1.8.8.2: no item for them at all, as iPadOS 15.6.1 shows real AirPods: our own icon's case)
static void DMAPFakeShowItem(void);   // (below: iPadOS's item comes or goes with the made-up headphones, through sbfakebt_)
#endif
static unsigned gAPReadCount = 0;   // (what the probe shows: how many devices are listed, how many of them report a battery level, are headphones
static unsigned gAPBattDevices = 0, gAPAppleAudio = 0, gAPHeadphoneTypes = 0;   //  by iPadOS's type, are Apple's audio)
static NSArray<DMAPHeadsetRec *> *DMAPReadHeadsets(void) {
#if DEBUG
    if (gAPFake) { NSMutableArray *o = [NSMutableArray array]; for (DMAPHeadsetRec *h in gAPFakeHeadsets) if (h.connected) [o addObject:h]; return o; }
#endif
    if (!gAPPart[kDMAPPartHeadset]) return @[];
    NSMutableArray<DMAPHeadsetRec *> *out = [NSMutableArray array];
    @try {
        static SEL sShared, sConnected, sName, sAddr, sIsConn, sSupports, sLevel, sPid, sApple, sType;
        static dispatch_once_t once;
        dispatch_once(&once, ^{
            sShared = NSSelectorFromString(@"sharedInstance"); sConnected = NSSelectorFromString(@"connectedDevices"); sName = NSSelectorFromString(@"name");
            sAddr = NSSelectorFromString(@"address"); sIsConn = NSSelectorFromString(@"connected"); sSupports = NSSelectorFromString(@"supportsBatteryLevel");
            sLevel = NSSelectorFromString(@"batteryLevel"); sPid = NSSelectorFromString(@"productId"); sApple = NSSelectorFromString(@"isAppleAudioDevice");
            sType = NSSelectorFromString(@"type");
        });
        id bt = ((id (*)(id, SEL))objc_msgSend)((id)objc_getClass("BluetoothManager"), sShared);
        NSArray *list = DMAPObj(bt, sConnected);
        if (![list isKindOfClass:[NSArray class]]) return @[];
        Class dc = objc_getClass("BluetoothDevice");
        unsigned batt = 0, apple = 0, phones = 0;
        for (id d in list) {
            if (![d isKindOfClass:dc] || out.count >= MSBD_AP_MAX_HEADSETS) continue;
            if (!DMAPTypes(d, sSupports, "B16@0:8") || !DMAPTypes(d, sIsConn, "B16@0:8") || !DMAPTypes(d, sLevel, "i16@0:8") || !DMAPTypes(d, sPid, "I16@0:8") || !DMAPTypes(d, sApple, "B16@0:8")) continue;
            BOOL typeRead = DMAPTypes(d, sType, "i16@0:8") || DMAPTypes(d, sType, "I16@0:8");   // (iPadOS's headphones rule; not asked where it has another type)
            int type = typeRead ? ((int (*)(id, SEL))objc_msgSend)(d, sType) : 0;
            BOOL level = ((BOOL (*)(id, SEL))objc_msgSend)(d, sSupports);
            if (!MSBDAirPodsListsDevice(((BOOL (*)(id, SEL))objc_msgSend)(d, sIsConn), level, typeRead, type)) continue;   // (connected: headphones, or a level)
            DMAPHeadsetRec *h = [DMAPHeadsetRec new];
            h.name = DMAPStr(d, sName) ?: @""; h.address = DMAPStr(d, sAddr) ?: @"";
            h.level = level ? ((int (*)(id, SEL))objc_msgSend)(d, sLevel) : -1;   // (no level reported: BatteryCenter's records, else "--")
            h.productId = ((unsigned (*)(id, SEL))objc_msgSend)(d, sPid);
            h.apple = ((BOOL (*)(id, SEL))objc_msgSend)(d, sApple);
            h.phones = MSBDAirPodsCountsAsHeadphones(typeRead, type, h.apple);
            h.connected = YES; h.device = d;
            if (level) batt++;
            if (MSBDAirPodsIsHeadphonesType(typeRead, type)) phones++;
            if (h.apple) apple++;
            [out addObject:h];
        }
        gAPBattDevices = batt; gAPAppleAudio = apple; gAPHeadphoneTypes = phones; gAPReadCount++;
    } @catch (NSException *e) { DMAPPartFailed(kDMAPPartHeadset, e); return @[]; }
    return out;
}

// ---- the battery records (BatteryCenter: one controller and one observer of ours, both kept -- it holds observers weakly --, called on our own
// serial queue; the records copied there into plain values and handed to the main thread). Added the first time a button is placed; removed, and
// the records forgotten, when the switch goes off; added again on the next main-queue turn when it comes back on (BatteryCenter delivers the
// list at once). Never from a constructor. ----
@interface DMAPBatteryWatch : NSObject
@property (nonatomic) unsigned gen;
- (void)connectedDevicesDidChange:(NSArray *)devices;
@end
static id gAPBCController = nil;
static DMAPBatteryWatch *gAPBatteryWatch = nil;
static unsigned gAPPartsGen = 0, gAPPartsDeliveries = 0, gAPPartsInternal = 0;
static NSData *gAPParts = nil;   // (MSBDAPPart records, BatteryCenter's last list; nil: none yet)
static void DMAPMenuChanged(void);
static dispatch_queue_t DMAPQueue(void) {
    static dispatch_queue_t q;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ q = dispatch_queue_create("com.besiktasliseba.macstatusbar.airpods", DISPATCH_QUEUE_SERIAL); });
    return q;
}
static NSData *DMAPPartsCopy(NSArray *devices, unsigned *internal) {
    static SEL sParts, sPct, sChg, sInt, sGroup, sMatch, sPid;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        sParts = NSSelectorFromString(@"parts"); sPct = NSSelectorFromString(@"percentCharge"); sChg = NSSelectorFromString(@"isCharging");
        sInt = NSSelectorFromString(@"isInternal"); sGroup = NSSelectorFromString(@"groupName"); sMatch = NSSelectorFromString(@"matchIdentifier");
        sPid = NSSelectorFromString(@"productIdentifier");
    });
    NSMutableData *d = [NSMutableData data];
    Class dc = objc_getClass("BCBatteryDevice");
    *internal = 0;
    if (![devices isKindOfClass:[NSArray class]]) return d;
    for (id x in devices) {
        if (![x isKindOfClass:dc] || d.length / sizeof(MSBDAPPart) >= MSBD_AP_MAX_PARTS) continue;
        if (!DMAPTypes(x, sParts, "Q16@0:8") || !DMAPTypes(x, sPct, "q16@0:8") || !DMAPTypes(x, sChg, "B16@0:8") || !DMAPTypes(x, sInt, "B16@0:8")
            || !DMAPTypes(x, sPid, "q16@0:8")) continue;
        if (((BOOL (*)(id, SEL))objc_msgSend)(x, sInt)) { (*internal)++; continue; }   // (the iPad's own battery)
        MSBDAPPart p; memset(&p, 0, sizeof p);
        p.parts = ((unsigned long long (*)(id, SEL))objc_msgSend)(x, sParts);
        long long pct = ((long long (*)(id, SEL))objc_msgSend)(x, sPct);
        p.percent = pct < -1 ? -1 : pct > 1000 ? 1000 : (int)pct;
        p.charging = ((BOOL (*)(id, SEL))objc_msgSend)(x, sChg);
        p.productId = ((long long (*)(id, SEL))objc_msgSend)(x, sPid);
        DMAPCopyStr(p.groupName, sizeof p.groupName, DMAPStr(x, sGroup));
        DMAPCopyStr(p.matchId, sizeof p.matchId, DMAPStr(x, sMatch));
        [d appendBytes:&p length:sizeof p];
    }
    return d;
}
@implementation DMAPBatteryWatch
- (void)connectedDevicesDidChange:(NSArray *)devices {   // (on our queue)
    unsigned gen = self.gen, internal = 0;
    NSData *d = nil;
    @try { d = DMAPPartsCopy(devices, &internal); } @catch (NSException *e) { DMAPPartFailed(kDMAPPartParts, e); return; }
    dispatch_async(dispatch_get_main_queue(), ^{
        if (gen != gAPPartsGen || !gAPBatteryWatch) return;   // (removed since, or added again: not this one's)
        gAPParts = d; gAPPartsDeliveries++; gAPPartsInternal = internal;
        DMAPMenuChanged();
    });
}
@end
static void DMAPPartsStart(void) {   // (main thread)
    if (!gAirPodsMenuOn || !gAPChecked || !gAPPart[kDMAPPartParts] || gAPBatteryWatch) return;
    @try {
        Class c = objc_getClass("BCBatteryDeviceController");
        id ctl = [[c alloc] init];
        SEL add = NSSelectorFromString(@"addBatteryDeviceObserver:queue:"), rem = NSSelectorFromString(@"removeBatteryDeviceObserver:");
        if (!DMAPTypes(ctl, add, "v32@0:8@16@24") || !DMAPTypes(ctl, rem, "v24@0:8@16")) { DMLog(@"[podmenu] BatteryCenter's controller has other types here: no battery records"); return; }
        DMAPBatteryWatch *w = [DMAPBatteryWatch new];
        w.gen = ++gAPPartsGen;
        gAPBCController = ctl; gAPBatteryWatch = w;
        ((void (*)(id, SEL, id, id))objc_msgSend)(ctl, add, w, DMAPQueue());
        DMLog(@"[podmenu] BatteryCenter's records observed");
    } @catch (NSException *e) { gAPBatteryWatch = nil; gAPBCController = nil; DMAPPartFailed(kDMAPPartParts, e); }
}
static void DMAPPartsStop(void) {   // (main thread)
    gAPPartsGen++;   // (a delivery on its way is dropped)
    gAPParts = nil;
    if (!gAPBatteryWatch) return;
    @try { ((void (*)(id, SEL, id))objc_msgSend)(gAPBCController, NSSelectorFromString(@"removeBatteryDeviceObserver:"), gAPBatteryWatch); }
    @catch (NSException *e) { DMAPPartFailed(kDMAPPartParts, e); }
    gAPBatteryWatch = nil; gAPBCController = nil;
    DMLog(@"[podmenu] BatteryCenter's records no longer observed");
}
static NSData *DMAPPartsNow(void) {
#if DEBUG
    if (gAPFake) return gAPFakeParts;
#endif
    return gAPParts;
}

// ---- the route (MediaRemote's system route, as Control Center reads it: on the main thread, at events only) ----
static id gAPSystemRoute = nil;   // (+[MPAVRoutingController systemRoute], made once and kept, as Control Center does)
static double gAPRouteReadMs = -1;
static id DMAPSystemRoute(void) {
    if (gAPSystemRoute || !gAPPart[kDMAPPartNoise]) return gAPSystemRoute;
    @try {
        id r = ((id (*)(id, SEL))objc_msgSend)((id)objc_getClass("MPAVRoutingController"), NSSelectorFromString(@"systemRoute"));
        if (DMAPTypes(r, NSSelectorFromString(@"endpointObject"), "@16@0:8")) gAPSystemRoute = r;
        else DMLog(@"[podmenu] the system route has other types here: no noise control");
    } @catch (NSException *e) { DMAPPartFailed(kDMAPPartNoise, e); }
    return gAPSystemRoute;
}
static id DMAPEndpoint(void) {
    id r = DMAPSystemRoute();
    return r ? DMAPObj(r, NSSelectorFromString(@"endpointObject")) : nil;
}
static NSArray<DMAPRouteRec *> *DMAPReadRoute(void) {
#if DEBUG
    if (gAPFake) {   // (copies: the tick a tap moves at once is the menu's, not the test device's)
        NSMutableArray *o = [NSMutableArray array];
        for (DMAPRouteRec *f in gAPFakeRoute) { DMAPRouteRec *r = [DMAPRouteRec new]; r.uid = f.uid; r.type = f.type; r.modes = f.modes; r.current = f.current; [o addObject:r]; }
        return o;
    }
#endif
    if (!gAPPart[kDMAPPartNoise]) return @[];
    NSMutableArray<DMAPRouteRec *> *out = [NSMutableArray array];
    CFTimeInterval t0 = CACurrentMediaTime();
    @try {
        static SEL sDevs, sUID, sType, sCur, sAvail;
        static dispatch_once_t once;
        dispatch_once(&once, ^{
            sDevs = NSSelectorFromString(@"outputDevices"); sUID = NSSelectorFromString(@"uid"); sType = NSSelectorFromString(@"deviceType");
            sCur = NSSelectorFromString(@"currentBluetoothListeningMode"); sAvail = NSSelectorFromString(@"availableBluetoothListeningModes");
        });
        NSArray *devs = DMAPObj(DMAPEndpoint(), sDevs);
        if (![devs isKindOfClass:[NSArray class]]) return @[];
        for (id dev in devs) {
            if (out.count >= MSBD_AP_MAX_ROUTE) break;
            if (!DMAPTypes(dev, sUID, "@16@0:8") || !DMAPTypes(dev, sType, "I16@0:8") || !DMAPTypes(dev, sCur, "@16@0:8") || !DMAPTypes(dev, sAvail, "@16@0:8")) continue;
            DMAPRouteRec *r = [DMAPRouteRec new];
            r.uid = DMAPStr(dev, sUID) ?: @"";
            r.type = ((unsigned (*)(id, SEL))objc_msgSend)(dev, sType);
            NSArray *avail = DMAPObj(dev, sAvail);
            unsigned mask = 0;
            if ([avail isKindOfClass:[NSArray class]]) for (id m in avail) if ([m isKindOfClass:[NSString class]]) { int i = MSBDAirPodsModeIndex([m UTF8String]); if (i >= 0) mask |= 1u << i; }
            r.modes = mask;
            NSString *cur = DMAPStr(dev, sCur);
            r.current = cur ? MSBDAirPodsModeIndex(cur.UTF8String) : -1;
            [out addObject:r];
        }
    } @catch (NSException *e) { DMAPPartFailed(kDMAPPartNoise, e); return @[]; }
    gAPRouteReadMs = (CACurrentMediaTime() - t0) * 1000.0;
    return out;
}

// ---- the open menu's state ----
static BOOL gAPMenuOpen = NO;
static __weak UIView *gAPPanel = nil;
static uint64_t gAPMenuSig = 0;
static NSMutableArray<DMAPHeadsetRec *> *gAPMenuHeadsets = nil;   // (the headphones the open menu lists: those it opened with -- kept, Not Connected, when they go -- and any that came since)
static NSArray<DMAPRouteRec *> *gAPRoute = nil;
static BOOL gAPNoiseError = NO;
static unsigned gAPModesPending = 0;
static void DMAPMergeHeadsets(NSArray<DMAPHeadsetRec *> *now) {
    if (!gAPMenuHeadsets) gAPMenuHeadsets = [NSMutableArray array];
    for (NSUInteger i = 0; i < gAPMenuHeadsets.count; i++) {
        DMAPHeadsetRec *was = gAPMenuHeadsets[i], *is = nil;
        for (DMAPHeadsetRec *h in now) if ([h.address isEqualToString:was.address]) { is = h; break; }
        if (is) gAPMenuHeadsets[i] = is;
        else was.connected = NO;
    }
    for (DMAPHeadsetRec *h in now) {
        BOOL known = NO;
        for (DMAPHeadsetRec *w in gAPMenuHeadsets) if ([w.address isEqualToString:h.address]) { known = YES; break; }
        if (!known && gAPMenuHeadsets.count < MSBD_AP_MAX_HEADSETS) [gAPMenuHeadsets addObject:h];
    }
}
static BOOL DMAPPartOn(int part) {
#if DEBUG
    if (gAPFake) return !(gAPFakePartsOff & (1u << part));
#endif
    return gAPChecked && gAPPart[part];
}
// The plain-C state from the caches (common/AirPodsMenu.h builds the blocks and the rows from it).
static void DMAPFillState(MSBDAPState *st, NSArray<DMAPHeadsetRec *> *heads, NSArray<DMAPRouteRec *> *route, BOOL err) {
    memset(st, 0, sizeof *st);
    st->headsetPart = DMAPPartOn(kDMAPPartHeadset); st->partsPart = DMAPPartOn(kDMAPPartParts); st->noisePart = DMAPPartOn(kDMAPPartNoise);
    for (DMAPHeadsetRec *h in heads) {
        if (st->nheadsets >= MSBD_AP_MAX_HEADSETS) break;
        MSBDAPHeadset *o = &st->headsets[st->nheadsets++];
        DMAPCopyStr(o->name, sizeof o->name, h.name);
        DMAPCopyStr(o->shown, sizeof o->shown, h.name.length ? MSBDShotBTName(h.name) : @"");
        DMAPCopyStr(o->address, sizeof o->address, h.address);
        o->productId = h.productId; o->level = h.level; o->connected = h.connected;
    }
    NSData *parts = DMAPPartsNow();
    st->nparts = (int)MIN((NSUInteger)MSBD_AP_MAX_PARTS, parts.length / sizeof(MSBDAPPart));
    if (st->nparts) memcpy(st->parts, parts.bytes, st->nparts * sizeof(MSBDAPPart));
    for (DMAPRouteRec *r in route) {
        if (st->nroute >= MSBD_AP_MAX_ROUTE) break;
        MSBDAPRouteDev *o = &st->route[st->nroute++];
        o->type = r.type; DMAPCopyStr(o->uid, sizeof o->uid, r.uid); o->modes = r.modes; o->current = r.current;
    }
    st->noiseError = err;
}

// ---- the menu's own rows ----
// The headphones' name, a Mac menu's heading (semibold, not a tap target); its level at the right when there is no strip.
@interface DMAPHeaderRow : DMRow
@end
@implementation DMAPHeaderRow
- (instancetype)initWithTitle:(NSString *)title level:(NSString *)level {
    self = [super initWithTitle:title enabled:NO handler:nil];
    if (!self) return nil;
    self.label.font = [UIFont systemFontOfSize:DMMenuTextPt() weight:UIFontWeightSemibold];
    if (level.length) self.hint = level;
    return self;
}
- (void)refresh { [super refresh]; self.label.textColor = [UIColor labelColor]; self.hintLabel.textColor = [UIColor secondaryLabelColor]; }
- (NSString *)accessibilityValue { return self.hint; }
- (UIAccessibilityTraits)accessibilityTraits { return UIAccessibilityTraitHeader; }
@end
// "Noise Control": a small grey section heading, as the Wi-Fi menu's.
@interface DMAPSectionRow : DMRow
@end
@implementation DMAPSectionRow
- (instancetype)initWithTitle:(NSString *)title {
    self = [super initWithTitle:title enabled:NO handler:nil];
    if (self) self.label.font = [UIFont systemFontOfSize:MSBDMenuTextScaled(DMMenuSize(), 12.0) weight:UIFontWeightSemibold];
    return self;
}
- (CGFloat)dmRowHeight { return MSBDMenuRowScaled(DMMenuSize(), kAPSectionRowH); }
- (void)refresh { [super refresh]; self.label.textColor = [UIColor secondaryLabelColor]; }
- (UIAccessibilityTraits)accessibilityTraits { return UIAccessibilityTraitHeader; }
@end
// A grey line that only says something ("Not Connected", "Couldn't Change Noise Control").
@interface DMAPInfoRow : DMRow
@end
@implementation DMAPInfoRow
- (instancetype)initWithText:(NSString *)text { return [super initWithTitle:text enabled:NO handler:nil]; }
- (void)refresh { [super refresh]; self.label.textColor = [UIColor secondaryLabelColor]; }
@end
// The battery strip: a cell per part BatteryCenter reports now (Left and Right merged, or apart, then the Case), each its glyph (or its word
// where this iPadOS has no such symbol), its level and a bolt while charging. One element for VoiceOver, with the levels as its value.
@interface DMAPStripRow : UIView
@property (nonatomic, copy) NSString *axText;
@end
@implementation DMAPStripRow
- (instancetype)initWithCells:(const MSBDAPCell *)cells count:(int)n {
    self = [super initWithFrame:CGRectZero];
    if (!self) return nil;
    CGFloat pt = DMMenuTextPt();
    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:pt weight:UIImageSymbolWeightRegular];
    for (int i = 0; i < n && i < 4; i++) {
        const char *word = "";
        const char *const *chain = MSBDAirPodsGlyphs(cells[i].kind, &word);
        UIImage *g = nil;
        for (int j = 0; chain && chain[j] && !g; j++) g = [UIImage systemImageNamed:@(chain[j]) withConfiguration:cfg];
        UIView *glyph;
        if (g) { UIImageView *iv = [[UIImageView alloc] initWithImage:[g imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate]]; iv.tintColor = [UIColor labelColor]; glyph = iv; }
        else { UILabel *w = [UILabel new]; w.text = @(word); w.font = [UIFont systemFontOfSize:MSBDMenuTextScaled(DMMenuSize(), 12.0) weight:UIFontWeightSemibold]; w.textColor = [UIColor secondaryLabelColor]; glyph = w; }
        glyph.tag = 100 + i;
        [self addSubview:glyph];
        UILabel *lv = [UILabel new];
        char pc[8]; MSBDAirPodsPercentText(cells[i].percent, pc, sizeof pc);
        lv.text = @(pc); lv.font = [UIFont monospacedDigitSystemFontOfSize:pt weight:UIFontWeightRegular]; lv.textColor = [UIColor labelColor];
        lv.tag = 200 + i;
        [self addSubview:lv];
        if (cells[i].charging) {
            const char *bw = "";
            const char *const *bc = MSBDAirPodsGlyphs(MSBD_AP_GLYPH_CHARGING, &bw);
            UIImage *bolt = bc && bc[0] ? [UIImage systemImageNamed:@(bc[0]) withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:pt - 2.0 weight:UIImageSymbolWeightRegular]] : nil;
            UIView *b;
            if (bolt) { UIImageView *iv = [[UIImageView alloc] initWithImage:[bolt imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate]]; iv.tintColor = [UIColor secondaryLabelColor]; b = iv; }
            else { UILabel *w = [UILabel new]; w.text = @(bw); w.font = [UIFont systemFontOfSize:MSBDMenuTextScaled(DMMenuSize(), 11.0)]; w.textColor = [UIColor secondaryLabelColor]; b = w; }
            b.tag = 300 + i;
            [self addSubview:b];
        }
    }
    char ax[256]; MSBDAirPodsCellsAXText(cells, n, ax, sizeof ax);
    _axText = @(ax);
    for (UIView *v in self.subviews) { v.isAccessibilityElement = NO; v.userInteractionEnabled = NO; }
    return self;
}
- (CGFloat)dmRowHeight { return MSBDMenuRowScaled(DMMenuSize(), kAPStripRowH); }
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat x = 16.0, h = self.bounds.size.height;
    for (int i = 0; i < 4; i++) {
        UIView *g = [self viewWithTag:100 + i], *l = [self viewWithTag:200 + i], *b = [self viewWithTag:300 + i];
        if (!g || !l) break;
        CGSize gs = [g sizeThatFits:CGSizeMake(60, h)], ls = [l sizeThatFits:CGSizeMake(80, h)];
        g.frame = CGRectMake(x, round((h - gs.height) / 2.0), ceil(gs.width), ceil(gs.height)); x += ceil(gs.width) + 5.0;
        l.frame = CGRectMake(x, 0, ceil(ls.width), h); x += ceil(ls.width);
        if (b) { CGSize bs = [b sizeThatFits:CGSizeMake(40, h)]; x += 2.0; b.frame = CGRectMake(x, round((h - bs.height) / 2.0), ceil(bs.width), ceil(bs.height)); x += ceil(bs.width); }
        x += 18.0;
    }
}
- (BOOL)isAccessibilityElement { return YES; }
- (NSString *)accessibilityLabel { return @"Battery"; }
- (NSString *)accessibilityValue { return self.axText; }
- (UIAccessibilityTraits)accessibilityTraits { return UIAccessibilityTraitStaticText; }
@end

// ---- the menu ----
static void DMAPTapMode(NSString *uid, int mode);
static void DMAPConnect(DMAPHeadsetRec *h, BOOL connect);
static NSString *DMAPRowsLog(const MSBDAPState *st, const MSBDAPRow *r, int n) {   // (what a menu shows, names hashed)
    NSMutableArray *o = [NSMutableArray array];
    for (int i = 0; i < n; i++) {
        switch (r[i].kind) {
            case kMSBDAPRowHeading: [o addObject:[NSString stringWithFormat:@"H %@%@%s", strcmp(r[i].text, MSBD_AP_HEADING) ? DMWiFiTag(@(r[i].text)) : @(r[i].text), r[i].value[0] ? @" = " : @"", r[i].value]]; break;
            case kMSBDAPRowStrip: {
                NSMutableString *s = [NSMutableString stringWithString:@"S"];
                for (int c = 0; c < r[i].ncells; c++) [s appendFormat:@" [%d %d%%%@]", r[i].cells[c].kind, r[i].cells[c].percent, r[i].cells[c].charging ? @" +" : @""];
                [o addObject:s]; break;
            }
            case kMSBDAPRowSeparator: [o addObject:@"--"]; break;
            case kMSBDAPRowMode: [o addObject:[NSString stringWithFormat:@"M%@ %s", r[i].checked ? @"*" : @"", r[i].text]]; break;
            default: [o addObject:[NSString stringWithFormat:@"%d %s", r[i].kind, r[i].text]]; break;
        }
    }
    (void)st;
    return [o componentsJoinedByString:@" | "];
}
// The rows from the open menu's caches (or, with no menu open, from a read now: the probe, VoiceOver).
static NSArray *DMAPMenuItems(uint64_t *sigOut, NSString **logOut) {
    MSBDAPState st; MSBDAPBlock blocks[MSBD_AP_MAX_HEADSETS]; MSBDAPRow rows[MSBD_AP_MAX_ROWS];
    NSArray<DMAPHeadsetRec *> *heads = [gAPMenuHeadsets copy] ?: @[];
    NSArray<DMAPRouteRec *> *route = gAPRoute ?: @[];
    DMAPFillState(&st, heads, route, gAPNoiseError);
    int nb = MSBDAirPodsBlocks(&st, blocks, MSBD_AP_MAX_HEADSETS), nr = MSBDAirPodsMenuRows(&st, blocks, nb, rows, MSBD_AP_MAX_ROWS);
    NSMutableArray *items = [NSMutableArray array];
    for (int i = 0; i < nr; i++) {
        const MSBDAPRow *r = &rows[i];
        const MSBDAPBlock *b = r->block >= 0 && r->block < nb ? &blocks[r->block] : NULL;
        DMAPHeadsetRec *head = b && b->headset >= 0 && b->headset < (int)heads.count ? heads[b->headset] : nil;   // (held by its rows: Disconnect acts after the menu is gone)
        NSString *uid = b && b->route >= 0 && b->route < (int)route.count ? route[b->route].uid : nil;
        switch (r->kind) {
            case kMSBDAPRowHeading: [items addObject:[[DMAPHeaderRow alloc] initWithTitle:@(r->text) level:@(r->value)]]; break;
            case kMSBDAPRowStrip: [items addObject:[[DMAPStripRow alloc] initWithCells:r->cells count:r->ncells]]; break;
            case kMSBDAPRowSection: [items addObject:[[DMAPSectionRow alloc] initWithTitle:@(r->text)]]; break;
            case kMSBDAPRowInfo: [items addObject:[[DMAPInfoRow alloc] initWithText:@(r->text)]]; break;
            case kMSBDAPRowMode: {   // (acts in place: the menu stays open, the tick moves at once)
                int mode = r->mode;
                DMRow *row = [[DMRow alloc] initWithTitle:@(r->text) enabled:uid != nil handler:^{ DMAPTapMode(uid, mode); }];
                row.checked = r->checked;
                [items addObject:row];
                break;
            }
            case kMSBDAPRowConnect: { [items addObject:[[DMRow alloc] initWithTitle:@(r->text) enabled:head != nil handler:^{ DMAPConnect(head, YES); }]]; break; }   // (in place)
            case kMSBDAPRowDisconnect: { [items addObject:[[DMRow alloc] initWithTitle:@(r->text) enabled:head != nil handler:DMCloseThen(^{ DMAPConnect(head, NO); })]]; break; }
            case kMSBDAPRowSettings: { [items addObject:[[DMRow alloc] initWithTitle:@(r->text) enabled:YES handler:DMCloseThen(^{ DMOpenURL(@"prefs:root=Bluetooth", @"bluetooth settings (airpods menu)"); })]]; break; }
            default: [items addObject:[NSNull null]]; break;
        }
    }
    if (sigOut) *sigOut = MSBDAirPodsSignature(rows, nr);
    if (logOut) *logOut = DMAPRowsLog(&st, rows, nr);
    return items;
}
// The open menu is rebuilt in place when what it shows changes (at most once per 0.3 s), at the same height limit, its right edge kept in a
// right-to-left language, still the "Headphones menu" group.
static void DMAPRebuildOpenMenu(void) {
    UIView *old = gAPPanel;
    if (!gAPMenuOpen || !old.window || !old.superview) return;
    uint64_t sig = 0; NSString *log = nil;
    NSArray *items = DMAPMenuItems(&sig, &log);
    if (sig == gAPMenuSig) return;
    gAPMenuSig = sig;
    UIView *panel = DMMakePanelLike(items, old);
    CGRect f = panel.frame; f.origin = old.frame.origin;
    if ([UIApplication sharedApplication].userInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft) f.origin.x = CGRectGetMaxX(old.frame) - f.size.width;
    panel.frame = f;
    panel.accessibilityLabel = old.accessibilityLabel; panel.accessibilityContainerType = old.accessibilityContainerType;
    [old.superview insertSubview:panel aboveSubview:old];
    [old removeFromSuperview];
    gAPPanel = panel;
#if DEBUG
    DMLog([NSString stringWithFormat:@"[podmenu] menu updated: %@", log]);
#endif
}
static BOOL gAPRebuildPending = NO;
static void DMAPMenuChanged(void) {
    if (!gAPMenuOpen || gAPRebuildPending) return;
    gAPRebuildPending = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ gAPRebuildPending = NO; DMAPRebuildOpenMenu(); });
}
__attribute__((noinline)) static void DMAirPodsMenuGone(NSString *why) {   // (every way a menu closes: DMRemoveOverlayNow, DMCloseOverlay)
    if (!gAPMenuOpen) return;
    gAPMenuOpen = NO; gAPPanel = nil; gAPNoiseError = NO; gAPMenuHeadsets = nil; gAPRoute = nil;
    DMLog([NSString stringWithFormat:@"[podmenu] menu %@", why]);
}
__attribute__((noinline)) static void DMOpenAirPodsMenu(UIButton *btn) {
    if (DMTitleTapWithMenuOpen(btn)) return;
    DM_FEATURE_MARK("airpods-menu");
    DMAPCheck();
    gAPMenuHeadsets = nil; gAPNoiseError = NO;
    DMAPMergeHeadsets(DMAPReadHeadsets());
    gAPRoute = DMAPReadRoute();
    uint64_t sig = 0; NSString *log = nil;
    NSArray *items = DMAPMenuItems(&sig, &log);
    DMPresentMenu(btn, kAPMenuLabelKey, kAPMenuPillKey, items);
    UIView *panel = gOverlay.subviews.lastObject;
    if (!gOverlay || !panel) { gAPMenuHeadsets = nil; gAPRoute = nil; return; }   // (not opened: the Lock Screen, Guided Access)
    gAPMenuOpen = YES; gAPPanel = panel; gAPMenuSig = sig;
    DMLog([NSString stringWithFormat:@"[podmenu] menu opened (headphones %lu, route devices %lu)", (unsigned long)gAPMenuHeadsets.count, (unsigned long)gAPRoute.count]);
#if DEBUG
    DMLog([NSString stringWithFormat:@"[podmenu] menu opened: %@", log]);
#endif
}
// Our own headphones icon's data (1.8.8.2): how many connected headphones there are (MSBDAirPodsCountsAsHeadphones), read once when the bars
// first lay out with the AirPods Menu on and again at each of Bluetooth's events (and the made-up headphones' changes); the bars are laid out
// again when it changes. No timer, no read in a layout pass. When the count rises from none, our icon waits MSBD_AP_OWN_SETTLE seconds (common/
// AirPodsMenu.h MSBDAirPodsOwnIcon: iPadOS's own item first, where it draws one): one layout of the bars after it, no repeating timer.
static BOOL gAPWatchStarted = NO;
static int gAPHeadphonesOn = 0;
static CFTimeInterval gAPHeadphonesSince = 0;   // (when the count last rose from none)
static void DMAPOwnRefresh(void) {   // (main thread)
    if (!gAPWatchStarted) return;
    int n = 0;
    for (DMAPHeadsetRec *h in DMAPReadHeadsets()) if (h.connected && h.phones) n++;
    if (n == gAPHeadphonesOn) return;
    if (!gAPHeadphonesOn) {
        gAPHeadphonesSince = CACurrentMediaTime();
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((MSBD_AP_OWN_SETTLE + 0.1) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout]; });
    }
    gAPHeadphonesOn = n;
    DMLog([NSString stringWithFormat:@"[podmenu] headphones connected: %d (our own icon where iPadOS shows no item for them)", n]);
    for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout];
}
// What changed while it is open: Bluetooth's notifications (the headphones read again; a set gone stays listed as Not Connected), the route's
// (and the accessory settings', a mode changed elsewhere: the route read again), BatteryCenter's list (already stored).
static void DMAPSourceSaid(BOOL headsets, BOOL route) {
    if (headsets) DMAPOwnRefresh();   // (our own icon follows the headphones, menu open or not)
    if (!gAPMenuOpen) return;
    if (headsets) DMAPMergeHeadsets(DMAPReadHeadsets());
    if (route) gAPRoute = DMAPReadRoute();
    DMAPMenuChanged();
}

// ---- what the rows do ----
static void DMAPModeDone(NSError *err) {   // (main queue: any error is a failure -- the tick goes back to the real mode, the line shows)
    if (gAPModesPending) gAPModesPending--;
    if (err) { gAPNoiseError = YES; DMLog([NSString stringWithFormat:@"[podmenu] noise control not changed (%@ %ld)", err.domain, (long)err.code]); }
    if (!gAPMenuOpen) return;
    gAPRoute = DMAPReadRoute();
    DMAPMenuChanged();
}
static void DMAPTapMode(NSString *uid, int mode) {
    if (!uid || mode < 0 || mode >= kMSBDAPModes) return;
    gAPNoiseError = NO;   // (a new change: the line was the last one's)
    for (DMAPRouteRec *r in gAPRoute) if ([r.uid isEqualToString:uid]) r.current = mode;   // (the tick moves at once)
    dispatch_async(dispatch_get_main_queue(), ^{ DMAPRebuildOpenMenu(); });   // (after the row's own touch is done)
#if DEBUG
    if (gAPFake) {
        BOOL fail = gAPFakeErr; gAPFakeErr = NO;
        if (!fail) for (DMAPRouteRec *r in gAPFakeRoute) if ([r.uid isEqualToString:uid]) r.current = mode;
        DMLog([NSString stringWithFormat:@"[podmenu] test device: noise control %s%@: nothing sent", kMSBDAPModeStrings[mode], fail ? @" (made to fail)" : @""]);
        gAPModesPending++;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMAPModeDone(fail ? [NSError errorWithDomain:@"test" code:-11910 userInfo:nil] : nil); });
        return;
    }
#endif
    @try {
        SEL set = NSSelectorFromString(@"setListeningMode:outputDeviceUID:queue:completion:");
        id ep = DMAPEndpoint();
        if (!DMAPTypes(ep, set, "v48@0:8@16@24@32@?40")) { DMLog(@"[podmenu] the endpoint has other types here: noise control not changed"); DMAPModeDone([NSError errorWithDomain:@"airpods menu" code:1 userInfo:nil]); return; }
        gAPModesPending++;
        DMLog([NSString stringWithFormat:@"[podmenu] noise control: %s asked", kMSBDAPModeStrings[mode]]);
        ((void (*)(id, SEL, id, id, id, id))objc_msgSend)(ep, set, @(kMSBDAPModeStrings[mode]), uid, dispatch_get_main_queue(), ^(NSError *err) { DMAPModeDone(err); });
    } @catch (NSException *e) { DMAPPartFailed(kDMAPPartNoise, e); DMAPModeDone([NSError errorWithDomain:@"airpods menu" code:2 userInfo:nil]); }
}
static void DMAPConnect(DMAPHeadsetRec *h, BOOL connect) {
    if (!h) return;
#if DEBUG
    if (h.fake) {
        h.connected = connect;
        DMLog([NSString stringWithFormat:@"[podmenu] test device %@ %@: nothing sent", DMWiFiTag(h.name), connect ? @"connected" : @"disconnected"]);
        DMAPFakeShowItem();   // (iPadOS's item comes or goes with it, as for real headphones)
        DMAPSourceSaid(YES, YES);
        return;
    }
#endif
    SEL sel = NSSelectorFromString(connect ? @"connect" : @"disconnect");
    if (!h.device || !DMAPTypes(h.device, sel, "v16@0:8")) return;
    DMLog([NSString stringWithFormat:@"[podmenu] headphones %@: %@", DMWiFiTag(h.name), connect ? @"connect" : @"disconnect"]);
    @try { ((void (*)(id, SEL))objc_msgSend)(h.device, sel); } @catch (NSException *e) { DMAPPartFailed(kDMAPPartHeadset, e); }
}

// ---- Bluetooth's events (once: the first time the bars lay out with the AirPods Menu on, on the next main-queue turn, or with the other
// sources; 1.8.8.2: our own icon follows the headphones from the start, not only once a button was placed) ----
static void DMAPWatchStart(void) {
    if (gAPWatchStarted) return;
    gAPWatchStarted = YES;
    DMAPCheck();
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    if (gAPPart[kDMAPPartHeadset]) {
        // (and, for our own icon's count, BluetoothManager's own "the list may have changed" events: Bluetooth turned off or on, and the manager
        //  attached to Bluetooth, which can come after the first count at a respring -- the review of 1.8.8.2)
        for (NSString *n in @[@"BluetoothDeviceBatteryChangedNotification", @"BluetoothDeviceConnectSuccessNotification", @"BluetoothDeviceDisconnectSuccessNotification",
                              @"BluetoothConnectionStatusChangedNotification", @"BluetoothPowerChangedNotification", @"BluetoothAvailabilityChangedNotification"])
            [nc addObserverForName:n object:nil queue:nil usingBlock:^(NSNotification *note) { dispatch_async(dispatch_get_main_queue(), ^{ DMAPSourceSaid(YES, NO); }); }];
        [nc addObserverForName:@"BluetoothAccessorySettingsChanged" object:nil queue:nil usingBlock:^(NSNotification *note) { dispatch_async(dispatch_get_main_queue(), ^{ DMAPSourceSaid(YES, YES); }); }];
    }
    DMAPOwnRefresh();
}
// ---- the sources that keep an open menu current (once, the first time a button is placed; each returns at once unless the menu is open) ----
static void DMAPStartSources(void) {
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    DMAPWatchStart();   // (Bluetooth's events, if the bars have not started them yet)
    id route = DMAPSystemRoute();
    if (gAPRouteNote && route) [nc addObserverForName:gAPRouteNote object:route queue:nil usingBlock:^(NSNotification *note) { dispatch_async(dispatch_get_main_queue(), ^{ DMAPSourceSaid(NO, YES); }); }];
    DMAPPartsStart();
    DMLog([NSString stringWithFormat:@"[podmenu] sources: Bluetooth %d, route %d, battery records %d; the button follows iPadOS's data updates: %@", gAPPart[kDMAPPartHeadset],
        gAPRouteNote && route, gAPBatteryWatch != nil, (gSBItemHooks & 1) ? @"yes" : @"no (only our own layouts)"]);
}

// ---- the button over iPadOS's AirPods item in a bar copy ----
// The Bluetooth item's shown views (its glyph and its headset battery: two display items, SystemStatusUI's on 17/18, UIKit's on 15/16, read on all
// four iPads), whether its battery display item shows (its -identifier is the item class's +batteryDisplayIdentifier), the other shown views of
// its region (its neighbours) and the battery item's views. NO: no such item, or the class does not answer (no button).
static Class DMAPItemClass(void) { return objc_getClass(DMSBUseSTUI() ? "STUIStatusBarBluetoothItem" : "_UIStatusBarBluetoothItem"); }
static BOOL DMAPItemViews(UIView *fg, NSMutableArray<UIView *> *views, NSMutableArray<UIView *> *others, NSMutableArray<UIView *> *battViews, BOOL *battShown) {
    static SEL sRegions, sItems, sItem, sView, sIdent, sBattID;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        sRegions = NSSelectorFromString(@"regions"); sItems = NSSelectorFromString(@"displayItems"); sItem = NSSelectorFromString(@"item");
        sView = NSSelectorFromString(@"view"); sIdent = NSSelectorFromString(@"identifier"); sBattID = NSSelectorFromString(@"batteryDisplayIdentifier");
    });
    *battShown = NO;
    Class ic = DMAPItemClass(), bc = DMBattItemClass();
    if (!ic || !DMAPTypes((id)ic, sBattID, "@16@0:8")) return NO;
    id battID = ((id (*)(id, SEL))objc_msgSend)((id)ic, sBattID);
    UIView *bar = fg.superview;
    id regions = [bar respondsToSelector:sRegions] ? ((id (*)(id, SEL))objc_msgSend)(bar, sRegions) : nil;
    if (![regions isKindOfClass:[NSDictionary class]]) return NO;
    for (id r in [(NSDictionary *)regions allValues]) {
        id list = [r respondsToSelector:sItems] ? ((id (*)(id, SEL))objc_msgSend)(r, sItems) : nil;
        if (![list conformsToProtocol:@protocol(NSFastEnumeration)]) continue;
        BOOL mine = NO;
        NSMutableArray<UIView *> *rest = [NSMutableArray array];
        for (id di in list) {
            id it = [di respondsToSelector:sItem] ? ((id (*)(id, SEL))objc_msgSend)(di, sItem) : nil;
            id v = [di respondsToSelector:sView] ? ((id (*)(id, SEL))objc_msgSend)(di, sView) : nil;
            BOOL shown = [v isKindOfClass:[UIView class]] && DMBattViewShown(v, fg);
            if (bc && [it isKindOfClass:bc] && shown) [battViews addObject:v];
            if (ic && [it isKindOfClass:ic]) {
                mine = YES;
                if (!shown) continue;
                [views addObject:v];
                id ident = DMAPObj(di, sIdent);
                if (ident && battID && (ident == battID || [ident isEqual:battID])) *battShown = YES;
                continue;
            }
            if (shown) [rest addObject:v];
        }
        if (mine) [others addObjectsFromArray:rest];
    }
    return YES;
}
// The Bluetooth state in the bar's own data, as it draws the item (its merged data: -currentAggregatedData's -bluetoothEntry's -state; 2 is
// connected headphones), each call asked with its type first. *read NO: not readable here.
static long long DMAPBluetoothState(UIView *fg, BOOL *read) {
    static SEL sData, sEntry, sState;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ sData = NSSelectorFromString(@"currentAggregatedData"); sEntry = NSSelectorFromString(@"bluetoothEntry"); sState = NSSelectorFromString(@"state"); });
    id e = DMAPObj(DMAPObj(fg.superview, sData), sEntry);
    *read = DMAPTypes(e, sState, "q16@0:8") || DMAPTypes(e, sState, "Q16@0:8");
    return *read ? ((long long (*)(id, SEL))objc_msgSend)(e, sState) : -1;
}
// iPadOS's views under our button are not read a second time by VoiceOver: their own setting kept and given back when the button goes -- in a
// set of its own, never the battery's (BatteryMenu.h DMBattCoverAX gives back every view not in the list it is called with).
static void DMAPCoverAX(UIView *fg, NSArray<UIView *> *views, BOOL cover) {
    NSHashTable<UIView *> *was = objc_getAssociatedObject(fg, kAPCoveredKey);
    for (UIView *v in was.allObjects) {
        if (cover && [views containsObject:v]) continue;
        NSNumber *own = objc_getAssociatedObject(v, kAPAXWasKey);
        if (own) v.isAccessibilityElement = own.boolValue;
        objc_setAssociatedObject(v, kAPAXWasKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [was removeObject:v];
    }
    if (!cover) return;
    if (!was) { was = [NSHashTable weakObjectsHashTable]; objc_setAssociatedObject(fg, kAPCoveredKey, was, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    for (UIView *v in views) {
        if ([was containsObject:v]) continue;
        objc_setAssociatedObject(v, kAPAXWasKey, @(v.isAccessibilityElement), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        v.isAccessibilityElement = NO;
        [was addObject:v];
    }
}
static CGRect DMAPUnion(UIView *fg, NSArray<UIView *> *views) {   // (the views' union in the copy: the status icons' shift included)
    CGRect u = CGRectNull;
    for (UIView *v in views) u = CGRectUnion(u, [v convertRect:v.bounds toView:fg]);
    return u;
}
static NSString *DMAPAXValue(void) {   // (the button's value, read when VoiceOver asks: the headphones now)
    DMAPCheck();
    MSBDAPState st; MSBDAPBlock blocks[MSBD_AP_MAX_HEADSETS];
    DMAPFillState(&st, gAPMenuOpen ? [gAPMenuHeadsets copy] : DMAPReadHeadsets(), @[], NO);
    st.noisePart = 0;
    int nb = MSBDAirPodsBlocks(&st, blocks, MSBD_AP_MAX_HEADSETS);
    char ax[512]; MSBDAirPodsAXText(&st, blocks, nb, ax, sizeof ax);
    return @(ax);
}
static void DMAPHideButton(UIView *fg) {
    UIButton *btn = objc_getAssociatedObject(fg, kAirPodsButtonKey);
    btn.hidden = YES;
    DMAPCoverAX(fg, @[], NO);
    if ([objc_getAssociatedObject(fg, kAPShownKey) boolValue]) { objc_setAssociatedObject(fg, kAPShownKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); DMLog(@"[podmenu] button hidden"); }
}
// The AirPods button of a copy, made the first time: over iPadOS's item, or over our own icon (1.8.8.2).
static UIButton *DMAPButton(UIView *fg) {
    UIButton *btn = objc_getAssociatedObject(fg, kAirPodsButtonKey);
    if (btn) return btn;
    DMAXButton *bb = [DMAXButton buttonWithType:UIButtonTypeCustom];
    bb.pointerInteractionEnabled = DMButtonPointerEffects();   // (iPadOS's highlight and pull only with its own pointer, StatusBar.x)
    bb.accessibilityLabel = @"Headphones";
    bb.axValue = ^NSString *{ return DMAPAXValue(); };
    bb.accessibilityHint = @"Opens the headphones menu.";
    btn = bb;
    __weak UIButton *weakBtn = btn;
    [btn addAction:[UIAction actionWithHandler:^(__kindof UIAction *x) { if (weakBtn) DMOpenAirPodsMenu(weakBtn); }] forControlEvents:UIControlEventTouchUpInside];
    [fg addSubview:btn];
    objc_setAssociatedObject(fg, kAirPodsButtonKey, btn, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return btn;
}
// ---- our own headphones icon where iPadOS shows no item (1.8.8.2; common/AirPodsMenu.h MSBDAirPodsOwnIcon) ----
// Per copy: what iPadOS's Bluetooth item showed at this layout (the number of its shown views; nil: not readable, or the switch off), and
// whether our own icon holds the AirPods button now.
static const void *kAPItemSeenKey = &kAPItemSeenKey, *kAPOwnKey = &kAPOwnKey;
static void DMAPItemSeen(UIView *fg, NSNumber *shown) { objc_setAssociatedObject(fg, kAPItemSeenKey, shown, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
static BOOL DMAPOwnHolds(UIView *fg) { return [objc_getAssociatedObject(fg, kAPOwnKey) boolValue]; }
// Our icon goes; the button with it unless iPadOS's item has it now (hideButton NO: DMAirPodsLayoutButton places it over that item).
static void DMAPOwnLetGo(UIView *fg, BOOL hideButton) {
    UIView *icon = objc_getAssociatedObject(fg, kAirPodsIconKey);
    if (icon && !icon.hidden) icon.hidden = YES;
    if (!DMAPOwnHolds(fg)) return;
    objc_setAssociatedObject(fg, kAPOwnKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (hideButton) DMAPHideButton(fg);
    DMLog([NSString stringWithFormat:@"[podmenu] our own headphones icon hidden (%@)", hideButton ? @"no headphones, or iPadOS's item shows, or the switch is off" : @"iPadOS's item for them shows now: the button goes over it"]);
}
static CGRect DMImageInkRect(UIImage *img);   // (StatusBar.x: the drawn part of a picture, in points)
// The headphones symbol at the Wi-Fi fan's height on that bar, its ink as tall as the fan's, as the mute icon's picture is made (StatusBar.x
// DMMuteGlyph): one picture per height. nil: no such symbol here (then no icon).
static UIImage *DMAPOwnGlyph(CGFloat iconH) {
    static NSMutableDictionary<NSNumber *, UIImage *> *glyphs;
    if (!glyphs) glyphs = [NSMutableDictionary dictionary];
    UIImage *glyph = glyphs[@(iconH)];
    if (glyph) return glyph;
    UIImage *(^symbol)(CGFloat) = ^UIImage *(CGFloat pt) {
        return [UIImage systemImageNamed:@"headphones" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:pt weight:UIImageSymbolWeightSemibold]];
    };
    const CGFloat probe = 40.0, inkH = iconH - 1.0;
    CGRect big = DMImageInkRect(symbol(probe));
    if (CGRectIsNull(big) || big.size.height < 1.0 || inkH < 1.0) return nil;
    UIImage *g = symbol(probe * inkH / big.size.height);
    CGRect ink = DMImageInkRect(g);   // (again at the size drawn: small sizes round)
    if (!g || CGRectIsNull(ink)) return nil;
    CGSize size = CGSizeMake(ceil(ink.size.width) + 2.0, iconH);
    UIImage *out = [[[UIGraphicsImageRenderer alloc] initWithSize:size] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        [g drawAtPoint:CGPointMake((size.width - ink.size.width) / 2.0 - ink.origin.x, (size.height - ink.size.height) / 2.0 - ink.origin.y)];
    }];
    glyph = [out imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    glyphs[@(iconH)] = glyph;
    return glyph;
}
// Places the AirPods button over iPadOS's item in a status bar copy (AirPods Menu on and the item showing headphones, with or without their
// level: MSBDAirPodsItemIsHeadphones; hidden otherwise, iPadOS's item then as before). `left`: where the status icons start (leading
// coordinates); the full bar's height, as our other buttons; 4 pt (x k) past the item at each side, cut at the middle of the gaps to its
// neighbours and where the battery's own button starts.
__attribute__((noinline)) static void DMAirPodsLayoutButton(UIView *fg, CGFloat left, CGFloat k) {
    NSMutableArray<UIView *> *views = [NSMutableArray array], *others = [NSMutableArray array], *battViews = [NSMutableArray array];
    BOOL battShown = NO, stateRead = NO;
    if (!gAirPodsMenuOn || !(left < CGFLOAT_MAX) || !DMAPItemViews(fg, views, others, battViews, &battShown)) { DMAPItemSeen(fg, nil); DMAPHideButton(fg); return; }
    DMAPItemSeen(fg, @(views.count));   // (for our own icon, DMAirPodsLayoutOwnIcon: iPadOS's item read here, and how many of its views show)
    long long state = views.count && !battShown ? DMAPBluetoothState(fg, &stateRead) : MSBD_AP_BT_HEADPHONES;   // (the data only for the glyph alone)
    if (!MSBDAirPodsItemIsHeadphones((int)views.count, battShown, stateRead, state)) { if (!views.count && DMAPOwnHolds(fg)) return; DMAPHideButton(fg); return; }
    BOOL rtl = DMBarRTL(fg);
    CGRect u = DMAPUnion(fg, views);
    double lead = DMBarLead(fg, rtl, u), trail = DMBarTrail(fg, rtl, u), mid = (lead + trail) / 2.0;
    MSBDAPSide prev = { 0, 0, 0 }, next = { 0, 0, 0 }, batt = { 0, 0, 0 };
    for (UIView *v in others) {
        CGRect r = [v convertRect:v.bounds toView:fg];
        double a = DMBarLead(fg, rtl, r), b = DMBarTrail(fg, rtl, r);
        if ((a + b) / 2.0 < mid) { if (!prev.has || b > prev.trail) { prev.has = 1; prev.lead = a; prev.trail = b; } }
        else if (!next.has || a < next.lead) { next.has = 1; next.lead = a; next.trail = b; }
    }
    if (gBattMenuOn && battViews.count) {   // (the battery's button, as DMBattLayoutButton places it: its views, 4 pt x k, the same floor)
        CGRect br = DMAPUnion(fg, battViews);
        double ba = 0, bb = 0;
        if (MSBDBattButtonSpan(DMBarLead(fg, rtl, br), DMBarTrail(fg, rtl, br), 4.0 * k, left - 2.0 * k, &ba, &bb)) { batt.has = 1; batt.lead = ba; batt.trail = bb; }
    }
    double a = 0, b = 0;
    if (!MSBDAirPodsButtonSpan(lead, trail, 4.0 * k, left - 2.0 * k, prev, next, batt, &a, &b)) { DMAPHideButton(fg); return; }
    if (DMAPOwnHolds(fg)) DMAPOwnLetGo(fg, NO);   // (iPadOS's item shows now: never two icons)
    UIButton *btn = DMAPButton(fg);
    btn.frame = DMBarRect(fg, rtl, CGRectMake(a, 0, b - a, DMBarCopyHeight(fg)));
    btn.hidden = NO;
    [fg bringSubviewToFront:btn];
    DMAPCoverAX(fg, views, YES);
    if (![objc_getAssociatedObject(fg, kAPShownKey) boolValue]) {
        objc_setAssociatedObject(fg, kAPShownKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMLog([NSString stringWithFormat:@"[podmenu] button over iPadOS's AirPods item: %.1f..%.1f (item %.1f..%.1f, %@, battery button %@)", a, b, lead, trail,
            battShown ? @"the glyph and their level" : stateRead ? @"the glyph alone" : @"the glyph alone, the state not readable",
            batt.has ? [NSString stringWithFormat:@"%.1f..%.1f", batt.lead, batt.trail] : @"none"]);
    }
    if (!gAPSourcesStarted) {   // (the first placement: the type check, the sources and BatteryCenter's observer, outside the layout pass)
        gAPSourcesStarted = YES;
        dispatch_async(dispatch_get_main_queue(), ^{ DMAPCheck(); DMAPStartSources(); });
    }
}
// Our own headphones icon (1.8.8.2): where the status icons start (`left`, leading coordinates), when the AirPods Menu is on, this copy's
// layout just read iPadOS's Bluetooth item and found none of its views shown, and headphones are connected (MSBDAirPodsOwnIcon): the
// headphones symbol at the Wi-Fi fan's height, 8 pt (x k) before the status icons, the AirPods button over it as wide as our other icons'
// (6 pt x k each side), the full bar's height. Returns the new left edge (our Wi-Fi, VPN, mute and SSH icons follow it), unchanged without it.
// Called right after DMAirPodsLayoutButton and the battery's button, in the same layout pass; Bluetooth's events are first watched from here
// (on the next main-queue turn, never in the layout pass). Never on SystemStatusUI's bar (17/18: iPadOS's own glyph there), where nothing of it
// starts: Bluetooth's events are watched there, as in 1.8.8.1.1, only once a button is placed over iPadOS's item (DMAPStartSources).
__attribute__((noinline)) static CGFloat DMAirPodsLayoutOwnIcon(UIView *fg, CGFloat left, CGFloat midY, CGFloat k) {
    BOOL drawsOwn = DMSBUseSTUI();
    if (gAirPodsMenuOn && !drawsOwn && !gAPWatchStarted) {
        static BOOL asked = NO;
        if (!asked) { asked = YES; dispatch_async(dispatch_get_main_queue(), ^{ DMAPWatchStart(); }); }
    }
    NSNumber *seen = objc_getAssociatedObject(fg, kAPItemSeenKey);
    UIImage *g = left < CGFLOAT_MAX && MSBDAirPodsOwnIcon(gAirPodsMenuOn, drawsOwn, seen != nil, seen.intValue, gAPHeadphonesOn, CACurrentMediaTime() - gAPHeadphonesSince)
        ? DMAPOwnGlyph(DMWiFiIconHeight(k)) : nil;
    if (!g) { DMAPOwnLetGo(fg, YES); return left; }
    UIImageView *icon = objc_getAssociatedObject(fg, kAirPodsIconKey);
    if (!icon) {
        icon = [UIImageView new];
        icon.contentMode = UIViewContentModeScaleAspectFit;
        icon.userInteractionEnabled = NO;
        icon.isAccessibilityElement = NO;   // (the button over it is read: Headphones, their battery, Opens the headphones menu.)
        icon.hidden = YES;
        [fg addSubview:icon];
        objc_setAssociatedObject(fg, kAirPodsIconKey, icon, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (icon.image != g) icon.image = g;
    CGFloat w = ceil(g.size.width), h = ceil(g.size.height);
    left -= 8.0 * k + w;
    BOOL rtl = DMBarRTL(fg);
    icon.frame = DMBarRect(fg, rtl, CGRectMake(left, MSBD_BAR_TOP(fg, midY - h / 2.0), w, h));
    UIButton *btn = DMAPButton(fg);
    btn.frame = DMBarRect(fg, rtl, CGRectMake(left - 6.0 * k, 0, w + 12.0 * k, DMBarCopyHeight(fg)));
    icon.hidden = btn.hidden = NO;
    [fg bringSubviewToFront:icon]; [fg bringSubviewToFront:btn];
    if (!DMAPOwnHolds(fg)) {
        objc_setAssociatedObject(fg, kAPOwnKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMLog([NSString stringWithFormat:@"[podmenu] our own headphones icon: iPadOS shows no item for the connected headphones (%d): icon %.1f..%.1f, button %.1f..%.1f",
            gAPHeadphonesOn, left, left + w, left - 6.0 * k, left + w + 6.0 * k]);
    }
    if (!gAPSourcesStarted) {   // (the first placement: the type check, the sources and BatteryCenter's observer, outside the layout pass)
        gAPSourcesStarted = YES;
        dispatch_async(dispatch_get_main_queue(), ^{ DMAPStartSources(); });
    }
    return left;
}
// The Lock Screen's layout of a copy (StatusBar.x DMLayoutWithoutClock) and copies with no clock: no button, iPadOS's item as it is.
__attribute__((noinline)) static void DMAirPodsLockLayout(UIView *fg) { DMAPHideButton(fg); DMAPItemSeen(fg, nil); DMAPOwnLetGo(fg, YES); }

// ---- the switch (StatusBar.x DMLoadPrefs, a constructor too: everything that touches UIKit or BatteryCenter waits for the next main-queue turn) ----
__attribute__((noinline)) static void DMAirPodsApplyPref(BOOL on) {
    if (on == gAirPodsMenuOn) return;
    gAirPodsMenuOn = on;
    DMLog([NSString stringWithFormat:@"[podmenu] AirPods Menu %@", on ? @"on: iPadOS's AirPods item opens its menu" : @"off: iPadOS's AirPods item as it is"]);
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!gAirPodsMenuOn) { if (gAPMenuOpen) DMCloseOverlay(); DMAPPartsStop(); }
        else if (gAPSourcesStarted) DMAPPartsStart();   // (back on: BatteryCenter's list again, at once)
        for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout];
    });
}

#if DEBUG
// ---- iPadOS's own Bluetooth item in our bars with no Bluetooth device (sbfakebt_<state>_<percent>, sbfakebt_off; the made-up headphones show
// it through DMAPFakeShowItem). Each bar of ours gets overlay data that holds a Bluetooth entry alone (-setOverlayData:): the bar merges it over
// iPadOS's own data in its own data update, so what shows is iPadOS's Bluetooth item, drawn and placed by iPadOS's code as for real headphones
// (the bar's own overlay is kept and given back by _off). <state> 2 is connected headphones (the headphones glyph); a <percent> of 0 to 100 adds
// their level (the item's battery display item), below 0 leaves it off: the glyph alone, as iPadOS 17/18 show AirPods. The data and entries are
// of the bar's own classes: UIKit's on 15/16, with setters; SystemStatus's on 17/18, which are immutable: the overlay is the data's mutable class
// (STMutableStatusBarData) and each entry gets its values through its setter where it has one, else through its own instance variable, by name
// and exact type. Nothing else is guessed: a value that fits neither changes nothing and is logged. No Bluetooth call, no setting; gone after a
// respring. ----
static NSString *DMAPFakeSet(id o, NSString *key, id obj, long long num, char kind) {   // ('@' an object, 'q' an integer, 'B' a boolean; "set", "ivar" or nil)
    if (!o || !key.length) return nil;
    SEL s = NSSelectorFromString([NSString stringWithFormat:@"set%@%@:", [[key substringToIndex:1] uppercaseString], [key substringFromIndex:1]]);
    Method m = class_getInstanceMethod(object_getClass(o), s);
    char a[32] = "";
    if (m && method_getNumberOfArguments(m) == 3) method_getArgumentType(m, 2, a, sizeof a);
    BOOL wide = !strcmp(a, "q") || !strcmp(a, "Q"), narrow = !strcmp(a, "i") || !strcmp(a, "I") || !strcmp(a, "l") || !strcmp(a, "L");   // (an integer of 64 or 32 bits)
    if (kind == '@' && a[0] == '@') { ((void (*)(id, SEL, id))objc_msgSend)(o, s, obj); return @"set"; }
    if (kind == 'q' && wide) { ((void (*)(id, SEL, long long))objc_msgSend)(o, s, num); return @"set"; }
    if (kind == 'q' && narrow) { ((void (*)(id, SEL, int))objc_msgSend)(o, s, (int)num); return @"set"; }
    if (kind == 'B' && (!strcmp(a, "B") || !strcmp(a, "c"))) { ((void (*)(id, SEL, BOOL))objc_msgSend)(o, s, (BOOL)num); return @"set"; }
    if (m) return nil;   // (a setter of another type: not guessed)
    Ivar iv = class_getInstanceVariable(object_getClass(o), [@"_" stringByAppendingString:key].UTF8String);
    const char *t = iv ? ivar_getTypeEncoding(iv) : NULL;
    if (!t) return nil;
    uint8_t *p = (uint8_t *)(__bridge void *)o + ivar_getOffset(iv);
    if (kind == '@' && t[0] == '@') { object_setIvarWithStrongDefault(o, iv, obj); return @"ivar"; }
    if (kind == 'q' && (!strcmp(t, "q") || !strcmp(t, "Q"))) { *(long long *)p = num; return @"ivar"; }
    if (kind == 'q' && (!strcmp(t, "i") || !strcmp(t, "I") || !strcmp(t, "l") || !strcmp(t, "L"))) { *(int *)p = (int)num; return @"ivar"; }
    if (kind == 'B' && (!strcmp(t, "B") || !strcmp(t, "c"))) { *(BOOL *)p = (BOOL)num; return @"ivar"; }
    return nil;
}
static NSString *DMAPFakeFlag(id o, NSString *key, BOOL want) {   // (a boolean: set as above, or already so by its own getter -is<Key>; nil: neither)
    NSString *how = DMAPFakeSet(o, key, nil, want, 'B');
    SEL g = NSSelectorFromString([NSString stringWithFormat:@"is%@%@", [[key substringToIndex:1] uppercaseString], [key substringFromIndex:1]]);
    if (!how && (DMAPTypes(o, g, "B16@0:8") || DMAPTypes(o, g, "c16@0:8")) && ((BOOL (*)(id, SEL))objc_msgSend)(o, g) == want) how = @"already";
    return how;
}
static Class DMAPFakeClass(Class c, SEL needs) {   // (the class itself when it has that setter, else its mutable sibling STMutable... with it, else itself)
    if (!c || [c instancesRespondToSelector:needs]) return c;
    NSString *n = NSStringFromClass(c);
    Class m = [n hasPrefix:@"ST"] && ![n hasPrefix:@"STMutable"] ? NSClassFromString([@"STMutable" stringByAppendingString:[n substringFromIndex:2]]) : Nil;
    return m && [m isSubclassOfClass:c] && [m instancesRespondToSelector:needs] ? m : c;
}
static const void *kAPFakeBTKey = &kAPFakeBTKey;   // (per bar: @[iPadOS's own overlay, or NSNull; ours, as the bar holds it])
static NSString *gAPFakeBarArgs = nil;   // (the made-up item while it is on: "<state>_<percent>"; nil: off)
static BOOL DMAPFakeMerged(id bar, long long *state, BOOL *battOn) {   // (the bar's merged data: the Bluetooth entry's state, its battery entry on; NO: not readable)
    id d = DMAPObj(bar, NSSelectorFromString(@"currentAggregatedData")), e = DMAPObj(d, NSSelectorFromString(@"bluetoothEntry")), b = DMAPObj(e, NSSelectorFromString(@"batteryEntry"));
    SEL en = NSSelectorFromString(@"isEnabled"), st = NSSelectorFromString(@"state");
    if (!DMAPTypes(e, st, "q16@0:8")) return NO;
    *state = ((long long (*)(id, SEL))objc_msgSend)(e, st);
    *battOn = b && (DMAPTypes(b, en, "B16@0:8") || DMAPTypes(b, en, "c16@0:8")) && ((BOOL (*)(id, SEL))objc_msgSend)(b, en);
    return YES;
}
static NSString *DMAPFakeReadBack(id bar) {   // (what the bar's merged data says now: the Bluetooth entry's enabled, state, battery enabled and capacity)
    id d = DMAPObj(bar, NSSelectorFromString(@"currentAggregatedData")), e = DMAPObj(d, NSSelectorFromString(@"bluetoothEntry")), b = DMAPObj(e, NSSelectorFromString(@"batteryEntry"));
    SEL en = NSSelectorFromString(@"isEnabled"), st = NSSelectorFromString(@"state"), cap = NSSelectorFromString(@"capacity");
    int ee = DMAPTypes(e, en, "B16@0:8") ? ((BOOL (*)(id, SEL))objc_msgSend)(e, en) : -1, be = DMAPTypes(b, en, "B16@0:8") ? ((BOOL (*)(id, SEL))objc_msgSend)(b, en) : -1;
    long long s = DMAPTypes(e, st, "q16@0:8") ? ((long long (*)(id, SEL))objc_msgSend)(e, st) : -9, c = DMAPTypes(b, cap, "q16@0:8") ? ((long long (*)(id, SEL))objc_msgSend)(b, cap) : -9;
    return [NSString stringWithFormat:@"merged data %@: bluetooth entry %@ enabled %d state %lld, battery %@ enabled %d capacity %lld", d ? NSStringFromClass([d class]) : @"-",
        e ? NSStringFromClass([e class]) : @"-", ee, s, b ? NSStringFromClass([b class]) : @"-", be, c];
}
// One bar: overlay data with the made-up Bluetooth entry, over iPadOS's own overlay where the bar has one (a mutable copy of it, so what iPadOS
// overlays there stays; _off gives its own back). NO: not such a bar, or nothing changed (*how says why).
static BOOL DMAPFakeApply(UIView *bar, long long state, long long pct, NSString **how) {
    SEL setOv = NSSelectorFromString(@"setOverlayData:"), sBT = NSSelectorFromString(@"setBluetoothEntry:");
    if (![bar respondsToSelector:setOv] || ![bar respondsToSelector:NSSelectorFromString(@"overlayData")] || ![bar respondsToSelector:NSSelectorFromString(@"currentData")]) return NO;
    NSArray *kept = objc_getAssociatedObject(bar, kAPFakeBTKey);
    id now = DMCall(bar, @"overlayData");
    id own = kept.count > 1 && now == kept[1] ? kept[0] : (now ?: [NSNull null]);   // (iPadOS's own: the one found at the first change, or the one it set since)
    id cur = DMCall(bar, @"currentData");
    NSString *dn = NSStringFromClass([cur class]);
    id curBT = [cur respondsToSelector:NSSelectorFromString(@"bluetoothEntry")] ? DMCall(cur, @"bluetoothEntry") : nil;
    id curBatt = [cur respondsToSelector:NSSelectorFromString(@"mainBatteryEntry")] ? DMCall(cur, @"mainBatteryEntry") : nil;
    Class D = cur ? DMAPFakeClass([cur class], sBT) : Nil;
    Class E = DMAPFakeClass(curBT ? [curBT class] : NSClassFromString([dn stringByAppendingString:@"BluetoothEntry"]), NSSelectorFromString(@"setState:"));
    Class B = DMAPFakeClass(curBatt ? [curBatt class] : NSClassFromString([dn stringByAppendingString:@"BatteryEntry"]), NSSelectorFromString(@"setCapacity:"));
    id base = own != [NSNull null] && [own conformsToProtocol:@protocol(NSMutableCopying)] ? [own mutableCopy] : nil;
    id data = [base respondsToSelector:sBT] ? base : [D new], e = [E new], b = [B new];
    BOOL level = pct >= 0;   // (below 0: no level, the glyph alone: a battery entry that is off, or none where it cannot be made off)
    NSString *h1 = DMAPFakeFlag(e, @"enabled", YES), *h2 = DMAPFakeSet(e, @"state", nil, state, 'q');
    NSString *h3 = DMAPFakeFlag(b, @"enabled", level), *h4 = level ? DMAPFakeSet(b, @"capacity", nil, MIN(100LL, pct), 'q') : @"-";
    if (!level && !h3) { b = nil; h3 = @"no entry"; }
    NSString *h5 = b ? DMAPFakeSet(e, @"batteryEntry", b, 0, '@') : @"-", *h6 = DMAPFakeSet(data, @"bluetoothEntry", e, 0, '@');
    *how = [NSString stringWithFormat:@"data %@%@, entries %@ / %@: enabled %@, state %@, battery enabled %@, capacity %@, its battery %@, the data's entry %@", [data class],
        data == base && base ? @" (over iPadOS's own overlay)" : @"", E, B, h1 ?: @"NO", h2 ?: @"NO", h3 ?: @"NO", h4 ?: @"NO", h5 ?: @"NO", h6 ?: @"NO"];
    if (!data || !e || (level && !b) || !h1 || !h2 || !h3 || !h4 || !h5 || !h6) { *how = [*how stringByAppendingFormat:@" (the bar's data %@): not as expected, nothing changed", dn]; return NO; }
    ((void (*)(id, SEL, id))objc_msgSend)(bar, setOv, data);
    objc_setAssociatedObject(bar, kAPFakeBTKey, @[own, DMCall(bar, @"overlayData") ?: data], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    *how = [*how stringByAppendingFormat:@"; %@", DMAPFakeReadBack(bar)];
    return YES;
}
static void DMAPFakeBarItem(NSString *args) {   // (<state>_<percent> or off)
    NSArray *q = [args componentsSeparatedByString:@"_"];
    BOOL off = [q.firstObject isEqualToString:@"off"];
    if (!off && q.count < 2) { DMLog(@"[sbfakebt] sbfakebt_<state>_<percent> or sbfakebt_off"); return; }
    long long state = off ? 0 : [q[0] longLongValue], pct = off ? -1 : [q[1] longLongValue];
    gAPFakeBarArgs = off ? nil : [NSString stringWithFormat:@"%lld_%lld", state, pct];
    int done = 0;
    for (UIView *fg in gCopies.allObjects) {
        UIView *bar = fg.superview;
        if (!objc_getAssociatedObject(fg, kLogoKey)) continue;
        NSArray *kept = objc_getAssociatedObject(bar, kAPFakeBTKey);   // (@[iPadOS's own overlay or NSNull, ours])
        if (off) {
            if (!kept || ![bar respondsToSelector:NSSelectorFromString(@"setOverlayData:")]) continue;
            ((void (*)(id, SEL, id))objc_msgSend)(bar, NSSelectorFromString(@"setOverlayData:"), kept.firstObject == [NSNull null] ? nil : kept.firstObject);
            objc_setAssociatedObject(bar, kAPFakeBTKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            done++; continue;
        }
        NSString *how = nil;
        if (DMAPFakeApply(bar, state, pct, &how)) done++;
        if (how) DMLog([NSString stringWithFormat:@"[sbfakebt] %@: %@", NSStringFromClass([bar class]), how]);
    }
    DMLog([NSString stringWithFormat:@"[sbfakebt] %@ on %d bar(s) of ours", off ? @"own overlay back" : [NSString stringWithFormat:@"Bluetooth entry state %lld, %@", state,
        pct >= 0 ? [NSString stringWithFormat:@"their level %lld %%", MIN(100LL, pct)] : @"no level (the glyph alone)"], done]);
}
// While the made-up item is on, a bar whose merged data no longer says it gets it again: iPadOS sets a bar's overlay itself (the Cover Sheet
// coming and going) and makes new bars (a change of the Control Center style), and either dropped it on the A12Z (18.5). Asked after each data
// update of a bar (StatusBar.x DMStatusIconsUpdated), only for bars of ours, once per 0.5 s per bar, done at the next main-queue turn, over
// whatever overlay iPadOS set (which _off then gives back).
static void DMAPFakeBarRecheck(UIView *bar) {
    static const void *kAtKey = &kAtKey;
    if (!gAPFakeBarArgs || ![bar isKindOfClass:[UIView class]]) return;
    id fg = [bar respondsToSelector:NSSelectorFromString(@"foregroundView")] ? DMCall(bar, @"foregroundView") : nil;
    if (![fg isKindOfClass:[UIView class]] || !objc_getAssociatedObject(fg, kLogoKey)) return;
    NSArray *q = [gAPFakeBarArgs componentsSeparatedByString:@"_"];
    long long want = [q.firstObject longLongValue], pct = q.count > 1 ? [q[1] longLongValue] : -1, st = 0;
    BOOL batt = NO;
    if (DMAPFakeMerged(bar, &st, &batt) && st == want && batt == (pct >= 0)) return;   // (as asked: nothing to do)
    NSNumber *at = objc_getAssociatedObject(bar, kAtKey);
    if (at && CACurrentMediaTime() - at.doubleValue < 0.5) return;
    objc_setAssociatedObject(bar, kAtKey, @(CACurrentMediaTime()), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak UIView *weakBar = bar;
    dispatch_async(dispatch_get_main_queue(), ^{
        UIView *b = weakBar;
        if (!b || !gAPFakeBarArgs) return;
        NSArray *q2 = [gAPFakeBarArgs componentsSeparatedByString:@"_"];
        NSString *how = nil;
        BOOL ok = q2.count > 1 && DMAPFakeApply(b, [q2[0] longLongValue], [q2[1] longLongValue], &how);
        DMLog([NSString stringWithFormat:@"[sbfakebt] %@: %@ (iPadOS replaced its overlay, or a new bar): %@", NSStringFromClass([b class]), ok ? @"put back" : @"not put back", how ?: @"-"]);
    });
}
static void DMAPFakeShowItem(void) {   // (iPadOS's item for the made-up headphones: shown while one of them is connected, in the shape podfake_bar_ asked)
    DMAPHeadsetRec *on = nil;
    for (DMAPHeadsetRec *f in gAPFakeHeadsets) if (f.connected) { on = f; break; }
    if (!on || !gAPFake || gAPFakeNoItem) { DMAPFakeBarItem(@"off"); return; }   // (none: iPadOS's own data again, which shows no item for them)
    DMAPFakeBarItem(gAPFakeGlyphOnly ? @"2_-1" : [NSString stringWithFormat:@"2_%d", on.level >= 0 && on.level <= 100 ? on.level : 50]);
}

// ---- debug triggers: podfake_<pro|pro2|ap2|caseonly|max|other|unknown|two|err|drop|off>, podfake_bar_<glyph|level|none>, podfake_part_<h|p|n>_<0|1>,
// podmenu, podmenu_rows, podmenu_probe, podmenu_pref_<on|off|delete>, podmenu_ax ----
static DMAPHeadsetRec *DMAPFakeHeadset(NSString *name, NSString *address, long long pid, int level) {
    DMAPHeadsetRec *h = [DMAPHeadsetRec new];
    h.name = name; h.address = address; h.productId = pid; h.level = level; h.apple = pid != 0; h.connected = YES; h.fake = YES; h.phones = YES;
    return h;
}
static DMAPRouteRec *DMAPFakeRoute(NSString *uid, unsigned modes, int current) {
    DMAPRouteRec *r = [DMAPRouteRec new]; r.type = 2; r.uid = uid; r.modes = modes; r.current = current; return r;
}
static void DMAPFakePart(NSMutableData *d, unsigned long long parts, int pct, int chg, NSString *group, NSString *match, long long pid) {
    MSBDAPPart p; memset(&p, 0, sizeof p);
    p.parts = parts; p.percent = pct; p.charging = chg; p.productId = pid;
    DMAPCopyStr(p.groupName, sizeof p.groupName, group); DMAPCopyStr(p.matchId, sizeof p.matchId, match);
    [d appendBytes:&p length:sizeof p];
}
static BOOL DMAPFakeKind(NSString *kind) {   // (the made-up headphones; NO: not a kind)
    unsigned m3 = (1u << kMSBDAPModeOff) | (1u << kMSBDAPModeTransparency) | (1u << kMSBDAPModeNoiseCancellation), m4 = m3 | (1u << kMSBDAPModeAdaptive);
    NSMutableArray *hs = [NSMutableArray array], *route = [NSMutableArray array];
    NSMutableData *parts = [NSMutableData data];
    BOOL pro = [kind isEqualToString:@"pro"] || [kind isEqualToString:@"two"];
    if (pro) {
        [hs addObject:DMAPFakeHeadset(@"Test AirPods Pro", @"00:00:00:00:00:a1", 0x200e, 75)];
        DMAPFakePart(parts, 3, 75, 0, @"Test AirPods Pro", @"test-group-1", 0x200e); DMAPFakePart(parts, 4, 40, 1, @"Test Case", @"test-group-1", 0x200e);
        [route addObject:DMAPFakeRoute(@"00:00:00:00:00:A1-tacl", m3, kMSBDAPModeNoiseCancellation)];
    }
    if ([kind isEqualToString:@"pro2"]) {
        [hs addObject:DMAPFakeHeadset(@"Test AirPods Pro", @"00:00:00:00:00:a2", 0x2014, 62)];
        DMAPFakePart(parts, 1, 80, 0, @"Test AirPods Pro", @"test-group-2", 0x2014); DMAPFakePart(parts, 2, 62, 1, @"Test AirPods Pro", @"test-group-2", 0x2014);
        DMAPFakePart(parts, 4, 15, 0, @"Test Case", @"test-group-2", 0x2014);
        [route addObject:DMAPFakeRoute(@"00:00:00:00:00:A2-tacl", m4, kMSBDAPModeAdaptive)];
    }
    if ([kind isEqualToString:@"ap2"]) {
        [hs addObject:DMAPFakeHeadset(@"Test AirPods", @"00:00:00:00:00:a3", 0x200f, 90)];
        DMAPFakePart(parts, 3, 90, 0, @"Test AirPods", @"test-group-3", 0x200f); DMAPFakePart(parts, 4, 55, 0, @"Test Case", @"test-group-3", 0x200f);
    }
    if ([kind isEqualToString:@"caseonly"]) {
        [hs addObject:DMAPFakeHeadset(@"Test AirPods", @"00:00:00:00:00:a4", 0x200f, 70)];
        DMAPFakePart(parts, 4, 40, 0, @"Test Case", @"test-group-4", 0x200f);
    }
    if ([kind isEqualToString:@"max"]) {
        [hs addObject:DMAPFakeHeadset(@"Test AirPods Max", @"00:00:00:00:00:a5", 0x200a, 58)];
        DMAPFakePart(parts, 0, 60, 0, @"Test AirPods Max", @"test-group-5", 0x200a);
        [route addObject:DMAPFakeRoute(@"00:00:00:00:00:A5-tacl", m3, kMSBDAPModeOff)];
    }
    if ([kind isEqualToString:@"other"] || [kind isEqualToString:@"two"]) [hs addObject:DMAPFakeHeadset(@"Test Headphones", @"00:00:00:00:00:b1", 0, 55)];
    if ([kind isEqualToString:@"unknown"]) [hs addObject:DMAPFakeHeadset(@"Test Headset", @"00:00:00:00:00:b2", 0, -1)];
    if (!hs.count) return NO;
    gAPFakeHeadsets = hs; gAPFakeParts = parts; gAPFakeRoute = route; gAPFakeErr = NO;
    return YES;
}
static UIButton *DMAPVisibleButton(void) {
    for (UIView *fg in gCopies.allObjects) {
        UIButton *b = objc_getAssociatedObject(fg, kAirPodsButtonKey);
        if (b && !b.hidden && fg.window && !fg.window.hidden && DMEffectiveAlpha(fg) > 0.5) return b;
    }
    return nil;
}
static NSString *DMAPUIDShape(NSString *uid, NSString *address) {   // (a uid's shape only: its length, whether its first 17 characters are the address, the text after them)
    BOOL p17 = MSBDAirPodsUIDMatches(uid.UTF8String, address.UTF8String);
    NSString *tail = p17 && uid.length > 17 ? [uid substringFromIndex:17] : @"";
    if (tail.length > 12) tail = [[tail substringToIndex:12] stringByAppendingString:@"..."];
    return [NSString stringWithFormat:@"uidLen %lu prefix17IsAddress %d looksLikeAddress %d uidTail '%@'", (unsigned long)uid.length, p17, MSBDAirPodsLooksLikeAddress(uid.UTF8String), p17 ? tail : @""];
}
static void DMAPProbe(void) {   // (read only: D0 and the real-headphones check -- counts, types, parts bits, levels, mode strings and shapes; never a name, an address or a whole uid)
    DMAPCheck();
    NSMutableString *o = [NSMutableString stringWithString:@"[podprobe]"];
    // (D0.4: the table's rows here)
    for (size_t i = 0; i < sizeof(kDMAPNeeds) / sizeof(kDMAPNeeds[0]); i++) {
        const DMAPNeedRow *r = &kDMAPNeeds[i];
        Class c = objc_getClass(r->cls);
        Method m = !c ? NULL : r->meta ? class_getClassMethod(c, sel_registerName(r->sel)) : class_getInstanceMethod(c, sel_registerName(r->sel));
        [o appendFormat:@"\n  %c[%s %s] %s%s", r->meta ? '+' : '-', r->cls, r->sel, m ? method_getTypeEncoding(m) : (c ? "none" : "no class"), DMAPRowOK(r) ? "" : " (NOT as the table)"];
    }
    [o appendFormat:@"\n  parts: headphones %d, battery records %d, noise control %d; route note %d; icons-updated %u, layouts asked %u; StockVPNItem %d",
        gAPPart[kDMAPPartHeadset], gAPPart[kDMAPPartParts], gAPPart[kDMAPPartNoise], gAPRouteNote != nil, gDMIconsUpdatedCalls, gDMIconsUpdatedLayouts, (gSBItemHooks & 1) != 0];
    // (D0.1: the item and its display items, the battery's views, the spans)
    Class ic = DMAPItemClass();
    SEL sBattID = NSSelectorFromString(@"batteryDisplayIdentifier");
    Method bm = ic ? class_getClassMethod(ic, sBattID) : NULL;
    id battID = bm && DMAPTypes((id)ic, sBattID, "@16@0:8") ? ((id (*)(id, SEL))objc_msgSend)((id)ic, sBattID) : nil;
    [o appendFormat:@"\n  item %s batteryDisplayIdentifier %s", ic ? class_getName(ic) : "MISSING", bm ? method_getTypeEncoding(bm) : "none"];
    for (UIView *fg in gCopies.allObjects) {
        if (!fg.window || fg.window.hidden || fg.bounds.size.width < 300.0 || DMEffectiveAlpha(fg) < 0.5) continue;
        id regions = DMCall(fg.superview, @"regions");
        if ([regions isKindOfClass:[NSDictionary class]]) for (id rid in regions) {
            id list = DMCall(regions[rid], @"displayItems");
            BOOL mine = NO;
            if ([list conformsToProtocol:@protocol(NSFastEnumeration)]) for (id di in list) if (ic && [DMCall(di, @"item") isKindOfClass:ic]) mine = YES;
            if (!mine) continue;
            [o appendFormat:@"\n  region %@ items %lu:", rid, (unsigned long)[(NSArray *)list count]];
            for (id di in list) {
                id it = DMCall(di, @"item"), v = DMCall(di, @"view"), ident = DMAPObj(di, NSSelectorFromString(@"identifier"));
                if (!(ic && [it isKindOfClass:ic])) continue;
                NSString *img = [v isKindOfClass:[UIImageView class]] ? [((UIImageView *)v).image description] : nil;   // (iPadOS's glyph: its symbol's or image's name)
                NSRange nm = img ? [img rangeOfString:@"named("] : NSMakeRange(NSNotFound, 0);
                NSString *glyph = nm.location != NSNotFound ? [img substringFromIndex:nm.location] : img ?: @"-";
                [o appendFormat:@" %@ %@ %@ shown=%d battery=%d samePointer=%d image %@;", ident, v ? NSStringFromClass([v class]) : @"-",
                    [v isKindOfClass:[UIView class]] ? NSStringFromCGRect([(UIView *)v convertRect:((UIView *)v).bounds toView:fg]) : @"-",
                    [v isKindOfClass:[UIView class]] && DMBattViewShown(v, fg), ident && battID && [ident isEqual:battID], ident && ident == battID,
                    [[glyph componentsSeparatedByString:@")"].firstObject stringByAppendingString:@")"]];
            }
        }
        NSMutableArray *views = [NSMutableArray array], *others = [NSMutableArray array], *battViews = [NSMutableArray array];
        BOOL battShown = NO, found = DMAPItemViews(fg, views, others, battViews, &battShown), stateRead = NO;
        long long btState = DMAPBluetoothState(fg, &stateRead);
        SEL reg = NSSelectorFromString(@"alwaysShowRegulatoryBluetoothIndicator");
        int regulatory = ic && [(id)ic respondsToSelector:reg] && DMAPTypes((id)ic, reg, "B16@0:8") ? ((BOOL (*)(id, SEL))objc_msgSend)((id)ic, reg) : -1;
        CGRect u = DMAPUnion(fg, views), br = DMAPUnion(fg, battViews);
        UIButton *btn = objc_getAssociatedObject(fg, kAirPodsButtonKey), *bbtn = objc_getAssociatedObject(fg, kBattButtonKey);
        BOOL rtl = DMBarRTL(fg);
        double gap = CGRectIsNull(u) || CGRectIsNull(br) ? -1 : (DMBarLead(fg, rtl, br) > DMBarLead(fg, rtl, u) ? DMBarLead(fg, rtl, br) - DMBarTrail(fg, rtl, u) : DMBarLead(fg, rtl, u) - DMBarTrail(fg, rtl, br));
        CGRect ov = btn && bbtn && !btn.hidden && !bbtn.hidden ? CGRectIntersection(btn.frame, bbtn.frame) : CGRectNull;
        CGRect onScreen = btn && !btn.hidden ? [fg convertRect:btn.frame toCoordinateSpace:(fg.window.screen ?: [UIScreen mainScreen]).coordinateSpace] : CGRectNull;
        [o appendFormat:@"\n  copy %p: walk %d, views %lu (shown battery display %d), bluetooth state %lld (read %d, regulatory indicator %d), headphones item %d (1.8.8.1's rule %d), neighbours %lu, battery views %@ gap %.1f; spans airpods %@ battery %@ overlap %.1f; button on screen %@ hidden %d",
            fg, found, (unsigned long)views.count, battShown, btState, stateRead, regulatory, MSBDAirPodsItemIsHeadphones((int)views.count, battShown, stateRead, btState),
            battShown && views.count > 0, (unsigned long)others.count, NSStringFromCGRect(br), gap, btn ? NSStringFromCGRect(btn.frame) : @"-",
            bbtn ? NSStringFromCGRect(bbtn.frame) : @"-", CGRectIsNull(ov) ? 0.0 : ov.size.width, NSStringFromCGRect(onScreen), btn ? btn.hidden : 1];
        break;
    }
    // (fix 8, D0.5-D0.6, K1, K2: the data, counts and shapes only)
    NSArray<DMAPHeadsetRec *> *heads = DMAPReadHeadsets();
    [o appendFormat:@"\n  headphones: %lu listed (with a battery level %u, headphones by iPadOS's type %u, Apple audio %u); reads %u", (unsigned long)heads.count, gAPBattDevices,
        gAPHeadphoneTypes, gAPAppleAudio, gAPReadCount];
    for (DMAPHeadsetRec *h in heads) [o appendFormat:@" [%@ level %d pid 0x%llx]", DMWiFiTag(h.name), h.level, h.productId];
    NSData *pd = DMAPPartsNow();
    int np = (int)(pd.length / sizeof(MSBDAPPart));
    const MSBDAPPart *pp = pd.bytes;
    [o appendFormat:@"\n  batterycenter observer %d delivered %u records %d internal %u parts", gAPBatteryWatch != nil, gAPPartsDeliveries, np, gAPPartsInternal];
    for (int i = 0; i < np; i++) [o appendFormat:@" %llu:%d%%%@", pp[i].parts, pp[i].percent, pp[i].charging ? @"+" : @""];
    for (DMAPHeadsetRec *h in heads) {
        int caseI = -1, budI = -1;
        for (int i = 0; i < np; i++) { if ((pp[i].parts & 7) == 4 && caseI < 0) caseI = i; if ((pp[i].parts & 3) && budI < 0) budI = i; }
        MSBDAPHeadset ch; memset(&ch, 0, sizeof ch); DMAPCopyStr(ch.name, sizeof ch.name, h.name); ch.productId = h.productId;
        int idx[MSBD_AP_MAX_PARTS], g = MSBDAirPodsGroupFor(&ch, pp, np, idx, MSBD_AP_MAX_PARTS);
        [o appendFormat:@"\n  K1 %@: group %d case %d caseMatchIdEqual %d budsGroupNameIsBTName %d caseGroupNameIsBTName %d productIdEqual %d", DMWiFiTag(h.name), g, caseI >= 0,
            caseI >= 0 && budI >= 0 && !strcmp(pp[caseI].matchId, pp[budI].matchId), budI >= 0 && !strcmp(pp[budI].groupName, ch.name),
            caseI >= 0 && !strcmp(pp[caseI].groupName, ch.name), budI >= 0 && pp[budI].productId == h.productId];
    }
    id route = DMAPSystemRoute(), ep = DMAPEndpoint();
    id ep2 = route ? DMAPObj(route, NSSelectorFromString(@"endpoint")) : nil;
    NSArray<DMAPRouteRec *> *rt = DMAPReadRoute();
    NSMutableString *types = [NSMutableString string]; unsigned type2 = 0;
    for (DMAPRouteRec *r in rt) { [types appendFormat:@"%s%u", types.length ? "," : "", r.type]; if (r.type == 2) type2++; }
    [o appendFormat:@"\n  route made %d endpoint %@ devices %lu types %@ endpointIsObject %d read %.2f ms", route != nil, ep ? NSStringFromClass([ep class]) : @"-", (unsigned long)rt.count,
        types, ep && ep == ep2, gAPRouteReadMs];
    for (DMAPRouteRec *r in rt) {
        if (r.type != 2) continue;
        NSMutableString *ms = [NSMutableString string];
        for (int m = 0; m < kMSBDAPModes; m++) if (r.modes & (1u << m)) [ms appendFormat:@"%s%s", ms.length ? "," : "", kMSBDAPModeTitles[m]];
        [o appendFormat:@"\n  K2 type2 %u %@ modes %@ current %s", type2, DMAPUIDShape(r.uid, heads.firstObject.address ?: @""), ms, r.current >= 0 ? kMSBDAPModeTitles[r.current] : "none"];
    }
    // (D0.7: the glyphs here)
    [o appendString:@"\n  glyphs:"];
    for (int k = kMSBDAPCellBoth; k <= MSBD_AP_GLYPH_CHARGING; k++) {
        const char *word = ""; const char *const *chain = MSBDAirPodsGlyphs(k, &word);
        for (int j = 0; chain && chain[j]; j++) [o appendFormat:@" %s %d;", chain[j], [UIImage systemImageNamed:@(chain[j])] != nil];
    }
    DMLog(o);
}
static BOOL DMAPTrigger(NSString *cmd) {
    if ([cmd hasPrefix:@"podfake_part_"]) {   // podfake_part_<h|p|n>_<0|1>: with a test device, that part shown as missing (0) or there (1)
        NSArray *q = [[cmd substringFromIndex:13] componentsSeparatedByString:@"_"];
        int part = [q.firstObject isEqualToString:@"h"] ? kDMAPPartHeadset : [q.firstObject isEqualToString:@"p"] ? kDMAPPartParts : kDMAPPartNoise;
        if (q.count > 1 && [q[1] boolValue]) gAPFakePartsOff &= ~(1u << part); else gAPFakePartsOff |= 1u << part;
        DMLog([NSString stringWithFormat:@"[podmenu] test parts off: %u", gAPFakePartsOff]);
        DMAPSourceSaid(YES, YES);
        return YES;
    }
    if ([cmd hasPrefix:@"podfake_bar_"]) {   // podfake_bar_glyph / _level: iPadOS's item for the made-up headphones as the glyph alone (AirPods on 17/18),
        gAPFakeGlyphOnly = [[cmd substringFromIndex:12] isEqualToString:@"glyph"];   // or with their level (the default); at once if they are on
        gAPFakeNoItem = [[cmd substringFromIndex:12] isEqualToString:@"none"];   // (_none, 1.8.8.2: no item for them at all, iPadOS 15.6.1's real case)
        DMLog([NSString stringWithFormat:@"[podmenu] test: iPadOS's item %@", gAPFakeNoItem ? @"not shown (our own icon's case)" : gAPFakeGlyphOnly ? @"the glyph alone" : @"the glyph and their level"]);
        if (gAPFake) DMAPFakeShowItem();
        return YES;
    }
    if ([cmd hasPrefix:@"podfake_"]) {   // podfake_<kind> / _err / _drop / _off: made-up headphones in the three caches, iPadOS's item shown
        NSString *k = [cmd substringFromIndex:8];
        if ([k isEqualToString:@"off"]) {
            gAPFake = 0; gAPFakeHeadsets = nil; gAPFakeParts = nil; gAPFakeRoute = nil; gAPFakeErr = NO; gAPFakePartsOff = 0;
            DMAPFakeBarItem(@"off");
            DMLog(@"[podmenu] test device off: the real state");
            DMAPSourceSaid(YES, YES);
            return YES;
        }
        if ([k isEqualToString:@"err"]) { gAPFakeErr = YES; DMLog(@"[podmenu] test: the next noise change fails"); return YES; }
        if ([k isEqualToString:@"drop"]) {
            for (DMAPHeadsetRec *h in gAPFakeHeadsets) h.connected = NO;
            DMAPFakeBarItem(@"off");
            DMLog(@"[podmenu] test: the headphones dropped");
            DMAPSourceSaid(YES, YES);
            return YES;
        }
        if (!DMAPFakeKind(k)) { DMLog([NSString stringWithFormat:@"[podmenu] podfake_%@: no such kind", k]); return YES; }
        gAPFake = 1;
        DMAPFakeShowItem();
        DMLog([NSString stringWithFormat:@"[podmenu] test device: %@ (iPadOS's item: %@)", k, gAPFakeNoItem ? @"none" : gAPFakeGlyphOnly ? @"the glyph alone" : @"the glyph and their level"]);
        DMAPSourceSaid(YES, YES);
        return YES;
    }
    if ([cmd isEqualToString:@"podmenu"]) {   // open the AirPods menu from the visible status bar
        UIButton *b = DMAPVisibleButton();
        if (b) DMOpenAirPodsMenu(b); else DMLog(@"[podmenu] podmenu: no AirPods button on the screen (switch off, or no headphones)");
        return YES;
    }
    if ([cmd isEqualToString:@"podmenu_rows"]) {   // what the menu would show now
        BOOL open = gAPMenuOpen;
        if (!open) { DMAPCheck(); gAPMenuHeadsets = nil; DMAPMergeHeadsets(DMAPReadHeadsets()); gAPRoute = DMAPReadRoute(); }
        NSString *log = nil; DMAPMenuItems(NULL, &log);
        if (!open) { gAPMenuHeadsets = nil; gAPRoute = nil; }
        DMLog([NSString stringWithFormat:@"[podmenu] menu now: %@", log]);
        return YES;
    }
    if ([cmd isEqualToString:@"podmenu_probe"]) { DMAPProbe(); return YES; }
    if ([cmd hasPrefix:@"podmenu_pref_"]) {   // podmenu_pref_on / _off / _delete: the Settings switch, as Settings writes it (delete: never set)
        NSString *w = [cmd substringFromIndex:13];
        CFPreferencesSetValue(CFSTR(MSBD_AIRPODS_MENU_KEY), [w isEqualToString:@"delete"] ? NULL : ([w isEqualToString:@"on"] ? kCFBooleanTrue : kCFBooleanFalse), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        notify_post("com.besiktasliseba.macstatusbar/prefsChanged");
        DMLog([NSString stringWithFormat:@"[podmenu] pref %@", w]);
        return YES;
    }
    if ([cmd isEqualToString:@"podmenu_ax"]) {   // the AirPods button as VoiceOver gets it, and how many of the bar's elements say Headphones or Battery
        UIButton *b = DMAPVisibleButton();
        UIView *fg = b.superview;
        NSHashTable *covered = fg ? objc_getAssociatedObject(fg, kAPCoveredKey) : nil;
        int heads = 0, batts = 0;
        NSMutableArray *todo = [NSMutableArray arrayWithObject:fg.superview ?: (fg ?: [UIView new])];
        for (NSUInteger i = 0; i < todo.count && i < 200; i++) {
            id e = todo[i];
            if ([e isAccessibilityElement]) { NSString *l = [e accessibilityLabel]; if ([l isEqualToString:@"Headphones"]) heads++; if ([l isEqualToString:@"Battery"]) batts++; }
            NSArray *kids = [e accessibilityElements];
            if (kids.count) [todo addObjectsFromArray:kids];
            else if ([e isKindOfClass:[UIView class]] && ![e isAccessibilityElement]) [todo addObjectsFromArray:((UIView *)e).subviews];
        }
        DMLog([NSString stringWithFormat:@"[podmenu] accessibility: button %@ (label %@, hint %@, value length %lu); iPadOS views covered %lu; elements Headphones %d, Battery %d",
            b ? @"shown" : @"none", b.accessibilityLabel, b.accessibilityHint, (unsigned long)b.accessibilityValue.length, (unsigned long)covered.allObjects.count, heads, batts]);
        return YES;
    }
    return NO;
}
#endif

// ==== END SECTION: AirPodsMenu ====

// ==== SECTION: LiveActivities ====
// LiveActivities.h -- Live Activities in the menu bar (MacStatusBar&Dock 1.8.4 item 1, as macOS 27.3 shows them), included into StatusBar.x after
// CC18Tiles.h. Plan: plans/release-1.8.4.md, plans/live-activities-research.md (KT's answers, 6 Nov). The rules: common/LiveActivities.h (plain C,
// tools/test-liveactivities.sh).
//
// A small black pill each, left of the menu bar's status icons (and of our own Wi-Fi, VPN, mute and SSH icons), in KT's order: a call (its time),
// a timer (its countdown), Now Playing (the artwork and moving bars), then other apps' Live Activities (17/18: LiveActivityApps.h). What does not
// fit before the bar's middle goes into a "+N" pill. A tap opens a card under the pill, in our menus' window, drawn by us: Now Playing's artwork,
// title, artist, scrubber and back / play-pause / forward; a timer's countdown with pause / resume and cancel; a call's name and time with mute and
// end; an app's activity. The card's title opens the app. An activity that ended (a timer that rang, a call hung up, music paused) stays greyed and
// tappable for MSBD_LA_ENDED_KEEP, then goes; one ended from its own card goes at once.
// Settings > Status Bar > Live Activities in Menu Bar (on unless switched off) with its page: Now Playing, Timers, Calls, Apps (each on unless off).
//
// Where each kind comes from (the same on iPadOS 15-18):
//  - Now Playing: MediaRemote, as our Control Center's Now Playing tile reads it (CCTiles.h), its info and whether it plays asked on our queue, the
//    artwork decoded there; the scrubber seeks with MRMediaRemoteSetElapsedTime. Its change notifications only mark it to be read again.
//  - Timers: MobileTimer's MTTimerManager (the client SpringBoard's own Lock Screen timer uses), our own instance, made once SpringBoard is up and
//    kept for its life (never freed: a private object's -dealloc can assume a life we never gave it -- the 22 Sep incident); its timers asked
//    through their NAFuture, read again on its change notifications. Pause / resume / cancel act on the current timer (-pauseCurrentTimer ...);
//    another timer's card opens the Clock app instead.
//  - Calls: TelephonyUtilities' TUCallCenter (as MixAudio's call check reads it, StatusBar.x DMAudioCallBundleIDs): the current calls with this iPad
//    as their end, read again on its call notifications; mute is the call's own -setUplinkMuted:, end -disconnectCall:. iOS's own call icon stays.
// Every private class and method is asked through a table of the exact types it was read with (DMLATypesOK): a part whose rows are not all there
// stays off, with a line in the log, and none of it is asked before SpringBoard has been up 8 s. Nothing runs while the switch is off; with the
// screen off the 1 s clock and the card's refresh stop (DMGateTimer). Logs never name a track, a caller or a timer: kinds, counts and short ids.
// Every engine and the side Dock: the pills are in the bar's copies and the card in our menus' window, as every other menu of the bar.
#include "../common/LiveActivities.h"
#include "../common/HiddenApps.h"   // (D54: what a hidden app plays or shows is not in the bar)

@class DMLAPill;
static void DMLAMenuGone(NSString *why);
static void DMLAChanged(NSString *why);
static void DMLARefreshPillsOf(NSString *uid);   // (an item's pills redrawn in place: below, with the pills)
static void DMLAStartSources(void);
static void DMLAOpenCard(DMLAPill *pill);
static BOOL DMLAAppsLive(void);           // (LiveActivityApps.h: the 17/18 path runs on this iPad)
static void DMLAAppsApply(BOOL on);
static void DMLAAppsOpen(NSString *uid);
static UIView *DMLAAppsHostedView(NSString *uid, CGFloat width, CGFloat *height);
static void DMLAAppsCardGone(void);
static void DMLAAppsHostsKeep(NSSet<NSString *> *uids);   // (LiveActivityApps.h: the live views no section of the open card holds any more go)
static void DMLAAppsHostTearDown(NSString *uid);          // (... one activity's live view goes now)
static void DMLAAppsHostsAppear(void);                     // (... and those now on the screen are told so)
enum { kDMLASrcNowPlaying = 0, kDMLASrcTimers, kDMLASrcCalls, kDMLASrcs };
static void DMLASrcChanged(int src, double delay, double minGap);   // (a source's change notification: read again, see below)

// ---- state -------------------------------------------------------------------------------------------------------------------------------------
static BOOL gLAOn = NO;                       // Settings > Status Bar > Live Activities in Menu Bar (DMLAApplyPrefs)
static BOOL gLAKindOn[kMSBDLAKinds];          // its page: Calls, Timers, Now Playing, Apps
static BOOL gLAApplied = NO;                  // (the switches applied once SpringBoard is up: DMLAApplyPrefs)
static double gLAKeep = MSBD_LA_ENDED_KEEP;   // (tests: la_keep_<s>)
static const void *kLAPillsKey = &kLAPillsKey;   // per bar copy: its pills (NSMutableArray<DMLAPill *>), direct subviews of the copy as our other items
static __weak DMLAPill *gLACardPill = nil;    // the pill whose card is open
static __weak UIView *gLACard = nil;          // the open card
static NSTimer *gLAClock = nil;               // 1 s while a pill shows a running clock (a timer, a connected call)
static NSTimer *gLACardTimer = nil;           // 0.5 s while a card is open
static NSMutableSet<NSString *> *gLAGoneAtOnce;   // uids ended from their own card: removed at once when their source drops them
static BOOL gLACardRebuildPending = NO;       // (a rebuild of the open card waits for a scrubber's drag to end: review 1.8.4 L6)
static void DMLARebuildOpenCard(void);

@interface DMLAItem : NSObject
@property (nonatomic) int kind;
@property (nonatomic, copy) NSString *uid, *bundleID, *title, *subtitle;
@property (nonatomic) double endedAt;         // CACurrentMediaTime of its end (0: live)
@property (nonatomic) double rank;            // the order in its kind (common/LiveActivities.h MSBDLACompare)
@property (nonatomic) BOOL fake;              // (tests: la_fake_ -- its buttons only log)
// a timer
@property (nonatomic) int timerState;         // kMSBDLATimerRunning / Paused / Ringing
@property (nonatomic) double fireAt;          // running: CACurrentMediaTime when it rings
@property (nonatomic) double left;            // paused: seconds left
@property (nonatomic) BOOL current;           // MobileTimer's current timer: the card's buttons act on it (where a timer can't be acted on by itself)
@property (nonatomic, strong) id timerObj;    // (its MTTimer as last read: 17's card buttons act on it -- DMLATimerActsOn)
// a call
@property (nonatomic) BOOL connected, held, incoming, muted, video;
@property (nonatomic) BOOL onThisDevice;      // (its end is this iPad, as TelephonyUtilities says: only then mute and end -- review 1.8.4 L7)
@property (nonatomic) double callStart;       // CACurrentMediaTime of the call's start, from its duration
@property (nonatomic, strong) id call;        // (TUCall: its mute and end; never logged)
// Now Playing
@property (nonatomic) BOOL playing;
@property (nonatomic) double pausedAt;        // when it was first seen paused (MSBDLANowPlayingEnded)
@property (nonatomic, strong) UIImage *art;
@property (nonatomic, copy) NSString *artKey;
@property (nonatomic) double elapsed, elapsedStamp, rate, duration;   // the position at elapsedStamp (CACurrentMediaTime), its rate, the length
@end
@implementation DMLAItem
@end
static NSMutableDictionary<NSString *, DMLAItem *> *gLAItems;   // uid -> item (live and ended)
static NSArray<DMLAItem *> *gLAShownCache = nil;                 // (the shown ones in order, until the next change)

static dispatch_queue_t DMLAQueue(void) {
    static dispatch_queue_t q; static dispatch_once_t once;
    dispatch_once(&once, ^{ q = dispatch_queue_create("com.besiktasliseba.macstatusbar.liveactivities", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0)); });
    return q;
}
// A method of exactly these types (a class method with meta); every private call of this file is made only with the types it was read with.
static BOOL DMLATypes(Class c, const char *sel, const char *types, BOOL meta) {
    Method m = !c ? NULL : meta ? class_getClassMethod(c, sel_registerName(sel)) : class_getInstanceMethod(c, sel_registerName(sel));
    const char *t = m ? method_getTypeEncoding(m) : NULL;
    return t && !strcmp(t, types);
}
// own: the class must define the method itself -- an inherited one can have the same types (NSObject's -init is "@16@0:8" too, so a row for a
// class's own -init would pass with no -init of its own: review 1.8.4 M1).
typedef struct { const char *cls, *sel, *enc; BOOL meta, optional, own; } DMLANeedRow;
static BOOL DMLAOwnMethod(Class c, SEL s) {   // (in c's own method list, not a superclass's)
    unsigned n = 0;
    Method *ms = c ? class_copyMethodList(c, &n) : NULL;
    BOOL found = NO;
    for (unsigned i = 0; i < n && !found; i++) found = method_getName(ms[i]) == s;
    free(ms);
    return found;
}
// Every row of `rows` there with its types (an optional row may be missing); the missing ones named in *missing.
static BOOL DMLATypesOK(const DMLANeedRow *rows, size_t n, NSMutableArray<NSString *> *missing) {
    BOOL ok = YES;
    for (size_t i = 0; i < n; i++) {
        Class c = objc_getClass(rows[i].cls);
        BOOL there = DMLATypes(c, rows[i].sel, rows[i].enc, rows[i].meta);
        if (there && rows[i].own && !DMLAOwnMethod(rows[i].meta ? object_getClass((id)c) : c, sel_registerName(rows[i].sel))) there = NO;   // (inherited only)
        if (there) continue;
        if (!rows[i].optional) ok = NO;
        [missing addObject:[NSString stringWithFormat:@"%@%c[%s %s]", rows[i].optional ? @"(optional) " : @"", rows[i].meta ? '+' : '-', rows[i].cls, rows[i].sel]];
    }
    return ok;
}
// ---- what runs where it has been seen to work ----
// The parts of this feature that start something in SpringBoard no release of ours started before -- MobileTimer's timer manager of our own, and
// MediaRemote's seek -- run only on the exact iPadOS versions where the device pass has seen them work (plans/v184.md: a real Clock timer, a real
// seek): common/LiveActivities.h kMSBDLATimersChecked / kMSBDLASeekChecked, which Settings asks too (the Timers row). Empty lists: off everywhere,
// Live Activities on by default included (review 1.8.4 M1); the apps' path's lists are there too (kMSBDLAAppsListChecked, kMSBDLAAppsHostChecked).
// Now Playing's reads are the ones our Control Center has made since 1.8.0; the calls' are read only once TelephonyUtilities itself has posted a
// call notification (its call center there already), never made by us.
#if DEBUG
static BOOL gLATimersForced = NO, gLASeekForced = NO;   // (the device pass on a debug build: la_timers_try, la_seek_try)
#endif
static BOOL DMLATimersAllowed(void) {
#if DEBUG
    if (gLATimersForced) return YES;
#endif
    NSOperatingSystemVersion v = [NSProcessInfo processInfo].operatingSystemVersion;
    return MSBDLATimersListed(v.majorVersion, v.minorVersion, v.patchVersion) != 0;
}
static BOOL DMLASeekAllowed(void) {
#if DEBUG
    if (gLASeekForced) return YES;
#endif
    NSOperatingSystemVersion v = [NSProcessInfo processInfo].operatingSystemVersion;
    return MSBDLASeekListed(v.majorVersion, v.minorVersion, v.patchVersion) != 0;
}
static NSString *DMLAShort(NSString *s) { return s.length ? [NSString stringWithFormat:@"%08x", (unsigned)(s.hash & 0xffffffff)] : @"-"; }   // (a short id in logs)
static NSString *DMLAAppName(NSString *bid) {
    if (!bid.length) return nil;
    id name = DMCall(DMProxyForBundle(bid), @"localizedName");
    return [name isKindOfClass:[NSString class]] && [name length] ? name : nil;
}

// ---- the shown items --------------------------------------------------------------------------------------------------------------------------
static int DMLAOrder(DMLAItem *a, DMLAItem *b) {
    MSBDLAOrderKey x = { a.kind, a.endedAt > 0, a.rank, a.uid.UTF8String }, y = { b.kind, b.endedAt > 0, b.rank, b.uid.UTF8String };
    return MSBDLACompare(&x, &y);
}
// (an app hidden with Face ID has no pill: asked here too, 680 -- a call of such an app named it and the caller, and nobody says so when an app that has a
//  pill is hidden: its pill goes with the bar's next layout. Asked only while there is a pill at all, and iPadOS at most once a second)
static NSArray<DMLAItem *> *DMLAShownItems(void) {
    static NSSet<NSString *> *then;
    NSSet<NSString *> *hidden = gLAItems.count ? MSBDSystemHiddenApps() : nil;
    if (gLAShownCache && (hidden == then || !gLAItems.count || [hidden isEqualToSet:then ?: [NSSet set]])) return gLAShownCache;
    then = hidden;
    double now = CACurrentMediaTime();
    NSMutableArray<DMLAItem *> *out = [NSMutableArray array];
    if (gLAOn) for (DMLAItem *it in gLAItems.allValues)
        if (it.kind >= 0 && it.kind < kMSBDLAKinds && gLAKindOn[it.kind] && MSBDLAShown(it.endedAt, now, gLAKeep) && !(it.bundleID.length && [hidden containsObject:it.bundleID])) [out addObject:it];
    [out sortUsingComparator:^NSComparisonResult(DMLAItem *a, DMLAItem *b) { return (NSComparisonResult)DMLAOrder(a, b); }];
    gLAShownCache = [out copy];
    return gLAShownCache;
}
// Ended ones past their time go (each end schedules one look at its time; this also runs with every change).
static void DMLAPrune(void) {
    double now = CACurrentMediaTime();
    NSMutableArray<NSString *> *gone = [NSMutableArray array];
    for (DMLAItem *it in gLAItems.allValues) if (!MSBDLAShown(it.endedAt, now, gLAKeep)) [gone addObject:it.uid];
    if (!gone.count) return;
    [gLAItems removeObjectsForKeys:gone];
    DMLAChanged([NSString stringWithFormat:@"%lu ended past their time", (unsigned long)gone.count]);
}
static void DMLAEnd(DMLAItem *it, NSString *why) {
    if (!it || it.endedAt > 0) return;
    if ([gLAGoneAtOnce containsObject:it.uid]) {   // (ended from its own card: no greyed stay)
        [gLAGoneAtOnce removeObject:it.uid];
        [gLAItems removeObjectForKey:it.uid];
        DMLog([NSString stringWithFormat:@"[liveact] %@ %@ ended from its card: gone", it.kind == kMSBDLACall ? @"call" : @"timer", DMLAShort(it.uid)]);
        return;
    }
    it.endedAt = CACurrentMediaTime();
    if (it.kind == kMSBDLAApp) DMLAAppsHostTearDown(it.uid);   // (its live view goes now, also while its card stays open, greyed: review 1.8.4 P2-L2)
    DMLog([NSString stringWithFormat:@"[liveact] kind %d %@ ended (%@): greyed for %.0f s", it.kind, DMLAShort(it.uid), why, gLAKeep]);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((gLAKeep + 0.2) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMLAPrune(); });
}
static BOOL DMLANeedsClock(void) {
    double now = CACurrentMediaTime();   // (a timer past its end counts no more: 0:00 stays without the clock -- review 1.8.4 L5)
    for (DMLAItem *it in DMLAShownItems())
        if (it.endedAt <= 0 && ((it.kind == kMSBDLATimer && it.timerState == kMSBDLATimerRunning && it.fireAt > now) || (it.kind == kMSBDLACall && it.connected && !it.held))) return YES;
    return NO;
}
static void DMLAClockTick(void);
static void DMLAClockApply(void) {
    BOOL want = gLAOn && DMLANeedsClock();
    if (want == (gLAClock != nil)) return;
    if (!want) { [gLAClock invalidate]; gLAClock = nil; return; }
    gLAClock = [NSTimer timerWithTimeInterval:1.0 repeats:YES block:^(NSTimer *t) { DMLAClockTick(); }];
    gLAClock.tolerance = 0.1;
    [[NSRunLoop mainRunLoop] addTimer:gLAClock forMode:NSRunLoopCommonModes];
    DMGateTimer(gLAClock);   // (with the screen off it waits)
}
static void DMLARebuildOpenCard(void);
// Something changed (an item came, went, ended or changed its state): the bars are laid out again, the clock and an open card follow.
static void DMLAChanged(NSString *why) {
    if (![NSThread isMainThread]) { dispatch_async(dispatch_get_main_queue(), ^{ DMLAChanged(why); }); return; }
    gLAShownCache = nil;
    for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout];
    DMLAClockApply();
    DMLARebuildOpenCard();
    if (why && DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[liveact] %@: %lu shown", why, (unsigned long)DMLAShownItems().count]);
}
static void DMLAUpsert(DMLAItem *it, NSString *why) {
    if (!gLAItems) gLAItems = [NSMutableDictionary dictionary];
    BOOL fresh = gLAItems[it.uid] == nil;
    gLAItems[it.uid] = it;
    if (fresh) DMLog([NSString stringWithFormat:@"[liveact] kind %d %@ shown (%@)", it.kind, DMLAShort(it.uid), why]);
    DMLAChanged(nil);
}
static void DMLADropKind(int kind) {
    NSMutableArray *gone = [NSMutableArray array];
    for (DMLAItem *it in gLAItems.allValues) if (it.kind == kind) [gone addObject:it.uid];
    [gLAItems removeObjectsForKeys:gone];
}

// ---- Now Playing (MediaRemote) ----------------------------------------------------------------------------------------------------------------
typedef void (*DMLAMRInfoFn)(dispatch_queue_t, void (^)(CFDictionaryRef));
typedef void (*DMLAMRPlayingFn)(dispatch_queue_t, void (^)(Boolean));
typedef void (*DMLAMRRegisterFn)(dispatch_queue_t);
typedef Boolean (*DMLAMRSendFn)(uint32_t, CFDictionaryRef);
typedef void (*DMLAMRDisplayIDFn)(dispatch_queue_t, void (^)(CFStringRef));
typedef void (*DMLAMRSeekFn)(double);
static struct { DMLAMRInfoFn info; DMLAMRPlayingFn playing; DMLAMRRegisterFn reg; DMLAMRSendFn send; DMLAMRDisplayIDFn app; DMLAMRSeekFn seek; BOOL ok, started; } gLAMR;
enum { kDMLAMRPlay = 0, kDMLAMRPause = 1, kDMLAMRToggle = 2, kDMLAMRNext = 4, kDMLAMRPrevious = 5 };   // (MRMediaRemoteSendCommand's commands)
static unsigned gLANPGen = 0;
#if DEBUG
static int gLAFakeNP = 0;   // (tests: la_fake_np_<1|2> -- a made-up track playing / paused; 0 the real one)
#endif
static void DMLANowPlayingApply(NSString *bid, NSString *title, NSString *line, BOOL playing, UIImage *art, NSString *artKey, double elapsed, double age, double rate, double duration) {
    if (!gLAOn || !gLAKindOn[kMSBDLANowPlaying]) return;
    DMLAItem *it = gLAItems[@"np"];
    if (bid.length && [MSBDSystemHiddenApps() containsObject:bid]) {   // (D54, 649: an app hidden with Face ID has no pill: its name, what it plays and the picture stood in the bar)
        if (it) { [gLAItems removeObjectForKey:@"np"]; DMLAChanged(@"what plays now is a hidden app's"); }
        return;
    }
    double now = CACurrentMediaTime();
    BOOL hasApp = bid.length > 0 || title.length > 0;
    double ended = MSBDLANowPlayingEnded(hasApp, title.length > 0 || bid.length > 0, playing, (it && it.endedAt <= 0) ? 0.0 : it.pausedAt, now);
    if (ended < 0) {   // (no app now: a pill that was there ends)
        if (it && it.endedAt <= 0) { it.playing = NO; DMLAEnd(it, @"no app plays"); DMLAChanged(nil); }
        return;
    }
    BOOL fresh = !it;
    if (fresh && !playing) return;   // (a player first seen paused -- left paused before a respring -- gets no pill until it plays)
    if (fresh) { it = [DMLAItem new]; it.kind = kMSBDLANowPlaying; it.uid = @"np"; }
    BOOL wasEnded = it.endedAt > 0, wasPlaying = it.playing;
    it.bundleID = bid; it.title = title.length ? title : DMLAAppName(bid); it.subtitle = line;
    it.playing = playing;
    if (artKey) { if (art) it.art = art; else if (![artKey isEqual:it.artKey]) it.art = nil; it.artKey = artKey; } else { it.art = nil; it.artKey = nil; }   // (a new picture that could not be read: none)
    it.elapsed = elapsed; it.elapsedStamp = now - (age > 0 ? age : 0); it.rate = playing ? rate : 0.0; it.duration = duration;
    if (ended > 0) {   // (paused: ended from the pause on, unless it plays again)
        if (!wasEnded) {
            it.pausedAt = ended; it.endedAt = ended;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((gLAKeep + 0.2) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMLAPrune(); });
            DMLog(@"[liveact] Now Playing paused: greyed until it plays again or its time is up");
        }
    } else { it.pausedAt = 0; it.endedAt = 0; }
    if (fresh) { if (!MSBDLAShown(it.endedAt, now, gLAKeep)) return; DMLAUpsert(it, playing ? @"playing" : @"paused"); return; }
    if (wasEnded != (it.endedAt > 0) || wasPlaying != playing) DMLAChanged(nil);
    else {   // (the same state: its pills redrawn in place, a copy laid out only when one now needs another width; an open card -- review 1.8.4 L9)
        DMLARefreshPillsOf(@"np");
        DMLARebuildOpenCard();
    }
}
static void DMLANowPlayingRead(void) {
#if DEBUG
    if (gLAFakeNP) {
        static UIImage *fake;
        if (!fake) fake = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(96, 96)] imageWithActions:^(UIGraphicsImageRendererContext *c) {
            [[UIColor systemIndigoColor] setFill]; UIRectFill(CGRectMake(0, 0, 96, 96)); [[UIColor systemPinkColor] setFill]; UIRectFill(CGRectMake(0, 48, 96, 48));
        }];
        DMLANowPlayingApply(@"com.apple.Music", @"Test Track With A Long Title", @"Test Artist", gLAFakeNP == 1, fake, @"fake", 42.0, 0, 1.0, 215.0);
        return;
    }
#endif
    if (!gLAMR.ok) return;
    unsigned gen = ++gLANPGen;
    NSString *haveKey = gLAItems[@"np"].artKey;
    dispatch_async(DMLAQueue(), ^{ gLAMR.playing(DMLAQueue(), ^(Boolean playing) {
        gLAMR.info(DMLAQueue(), ^(CFDictionaryRef infoRef) {
            NSDictionary *info = [(__bridge NSDictionary *)infoRef copy] ?: @{};
            NSString *(^str)(NSString *) = ^NSString *(NSString *k) { id v = info[k]; return [v isKindOfClass:[NSString class]] ? v : nil; };
            double (^num)(NSString *) = ^double(NSString *k) { id v = info[k]; return [v isKindOfClass:[NSNumber class]] ? [v doubleValue] : 0.0; };
            NSString *title = str(@"kMRMediaRemoteNowPlayingInfoTitle"), *artist = str(@"kMRMediaRemoteNowPlayingInfoArtist"), *album = str(@"kMRMediaRemoteNowPlayingInfoAlbum");
            double duration = num(@"kMRMediaRemoteNowPlayingInfoDuration"), elapsed = num(@"kMRMediaRemoteNowPlayingInfoElapsedTime");
            double rate = info[@"kMRMediaRemoteNowPlayingInfoPlaybackRate"] ? num(@"kMRMediaRemoteNowPlayingInfoPlaybackRate") : 1.0;
            id stamp = info[@"kMRMediaRemoteNowPlayingInfoTimestamp"];
            double age = [stamp isKindOfClass:[NSDate class]] ? -[(NSDate *)stamp timeIntervalSinceNow] : 0.0;
            NSData *data = [info[@"kMRMediaRemoteNowPlayingInfoArtworkData"] isKindOfClass:[NSData class]] ? info[@"kMRMediaRemoteNowPlayingInfoArtworkData"] : nil;
            id ident = info[@"kMRMediaRemoteNowPlayingInfoArtworkIdentifier"];
            NSString *key = data ? ([ident isKindOfClass:[NSString class]] ? ident : [NSString stringWithFormat:@"%lu.%lu", (unsigned long)data.length, (unsigned long)data.hash]) : nil;
            UIImage *art = nil;
            if (data && ![key isEqual:haveKey]) { UIImage *full = [UIImage imageWithData:data]; art = [full imageByPreparingThumbnailOfSize:CGSizeMake(128, 128)] ?: full; }   // (another picture: decoded here)
            NSString *line = artist.length ? artist : album;
            void (^show)(NSString *) = ^(NSString *bid) {
                MSBDSystemHiddenApps();   // (asked here, off the main thread: the answer is kept for a second)
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (gen != gLANPGen) return;
                    DMLANowPlayingApply(bid, title, line, playing, art, key, elapsed, age, rate, duration);
                });
            };
            if (!gLAMR.app) { show(nil); return; }
            gLAMR.app(DMLAQueue(), ^(CFStringRef bid) { show(bid ? [(__bridge NSString *)bid copy] : nil); });
        });
    }); });   // (MediaRemote's first ask on our queue too: its connection is made on the calling thread)
}
static void DMLANowPlayingStart(void) {
    if (gLAMR.started) return;
    gLAMR.started = YES;
    const char *path = "/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote";
    void *mr = dlopen(path, RTLD_LAZY);
    gLAMR.info = mr ? (DMLAMRInfoFn)dlsym(mr, "MRMediaRemoteGetNowPlayingInfo") : NULL;
    gLAMR.playing = mr ? (DMLAMRPlayingFn)dlsym(mr, "MRMediaRemoteGetNowPlayingApplicationIsPlaying") : NULL;
    gLAMR.reg = mr ? (DMLAMRRegisterFn)dlsym(mr, "MRMediaRemoteRegisterForNowPlayingNotifications") : NULL;
    gLAMR.send = mr ? (DMLAMRSendFn)dlsym(mr, "MRMediaRemoteSendCommand") : NULL;
    gLAMR.app = mr ? (DMLAMRDisplayIDFn)dlsym(mr, "MRMediaRemoteGetNowPlayingApplicationDisplayID") : NULL;
    gLAMR.seek = mr ? (DMLAMRSeekFn)dlsym(mr, "MRMediaRemoteSetElapsedTime") : NULL;
    NSString *infoNote = DMCCTFrameworkString(path, "kMRMediaRemoteNowPlayingInfoDidChangeNotification");
    NSString *playingNote = DMCCTFrameworkString(path, "kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification");
    NSString *appNote = DMCCTFrameworkString(path, "kMRMediaRemoteNowPlayingApplicationDidChangeNotification");
    gLAMR.ok = gLAMR.info && gLAMR.playing && gLAMR.reg && gLAMR.send && infoNote && playingNote;
    DMLog([NSString stringWithFormat:@"[liveact] Now Playing: MediaRemote %@ (seek %d, app %d)", gLAMR.ok ? @"ready" : @"not all there: off", gLAMR.seek != NULL, gLAMR.app != NULL]);
    if (!gLAMR.ok) return;
    gLAMR.reg(dispatch_get_main_queue());   // (the same queue as our Control Center's tile asks for: CCTiles.h DMCCTObserve)
    // (the player starting or stopping is read at once; its info -- a player that updates it every second -- at most once a second)
    [[NSNotificationCenter defaultCenter] addObserverForName:playingNote object:nil queue:nil usingBlock:^(NSNotification *note) { DMLASrcChanged(kDMLASrcNowPlaying, 0.15, 0.0); }];
    for (NSString *n in @[infoNote, appNote ?: infoNote])
        [[NSNotificationCenter defaultCenter] addObserverForName:n object:nil queue:nil usingBlock:^(NSNotification *note) { DMLASrcChanged(kDMLASrcNowPlaying, 0.15, 1.0); }];
    DMLANowPlayingRead();
}
static void DMLANowPlayingSend(DMLAItem *it, uint32_t cmd) {
    DMLog([NSString stringWithFormat:@"[liveact] Now Playing: command %u", cmd]);
#if DEBUG
    if (it.fake) { if (cmd == kDMLAMRToggle) gLAFakeNP = gLAFakeNP == 1 ? 2 : 1; DMLANowPlayingRead(); return; }
#endif
    if (gLAMR.ok) gLAMR.send(cmd, NULL);
}
static void DMLANowPlayingSeek(DMLAItem *it, double to) {
    if (!DMLASeekAllowed()) return;   // (not seen to work on this iPadOS yet: the scrubber only shows, review 1.8.4 M1)
    DMLog([NSString stringWithFormat:@"[liveact] Now Playing: seek to %.0f s", to]);
    if (it.fake || !gLAMR.seek) return;
    gLAMR.seek(to);
    it.elapsed = to; it.elapsedStamp = CACurrentMediaTime();   // (shown at once; MediaRemote's own answer follows)
}

// ---- timers (MobileTimer) ---------------------------------------------------------------------------------------------------------------------
// The types read in the iOS 17 runtime headers (MTTimerManager, MTTimer, NetAppsUtilities' NAFuture) -- to be confirmed on each iPad by la_probe
// (plans/v184.md): a timer is read only where every required row is there with these types.
static const DMLANeedRow kDMLATimerNeeds[] = {
    { "MTTimerManager", "init", "@16@0:8", NO, NO, YES },   // (its own -init: NSObject's has the same types)
    { "MTTimerManager", "timers", "@16@0:8", NO, YES },          // (all timers: 17+ runs several; else the current one)
    { "MTTimerManager", "currentTimer", "@16@0:8", NO, NO },
    { "MTTimerManager", "pauseCurrentTimer", "@16@0:8", NO, YES },
    { "MTTimerManager", "resumeCurrentTimer", "@16@0:8", NO, YES },
    { "MTTimerManager", "stopCurrentTimer", "@16@0:8", NO, YES },
    { "MTTimer", "isActiveTimer:", "B24@0:8@16", YES, YES },   // (not on 16.7.7: -state read by its name there, DMLATimerActive)
    { "MTTimer", "state", "Q16@0:8", NO, YES },
    { "MTTimer", "remainingTime", "d16@0:8", NO, NO },
    { "MTTimer", "fireDate", "@16@0:8", NO, NO },
    { "MTTimer", "timerID", "@16@0:8", NO, NO },
    { "MTTimer", "isFiring", "B16@0:8", NO, YES },
    { "MTTimer", "isCurrentTimer", "B16@0:8", NO, YES },
    { "MTTimer", "displayTitle", "@16@0:8", NO, YES },
    // (17 and later: a timer acted on by itself -- the Clock's timers are not MobileTimer's "current timer" there, 17.5.1 device pass: its card
    //  had no buttons; the states by their names, +descriptionForState:, read on 17.5.1 as 1 Stopped, 2 Paused, 3 Running)
    { "MTTimer", "timerByUpdatingWithState:", "@24@0:8Q16", NO, YES },
    { "MTTimer", "descriptionForState:", "@24@0:8Q16", YES, YES },
    { "MTTimerManager", "updateTimer:", "@24@0:8@16", NO, YES },
};
static id gLATimerMgr = nil;   // (ours, kept for SpringBoard's life)
// MobileTimer's state numbers by their names (+[MTTimer descriptionForState:]; -1: not found): a timer acted on by itself needs all three.
static long long gLATimerStopped = -1, gLATimerPaused = -1, gLATimerRunning = -1;
static void DMLATimerStatesRead(void) {
    if (!DMLATypes(objc_getClass("MTTimer"), "descriptionForState:", "@24@0:8Q16", YES)) return;
    for (unsigned long long st = 0; st < 8; st++) {
        id d = ((id (*)(id, SEL, unsigned long long))objc_msgSend)((id)objc_getClass("MTTimer"), sel_registerName("descriptionForState:"), st);
        if (![d isKindOfClass:[NSString class]]) continue;
        if ([d isEqualToString:@"Stopped"] && gLATimerStopped < 0) gLATimerStopped = (long long)st;
        else if ([d isEqualToString:@"Paused"] && gLATimerPaused < 0) gLATimerPaused = (long long)st;
        else if ([d isEqualToString:@"Running"] && gLATimerRunning < 0) gLATimerRunning = (long long)st;
    }
}
// A timer of the card acted on by itself (MTTimer -timerByUpdatingWithState:, then MTTimerManager -updateTimer:): 17 and later, every row as read.
static BOOL DMLATimerActsOn(DMLAItem *it) {
    return it.timerObj && gLATimerStopped >= 0 && gLATimerPaused >= 0 && gLATimerRunning >= 0
        && DMLATypes(objc_getClass("MTTimer"), "timerByUpdatingWithState:", "@24@0:8Q16", NO) && DMLATypes(objc_getClass("MTTimerManager"), "updateTimer:", "@24@0:8@16", NO);
}
// The card's buttons: a fake, a timer acted on by itself, else only MobileTimer's current timer.
static BOOL DMLATimerHasButtons(DMLAItem *it) { return it.fake || DMLATimerActsOn(it) || it.current; }
// Whether a timer is running or paused: +isActiveTimer: where MobileTimer has it, else its -state against the states by their names (16.7.7 has no
// +isActiveTimer:). Whether this can be told at all: DMLATimersStart turns the timers off where neither is there.
static BOOL DMLATimerHasActive(void) { return DMLATypes(objc_getClass("MTTimer"), "isActiveTimer:", "B24@0:8@16", YES); }
static BOOL DMLATimerHasState(void) { return gLATimerPaused >= 0 && gLATimerRunning >= 0 && DMLATypes(objc_getClass("MTTimer"), "state", "Q16@0:8", NO); }
static BOOL DMLATimerActive(id t) {
    if (DMLATimerHasActive()) return ((BOOL (*)(id, SEL, id))objc_msgSend)((id)objc_getClass("MTTimer"), sel_registerName("isActiveTimer:"), t);
    return MSBDLATimerActiveByState((long long)((unsigned long long (*)(id, SEL))objc_msgSend)(t, sel_registerName("state")), gLATimerPaused, gLATimerRunning);
}
static BOOL gLATimersStarted = NO, gLATimersOK = NO;
static unsigned gLATimerGen = 0;
static BOOL DMLATimerHas(const char *cls, const char *sel, const char *types, BOOL meta) { return DMLATypes(objc_getClass(cls), sel, types, meta); }
// The soonest running timer's end is looked at once, a second after it is due -- read again, and the clock let go -- also when MobileTimer's
// notification of it does not come (review 1.8.4 L5). A later read schedules it again; an older look that is not the last does nothing.
static unsigned gLATimerEndGen = 0;
static void DMLATimerEndLook(void) {
    double now = CACurrentMediaTime(), soonest = 0;
    for (DMLAItem *it in gLAItems.allValues)
        if (it.kind == kMSBDLATimer && it.endedAt <= 0 && it.timerState == kMSBDLATimerRunning && it.fireAt > now && (!soonest || it.fireAt < soonest)) soonest = it.fireAt;
    unsigned gen = ++gLATimerEndGen;
    if (!soonest) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((soonest - now + 1.0) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (gen != gLATimerEndGen) return;
        DMLASrcChanged(kDMLASrcTimers, 0.0, 0.0);
        DMLAClockApply();
    });
}
static void DMLATimersApply(NSArray *timers) {
    if (!gLAOn || !gLAKindOn[kMSBDLATimer]) return;
    double now = CACurrentMediaTime();
    Class tc = objc_getClass("MTTimer");
    BOOL hasFiring = DMLATimerHas("MTTimer", "isFiring", "B16@0:8", NO), hasCurrent = DMLATimerHas("MTTimer", "isCurrentTimer", "B16@0:8", NO);
    BOOL hasTitle = DMLATimerHas("MTTimer", "displayTitle", "@16@0:8", NO);
    NSMutableSet<NSString *> *seen = [NSMutableSet set];
    BOOL changed = NO;
    for (id t in timers) {
        if (![t isKindOfClass:tc]) continue;
        BOOL active = DMLATimerActive(t);
        BOOL firing = hasFiring && ((BOOL (*)(id, SEL))objc_msgSend)(t, sel_registerName("isFiring"));
        id fire = ((id (*)(id, SEL))objc_msgSend)(t, sel_registerName("fireDate"));
        double fireIn = [fire isKindOfClass:[NSDate class]] ? [(NSDate *)fire timeIntervalSinceNow] : -1.0;
        if ([fire isKindOfClass:[NSDate class]] && fireIn < 0) { firing = active; fireIn = -1.0; }   // (its time has come: it rings)
        double remaining = ((double (*)(id, SEL))objc_msgSend)(t, sel_registerName("remainingTime"));
        double left = 0;
        int state = MSBDLATimerState(active, firing, fireIn, remaining, &left);
        id tid = ((id (*)(id, SEL))objc_msgSend)(t, sel_registerName("timerID"));
        NSString *uid = [@"timer:" stringByAppendingString:[tid isKindOfClass:[NSUUID class]] ? [(NSUUID *)tid UUIDString] : [tid description] ?: @"?"];
        if (state == kMSBDLATimerNone || (state == kMSBDLATimerRinging && !gLAItems[uid])) continue;   // (one first seen ringing gets no pill)
        [seen addObject:uid];
        DMLAItem *it = gLAItems[uid];
        BOOL fresh = !it;
        if (fresh) { it = [DMLAItem new]; it.kind = kMSBDLATimer; it.uid = uid; it.bundleID = @"com.apple.mobiletimer"; }
        int was = it.timerState;
        it.timerState = state;
        it.fireAt = state == kMSBDLATimerRunning ? now + left : 0;
        it.left = state == kMSBDLATimerPaused ? left : 0;
        it.rank = state == kMSBDLATimerRunning ? left : state == kMSBDLATimerPaused ? 1e6 + left : 0;   // (the next to ring first; paused ones after)
        it.current = hasCurrent ? ((BOOL (*)(id, SEL))objc_msgSend)(t, sel_registerName("isCurrentTimer")) : timers.count == 1;
        it.timerObj = t;
        id title = hasTitle ? ((id (*)(id, SEL))objc_msgSend)(t, sel_registerName("displayTitle")) : nil;
        it.title = [title isKindOfClass:[NSString class]] && [title length] ? title : @"Timer";
        if (state == kMSBDLATimerRinging) { if (it.endedAt <= 0) DMLAEnd(it, @"it rang"); }
        else if (it.endedAt > 0) it.endedAt = 0;   // (restarted: live again)
        if (fresh) { DMLAUpsert(it, state == kMSBDLATimerRunning ? @"running" : @"paused"); continue; }
        if (was != state) changed = YES;
    }
    for (DMLAItem *it in [gLAItems.allValues copy]) {   // (a timer no longer running or paused: ended -- stopped, or dismissed after it rang)
        if (it.kind != kMSBDLATimer || it.fake || [seen containsObject:it.uid]) continue;
        if (it.endedAt <= 0) { DMLAEnd(it, @"stopped"); changed = YES; }
        else if ([gLAGoneAtOnce containsObject:it.uid]) { [gLAGoneAtOnce removeObject:it.uid]; [gLAItems removeObjectForKey:it.uid]; changed = YES; }
    }
    if (changed) DMLAChanged(nil);
    else {   // (no timer changed its state: their pills redrawn in place -- review 1.8.4 L9)
        for (DMLAItem *x in gLAItems.allValues) if (x.kind == kMSBDLATimer) DMLARefreshPillsOf(x.uid);
        DMLARebuildOpenCard();
    }
    DMLATimerEndLook();
}
static void DMLATimersRead(void) {
    if (!gLATimersOK || !gLAOn || !gLAKindOn[kMSBDLATimer]) return;
    BOOL all = DMLATimerHas("MTTimerManager", "timers", "@16@0:8", NO);
    id future = ((id (*)(id, SEL))objc_msgSend)(gLATimerMgr, sel_registerName(all ? "timers" : "currentTimer"));
    if (!future || !DMLATypes(object_getClass(future), "addCompletionBlock:", "@24@0:8@?16", NO)) {
        static BOOL told = NO; if (!told) { told = YES; DMLog(@"[liveact] timers: the answer is not a future we know: timers stay off"); }
        return;
    }
    unsigned gen = ++gLATimerGen;
    void (^done)(id, NSError *) = ^(id result, NSError *error) {
        NSArray *list = [result isKindOfClass:[NSArray class]] ? [result copy] : result ? @[result] : @[];
        dispatch_async(dispatch_get_main_queue(), ^{ if (gen == gLATimerGen) DMLATimersApply(list); });
    };
    ((id (*)(id, SEL, id))objc_msgSend)(future, sel_registerName("addCompletionBlock:"), done);
}
static void DMLATimersStart(void) {
    if (gLATimersStarted) return;
    if (!DMLATimersAllowed()) {   // (nothing of MobileTimer is asked, made or loaded where a real timer has not been seen to work: review 1.8.4 M1)
        static BOOL told = NO;
        if (!told) { told = YES; DMLog(@"[liveact] timers: this iPadOS version is not one the device pass has confirmed: timers stay off"); }
        return;
    }
    gLATimersStarted = YES;
    if (!objc_getClass("MTTimerManager")) dlopen("/System/Library/PrivateFrameworks/MobileTimer.framework/MobileTimer", RTLD_LAZY);
    NSMutableArray<NSString *> *missing = [NSMutableArray array];
    gLATimersOK = DMLATypesOK(kDMLATimerNeeds, sizeof kDMLATimerNeeds / sizeof kDMLATimerNeeds[0], missing);
    DMLog([NSString stringWithFormat:@"[liveact] timers: MobileTimer %@%@", gLATimersOK ? @"ready" : @"not all there: off",
        missing.count ? [@"; missing: " stringByAppendingString:[missing componentsJoinedByString:@", "]] : @""]);
    if (!gLATimersOK) return;
    DMLATimerStatesRead();
    if (!DMLATimerHasActive() && !DMLATimerHasState()) { gLATimersOK = NO; DMLog(@"[liveact] timers: can't tell a running timer here (no +isActiveTimer:, no -state by name): off"); return; }
    Class mc = objc_getClass("MTTimerManager");
    gLATimerMgr = [[mc alloc] init];   // (-init with the types above: its connection to the timer server, as every client of MobileTimer makes it)
    if (!gLATimerMgr) { gLATimersOK = NO; DMLog(@"[liveact] timers: no timer manager made: off"); return; }
    DMLog([NSString stringWithFormat:@"[liveact] timers: states by name: stopped %lld, paused %lld, running %lld (a card's timer acted on by itself: %@)", gLATimerStopped, gLATimerPaused, gLATimerRunning,
        gLATimerStopped >= 0 && gLATimerPaused >= 0 && gLATimerRunning >= 0 && DMLATypes(objc_getClass("MTTimer"), "timerByUpdatingWithState:", "@24@0:8Q16", NO) && DMLATypes(objc_getClass("MTTimerManager"), "updateTimer:", "@24@0:8@16", NO) ? @"yes" : @"no, the current timer only"]);
    const char *path = "/System/Library/PrivateFrameworks/MobileTimer.framework/MobileTimer";
    for (NSString *sym in @[@"MTTimerManagerTimersChanged", @"MTTimerManagerNextTimerChanged", @"MTTimerManagerStateReset", @"MTTimerManagerTimerFired",
                            @"MTTimerManagerFiringTimerChanged", @"MTTimerManagerFiringTimerDismissed"]) {
        NSString *name = DMCCTFrameworkString(path, sym.UTF8String);
        if (!name) continue;
        [[NSNotificationCenter defaultCenter] addObserverForName:name object:nil queue:nil usingBlock:^(NSNotification *n) { DMLASrcChanged(kDMLASrcTimers, 0.2, 0.0); }];
    }
    DMLATimersRead();
}
// The card's buttons: on that very timer where it can be acted on by itself (17 and later), else on the current timer (MobileTimer's own calls;
// the answer is a future we do not wait for -- the change notification comes).
static void DMLATimerAct(DMLAItem *it, NSString *what) {
    DMLog([NSString stringWithFormat:@"[liveact] timer %@: %@", DMLAShort(it.uid), what]);
    if (it.fake) {
        if ([what isEqualToString:@"stopCurrentTimer"]) { [gLAItems removeObjectForKey:it.uid]; DMLAChanged(@"fake timer cancelled"); return; }
        BOOL pause = [what isEqualToString:@"pauseCurrentTimer"];
        double left = pause ? MAX(0, it.fireAt - CACurrentMediaTime()) : it.left;
        it.timerState = pause ? kMSBDLATimerPaused : kMSBDLATimerRunning; it.left = pause ? left : 0; it.fireAt = pause ? 0 : CACurrentMediaTime() + left;
        DMLAChanged(nil);
        return;
    }
    if (!gLATimersOK) return;
    if (DMLATimerActsOn(it)) {
        long long st = [what isEqualToString:@"pauseCurrentTimer"] ? gLATimerPaused : [what isEqualToString:@"resumeCurrentTimer"] ? gLATimerRunning : gLATimerStopped;
        id next = ((id (*)(id, SEL, unsigned long long))objc_msgSend)(it.timerObj, sel_registerName("timerByUpdatingWithState:"), (unsigned long long)st);
        if (![next isKindOfClass:objc_getClass("MTTimer")]) { DMLog(@"[liveact] timer: MobileTimer gave no timer for the new state: nothing done"); return; }
        if (st == gLATimerStopped) { if (!gLAGoneAtOnce) gLAGoneAtOnce = [NSMutableSet set]; [gLAGoneAtOnce addObject:it.uid]; }
        ((id (*)(id, SEL, id))objc_msgSend)(gLATimerMgr, sel_registerName("updateTimer:"), next);
        return;
    }
    if (!it.current || !DMLATimerHas("MTTimerManager", what.UTF8String, "@16@0:8", NO)) return;
    if ([what isEqualToString:@"stopCurrentTimer"]) { if (!gLAGoneAtOnce) gLAGoneAtOnce = [NSMutableSet set]; [gLAGoneAtOnce addObject:it.uid]; }
    ((id (*)(id, SEL))objc_msgSend)(gLATimerMgr, sel_registerName(what.UTF8String));
}

// ---- calls (TelephonyUtilities) ---------------------------------------------------------------------------------------------------------------
static const DMLANeedRow kDMLACallNeeds[] = {
    { "TUCallCenter", "sharedInstance", "@16@0:8", YES, NO },
    { "TUCallCenter", "currentCalls", "@16@0:8", NO, NO },
    { "TUCallCenter", "disconnectCall:", "v24@0:8@16", NO, NO },
    { "TUCall", "uniqueProxyIdentifier", "@16@0:8", NO, NO },
    { "TUCall", "isConnected", "B16@0:8", NO, NO },
    { "TUCall", "isOnHold", "B16@0:8", NO, NO },
    { "TUCall", "isIncoming", "B16@0:8", NO, NO },
    { "TUCall", "callDuration", "d16@0:8", NO, NO },
    { "TUCall", "displayName", "@16@0:8", NO, NO },
    { "TUCall", "isUplinkMuted", "B16@0:8", NO, NO },
    { "TUCall", "setUplinkMuted:", "v20@0:8B16", NO, NO },
    { "TUCall", "isVideo", "B16@0:8", NO, YES },
    { "TUCall", "provider", "@16@0:8", NO, YES },
    { "TUCall", "isEndpointOnCurrentDevice", "B16@0:8", NO, YES },   // (a call on the iPhone this iPad only shows: not ours)
};
static BOOL gLACallsStarted = NO, gLACallsOK = NO;
static BOOL gLACallsHeard = NO;   // (TelephonyUtilities has posted a call notification: its call center is there -- never made by us, review 1.8.4 M1)
static BOOL DMLACallBool(id call, const char *sel) { return ((BOOL (*)(id, SEL))objc_msgSend)(call, sel_registerName(sel)); }
static void DMLACallsRead(void) {
    if (!gLACallsOK || !gLAOn || !gLAKindOn[kMSBDLACall]) return;
    if (!gLACallsHeard) return;   // (until TelephonyUtilities posts, there is no call to show, and +sharedInstance could make its call center)
    Class cc = objc_getClass("TUCallCenter"), callClass = objc_getClass("TUCall");
    id center = ((id (*)(id, SEL))objc_msgSend)((id)cc, sel_registerName("sharedInstance"));
    id calls = center ? ((id (*)(id, SEL))objc_msgSend)(center, sel_registerName("currentCalls")) : nil;
    BOOL hasEnd = DMLATypes(callClass, "isEndpointOnCurrentDevice", "B16@0:8", NO), hasVideo = DMLATypes(callClass, "isVideo", "B16@0:8", NO);
    BOOL hasProvider = DMLATypes(callClass, "provider", "@16@0:8", NO);
    double now = CACurrentMediaTime();
    NSMutableSet<NSString *> *seen = [NSMutableSet set];
    BOOL changed = NO;
    if ([calls isKindOfClass:[NSArray class]]) for (id call in (NSArray *)calls) {
        if (![call isKindOfClass:callClass] || (hasEnd && !DMLACallBool(call, "isEndpointOnCurrentDevice"))) continue;
        id ident = ((id (*)(id, SEL))objc_msgSend)(call, sel_registerName("uniqueProxyIdentifier"));
        if (![ident isKindOfClass:[NSString class]] || ![ident length]) continue;
        NSString *uid = [@"call:" stringByAppendingString:ident];
        [seen addObject:uid];
        DMLAItem *it = gLAItems[uid];
        BOOL fresh = !it;
        if (fresh) { it = [DMLAItem new]; it.kind = kMSBDLACall; it.uid = uid; }
        BOOL wasConnected = it.connected, wasHeld = it.held, wasMuted = it.muted;
        it.call = call;
        it.connected = DMLACallBool(call, "isConnected"); it.held = DMLACallBool(call, "isOnHold"); it.incoming = DMLACallBool(call, "isIncoming");
        it.muted = DMLACallBool(call, "isUplinkMuted"); it.video = hasVideo && DMLACallBool(call, "isVideo");
        it.onThisDevice = hasEnd;   // (the calls not on this iPad were left out above; without that question none is known to be ours)
        double dur = ((double (*)(id, SEL))objc_msgSend)(call, sel_registerName("callDuration"));
        it.callStart = now - (isfinite(dur) && dur > 0 ? dur : 0);
        if (fresh) it.rank = now;   // (the older call first)
        id name = ((id (*)(id, SEL))objc_msgSend)(call, sel_registerName("displayName"));
        it.title = [name isKindOfClass:[NSString class]] && [name length] ? name : @"Call";
        id provider = hasProvider ? ((id (*)(id, SEL))objc_msgSend)(call, sel_registerName("provider")) : nil;
        id pb = DMCall(provider, @"bundleIdentifier");
        it.bundleID = [pb isKindOfClass:[NSString class]] && [pb length] && DMLAAppName(pb) ? pb : @"com.apple.facetime";
        it.subtitle = DMLAAppName(it.bundleID) ?: (it.video ? @"FaceTime" : @"Phone");
        if (it.endedAt > 0) { it.endedAt = 0; changed = YES; }
        if (fresh) { DMLAUpsert(it, it.connected ? @"connected" : it.incoming ? @"incoming" : @"calling"); continue; }
        if (wasConnected != it.connected || wasHeld != it.held || wasMuted != it.muted) changed = YES;
    }
    for (DMLAItem *it in [gLAItems.allValues copy]) {   // (a call no longer current: ended)
        if (it.kind != kMSBDLACall || it.fake || [seen containsObject:it.uid]) continue;
        if (it.endedAt <= 0) { it.call = nil; DMLAEnd(it, @"hung up"); changed = YES; }
    }
    if (changed) DMLAChanged(nil);
}
static void DMLACallsStart(void) {
    if (gLACallsStarted) return;
    gLACallsStarted = YES;
    NSMutableArray<NSString *> *missing = [NSMutableArray array];
    gLACallsOK = DMLATypesOK(kDMLACallNeeds, sizeof kDMLACallNeeds / sizeof kDMLACallNeeds[0], missing);
    DMLog([NSString stringWithFormat:@"[liveact] calls: TelephonyUtilities %@%@", gLACallsOK ? @"ready" : @"not all there: off",
        missing.count ? [@"; missing: " stringByAppendingString:[missing componentsJoinedByString:@", "]] : @""]);
    if (!gLACallsOK) return;
    const char *path = "/System/Library/PrivateFrameworks/TelephonyUtilities.framework/TelephonyUtilities";
    for (NSString *sym in @[@"TUCallCenterCallStatusChangedNotification", @"TUCallCenterCallConnectedNotification", @"TUCallIsOnHoldChangedNotification",
                            @"TUCallIsUplinkMutedChangedNotification"]) {
        NSString *name = DMCCTFrameworkString(path, sym.UTF8String);
        if (!name) continue;
        [[NSNotificationCenter defaultCenter] addObserverForName:name object:nil queue:nil usingBlock:^(NSNotification *n) { gLACallsHeard = YES; DMLASrcChanged(kDMLASrcCalls, 0.25, 0.0); }];
    }
    // (no read now: a call shows from its first notification on; one already going on at SpringBoard's start shows at its next change)
}
static void DMLACallAct(DMLAItem *it, NSString *what) {
    DMLog([NSString stringWithFormat:@"[liveact] call %@: %@", DMLAShort(it.uid), what]);
    if (it.fake) {
        if ([what isEqualToString:@"end"]) { [gLAItems removeObjectForKey:it.uid]; DMLAChanged(@"fake call ended"); }
        else { it.muted = !it.muted; DMLAChanged(nil); }
        return;
    }
    id call = it.call;
    if (!gLACallsOK || !call || it.endedAt > 0) return;
    // (only a call whose end is this iPad, asked again now: never one going on on the iPhone this iPad only shows -- review 1.8.4 L7)
    if (!DMLATypes(object_getClass(call), "isEndpointOnCurrentDevice", "B16@0:8", NO) || !DMLACallBool(call, "isEndpointOnCurrentDevice")) return;
    if ([what isEqualToString:@"end"]) {
        id center = ((id (*)(id, SEL))objc_msgSend)((id)objc_getClass("TUCallCenter"), sel_registerName("sharedInstance"));
        if (!center) return;
        if (!gLAGoneAtOnce) gLAGoneAtOnce = [NSMutableSet set];
        [gLAGoneAtOnce addObject:it.uid];
        ((void (*)(id, SEL, id))objc_msgSend)(center, sel_registerName("disconnectCall:"), call);
        return;
    }
    BOOL mute = !it.muted;
    ((void (*)(id, SEL, BOOL))objc_msgSend)(call, sel_registerName("setUplinkMuted:"), mute);
    it.muted = mute;   // (shown at once; the call's notification follows)
    DMLAChanged(nil);
}

// ---- the sources' notifications -------------------------------------------------------------------------------------------------------------------
// A source's change notification: a burst of them is read once, `delay` after the first, and never sooner than `minGap` after the last read; with the
// screen off nothing is read -- the source is marked and read when the screen comes on (DMLAScreenOn, StatusBar.x DMScreenPowerResume), so a
// player that updates its info every second costs nothing while the iPad sleeps.
static BOOL gLASrcPending[kDMLASrcs], gLASrcDirty[kDMLASrcs];
static CFTimeInterval gLASrcLast[kDMLASrcs];
static void DMLASrcRead(int src) {
    if (!gLAOn) return;
    if (src == kDMLASrcNowPlaying) { if (gLAKindOn[kMSBDLANowPlaying]) DMLANowPlayingRead(); }
    else if (src == kDMLASrcTimers) DMLATimersRead();
    else DMLACallsRead();
}
static void DMLASrcChanged(int src, double delay, double minGap) {
    if (![NSThread isMainThread]) { dispatch_async(dispatch_get_main_queue(), ^{ DMLASrcChanged(src, delay, minGap); }); return; }
    if (src < 0 || src >= kDMLASrcs || !gLAOn) return;
    if (gDMScreenOff) { gLASrcDirty[src] = YES; return; }
    if (gLASrcPending[src]) return;
    gLASrcPending[src] = YES;
    double wait = MAX(delay, gLASrcLast[src] + minGap - CACurrentMediaTime());
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(wait * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        gLASrcPending[src] = NO; gLASrcLast[src] = CACurrentMediaTime();
        DMLASrcRead(src);
    });
}
static void DMLAScreenOn(void) {
    // (a running timer and a call are asked again: the clock they are counted by stands still while the iPad sleeps, and neither says anything meanwhile --
    //  the pill had the time left of before the sleep, and a call lasted too short, 699)
    for (DMLAItem *it in gLAItems.allValues) {
        if (it.endedAt > 0) continue;
        if (it.kind == kMSBDLATimer && it.fireAt > 0) gLASrcDirty[kDMLASrcTimers] = YES;
        else if (it.kind == kMSBDLACall && it.callStart != 0) gLASrcDirty[kDMLASrcCalls] = YES;
    }
    for (int src = 0; src < kDMLASrcs; src++) if (gLASrcDirty[src]) { gLASrcDirty[src] = NO; DMLASrcChanged(src, 0.3, 0.0); }
}

// ---- the switches (StatusBar.x DMLoadPrefs) -----------------------------------------------------------------------------------------------------
// Applied once SpringBoard has been up 8 s (the sources are asked only then); later changes at once. A kind switched off loses its pills at once.
static void DMLAApplyPrefs(BOOL on, BOOL np, BOOL timers, BOOL calls, BOOL apps) {
    if (![NSThread isMainThread]) { dispatch_async(dispatch_get_main_queue(), ^{ DMLAApplyPrefs(on, np, timers, calls, apps); }); return; }
    double age = DMProcessAge();
    if (age < 8.0) {
        static BOOL queued = NO;
        static BOOL want[5];
        want[0] = on; want[1] = np; want[2] = timers; want[3] = calls; want[4] = apps;
        if (!queued) {
            queued = YES;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((8.2 - age) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMLAApplyPrefs(want[0], want[1], want[2], want[3], want[4]); });
        }
        return;
    }
    BOOL kinds[kMSBDLAKinds] = { calls, timers, np, apps };
    BOOL changed = !gLAApplied || on != gLAOn;
    for (int k = 0; k < kMSBDLAKinds; k++) if (kinds[k] != gLAKindOn[k]) changed = YES;
    if (!changed) return;
    gLAApplied = YES;
    gLAOn = on;
    for (int k = 0; k < kMSBDLAKinds; k++) { gLAKindOn[k] = kinds[k]; if (!on || !kinds[k]) DMLADropKind(k); }
    DMLog([NSString stringWithFormat:@"[liveact] Live Activities in Menu Bar %@ (Now Playing %d, Timers %d, Calls %d, Apps %d)", on ? @"on" : @"off", np, timers, calls, apps]);
    if (on) DMLAStartSources();
    DMLAAppsApply(on && apps);
    if (!on && gLACard) DMCloseOverlay();
    DMLAChanged(nil);
}
static void DMLAStartSources(void) {
    if (!gLAOn) return;
    DM_FEATURE_MARK("live-activities");
    // (debug builds: /tmp/msb-ctorskip words la-nowplaying, la-timers, la-calls leave a source out, for a device run that bisects)
    if (gLAKindOn[kMSBDLANowPlaying] && !DMCtorSkip("la-nowplaying")) { if (!gLAMR.started) DMLANowPlayingStart(); else DMLANowPlayingRead(); }
    if (gLAKindOn[kMSBDLATimer] && !DMCtorSkip("la-timers")) { if (!gLATimersStarted) DMLATimersStart(); else DMLATimersRead(); }
    if (gLAKindOn[kMSBDLACall] && !DMCtorSkip("la-calls")) { if (!gLACallsStarted) DMLACallsStart(); else DMLACallsRead(); }
}

// ---- the pills ----------------------------------------------------------------------------------------------------------------------------------
// Now Playing's moving bars: four thin bars, each going up and down at its own pace while it plays (Core Animation, at most 20 frames a second;
// still with Reduce Motion, and while paused).
@interface DMLABars : UIView
@property (nonatomic) BOOL moving;
- (void)dm_layoutWithScale:(CGFloat)k;
@end
@implementation DMLABars
- (instancetype)init {
    if (!(self = [super initWithFrame:CGRectZero])) return nil;
    self.userInteractionEnabled = NO;
    for (int i = 0; i < 4; i++) { CALayer *b = [CALayer layer]; b.backgroundColor = [UIColor whiteColor].CGColor; [self.layer addSublayer:b]; }
    return self;
}
- (void)dm_layoutWithScale:(CGFloat)k {
    CGFloat w = MAX(1.5, round(2.0 * k * 2.0) / 2.0), gap = MAX(1.0, round(1.5 * k * 2.0) / 2.0), H = self.bounds.size.height;
    static const CGFloat rest[4] = { 0.35, 0.6, 0.45, 0.3 };
    NSArray<CALayer *> *bars = self.layer.sublayers;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];   // (the bars' own layers: placed, never animated into place)
    for (NSUInteger i = 0; i < bars.count && i < 4; i++) {
        CALayer *b = bars[i];
        b.anchorPoint = CGPointMake(0.5, 1.0);   // (grows from the bottom)
        b.bounds = CGRectMake(0, 0, w, H);
        b.position = CGPointMake(i * (w + gap) + w / 2.0, H);
        b.cornerRadius = w / 2.0;
        BOOL anim = self.moving && !MSBReduceMotion();
        if (!anim) { [b removeAnimationForKey:@"dm"]; b.transform = CATransform3DMakeScale(1, rest[i], 1); continue; }
        if ([b animationForKey:@"dm"]) continue;
        b.transform = CATransform3DMakeScale(1, rest[i], 1);
        CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"transform.scale.y"];
        a.fromValue = @(0.25 + 0.1 * (i % 2)); a.toValue = @(1.0 - 0.12 * (i % 3));
        a.duration = 0.32 + 0.09 * i; a.autoreverses = YES; a.repeatCount = HUGE_VALF;
        a.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
        a.timeOffset = 0.13 * i;
        if (@available(iOS 15.0, *)) a.preferredFrameRateRange = CAFrameRateRangeMake(10, 20, 20);
        [b addAnimation:a forKey:@"dm"];
    }
    [CATransaction commit];
}
+ (CGFloat)widthForScale:(CGFloat)k { CGFloat w = MAX(1.5, round(2.0 * k * 2.0) / 2.0), gap = MAX(1.0, round(1.5 * k * 2.0) / 2.0); return 4 * w + 3 * gap; }
@end

@implementation DMLAPill
- (void)setLit:(BOOL)lit { _lit = lit; self.capsule.backgroundColor = lit ? [UIColor colorWithWhite:0.26 alpha:1.0] : [UIColor blackColor]; }
@end
static UIColor *DMLAKindColor(int kind) {
    return kind == kMSBDLACall ? [UIColor systemGreenColor] : kind == kMSBDLATimer ? [UIColor systemOrangeColor] : [UIColor whiteColor];
}
static UIFont *DMLAPillFont(CGFloat k) { return [UIFont monospacedDigitSystemFontOfSize:round(11.5 * k * 2.0) / 2.0 weight:UIFontWeightSemibold]; }
static CGFloat DMLATextWidth(NSString *s, UIFont *f) {
    static NSMutableDictionary<NSString *, NSNumber *> *cache;
    if (!cache) cache = [NSMutableDictionary dictionary];
    NSString *key = [NSString stringWithFormat:@"%@|%.1f", s ?: @"", f.pointSize];
    NSNumber *n = cache[key];
    if (n) return n.doubleValue;
    CGFloat w = ceil([s ?: @"" sizeWithAttributes:@{NSFontAttributeName: f}].width);
    if (cache.count > 200) [cache removeAllObjects];
    cache[key] = @(w);
    return w;
}
// The pill's words now (a clock, or a word); shape: what its width is made for.
static NSString *DMLAPillText(DMLAItem *it) {
    char buf[32];
    double now = CACurrentMediaTime();
    if (it.kind == kMSBDLATimer) {
        double left = it.endedAt > 0 ? 0 : it.timerState == kMSBDLATimerRunning ? it.fireAt - now : it.left;
        MSBDLAClockText(left, 1, buf, sizeof buf);
        return @(buf);
    }
    if (it.kind == kMSBDLACall) {
        if (it.endedAt > 0) return @"Ended";
        const char *word = "";
        if (MSBDLACallText(it.connected, it.held, it.incoming, &word)) { MSBDLAClockText(now - it.callStart, 0, buf, sizeof buf); return @(buf); }
        return @(word);
    }
    if (it.kind == kMSBDLAApp) return it.title ?: @"";
    return @"";
}
static NSString *DMLAShapeOf(NSString *text) { char buf[64]; MSBDLATextShape(text.UTF8String, buf, sizeof buf); return @(buf); }
static UIImage *DMLAGlyph(NSString *name, CGFloat pt) {
    return [DMCCTSymbol(name, pt, UIImageSymbolWeightSemibold) imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
}
static void DMLAThemeRefreshLive(void);
static UIImage *DMLAAppIconSmall(NSString *bid, CGFloat shown) {   // (shown: its side in points -- the pill's from the small size, E33)
    static NSMutableDictionary<NSString *, UIImage *> *cache;
    static int token = NOTIFY_TOKEN_INVALID;
    static BOOL watching = NO;
    if (!cache) cache = [NSMutableDictionary dictionary];
    if (!watching) {
        watching = YES;
        notify_register_dispatch(kMSBDIconThemeSnowBoardRefreshed, &token, dispatch_get_main_queue(), ^(int t) {
            [cache removeAllObjects];   // (a theme engine refreshed its pictures: the small app icons asked again)
            DMLAThemeRefreshLive();
        });
    }
    if (!bid.length) return nil;
    NSString *key = [NSString stringWithFormat:@"%@|%d", bid, MSBDAppIconFormatFor(shown)];
    UIImage *img = cache[key];
    if (!img) { img = MSBDAppIconImage(bid, shown, [UIScreen mainScreen].scale); if (img) { if (cache.count > 32) [cache removeAllObjects]; cache[key] = img; } }
    return img;
}
// One pill's look and width for its item (or the "+N" pill for `plus` > 0), at height H and the bar's scale k.
static CGFloat DMLAConfigurePill(DMLAPill *p, DMLAItem *it, int plus, CGFloat H, CGFloat k) {
    CGFloat pad = round(7.0 * k), gap = round(4.0 * k);
    UIFont *font = DMLAPillFont(k);
    p.label.font = font;
    BOOL ended = it && it.endedAt > 0;
    CGFloat contentAlpha = ended ? 0.42 : 1.0;
    p.glyph.alpha = p.label.alpha = p.bars.alpha = contentAlpha;
    p.glyph.layer.cornerRadius = 0; p.glyph.clipsToBounds = NO;
    if (plus > 0) {
        char buf[16]; MSBDLAPlusText(plus, buf, sizeof buf);
        p.label.text = @(buf); p.label.textColor = [UIColor whiteColor];
        p.glyph.hidden = YES; p.bars.hidden = YES; p.label.hidden = NO;
        p.shape = DMLAShapeOf(p.label.text);
        CGFloat tw = DMLATextWidth(p.shape, font);
        p.label.frame = CGRectMake(pad, 0, tw, H);
        return pad * 2 + tw;
    }
    UIColor *color = DMLAKindColor(it.kind);
    p.glyph.tintColor = color; p.label.textColor = it.kind == kMSBDLAApp ? [UIColor whiteColor] : color;
    if (it.kind == kMSBDLANowPlaying) {
        CGFloat art = H - round(6.0 * k), bw = [DMLABars widthForScale:k], bh = round(9.0 * k);
        p.glyph.hidden = NO; p.label.hidden = YES; p.bars.hidden = NO;
        p.glyph.image = it.art ?: DMLAGlyph(@"music.note", round(9.0 * k));
        p.glyph.contentMode = it.art ? UIViewContentModeScaleAspectFill : UIViewContentModeCenter;
        p.glyph.clipsToBounds = YES; p.glyph.layer.cornerRadius = round(3.0 * k);
        p.glyph.backgroundColor = it.art ? nil : [UIColor colorWithWhite:0.25 alpha:1.0];
        p.glyph.frame = CGRectMake(pad - round(3.0 * k), (H - art) / 2.0, art, art);
        p.bars.frame = CGRectMake(CGRectGetMaxX(p.glyph.frame) + round(6.0 * k), (H - bh) / 2.0, bw, bh);
        p.bars.moving = it.playing && !ended;
        [p.bars dm_layoutWithScale:k];
        p.shape = @"np";
        return CGRectGetMaxX(p.bars.frame) + pad;
    }
    p.bars.hidden = YES; p.bars.moving = NO; [p.bars dm_layoutWithScale:k];
    p.glyph.backgroundColor = nil;
    NSString *text = DMLAPillText(it);
    p.label.text = text; p.label.hidden = NO;
    CGFloat iconW;
    if (it.kind == kMSBDLAApp) {
        iconW = H - round(5.0 * k);
        p.glyph.image = DMLAAppIconSmall(it.bundleID, iconW); p.glyph.contentMode = UIViewContentModeScaleAspectFit;
        p.glyph.clipsToBounds = YES; p.glyph.layer.cornerRadius = round(iconW * 0.225);
    } else {
        p.glyph.image = DMLAGlyph(it.kind == kMSBDLACall ? (it.video ? @"video.fill" : @"phone.fill") : @"timer", round(10.0 * k));
        p.glyph.contentMode = UIViewContentModeCenter;
        iconW = round(12.0 * k);
    }
    p.glyph.hidden = p.glyph.image == nil;
    CGFloat x = pad;
    if (!p.glyph.hidden) { p.glyph.frame = CGRectMake(x, (H - iconW) / 2.0, iconW, iconW); x += iconW + gap; }
    p.shape = it.kind == kMSBDLAApp ? text : DMLAShapeOf(text);
    CGFloat tw = MIN(DMLATextWidth(p.shape, font), it.kind == kMSBDLAApp ? round(68.0 * k) : CGFLOAT_MAX);
    p.label.frame = CGRectMake(x, 0, tw, H);
    p.label.lineBreakMode = NSLineBreakByTruncatingTail;
    return x + tw + pad;
}
static NSString *DMLAAXLabel(DMLAItem *it) {
    switch (it.kind) {
        case kMSBDLACall: return @"Call";
        case kMSBDLATimer: return @"Timer";
        case kMSBDLANowPlaying: return @"Now Playing";
        default: return it.title.length ? it.title : @"Live Activity";
    }
}
static DMLAPill *DMLAMakePill(UIView *fg) {
    DMLAPill *p = [DMLAPill buttonWithType:UIButtonTypeCustom];
    p.pointerInteractionEnabled = DMButtonPointerEffects();   // (iPadOS's highlight and pull only with its own pointer)
    p.capsule = [UIView new]; p.capsule.userInteractionEnabled = NO; p.capsule.backgroundColor = [UIColor blackColor];
    p.capsule.layer.cornerCurve = kCACornerCurveContinuous;
    p.glyph = [UIImageView new]; p.glyph.userInteractionEnabled = NO;
    p.label = [UILabel new]; p.label.userInteractionEnabled = NO; p.label.isAccessibilityElement = NO;
    p.bars = [DMLABars new];
    for (UIView *v in @[p.capsule, p.glyph, p.label, p.bars]) [p addSubview:v];
    p.accessibilityHint = @"Shows its Live Activity.";
    __weak DMLAPill *weakP = p;
    [p addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMLAPill *q = weakP; if (q) DMLAOpenCard(q); }] forControlEvents:UIControlEventTouchUpInside];
    [fg addSubview:p];
    return p;
}
static void DMLAMirrorPill(DMLAPill *p, CGFloat w) {   // (a right-to-left bar: the pill's parts mirrored inside it)
    for (UIView *v in @[p.glyph, p.label, p.bars]) v.frame = CGRectMake(w - CGRectGetMaxX(v.frame), v.frame.origin.y, v.frame.size.width, v.frame.size.height);
}
// The pills of a bar copy, laid out in the bar's right end just before `left` (the leftmost of the status icons and our icons, leading
// coordinates); returns where they start (the new left: the keyboard pill and Control Center's pull region go by it). midY: the clock's middle.
static CGFloat DMLALayoutPills(UIView *fg, CGFloat left, CGFloat midY, CGFloat k) {
    NSMutableArray<DMLAPill *> *pills = objc_getAssociatedObject(fg, kLAPillsKey);
    NSArray<DMLAItem *> *items = (gLAOn && left < CGFLOAT_MAX) ? DMLAShownItems() : @[];
    if (!items.count) { for (DMLAPill *p in pills) p.hidden = YES; return left; }
    if (!pills) { pills = [NSMutableArray array]; objc_setAssociatedObject(fg, kLAPillsKey, pills, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    BOOL rtl = DMBarRTL(fg);
    CGFloat H = MIN(round(18.0 * k), DMBarCopyHeight(fg) - 4.0);
    if (H < 10.0) { for (DMLAPill *p in pills) p.hidden = YES; return left; }
    // (each item's pill, made or reused by its uid; their widths)
    NSMutableDictionary<NSString *, DMLAPill *> *byUid = [NSMutableDictionary dictionary];
    for (DMLAPill *p in pills) if (p.uid) byUid[p.uid] = p;
    NSMutableArray<DMLAPill *> *use = [NSMutableArray array];
    double widths[64]; int n = (int)MIN(items.count, (NSUInteger)64);
    for (int i = 0; i < n; i++) {
        DMLAItem *it = items[i];
        DMLAPill *p = byUid[it.uid];
        if (!p) { p = DMLAMakePill(fg); p.uid = it.uid; [pills addObject:p]; p.hidden = YES; }
        widths[i] = DMLAConfigurePill(p, it, 0, H, k);
        p.layoutH = H; p.layoutK = k;
        p.accessibilityLabel = DMLAAXLabel(it);
        __weak DMLAItem *weakIt = it;
        p.axValue = ^NSString *{ DMLAItem *x = weakIt; if (!x) return @""; NSString *t = DMLAPillText(x); return x.endedAt > 0 ? [@"Ended " stringByAppendingString:t] : t; };
        [use addObject:p];
    }
    DMLAPill *plusPill = byUid[@"+"];
    if (!plusPill) { plusPill = DMLAMakePill(fg); plusPill.uid = @"+"; plusPill.accessibilityLabel = @"More Live Activities"; [pills addObject:plusPill]; plusPill.hidden = YES; }
    double plusW = DMLAConfigurePill(plusPill, nil, n > 9 ? 99 : 9, H, k);   // (its width for the count's digits)
    CGFloat gap = round(6.0 * k), end = left - round(10.0 * k);
    int plus = 0, shown = MSBDLAFit(widths, n, MSBDLARoom(end, fg.bounds.size.width, round(12.0 * k)), gap, plusW, &plus);
    double total = 0;
    for (int i = 0; i < shown; i++) total += widths[i] + (i ? gap : 0);
    if (plus) { plusW = DMLAConfigurePill(plusPill, nil, plus, H, k); total += plusW + (shown ? gap : 0); }
    __block CGFloat x = end - total;   // (the next pill's start: the block below reads it as it moves)
    BOOL onScreen = fg.window && !fg.window.hidden && fg.bounds.size.width > 300.0;
    void (^place)(DMLAPill *, CGFloat) = ^(DMLAPill *p, CGFloat w) {
        BOOL appear = p.hidden;
        p.frame = DMBarRect(fg, rtl, CGRectMake(x, MSBD_BAR_TOP(fg, midY - H / 2.0), w, H));
        p.capsule.frame = p.bounds; p.capsule.layer.cornerRadius = H / 2.0;
        if (rtl) DMLAMirrorPill(p, w);
        p.hidden = NO;
        [fg bringSubviewToFront:p];
        if (appear && onScreen) { p.alpha = 0.0; [UIView animateWithDuration:0.2 delay:0 options:UIViewAnimationOptionAllowUserInteraction animations:^{ p.alpha = 1.0; } completion:nil]; }
        else if (!appear && p.alpha < 1.0 && ![p.layer animationForKey:@"opacity"]) p.alpha = 1.0;
    };
    for (int i = 0; i < shown; i++) { place(use[i], widths[i]); x += widths[i] + gap; }
    NSMutableArray<NSString *> *rest = [NSMutableArray array];
    for (int i = shown; i < n; i++) [rest addObject:items[i].uid];
    BOOL restChanged = ![plusPill.uids ?: @[] isEqualToArray:rest];
    plusPill.uids = rest;
    if (plus) place(plusPill, plusW); else plusPill.hidden = YES;
    if (restChanged && gLACardPill == plusPill) dispatch_async(dispatch_get_main_queue(), ^{ DMLARebuildOpenCard(); });   // (its open card follows what it holds)
    NSMutableSet<DMLAPill *> *kept = [NSMutableSet setWithArray:[use subarrayWithRange:NSMakeRange(0, shown)]];
    if (plus) [kept addObject:plusPill];
    for (DMLAPill *p in [pills copy]) {   // (every other pill hidden; one whose item went is removed)
        if ([kept containsObject:p]) continue;
        p.hidden = YES;
        if (p == plusPill || (p.uid && gLAItems[p.uid])) continue;
        [p removeFromSuperview]; [pills removeObject:p];
    }
    return (shown || plus) ? end - total : left;
}
// An item's pills drawn again in place, its state the same (Now Playing's art or words, a timer read again): each shown one at the size it was laid
// out at; a copy lays out again only when one of its pills now needs another width (review 1.8.4 L9).
static void DMLARefreshPillsOf(NSString *uid) {
    DMLAItem *it = uid ? gLAItems[uid] : nil;
    if (!it || !gLAOn) return;
    for (UIView *fg in gCopies.allObjects) {
        BOOL relayout = NO;
        for (DMLAPill *p in (NSArray *)objc_getAssociatedObject(fg, kLAPillsKey)) {
            if (p.hidden || ![p.uid isEqualToString:uid] || p.layoutH < 1.0) continue;
            CGFloat w = DMLAConfigurePill(p, it, 0, p.layoutH, p.layoutK);
            if (fabs(w - p.bounds.size.width) > 0.5) relayout = YES;
            else if (DMBarRTL(fg)) DMLAMirrorPill(p, p.bounds.size.width);
        }
        if (relayout) [fg setNeedsLayout];
    }
}
// The Lock Screen's layout of a copy (StatusBar.x DMLayoutWithoutClock: passive icons only), and a copy that collapsed: no pills.
static void DMLAHidePills(UIView *fg) { for (DMLAPill *p in (NSArray *)objc_getAssociatedObject(fg, kLAPillsKey)) p.hidden = YES; }
// The 1 s clock: the pills' words in place; a pill whose words took another shape (9:59 -> 10:00) makes its copy lay out again.
static void DMLAClockTick(void) {
    if (!gLAOn) return;
    for (UIView *fg in gCopies.allObjects) {
        if (!fg.window || fg.window.hidden) continue;
        BOOL relayout = NO;
        for (DMLAPill *p in (NSArray *)objc_getAssociatedObject(fg, kLAPillsKey)) {
            if (p.hidden || [p.uid isEqualToString:@"+"]) continue;
            DMLAItem *it = gLAItems[p.uid];
            if (!it || it.kind == kMSBDLANowPlaying || it.kind == kMSBDLAApp) continue;
            NSString *t = DMLAPillText(it);
            if ([t isEqualToString:p.label.text]) continue;
            p.label.text = t;
            if (![DMLAShapeOf(t) isEqualToString:p.shape]) relayout = YES;
        }
        if (relayout) [fg setNeedsLayout];
    }
    DMLAClockApply();   // (a timer that has run out stops it)
}
// Our controls in the bar, for the status bar's own touch rules (StatusBar.x DMPointOverOurControl, DMBarControlAtScreenPoint, the menu switch,
// Control Center's pull region): the pill at a point of the copy, if any.
static DMLAPill *DMLAPillAt(UIView *fg, CGPoint p) {
    for (DMLAPill *pill in (NSArray *)objc_getAssociatedObject(fg, kLAPillsKey))
        if (!pill.hidden && pill.alpha > 0.05 && CGRectContainsPoint(pill.frame, p)) return pill;
    return nil;
}
// The leading edge of the copy's shown pills (leading coordinates of the main screen are the caller's), for Control Center's pull region.
static BOOL DMLAPillsEdge(UIView *fg, UIWindow *w, BOOL rtl, CGFloat *edge) {
    BOOL any = NO;
    for (DMLAPill *p in (NSArray *)objc_getAssociatedObject(fg, kLAPillsKey)) {
        if (p.hidden || p.alpha < 0.05 || p.window != w) continue;
        CGRect f = [p convertRect:p.bounds toCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
        if (!(f.size.width >= 1.0)) continue;
        *edge = any ? (rtl ? MAX(*edge, CGRectGetMaxX(f)) : MIN(*edge, CGRectGetMinX(f))) : (rtl ? CGRectGetMaxX(f) : CGRectGetMinX(f));
        any = YES;
    }
    return any;
}

// ---- the card ---------------------------------------------------------------------------------------------------------------------------------
// Each item's part of a card: a section drawn from its item, refreshed in place every 0.5 s while the card is open (DMLACardTimer), built again
// when its item's state changes (its signature).
// What a section shows that only building it again can change -- its kind's state, its texts, its picture (review 1.8.4 M2: an open card is
// compared by this before anything is built; the live values -- seconds, position -- are refreshed in place).
static NSString *DMLAItemSignature(DMLAItem *it) {
    BOOL ended = it.endedAt > 0;
    switch (it.kind) {
        case kMSBDLANowPlaying: return [NSString stringWithFormat:@"np|%@|%@|%@|%@", it.title, it.subtitle, it.artKey, it.bundleID];
        case kMSBDLATimer: return [NSString stringWithFormat:@"timer|%d|%d|%d|%@", it.timerState, ended, DMLATimerHasButtons(it), it.title];
        case kMSBDLACall: return [NSString stringWithFormat:@"call|%d|%d|%d|%d|%@", ended, it.connected, it.held, it.muted, it.title];
        default: return [NSString stringWithFormat:@"app|%d|%@|%@", ended, it.title, it.bundleID];
    }
}
static NSString *DMLACardSignatureOf(NSArray<NSString *> *uids) {
    NSMutableString *sig = [NSMutableString string];
    for (NSString *uid in uids) { DMLAItem *it = gLAItems[uid]; if (it) [sig appendFormat:@"%@#%@;", uid, DMLAItemSignature(it)]; }
    return sig;
}
@interface DMLASection : UIView
@property (nonatomic, copy) NSString *uid;
@property (nonatomic, copy) NSString *signature;
- (void)dm_refresh;
@end
@implementation DMLASection
- (void)dm_refresh {}
@end
// The card's sizes follow Menu Bar Size as our menus' do (MenuBarSize.h MSBDMenuTextScaled: 300 pt wide at Small, x 15/14 at Medium, x 16/14 at
// Large): every size of a section is its Small size x the card's scale, to the half point (set by DMLAMakeCard before it builds the sections).
static CGFloat gLAZ = 1.0;
static inline CGFloat LZ(CGFloat v) { return round(v * gLAZ * 2.0) / 2.0; }
static UIButton *DMLARoundButton(NSString *symbol, CGFloat side, UIColor *bg, UIColor *tint, NSString *ax, void (^action)(void)) {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.frame = CGRectMake(0, 0, side, side);
    b.backgroundColor = bg; b.layer.cornerRadius = side / 2.0; b.tintColor = tint;
    [b setImage:DMLAGlyph(symbol, round(side * 0.42)) forState:UIControlStateNormal];
    b.accessibilityLabel = ax;
    b.pointerInteractionEnabled = YES;
    [b addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { action(); }] forControlEvents:UIControlEventTouchUpInside];
    return b;
}
static UIButton *DMLAPlainButton(NSString *symbol, CGFloat pt, NSString *ax, void (^action)(void)) {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setImage:DMLAGlyph(symbol, pt) forState:UIControlStateNormal];
    b.tintColor = [UIColor labelColor];
    b.accessibilityLabel = ax;
    b.pointerInteractionEnabled = YES;
    [b addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { action(); }] forControlEvents:UIControlEventTouchUpInside];
    return b;
}
// The title line opens the item's app (KT: as a Mac's double click on the activity), after the card closes.
static UIControl *DMLATitleControl(DMLAItem *it, NSString *ax) {
    UIControl *c = [UIControl new];
    c.isAccessibilityElement = YES; c.accessibilityTraits = UIAccessibilityTraitButton;
    c.accessibilityLabel = ax; c.accessibilityHint = @"Opens the app.";
    NSString *bid = it.bundleID, *uid = it.uid; BOOL fake = it.fake;
    [c addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) {
        DMLog([NSString stringWithFormat:@"[liveact] card title: opening the app of %@", DMLAShort(uid)]);
        DMCloseOverlay();
        if (fake || !bid.length) return;
        if ([uid hasPrefix:@"app:"] && DMLAAppsLive()) { DMLAAppsOpen(uid); return; }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMOpenApp(bid); });
    }] forControlEvents:UIControlEventTouchUpInside];
    return c;
}
static UILabel *DMLALabel(CGFloat pt, UIFontWeight w, UIColor *color, BOOL mono) {
    UILabel *l = [UILabel new];
    l.font = mono ? [UIFont monospacedDigitSystemFontOfSize:pt weight:w] : [UIFont systemFontOfSize:pt weight:w];
    l.textColor = color; l.lineBreakMode = NSLineBreakByTruncatingTail; l.userInteractionEnabled = NO;
    return l;
}

// Now Playing: the artwork, the title and the artist (a tap opens the app), the scrubber with its two times, back / play-pause / forward.
@interface DMLAScrubber : UIControl
@property (nonatomic) double duration, position;   // seconds
@property (nonatomic) BOOL dragging;
@property (nonatomic, strong) UIView *track, *fill, *knob;
@end
@implementation DMLAScrubber
- (instancetype)init {
    if (!(self = [super initWithFrame:CGRectZero])) return nil;
    _track = [UIView new]; _fill = [UIView new]; _knob = [UIView new];
    _track.backgroundColor = [UIColor tertiaryLabelColor]; _fill.backgroundColor = [UIColor labelColor];
    _knob.backgroundColor = [UIColor labelColor];
    for (UIView *v in @[_track, _fill, _knob]) { v.userInteractionEnabled = NO; [self addSubview:v]; }
    self.isAccessibilityElement = YES; self.accessibilityLabel = @"Track Position"; self.accessibilityTraits = UIAccessibilityTraitAdjustable;
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width, h = 4.0, y = (self.bounds.size.height - h) / 2.0;
    double f = self.duration > 0 ? MIN(1.0, MAX(0.0, self.position / self.duration)) : 0.0;
    self.track.frame = CGRectMake(0, y, w, h); self.track.layer.cornerRadius = h / 2.0;
    self.fill.frame = CGRectMake(0, y, round(w * f), h); self.fill.layer.cornerRadius = h / 2.0;
    CGFloat ks = self.dragging ? 12.0 : 0.0;
    self.knob.frame = CGRectMake(round(w * f) - ks / 2.0, (self.bounds.size.height - ks) / 2.0, ks, ks); self.knob.layer.cornerRadius = ks / 2.0;
    self.alpha = self.duration > 0 ? 1.0 : 0.4;
}
- (void)dm_track:(UITouch *)t {
    if (!(self.duration > 0)) return;
    CGFloat x = [t locationInView:self].x, w = MAX(1.0, self.bounds.size.width);
    self.position = MIN(1.0, MAX(0.0, x / w)) * self.duration;
    [self setNeedsLayout];
    [self sendActionsForControlEvents:UIControlEventValueChanged];
}
- (BOOL)beginTrackingWithTouch:(UITouch *)t withEvent:(UIEvent *)e { if (!(self.duration > 0)) return NO; self.dragging = YES; [self dm_track:t]; return YES; }
- (BOOL)continueTrackingWithTouch:(UITouch *)t withEvent:(UIEvent *)e { [self dm_track:t]; return YES; }
- (void)endTrackingWithTouch:(UITouch *)t withEvent:(UIEvent *)e { if (t) [self dm_track:t]; self.dragging = NO; [self setNeedsLayout]; [self sendActionsForControlEvents:UIControlEventEditingDidEnd]; }
- (void)cancelTrackingWithEvent:(UIEvent *)e { self.dragging = NO; [self setNeedsLayout]; }
- (void)accessibilityIncrement { if (self.duration > 0) { self.position = MIN(self.duration, self.position + 15.0); [self sendActionsForControlEvents:UIControlEventEditingDidEnd]; } }
- (void)accessibilityDecrement { if (self.duration > 0) { self.position = MAX(0.0, self.position - 15.0); [self sendActionsForControlEvents:UIControlEventEditingDidEnd]; } }
- (NSString *)accessibilityValue { char a[32], b[32]; MSBDLAClockText(self.position, 0, a, sizeof a); MSBDLAClockText(self.duration, 0, b, sizeof b); return [NSString stringWithFormat:@"%s of %s", a, b]; }
@end

@interface DMLANowSection : DMLASection
@property (nonatomic, strong) UIImageView *art;
@property (nonatomic, strong) UILabel *title, *line, *from, *to;
@property (nonatomic, strong) DMLAScrubber *scrub;
@property (nonatomic, strong) UIButton *play;
@end
@implementation DMLANowSection
- (void)dm_refresh {
    DMLAItem *it = gLAItems[self.uid];
    if (!it) return;
    double pos = MSBDLAElapsedNow(it.elapsed, CACurrentMediaTime() - it.elapsedStamp, it.playing ? it.rate : 0.0, it.duration);
    if (!self.scrub.dragging) { self.scrub.duration = it.duration; self.scrub.position = pos; [self.scrub setNeedsLayout]; }
    double shown = self.scrub.dragging ? self.scrub.position : pos;
    char a[32], b[32];
    MSBDLAClockText(shown, 0, a, sizeof a); MSBDLAClockText(MAX(0.0, it.duration - shown), 1, b, sizeof b);
    self.from.text = it.duration > 0 ? @(a) : @"";
    self.to.text = it.duration > 0 ? [@"-" stringByAppendingString:@(b)] : @"";
    [self.play setImage:DMLAGlyph(it.playing ? @"pause.fill" : @"play.fill", LZ(24.0)) forState:UIControlStateNormal];
    self.play.accessibilityLabel = it.playing ? @"Pause" : @"Play";
    self.alpha = 1.0;
}
@end
static DMLASection *DMLANowSectionFor(DMLAItem *it, CGFloat W) {
    DMLANowSection *s = [DMLANowSection new];
    s.uid = it.uid;
    CGFloat pad = LZ(14.0), art = LZ(52.0), y = pad;
    UIControl *head = DMLATitleControl(it, [NSString stringWithFormat:@"%@, %@", it.title ?: @"Now Playing", it.subtitle ?: @""]);
    head.frame = CGRectMake(pad, y, W - 2 * pad, art);
    [s addSubview:head];
    s.art = [[UIImageView alloc] initWithFrame:CGRectMake(0, 0, art, art)];
    s.art.layer.cornerRadius = LZ(8.0); s.art.layer.cornerCurve = kCACornerCurveContinuous; s.art.clipsToBounds = YES;
    s.art.image = it.art ?: DMLAGlyph(@"music.note", LZ(22.0)); s.art.tintColor = [UIColor secondaryLabelColor];
    s.art.contentMode = it.art ? UIViewContentModeScaleAspectFill : UIViewContentModeCenter;
    s.art.backgroundColor = it.art ? nil : [UIColor tertiarySystemFillColor];
    [head addSubview:s.art];
    CGFloat tx = art + LZ(12.0), tw = W - 2 * pad - tx;
    s.title = DMLALabel(LZ(14.0), UIFontWeightSemibold, [UIColor labelColor], NO); s.title.frame = CGRectMake(tx, LZ(7.0), tw, LZ(19.0)); s.title.text = it.title ?: @"Not Playing";
    s.line = DMLALabel(LZ(13.0), UIFontWeightRegular, [UIColor secondaryLabelColor], NO); s.line.frame = CGRectMake(tx, LZ(27.0), tw, LZ(18.0)); s.line.text = it.subtitle;
    [head addSubview:s.title]; [head addSubview:s.line];
    y += art + LZ(10.0);
    s.scrub = [DMLAScrubber new];
    s.scrub.frame = CGRectMake(pad, y, W - 2 * pad, LZ(16.0));
    s.scrub.userInteractionEnabled = DMLASeekAllowed();   // (the seek not seen to work on this iPadOS: the position only shows -- review 1.8.4 M1)
    if (!s.scrub.userInteractionEnabled) s.scrub.accessibilityTraits = UIAccessibilityTraitStaticText;
    NSString *uid = it.uid;
    __weak DMLANowSection *weakS = s;
    [s.scrub addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { [weakS dm_refresh]; }] forControlEvents:UIControlEventValueChanged];
    [s.scrub addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) {
        // (the position is the control's own -- its section may have been rebuilt away meanwhile: then no seek, never one to 0 -- review 1.8.4 L6)
        DMLAScrubber *sc = [a.sender isKindOfClass:[DMLAScrubber class]] ? (DMLAScrubber *)a.sender : nil;
        DMLANowSection *sec = weakS;
        if (sc && sec && sec.window) { DMLAItem *x = gLAItems[uid]; if (x) DMLANowPlayingSeek(x, sc.position); [sec dm_refresh]; }
        if (gLACardRebuildPending) { gLACardRebuildPending = NO; DMLARebuildOpenCard(); }   // (the rebuild that waited for the drag)
    }] forControlEvents:UIControlEventEditingDidEnd];
    [s addSubview:s.scrub];
    y += LZ(16.0);
    s.from = DMLALabel(LZ(11.0), UIFontWeightMedium, [UIColor secondaryLabelColor], YES); s.from.frame = CGRectMake(pad, y, LZ(80.0), LZ(14.0));
    s.to = DMLALabel(LZ(11.0), UIFontWeightMedium, [UIColor secondaryLabelColor], YES); s.to.frame = CGRectMake(W - pad - LZ(80.0), y, LZ(80.0), LZ(14.0)); s.to.textAlignment = NSTextAlignmentRight;
    [s addSubview:s.from]; [s addSubview:s.to];
    y += LZ(18.0);
    UIButton *back = DMLAPlainButton(@"backward.fill", LZ(20.0), @"Previous Track", ^{ DMLAItem *x = gLAItems[uid]; if (x) DMLANowPlayingSend(x, kDMLAMRPrevious); });
    s.play = DMLAPlainButton(@"play.fill", LZ(24.0), @"Play", ^{ DMLAItem *x = gLAItems[uid]; if (x) DMLANowPlayingSend(x, kDMLAMRToggle); });
    UIButton *next = DMLAPlainButton(@"forward.fill", LZ(20.0), @"Next Track", ^{ DMLAItem *x = gLAItems[uid]; if (x) DMLANowPlayingSend(x, kDMLAMRNext); });
    CGFloat bw = LZ(44.0), bh = LZ(34.0), cx = W / 2.0;
    back.frame = CGRectMake(cx - bw * 1.5 - LZ(16.0), y, bw, bh); s.play.frame = CGRectMake(cx - bw / 2.0, y, bw, bh); next.frame = CGRectMake(cx + bw / 2.0 + LZ(16.0), y, bw, bh);
    for (UIButton *b in @[back, s.play, next]) [s addSubview:b];
    y += bh + LZ(10.0);
    s.frame = CGRectMake(0, 0, W, y);
    s.signature = DMLAItemSignature(it);
    [s dm_refresh];
    return s;
}

// A timer: its name (a tap opens Clock), its countdown, pause / resume and cancel on the current one; another timer's card opens Clock.
@interface DMLATimerSection : DMLASection
@property (nonatomic, strong) UILabel *countLabel;
@property (nonatomic, strong) UIButton *toggle;
@end
@implementation DMLATimerSection
- (void)dm_refresh {
    DMLAItem *it = gLAItems[self.uid];
    if (!it) return;
    self.countLabel.text = DMLAPillText(it);
    if (self.toggle) {
        BOOL running = it.timerState == kMSBDLATimerRunning;
        [self.toggle setImage:DMLAGlyph(running ? @"pause.fill" : @"play.fill", round(self.toggle.bounds.size.width * 0.42)) forState:UIControlStateNormal];
        self.toggle.accessibilityLabel = running ? @"Pause" : @"Resume";
    }
}
@end
static DMLASection *DMLATimerSectionFor(DMLAItem *it, CGFloat W) {
    DMLATimerSection *s = [DMLATimerSection new];
    s.uid = it.uid;
    BOOL ended = it.endedAt > 0;
    CGFloat pad = LZ(14.0), side = LZ(40.0);
    UIControl *head = DMLATitleControl(it, it.title ?: @"Timer");
    BOOL buttons = !ended && DMLATimerHasButtons(it);
    head.frame = CGRectMake(pad, pad, W - 2 * pad - (buttons ? 2 * side + LZ(10.0) : 0), LZ(60.0));
    [s addSubview:head];
    UIImageView *g = [[UIImageView alloc] initWithImage:DMLAGlyph(@"timer", LZ(13.0))];
    g.tintColor = [UIColor systemOrangeColor]; g.frame = CGRectMake(0, LZ(1), LZ(16), LZ(16)); g.contentMode = UIViewContentModeCenter;
    UILabel *name = DMLALabel(LZ(13.0), UIFontWeightSemibold, [UIColor secondaryLabelColor], NO);
    name.frame = CGRectMake(LZ(21), 0, head.bounds.size.width - LZ(21), LZ(18)); name.text = ended ? [NSString stringWithFormat:@"%@ ended", it.title ?: @"Timer"] : it.title;
    s.countLabel = DMLALabel(LZ(30.0), UIFontWeightMedium, ended ? [UIColor tertiaryLabelColor] : [UIColor systemOrangeColor], YES);
    s.countLabel.frame = CGRectMake(0, LZ(20), head.bounds.size.width, LZ(38));
    for (UIView *v in @[g, name, s.countLabel]) [head addSubview:v];
    if (buttons) {
        NSString *uid = it.uid;
        s.toggle = DMLARoundButton(@"pause.fill", side, [[UIColor systemOrangeColor] colorWithAlphaComponent:0.22], [UIColor systemOrangeColor], @"Pause", ^{
            DMLAItem *x = gLAItems[uid]; if (x) DMLATimerAct(x, x.timerState == kMSBDLATimerRunning ? @"pauseCurrentTimer" : @"resumeCurrentTimer");
        });
        UIButton *cancel = DMLARoundButton(@"xmark", side, [UIColor tertiarySystemFillColor], [UIColor labelColor], @"Cancel Timer", ^{
            DMLAItem *x = gLAItems[uid]; if (x) DMLATimerAct(x, @"stopCurrentTimer");
        });
        cancel.frame = CGRectMake(W - pad - side, pad + LZ(18), side, side);
        s.toggle.frame = CGRectMake(CGRectGetMinX(cancel.frame) - LZ(10.0) - side, pad + LZ(18), side, side);
        [s addSubview:s.toggle]; [s addSubview:cancel];
    }
    s.frame = CGRectMake(0, 0, W, pad + LZ(60.0) + pad);
    s.signature = DMLAItemSignature(it);
    [s dm_refresh];
    return s;
}

// A call: the name and its app (a tap opens the app), its time, mute and end.
@interface DMLACallSection : DMLASection
@property (nonatomic, strong) UILabel *status;
@end
@implementation DMLACallSection
- (void)dm_refresh {
    DMLAItem *it = gLAItems[self.uid];
    if (!it) return;
    NSString *t = DMLAPillText(it);
    self.status.text = it.subtitle.length ? [NSString stringWithFormat:@"%@ · %@", it.subtitle, t] : t;
}
@end
static DMLASection *DMLACallSectionFor(DMLAItem *it, CGFloat W) {
    DMLACallSection *s = [DMLACallSection new];
    s.uid = it.uid;
    BOOL ended = it.endedAt > 0;
    CGFloat pad = LZ(14.0), side = LZ(40.0);
    UIControl *head = DMLATitleControl(it, it.title ?: @"Call");
    head.frame = CGRectMake(pad, pad, W - 2 * pad - (ended || !it.onThisDevice ? 0 : 2 * side + LZ(10.0)), side);
    [s addSubview:head];
    UIImageView *g = [[UIImageView alloc] initWithImage:DMLAGlyph(it.video ? @"video.fill" : @"phone.fill", LZ(13.0))];
    g.tintColor = ended ? [UIColor tertiaryLabelColor] : [UIColor systemGreenColor]; g.frame = CGRectMake(0, LZ(2), LZ(16), LZ(16)); g.contentMode = UIViewContentModeCenter;
    UILabel *name = DMLALabel(LZ(14.0), UIFontWeightSemibold, ended ? [UIColor secondaryLabelColor] : [UIColor labelColor], NO);
    name.frame = CGRectMake(LZ(21), 0, head.bounds.size.width - LZ(21), LZ(19)); name.text = it.title;
    s.status = DMLALabel(LZ(12.0), UIFontWeightRegular, [UIColor secondaryLabelColor], YES); s.status.frame = CGRectMake(LZ(21), LZ(20), head.bounds.size.width - LZ(21), LZ(17));
    for (UIView *v in @[g, name, s.status]) [head addSubview:v];
    if (!ended && it.onThisDevice) {
        NSString *uid = it.uid;
        UIButton *mute = DMLARoundButton(it.muted ? @"mic.slash.fill" : @"mic.fill", side, it.muted ? [UIColor labelColor] : [UIColor tertiarySystemFillColor],
                                         it.muted ? [UIColor systemBackgroundColor] : [UIColor labelColor], it.muted ? @"Unmute" : @"Mute", ^{ DMLAItem *x = gLAItems[uid]; if (x) DMLACallAct(x, @"mute"); });
        UIButton *end = DMLARoundButton(@"phone.down.fill", side, [UIColor systemRedColor], [UIColor whiteColor], @"End Call", ^{ DMLAItem *x = gLAItems[uid]; if (x) DMLACallAct(x, @"end"); });
        end.frame = CGRectMake(W - pad - side, pad, side, side);
        mute.frame = CGRectMake(CGRectGetMinX(end.frame) - LZ(10.0) - side, pad, side, side);
        [s addSubview:mute]; [s addSubview:end];
    }
    s.frame = CGRectMake(0, 0, W, pad + side + pad);
    s.signature = DMLAItemSignature(it);
    [s dm_refresh];
    return s;
}

// Another app's Live Activity (17/18, LiveActivityApps.h): the app's own Lock Screen view where that path hosts it, else its icon, its name and Open.
@interface DMLAAppSection : DMLASection
@property (nonatomic) BOOL hostsLive;   // (it holds its activity's live view: DMLAMakeCard tells the rebuild which to keep)
@end
@implementation DMLAAppSection
@end
static DMLASection *DMLAAppSectionFor(DMLAItem *it, CGFloat W) {
    DMLAAppSection *s = [DMLAAppSection new];
    s.uid = it.uid;
    BOOL ended = it.endedAt > 0;
    CGFloat pad = LZ(14.0), icon = LZ(36.0), y = pad;
    UIControl *head = DMLATitleControl(it, it.title ?: @"Live Activity");
    head.frame = CGRectMake(pad, y, W - 2 * pad, icon);
    [s addSubview:head];
    UIImageView *iv = [[UIImageView alloc] initWithImage:DMLAAppIconSmall(it.bundleID, icon)];
    iv.frame = CGRectMake(0, 0, icon, icon); iv.layer.cornerRadius = round(icon * 0.225); iv.layer.cornerCurve = kCACornerCurveContinuous; iv.clipsToBounds = YES;
    iv.alpha = ended ? 0.5 : 1.0;
    UILabel *name = DMLALabel(LZ(14.0), UIFontWeightSemibold, [UIColor labelColor], NO); name.frame = CGRectMake(icon + LZ(10), 0, head.bounds.size.width - icon - LZ(10), LZ(19)); name.text = it.title;
    UILabel *what = DMLALabel(LZ(12.0), UIFontWeightRegular, [UIColor secondaryLabelColor], NO); what.frame = CGRectMake(icon + LZ(10), LZ(19), head.bounds.size.width - icon - LZ(10), LZ(17));
    what.text = ended ? @"Ended" : @"Live Activity";
    for (UIView *v in @[iv, name, what]) [head addSubview:v];
    y += icon;
    CGFloat hostedH = 0;
    UIView *hosted = ended ? nil : DMLAAppsHostedView(it.uid, W - 2 * pad, &hostedH);
    if (hosted) { y += LZ(10.0); hosted.frame = CGRectMake(pad, y, W - 2 * pad, hostedH); [s addSubview:hosted]; y += hostedH; s.hostsLive = YES; }
    s.frame = CGRectMake(0, 0, W, y + pad);
    s.signature = DMLAItemSignature(it);
    return s;
}
static DMLASection *DMLASectionFor(DMLAItem *it, CGFloat W) {
    DMLASection *s = it.kind == kMSBDLANowPlaying ? DMLANowSectionFor(it, W) : it.kind == kMSBDLATimer ? DMLATimerSectionFor(it, W)
                   : it.kind == kMSBDLACall ? DMLACallSectionFor(it, W) : DMLAAppSectionFor(it, W);
    if (it.endedAt > 0 && it.kind != kMSBDLANowPlaying) s.alpha = 0.85;
    return s;
}
// The card: one section (a pill's), or the sections of the "+N" pill's items stacked, divided by lines; taller than the room under the bar, it
// scrolls. W: our menus' width for a card (300 pt at Small, Menu Bar Size's).
static CGFloat DMLACardWidth(void) { return MSBDMenuTextScaled(gDMBarSize, 300.0); }
// hosting: the uids whose section holds its activity's live view (an ended one's does not), for the rebuild to keep those only.
static UIView *DMLAMakeCard(NSArray<NSString *> *uids, CGFloat maxH, NSString **signature, NSSet<NSString *> **hosting) {
    CGFloat W = DMLACardWidth();
    gLAZ = W / 300.0;   // (the sections' sizes: Small's x this)
    NSMutableArray<DMLASection *> *sections = [NSMutableArray array];
    NSMutableSet<NSString *> *live = [NSMutableSet set];
    NSSet<NSString *> *hidden = uids.count ? MSBDSystemHiddenApps() : nil;
    for (NSString *uid in uids) {
        DMLAItem *it = gLAItems[uid];
        if (!it || (it.bundleID.length && [hidden containsObject:it.bundleID])) continue;   // (hidden with Face ID while its pill was still in the bar, 698)
        DMLASection *s = DMLASectionFor(it, W);
        [sections addObject:s];
        if ([s isKindOfClass:[DMLAAppSection class]] && ((DMLAAppSection *)s).hostsLive) [live addObject:uid];
    }
    if (signature) *signature = DMLACardSignatureOf(uids);
    if (hosting) *hosting = live;
    if (!sections.count) return nil;
    CGFloat h = 0;
    for (DMLASection *s in sections) h += s.frame.size.height;
    h += (sections.count - 1) * 1.0;
    CGFloat shownH = MIN(h, MAX(120.0, maxH));
    UIView *host = [[UIView alloc] initWithFrame:CGRectMake(0, 0, W, shownH)];
    host.layer.shadowColor = [UIColor blackColor].CGColor; host.layer.shadowOpacity = 0.35; host.layer.shadowRadius = 16.0; host.layer.shadowOffset = CGSizeMake(0, 8);
    host.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:host.bounds cornerRadius:14.0].CGPath;
    UIVisualEffectView *blur = DMMakeBlur(14.0);
    blur.frame = host.bounds;
    [host addSubview:blur];
    UIScrollView *scroll = [[UIScrollView alloc] initWithFrame:blur.bounds];
    scroll.contentSize = CGSizeMake(W, h); scroll.showsHorizontalScrollIndicator = NO; scroll.alwaysBounceVertical = NO;
    [blur.contentView addSubview:scroll];
    CGFloat y = 0;
    for (NSUInteger i = 0; i < sections.count; i++) {
        if (i) {
            UIView *line = [[UIView alloc] initWithFrame:CGRectMake(14.0, y, W - 28.0, 1.0)];
            line.backgroundColor = DMMenuDividerColor();
            [scroll addSubview:line];
            y += 1.0;
        }
        DMLASection *s = sections[i];
        s.frame = CGRectMake(0, y, W, s.frame.size.height);
        [scroll addSubview:s];
        y += s.frame.size.height;
    }
    host.accessibilityLabel = uids.count > 1 ? @"Live Activities" : @"Live Activity";
    host.accessibilityContainerType = UIAccessibilityContainerTypeSemanticGroup;
    if ([UIApplication sharedApplication].userInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft) DMForceLeftToRight(host, 0);   // (our menus' rule)
    return host;
}
static NSArray<NSString *> *DMLACardUids(DMLAPill *pill) { return [pill.uid isEqualToString:@"+"] ? pill.uids ?: @[] : pill.uid ? @[pill.uid] : @[]; }
static NSString *gLACardSignature = nil;
static void DMLACardRefresh(void) {
    UIView *card = gLACard;
    if (!card) return;
    NSMutableArray<UIView *> *views = [NSMutableArray arrayWithObject:card];
    for (NSUInteger i = 0; i < views.count && i < 400; i++) {
        UIView *v = views[i];
        if ([v isKindOfClass:[DMLASection class]]) [(DMLASection *)v dm_refresh];
        else [views addObjectsFromArray:v.subviews];
    }
}
// Where a card goes: under its pill, centred on it, kept on the screen (6 pt from its edges), 4 pt under the bar; maxH: the room down to the bottom.
static CGRect DMLACardFrame(UIView *host, CGRect anchor, CGSize size) {
    CGFloat hostW = DMIsMenuWindowHost(host) ? DMMenuHostWidth(host) : host.bounds.size.width;
    CGFloat x = MAX(6.0, MIN(CGRectGetMidX(anchor) - size.width / 2.0, hostW - size.width - 6.0));
    return CGRectMake(x, CGRectGetMaxY(anchor) + 4.0, size.width, size.height);
}
static BOOL DMLACardDragging(UIView *card) {   // (a scrubber of the card is being dragged now)
    NSMutableArray<UIView *> *views = card ? [NSMutableArray arrayWithObject:card] : [NSMutableArray array];
    for (NSUInteger i = 0; i < views.count && i < 400; i++) {
        UIView *v = views[i];
        if ([v isKindOfClass:[DMLAScrubber class]] && ((DMLAScrubber *)v).dragging) return YES;
        [views addObjectsFromArray:v.subviews];
    }
    return NO;
}
static void DMLARebuildOpenCard(void) {
    DMLAPill *pill = gLACardPill;
    UIView *old = gLACard;
    if (!old || !old.superview) return;
    if (!pill || !pill.superview || pill.hidden) { DMLog(@"[liveact] the open card's pill went: closed"); DMCloseOverlay(); return; }
    NSArray<NSString *> *uids = DMLACardUids(pill);
    NSString *sig = DMLACardSignatureOf(uids);   // (the items' state alone: nothing is built when it is the same -- review 1.8.4 M2)
    if (!sig.length) { DMLog(@"[liveact] the open card has nothing left: closed"); DMCloseOverlay(); return; }
    if ([sig isEqualToString:gLACardSignature]) { DMLACardRefresh(); return; }
    if (DMLACardDragging(old)) { gLACardRebuildPending = YES; return; }   // (not under a finger that drags: built when it lets go)
    gLACardRebuildPending = NO;
    UIView *host = old.superview;
    CGFloat maxH = DMMenuHostHeight(host) - old.frame.origin.y - 8.0;
    NSSet<NSString *> *hosting = nil;
    UIView *card = DMLAMakeCard(uids, maxH, NULL, &hosting);
    if (!card) { DMLog(@"[liveact] the open card has nothing left: closed"); DMCloseOverlay(); return; }
    gLACardSignature = sig;
    CGFloat top = old.center.y - old.bounds.size.height / 2.0;   // (its place without the opening's scale, if that still runs: top-aligned, the same middle)
    card.transform = CGAffineTransformIdentity;
    card.center = CGPointMake(old.center.x, top + card.bounds.size.height / 2.0);
    [host insertSubview:card aboveSubview:old];
    [old removeFromSuperview];
    gLACard = card;
    DMLAAppsHostsKeep(hosting ?: [NSSet set]);   // (a live view moved into the new card stays; one no section holds now goes -- its activity left the card or ended: review 1.8.4 P2-L2)
    DMLAAppsHostsAppear();
}
// After SnowBoard's refreshComplete: live app-icon pills in the menu bar and any open card re-read the freshly resolved app icons immediately.
static void DMLAThemeRefreshLive(void) {
    if (!gLAOn) return;
    for (DMLAItem *it in [gLAItems.allValues copy]) if (it.kind == kMSBDLAApp) DMLARefreshPillsOf(it.uid);
    if (gLACard) { gLACardSignature = nil; DMLARebuildOpenCard(); }
}
static void DMLAOpenCard(DMLAPill *pill) {
    if (DMTitleTapWithMenuOpen(pill)) return;
    { id lm = DMSBManager("SBLockScreenManager"); if (DMLockUp(lm) || DMCoverSheetShown()) { DMLog(@"[liveact] the Lock Screen or Cover Sheet is up: card not opened"); return; } }
    if (DMGARefuses(@"Live Activity")) return;
    UIView *fg = pill.superview;
    UIView *host = fg ? DMHostFor(fg) : nil;
    if (!host) return;
    DM_FEATURE_MARK("live-activity-card");
    NSArray<NSString *> *uids = DMLACardUids(pill);
    BOOL anyItem = NO;
    for (NSString *uid in uids) if (gLAItems[uid]) { anyItem = YES; break; }
    if (!anyItem) return;   // (nothing to show: no overlay is made for it)
    // (the overlay first, then the place, as every menu: on iPadOS 15 the menu window turns itself only once it is shown, and hidden it keeps its old shape. Measured before, the
    //  first card of a SpringBoard took the pill's place in the portrait shape: y 824 in landscape, off the bottom of the screen -- M1, Zetsu and MilkyWay4, 9 Nov)
    UIControl *o = DMMakeOverlayFor(host, 0.0, YES);
    [o addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMCloseOverlay(); }] forControlEvents:UIControlEventTouchUpInside];
    DMAttachMenuHover(o, fg, host, pill);
    CGRect anchor = DMConvertToHost(fg, pill.frame, host);
    NSString *sig = nil;
    UIView *card = DMLAMakeCard(uids, DMMenuHostHeight(host) - CGRectGetMaxY(anchor) - 12.0, &sig, NULL);
    if (!card) { DMRemoveOverlayNow(); return; }   // (the whole of what the overlay did undone: focus, keys, the menu window hidden again, the window levels)
    card.frame = DMLACardFrame(host, anchor, card.frame.size);
    [o addSubview:card];
    gLACard = card; gLACardPill = pill; gLACardSignature = sig;
    DMLAAppsHostsAppear();   // (an app's live view in it: on the screen now)
    pill.lit = YES;
    [gLACardTimer invalidate];
    gLACardTimer = [NSTimer scheduledTimerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *t) {
        if (!gLACard) { [t invalidate]; if (gLACardTimer == t) gLACardTimer = nil; return; }
        DMLAPill *p = gLACardPill;
        if (!p || p.hidden || !p.superview) { DMLARebuildOpenCard(); return; }   // (its pill went: the card closes)
        if (gLACardRebuildPending && !DMLACardDragging(gLACard)) { DMLARebuildOpenCard(); return; }   // (a drag that ended without its action: cancelled)
        DMLACardRefresh();
    }];
    DMGateTimer(gLACardTimer);
    card.alpha = 0.0;
    if (MSBReduceMotion()) [UIView animateWithDuration:0.12 animations:^{ card.alpha = 1.0; }];
    else {
        card.transform = CGAffineTransformMakeScale(0.96, 0.96);
        [UIView animateWithDuration:0.18 delay:0 usingSpringWithDamping:0.9 initialSpringVelocity:0 options:0 animations:^{ card.alpha = 1.0; card.transform = CGAffineTransformIdentity; } completion:nil];
    }
    DMLog([NSString stringWithFormat:@"[liveact] card opened: %lu item(s)%@", (unsigned long)uids.count, [pill.uid isEqualToString:@"+"] ? @" (the +N pill)" : @""]);
}
static void DMLAMenuGone(NSString *why) {
    if (!gLACard && !gLACardTimer && !gLACardPill) return;
    gLACard = nil; gLACardSignature = nil; gLACardRebuildPending = NO;
    gLACardPill.lit = NO; gLACardPill = nil;
    [gLACardTimer invalidate]; gLACardTimer = nil;
    DMLAAppsCardGone();   // (hosted views end with the card)
    DMLog([NSString stringWithFormat:@"[liveact] card %@", why]);
}

// ==== SECTION: LiveActivityApps ====
// LiveActivityApps.h -- other apps' Live Activities in the menu bar, iPadOS 17 and 18 (1.8.4 item 1; KT 6 Nov: a pill drawn by us -- the app's
// icon and name --, the card the app's own live Lock Screen view; Apple's own Now Playing and timer activities are left out, ours show them).
// Included at the end of LiveActivities.h. Research: plans/live-activities-research.md section 3.
//
// Two steps, each behind its own check, and both OFF until a device run of la_probe has read the selectors on that very iPadOS (plans/v184.md):
//  - the pills: SpringBoard's SBActivityManager observed the way its own observers are (-addObserver: with an object answering the SBActivityObserver
//    protocol; no hook), its items read for their app, start and relevance -- on the versions listed in kMSBDLAAppsListChecked only
//    (common/LiveActivities.h: Settings reads it too, for the Apps row), with every row of kDMLAAppListNeeds there with its types and every
//    required method of the protocol answered by our observer;
//  - the card's live view: ActivityUIServices' host view controller for the item's descriptor at Lock Screen metrics, made when its card opens and
//    invalidated when it closes -- on the versions in kMSBDLAAppsHostChecked only. Until then the card shows the app's icon, its name and opens it.
// The AC* / ACUIS* classes are ObjC wrappers over Swift: a wrong argument is a crash @try cannot catch, and one SpringBoard crash can put the M1
// in Safe Mode. So exact types only, read on the device first; nothing here is ever asked on 15/16, and nothing before SpringBoard is 8 s old.

// The iPadOS versions whose selectors a device run of la_probe has confirmed (exact versions: 17.5.1 is not 17.5): common/LiveActivities.h
// kMSBDLAAppsListChecked / kMSBDLAAppsHostChecked. None yet: the path is off.
static const DMLANeedRow kDMLAAppListNeeds[] = {   // (types as read in the iOS 17.0 runtime headers; to be checked against la_probe)
    { "SBActivityManager", "sharedInstance", "@16@0:8", YES, NO },
    { "SBActivityManager", "addObserver:", "v24@0:8@16", NO, NO },
    { "SBActivityManager", "removeObserver:", "v24@0:8@16", NO, NO },
    { "SBActivityManager", "itemByActivityIdentifier", "@16@0:8", NO, NO },
    { "SBActivityItem", "identifier", "@16@0:8", NO, NO },
    { "SBActivityItem", "descriptor", "@16@0:8", NO, NO },
    { "SBActivityItem", "relevanceScore", "d16@0:8", NO, NO },
    { "ACActivityDescriptor", "platterTargetBundleIdentifier", "@16@0:8", NO, NO },
};
static const DMLANeedRow kDMLAAppHostNeeds[] = {
    { "ACUISActivityHostViewControllerFactory", "activityHostViewControllerWithDescriptor:metricsRequest:", "@32@0:8@16@24", YES, NO },
    { "ACUISSizeDimensionRequest", "fixed:", "@24@0:8d16", YES, NO },
    { "ACUISSizeDimensionRequest", "initWithMinimum:maximum:", "@32@0:8d16d24", NO, NO },
    { "ACUISActivityItemMetricsRequest", "initWithWidth:height:cornerRadius:", "@40@0:8@16@24d32", NO, NO },
    { "ACUISActivityMetricsRequest", "initWithLockScreenMetrics:", "@24@0:8@16", NO, NO },
    { "ACUISActivityHostViewController", "setDelegate:", "v24@0:8@16", NO, NO },
    { "ACUISActivityHostViewController", "invalidate", "v16@0:8", NO, NO },
};
static BOOL DMLAAppsListedHere(BOOL host) {   // (this iPadOS in the listing's or the live view's list; never on 15/16)
    NSOperatingSystemVersion v = [NSProcessInfo processInfo].operatingSystemVersion;
    return (host ? MSBDLAAppsHostListed(v.majorVersion, v.minorVersion, v.patchVersion) : MSBDLAAppsListed(v.majorVersion, v.minorVersion, v.patchVersion)) != 0;
}

// Our observer: the SBActivityObserver methods of the 17.0 headers that carry an activity's life; what it hears is copied on the calling thread
// (plain values) and used on the main thread. It claims only the items we show (shouldHandleActivityItem:) and takes none of the activities'
// alerts: it has no -presentAlert: / -dismissAlert: (one the protocol requires would leave the path off: DMLAAppsObserverCovers). A message it
// does not know -- a selector past the 17.0 header that the manager sends without asking -- is taken and dropped, not an exception in the
// manager's frames (review 1.8.4 L8). How the manager uses shouldHandleActivityItem: is still to be read on the device (plans/v184.md).
static void DMLAAppsHeard(id item, int what);   // 0 started / updated, 1 ended, 2 dismissed
static BOOL gLAAppsOn = NO;         // the Apps kind applied (DMLAAppsApply)
static BOOL DMLAAppsSkipped(NSString *bid);
static BOOL DMLAAppsClaims(id item) {   // (an item we show: an app's, with the Apps kind on; read in the shapes the listing's check confirmed)
    if (!gLAAppsOn || !gLAOn || !gLAKindOn[kMSBDLAApp] || ![item isKindOfClass:objc_getClass("SBActivityItem")]) return NO;
    id desc = ((id (*)(id, SEL))objc_msgSend)(item, sel_registerName("descriptor"));
    id bid = [desc isKindOfClass:objc_getClass("ACActivityDescriptor")] ? ((id (*)(id, SEL))objc_msgSend)(desc, sel_registerName("platterTargetBundleIdentifier")) : nil;
    return [bid isKindOfClass:[NSString class]] && !DMLAAppsSkipped(bid);
}
@interface DMLAActivityObserver : NSObject
@end
@implementation DMLAActivityObserver
- (BOOL)shouldHandleActivityItem:(id)item { return DMLAAppsClaims(item); }
- (void)activityDidStart:(id)item { DMLAAppsHeard(item, 0); }
- (void)activityDidUpdate:(id)item { DMLAAppsHeard(item, 0); }
- (void)activityDidEnd:(id)item { DMLAAppsHeard(item, 1); }
- (void)activityDidDismiss:(id)item { DMLAAppsHeard(item, 2); }
- (NSMethodSignature *)methodSignatureForSelector:(SEL)sel {
    NSMethodSignature *own = [super methodSignatureForSelector:sel];
    if (own) return own;
    NSMutableString *types = [NSMutableString stringWithString:@"@@:"];   // (an object's worth back, nil: the caller reads no garbage)
    for (const char *c = sel_getName(sel); *c; c++) if (*c == ':') [types appendString:@"@"];
    return [NSMethodSignature signatureWithObjCTypes:types.UTF8String];
}
- (void)forwardInvocation:(NSInvocation *)inv {
    DMLog([NSString stringWithFormat:@"[liveact] apps: the activity manager sent our observer %@, which it does not know: dropped", NSStringFromSelector(inv.selector)]);
}
@end
static DMLAActivityObserver *gLAObserver = nil;
static int gLAAppsVerdict = -1;     // the listing's check: -1 not made yet, 0 off, 1 on
#if DEBUG
static BOOL gLAAppsForced = NO;     // (tests on a debug build: la_apps_try -- the listing on, where every row and the protocol check out, before its version is listed)
#endif
// Every required method of SpringBoard's observer protocol answered by ours (the manager may call any of them).
static BOOL DMLAAppsObserverCovers(Protocol *proto, NSMutableArray<NSString *> *missing) {
    if (!proto) { [missing addObject:@"protocol SBActivityObserver"]; return NO; }
    unsigned n = 0;
    struct objc_method_description *req = protocol_copyMethodDescriptionList(proto, YES, YES, &n);
    BOOL ok = YES;
    for (unsigned i = 0; i < n; i++) {
        if ([DMLAActivityObserver instancesRespondToSelector:req[i].name]) continue;
        ok = NO;
        [missing addObject:[NSString stringWithFormat:@"required -%s (%s)", sel_getName(req[i].name), req[i].types ?: "?"]];
    }
    free(req);
    return ok;
}
static BOOL DMLAAppsCheck(void) {
    if (gLAAppsVerdict >= 0) return gLAAppsVerdict == 1;
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 17) { gLAAppsVerdict = 0; return NO; }
    BOOL listed = DMLAAppsListedHere(NO);
#if DEBUG
    listed = listed || gLAAppsForced;
#endif
    if (!listed) {
        gLAAppsVerdict = 0;
        DMLog(@"[liveact] apps: this iPadOS version is not one la_probe has confirmed: other apps' Live Activities stay off");
        return NO;
    }
    NSMutableArray<NSString *> *missing = [NSMutableArray array];
    BOOL ok = DMLATypesOK(kDMLAAppListNeeds, sizeof kDMLAAppListNeeds / sizeof kDMLAAppListNeeds[0], missing);
    ok = DMLAAppsObserverCovers(objc_getProtocol("SBActivityObserver"), missing) && ok;
    gLAAppsVerdict = ok ? 1 : 0;
    DMLog([NSString stringWithFormat:@"[liveact] apps: SpringBoard's activity manager %@%@", ok ? @"checks out: listed" : @"not as read: off",
        missing.count ? [@"; missing: " stringByAppendingString:[missing componentsJoinedByString:@", "]] : @""]);
    return ok;
}
static BOOL DMLAAppsLive(void) { return gLAAppsOn && gLAObserver != nil; }
static id DMLAAppsManager(void) {
    Class c = objc_getClass("SBActivityManager");
    return c ? ((id (*)(id, SEL))objc_msgSend)((id)c, sel_registerName("sharedInstance")) : nil;
}
static BOOL DMLAAppsSkipped(NSString *bid) {   // (Apple's own Now Playing and the Clock's timer activities: our own pills show them)
#if DEBUG
    if (DMTestFlag("/tmp/msb-la-noskip")) return !bid.length;   // (the device check: an iPad may have no other app's activity -- Apple's show as apps then)
#endif
    // (the Clock's timer activity is com.apple.ClockAngel's on 17.5.1 -- its platterTargetBundleIdentifier, 7 Nov device pass: it showed as a second
    //  "Clock" pill beside our timer's --, com.apple.mobiletimer's where an iPadOS names the app itself)
    return !bid.length || [bid isEqualToString:@"com.apple.MediaRemoteUI"] || [bid isEqualToString:@"com.apple.mobiletimer"] || [bid isEqualToString:@"com.apple.ClockAngel"];
}
static void DMLAAppsUse(NSString *ident, NSString *bid, double relevance, int what) {
    if (!DMLAAppsLive() || !gLAOn || !gLAKindOn[kMSBDLAApp] || !ident.length || DMLAAppsSkipped(bid)) return;
    NSString *uid = [@"app:" stringByAppendingString:ident];
    DMLAItem *it = gLAItems[uid];
    if ([MSBDSystemHiddenApps() containsObject:bid]) { if (!it) return; what = 2; }   // (D54: a hidden app's activity is not shown, and one that was goes)
    if (what == 2) { DMLAAppsHostTearDown(uid); if (it) { [gLAItems removeObjectForKey:uid]; DMLAChanged(@"an app's activity dismissed"); } return; }   // (its live view goes now: review 1.8.4 P2-L2)
    if (what == 1) { if (it && it.endedAt <= 0) { DMLAEnd(it, @"its app ended it"); DMLAChanged(nil); } return; }
    BOOL fresh = !it;
    if (fresh) { it = [DMLAItem new]; it.kind = kMSBDLAApp; it.uid = uid; }
    it.bundleID = bid; it.title = DMLAAppName(bid) ?: bid; it.rank = -relevance; it.endedAt = 0;
    if (fresh) DMLAUpsert(it, @"an app's activity"); else DMLAChanged(nil);
}
static void DMLAAppsHeard(id item, int what) {
    if (!item || !gLAAppsOn || ![item isKindOfClass:objc_getClass("SBActivityItem")]) return;
    id ident = ((id (*)(id, SEL))objc_msgSend)(item, sel_registerName("identifier"));
    id desc = ((id (*)(id, SEL))objc_msgSend)(item, sel_registerName("descriptor"));
    id bid = [desc isKindOfClass:objc_getClass("ACActivityDescriptor")] ? ((id (*)(id, SEL))objc_msgSend)(desc, sel_registerName("platterTargetBundleIdentifier")) : nil;
    double rel = ((double (*)(id, SEL))objc_msgSend)(item, sel_registerName("relevanceScore"));
    NSString *i = [ident isKindOfClass:[NSString class]] ? [ident copy] : nil, *b = [bid isKindOfClass:[NSString class]] ? [bid copy] : nil;
    dispatch_async(dispatch_get_main_queue(), ^{ DMLAAppsUse(i, b, isfinite(rel) ? rel : 0.0, what); });
}
// The Apps kind on or off (DMLAApplyPrefs): our observer added to SpringBoard's manager where the check passed, removed again when off.
static void DMLAAppsApply(BOOL on) {
    if (on == gLAAppsOn) return;
    if (on && !DMLAAppsCheck()) return;
    id mgr = DMLAAppsManager();
    if (!mgr) return;
    gLAAppsOn = on;
    if (on) {
        if (!gLAObserver) {
            gLAObserver = [DMLAActivityObserver new];
            Protocol *p = objc_getProtocol("SBActivityObserver");
            if (p) class_addProtocol([DMLAActivityObserver class], p);
        }
        ((void (*)(id, SEL, id))objc_msgSend)(mgr, sel_registerName("addObserver:"), gLAObserver);
        id items = ((id (*)(id, SEL))objc_msgSend)(mgr, sel_registerName("itemByActivityIdentifier"));
        NSUInteger n = 0;
        if ([items isKindOfClass:[NSDictionary class]]) for (id item in [(NSDictionary *)items allValues]) { DMLAAppsHeard(item, 0); n++; }
        DMLog([NSString stringWithFormat:@"[liveact] apps: observing SpringBoard's activities (%lu now)", (unsigned long)n]);
    } else {
        if (gLAObserver) ((void (*)(id, SEL, id))objc_msgSend)(mgr, sel_registerName("removeObserver:"), gLAObserver);
        DMLADropKind(kMSBDLAApp);
        DMLog(@"[liveact] apps: no longer observed");
    }
}
static void DMLAAppsOpen(NSString *uid) {
    DMLAItem *it = gLAItems[uid];
    if (it.bundleID.length && !it.fake) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMOpenApp(it.bundleID); });
}

// ---- the card's live view (hosting) ----
// The app's own Lock Screen view, as CoverSheet and the activity banner host it: ActivityUIServices' factory with the item's descriptor and Lock
// Screen metrics (our card's width, a height between 60 and 220 pt, the card's corner). Made only while its card is open; invalidated with it.
@interface DMLAHostDelegate : NSObject
@property (nonatomic, copy) NSString *uid;
@end
@implementation DMLAHostDelegate
- (void)activityHostViewController:(id)host requestsLaunchWithAction:(id)action { NSString *u = self.uid; dispatch_async(dispatch_get_main_queue(), ^{ DMCloseOverlay(); DMLAAppsOpen(u); }); }
- (void)activityHostViewController:(id)host didSetIdleTimerDisabled:(BOOL)disabled {}
- (void)activityHostViewControllerBackgroundTintColorDidChange:(id)host {}
- (void)activityHostViewControllerHostShouldCancelTouches:(id)host {}
- (void)activityHostViewControllerAudioCategoriesDisablingVolumeHUDDidChange:(id)host {}
@end
// One live view per activity while its card is open (review 1.8.4 M2): made at the card that first shows it, moved into every rebuild of that card,
// torn down when the card no longer has the activity or closes. The host is a child view controller of a controller of ours whose view is the
// slot it shows in (our menus' window has no controller of its own), and is told when it appears and goes.
@interface DMLAHostRecord : NSObject
@property (nonatomic, strong) UIViewController *host, *parent;
@property (nonatomic, strong) DMLAHostDelegate *delegate;
@property (nonatomic, strong) UIView *slot;
@property (nonatomic) BOOL appeared;
@end
@implementation DMLAHostRecord
@end
static NSMutableDictionary<NSString *, DMLAHostRecord *> *gLAHosts = nil;   // uid -> its live view, while its card is open
static int gLAHostVerdict = -1;
#if DEBUG
static BOOL gLAHostForced = NO;   // (tests on a debug build: la_host_try -- the live view tried where its rows check out, before its version is listed)
#endif
static BOOL DMLAAppsHostOK(void) {
    if (gLAHostVerdict >= 0) return gLAHostVerdict == 1;
    BOOL listed = DMLAAppsListedHere(YES);
#if DEBUG
    listed = listed || (gLAHostForced && [NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 17);
#endif
    if (!listed) { gLAHostVerdict = 0; return NO; }
    NSMutableArray<NSString *> *missing = [NSMutableArray array];
    BOOL ok = DMLATypesOK(kDMLAAppHostNeeds, sizeof kDMLAAppHostNeeds / sizeof kDMLAAppHostNeeds[0], missing);
    gLAHostVerdict = ok ? 1 : 0;
    DMLog([NSString stringWithFormat:@"[liveact] apps: the live view %@%@", ok ? @"checks out" : @"not as read: icon and name only",
        missing.count ? [@"; missing: " stringByAppendingString:[missing componentsJoinedByString:@", "]] : @""]);
    return ok;
}
static CGFloat DMLAAppsHostHeight(UIViewController *host) {   // (its own wish, kept between 60 and 220 pt; 160 without one)
    CGSize pref = host.preferredContentSize;
    return (isfinite(pref.height) && pref.height >= 1.0) ? MIN(220.0, MAX(60.0, pref.height)) : 160.0;
}
static UIView *DMLAAppsHostedView(NSString *uid, CGFloat width, CGFloat *height) {
    if (!DMLAAppsLive() || ![uid hasPrefix:@"app:"] || !DMLAAppsHostOK()) return nil;
    DMLAHostRecord *r = gLAHosts[uid];
    if (r) {   // (this card's view already: moved into the rebuilt section, at its size now)
        *height = DMLAAppsHostHeight(r.host);
        r.slot.frame = CGRectMake(0, 0, width, *height);
        return r.slot;
    }
    id mgr = DMLAAppsManager();
    id items = mgr ? ((id (*)(id, SEL))objc_msgSend)(mgr, sel_registerName("itemByActivityIdentifier")) : nil;
    id item = [items isKindOfClass:[NSDictionary class]] ? ((NSDictionary *)items)[[uid substringFromIndex:4]] : nil;
    id desc = [item isKindOfClass:objc_getClass("SBActivityItem")] ? ((id (*)(id, SEL))objc_msgSend)(item, sel_registerName("descriptor")) : nil;
    if (![desc isKindOfClass:objc_getClass("ACActivityDescriptor")]) return nil;
    Class dim = objc_getClass("ACUISSizeDimensionRequest"), itemReq = objc_getClass("ACUISActivityItemMetricsRequest"), req = objc_getClass("ACUISActivityMetricsRequest");
    id w = ((id (*)(id, SEL, double))objc_msgSend)((id)dim, sel_registerName("fixed:"), width);
    id h = ((id (*)(id, SEL, double, double))objc_msgSend)(((id (*)(id, SEL))objc_msgSend)((id)dim, sel_registerName("alloc")), sel_registerName("initWithMinimum:maximum:"), 60.0, 220.0);
    id im = (w && h) ? ((id (*)(id, SEL, id, id, double))objc_msgSend)(((id (*)(id, SEL))objc_msgSend)((id)itemReq, sel_registerName("alloc")), sel_registerName("initWithWidth:height:cornerRadius:"), w, h, 12.0) : nil;
    id metrics = im ? ((id (*)(id, SEL, id))objc_msgSend)(((id (*)(id, SEL))objc_msgSend)((id)req, sel_registerName("alloc")), sel_registerName("initWithLockScreenMetrics:"), im) : nil;
    id host = metrics ? ((id (*)(id, SEL, id, id))objc_msgSend)((id)objc_getClass("ACUISActivityHostViewControllerFactory"), sel_registerName("activityHostViewControllerWithDescriptor:metricsRequest:"), desc, metrics) : nil;
    if (![host isKindOfClass:[UIViewController class]]) return nil;
    DMLAHostDelegate *d = [DMLAHostDelegate new]; d.uid = uid;
    ((void (*)(id, SEL, id))objc_msgSend)(host, sel_registerName("setDelegate:"), d);
    r = [DMLAHostRecord new];
    r.host = host; r.delegate = d;
    r.slot = [UIView new]; r.slot.clipsToBounds = YES;
    r.parent = [UIViewController new]; r.parent.view = r.slot;
    *height = DMLAAppsHostHeight(host);
    r.slot.frame = CGRectMake(0, 0, width, *height);
    [r.parent addChildViewController:host];
    UIViewController *vc = host;
    vc.view.frame = r.slot.bounds; vc.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [r.slot addSubview:vc.view];
    [host didMoveToParentViewController:r.parent];
    if (!gLAHosts) gLAHosts = [NSMutableDictionary dictionary];
    gLAHosts[uid] = r;
    DMLog([NSString stringWithFormat:@"[liveact] apps: live view made for %@ (%.0f pt high)", DMLAShort(uid), *height]);
    return r.slot;
}
static void DMLAAppsHostsAppear(void) {   // (the live views now in a card on the screen: their appearance, once each)
    for (DMLAHostRecord *r in gLAHosts.allValues) {
        if (r.appeared || !r.slot.window) continue;
        [r.parent beginAppearanceTransition:YES animated:NO]; [r.parent endAppearanceTransition];
        r.appeared = YES;
    }
}
static void DMLAAppsHostTearDown(NSString *uid) {
    DMLAHostRecord *r = gLAHosts[uid];
    if (!r) return;
    if (r.appeared) [r.parent beginAppearanceTransition:NO animated:NO];
    [r.host willMoveToParentViewController:nil];
    [r.host.view removeFromSuperview];
    [r.host removeFromParentViewController];
    if (r.appeared) [r.parent endAppearanceTransition];
    ((void (*)(id, SEL))objc_msgSend)(r.host, sel_registerName("invalidate"));
    [gLAHosts removeObjectForKey:uid];
    DMLog([NSString stringWithFormat:@"[liveact] apps: the live view of %@ invalidated", DMLAShort(uid)]);
}
static void DMLAAppsHostsKeep(NSSet<NSString *> *uids) {   // (after a rebuild of the open card: those no section of it holds go)
    for (NSString *uid in gLAHosts.allKeys) if (![uids containsObject:uid]) DMLAAppsHostTearDown(uid);
}
static void DMLAAppsCardGone(void) {
    for (NSString *uid in gLAHosts.allKeys) DMLAAppsHostTearDown(uid);
}

#if DEBUG
// ---- the device step before any of it is turned on (plans/v184.md): read-only logs of the classes, methods and protocols this path and the
// timers and calls use, on the 17.5 and the A12Z (and 15.6.1 / 16.7.7 for MobileTimer and TelephonyUtilities) ----
// la_probe: no call into any of these classes -- only the runtime's lists of their methods with their types, and the protocols' method lists.
// la_probe_items (17+): also SpringBoard's manager as it is (+sharedInstance, -isActivitySupported, -itemByActivityIdentifier: each item's id as a
// short hash, its app, relevance and start) and, where our timer manager runs, each timer's state word (+[MTTimer descriptionForState:]).
static void DMLAAppsProbeClass(NSMutableString *out, const char *name, NSArray<NSString *> *words) {
    Class c = objc_getClass(name);
    if (!c) { [out appendFormat:@"\n  %s: not there", name]; return; }
    Dl_info info; const char *img = dladdr((__bridge void *)c, &info) && info.dli_fname ? strrchr(info.dli_fname, '/') : NULL;
    [out appendFormat:@"\n  %s : %s (%s)", name, class_getSuperclass(c) ? class_getName(class_getSuperclass(c)) : "-", img ? img + 1 : "?"];
    for (int meta = 1; meta >= 0; meta--) {
        unsigned n = 0;
        Method *ms = class_copyMethodList(meta ? object_getClass((id)c) : c, &n);
        NSMutableArray<NSString *> *lines = [NSMutableArray array];
        for (unsigned i = 0; i < n; i++) {
            NSString *s = NSStringFromSelector(method_getName(ms[i]));
            if (words) { BOOL hit = NO; for (NSString *w in words) if ([s rangeOfString:w options:NSCaseInsensitiveSearch].location != NSNotFound) { hit = YES; break; } if (!hit) continue; }
            [lines addObject:[NSString stringWithFormat:@"%c%@ %s", meta ? '+' : '-', s, method_getTypeEncoding(ms[i]) ?: "?"]];
        }
        free(ms);
        [lines sortUsingSelector:@selector(compare:)];
        for (NSString *l in lines) [out appendFormat:@"\n    %@", l];
    }
}
static void DMLAAppsProbeProtocol(NSMutableString *out, const char *name) {
    Protocol *p = objc_getProtocol(name);
    if (!p) { [out appendFormat:@"\n  protocol %s: not there", name]; return; }
    [out appendFormat:@"\n  protocol %s", name];
    for (int req = 1; req >= 0; req--) {
        unsigned n = 0;
        struct objc_method_description *d = protocol_copyMethodDescriptionList(p, req, YES, &n);
        for (unsigned i = 0; i < n; i++) [out appendFormat:@"\n    %@ -%s %s", req ? @"required" : @"optional", sel_getName(d[i].name), d[i].types ?: "?"];
        free(d);
    }
}
static void DMLAAppsProbeNeeds(NSMutableString *out, NSString *title, const DMLANeedRow *rows, size_t n) {
    NSMutableArray<NSString *> *missing = [NSMutableArray array];
    BOOL ok = DMLATypesOK(rows, n, missing);
    [out appendFormat:@"\n  %@: %@%@", title, ok ? @"every required row as read" : @"NOT as read", missing.count ? [@" -- " stringByAppendingString:[missing componentsJoinedByString:@", "]] : @""];
}
static BOOL DMLAAppsTrigger(NSString *cmd) {
    if ([cmd isEqualToString:@"la_probe"]) {
        NSOperatingSystemVersion v = [NSProcessInfo processInfo].operatingSystemVersion;
        NSMutableString *out = [NSMutableString stringWithFormat:@"[laprobe] iPadOS %ld.%ld.%ld (read-only: method lists and protocols, nothing called)", (long)v.majorVersion, (long)v.minorVersion, (long)v.patchVersion];
        static const char *const classes[] = { "SBActivityManager", "SBActivityItem", "SBActivityCoverSheetObserver", "SBActivityBannerObserver", "SBActivityViewController",
                                               "SBActivityBannerViewController", "SBLiveActivitySettings", "ACActivityDescriptor", "ACActivityContentUpdate", "ACActivityContent",
                                               "ACActivityCenter", "ACUISActivityHostViewControllerFactory", "ACUISActivityHostViewController", "ACUISActivityMetricsRequest",
                                               "ACUISActivityItemMetricsRequest", "ACUISSizeDimensionRequest", "ACUISSystemApertureMetricsRequest", "ACUISSystemApertureSceneHandle",
                                               "CSActivityManager", "CSListItemActivityProvider", "CSActivityItemViewController", "MTTimerManager", "MTTimer" };
        for (size_t i = 0; i < sizeof classes / sizeof classes[0]; i++) DMLAAppsProbeClass(out, classes[i], nil);
        NSArray *callWords = @[@"sharedInstance", @"currentCalls", @"disconnectCall", @"uniqueProxyIdentifier", @"isConnected", @"isOnHold", @"isIncoming",
                               @"callDuration", @"displayName", @"UplinkMuted", @"isVideo", @"provider", @"isEndpointOnCurrentDevice"];
        DMLAAppsProbeClass(out, "TUCallCenter", callWords);
        DMLAAppsProbeClass(out, "TUCall", callWords);
        DMLAAppsProbeClass(out, "TUCallProvider", @[@"bundleIdentifier"]);
        static const char *const protocols[] = { "SBActivityObserver", "SBActivityObservable", "ACUISActivityHostViewControllerDelegate", "SBActivityBannerViewControllerDelegate" };
        for (size_t i = 0; i < sizeof protocols / sizeof protocols[0]; i++) DMLAAppsProbeProtocol(out, protocols[i]);
        DMLAAppsProbeNeeds(out, @"timers (kDMLATimerNeeds)", kDMLATimerNeeds, sizeof kDMLATimerNeeds / sizeof kDMLATimerNeeds[0]);
        DMLAAppsProbeNeeds(out, @"calls (kDMLACallNeeds)", kDMLACallNeeds, sizeof kDMLACallNeeds / sizeof kDMLACallNeeds[0]);
        DMLAAppsProbeNeeds(out, @"apps' pills (kDMLAAppListNeeds)", kDMLAAppListNeeds, sizeof kDMLAAppListNeeds / sizeof kDMLAAppListNeeds[0]);
        DMLAAppsProbeNeeds(out, @"apps' live view (kDMLAAppHostNeeds)", kDMLAAppHostNeeds, sizeof kDMLAAppHostNeeds / sizeof kDMLAAppHostNeeds[0]);
        { NSMutableArray *m = [NSMutableArray array]; BOOL covers = DMLAAppsObserverCovers(objc_getProtocol("SBActivityObserver"), m);
          [out appendFormat:@"\n  our observer answers every required method: %@%@", covers ? @"yes" : @"NO", m.count ? [@" -- " stringByAppendingString:[m componentsJoinedByString:@", "]] : @""]; }
        DMLog(out);
        return YES;
    }
    if ([cmd isEqualToString:@"la_probe_items"]) {
        NSMutableString *out = [NSMutableString stringWithString:@"[laprobe] items:"];
        if (gLATimersOK && gLATimerMgr && DMLATypes(objc_getClass("MTTimer"), "descriptionForState:", "@24@0:8Q16", YES)) {
            Class tc = objc_getClass("MTTimer");
            [out appendString:@"\n  MTTimer states:"];
            for (unsigned long long s = 0; s <= 6; s++) {
                id d = ((id (*)(id, SEL, unsigned long long))objc_msgSend)((id)tc, sel_registerName("descriptionForState:"), s);
                [out appendFormat:@" %llu=%@", s, d ?: @"-"];
            }
        }
        if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 17 || DMProcessAge() < 30.0) { [out appendString:@"\n  (SpringBoard's activities: 17+, 30 s after the start)"]; DMLog(out); return YES; }
        NSMutableArray *missing = [NSMutableArray array];
        if (!DMLATypesOK(kDMLAAppListNeeds, sizeof kDMLAAppListNeeds / sizeof kDMLAAppListNeeds[0], missing)) { [out appendFormat:@"\n  not asked: %@", [missing componentsJoinedByString:@", "]]; DMLog(out); return YES; }
        id mgr = DMLAAppsManager();
        if (DMLATypes(object_getClass(mgr), "isActivitySupported", "B16@0:8", NO)) [out appendFormat:@"\n  isActivitySupported %d", ((BOOL (*)(id, SEL))objc_msgSend)(mgr, sel_registerName("isActivitySupported"))];
        id items = mgr ? ((id (*)(id, SEL))objc_msgSend)(mgr, sel_registerName("itemByActivityIdentifier")) : nil;
        [out appendFormat:@"\n  itemByActivityIdentifier: %@ with %lu item(s)", items ? NSStringFromClass([items class]) : @"nil", (unsigned long)([items isKindOfClass:[NSDictionary class]] ? [(NSDictionary *)items count] : 0)];
        if ([items isKindOfClass:[NSDictionary class]]) for (id item in [(NSDictionary *)items allValues]) {
            if (![item isKindOfClass:objc_getClass("SBActivityItem")]) { [out appendFormat:@"\n    (a %@, not an item: not asked)", NSStringFromClass([item class])]; continue; }
            id ident = ((id (*)(id, SEL))objc_msgSend)(item, sel_registerName("identifier"));
            id desc = ((id (*)(id, SEL))objc_msgSend)(item, sel_registerName("descriptor"));
            id bid = [desc isKindOfClass:objc_getClass("ACActivityDescriptor")] ? ((id (*)(id, SEL))objc_msgSend)(desc, sel_registerName("platterTargetBundleIdentifier")) : nil;
            double rel = ((double (*)(id, SEL))objc_msgSend)(item, sel_registerName("relevanceScore"));
            [out appendFormat:@"\n    %@ (%@) app %@ relevance %.3f descriptor %@", DMLAShort([ident description]), NSStringFromClass([item class]), bid ?: @"-", rel, desc ? NSStringFromClass([desc class]) : @"nil"];
        }
        DMLog(out);
        return YES;
    }
    if ([cmd isEqualToString:@"la_host_try"]) {   // (a debug build only, after la_probe showed the live view's rows and la_apps_try lists: the next card hosts the app's view)
        gLAHostForced = YES; gLAHostVerdict = -1;
        DMLog([NSString stringWithFormat:@"[liveact] apps: the live view will be tried in the next card (%@)", DMLAAppsHostOK() ? @"its rows check out" : @"its rows do NOT check out: not tried"]);
        return YES;
    }
    if ([cmd isEqualToString:@"la_apps_try"]) {   // (a debug build only, after la_probe showed every row: the listing on this iPad now, before its version is listed)
        gLAAppsForced = YES; gLAAppsVerdict = -1;
        DMLAAppsApply(NO); DMLAAppsApply(gLAOn && gLAKindOn[kMSBDLAApp]);
        DMLog([NSString stringWithFormat:@"[liveact] apps: tried on this build: %@", DMLAAppsLive() ? @"observing" : @"not on (see the check above)"]);
        return YES;
    }
    return NO;
}
#endif

// ==== END SECTION: LiveActivityApps ====

#if DEBUG
// ---- debug triggers (la_state, la_read, la_fake_call, la_fake_timer_<s>, la_fake_np_<0|1|2>, la_fake_app_<bundle>, la_fake_end_<uid>,
// la_fake_clear, la_open_<n>, la_open_plus, la_close, la_keep_<s>; la_probe, la_probe_items: LiveActivityApps.h) ----
static BOOL DMLATrigger(NSString *cmd) {
    if ([cmd isEqualToString:@"la_state"]) {
        NSMutableString *s = [NSMutableString stringWithFormat:@"[liveact] state: %@, kinds call %d timer %d np %d apps %d (apps path %d); timers %d (allowed %d), calls %d (heard %d), MediaRemote %d (seek allowed %d); items:",
                              gLAOn ? @"on" : @"off", gLAKindOn[0], gLAKindOn[1], gLAKindOn[2], gLAKindOn[3], DMLAAppsLive(), gLATimersOK, DMLATimersAllowed(), gLACallsOK, gLACallsHeard, gLAMR.ok, DMLASeekAllowed()];
        for (DMLAItem *it in DMLAShownItems()) [s appendFormat:@" [kind %d %@%@ \"%@\"]", it.kind, DMLAShort(it.uid), it.endedAt > 0 ? @" ended" : @"", DMLAPillText(it)];
        for (UIView *fg in gCopies.allObjects) {
            if (!fg.window || fg.window.hidden) continue;
            [s appendFormat:@"\n  copy %p in %@:", fg, NSStringFromClass([fg.window class])];
            for (DMLAPill *p in (NSArray *)objc_getAssociatedObject(fg, kLAPillsKey))
                if (!p.hidden) [s appendFormat:@" {%@ x %.1f..%.1f y %.1f h %.1f \"%@\"%@}", [p.uid isEqualToString:@"+"] ? @"+N" : DMLAShort(p.uid), p.frame.origin.x, CGRectGetMaxX(p.frame), p.frame.origin.y, p.frame.size.height, p.label.hidden ? @"" : p.label.text, p.lit ? @" lit" : @""];
        }
        if (gLACard) [s appendFormat:@"\n  card %@ in %@", NSStringFromCGRect(gLACard.frame), NSStringFromClass([gLACard.window class])];
        DMLog(s);
        return YES;
    }
    if ([cmd isEqualToString:@"la_read"]) { DMLAStartSources(); return YES; }
    if ([cmd isEqualToString:@"la_timers_try"]) { gLATimersForced = YES; DMLAStartSources(); DMLog([NSString stringWithFormat:@"[liveact] timers: tried on this build (%@)", gLATimersOK ? @"reading" : @"not all there: see above"]); return YES; }
    if ([cmd isEqualToString:@"la_seek_try"]) { gLASeekForced = YES; DMLAChanged(@"seek tried"); DMLog(@"[liveact] Now Playing: the scrubber seeks on this build (the next card)"); return YES; }
    if ([cmd hasPrefix:@"la_keep_"]) { gLAKeep = MAX(2.0, [[cmd substringFromIndex:8] doubleValue]); DMLog([NSString stringWithFormat:@"[liveact] ended ones stay %.0f s", gLAKeep]); return YES; }
    if ([cmd isEqualToString:@"la_fake_call"]) {
        DMLAItem *it = [DMLAItem new]; it.kind = kMSBDLACall; it.uid = @"fake:call"; it.fake = YES; it.connected = YES; it.onThisDevice = YES; it.callStart = CACurrentMediaTime() - 61;
        it.title = @"Test Caller"; it.subtitle = @"FaceTime"; it.bundleID = @"com.apple.facetime"; it.rank = CACurrentMediaTime();
        DMLAUpsert(it, @"test"); return YES;
    }
    if ([cmd hasPrefix:@"la_fake_timer_"]) {
        double secs = MAX(1.0, [[cmd substringFromIndex:14] doubleValue]);
        DMLAItem *it = [DMLAItem new]; it.kind = kMSBDLATimer; it.uid = [NSString stringWithFormat:@"fake:timer%.0f", secs]; it.fake = YES; it.current = YES;
        it.timerState = kMSBDLATimerRunning; it.fireAt = CACurrentMediaTime() + secs; it.rank = secs; it.title = @"Timer"; it.bundleID = @"com.apple.mobiletimer";
        DMLAUpsert(it, @"test"); return YES;
    }
    if ([cmd hasPrefix:@"la_fake_np_"]) { gLAFakeNP = [[cmd substringFromIndex:11] intValue]; if (!gLAFakeNP) [gLAItems removeObjectForKey:@"np"]; DMLANowPlayingRead(); DMLAChanged(@"fake Now Playing"); return YES; }
    if ([cmd hasPrefix:@"la_fake_app_"]) {
        NSString *bid = [cmd substringFromIndex:12];
        DMLAItem *it = [DMLAItem new]; it.kind = kMSBDLAApp; it.uid = [@"fake:app:" stringByAppendingString:bid]; it.fake = YES; it.bundleID = bid;
        it.title = DMLAAppName(bid) ?: bid; it.rank = -0.5;
        DMLAUpsert(it, @"test"); return YES;
    }
    if ([cmd hasPrefix:@"la_fake_end_"]) {
        NSString *uid = [cmd substringFromIndex:12];
        DMLAItem *it = gLAItems[uid] ?: gLAItems[[@"fake:" stringByAppendingString:uid]];
        if (it.kind == kMSBDLATimer) it.timerState = kMSBDLATimerRinging;
        DMLAEnd(it, @"test"); DMLAChanged(@"fake end"); return YES;
    }
    if ([cmd isEqualToString:@"la_fake_clear"]) {
        for (DMLAItem *it in [gLAItems.allValues copy]) if (it.fake) [gLAItems removeObjectForKey:it.uid];
        gLAFakeNP = 0; DMLANowPlayingRead(); DMLAChanged(@"fakes cleared"); return YES;
    }
    if ([cmd hasPrefix:@"la_open_"]) {
        NSString *which = [cmd substringFromIndex:8];
        for (UIView *fg in gCopies.allObjects) {
            if (!fg.window || fg.window.hidden || fg.bounds.size.width < 300.0) continue;
            NSArray<DMLAPill *> *shown = [[(NSArray *)objc_getAssociatedObject(fg, kLAPillsKey) filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(DMLAPill *p, id b) { return !p.hidden; }]]
                                          sortedArrayUsingComparator:^NSComparisonResult(DMLAPill *a, DMLAPill *b) { return [@(DMBarLead(fg, DMBarRTL(fg), a.frame)) compare:@(DMBarLead(fg, DMBarRTL(fg), b.frame))]; }];
            DMLAPill *p = nil;
            if ([which isEqualToString:@"plus"]) { for (DMLAPill *q in shown) if ([q.uid isEqualToString:@"+"]) p = q; }
            else { int i = which.intValue; if (i >= 0 && (NSUInteger)i < shown.count) p = shown[i]; }
            if (p) { DMLAOpenCard(p); return YES; }
        }
        DMLog(@"[liveact] la_open_: no such pill on a bar that shows");
        return YES;
    }
    if ([cmd isEqualToString:@"la_close"]) { if (gLACard) DMCloseOverlay(); return YES; }
    return DMLAAppsTrigger(cmd);
}
#endif

// ==== END SECTION: LiveActivities ====

// ==== SECTION: About ====
// ===== About This iPad panel (macOS style) ===================================
static id DMMG(NSString *key) {
    static CFTypeRef (*fn)(CFStringRef) = NULL;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        void *h = dlopen("/usr/lib/libMobileGestalt.dylib", RTLD_LAZY);
        if (h) fn = (CFTypeRef (*)(CFStringRef))dlsym(h, "MGCopyAnswer");
    });
    if (!fn) return nil;
    CFTypeRef v = fn((__bridge CFStringRef)key);
    return v ? CFBridgingRelease(v) : nil;
}

static NSString *DMPackageVersion(NSString *package) { return MSBDPackageVersion(package); }   // (dpkg's status file: read once per change, CrashExplain.h)

static NSString *DMChipName(void) {
    switch ([DMMG(@"ChipID") intValue]) {      // 0x8103 = 33027; the iPads that run iPadOS 15/16 (the iPad 2 cross-test showed "Apple silicon" for its A9X)
        case 0x7000: return @"Apple A8";
        case 0x7001: return @"Apple A8X";
        case 0x8000: case 0x8003: return @"Apple A9";
        case 0x8001: return @"Apple A9X";
        case 0x8010: return @"Apple A10 Fusion";
        case 0x8011: return @"Apple A10X Fusion";
        case 0x8015: return @"Apple A11 Bionic";
        case 0x8020: return @"Apple A12 Bionic";
        case 0x8027: {   // the same chip ID for A12X and A12Z: the 2020 iPad Pros (iPad8,9-12) have the A12Z
            struct utsname u; uname(&u); NSString *m = @(u.machine);
            return [m hasPrefix:@"iPad8,"] && [[m substringFromIndex:6] intValue] >= 9 ? @"Apple A12Z Bionic" : @"Apple A12X Bionic";
        }
        case 0x8030: return @"Apple A13 Bionic";
        case 0x8101: return @"Apple A14 Bionic";
        case 0x8110: return @"Apple A15 Bionic";
        case 0x8103: return @"Apple M1";
        case 0x8112: return @"Apple M2";
        default:     return @"Apple silicon";
    }
}

// Whether this iPad has a Home button, by its model (the machine ID), so by the hardware: a home-gesture setup (TrollPad's) makes a Home button iPad
// behave like a Face ID one, and such tweaks can change MobileGestalt's answers too (HomeButtonType is only logged beside it). With a Home button:
// every iPad up to iPad7,x (the iPad 2 here is iPad6,4, the 17.5 iPad iPad7,1), iPad11,x (mini 5, Air 3, the 8th generation) and iPad12,x (the 9th
// generation); none on all the others (iPad8,x and later Pros, Air 4 on, mini 6 on, the 10th generation on). Not an iPad: no.
static BOOL DMHardwareHasHomeButton(void) {
    struct utsname u; uname(&u);
    NSString *m = @(u.machine);
    if (![m hasPrefix:@"iPad"]) return NO;
    int family = [[m substringFromIndex:4] intValue];
    return family > 0 && (family <= 7 || family == 11 || family == 12);
}

static NSString *DMMemoryString(void) {
    uint64_t bytes = 0; size_t len = sizeof(bytes);
    if (sysctlbyname("hw.memsize", &bytes, &len, NULL, 0) != 0) return nil;
    double gib = bytes / 1073741824.0;
    int sizes[] = {2, 3, 4, 6, 8, 12, 16, 32};   // marketed RAM sizes; the OS reports slightly less
    for (unsigned i = 0; i < sizeof(sizes) / sizeof(sizes[0]); i++) if (gib <= sizes[i] * 1.0 && gib > sizes[i] * 0.9) return [NSString stringWithFormat:@"%d GB", sizes[i]];
    return [NSString stringWithFormat:@"%.0f GB", gib];
}

static NSString *DMStorageString(void) {
    NSDictionary *usage = DMMG(@"DiskUsage");
    double total = [usage[@"TotalDiskCapacity"] doubleValue] / 1e9;
    double avail = [usage[@"AmountDataAvailable"] doubleValue] / 1e9;
    if (total <= 0) return nil;
    double marketed[] = {32, 64, 128, 256, 512, 1000, 2000};
    double best = marketed[0];
    for (unsigned i = 0; i < sizeof(marketed) / sizeof(marketed[0]); i++)
        if (fabs(log(marketed[i] / total)) < fabs(log(best / total))) best = marketed[i];
    NSString *cap = best >= 1000 ? [NSString stringWithFormat:@"%.0f TB", best / 1000.0]
                                 : [NSString stringWithFormat:@"%.0f GB", best];
    return avail > 0 ? [NSString stringWithFormat:@"%@ (%.0f GB available)", cap, avail] : cap;
}

// The screen's size in inches as Settings > General > About names it ("11", "10.9"), from its pixels (264 ppi; 326 on an iPad mini), or nil.
static NSString *DMScreenInches(NSString *name) {
    CGSize px = [UIScreen mainScreen].nativeBounds.size;
    double ppi = [name localizedCaseInsensitiveContainsString:@"mini"] ? 326.0 : 264.0;
    double inches = hypot(px.width, px.height) / ppi;
    if (inches < 5.0) return nil;
    double rounded = round(inches);
    return fabs(inches - rounded) < 0.06 ? [NSString stringWithFormat:@"%.0f", rounded] : [NSString stringWithFormat:@"%.1f", inches];
}
// "11-inch (2388 x 1668)": the screen's size in inches and its resolution (no longer shown in About: the model already carries the size).
__attribute__((unused)) static NSString *DMDisplayString(void) {
    CGSize px = [UIScreen mainScreen].nativeBounds.size;
    NSString *size = DMScreenInches(DMMG(@"marketing-name"));
    return size ? [NSString stringWithFormat:@"%@-inch (%.0f × %.0f)", size, MAX(px.width, px.height), MIN(px.width, px.height)] : nil;
}
static NSString *DMUptimeString(void) {
    struct timeval boot; size_t len = sizeof(boot);
    if (sysctlbyname("kern.boottime", &boot, &len, NULL, 0) != 0) return nil;
    long secs = (long)(time(NULL) - boot.tv_sec);
    long d = secs / 86400, h = (secs % 86400) / 3600, m = (secs % 3600) / 60;
    if (d > 0) return [NSString stringWithFormat:@"%ld day%@, %ld hour%@", d, d == 1 ? @"" : @"s", h, h == 1 ? @"" : @"s"];
    if (h > 0) return [NSString stringWithFormat:@"%ld hour%@, %ld min", h, h == 1 ? @"" : @"s", m];
    return [NSString stringWithFormat:@"%ld min", m];
}

// The jailbreak this iPad runs, from the marker it leaves in its root (JailbreakInfo.h, 1.4.3 S-4): About This iPad > Jailbreak and the Shut Down
// question. Read once (the jailbreak cannot change without a restart). Debug: /tmp/msb-about-jb holds a root to look in instead of the iPad's own
// (read again each time, so a test can switch between fake markers).
static NSString *DMJBAppVersion(NSString *bundleID) {   // (installed apps only: LaunchServices hands out a proxy for any identifier)
    Class proxyClass = objc_getClass("LSApplicationProxy");
    SEL sel = NSSelectorFromString(@"applicationProxyForIdentifier:");
    id proxy = [proxyClass respondsToSelector:sel] ? ((id (*)(id, SEL, id))objc_msgSend)(proxyClass, sel, bundleID) : nil;
    SEL inst = NSSelectorFromString(@"isInstalled");
    if (!proxy || ![proxy respondsToSelector:inst] || !((BOOL (*)(id, SEL))objc_msgSend)(proxy, inst)) return nil;
    id v = DMCall(proxy, @"shortVersionString");
    return [v isKindOfClass:[NSString class]] ? v : nil;
}
static MSBDJailbreak DMJailbreakInfo(void) {
    static MSBDJailbreak jb; static BOOL done = NO;
    NSString *root = @"";
#if DEBUG
    NSString *fake = [[NSString stringWithContentsOfFile:@"/tmp/msb-about-jb" encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (fake.length) { root = fake; done = NO; }
#endif
    if (done) return jb;
    done = YES;
    jb = MSBDJailbreakAt(root, root.length ? nil : ^NSString *(NSString *bid) { return DMJBAppVersion(bid); });
    DMLog([NSString stringWithFormat:@"[about] jailbreak%@: %@ -- Shut Down says \"%@\"", root.length ? [NSString stringWithFormat:@" (test root %@)", root] : @"", MSBDJailbreakTitle(jb), MSBDJailbreakAfterRestart(jb)]);
    return jb;
}
static NSString *DMJailbreakTitle(void) { return MSBDJailbreakTitle(DMJailbreakInfo()); }
static NSString *DMJailbreakAfterRestart(void) { return MSBDJailbreakAfterRestart(DMJailbreakInfo()); }

// Hypervisor: iPadOS ships no Hypervisor.framework of its own (not on iOS 15 or 16), but VirtualMac brings one (taken from macOS) and a jailbreak can
// place one in the usual framework folders; any of those counts. Whether the chip and kernel can actually run virtual machines is the kernel's own
// answer, kern.hv_support (1 on M1/M2 iPads up to iPadOS 16.3.1; Apple took the hypervisor out of the kernel in 16.4). Debug: /tmp/msb-about-hv = "11",
// "10" or "00" forces framework/capable for testing the layout on an iPad without them.
#if DEBUG
static NSString *DMAboutHVOverride(void) { NSString *o = [NSString stringWithContentsOfFile:@"/tmp/msb-about-hv" encoding:NSUTF8StringEncoding error:nil]; return o.length >= 2 ? o : nil; }
#else
static NSString *DMAboutHVOverride(void) { return nil; }
#endif
static BOOL DMHypervisorFrameworkPresent(void) {
    NSString *o = DMAboutHVOverride(); if (o) return [o characterAtIndex:0] == '1';
    for (NSString *p in @[@"/System/Library/Frameworks/Hypervisor.framework", @"/System/Library/PrivateFrameworks/Hypervisor.framework",
                          @"/var/jb/System/Library/Frameworks/Hypervisor.framework", @"/var/jb/Library/Frameworks/Hypervisor.framework",
                          @"/var/jb/Applications/VirtualMac.app/Frameworks/Hypervisor.framework", @"/var/root/VirtualMac/payload/Frameworks/Hypervisor.framework"])
        if (access(p.UTF8String, F_OK) == 0) return YES;
    return NO;
}
static BOOL DMHypervisorCapable(void) {
    NSString *o = DMAboutHVOverride(); if (o) return [o characterAtIndex:1] == '1';
    return MSBDHypervisorCapable();   // (common/Hypervisor.h: kern.hv_support, the same rule as Settings' Hide in Virtual Mac row)
}
@interface DMAboutLinks : NSObject <UITextViewDelegate>
@end
@implementation DMAboutLinks
- (BOOL)textView:(UITextView *)textView shouldInteractWithURL:(NSURL *)URL inRange:(NSRange)characterRange interaction:(UITextItemInteraction)interaction {
    DMCloseOverlay();
    DMOpenURL(URL.absoluteString, [@"about link " stringByAppendingString:URL.absoluteString]);
    return NO;
}
@end
static DMAboutLinks *gAboutLinks;
// The fine print under the first section when the chip can run virtual machines (smaller than a footer, links to the official pages).
static NSAttributedString *DMAboutVirtualizationNote(void) {
    if (!DMHypervisorFrameworkPresent() || !DMHypervisorCapable()) return nil;
    NSString *text = @"This iPad can run virtual machines with UTM, and macOS itself with VirtualMac.";
    NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new]; ps.alignment = NSTextAlignmentCenter;   // (centered, like the two lines above it)
    NSMutableAttributedString *a = [[NSMutableAttributedString alloc] initWithString:text attributes:@{
        NSFontAttributeName: [UIFont systemFontOfSize:11.0], NSForegroundColorAttributeName: [UIColor secondaryLabelColor], NSParagraphStyleAttributeName: ps}];
    NSDictionary<NSString *, NSString *> *links = @{@"UTM": @"https://getutm.app", @"VirtualMac": @"https://github.com/nfzerox/VirtualMacOniPad"};
    for (NSString *name in links) {
        NSRange at = [text rangeOfString:name];
        if (at.location != NSNotFound) [a addAttribute:NSLinkAttributeName value:[NSURL URLWithString:links[name]] range:at];   // (a sentence that writes the name otherwise: no link, never an exception)
    }
    return a;
}
// Each entry is @[label, value]; entries with no value are left out. Labels as macOS writes its own ("Serial number"); the model is the window's
// name and second line, as on a Mac (1.8.1 item 6: no Model row).
static NSArray *DMAboutHardwareRows(void) {
    NSString *product = DMMG(@"ProductVersion"), *build = DMMG(@"BuildVersion");
    NSMutableArray *rows = [NSMutableArray array];
    struct { NSString *label; NSString *value; } items[] = {
        {@"Chip",          [NSString stringWithFormat:@"%@ (%d-core CPU)", DMChipName(), (int)[[NSProcessInfo processInfo] processorCount]]},
        {@"Memory",        DMMemoryString()},
        {@"Storage",       DMStorageString()},
        {@"Serial number", MSBDShotSerial(DMMG(@"SerialNumber"))},
        {@"iPadOS",        product ? [NSString stringWithFormat:@"%@%@", product, build ? [NSString stringWithFormat:@" (%@)", build] : @""] : nil},
    };
    for (unsigned i = 0; i < sizeof(items) / sizeof(items[0]); i++)
        if (items[i].value.length) [rows addObject:@[items[i].label, items[i].value]];
    // Requirement (2026-09-24): at the bottom of the first section, whether the Hypervisor framework is there and whether this chip can run virtual machines.
    BOOL framework = DMHypervisorFrameworkPresent();
    // Requirement (later the same day): these two lines are centered like the device name header (a third element "center" marks such a row).
    [rows addObject:@[@"Hypervisor framework", framework ? @"Yes" : @"No", @"center"]];
    if (framework) [rows addObject:@[@"Virtualization capability", DMHypervisorCapable() ? [@"Yes - " stringByAppendingString:DMChipName()] : @"No - Chip not capable", @"center"]];
    return rows;
}

static NSArray *DMAboutJailbreakRows(void) {
    NSArray *dylibs = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:@"/var/jb/Library/MobileSubstrate/DynamicLibraries" error:nil];
    NSUInteger tweaks = 0;
    for (NSString *f in dylibs) if ([f hasSuffix:@".dylib"]) tweaks++;
    NSString *ellekit = DMPackageVersion(@"ellekit"), *sileo = DMPackageVersion(@"org.coolstar.sileo");   // (the dpkg package name, not the app's bundle id)
    struct utsname u; uname(&u);
    NSMutableArray *rows = [NSMutableArray array];
    struct { NSString *label; NSString *value; } items[] = {
        {@"Jailbreak",       DMJailbreakTitle()},
        {@"Type",            @"Rootless"},
        {@"Injection",       ellekit ? [@"ElleKit " stringByAppendingString:ellekit] : @"ElleKit"},
        {@"Package manager", sileo ? [@"Sileo " stringByAppendingString:sileo] : nil},
        {@"Tweaks",          tweaks ? [NSString stringWithFormat:@"%lu installed", (unsigned long)tweaks] : nil},
        {@"Kernel",          [NSString stringWithFormat:@"Darwin %s", u.release]},
        {@"Uptime",          DMUptimeString()},
    };
    for (unsigned i = 0; i < sizeof(items) / sizeof(items[0]); i++)
        if (items[i].value.length) [rows addObject:@[items[i].label, items[i].value]];
    return rows;
}

static const CGFloat kAboutW = 460.0, kAboutLabelW = 175.0, kAboutRowH = 25.0, kAboutFooterH = 48.0;

// Shared layout for "About" style panels: an icon, a title and subtitle, then one or more
// tables of label/value rows, and a footer with Done (+ an optional second button).
// sections: array of @{@"header": NSString (optional), @"rows": NSArray of @[label, value]}.
static void DMShowInfoPanel(UIView *host, UIView *icon, NSString *title, NSString *subtitle,
                            NSArray *sections, NSString *secondTitle, dispatch_block_t secondAction) {
    UIControl *o = DMMakeOverlay(host, 0.30);
    // Tapping outside just closes it (nothing destructive here).
    [o addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMCloseOverlay(); }]
        forControlEvents:UIControlEventTouchUpInside];

    UIVisualEffectView *box = DMMakeBlur(14.0);
    UIScrollView *scroll = [UIScrollView new];
    [box.contentView addSubview:scroll];

    // --- header: icon, title, subtitle ---
    __block CGFloat y = 26.0;
    CGSize iconSize = icon.frame.size;
    icon.frame = CGRectMake((kAboutW - iconSize.width) / 2.0, y, iconSize.width, iconSize.height);
    [scroll addSubview:icon];
    y += iconSize.height + 12.0;

    UILabel *t = [UILabel new];
    t.text = title;
    t.accessibilityTraits = UIAccessibilityTraitHeader;   // (1.3.7, audit M-3)
    t.font = [UIFont systemFontOfSize:26.0 weight:UIFontWeightSemibold];
    t.textColor = [UIColor labelColor];
    t.textAlignment = NSTextAlignmentCenter;
    t.adjustsFontSizeToFitWidth = YES;
    t.minimumScaleFactor = 0.6;
    t.frame = CGRectMake(20.0, y, kAboutW - 40.0, 32.0);
    [scroll addSubview:t];
    y += 32.0;
    if (subtitle.length) {
        UILabel *st = [UILabel new];
        st.text = subtitle;
        st.font = [UIFont systemFontOfSize:14.0];
        st.textColor = [UIColor secondaryLabelColor];
        st.textAlignment = NSTextAlignmentCenter;
        st.frame = CGRectMake(20.0, y, kAboutW - 40.0, 20.0);
        [scroll addSubview:st];
        y += 20.0;
    }
    y += 16.0;

    // --- two-column tables: right-aligned labels, left-aligned values ---
    void (^addRows)(NSArray *) = ^(NSArray *rows) {
        BOOL centeredBefore = NO;
        for (NSArray *pair in rows) {
            if (pair.count > 2 && [pair[2] isEqual:@"center"]) {   // one centered line: the label (like the table's labels), then the value
                if (!centeredBefore) y += 4.0;
                centeredBefore = YES;
                NSMutableAttributedString *line = [[NSMutableAttributedString alloc] initWithString:pair[0] attributes:@{
                    NSFontAttributeName: [UIFont systemFontOfSize:13.0 weight:UIFontWeightSemibold], NSForegroundColorAttributeName: [UIColor secondaryLabelColor]}];
                [line appendAttributedString:[[NSAttributedString alloc] initWithString:[@"  " stringByAppendingString:pair[1]] attributes:@{
                    NSFontAttributeName: [UIFont systemFontOfSize:13.0], NSForegroundColorAttributeName: [UIColor labelColor]}]];
                UILabel *c = [UILabel new];
                c.attributedText = line;
                c.textAlignment = NSTextAlignmentCenter;
                c.adjustsFontSizeToFitWidth = YES;
                c.minimumScaleFactor = 0.8;
                c.frame = CGRectMake(20.0, y, kAboutW - 40.0, kAboutRowH);
                [scroll addSubview:c];
                y += kAboutRowH;
                continue;
            }
            UILabel *l = [UILabel new];
            l.text = pair[0];
            l.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightSemibold];
            l.textColor = [UIColor secondaryLabelColor];
            l.textAlignment = NSTextAlignmentRight;
            l.frame = CGRectMake(0, y, kAboutLabelW, kAboutRowH);
            UILabel *v = [UILabel new];
            v.text = pair[1];
            v.font = [UIFont systemFontOfSize:13.0];
            v.textColor = [UIColor labelColor];
            v.adjustsFontSizeToFitWidth = YES;
            v.minimumScaleFactor = 0.8;
            v.frame = CGRectMake(kAboutLabelW + 12.0, y, kAboutW - kAboutLabelW - 12.0 - 20.0, kAboutRowH);
            l.accessibilityValue = pair[1]; v.isAccessibilityElement = NO;   // (one element per row, "Chip, A12Z": 1.3.7, audit M-3)
            [scroll addSubview:l];
            [scroll addSubview:v];
            y += kAboutRowH;
        }
    };
    NSUInteger index = 0;
    for (NSDictionary *section in sections) {
        NSArray *rows = section[@"rows"];
        if (rows.count) {
            if (index > 0) {
                y += 12.0;
                UIView *line = [[UIView alloc] initWithFrame:CGRectMake(24.0, y, kAboutW - 48.0, 0.5)];
                line.backgroundColor = [UIColor separatorColor];
                [scroll addSubview:line];
                y += 14.0;
                NSString *header = section[@"header"];
                if (header.length) {
                    UILabel *h = [UILabel new];
                    h.text = header;
                    h.font = [UIFont systemFontOfSize:11.0 weight:UIFontWeightSemibold];
                    h.textColor = [UIColor tertiaryLabelColor];
                    h.textAlignment = NSTextAlignmentCenter;
                    h.frame = CGRectMake(0, y, kAboutW, 16.0);
                    [scroll addSubview:h];
                    y += 16.0 + 6.0;
                }
            }
            addRows(rows);
            NSAttributedString *note = section[@"note"];
            if (note.length) {   // small print under the rows, with tappable links
                if (!gAboutLinks) gAboutLinks = [DMAboutLinks new];
                UITextView *tv = [UITextView new];
                tv.editable = NO; tv.scrollEnabled = NO; tv.backgroundColor = [UIColor clearColor];
                tv.textContainerInset = UIEdgeInsetsZero; tv.textContainer.lineFragmentPadding = 0;
                tv.attributedText = note; tv.delegate = gAboutLinks;
                tv.linkTextAttributes = @{NSForegroundColorAttributeName: [UIColor systemBlueColor]};
                NSParagraphStyle *nps = [note attribute:NSParagraphStyleAttributeName atIndex:0 effectiveRange:NULL];
                BOOL centered = nps.alignment == NSTextAlignmentCenter;   // (centered notes span the panel; others sit under the values column)
                CGFloat nx = centered ? 40.0 : kAboutLabelW + 12.0, nw = centered ? kAboutW - 80.0 : kAboutW - kAboutLabelW - 12.0 - 20.0;
                CGSize fit = [tv sizeThatFits:CGSizeMake(nw, CGFLOAT_MAX)];
                y += 6.0;
                tv.frame = CGRectMake(nx, y, nw, ceil(fit.height));
                [scroll addSubview:tv];
                y += ceil(fit.height);
            }
        }
        index++;
    }
    y += 18.0;

    // --- size: scroll if the screen is short (portrait iPad is tall, landscape is not) ---
    CGFloat maxBody = MAX(200.0, DMMenuHostHeight(host) - 80.0 - kAboutFooterH);
    CGFloat bodyH = MIN(y, maxBody);
    scroll.frame = CGRectMake(0, 0, kAboutW, bodyH);
    scroll.contentSize = CGSizeMake(kAboutW, y);
    scroll.showsVerticalScrollIndicator = y > maxBody;

    // --- footer ---
    CGFloat H = bodyH + kAboutFooterH;
    box.frame = CGRectMake(0, 0, kAboutW, H);
    box.center = CGPointMake(CGRectGetMidX(o.bounds), CGRectGetMidY(o.bounds));
    box.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin |
                           UIViewAutoresizingFlexibleTopMargin  | UIViewAutoresizingFlexibleBottomMargin;

    UIView *hLine = [[UIView alloc] initWithFrame:CGRectMake(0, bodyH, kAboutW, 0.5)];
    hLine.backgroundColor = [UIColor separatorColor];
    [box.contentView addSubview:hLine];
    if (secondTitle.length && secondAction) {
        UIView *vLine = [[UIView alloc] initWithFrame:CGRectMake(kAboutW / 2.0, bodyH, 0.5, kAboutFooterH)];
        vLine.backgroundColor = [UIColor separatorColor];
        [box.contentView addSubview:vLine];
        [box.contentView addSubview:DMDialogButton(@"Done", NO, [UIColor systemBlueColor],
            CGRectMake(0, bodyH, kAboutW / 2.0, kAboutFooterH), ^{ DMCloseOverlay(); })];
        [box.contentView addSubview:DMDialogButton(secondTitle, YES, [UIColor systemBlueColor],
            CGRectMake(kAboutW / 2.0, bodyH, kAboutW / 2.0, kAboutFooterH), ^{ DMCloseThen(secondAction)(); })];
    } else {
        [box.contentView addSubview:DMDialogButton(@"Done", YES, [UIColor systemBlueColor],
            CGRectMake(0, bodyH, kAboutW, kAboutFooterH), ^{ DMCloseOverlay(); })];
    }

    [o addSubview:box];
    box.alpha = 0.0;
    [UIView animateWithDuration:0.12 animations:^{ box.alpha = 1.0; }];
}

// ---- About This iPad: macOS's About This Mac (1.8.1 item 6) ----
// A window like macOS 27's About This Mac, in its size, type sizes and colours (AboutWindow.h has the numbers and where they come from): the red
// light closes it (a tap outside or Esc too, as every panel of ours), the iPad drawn big at the top, the name and the second line, the rows in
// macOS's two columns, then More Info… (Settings > General > About). The screen is not dimmed under it (macOS does not); the window has a window's
// shadow. A window taller than the screen scrolls under its lights. About <App> keeps the panel above (DMShowInfoPanel).
#include "../common/AboutWindow.h"   // (the numbers: plain C, Mac test tools/test-aboutwindow.sh)
static UIColor *DMAboutColor(MSBDAboutRGBA light, MSBDAboutRGBA dark) {
    return [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *t) {
        MSBDAboutRGBA c = t.userInterfaceStyle == UIUserInterfaceStyleDark ? dark : light;
        return [UIColor colorWithRed:c.r green:c.g blue:c.b alpha:c.a];
    }];
}
#define DMAboutCol(field) DMAboutColor(kMSBDAboutLight.field, kMSBDAboutDark.field)
// The window's name and second line from the model's name, as macOS names a Mac ("MacBook Air" over "M2, 2022"): "iPad Pro (11-inch) (3rd
// generation)" -> "iPad Pro" over "11-inch, 3rd generation". A name without the screen's size gets it first ("iPad Air (5th generation)" ->
// "10.9-inch, 5th generation"), as the Model row did before.
static void DMAboutNames(NSString **title, NSString **subtitle) {
    NSString *marketing = DMMG(@"marketing-name") ?: @"iPad";
    NSString *t = marketing, *s = nil;
    NSRange paren = [marketing rangeOfString:@" ("];
    if (paren.location != NSNotFound) {
        t = [marketing substringToIndex:paren.location];
        s = [[marketing substringFromIndex:paren.location + 2] stringByReplacingOccurrencesOfString:@") (" withString:@", "];
        if ([s hasSuffix:@")"]) s = [s substringToIndex:s.length - 1];
    }
    NSString *inches = [marketing containsString:@"-inch"] ? nil : DMScreenInches(marketing);
    if (inches) s = s.length ? [NSString stringWithFormat:@"%@-inch, %@", inches, s] : [inches stringByAppendingString:@"-inch"];
    *title = t; *subtitle = s;
}
// Whether one of MobileGestalt's colour answers ("#e1e4e3", "white", "black") is a light colour: 1 light, 0 dark, -1 not one we can read.
static int DMMGColorIsLight(id v) {
    if (![v isKindOfClass:[NSString class]]) return -1;
    NSString *s = [(NSString *)v lowercaseString];
    if ([s isEqualToString:@"white"] || [s isEqualToString:@"silver"]) return 1;
    if ([s isEqualToString:@"black"]) return 0;
    unsigned int rgb = 0;
    if (s.length != 7 || ![s hasPrefix:@"#"] || ![[NSScanner scannerWithString:[s substringFromIndex:1]] scanHexInt:&rgb]) return -1;
    return 0.299 * ((rgb >> 16) & 255) + 0.587 * ((rgb >> 8) & 255) + 0.114 * (rgb & 255) > 140.0 ? 1 : 0;
}
// The iPad drawn in place of the Mac's photograph: this iPad's own outline (AboutWindow.h MSBDAboutIPadShape), its front's colour (black, or white
// on a light Home button iPad: MobileGestalt's DeviceColor) and edge (DeviceEnclosureColor: silver, or space grey), the screen in macOS's own
// blue, the camera on the left, a Home button iPad's button on the right. Read by the hardware, like the picture before (KT, 24 Oct: the iPad 2 and
// the 17.5 iPad showed a Face ID iPad): DMHardwareHasHomeButton, not how the iPad behaves (TrollPad gives Home button iPads the Face ID gestures).
static UIImage *DMAboutIPadPicture(BOOL homeButton, int frontLight, int edgeLight) {
    CGSize px = [UIScreen mainScreen].nativeBounds.size;
    MSBDAboutIPad d = MSBDAboutIPadShape(kMSBDAboutMac.pictureWidth, px.width, px.height, homeButton);
    const CGFloat pad = 6.0;   // (room for its shadow)
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat]; fmt.opaque = NO;
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(d.width + 2 * pad, d.height + 2 * pad) format:fmt];
    return [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        CGContextRef c = ctx.CGContext;
        CGRect body = CGRectMake(pad, pad, d.width, d.height);
        CGContextSaveGState(c);
        CGContextSetShadowWithColor(c, CGSizeMake(0, 1.5), 4.0, [UIColor colorWithWhite:0.0 alpha:0.28].CGColor);
        [[UIColor colorWithWhite:(edgeLight == 0 ? 0.36 : 0.80) alpha:1.0] setFill];   // (the aluminium edge)
        [[UIBezierPath bezierPathWithRoundedRect:body cornerRadius:d.corner] fill];
        CGContextRestoreGState(c);
        BOOL white = homeButton && frontLight == 1;
        [[UIColor colorWithWhite:(white ? 0.97 : 0.067) alpha:1.0] setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectInset(body, 1.1, 1.1) cornerRadius:d.corner - 1.1] fill];
        CGRect screen = CGRectMake(CGRectGetMinX(body) + d.bezelSide, CGRectGetMinY(body) + d.bezelTop, d.width - 2 * d.bezelSide, d.height - 2 * d.bezelTop);
        CGContextSaveGState(c);
        [[UIBezierPath bezierPathWithRoundedRect:screen cornerRadius:d.screenCorner] addClip];
        CGFloat blue[] = { 60 / 255.0, 144 / 255.0, 210 / 255.0, 1.0, 90 / 255.0, 176 / 255.0, 243 / 255.0, 1.0 };   // (macOS's picture: top to bottom)
        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        CGGradientRef g = CGGradientCreateWithColorComponents(cs, blue, NULL, 2);
        CGContextDrawLinearGradient(c, g, CGPointMake(0, CGRectGetMinY(screen)), CGPointMake(0, CGRectGetMaxY(screen)), 0);
        CGGradientRelease(g); CGColorSpaceRelease(cs);
        CGContextRestoreGState(c);
        [[UIColor colorWithWhite:(white ? 0.55 : 0.24) alpha:1.0] setFill];
        CGFloat camR = MAX(0.9, d.width * 0.006);
        [[UIBezierPath bezierPathWithArcCenter:CGPointMake(CGRectGetMinX(body) + d.bezelSide / 2.0, CGRectGetMidY(body)) radius:camR startAngle:0 endAngle:2 * M_PI clockwise:YES] fill];
        if (d.homeRadius > 0) {
            UIBezierPath *ring = [UIBezierPath bezierPathWithArcCenter:CGPointMake(CGRectGetMaxX(body) - d.bezelSide / 2.0, CGRectGetMidY(body)) radius:d.homeRadius startAngle:0 endAngle:2 * M_PI clockwise:YES];
            ring.lineWidth = 0.7;
            [[UIColor colorWithWhite:(white ? 0.72 : 0.32) alpha:1.0] setStroke];
            [ring stroke];
        }
    }];
}
// A one-line label whose capitals start at capTop (the window's numbers are cap tops, as measured on macOS's picture).
static UILabel *DMAboutLabelAt(NSString *text, UIFont *font, UIColor *color, NSTextAlignment align, CGFloat x, CGFloat w, CGFloat capTop) {
    UILabel *l = [UILabel new];
    l.text = text; l.font = font; l.textColor = color; l.textAlignment = align;
    l.frame = CGRectMake(x, capTop - (font.ascender - font.capHeight), w, ceil(font.lineHeight));
    return l;
}
@interface DMAboutHover : NSObject
@property (nonatomic, weak) UIView *glyph;
@end
// About This iPad's red light: its x shown or not (1.8.9.7, LightFeel.h: by its alpha, faded over `fade` s; 0: at once -- a finger's press and
// lift, as before). With the hold switch at 0: its hidden flag, as before.
static void DMAboutXShow(UIView *x, BOOL on, double fade) {
#if MSBD_FEEL_FB11_SHIPPED
    if (x.hidden) { x.alpha = 0.0; x.hidden = NO; }
    if (!(fade > 0.0)) { x.alpha = on ? 1.0 : 0.0; return; }
    [UIView animateWithDuration:fade delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionAllowUserInteraction
                     animations:^{ x.alpha = on ? 1.0 : 0.0; } completion:nil];
#else
    (void)fade;
    x.hidden = !on;
#endif
}
@implementation DMAboutHover {
    BOOL _over;   // (1.8.9.7: the pointer's last report was over the light; the x starts hidden -- LightFeel.h MSBDLightGlyphFade)
}
- (void)hover:(UIHoverGestureRecognizer *)g {
    BOOL over = g.state == UIGestureRecognizerStateBegan || g.state == UIGestureRecognizerStateChanged;
    DMAboutXShow(self.glyph, over, MSBDLightGlyphFade(1, _over, over));
    _over = over;
}
@end
static const void *kAboutHoverKey = &kAboutHoverKey;
static void DMAboutAttachSmoothDrag(UIView *win, UIView *handle, UIView *boundsHost);
// The modern card: its edge and the unlit lights' edges are layer colours, taken again for a new appearance while it is open (1.8.9.9, 190-F3:
// the overlay follows a switch, DMOverlayStyleFollow; the classic card does the same in DMAboutClassicCardView). 174's builder uses it for both
// ways About is shown (the panel and the window of its own).
@interface DMAboutModernCard : UIView
@property (nonatomic, copy) NSArray<UIView *> *unlitDots;
@end
@implementation DMAboutModernCard
- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    self.layer.borderColor = [DMAboutCol(edge) resolvedColorWithTraitCollection:self.traitCollection].CGColor;
    for (UIView *dot in self.unlitDots) dot.layer.borderColor = [DMAboutCol(lightOffEdge) resolvedColorWithTraitCollection:self.traitCollection].CGColor;
}
@end
// ---- 174 (1.8.9.9): one About This iPad window, shown two ways ----
// Built once (DMAboutBuildModern, DMAboutClassicBuild: the drawn window at 0,0 -- its shadow, card, content and lights -- for a room of the given
// size, in the given appearance), then shown: as a window of its own on the iPad's desktop (DMAboutWindow, DMAboutOpenAsWindow: moved like a Mac
// window, on the desktop it was opened on, no resize -- common/AboutWindowMove.h), else as 1.8.9.8's panel over the windows (DMAboutPresentPanel:
// another display's Apple menu, the hold switch, the crash guard's piece aboutWindow). Its buttons close it the way it was shown (dismiss), then
// do their part.
typedef void (^DMAboutDismiss)(dispatch_block_t then);
@interface DMAboutParts : NSObject
@property (nonatomic, strong) UIView *win;             // the drawn window: its shadow and its card
@property (nonatomic, strong) UIView *card;
@property (nonatomic, strong) UIView *titleArea;       // its top, which moves it
@property (nonatomic, strong) UIView *redDot;          // the red light (grey while the window is inactive)
@property (nonatomic, copy) NSArray<UIView *> *unlitDots;
@property (nonatomic, assign) BOOL classic;
@property (nonatomic, assign) CGFloat corner;
@end
@implementation DMAboutParts
@end
static dispatch_block_t DMAboutThen(DMAboutDismiss dismiss, dispatch_block_t then) { return ^{ dismiss(then); }; }
static DMAboutParts *DMAboutBuildModern(CGSize room, UIUserInterfaceStyle styleNow, UIImage *picture, NSString *title, NSString *subtitle, NSArray<NSArray *> *groups,
                                        NSAttributedString *note, dispatch_block_t moreInfo, DMAboutDismiss dismiss) {
    const MSBDAboutMetrics *M = &kMSBDAboutMac;
    const CGFloat W = M->width;
    UITraitCollection *style = [UITraitCollection traitCollectionWithUserInterfaceStyle:styleNow];   // (for the layers' own colours)
    UIFont *titleF = [UIFont systemFontOfSize:M->titleSize weight:UIFontWeightBold], *subF = [UIFont systemFontOfSize:M->subtitleSize];
    UIFont *rowF = [UIFont systemFontOfSize:M->rowSize], *buttonF = [UIFont systemFontOfSize:M->buttonTextSize], *fineF = [UIFont systemFontOfSize:M->finePrintSize];
    int rows = 0, groupCount = 0;
    for (NSArray *g in groups) if (g.count) { rows += (int)g.count; groupCount++; }
    // the fine print: the note in macOS's fine print, its links underlined in macOS's link grey, on macOS's line pitch
    NSMutableAttributedString *fine = nil; CGSize fineSize = CGSizeZero; int fineLines = 0;
    const CGFloat fineX = 24.0, fineW = W - 2 * fineX;
    if (note.length) {
        NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new];
        ps.alignment = NSTextAlignmentCenter; ps.minimumLineHeight = M->finePrintPitch; ps.maximumLineHeight = M->finePrintPitch;
        fine = [[NSMutableAttributedString alloc] initWithString:note.string attributes:@{NSFontAttributeName: fineF, NSForegroundColorAttributeName: DMAboutCol(finePrint), NSParagraphStyleAttributeName: ps}];
        [note enumerateAttribute:NSLinkAttributeName inRange:NSMakeRange(0, note.length) options:0 usingBlock:^(id url, NSRange r, BOOL *stop) {
            if (url) [fine addAttributes:@{NSLinkAttributeName: url, NSUnderlineStyleAttributeName: @(NSUnderlineStyleSingle)} range:r];
        }];
        fineSize = [fine boundingRectWithSize:CGSizeMake(fineW, CGFLOAT_MAX) options:NSStringDrawingUsesLineFragmentOrigin context:nil].size;
        fineLines = MAX(1, (int)lround(fineSize.height / M->finePrintPitch));
    }
    MSBDAboutPlan P = MSBDAboutLayout(M, rows, groupCount, fineLines, subtitle.length > 0);
    const CGFloat H = ceil(P.height);

    // --- the window: a shadow, the card (its colour, corner and edge), the content in a scroll view under the lights ---
    CGFloat roomH = MAX(240.0, room.height - 48.0);
    CGFloat shownH = MIN(H, roomH);
    UIView *win = [[UIView alloc] initWithFrame:CGRectMake(0, 0, W, shownH)];   // (placed by the way it is shown)
    win.layer.shadowColor = [UIColor blackColor].CGColor; win.layer.shadowOpacity = 0.3; win.layer.shadowRadius = 24.0; win.layer.shadowOffset = CGSizeMake(0, 12.0);
    win.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:win.bounds cornerRadius:M->corner].CGPath;
    DMAboutModernCard *card = [[DMAboutModernCard alloc] initWithFrame:win.bounds];
    card.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    card.backgroundColor = DMAboutCol(window);
    card.layer.cornerRadius = M->corner; card.layer.cornerCurve = kCACornerCurveContinuous; card.clipsToBounds = YES;
    card.layer.borderWidth = 0.5; card.layer.borderColor = [DMAboutCol(edge) resolvedColorWithTraitCollection:style].CGColor;
    [win addSubview:card];
    UIScrollView *scroll = [[UIScrollView alloc] initWithFrame:card.bounds];
    scroll.contentSize = CGSizeMake(W, H); scroll.showsVerticalScrollIndicator = H > shownH; scroll.alwaysBounceVertical = NO;
    scroll.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [card addSubview:scroll];

    // --- the picture, the name, the second line ---
    UIImageView *pic = [[UIImageView alloc] initWithImage:picture];
    pic.center = CGPointMake(W / 2.0, M->pictureCenterY);
    pic.isAccessibilityElement = NO;
    [scroll addSubview:pic];
    UILabel *t = DMAboutLabelAt(title, titleF, DMAboutCol(title), NSTextAlignmentCenter, 16.0, W - 32.0, P.titleCapTop);
    t.adjustsFontSizeToFitWidth = YES; t.minimumScaleFactor = 0.6;
    t.accessibilityTraits = UIAccessibilityTraitHeader;   // (1.3.7, audit M-3)
    [scroll addSubview:t];
    if (subtitle.length) [scroll addSubview:DMAboutLabelAt(subtitle, subF, DMAboutCol(subtitle), NSTextAlignmentCenter, 16.0, W - 32.0, P.subtitleCapTop)];

    // --- the rows: labels end at labelRight, values start at valueLeft (a centred row: label and value as one line) ---
    CGFloat y = P.firstRowCapTop; int gi = 0;
    for (NSArray *g in groups) {
        if (!g.count) continue;
        if (gi++ > 0) y += M->groupGap;
        for (NSArray *pair in g) {
            if (pair.count > 2 && [pair[2] isEqual:@"center"]) {
                NSMutableAttributedString *line = [[NSMutableAttributedString alloc] initWithString:pair[0] attributes:@{NSFontAttributeName: rowF, NSForegroundColorAttributeName: DMAboutCol(label)}];
                [line appendAttributedString:[[NSAttributedString alloc] initWithString:[@"  " stringByAppendingString:pair[1]] attributes:@{NSFontAttributeName: rowF, NSForegroundColorAttributeName: DMAboutCol(value)}]];
                UILabel *c = DMAboutLabelAt(nil, rowF, nil, NSTextAlignmentCenter, M->sideMargin, W - 2 * M->sideMargin, y);
                c.attributedText = line; c.adjustsFontSizeToFitWidth = YES; c.minimumScaleFactor = 0.75;
                [scroll addSubview:c];
            } else {
                UILabel *l = DMAboutLabelAt(pair[0], rowF, DMAboutCol(label), NSTextAlignmentRight, M->sideMargin, M->labelRight - M->sideMargin, y);
                UILabel *v = DMAboutLabelAt(pair[1], rowF, DMAboutCol(value), NSTextAlignmentLeft, M->valueLeft, W - M->valueLeft - M->sideMargin, y);
                v.adjustsFontSizeToFitWidth = YES; v.minimumScaleFactor = 0.75;
                l.accessibilityValue = pair[1]; v.isAccessibilityElement = NO;   // (one element per row, "Chip, A12Z": 1.3.7, audit M-3)
                [scroll addSubview:l];
                [scroll addSubview:v];
            }
            y += M->rowPitch;
        }
    }

    // --- More Info… (the drawn button 24 high; a finger's touch area taller) ---
    NSString *bt = @"More Info…";
    CGFloat bw = ceil([bt sizeWithAttributes:@{NSFontAttributeName: buttonF}].width) + 2 * M->buttonPad, th = M->buttonTouchHeight;
    UIButton *more = [UIButton buttonWithType:UIButtonTypeCustom];
    more.frame = CGRectMake(round((W - bw) / 2.0), P.buttonTop - (th - M->buttonHeight) / 2.0, bw, th);
    UIView *face = [[UIView alloc] initWithFrame:CGRectMake(0, (th - M->buttonHeight) / 2.0, bw, M->buttonHeight)];
    face.backgroundColor = DMAboutCol(button); face.layer.cornerRadius = M->buttonRadius; face.layer.cornerCurve = kCACornerCurveContinuous;
    face.userInteractionEnabled = NO;
    [more addSubview:face];
    [more setTitle:bt forState:UIControlStateNormal];
    more.titleLabel.font = buttonF;
    [more setTitleColor:DMAboutCol(buttonText) forState:UIControlStateNormal];
    [more bringSubviewToFront:more.titleLabel];
    __weak UIView *wface = face;
    [more addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { wface.alpha = 0.55; }] forControlEvents:UIControlEventTouchDown | UIControlEventTouchDragEnter];
    [more addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { wface.alpha = 1.0; }] forControlEvents:UIControlEventTouchCancel | UIControlEventTouchDragExit | UIControlEventTouchUpInside];
    [more addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMAboutThen(dismiss, moreInfo)(); }] forControlEvents:UIControlEventTouchUpInside];
    [scroll addSubview:more];

    // --- the fine print (its links open their pages: DMAboutLinks) ---
    if (fine) {
        if (!gAboutLinks) gAboutLinks = [DMAboutLinks new];
        UITextView *tv = [UITextView new];
        tv.editable = NO; tv.scrollEnabled = NO; tv.backgroundColor = [UIColor clearColor];
        tv.textContainerInset = UIEdgeInsetsZero; tv.textContainer.lineFragmentPadding = 0;
        tv.attributedText = fine; tv.delegate = gAboutLinks;
        tv.linkTextAttributes = @{NSForegroundColorAttributeName: DMAboutCol(link)};
        // (a line of macOS's pitch puts its capitals pitch + descender - cap height under the line's top)
        tv.frame = CGRectMake(fineX, P.finePrintCapTop - (M->finePrintPitch + fineF.descender - fineF.capHeight), fineW, ceil(fineSize.height) + 2.0);
        [scroll addSubview:tv];
    }

    // --- the traffic lights: red closes; minimize and zoom off, as macOS's About This Mac has them ---
    const CGFloat d = M->lightDiameter;
    UIImageView *xGlyph = nil;
    UIView *red = nil;
    NSMutableArray<UIView *> *unlit = [NSMutableArray arrayWithCapacity:2];
    for (int i = 0; i < 3; i++) {
        UIView *dot = [[UIView alloc] initWithFrame:CGRectMake(M->lightFirstX + i * M->lightPitch - d / 2.0, M->lightY - d / 2.0, d, d)];
        dot.layer.cornerRadius = d / 2.0; dot.userInteractionEnabled = NO;
        dot.backgroundColor = i == 0 ? DMLightColor(0) : DMAboutCol(lightOff);
        dot.layer.borderWidth = 0.5;
        dot.layer.borderColor = (i == 0 ? [UIColor colorWithWhite:0.0 alpha:0.12] : [DMAboutCol(lightOffEdge) resolvedColorWithTraitCollection:style]).CGColor;
        if (i == 0) {
            xGlyph = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"xmark" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:8.0 weight:UIImageSymbolWeightHeavy]]];
            xGlyph.tintColor = [UIColor colorWithWhite:0.0 alpha:0.62]; xGlyph.contentMode = UIViewContentModeCenter; xGlyph.frame = dot.bounds; xGlyph.hidden = YES;
            [dot addSubview:xGlyph];
        }
        if (i == 0) red = dot; else [unlit addObject:dot];
        [card addSubview:dot];
    }
    card.unlitDots = unlit;
    UIButton *close = [UIButton buttonWithType:UIButtonTypeCustom];   // (the red light's touch area: 32 pt round it)
    close.frame = CGRectMake(M->lightFirstX - 16.0, M->lightY - 16.0, 32.0, 32.0);
    close.accessibilityLabel = @"Close";
    __weak UIImageView *wx = xGlyph;
    [close addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMAboutXShow(wx, YES, 0); }] forControlEvents:UIControlEventTouchDown | UIControlEventTouchDragEnter];
    [close addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMAboutXShow(wx, NO, 0); }] forControlEvents:UIControlEventTouchCancel | UIControlEventTouchDragExit];
    [close addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { dismiss(nil); }] forControlEvents:UIControlEventTouchUpInside];
    DMAboutHover *hover = [DMAboutHover new];   // (a pointer over the red light shows its x, as on a Mac)
    hover.glyph = xGlyph;
    objc_setAssociatedObject(close, kAboutHoverKey, hover, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [close addGestureRecognizer:[[UIHoverGestureRecognizer alloc] initWithTarget:hover action:@selector(hover:)]];
    [card addSubview:close];
    UIView *dragTop = [[UIView alloc] initWithFrame:CGRectMake(0, 0, W, 44.0)];
    dragTop.backgroundColor = [UIColor clearColor];
    [card insertSubview:dragTop belowSubview:close];

    DMAboutParts *parts = [DMAboutParts new];
    parts.win = win; parts.card = card; parts.titleArea = dragTop; parts.redDot = red; parts.unlitDots = unlit; parts.corner = M->corner;
    return parts;
}
// 1.8.9.8's way, kept: a panel over the windows in the menu's overlay -- a tap outside closes it, its top moves it inside the screen, it fades in.
static DMAboutDismiss DMAboutPanelDismiss(void) {
    return ^(dispatch_block_t then) { if (then) DMCloseThen(then)(); else DMCloseOverlay(); };
}
static void DMAboutPresentPanel(UIControl *o, DMAboutParts *p, CGFloat minTop) {
    [o addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMCloseOverlay(); }] forControlEvents:UIControlEventTouchUpInside];   // (a tap outside closes it)
    UIView *win = p.win;
    CGSize s = win.bounds.size;
    win.frame = CGRectMake(round((o.bounds.size.width - s.width) / 2.0), round(MAX(minTop, (o.bounds.size.height - s.height) / 2.0)), s.width, s.height);
    win.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
    win.accessibilityViewIsModal = YES;
    DMAboutAttachSmoothDrag(win, p.titleArea, o);
    [o addSubview:win];
    if (p.classic) [p.card becomeFirstResponder];   // (Esc, Command-W, Command-1...5: DMAboutClassicCardView's keys)
    win.alpha = 0.0;
    [UIView animateWithDuration:0.12 animations:^{ win.alpha = 1.0; }];
}
static void DMShowAboutWindow(UIView *host, UIImage *picture, NSString *title, NSString *subtitle, NSArray<NSArray *> *groups, NSAttributedString *note, dispatch_block_t moreInfo) {
    UIControl *o = DMMakeOverlay(host, 0.0);
    DMAboutPresentPanel(o, DMAboutBuildModern(o.bounds.size, o.overrideUserInterfaceStyle, picture, title, subtitle, groups, note, moreInfo, DMAboutPanelDismiss()), 32.0);
}

// ==== SECTION: AboutClassic ====
// AboutClassic.h -- Classic OS X Yosemite - macOS Monterey 5-tab "About This iPad" window (1.8.9.2)
// plus smooth top-bar dragging for both Modern and Classic About windows.
// Included in StatusBar.x right after AboutWindow.h.

#import <UIKit/UIKit.h>
#include "../common/AboutClassicRule.h"
#include "../common/SmoothDrag.h"
#include "../common/MemoryMonitorModel.h"
#include "../common/CrashExplain.h"
#include "DriveStyle.h"   // (the Storage tab's disk: the chosen Disk Icon Style, 1.8.9.3)

static BOOL gAboutStyleClassic = NO;
static void DMDispSettingsOpenIPad(NSString *display);

static UIColor *DMAboutClassicCol(MSBDClassicRGBA light, MSBDClassicRGBA dark) {
    return [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *t) {
        MSBDClassicRGBA c = t.userInterfaceStyle == UIUserInterfaceStyleDark ? dark : light;
        return [UIColor colorWithRed:c.r green:c.g blue:c.b alpha:c.a];
    }];
}
#define DMAboutCCol(field) DMAboutClassicCol(kMSBDClassicLight.field, kMSBDClassicDark.field)

// ---- Smooth Drag Handle for Modern & Classic About Windows ----
@interface DMAboutSmoothDragTarget : NSObject <UIGestureRecognizerDelegate>
@property (nonatomic, weak) UIView *win;
@property (nonatomic, weak) UIView *boundsHost;
@end

@implementation DMAboutSmoothDragTarget {
    MSBDSmoothDrag _smooth;
    CGPoint _startOrigin;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gr shouldReceiveTouch:(UITouch *)touch {
    UIView *hit = [gr.view hitTest:[touch locationInView:gr.view] withEvent:nil];
    while (hit && hit != gr.view) {
        if ([hit isKindOfClass:[UIControl class]]) return NO;
        hit = hit.superview;
    }
    UIView *host = self.boundsHost;
    if (host) {
        CGPoint p = [touch locationInView:host];
        MSBDSmoothDragNoteDown(&_smooth, (uintptr_t)(__bridge void *)touch, touch.timestamp, p.x, p.y);
    }
    return YES;
}

- (void)handlePan:(UIPanGestureRecognizer *)pan {
    UIView *win = self.win, *host = self.boundsHost;
    if (!win || !host) return;
    CGPoint loc = [pan locationInView:host];
    CGPoint raw = [pan translationInView:host];
    UIGestureRecognizerState st = pan.state;
    if (st == UIGestureRecognizerStateBegan) {
        _startOrigin = win.frame.origin;
        MSBDSmoothDragBegin(&_smooth, 0, CACurrentMediaTime(), loc.x, loc.y, (int)pan.numberOfTouches);
    }
    bool ended = (st == UIGestureRecognizerStateEnded || st == UIGestureRecognizerStateCancelled || st == UIGestureRecognizerStateFailed);
    double dx = raw.x, dy = raw.y;
    MSBDSmoothDragStep(&_smooth, pan.numberOfTouches == 1, loc.x, loc.y, raw.x, raw.y, ended, &dx, &dy);
    CGFloat minX = 8.0, maxX = MAX(8.0, host.bounds.size.width - win.bounds.size.width - 8.0);
    CGFloat minY = 28.0, maxY = MAX(28.0, host.bounds.size.height - win.bounds.size.height - 8.0);
    CGFloat nx = MIN(maxX, MAX(minX, round(_startOrigin.x + dx)));
    CGFloat ny = MIN(maxY, MAX(minY, round(_startOrigin.y + dy)));
    win.frame = CGRectMake(nx, ny, win.bounds.size.width, win.bounds.size.height);
    if (ended) MSBDSmoothDragReset(&_smooth);
}
@end

static const void *kAboutDragTargetKey = &kAboutDragTargetKey;
static void DMAboutAttachSmoothDrag(UIView *win, UIView *handle, UIView *boundsHost) {
    if (!win || !handle || !boundsHost) return;
    DMAboutSmoothDragTarget *dt = [DMAboutSmoothDragTarget new];
    dt.win = win;
    dt.boundsHost = boundsHost;
    objc_setAssociatedObject(handle, kAboutDragTargetKey, dt, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:dt action:@selector(handlePan:)];
    pan.delegate = dt;
    [handle addGestureRecognizer:pan];
}

// ---- Procedural Monterey-Style Circular OS Emblem & Silver Internal Drive Icon ----
static UIImage *DMAboutClassicEmblem(int major, CGFloat diameter) {
    const CGFloat pad = 8.0;
    CGSize total = CGSizeMake(diameter + pad * 2.0, diameter + pad * 2.0);
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
    fmt.opaque = NO;
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:total format:fmt];
    return [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        CGContextRef c = ctx.CGContext;
        CGRect disc = CGRectMake(pad, pad, diameter, diameter);

        // Outer soft Monterey disc shadow + white rim
        CGContextSaveGState(c);
        CGContextSetShadowWithColor(c, CGSizeMake(0, 3.0), 6.0, [UIColor colorWithWhite:0.0 alpha:0.26].CGColor);
        [[UIColor whiteColor] setFill];
        [[UIBezierPath bezierPathWithOvalInRect:disc] fill];
        CGContextRestoreGState(c);

        CGRect inner = CGRectInset(disc, 3.5, 3.5);
        CGContextSaveGState(c);
        [[UIBezierPath bezierPathWithOvalInRect:inner] addClip];

        CGFloat baseCols[8];
        CGFloat wave1[4], wave2[4];
        if (major <= 15) {
            // iPadOS 15: Deep indigo -> sky blue + violet/magenta aura
            double b[8] = {0.13, 0.16, 0.48, 1.0,  0.24, 0.62, 0.94, 1.0};
            for (int i = 0; i < 8; i++) baseCols[i] = b[i];
            wave1[0] = 0.58; wave1[1] = 0.28; wave1[2] = 0.88; wave1[3] = 0.72;
            wave2[0] = 0.96; wave2[1] = 0.45; wave2[2] = 0.68; wave2[3] = 0.58;
        } else if (major == 16) {
            // iPadOS 16: Deep teal -> ocean blue + warm amber/gold wave
            double b[8] = {0.06, 0.34, 0.54, 1.0,  0.16, 0.68, 0.78, 1.0};
            for (int i = 0; i < 8; i++) baseCols[i] = b[i];
            wave1[0] = 0.96; wave1[1] = 0.64; wave1[2] = 0.20; wave1[3] = 0.82;
            wave2[0] = 0.12; wave2[1] = 0.48; wave2[2] = 0.86; wave2[3] = 0.65;
        } else if (major == 17) {
            // iPadOS 17: Cobalt ->azure + coral/crimson bloom
            double b[8] = {0.10, 0.18, 0.56, 1.0,  0.18, 0.56, 0.92, 1.0};
            for (int i = 0; i < 8; i++) baseCols[i] = b[i];
            wave1[0] = 0.95; wave1[1] = 0.34; wave1[2] = 0.42; wave1[3] = 0.80;
            wave2[0] = 0.98; wave2[1] = 0.68; wave2[2] = 0.32; wave2[3] = 0.62;
        } else {
            // iPadOS 18+: Midnight indigo -> cyan + violet/teal curve
            double b[8] = {0.08, 0.10, 0.32, 1.0,  0.10, 0.68, 0.84, 1.0};
            for (int i = 0; i < 8; i++) baseCols[i] = b[i];
            wave1[0] = 0.46; wave1[1] = 0.22; wave1[2] = 0.88; wave1[3] = 0.78;
            wave2[0] = 0.12; wave2[1] = 0.85; wave2[2] = 0.74; wave2[3] = 0.56;
        }

        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        CGGradientRef g = CGGradientCreateWithColorComponents(cs, baseCols, NULL, 2);
        CGContextDrawLinearGradient(c, g, CGPointMake(CGRectGetMinX(inner), CGRectGetMinY(inner)),
                                    CGPointMake(CGRectGetMaxX(inner), CGRectGetMaxY(inner)), 0);
        CGGradientRelease(g);
        CGColorSpaceRelease(cs);

        // Layered Monterey-style sculpted vector curves
        UIBezierPath *p1 = [UIBezierPath bezierPath];
        CGFloat x0 = CGRectGetMinX(inner), y0 = CGRectGetMinY(inner), w = inner.size.width, h = inner.size.height;
        [p1 moveToPoint:CGPointMake(x0, y0 + h * 0.62)];
        [p1 addCurveToPoint:CGPointMake(x0 + w, y0 + h * 0.36)
              controlPoint1:CGPointMake(x0 + w * 0.32, y0 + h * 0.28)
              controlPoint2:CGPointMake(x0 + w * 0.68, y0 + h * 0.76)];
        [p1 addLineToPoint:CGPointMake(x0 + w, y0 + h)];
        [p1 addLineToPoint:CGPointMake(x0, y0 + h)];
        [p1 closePath];
        [[UIColor colorWithRed:wave1[0] green:wave1[1] blue:wave1[2] alpha:wave1[3]] setFill];
        [p1 fill];

        UIBezierPath *p2 = [UIBezierPath bezierPath];
        [p2 moveToPoint:CGPointMake(x0, y0 + h * 0.78)];
        [p2 addCurveToPoint:CGPointMake(x0 + w, y0 + h * 0.56)
              controlPoint1:CGPointMake(x0 + w * 0.38, y0 + h * 0.52)
              controlPoint2:CGPointMake(x0 + w * 0.72, y0 + h * 0.88)];
        [p2 addLineToPoint:CGPointMake(x0 + w, y0 + h)];
        [p2 addLineToPoint:CGPointMake(x0, y0 + h)];
        [p2 closePath];
        [[UIColor colorWithRed:wave2[0] green:wave2[1] blue:wave2[2] alpha:wave2[3]] setFill];
        [p2 fill];

        CGContextRestoreGState(c);

        UIBezierPath *rim = [UIBezierPath bezierPathWithOvalInRect:CGRectInset(disc, 0.5, 0.5)];
        rim.lineWidth = 0.5;
        [[UIColor colorWithWhite:0.0 alpha:0.15] setStroke];
        [rim stroke];
    }];
}

static UIImage *DMAboutClassicDriveIcon(CGFloat size) {
    return DMDrivePictureInStyle(MSBD_DRIVE_KIND_INTERNAL, size, DMDriveIconStyleStored());   // (read as the tab is drawn: the chosen style)
}

@interface DMAboutClassicButtonFace : UIView
@end
@implementation DMAboutClassicButtonFace
- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    self.layer.borderColor = [DMAboutCCol(buttonBorder) resolvedColorWithTraitCollection:self.traitCollection].CGColor;
}
@end

static UIButton *DMAboutClassicPushButton(NSString *title, CGRect frame, dispatch_block_t action) {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.frame = frame;
    DMAboutClassicButtonFace *face = [[DMAboutClassicButtonFace alloc] initWithFrame:CGRectMake(0, (frame.size.height - 22.0) / 2.0, frame.size.width, 22.0)];
    face.backgroundColor = DMAboutCCol(buttonFill);
    face.layer.cornerRadius = 5.0;
    face.layer.cornerCurve = kCACornerCurveContinuous;
    face.layer.borderWidth = 0.5;
    face.layer.borderColor = [DMAboutCCol(buttonBorder) resolvedColorWithTraitCollection:b.traitCollection].CGColor;
    face.layer.shadowColor = [UIColor blackColor].CGColor;
    face.layer.shadowOpacity = 0.06;
    face.layer.shadowRadius = 1.0;
    face.layer.shadowOffset = CGSizeMake(0, 0.5);
    face.userInteractionEnabled = NO;
    [b addSubview:face];

    [b setTitle:title forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightRegular];
    [b setTitleColor:DMAboutCCol(buttonText) forState:UIControlStateNormal];
    [b bringSubviewToFront:b.titleLabel];
    __weak UIView *wface = face;
    [b addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { wface.alpha = 0.6; }] forControlEvents:UIControlEventTouchDown | UIControlEventTouchDragEnter];
    [b addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { wface.alpha = 1.0; }] forControlEvents:UIControlEventTouchCancel | UIControlEventTouchDragExit | UIControlEventTouchUpInside];
    if (action) {
        [b addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { action(); }] forControlEvents:UIControlEventTouchUpInside];
    }
    return b;
}

// ---- Classic 5-Tab Window Controller View ----
@interface DMAboutClassicCardView : UIView
@property (nonatomic, strong) UISegmentedControl *tabs;
@property (nonatomic, strong) NSArray<UIView *> *pages;
@property (nonatomic, copy) NSArray<UIView *> *unlitDots;
@property (nonatomic, strong) UILabel *storageSummaryLbl;
@property (nonatomic, strong) UIView *storageTrackView;
@property (nonatomic, weak) UIView *ramCircleView;
@property (nonatomic, strong) UIView *storageUsedFill;
@property (nonatomic, strong) UILabel *memoryBreakdownLbl;
@property (nonatomic, copy) DMAboutDismiss dismiss;   // (174: how it closes -- the panel's DMCloseOverlay, or the window's own close)
- (void)selectTabIndex:(NSInteger)idx;
- (void)refreshMemoryTab;
@end

@implementation DMAboutClassicCardView

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    self.layer.borderColor = [DMAboutCCol(edge) resolvedColorWithTraitCollection:self.traitCollection].CGColor;
    for (UIView *dot in self.unlitDots) {
        dot.layer.borderColor = [DMAboutCol(lightOffEdge) resolvedColorWithTraitCollection:self.traitCollection].CGColor;
    }
    // (1.8.9.9, 190-F3: the panel follows a switch while open; the storage bar's and the memory circle's edges too)
    self.storageTrackView.layer.borderColor = [DMAboutCCol(divider) resolvedColorWithTraitCollection:self.traitCollection].CGColor;
    self.ramCircleView.layer.borderColor = [DMAboutCCol(divider) resolvedColorWithTraitCollection:self.traitCollection].CGColor;
}

- (BOOL)canBecomeFirstResponder { return YES; }

- (NSArray<UIKeyCommand *> *)keyCommands {
    NSMutableArray<UIKeyCommand *> *cmds = [NSMutableArray array];
    [cmds addObject:[UIKeyCommand keyCommandWithInput:UIKeyInputEscape modifierFlags:0 action:@selector(dm_closeKey)]];
    [cmds addObject:[UIKeyCommand keyCommandWithInput:@"w" modifierFlags:UIKeyModifierCommand action:@selector(dm_closeKey)]];
    for (int i = 1; i <= 5; i++) {
        NSString *inp = [NSString stringWithFormat:@"%d", i];
        SEL sel = NSSelectorFromString([NSString stringWithFormat:@"dm_tab%d", i]);
        [cmds addObject:[UIKeyCommand keyCommandWithInput:inp modifierFlags:UIKeyModifierCommand action:sel]];
    }
    return cmds;
}

- (void)dm_closeKey { if (self.dismiss) self.dismiss(nil); else DMCloseOverlay(); }
- (void)dm_tab1 { [self selectTabIndex:0]; }
- (void)dm_tab2 { [self selectTabIndex:1]; }
- (void)dm_tab3 { [self selectTabIndex:2]; }
- (void)dm_tab4 { [self selectTabIndex:3]; }
- (void)dm_tab5 { [self selectTabIndex:4]; }

- (void)dm_tabChanged:(UISegmentedControl *)seg {
    [self selectTabIndex:seg.selectedSegmentIndex];
}

- (void)selectTabIndex:(NSInteger)idx {
    if (idx < 0 || idx >= (NSInteger)self.pages.count) return;
    self.tabs.selectedSegmentIndex = idx;
    for (NSUInteger i = 0; i < self.pages.count; i++) {
        self.pages[i].hidden = ((NSInteger)i != idx);
    }
    if (idx == 3) [self refreshMemoryTab];
}

- (void)refreshMemoryTab {
    if (!self.memoryBreakdownLbl) return;
    MSBDMemDetailed d;
    memset(&d, 0, sizeof(d));
    if (!MSBDMemDetailedNow(&d)) return;
    char bApp[40], bWired[40], bComp[40], bCached[40], bAvail[40];
    MSBDFormatBytes(d.appBytes, bApp, sizeof(bApp));
    MSBDFormatBytes(d.wired, bWired, sizeof(bWired));
    MSBDFormatBytes(d.compressed, bComp, sizeof(bComp));
    MSBDFormatBytes(d.cachedBytes, bCached, sizeof(bCached));
    MSBDFormatBytes(d.available, bAvail, sizeof(bAvail));
    // (Activity Monitor's lines; Cached Files count in Available: common/SystemStats.h. Six lines = the label's numberOfLines.)
    self.memoryBreakdownLbl.text = [NSString stringWithFormat:
        @"App Memory:   %s\n"
        @"Wired Memory: %s\n"
        @"Compressed:   %s\n"
        @"Cached Files: %s\n"
        @"Available:    %s\n"
        @"Pressure:     %s",
        bApp, bWired, bComp, bCached, bAvail, MSBDMemPressureLabel(d.pressure)];
}
@end

static DMAboutParts *DMAboutClassicBuild(CGSize room, UIUserInterfaceStyle styleNow, UIImage *ipadPicture, NSString *modelTitle, NSString *modelSubtitle,
                                         NSArray<NSArray *> *groups, NSAttributedString *virtNote, dispatch_block_t moreInfo, DMAboutDismiss dismiss) {
    const MSBDClassicAboutMetrics *M = &kMSBDClassicAboutMac;
    UITraitCollection *style = [UITraitCollection traitCollectionWithUserInterfaceStyle:styleNow];

    // Flatten spec rows (filtering out "iPadOS" and "Storage" only where Monterey shows OS in header, while keeping Chip/Memory/Serial/HV/Jailbreak)
    NSString *osRaw = nil;
    NSMutableArray<NSArray *> *specRows = [NSMutableArray array];
    for (NSArray *g in groups) {
        for (NSArray *pair in g) {
            if (pair.count < 2) continue;
            if ([pair[0] isEqualToString:@"iPadOS"]) {
                osRaw = pair[1];
                continue;
            }
            [specRows addObject:pair];
        }
    }
    int majorVer = (int)[NSProcessInfo processInfo].operatingSystemVersion.majorVersion;
    char verBuf[32] = {0}, buildBuf[32] = {0};
    if (osRaw.length) {
        MSBDClassicParseOSVersion(osRaw.UTF8String, &majorVer, verBuf, sizeof(verBuf), buildBuf, sizeof(buildBuf));
    }
    NSString *verStr = verBuf[0] ? [NSString stringWithUTF8String:verBuf] : [[UIDevice currentDevice] systemVersion];
    NSString *bldStr = buildBuf[0] ? [NSString stringWithUTF8String:buildBuf] : nil;

    int noteLines = virtNote.length ? 2 : 0;
    MSBDClassicAboutPlan P = MSBDClassicAboutFit(M, room.width, room.height, (int)specRows.count, noteLines);
    const CGFloat W = P.winWidth, H = P.winHeight, TB = M->toolbarHeight;

    UIView *win = [[UIView alloc] initWithFrame:CGRectMake(0, 0, W, H)];   // (placed by the way it is shown)
    win.layer.shadowColor = [UIColor blackColor].CGColor;
    win.layer.shadowOpacity = 0.32;
    win.layer.shadowRadius = 24.0;
    win.layer.shadowOffset = CGSizeMake(0, 12.0);
    win.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:win.bounds cornerRadius:M->corner].CGPath;

    DMAboutClassicCardView *card = [[DMAboutClassicCardView alloc] initWithFrame:win.bounds];
    card.backgroundColor = DMAboutCCol(body);
    card.layer.cornerRadius = M->corner;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.clipsToBounds = YES;
    card.layer.borderWidth = 0.5;
    card.layer.borderColor = [DMAboutCCol(edge) resolvedColorWithTraitCollection:style].CGColor;
    card.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    card.dismiss = dismiss;
    [win addSubview:card];

    // Unified Monterey Top Toolbar Strip (38 pt) + Smooth Drag
    UIView *toolbar = [[UIView alloc] initWithFrame:CGRectMake(0, 0, W, TB)];
    toolbar.backgroundColor = DMAboutCCol(toolbar);
    [card addSubview:toolbar];

    UIView *divider = [[UIView alloc] initWithFrame:CGRectMake(0, TB - 0.5, W, 0.5)];
    divider.backgroundColor = DMAboutCCol(divider);
    [toolbar addSubview:divider];

    // Traffic Lights (Red active with hover x, Yellow/Green unlit)
    UIImageView *xGlyph = nil;
    NSMutableArray<UIView *> *unlit = [NSMutableArray arrayWithCapacity:2];
    UIView *red = nil;
    for (int i = 0; i < 3; i++) {
        UIView *dot = [[UIView alloc] initWithFrame:CGRectMake(M->lightFirstX + i * M->lightPitch - M->lightDiameter / 2.0,
                                                               M->lightY - M->lightDiameter / 2.0, M->lightDiameter, M->lightDiameter)];
        dot.layer.cornerRadius = M->lightDiameter / 2.0;
        dot.userInteractionEnabled = NO;
        dot.backgroundColor = i == 0 ? DMLightColor(0) : DMAboutCol(lightOff);
        dot.layer.borderWidth = 0.5;
        dot.layer.borderColor = (i == 0 ? [UIColor colorWithWhite:0.0 alpha:0.14] : [DMAboutCol(lightOffEdge) resolvedColorWithTraitCollection:style]).CGColor;
        if (i > 0) [unlit addObject:dot]; else red = dot;
        if (i == 0) {
            xGlyph = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"xmark" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:7.5 weight:UIImageSymbolWeightHeavy]]];
            xGlyph.tintColor = [UIColor colorWithWhite:0.0 alpha:0.62];
            xGlyph.contentMode = UIViewContentModeCenter;
            xGlyph.frame = dot.bounds;
            xGlyph.hidden = YES;
            [dot addSubview:xGlyph];
        }
        [toolbar addSubview:dot];
    }
    card.unlitDots = unlit;
    UIButton *close = [UIButton buttonWithType:UIButtonTypeCustom];
    close.frame = CGRectMake(M->lightFirstX - 15.0, M->lightY - 15.0, 30.0, 30.0);
    close.accessibilityLabel = @"Close";
    __weak UIImageView *wx = xGlyph;
    [close addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMAboutXShow(wx, YES, 0); }] forControlEvents:UIControlEventTouchDown | UIControlEventTouchDragEnter];
    [close addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMAboutXShow(wx, NO, 0); }] forControlEvents:UIControlEventTouchCancel | UIControlEventTouchDragExit];
    [close addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { dismiss(nil); }] forControlEvents:UIControlEventTouchUpInside];
    DMAboutHover *hover = [DMAboutHover new];
    hover.glyph = xGlyph;
    objc_setAssociatedObject(close, kAboutHoverKey, hover, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [close addGestureRecognizer:[[UIHoverGestureRecognizer alloc] initWithTarget:hover action:@selector(hover:)]];
    [toolbar addSubview:close];

    // 5-Tab Segmented Bar
    UISegmentedControl *tabs = [[UISegmentedControl alloc] initWithItems:@[@"Overview", @"Displays", @"Storage", @"Memory", @"Support"]];
    tabs.frame = CGRectMake(P.segLeft, P.segTop, P.segWidth, M->segHeight);
    [tabs setTitleTextAttributes:@{NSFontAttributeName: [UIFont systemFontOfSize:11.5 weight:UIFontWeightMedium]} forState:UIControlStateNormal];
    [tabs addTarget:card action:@selector(dm_tabChanged:) forControlEvents:UIControlEventValueChanged];
    [toolbar addSubview:tabs];
    card.tabs = tabs;

    CGRect pageFrame = CGRectMake(0, TB, W, H - TB);

    // ==== Page 0: Overview ====
    UIView *pOverview = [[UIView alloc] initWithFrame:pageFrame];
    CGFloat embDiam = MIN(M->emblemSize, P.leftColWidth - 36.0);
    UIImageView *emb = [[UIImageView alloc] initWithImage:DMAboutClassicEmblem(majorVer, embDiam)];
    emb.center = CGPointMake(P.leftColWidth * 0.52, (H - TB) * 0.46);
    [pOverview addSubview:emb];

    NSMutableAttributedString *osHeading = [[NSMutableAttributedString alloc] initWithString:@"iPadOS "
        attributes:@{NSFontAttributeName: [UIFont systemFontOfSize:26.0 weight:UIFontWeightLight], NSForegroundColorAttributeName: DMAboutCCol(primaryText)}];
    [osHeading appendAttributedString:[[NSAttributedString alloc] initWithString:(verStr ?: @"")
        attributes:@{NSFontAttributeName: [UIFont systemFontOfSize:26.0 weight:UIFontWeightSemibold], NSForegroundColorAttributeName: DMAboutCCol(primaryText)}]];
    UILabel *osLbl = [[UILabel alloc] initWithFrame:CGRectMake(P.rightColLeft, 18.0, P.rightColWidth, 32.0)];
    osLbl.attributedText = osHeading;
    [pOverview addSubview:osLbl];

    UILabel *verSub = [[UILabel alloc] initWithFrame:CGRectMake(P.rightColLeft, 49.0, P.rightColWidth, 14.0)];
    verSub.font = [UIFont systemFontOfSize:11.0];
    verSub.textColor = DMAboutCCol(secondaryText);
    verSub.text = bldStr.length ? [NSString stringWithFormat:@"Version %@ (%@)", verStr, bldStr] : [NSString stringWithFormat:@"Version %@", verStr];
    [pOverview addSubview:verSub];

    NSString *fullModel = modelSubtitle.length ? [NSString stringWithFormat:@"%@ (%@)", modelTitle ?: @"iPad", modelSubtitle] : (modelTitle ?: @"iPad");
    UILabel *modLbl = [[UILabel alloc] initWithFrame:CGRectMake(P.rightColLeft, 68.0, P.rightColWidth, 16.0)];
    modLbl.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightBold];
    modLbl.textColor = DMAboutCCol(primaryText);
    modLbl.adjustsFontSizeToFitWidth = YES;
    modLbl.minimumScaleFactor = 0.75;
    modLbl.text = fullModel;
    [pOverview addSubview:modLbl];

    CGFloat specBoxTop = 88.0;
    CGFloat specBoxH = MAX(60.0, (P.buttonTop - TB) - specBoxTop - 10.0);
    UIScrollView *specScroll = [[UIScrollView alloc] initWithFrame:CGRectMake(P.rightColLeft, specBoxTop, P.rightColWidth, specBoxH)];
    specScroll.alwaysBounceVertical = NO;
    CGFloat sy = 0.0;
    UIFont *bFont = [UIFont systemFontOfSize:11.0 weight:UIFontWeightSemibold];
    UIFont *rFont = [UIFont systemFontOfSize:11.0 weight:UIFontWeightRegular];
    for (NSArray *pair in specRows) {
        NSMutableAttributedString *line = [[NSMutableAttributedString alloc] initWithString:[NSString stringWithFormat:@"%@  ", pair[0]]
            attributes:@{NSFontAttributeName: bFont, NSForegroundColorAttributeName: DMAboutCCol(primaryText)}];
        [line appendAttributedString:[[NSAttributedString alloc] initWithString:pair[1]
            attributes:@{NSFontAttributeName: rFont, NSForegroundColorAttributeName: DMAboutCCol(secondaryText)}]];
        UILabel *rl = [[UILabel alloc] initWithFrame:CGRectMake(0, sy, P.rightColWidth, 17.5)];
        rl.attributedText = line;
        rl.adjustsFontSizeToFitWidth = YES;
        rl.minimumScaleFactor = 0.75;
        [specScroll addSubview:rl];
        sy += 17.5;
    }
    if (virtNote.length) {
        if (!gAboutLinks) gAboutLinks = [DMAboutLinks new];
        NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new];
        ps.alignment = NSTextAlignmentLeft;
        NSMutableAttributedString *vn = [[NSMutableAttributedString alloc] initWithString:virtNote.string
            attributes:@{NSFontAttributeName: [UIFont systemFontOfSize:10.5], NSForegroundColorAttributeName: DMAboutCCol(secondaryText), NSParagraphStyleAttributeName: ps}];
        [virtNote enumerateAttribute:NSLinkAttributeName inRange:NSMakeRange(0, virtNote.length) options:0 usingBlock:^(id url, NSRange r, BOOL *stop) {
            if (url) [vn addAttributes:@{NSLinkAttributeName: url, NSUnderlineStyleAttributeName: @(NSUnderlineStyleSingle)} range:r];
        }];
        UITextView *tv = [[UITextView alloc] initWithFrame:CGRectMake(0, sy + 4.0, P.rightColWidth, 32.0)];
        tv.editable = NO; tv.scrollEnabled = NO; tv.backgroundColor = [UIColor clearColor];
        tv.textContainerInset = UIEdgeInsetsZero; tv.textContainer.lineFragmentPadding = 0;
        tv.attributedText = vn; tv.delegate = gAboutLinks;
        CGSize fit = [tv sizeThatFits:CGSizeMake(P.rightColWidth, CGFLOAT_MAX)];
        tv.frame = CGRectMake(0, sy + 4.0, P.rightColWidth, ceil(fit.height));
        [specScroll addSubview:tv];
        sy += 4.0 + ceil(fit.height);
    }
    specScroll.contentSize = CGSizeMake(P.rightColWidth, sy);
    specScroll.showsVerticalScrollIndicator = sy > specBoxH + 1.0;
    [pOverview addSubview:specScroll];

    CGFloat btnY = (P.buttonTop - TB) - 5.0;
    [pOverview addSubview:DMAboutClassicPushButton(@"System Report…", CGRectMake(P.rightColLeft, btnY, 112.0, 32.0), ^{
        DMAboutThen(dismiss, moreInfo)();
    })];
    [pOverview addSubview:DMAboutClassicPushButton(@"Software Update…", CGRectMake(P.rightColLeft + 122.0, btnY, 126.0, 32.0), ^{
        DMAboutThen(dismiss, ^{ DMOpenURL(@"prefs:root=General&path=SOFTWARE_UPDATE_LINK", @"about classic software update"); })();
    })];
    [card addSubview:pOverview];

    // ==== Page 1: Displays ====
    UIView *pDisplays = [[UIView alloc] initWithFrame:pageFrame];
    pDisplays.hidden = YES;
    NSArray<UIScreen *> *screens = [UIScreen screens];
    NSUInteger scrCount = MIN((NSUInteger)2, MAX((NSUInteger)1, screens.count));
    CGFloat colW = W / (CGFloat)scrCount;
    for (NSUInteger si = 0; si < scrCount; si++) {
        UIScreen *sc = screens[si];
        CGFloat cx = colW * si + colW * 0.5;
        if (si == 0) {
            UIImageView *dp = [[UIImageView alloc] initWithImage:ipadPicture];
            CGFloat scK = MIN(1.0, 126.0 / MAX(1.0, ipadPicture.size.width));
            dp.frame = CGRectMake(round(cx - ipadPicture.size.width * scK * 0.5), 34.0, round(ipadPicture.size.width * scK), round(ipadPicture.size.height * scK));
            [pDisplays addSubview:dp];
        } else {
            UIImageView *ext = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"display" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:64.0 weight:UIImageSymbolWeightThin]]];
            ext.tintColor = DMAboutCCol(primaryText);
            ext.frame = CGRectMake(round(cx - 48.0), 38.0, 96.0, 82.0);
            ext.contentMode = UIViewContentModeScaleAspectFit;
            [pDisplays addSubview:ext];
        }
        UILabel *dn = [[UILabel alloc] initWithFrame:CGRectMake(colW * si + 16.0, 146.0, colW - 32.0, 20.0)];
        dn.font = [UIFont systemFontOfSize:14.5 weight:UIFontWeightSemibold];
        dn.textColor = DMAboutCCol(primaryText);
        dn.textAlignment = NSTextAlignmentCenter;
        BOOL proMotion = sc.maximumFramesPerSecond >= 120;
        dn.text = (si == 0) ? (proMotion ? @"Built-in Liquid Retina Display" : @"Built-in Retina Display") : @"External Display";
        [pDisplays addSubview:dn];

        CGSize npx = sc.nativeBounds.size;
        NSString *inch = (si == 0) ? DMScreenInches(DMMG(@"marketing-name")) : nil;
        NSString *resLine = inch.length
            ? [NSString stringWithFormat:@"%@-inch (%.0f × %.0f)", inch, MAX(npx.width, npx.height), MIN(npx.width, npx.height)]
            : [NSString stringWithFormat:@"%.0f × %.0f pixels", MAX(npx.width, npx.height), MIN(npx.width, npx.height)];
        NSString *hzLine = proMotion ? @"ProMotion up to 120 Hz" : [NSString stringWithFormat:@"%ld Hz Refresh Rate", (long)MAX(60, sc.maximumFramesPerSecond)];
        UILabel *ds = [[UILabel alloc] initWithFrame:CGRectMake(colW * si + 16.0, 170.0, colW - 32.0, 38.0)];
        ds.numberOfLines = 2;
        ds.font = [UIFont systemFontOfSize:11.5];
        ds.textColor = DMAboutCCol(secondaryText);
        ds.textAlignment = NSTextAlignmentCenter;
        ds.text = [NSString stringWithFormat:@"%@\n%@", resLine, hzLine];
        [pDisplays addSubview:ds];
    }
    [pDisplays addSubview:DMAboutClassicPushButton(@"Display Settings…", CGRectMake(W - 154.0, btnY, 132.0, 32.0), ^{
        DMAboutThen(dismiss, ^{
            if (screens.count > 1) DMDispSettingsOpenIPad(nil);
            else DMOpenURL(@"prefs:root=DISPLAY", @"about classic display settings");
        })();
    })];
    [card addSubview:pDisplays];

    // ==== Page 2: Storage ====
    UIView *pStorage = [[UIView alloc] initWithFrame:pageFrame];
    pStorage.hidden = YES;
    UIImageView *drv = [[UIImageView alloc] initWithImage:DMAboutClassicDriveIcon(72.0)];
    drv.frame = CGRectMake(36.0, 58.0, 72.0, 72.0);
    [pStorage addSubview:drv];

    UILabel *drvLbl = [[UILabel alloc] initWithFrame:CGRectMake(24.0, 134.0, 96.0, 18.0)];
    drvLbl.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightSemibold];
    drvLbl.textColor = DMAboutCCol(primaryText);
    drvLbl.textAlignment = NSTextAlignmentCenter;
    drvLbl.text = @"iPad";
    [pStorage addSubview:drvLbl];

    CGFloat barX = 132.0, barW = W - barX - 36.0;
    UILabel *stSum = [[UILabel alloc] initWithFrame:CGRectMake(barX, 66.0, barW - 96.0, 18.0)];
    stSum.font = [UIFont monospacedDigitSystemFontOfSize:12.0 weight:UIFontWeightMedium];
    stSum.textColor = DMAboutCCol(primaryText);
    stSum.text = DMStorageString() ?: @"Calculating storage…";
    [pStorage addSubview:stSum];
    card.storageSummaryLbl = stSum;

    [pStorage addSubview:DMAboutClassicPushButton(@"Manage…", CGRectMake(W - 36.0 - 84.0, 60.0, 84.0, 30.0), ^{
        DMAboutThen(dismiss, ^{ DMOpenURL(@"prefs:root=General&path=STORAGE_MGMT", @"about classic storage manage"); })();
    })];

    UIView *stTrack = [[UIView alloc] initWithFrame:CGRectMake(barX, 96.0, barW, 20.0)];
    stTrack.backgroundColor = [UIColor tertiarySystemFillColor];
    stTrack.layer.cornerRadius = 5.0;
    stTrack.layer.borderWidth = 0.5;
    stTrack.layer.borderColor = DMAboutCCol(divider).CGColor;
    stTrack.clipsToBounds = YES;
    [pStorage addSubview:stTrack];
    card.storageTrackView = stTrack;

    UIView *stFill = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 20.0)];
    stFill.backgroundColor = [UIColor systemBlueColor];
    [stTrack addSubview:stFill];
    card.storageUsedFill = stFill;

    UILabel *apfsNote = [[UILabel alloc] initWithFrame:CGRectMake(barX, 124.0, barW, 16.0)];
    apfsNote.font = [UIFont systemFontOfSize:11.0];
    apfsNote.textColor = DMAboutCCol(secondaryText);
    apfsNote.text = @"APFS Encrypted Flash Storage";
    [pStorage addSubview:apfsNote];
    [card addSubview:pStorage];

    // Off-main-thread storage capacity read (0 ms main-thread block)
    __weak DMAboutClassicCardView *weakCard = card;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSURL *u = [NSURL fileURLWithPath:@"/private/var/mobile"];
        NSDictionary *vals = [u resourceValuesForKeys:@[NSURLVolumeTotalCapacityKey, NSURLVolumeAvailableCapacityForImportantUsageKey, NSURLVolumeAvailableCapacityKey] error:nil];
        uint64_t tot = [vals[NSURLVolumeTotalCapacityKey] unsignedLongLongValue];
        uint64_t av = [vals[NSURLVolumeAvailableCapacityForImportantUsageKey] ?: vals[NSURLVolumeAvailableCapacityKey] unsignedLongLongValue];
        double frac = MSBDClassicStorageFraction(tot, av);
        char bAvail[40], bTot[40];
        MSBDFormatBytes(av, bAvail, sizeof(bAvail));
        MSBDFormatBytes(tot, bTot, sizeof(bTot));
        NSString *line = tot > 0 ? [NSString stringWithFormat:@"%s available of %s", bAvail, bTot] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            DMAboutClassicCardView *c = weakCard;
            if (!c) return;
            if (line) c.storageSummaryLbl.text = line;
            c.storageUsedFill.frame = CGRectMake(0, 0, round(c.storageTrackView.bounds.size.width * frac), 20.0);
        });
    });

    // ==== Page 3: Memory ====
    UIView *pMemory = [[UIView alloc] initWithFrame:pageFrame];
    pMemory.hidden = YES;
    CGFloat ramDiam = 108.0;
    UIView *ramCircle = [[UIView alloc] initWithFrame:CGRectMake(round(P.leftColWidth * 0.52 - ramDiam * 0.5), 62.0, ramDiam, ramDiam)];
    ramCircle.layer.cornerRadius = ramDiam * 0.5;
    ramCircle.backgroundColor = DMAboutCCol(toolbar);
    ramCircle.layer.borderWidth = 2.0;
    ramCircle.layer.borderColor = DMAboutCCol(divider).CGColor;
    UILabel *ramBig = [[UILabel alloc] initWithFrame:ramCircle.bounds];
    ramBig.font = [UIFont systemFontOfSize:24.0 weight:UIFontWeightSemibold];
    ramBig.textColor = DMAboutCCol(primaryText);
    ramBig.textAlignment = NSTextAlignmentCenter;
    ramBig.text = DMMemoryString() ?: @"RAM";
    [ramCircle addSubview:ramBig];
    [pMemory addSubview:ramCircle];
    card.ramCircleView = ramCircle;

    UILabel *memTitle = [[UILabel alloc] initWithFrame:CGRectMake(P.rightColLeft, 48.0, P.rightColWidth, 20.0)];
    memTitle.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightSemibold];
    memTitle.textColor = DMAboutCCol(primaryText);
    NSString *chip = DMChipName() ?: @"";
    BOOL isUnified = [chip hasPrefix:@"Apple M"] || (chip.length >= 2 && [chip characterAtIndex:0] == 'M' && [chip characterAtIndex:1] >= '1' && [chip characterAtIndex:1] <= '9');
    memTitle.text = isUnified ? [NSString stringWithFormat:@"%@ Unified Memory", DMMemoryString() ?: @""] : [NSString stringWithFormat:@"%@ High-Speed iPad Memory", DMMemoryString() ?: @""];
    [pMemory addSubview:memTitle];

    UILabel *memSub = [[UILabel alloc] initWithFrame:CGRectMake(P.rightColLeft, 70.0, P.rightColWidth, 16.0)];
    memSub.font = [UIFont systemFontOfSize:11.5];
    memSub.textColor = DMAboutCCol(secondaryText);
    memSub.text = @"Your iPad contains integrated on-package memory.";
    [pMemory addSubview:memSub];

    UILabel *memStats = [[UILabel alloc] initWithFrame:CGRectMake(P.rightColLeft, 98.0, P.rightColWidth, 110.0)];
    memStats.numberOfLines = 6;
    memStats.font = [UIFont monospacedSystemFontOfSize:11.5 weight:UIFontWeightRegular];
    memStats.textColor = DMAboutCCol(primaryText);
    [pMemory addSubview:memStats];
    card.memoryBreakdownLbl = memStats;
    [card refreshMemoryTab];
    [card addSubview:pMemory];

    // ==== Page 4: Support ====
    UIView *pSupport = [[UIView alloc] initWithFrame:pageFrame];
    pSupport.hidden = YES;
    CGFloat sLeftX = 48.0, sRightX = round(W * 0.52), sColW = round(W * 0.42);
    UILabel *sH1 = [[UILabel alloc] initWithFrame:CGRectMake(sLeftX, 36.0, sColW, 20.0)];
    sH1.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightBold];
    sH1.textColor = DMAboutCCol(primaryText);
    sH1.text = @"iPadOS Resources";
    [pSupport addSubview:sH1];

    [pSupport addSubview:DMAboutClassicPushButton(@"iPad User Guide…", CGRectMake(sLeftX, 66.0, 146.0, 30.0), ^{
        DMAboutThen(dismiss, ^{ DMOpenURL(@"https://support.apple.com/guide/ipad", @"about classic user guide"); })();
    })];
    [pSupport addSubview:DMAboutClassicPushButton(@"iPadOS Support…", CGRectMake(sLeftX, 102.0, 146.0, 30.0), ^{
        DMAboutThen(dismiss, ^{ DMOpenURL(@"https://support.apple.com/ipad", @"about classic ipad support"); })();
    })];

    UILabel *sH2 = [[UILabel alloc] initWithFrame:CGRectMake(sRightX, 36.0, sColW, 20.0)];
    sH2.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightBold];
    sH2.textColor = DMAboutCCol(primaryText);
    sH2.text = @"Hardware & Diagnostics";
    [pSupport addSubview:sH2];

    [pSupport addSubview:DMAboutClassicPushButton(@"Specifications…", CGRectMake(sRightX, 66.0, 146.0, 30.0), ^{
        DMAboutThen(dismiss, ^{ DMOpenURL(@"https://support.apple.com/specs/ipad", @"about classic specs"); })();
    })];
    [pSupport addSubview:DMAboutClassicPushButton(@"Service & Coverage…", CGRectMake(sRightX, 102.0, 146.0, 30.0), ^{
        DMAboutThen(dismiss, ^{ DMOpenURL(@"https://checkcoverage.apple.com", @"about classic service"); })();
    })];
    [pSupport addSubview:DMAboutClassicPushButton(@"Report a Problem…", CGRectMake(sRightX, 138.0, 146.0, 30.0), ^{
        DMAboutThen(dismiss, ^{
            CFPropertyListRef e = CFPreferencesCopyValue(CFSTR("windowEngine"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            NSString *eng = (e && CFGetTypeID(e) == CFStringGetTypeID()) ? [(__bridge NSString *)e copy] : nil;
            if (e) CFRelease(e);
            NSURL *u = MSBDReportProblemURL(eng);
            if (u) DMOpenURL(u.absoluteString, @"about classic report problem");
        })();
    })];

    UILabel *twFooter = [[UILabel alloc] initWithFrame:CGRectMake(36.0, (H - TB) - 34.0, W - 72.0, 18.0)];
    twFooter.font = [UIFont systemFontOfSize:11.0];
    twFooter.textColor = DMAboutCCol(secondaryText);
    twFooter.textAlignment = NSTextAlignmentCenter;
    NSString *msbdVer = DMPackageVersion(@"com.besiktasliseba.macstatusbaranddock") ?: @"(unknown)";
    twFooter.text = [NSString stringWithFormat:@"MacStatusBar&Dock %@  •  %@", msbdVer, DMJailbreakTitle() ?: @"Rootless"];
    [pSupport addSubview:twFooter];
    [card addSubview:pSupport];

    card.pages = @[pOverview, pDisplays, pStorage, pMemory, pSupport];
    [card selectTabIndex:0];

    DMAboutParts *parts = [DMAboutParts new];
    parts.win = win; parts.card = card; parts.titleArea = toolbar; parts.redDot = red; parts.unlitDots = unlit; parts.classic = YES; parts.corner = M->corner;
    return parts;
}
static void DMShowClassicAboutWindow(UIView *host, UIImage *ipadPicture, NSString *modelTitle, NSString *modelSubtitle,
                                     NSArray<NSArray *> *groups, NSAttributedString *virtNote, dispatch_block_t moreInfo) {
    UIControl *o = DMMakeOverlay(host, 0.0);
    DMAboutPresentPanel(o, DMAboutClassicBuild(o.bounds.size, o.overrideUserInterfaceStyle, ipadPicture, modelTitle, modelSubtitle, groups, virtNote, moreInfo, DMAboutPanelDismiss()), 30.0);
}

// ==== END SECTION: AboutClassic ====

// ---- About This iPad as a window of its own (174, 1.8.9.9) ----
// On the iPad's own screen About This iPad is one of our own windows, as macOS's About This Mac: moved by its top and by its background, on the
// Mac Switcher desktop it was opened on (the switcher takes our windows along, kMSWNativeDeskKey), in the windows' order (behind the app windows
// when an app is touched, in front again when it is), no resize, no minimize, no zoom. Its look is 1.8.9.8's: the same parts (DMAboutBuildModern,
// DMAboutClassicBuild) and the same 0.12 s fade in. The menu bar shows "Finder" while it is the active window (our system app).
MSBD_INTERNAL NSArray<DMNativeWindow *> *MSBDCoreNativeWindows(void);     // (StatusBar.x: the windows of this desktop)
MSBD_INTERNAL NSArray<DMNativeWindow *> *MSBDCoreMSWAwayNatives(void);    // (StatusBar.x: those of the other desktops)
MSBD_INTERNAL UIUserInterfaceStyle MSBDMenu_DMSystemInterfaceStyle(void);
@interface DMAboutWindow : DMNativeWindow
@property (nonatomic, strong) DMAboutParts *parts;
- (instancetype)initWithParts:(DMAboutParts *)parts;
@end
static __weak DMAboutWindow *gAboutWindow;   // (the one open: chosen again, it comes forward -- AboutWindowMove.h MSBDAboutReopen)
@implementation DMAboutWindow {
    BOOL _lit;   // (active: its red light lit)
}
- (instancetype)initWithParts:(DMAboutParts *)parts {
    CGSize s = parts.win.bounds.size;
    self = [super initWithTitle:@"About This iPad" frame:CGRectMake(0, 0, s.width, s.height)];
    if (!self) return nil;
    _parts = parts; _lit = YES;
    self.minSize = s;   // (its own size: the windows' least size would have widened it)
    self.resizable = NO; self.minimizable = NO; self.drawsOwnFrame = YES; self.movableByWindowBackground = YES;
    self.appName = @"Finder";
    parts.win.frame = self.bounds;
    [self addSubview:parts.win];
    self.onActiveChanged = ^(DMNativeWindow *w, BOOL active) { [(DMAboutWindow *)w dm_lit:active]; };
    return self;
}
- (UIView *)dm_titleArea { return self.parts.titleArea; }
- (void)layoutSubviews {
    [super layoutSubviews];
    UIView *win = self.parts.win;
    if (win && !CGRectEqualToRect(win.frame, self.bounds)) {   // (smaller only when the desktop is: AboutWindowMove.h; its shadow with it)
        win.frame = self.bounds;
        win.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:win.bounds cornerRadius:self.parts.corner].CGPath;
    }
    [self bringSubviewToFront:win];
}
// (macOS: the lights of an inactive window are grey; the red one is lit again with the window)
- (void)dm_lit:(BOOL)active {
    _lit = active;
    UIView *red = self.parts.redDot;
    if (!red) return;
    red.backgroundColor = active ? DMLightColor(0) : DMAboutCol(lightOff);
    red.layer.borderColor = (active ? [UIColor colorWithWhite:0.0 alpha:(self.parts.classic ? 0.14 : 0.12)] : [DMAboutCol(lightOffEdge) resolvedColorWithTraitCollection:self.traitCollection]).CGColor;
}
// (Light / Dark while it is open: the colours drawn into its layers again -- the Classic card does its own, DMAboutClassicCardView)
- (void)traitCollectionDidChange:(UITraitCollection *)previous {
    [super traitCollectionDidChange:previous];
    if (!self.parts.classic) {
        self.parts.card.layer.borderColor = [DMAboutCol(edge) resolvedColorWithTraitCollection:self.traitCollection].CGColor;
        for (UIView *dot in self.parts.unlitDots) dot.layer.borderColor = [DMAboutCol(lightOffEdge) resolvedColorWithTraitCollection:self.traitCollection].CGColor;
    }
    [self dm_lit:_lit];
}
// (opening: 1.8.9.8's fade in, 0.12 s, no scale -- the same with Reduce Motion: a fade only)
- (void)show {
    BOOL opening = self.superview == nil;
    [super show];
    if (!opening || !self.superview) return;
    [self.layer removeAllAnimations];
    self.transform = CGAffineTransformIdentity;
    self.alpha = 0.0;
    [UIView animateWithDuration:0.12 animations:^{ self.alpha = 1.0; }];
}
// Its keys, as 1.8.9.8's (and macOS's): Esc and Command-W close it; Command-M does nothing (no minimize); Classic: Command-1...5 pick a tab.
- (BOOL)dm_handleKey:(UIKey *)key {
    UIKeyModifierFlags m = key.modifierFlags & (UIKeyModifierCommand | UIKeyModifierShift | UIKeyModifierAlternate | UIKeyModifierControl);
    long c = MSBDCommandKeyOf(key, (long)key.keyCode, (m & UIKeyModifierCommand) != 0);
    if ((m == 0 && c == UIKeyboardHIDUsageKeyboardEscape) || (m == UIKeyModifierCommand && c == UIKeyboardHIDUsageKeyboardW)) { [self close]; return YES; }
    if (m == UIKeyModifierCommand && c == UIKeyboardHIDUsageKeyboardM) { [self minimize]; return YES; }
    if (self.parts.classic && m == UIKeyModifierCommand && c >= UIKeyboardHIDUsageKeyboard1 && c <= UIKeyboardHIDUsageKeyboard5 && [self.parts.card isKindOfClass:[DMAboutClassicCardView class]]) {
        [(DMAboutClassicCardView *)self.parts.card selectTabIndex:c - UIKeyboardHIDUsageKeyboard1];
        return YES;
    }
    return NO;
}
- (BOOL)accessibilityPerformEscape { [self close]; return YES; }
- (BOOL)dm_isLit { return _lit; }
@end
// (the debug trigger "aboutstate": the open window's state in the log -- the device rows of 174 read it)
MSBD_INTERNAL NSNumber *MSBDCoreMSWNativeDeskOf(DMNativeWindow *w);   // (StatusBar.x: the Mac Switcher desktop it belongs to)
MSBD_INTERNAL void MSBDSystemMenusLogAboutState(void) {
    DMAboutWindow *w = gAboutWindow;
    BOOL here = w && [MSBDCoreNativeWindows() containsObject:w], away = w && [MSBDCoreMSWAwayNatives() containsObject:w];
    if (!w || (!here && !away)) { DMLog(@"[about] state: no window open"); return; }
    DMLog([NSString stringWithFormat:@"[about] state: open %@ (%@) frame %@ on the desktop %@ of the Mac Switcher desktop %@; resizable %d minimizable %d movable %d own frame %d; lit %d alpha %.2f hidden %d in a window %d",
           here ? @"here" : @"away", w.parts.classic ? @"Classic" : @"Modern", NSStringFromCGRect(w.frame), NSStringFromCGRect(MSBDNativeDesktop()), MSBDCoreMSWNativeDeskOf(w) ?: @"-",
           w.resizable, w.minimizable, w.movableByWindowBackground, w.drawsOwnFrame, [w dm_isLit], w.alpha, w.hidden, w.window != nil]);
}
// Apple menu > About This iPad on the iPad's screen: the window (YES), or NO for 1.8.9.8's panel (AboutWindowMove.h MSBDAboutAsWindow says why).
static BOOL DMAboutOpenAsWindow(UIView *host, BOOL classic, UIImage *picture, NSString *title, NSString *subtitle, NSArray<NSArray *> *groups,
                                NSAttributedString *note, dispatch_block_t moreInfo) {
    UIScreen *scr = host.window.screen;
    int shipped = MSBD_ABOUT_WINDOW_SHIPPED, skipped = MSBDCrashSkipped(MSBD_ABOUT_WINDOW_PIECE) ? 1 : 0, other = (scr && scr != [UIScreen mainScreen]) ? 1 : 0;
#if MSBD_EXT15
    if (DM_EXT15 && MSBExt15IsTVView(host)) other = 1;   // (the iPadOS 15 TV desktop's Apple menu: its host is the TV's menu window itself, whose own -window can be nil)
#endif
    int early = shipped && !skipped && !other;
    int may = early ? (MSBDNativeMayOpen(@"About This iPad") ? 1 : 0) : 1;
    int layer = (early && may) ? (MSBDNativeHost() != nil) : 1;
    const char *why = NULL;
    if (!MSBDAboutAsWindow(shipped, skipped, other, may, layer, &why)) {
        DMLog([NSString stringWithFormat:@"[about] as the panel over the windows: %s", why ?: "-"]);
        return NO;
    }
    DM_FEATURE_MARK("about-window");
    DMAboutWindow *open = gAboutWindow;
    BOOL here = open && [MSBDCoreNativeWindows() containsObject:open];
    NSArray *away = MSBDCoreMSWAwayNatives();
    BOOL there = open && [away containsObject:open];
    switch (MSBDAboutReopen(here || there, here, open.parts.classic == classic)) {
        case 1:
            DMCloseOverlay();
            [open activate];
            DMLog(@"[about] already open on this desktop: brought forward");
            return YES;
        case 2:
            if (there && [away isKindOfClass:[NSMutableArray class]]) [(NSMutableArray *)away removeObjectIdenticalTo:open];   // (never back with its desktop)
            [open close];
            DMLog(here ? @"[about] the open one is of the other style: closed, a new one" : @"[about] the open one is on another desktop: closed there, a new one here");
            break;
        default: break;
    }
    DMCloseOverlay();   // (the Apple menu goes, as when the panel took its place)
    CGRect desk = MSBDNativeDesktop();
    __block __weak DMAboutWindow *made = nil;
    DMAboutDismiss dismiss = ^(dispatch_block_t then) {   // (its red light, More Info..., a Classic button: the window closes, then the button's part)
        [made close];
        if (then) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), then);
    };
    UIUserInterfaceStyle st = MSBDMenu_DMSystemInterfaceStyle();
    DMAboutParts *parts = classic ? DMAboutClassicBuild(desk.size, st, picture, title, subtitle, groups, note, moreInfo, dismiss)
                                  : DMAboutBuildModern(desk.size, st, picture, title, subtitle, groups, note, moreInfo, dismiss);
    DMAboutWindow *w = [[DMAboutWindow alloc] initWithParts:parts];
    made = w;
    CGSize s = w.bounds.size;   // (centred on the desktop, below the menu bar)
    w.frame = CGRectMake(round(CGRectGetMidX(desk) - s.width / 2.0), round(MAX(CGRectGetMinY(desk), CGRectGetMidY(desk) - s.height / 2.0)), s.width, s.height);
    [w show];
    if (![MSBDCoreNativeWindows() containsObject:w]) {
        DMLog(@"[about] the window did not open (no native windows' host): the panel instead");
        return NO;
    }
    gAboutWindow = w;
    DMLog([NSString stringWithFormat:@"[about] opened as a window (%@) at %@ on the desktop %@", classic ? @"Classic" : @"Modern", NSStringFromCGRect(w.frame), NSStringFromCGRect(desk)]);
    return YES;
}

static void DMShowAbout(UIView *host) {
    NSArray *hw = DMAboutHardwareRows(), *jb = DMAboutJailbreakRows();
    DMLog([NSString stringWithFormat:@"[about] shown: %lu hardware rows, %lu jailbreak rows", (unsigned long)hw.count, (unsigned long)jb.count]);
    for (NSArray *pair in [hw arrayByAddingObjectsFromArray:jb])
        DMLog([NSString stringWithFormat:@"[about]   %@: %@", pair[0], [pair[0] isEqualToString:@"Serial number"] ? @"(hidden in log)" : pair[1]]);
    BOOL homeButton = DMHardwareHasHomeButton() || DMTestFlag("/tmp/msb-about-homebutton");   // (debug: a Home button iPad's picture on any iPad)
    id front = DMMG(@"DeviceColor"), edge = DMMG(@"DeviceEnclosureColor");
    int frontLight = DMMGColorIsLight(front), edgeLight = DMMGColorIsLight(edge);
    DMLog([NSString stringWithFormat:@"[about] picture: %@ iPad drawn (Home button by model: %d; MobileGestalt HomeButtonType %@, DeviceColor %@, DeviceEnclosureColor %@)",
           homeButton ? @"a Home button" : @"a Face ID", homeButton, DMMG(@"HomeButtonType") ?: @"-", front ?: @"-", edge ?: @"-"]);
    NSString *title = nil, *subtitle = nil;
    DMAboutNames(&title, &subtitle);
    BOOL classic = gAboutStyleClassic && !DMCtorSkip("aboutClassic");
    UIImage *picture = DMAboutIPadPicture(homeButton, frontLight, edgeLight);
    NSAttributedString *note = DMAboutVirtualizationNote();
    dispatch_block_t moreInfo = ^{ DMAbout(); };
    if (DMAboutOpenAsWindow(host, classic, picture, title, subtitle, @[hw, jb], note, moreInfo)) return;   // (174: a window of its own; else the panel)
    if (classic) DMShowClassicAboutWindow(host, picture, title, subtitle, @[hw, jb], note, moreInfo);
    else DMShowAboutWindow(host, picture, title, subtitle, @[hw, jb], note, moreInfo);
}


static NSString *DMBytesString(unsigned long long bytes) {
    return [NSByteCountFormatter stringFromByteCount:(long long)bytes countStyle:NSByteCountFormatterCountStyleFile];
}

static NSArray *DMAppAboutRows(SBApplication *app, id proxy) {
    NSString *bid = [app bundleIdentifier];
    NSMutableArray *rows = [NSMutableArray array];
    void (^add)(NSString *, NSString *) = ^(NSString *label, NSString *value) {
        if (value.length) [rows addObject:@[label, value]];
    };
    NSString *vendor = DMCall(proxy, @"vendorName");
    NSString *type = DMCall(proxy, @"applicationType");
    unsigned long long itemID = [DMCall(proxy, @"itemID") unsignedLongLongValue];
    unsigned long long appBytes = [DMCall(proxy, @"staticDiskUsage") unsignedLongLongValue];
    unsigned long long dataBytes = [DMCall(proxy, @"dynamicDiskUsage") unsignedLongLongValue];
    NSString *minOS = DMCall(proxy, @"minimumSystemVersion");
    int pid = DMPidForApp(app);
    uint64_t footprint = DMFootprintBytes(pid);

    add(@"Developer", vendor);
    add(@"Bundle ID", bid);
    add(@"Source", [type isEqualToString:@"System"] ? @"System App" : (itemID ? @"App Store" : @"Sideloaded"));
    if (appBytes > 8192 && dataBytes > 8192)
        add(@"Size", [NSString stringWithFormat:@"%@ app, %@ data", DMBytesString(appBytes), DMBytesString(dataBytes)]);
    else if (appBytes > 8192)
        add(@"Size", [DMBytesString(appBytes) stringByAppendingString:@" app"]);
    add(@"Memory", footprint ? [NSString stringWithFormat:@"%@ in use now", DMBytesString(footprint)] : nil);
    add(@"Process ID", pid > 0 ? [NSString stringWithFormat:@"%d", pid] : nil);
    add(@"Requires", minOS ? [NSString stringWithFormat:@"iPadOS %@ or later", minOS] : nil);
    add(@"App Store ID", itemID ? [NSString stringWithFormat:@"%llu", itemID] : nil);
    return rows;
}

static void DMShowAppAbout(UIView *host, SBApplication *app) {
    NSString *bid = [app bundleIdentifier];
    id proxy = DMProxyForBundle(bid);
    NSString *name = [app displayName] ?: DMCall(proxy, @"localizedName") ?: bid;
    NSString *version = DMCall(proxy, @"shortVersionString");
    NSString *build = DMCall(proxy, @"bundleVersion");
    NSString *subtitle = version.length
        ? ((build.length && ![build isEqualToString:version])
              ? [NSString stringWithFormat:@"Version %@ (%@)", version, build]
              : [NSString stringWithFormat:@"Version %@", version])
        : nil;
    NSArray *rows = DMAppAboutRows(app, proxy);
    DMLog([NSString stringWithFormat:@"[appabout] %@: %lu rows, proxy %@", bid, (unsigned long)rows.count, proxy ? @"ok" : @"MISSING"]);

    UIImageView *icon = [[UIImageView alloc] initWithFrame:CGRectMake(0, 0, 72.0, 72.0)];
    icon.accessibilityIgnoresInvertColors = YES;
    icon.image = DMAppIcon(bid);
    icon.backgroundColor = icon.image ? nil : [UIColor tertiarySystemFillColor];
    MSBDAppIconClipLayer(icon.layer, 72.0, 72.0 * 0.225);   // (the stock corner, or the icon theme engine's shape: common/AppIconClip.h)

    // Same idea as AppData's "Open in Filza": jump to the app's data folder if Filza is installed.
    NSURL *dataURL = DMCall(proxy, @"dataContainerURL");
    BOOL filza = dataURL.path.length &&
        [[UIApplication sharedApplication] canOpenURL:[NSURL URLWithString:@"filza://"]];
    NSString *secondTitle = filza ? @"Open Data in Filza" : nil;
    dispatch_block_t secondAction = filza ? ^{
        DMOpenURL([@"filza://view" stringByAppendingString:dataURL.path], @"open data in filza");
    } : nil;

    DMShowInfoPanel(host, icon, name, subtitle, @[ @{@"rows": rows} ], secondTitle, secondAction);
}


// ==== END SECTION: About ====

// ==== SECTION: AudioMenu ====
// ---- Audio menu (right of Window): master mixing switch, plus one volume slider per currently-audio-playing app --------------------------------
// MixAudio (a separate tweak) hooks AVPlayer/AVAudioPlayer/AVAudioEngine inside every app and applies a per-bundle-ID multiplier.
//
// ROOT CAUSE FOUND LIVE (2026-09-23, real report: YouTube + Spotify genuinely mixing, Audio menu still said "no apps playing" -- the SAME
// bug reported once before and thought fixed by a staleness-timer change; that fix addressed a real secondary issue but not this one).
// Confirmed by inspecting a real app's container on-device: MA_VOL_DOMAIN / MA_NOWPLAYING_DOMAIN, both plain CFPreferences domains with
// kCFPreferencesAnyHost, do NOT actually behave as a shared location when written from inside a sandboxed app. cfprefsd silently redirects
// an app's write for an arbitrary (non-own-bundle) domain into that app's OWN container (.../Containers/Data/Application/<uuid>/Library/
// Preferences/<domain>.plist) -- found Spotify's own now-playing timestamp sitting ONLY there, never in the real shared location SpringBoard
// reads from (confirmed empty: /var/mobile/Library/Preferences has no such file at all). SpringBoard runs unsandboxed with its real home
// there, so it can never see what a sandboxed app "wrote to the shared domain" -- the domain was never actually shared to begin with. This
// also meant the per-app volume multiplier was silently non-functional the same way (the slider never got to appear to prove it, since the
// menu never had any candidate apps), just undiscovered until now.
//
// FIX: both directions moved off CFPreferences custom-domain sharing onto Darwin notify state (notifyd is a real system daemon, not
// container-scoped -- this is exactly the mechanism the mixAudio on/off toggle already used successfully this whole time, which is why THAT
// one never had this bug). Each app now posts its own "I'm playing, as of now" timestamp, and reads its own current volume multiplier, under
// names hashed from its own bundle ID (com.besiktasliseba.mixaudio.nowplaying.<hash> / com.besiktasliseba.mixaudio.setvolume.<hash>, the latter reusing the name
// already used for the reapply trigger). SpringBoard checks each currently-running app's exact name directly instead of trying to enumerate
// a shared domain's keys (which was never possible with notify state anyway, and was the actual dead end here). MA_VOL_DOMAIN is kept as
// SpringBoard's OWN bookkeeping only now (a slider's starting position across a respring) -- a same-process round trip, never crossing the
// sandbox boundary, so it stays reliable for that narrower purpose.

// Live, uncached (see DMLoadPrefs's own comment on why): whether MixAudio's "let apps play together" switch is currently on.
static BOOL DMMixAudioOn(void) {
    BOOL mix = YES;
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("mixAudio"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (v) { if (CFGetTypeID(v) == CFBooleanGetTypeID()) mix = CFBooleanGetValue(v); CFRelease(v); }
    return mix;
}
// Requirement: the Audio menu should only be in the status bar while at least one app is playing audio. The system's own audio controller keeps
// exactly that flag (AVSystemController_AudioIsPlayingSomewhereAttribute; checked live on the M1: YES while Spotify plays), read through the
// shared controller's getter -- no subscription, nothing set. Its per-app list (PlayingSessionsDescription) comes back nil when asked this
// way, so which apps are listed inside the menu still comes from MixAudio for now. Read once a second from the 0.2 s tick (it is a call to
// the media server, so not on every tick). The title appears as soon as something plays and goes only after 3 s of silence, so a track
// change or a short gap doesn't make it blink, and never while a menu is open. If the controller can't be reached, it stays shown as before.
// The flag alone decides the title (common/AudioTitle.h, 1.7.8): a session the list calls playing may make no sound -- a muted preview in
// Spotify's home feed showed the title on the A12Z, flag 0 -- and the list decides only where the flag gives no answer.
#include "../common/IdlePulse.h"   // (the slack of a look at rest: MSBD_IDLE_SLACK)
#include "../common/AudioTitle.h"
static BOOL gAudioTabShown = NO;
// Which apps are playing, straight from the same controller: "PlayingSessionsDescriptionAttribute" (that is the constant's real string -- the
// symbol is named AVSystemController_PlayingSessionsDescriptionAttribute, but asking by the symbol's name returns nil) is a list of
// { ClientPID, AudioSessionID, ... } for every session playing right now. Checked live on the M1: Spotify alone, then Spotify + YouTube, then
// Spotify, then nothing, exactly following what was played and paused. Readable with a plain getter, no notification subscription needed.
// Each PID is matched to its app through FrontBoard's process list. Web audio plays from WebKit's own helper processes, not from the app
// showing the page: a WebKit process counts for the app RunningBoard names as its host (Safari, or the app with the in-app browser), else for
// Safari when Safari is running (see DMAudioWebKitHosts).
static NSArray<NSString *> *gAudioPlayingBundleIDs = nil;   // nil until the controller has answered once
static NSDictionary<NSNumber *, NSString *> *gDMAudioPidToBundle = nil;   // every app process's pid -> bundle ID, as of the last check
static NSSet<NSString *> *gDMAudioWebOnly = nil;   // apps heard only through WebKit's processes (their level can't be changed, F13)
extern int proc_name(int pid, void *buffer, uint32_t buffersize);
// (F13: which app a WebKit process plays for. RunningBoard knows the app that hosts it; asked on the audio queue only (it is a question to
// runningboardd), once per WebKit process. 0 = not a WebKit process, or no answer: then the old guess -- Safari, if Safari is running -- is used.)
static int DMAudioHostPid(int pid) {
    Class idClass = objc_getClass("RBSProcessIdentifier"), handleClass = objc_getClass("RBSProcessHandle");
    SEL withPid = NSSelectorFromString(@"identifierWithPid:"), forId = NSSelectorFromString(@"handleForIdentifier:error:"), pidSel = NSSelectorFromString(@"pid");
    if (![idClass respondsToSelector:withPid] || ![handleClass respondsToSelector:forId]) return 0;
    id ident = ((id (*)(id, SEL, int))objc_msgSend)(idClass, withPid, pid);
    id handle = ident ? ((id (*)(id, SEL, id, NSError **))objc_msgSend)(handleClass, forId, ident, NULL) : nil;
    id host = DMCall(handle, @"hostProcess");
    if (!host || ![host respondsToSelector:pidSel]) return 0;
    int h = ((int (*)(id, SEL))objc_msgSend)(host, pidSel);
    return h > 0 && h != pid ? h : 0;
}
static NSDictionary<NSNumber *, NSNumber *> *DMAudioWebKitHosts(id sessions) {   // (audio queue only) WebKit pid -> host app pid
    static NSMutableDictionary<NSNumber *, NSNumber *> *cache;
    if (!cache) cache = [NSMutableDictionary dictionary];
    NSMutableDictionary<NSNumber *, NSNumber *> *out = [NSMutableDictionary dictionary];
    if (![sessions isKindOfClass:[NSArray class]]) return out;
    for (NSDictionary *session in (NSArray *)sessions) {
        if (![session isKindOfClass:[NSDictionary class]]) continue;
        int pid = [session[@"ClientPID"] intValue];
        if (pid <= 0) continue;
        NSNumber *host = cache[@(pid)];
        if (!host) {
            char name[64] = {0};
            proc_name(pid, name, sizeof name);
            host = @(strcasestr(name, "webkit") ? DMAudioHostPid(pid) : 0);
            if (cache.count > 64) [cache removeAllObjects];
            cache[@(pid)] = host;
        }
        if (host.intValue > 0) out[@(pid)] = host;
    }
    return out;
}
static NSArray<NSString *> *DMAudioBundleIDsForSessions(NSArray *sessions, NSDictionary<NSNumber *, NSNumber *> *webHosts) {
    NSMutableOrderedSet<NSString *> *ids = [NSMutableOrderedSet orderedSet];
    if (![sessions isKindOfClass:[NSArray class]] || !sessions.count) { gDMAudioWebOnly = nil; return ids.array; }
    NSMutableDictionary<NSNumber *, NSString *> *byPid = [NSMutableDictionary dictionary];
    id manager = DMCall(objc_getClass("FBProcessManager"), @"sharedInstance");
    SEL pidSel = NSSelectorFromString(@"pid");
    for (id process in (NSArray *)DMCall(manager, @"allApplicationProcesses")) {
        NSString *bid = [DMCall(process, @"bundleIdentifier") description];
        if (bid.length && [process respondsToSelector:pidSel]) byPid[@(((int (*)(id, SEL))objc_msgSend)(process, pidSel))] = bid;
    }
    gDMAudioPidToBundle = [byPid copy];
    BOOL safariRunning = [byPid.allValues containsObject:@"com.apple.mobilesafari"];
    NSMutableSet<NSString *> *web = [NSMutableSet set], *native = [NSMutableSet set];
    for (NSDictionary *session in sessions) {
        if (![session isKindOfClass:[NSDictionary class]]) continue;
        int pid = [session[@"ClientPID"] intValue];
        NSString *bid = byPid[@(pid)];
        if (bid) [native addObject:bid];
        else {
            char name[64] = {0};
            proc_name(pid, name, sizeof name);
            NSString *proc = @(name);
            if ([proc rangeOfString:@"WebKit" options:NSCaseInsensitiveSearch].location != NSNotFound) {
                NSNumber *hostPid = webHosts[@(pid)];
                NSString *host = hostPid ? byPid[hostPid] : nil;   // (the app showing the page: Safari, or another app's in-app browser)
                bid = host ?: (safariRunning ? @"com.apple.mobilesafari" : nil);
                static NSMutableSet *loggedWeb; if (!loggedWeb) loggedWeb = [NSMutableSet set];
                if (![loggedWeb containsObject:@(pid)]) { if (loggedWeb.count > 64) [loggedWeb removeAllObjects]; [loggedWeb addObject:@(pid)]; DMLog([NSString stringWithFormat:@"[audio] web audio from pid %d (%@): %@", pid, proc, host ? [NSString stringWithFormat:@"hosted by %@", host] : (bid ? @"host unknown, listed as Safari" : @"host unknown, not listed")]); }
                if (bid) [web addObject:bid];
            }
            else { static NSMutableSet *logged; if (!logged) logged = [NSMutableSet set]; if (![logged containsObject:proc]) { [logged addObject:proc]; DMLog([NSString stringWithFormat:@"[audio] playing session from pid %d (%@) matches no app -- not listed", pid, proc]); } }
        }
        if (bid) [ids addObject:bid];
    }
    [web minusSet:native];
    gDMAudioWebOnly = web;
    return ids.array;
}
static void DMAudioSingleSourceUpdate(NSArray<NSString *> *playing, BOOL mixingJustChanged);   // (below: one audible app while Audio Mixing is off)
// (Audio audit F15a: the two questions to the media server are asked on a background queue, never on SpringBoard's main thread, so a slow
// media server -- a Bluetooth route connecting, a route change -- can't make SpringBoard hitch. At most one question is on its way at a time;
// the answer is used on the main thread, where everything else here stays.)
static void DMAudioPlayingAnswer(id v, id sessions, NSDictionary *webHosts);
// (Audio audit F10: nothing is checked while the screen is off (the gated timers stop), so a heard app that stopped then left a silenced app
// playing unheard. When the screen comes on, the check runs on the very first tick; an app last seen before the screen went off is past the 3 s
// grace (DMAudioSingleSourceUpdate), so it counts as stopped at once and the app still playing is heard again right away.)
static BOOL gDMAudioCheckNow = NO;
// (1.8.9.7: the questions follow the system's play-state notification while all is quiet -- common/AudioTitle.h MSBDAudioNextRead. The
// notification only asks for a question on the next tick of the 0.2 s watcher; nothing is read in it. Its name is read from Celestial, where
// SpringBoard's own media code takes it from: none on this iPadOS = once a second, as before. A start found by a timed read with no notification
// before it = not trusted for the rest of this run, MSBDAudioStartMissed.)
static BOOL gDMAudioEvents = NO;          // the notification is there and trusted
static CFTimeInterval gDMAudioEventAt = -1;   // when the last one came
static int gDMAudioLastFlag = -1;         // the last answer, as MSBDAudioTitlePlaying took it (-1: none yet)
static long gDMAudioLastListed = -1;
static void DMAudioWatchEvents(void) {
    static BOOL done; if (done) return; done = YES;
    const char *cel = "/System/Library/PrivateFrameworks/Celestial.framework/Celestial";
    NSString *playing = DMCCTFrameworkString(cel, "AVSystemController_SomeSessionIsPlayingDidChangeNotification");
    NSString *died = DMCCTFrameworkString(cel, "AVSystemController_ServerConnectionDiedNotification");   // (the media server restarted: asked again at once)
    NSString *nowPlaying = DMCCTFrameworkString("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote",
                                                "kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification");   // (the media app's play / pause, as an extra cue)
    void (^ask)(NSNotification *) = ^(NSNotification *n) { gDMAudioEventAt = CACurrentMediaTime(); gDMAudioCheckNow = YES; MSBDIdleWakeAll(); };
    for (NSString *name in @[playing ?: @"", died ?: @"", nowPlaying ?: @""])
        if (name.length) [[NSNotificationCenter defaultCenter] addObserverForName:name object:nil queue:[NSOperationQueue mainQueue] usingBlock:ask];
    gDMAudioEvents = playing.length > 0;
    DMLog(gDMAudioEvents ? @"[audio] the system's play-state notification is there: with nothing playing, asked only when a session starts (and every 15 s)"
                         : @"[audio] no play-state notification on this iPadOS: asked once a second, as before");
}
static void DMWatchAudioPlaying(void) {
    static CFTimeInterval lastCheck = 0;
    static id controller = nil;
    static BOOL looked = NO, asking = NO;
    static dispatch_queue_t queue;
    CFTimeInterval now = CACurrentMediaTime();
    double every = MSBDAudioNextRead(gDMAudioEvents, gDMAudioLastFlag, gDMAudioLastListed, gAudioTabShown, gOverlay != nil);
    if ((now - lastCheck < every - MSBD_IDLE_SLACK && !gDMAudioCheckNow) || asking) return;
    gDMAudioCheckNow = NO;
    CFTimeInterval prevRead = lastCheck;   // (for MSBDAudioStartMissed: a notification since the read before this one)
    BOOL quietPace = every > 1.0;
    lastCheck = now;
    SEL get = NSSelectorFromString(@"attributeForKey:");
    if (!looked) {
        looked = YES;
        controller = DMCall(objc_getClass("AVSystemController"), @"sharedAVSystemController");
        if (controller && ![controller respondsToSelector:get]) controller = nil;
        if (!controller) DMLog(@"[audio] no system audio controller: the Audio title stays shown all the time");
        queue = dispatch_queue_create("com.besiktasliseba.macstatusbar.audiowatch", DISPATCH_QUEUE_SERIAL);
        if (controller) DMAudioWatchEvents();
    }
    if (!controller) { DMAudioPlayingAnswer(nil, nil, nil); return; }
    asking = YES;
    id c = controller;
    dispatch_async(queue, ^{
        id v = ((id (*)(id, SEL, id))objc_msgSend)(c, get, @"AVSystemController_AudioIsPlayingSomewhereAttribute");
        id sessions = ((id (*)(id, SEL, id))objc_msgSend)(c, get, @"PlayingSessionsDescriptionAttribute");
        NSDictionary *webHosts = DMAudioWebKitHosts(sessions);
        dispatch_async(dispatch_get_main_queue(), ^{
            asking = NO;
            DMAudioPlayingAnswer(v ?: [NSNull null], sessions, webHosts);
            int f = gDMAudioLastFlag; long l = gDMAudioLastListed;
            if (gDMAudioEvents && MSBDAudioStartMissed(quietPace, f, l, gDMAudioEventAt >= prevRead))   // (a notification up to 1 s late still counts)
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    if (!gDMAudioEvents || !MSBDAudioStartMissed(quietPace, f, l, gDMAudioEventAt >= prevRead)) return;
                    gDMAudioEvents = NO;
                    DMLog(@"[audio] a session started with no play-state notification: asked once a second again, until the next respring");
                });
        });
    });
}
// v nil = no controller (the title stays shown); otherwise the controller's answers (NSNull when it gave none).
static void DMAudioRefreshOpenRows(void);
static void DMAudioPlayingAnswer(id v, id sessions, NSDictionary *webHosts) {
    static CFTimeInterval silentSince = 0;
    CFTimeInterval now = CACurrentMediaTime();
    BOOL playing = YES;
    if (v) {
        // (the flag as the controller gave it: 1 / 0, or -1 for no boolean -- then the sessions list decides, AudioTitle.h)
        int flag = [v isKindOfClass:[NSNumber class]] ? ([v boolValue] ? 1 : 0) : -1;
        long listed = -1;
#if DEBUG
        extern int gDMAudioFlagSim;
        if (gDMAudioFlagSim != -2) flag = gDMAudioFlagSim;   // (debug: audioflag_ stands in for the system's flag)
#endif
        if ([sessions isKindOfClass:[NSArray class]]) {
            NSArray<NSString *> *ids = DMAudioBundleIDsForSessions(sessions, webHosts);
#if DEBUG
            extern NSArray<NSString *> *gDMAudioSim;
            if (gDMAudioSim) ids = gDMAudioSim;   // (debug: audiosim_ stands in for the system's list)
#endif
            if (![ids isEqualToArray:gAudioPlayingBundleIDs ?: @[]] || !gAudioPlayingBundleIDs) {
                DMLog([NSString stringWithFormat:@"[audio] playing apps: %@", ids.count ? [ids componentsJoinedByString:@", "] : @"none"]);
                gAudioPlayingBundleIDs = ids;
            }
            DMAudioSingleSourceUpdate(ids, NO);
            DMAudioRefreshOpenRows();
            listed = (long)ids.count;
        }
        playing = MSBDAudioTitlePlaying(flag, listed);
        gDMAudioLastFlag = flag; gDMAudioLastListed = listed;   // (the next question's pace: MSBDAudioNextRead)
        static int quietListed = 0;   // (logged once per stretch: a listed session the flag calls silent -- a muted player -- shows no title)
        if (!playing && listed > 0 && flag == 0) { if (!quietListed) { quietListed = 1; DMLog([NSString stringWithFormat:@"[audio] %ld session(s) listed as playing, but the system hears nothing: no Audio title", listed]); } }
        else quietListed = 0;
    }
    BOOL show = gAudioTabShown;
    if (playing || gOverlay) { silentSince = 0; if (playing) show = YES; }
    else if (gAudioTabShown) {
        if (silentSince == 0) silentSince = now;
        else if (now - silentSince >= 3.0) show = NO;
    }
    if (show == gAudioTabShown) return;
    gAudioTabShown = show;
    DMLog([NSString stringWithFormat:@"[audio] %@ -- %@ the Audio title", playing ? @"audio started" : @"silent for 3 s", show ? @"showing" : @"hiding"]);
    for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout];
}
static float DMAudioVolumeForBundle(NSString *bid) {
    if (!bid.length) return 1.0f;
    CFPropertyListRef v = CFPreferencesCopyValue((__bridge CFStringRef)bid, MA_VOL_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    float vol = 1.0f;
    if (v) {
        if (CFGetTypeID(v) == CFNumberGetTypeID()) { double d = 1.0; if (CFNumberGetValue((CFNumberRef)v, kCFNumberDoubleType, &d)) vol = (float)d; }
        CFRelease(v);
    }
    if (vol < 0.0f) vol = 0.0f; else if (vol > 1.0f) vol = 1.0f;
    return vol;
}
// The same FNV-1a hash MacAppBridge and MixAudio itself compute from a bundle ID, so the notification name lines up on both ends.
static uint32_t DMFNV1aHash(NSString *s) {
    uint32_t hash = 2166136261u;
    for (const char *c = s.UTF8String; c && *c; c++) { hash ^= (uint8_t)*c; hash *= 16777619u; }
    return hash;
}
static void DMPostAudioVolumeNotify(NSString *bid) {
    char name[64];
    snprintf(name, sizeof name, "com.besiktasliseba.mixaudio.setvolume.%08x", DMFNV1aHash(bid));
    notify_post(name);
}
// One notify_register_check token per bundle, cached -- registering fresh every drag tick would work too (notifyd doesn't mind), but this
// avoids the syscall churn while a slider is actively being dragged.
static int DMAudioVolumeToken(NSString *bid) {
    static NSMutableDictionary<NSString *, NSNumber *> *tokens;
    if (!tokens) tokens = [NSMutableDictionary dictionary];
    NSNumber *cached = tokens[bid];
    if (cached) return cached.intValue;
    char name[64];
    snprintf(name, sizeof name, "com.besiktasliseba.mixaudio.setvolume.%08x", DMFNV1aHash(bid));
    int token = 0;
    notify_register_check(name, &token);
    if (token) tokens[bid] = @(token);
    return token;
}
// Writes the multiplier immediately (CFPreferencesSetValue alone is cheap, no disk I/O), but throttles the disk sync + Darwin notification to
// roughly every 80 ms while dragging -- "not literally every pixel of movement" -- always flushing on `commit` (touch released, or the mute button).
// The CFPreferences write is SpringBoard's own bookkeeping now (see this section's header comment) -- the live value MixAudio actually reads
// is the notify_set_state call below, sent on the SAME name as the existing reapply-trigger post so one register/token pair covers both.
static void DMSetAudioVolumeAndNotify(NSString *bid, float value, BOOL commit) {
    if (!bid.length) return;
    if (value < 0.0f) value = 0.0f; else if (value > 1.0f) value = 1.0f;
    double d = value;
    CFNumberRef n = CFNumberCreate(NULL, kCFNumberDoubleType, &d);
    CFPreferencesSetValue((__bridge CFStringRef)bid, n, MA_VOL_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFRelease(n);
    static NSMutableDictionary<NSString *, NSNumber *> *lastPost;
    if (!lastPost) lastPost = [NSMutableDictionary dictionary];
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    NSNumber *last = lastPost[bid];
    if (!commit && last && (now - last.doubleValue) < 0.08) return;
    lastPost[bid] = @(now);
    CFPreferencesSynchronize(MA_VOL_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    extern BOOL DMAudioIsSourceMuted(NSString *bid);
    extern BOOL DMAudioInCall(NSString *bid);
    if (DMAudioIsSourceMuted(bid)) return;   // (silenced while Audio Mixing is off: the new value is kept for later, the app stays silent)
    if (DMAudioInCall(bid)) return;          // (in a call: full level until it ends, then this value, audio audit F1)
    int token = DMAudioVolumeToken(bid);
    // +1 sentinel: state 0 means "MixAudio has never had a value set for this bundle" (default full volume); an explicit mute (0.0) has to
    // encode to a nonzero state to be distinguishable from that, so every real value is stored as round(value*1e6)+1.
    if (token) notify_set_state(token, (uint64_t)(value * 1000000.0 + 0.5) + 1);
    DMPostAudioVolumeNotify(bid);
}
// ===== One audible app while Audio Mixing is off (2026-09-25) =====================================================================================
// Switching mixing off only changes how apps set up their audio from then on; apps already playing together would go on playing together. So
// while it is off, exactly one app is heard: the front-most playing app, else the one that started playing last; every other playing app is
// silenced through MixAudio's own per-app volume (its multiplier set to 0 -- the app's own slider value is kept and nothing in the app changes),
// and an app that starts playing while it is off takes over. Switching mixing back on gives every app its own slider value back; an app that
// only started while it was off gets the level of the app that was heard. The Audio menu shows silenced apps muted (DMSliderRow.sourceMuted).
#if DEBUG
MSBD_INTERNAL NSArray<NSString *> *gDMAudioSim = nil;   // (debug: audiosim_)
MSBD_INTERNAL int gDMAudioFlagSim = -2;   // (debug: audioflag_ -- -2 the system's flag, -1 no answer, 0 / 1)
#endif
static NSString *gDMAudioSource = nil;                                  // the app that is heard
static NSMutableSet<NSString *> *gDMAudioSourceMuted = nil;             // apps silenced for it (never an app in a call, see DMAudioUpdateCalls)
static NSMutableDictionary<NSString *, NSNumber *> *gDMAudioStarted = nil;   // when each playing app was first seen playing
static NSMutableSet<NSString *> *gDMAudioStartedWhileOff = nil;         // apps first seen playing while mixing was off
static BOOL gDMAudioSingleActive = NO;
MSBD_PUBLISHED_EXPORT BOOL DMAudioIsSourceMuted(NSString *bid) { return bid && [gDMAudioSourceMuted containsObject:bid]; }
static void DMAudioPublish(NSString *bid, float value) {   // what MixAudio in the app applies (notify state only; the saved slider value stays)
    int token = DMAudioVolumeToken(bid);
    if (token) notify_set_state(token, (uint64_t)(MAX(0.0f, MIN(1.0f, value)) * 1000000.0 + 0.5) + 1);
    DMPostAudioVolumeNotify(bid);
}
// The per-app levels MixAudio applies live in notifyd state, which is gone after a respring (SpringBoard held the registration): an app started
// afterwards played at full volume while its Audio-menu slider still showed the saved level (seen with Jetpack Joyride at 10%). So every saved slider
// value is published again once SpringBoard is up.
static void DMAudioRepublishSaved(void) {
    CFArrayRef keys = CFPreferencesCopyKeyList(MA_VOL_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    NSUInteger n = 0;
    if (keys) {
        for (id k in (__bridge NSArray *)keys) if ([k isKindOfClass:[NSString class]] && [(NSString *)k length] && !DMAudioIsSourceMuted(k)) { DMAudioPublish(k, DMAudioVolumeForBundle(k)); n++; }
        CFRelease(keys);
    }
    DMLog([NSString stringWithFormat:@"[audio] saved per-app levels published again after the start: %lu app(s)", (unsigned long)n]);
}
// ---- calls are never touched (audio audit F1) ----
// An app in a call is left out of the one-app rule (never silenced, never "the heard app") and its level is published as full while the call lasts
// (its slider value is kept for afterwards). In a call: Apple's own call apps whenever they play; an app whose MixAudio reports a call (its session is
// in a voice / video chat mode or it has a voice-processing unit, see MixAudio.x); and the app behind every CallKit call SpringBoard knows about.
static NSMutableSet<NSString *> *gDMAudioInCall = nil;
MSBD_PUBLISHED_EXPORT BOOL DMAudioInCall(NSString *bid) { return bid && [gDMAudioInCall containsObject:bid]; }
static int DMAudioCallToken(NSString *bid) {
    static NSMutableDictionary<NSString *, NSNumber *> *tokens;
    if (!tokens) tokens = [NSMutableDictionary dictionary];
    NSNumber *cached = tokens[bid];
    if (cached) return cached.intValue;
    char name[64];
    snprintf(name, sizeof name, "com.besiktasliseba.mixaudio.call.%08x", DMFNV1aHash(bid));
    int token = 0;
    notify_register_check(name, &token);
    if (token) tokens[bid] = @(token);
    return token;
}
static NSSet<NSString *> *DMAudioCallBundleIDs(NSArray<NSString *> *playing) {
    NSMutableSet<NSString *> *calls = [NSMutableSet set];
    if (!playing.count) return calls;
    static NSSet *apple;
    if (!apple) apple = [NSSet setWithArray:@[@"com.apple.mobilephone", @"com.apple.InCallService", @"com.apple.facetime", @"com.apple.TelephonyUtilities", @"com.apple.CarPlayApp"]];
    for (NSString *bid in playing) {
        if ([apple containsObject:bid]) { [calls addObject:bid]; continue; }
        uint64_t st = 0; int t = DMAudioCallToken(bid);
        if (t && notify_get_state(t, &st) == NOTIFY_STATUS_OK && st != 0 && [gDMAudioPidToBundle[@((int)st)] isEqualToString:bid]) [calls addObject:bid];   // (the pid must still be that app's)
    }
    Class center = objc_getClass("TUCallCenter");   // CallKit calls (WhatsApp, Teams...): the provider of each current call names its app
    id calls2 = center ? DMCall(DMCall(center, @"sharedInstance"), @"currentCalls") : nil;
    if ([calls2 isKindOfClass:[NSArray class]]) for (id call in (NSArray *)calls2) {
        id b = DMCall(DMCall(call, @"provider"), @"bundleIdentifier");
        if ([b isKindOfClass:[NSString class]] && [playing containsObject:b]) [calls addObject:b];
    }
    return calls;
}
// Updates the in-call set: an app entering a call is taken out of the one-app rule and published at full level; one leaving gets its slider level back.
static void DMAudioUpdateCalls(NSArray<NSString *> *playing) {
    NSSet<NSString *> *now = DMAudioCallBundleIDs(playing);
    if (!gDMAudioInCall) gDMAudioInCall = [NSMutableSet set];
    for (NSString *bid in now) if (![gDMAudioInCall containsObject:bid]) {
        [gDMAudioSourceMuted removeObject:bid];
        if ([bid isEqualToString:gDMAudioSource]) gDMAudioSource = nil;
        DMAudioPublish(bid, 1.0f);
        DMLog([NSString stringWithFormat:@"[audio] %@ is in a call: full level, left out of the one-app rule", bid]);
    }
    for (NSString *bid in gDMAudioInCall.allObjects) if (![now containsObject:bid]) {
        [gDMAudioInCall removeObject:bid];
        if (![gDMAudioSourceMuted containsObject:bid]) DMAudioPublish(bid, DMAudioVolumeForBundle(bid));
        DMLog([NSString stringWithFormat:@"[audio] %@ call over: its own level again", bid]);
    }
    [gDMAudioInCall unionSet:now];
}
static void DMAudioSetSource(NSString *src, NSArray<NSString *> *playing) {
    BOOL newSource = src && ![src isEqualToString:gDMAudioSource];
    if (newSource) DMLog([NSString stringWithFormat:@"[audio] mixing off: %@ is heard%@", src, gDMAudioSource ? [NSString stringWithFormat:@" instead of %@", gDMAudioSource] : @""]);
    gDMAudioSource = src;
    for (NSString *bid in playing) {
        if ([bid isEqualToString:src] || DMAudioInCall(bid)) continue;   // (F1: a call is never silenced)
        if (![gDMAudioSourceMuted containsObject:bid]) { [gDMAudioSourceMuted addObject:bid]; DMAudioPublish(bid, 0.0f); DMLog([NSString stringWithFormat:@"[audio] mixing off: %@ silenced", bid]); }
    }
    // (F4: the heard app always gets its own level published when it becomes the heard one, not only when this run silenced it: after a respring
    // this run's sets are empty, and an app silenced by the SpringBoard before still sits at 0 in notify state)
    if (src && ([gDMAudioSourceMuted containsObject:src] || newSource) && !DMAudioInCall(src)) { [gDMAudioSourceMuted removeObject:src]; DMAudioPublish(src, DMAudioVolumeForBundle(src)); }
}
static void DMAudioMakeSource(NSString *bid) {   // the Audio menu: this silenced app is the one to hear now
    if (!gDMAudioSingleActive || !bid) return;
    DMAudioSetSource(bid, gAudioPlayingBundleIDs ?: @[]);
}
static void DMAudioSingleSourceUpdate(NSArray<NSString *> *playing, BOOL mixingJustChanged) {
    if (!gDMAudioSourceMuted) { gDMAudioSourceMuted = [NSMutableSet set]; gDMAudioStarted = [NSMutableDictionary dictionary]; gDMAudioStartedWhileOff = [NSMutableSet set]; }
    if (!playing) return;   // (the system has not answered yet)
    CFTimeInterval now = CACurrentMediaTime();   // (not the wall clock: set back, an app that had stopped kept the sound from the others, 699)
    // (F4: after a respring or a SpringBoard crash, an app that survived may still sit at the level 0 an earlier SpringBoard's one-app rule gave it,
    // and this run knows nothing about it (DMAudioRepublishSaved only covers apps with a saved slider). So once per run every running app gets its
    // own level (saved slider, else 100%) published, as soon as the process list is known, and so does every app the first time it is seen playing.
    // The one-app rule below then silences again whatever it has to, in the same pass, so nothing is heard that shouldn't be.)
    static NSMutableSet<NSString *> *published;
    if (!published) published = [NSMutableSet set];
    NSMutableArray<NSString *> *fresh = [NSMutableArray array];
    static BOOL allRunningDone = NO;
    if (!allRunningDone && gDMAudioPidToBundle) { allRunningDone = YES; [fresh addObjectsFromArray:gDMAudioPidToBundle.allValues]; }
    [fresh addObjectsFromArray:playing];
    NSUInteger republished = 0;
    for (NSString *bid in fresh) {
        if ([published containsObject:bid]) continue;
        [published addObject:bid];
        if (DMAudioIsSourceMuted(bid) || DMAudioInCall(bid)) continue;
        DMAudioPublish(bid, DMAudioVolumeForBundle(bid)); republished++;
    }
    if (republished) DMLog([NSString stringWithFormat:@"[audio] own level published for %lu app(s) seen for the first time since the start", (unsigned long)republished]);
    // (F5: an app counts as stopped only after it has been missing from the system's list for 3 s. Buffering, an ad break, the gap between two
    // tracks or videos drop an app out of the list for about a second; it used to count as stopped at once and as a NEW app when it came back,
    // so the heard app flipped, and a silenced app coming back from a track gap took the audio from the heard one. Within the grace an app keeps
    // its place: the heard app stays heard (the others stay silenced), a silenced one stays silenced and keeps its old start time.)
    static NSMutableDictionary<NSString *, NSNumber *> *lastSeen;
    if (!lastSeen) lastSeen = [NSMutableDictionary dictionary];
    for (NSString *bid in playing) lastSeen[bid] = @(now);
    NSMutableArray<NSString *> *withGrace = [playing mutableCopy];
    for (NSString *bid in gDMAudioStarted.allKeys) {
        if ([playing containsObject:bid]) continue;
        if (now - [lastSeen[bid] doubleValue] < 3.0) [withGrace addObject:bid];
        else [lastSeen removeObjectForKey:bid];
    }
    playing = withGrace;
    DMAudioUpdateCalls(playing);
    BOOL off = !DMMixAudioOn();
    NSMutableArray<NSString *> *started = [NSMutableArray array];
    for (NSString *bid in playing) if (!gDMAudioStarted[bid]) { gDMAudioStarted[bid] = @(now); if (!DMAudioInCall(bid)) { [started addObject:bid]; if (off) [gDMAudioStartedWhileOff addObject:bid]; } }
    // (apps in a call take no part in the rule below: they are never picked, silenced or restored by it; their start is still noted above, so
    // an app whose call ends while it goes on playing is not a "new" app that takes over)
    NSArray<NSString *> *stillPlaying = playing;   // (with the apps in a call: those have not stopped)
    playing = [playing filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NSString *bid, NSDictionary *b) { return !DMAudioInCall(bid); }]];
    for (NSString *bid in gDMAudioStarted.allKeys) if (![stillPlaying containsObject:bid]) {
        [gDMAudioStarted removeObjectForKey:bid];
        [gDMAudioStartedWhileOff removeObject:bid];   // (F11: an app that stopped -- after the grace -- inherits nothing later)
        if ([gDMAudioSourceMuted containsObject:bid]) { [gDMAudioSourceMuted removeObject:bid]; DMAudioPublish(bid, DMAudioVolumeForBundle(bid)); }   // (stopped: not left silenced)
        if ([bid isEqualToString:gDMAudioSource]) gDMAudioSource = nil;
    }
    if (!off) {
        if (!gDMAudioSingleActive) return;
        // mixing is back on: every app its own level; an app that only started while it was off gets the level of the app that was heard
        float heard = gDMAudioSource ? DMAudioVolumeForBundle(gDMAudioSource) : 1.0f;
        if (heard < 0.05f) heard = 1.0f;   // (F11: the heard app was muted with its own speaker button: a new app starts at 100%, not silent for good)
        for (NSString *bid in gDMAudioStartedWhileOff) {
            CFPropertyListRef v = CFPreferencesCopyValue((__bridge CFStringRef)bid, MA_VOL_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            if (v) { CFRelease(v); continue; }
            double d = heard; CFNumberRef n = CFNumberCreate(NULL, kCFNumberDoubleType, &d);
            CFPreferencesSetValue((__bridge CFStringRef)bid, n, MA_VOL_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost); CFRelease(n);
        }
        CFPreferencesSynchronize(MA_VOL_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        NSMutableSet *restore = [gDMAudioSourceMuted mutableCopy]; [restore unionSet:gDMAudioStartedWhileOff]; [restore minusSet:gDMAudioInCall ?: [NSSet set]];
        for (NSString *bid in restore) DMAudioPublish(bid, DMAudioVolumeForBundle(bid));
        DMLog([NSString stringWithFormat:@"[audio] mixing on: %lu app(s) given their own level back (%@)", (unsigned long)restore.count, [restore.allObjects componentsJoinedByString:@", "]]);
        [gDMAudioSourceMuted removeAllObjects]; [gDMAudioStartedWhileOff removeAllObjects];
        gDMAudioSource = nil; gDMAudioSingleActive = NO;
        return;
    }
    BOOL first = !gDMAudioSingleActive;
    gDMAudioSingleActive = YES;
    NSString *src = gDMAudioSource;
    if (!first && started.count) {   // a new app started playing: it takes over (the latest of them)
        src = started.lastObject;
    }
    if (!src || ![playing containsObject:src]) {
        // (a window in front of the full-screen app is the front-most one: a YouTube window over a full-screen game is the app heard, not the game)
        NSString *topWin = DMWindowsOwnStatusBar() ? DMStageBundle(DMTopStage()) : nil;
        NSString *front = [DMFrontApp() bundleIdentifier];
        if (topWin && [playing containsObject:topWin]) src = topWin;
        else if (front && [playing containsObject:front]) src = front;
        else {
            src = nil; double latest = -1;
            for (NSString *bid in playing) if ([gDMAudioStarted[bid] doubleValue] > latest) { latest = [gDMAudioStarted[bid] doubleValue]; src = bid; }
        }
    }
    if (src || first || mixingJustChanged) DMAudioSetSource(src, playing);
}

// Which apps to show a slider for: confirmed live on device (classearch_/methsearch_, read-only) that MPNowPlayingInfoCenter/MRNowPlayingController
// only ever track ONE current "now playing" app system-wide -- no enumeration of the several apps MixAudio is specifically for having play at
// once. So instead: every RUNNING app that already has a saved multiplier (SpringBoard's own bookkeeping, worth still showing even if quiet
// right now), plus every currently-running app whose own per-bundle Darwin notify state says it set a playback-ish AVAudioSession category
// recently (see this section's header comment for why this can no longer be a shared-domain enumeration -- there's no "list all keys" with
// notify state, so this checks each running app's own exact name directly instead, which is both correct AND simpler than the old approach).
//
// BUG FOUND LIVE (2026-09-23, real report: menu showed Spotify/YouTube as mixing apps with NEITHER app even open, no audio playing at all):
// the saved-multiplier fallback added every bundle EVER given a slider position, with no check that the app was even still running --
// "worth still showing even if quiet right now" was meant for a running-but-currently-paused app, not one closed entirely. Fixed by
// intersecting with DMUserRunningApps() the same way the nowplaying check already does, instead of taking the saved-multiplier list as-is.
static NSArray<NSString *> *DMAudioCandidateBundleIDsAll(void);
static NSArray<NSString *> *DMAudioCandidateBundleIDs(void) {   // (1.3.3, audit L-24: apps hidden with AppHider get no row of their own -- not named on screen)
    NSArray<NSString *> *all = DMAudioCandidateBundleIDsAll();
    NSSet *hidden = DMFinderHiddenApps();
    if (!hidden.count) return all;
    NSMutableArray *shown = [NSMutableArray array];
    for (NSString *b in all) if (![hidden containsObject:b]) [shown addObject:b];
    return shown;
}
static NSArray<NSString *> *DMAudioCandidateBundleIDsAll(void) {
    if (gAudioPlayingBundleIDs) return gAudioPlayingBundleIDs;   // the system's own list (see DMWatchAudioPlaying); below is the old guess, kept only as a fallback
    NSMutableOrderedSet<NSString *> *ids = [NSMutableOrderedSet orderedSet];
    NSArray<SBApplication *> *running = DMUserRunningApps();
    NSMutableSet<NSString *> *runningBundleIDs = [NSMutableSet set];
    for (SBApplication *app in running) { NSString *bid = [app bundleIdentifier]; if (bid.length) [runningBundleIDs addObject:bid]; }

    CFArrayRef volKeys = CFPreferencesCopyKeyList(MA_VOL_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (volKeys) {
        for (id k in (__bridge NSArray *)volKeys) if ([k isKindOfClass:[NSString class]] && [runningBundleIDs containsObject:k]) [ids addObject:k];
        CFRelease(volKeys);
    }

    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    for (SBApplication *app in running) {
        NSString *bid = [app bundleIdentifier];
        if (!bid.length) continue;
        char name[64];
        snprintf(name, sizeof name, "com.besiktasliseba.mixaudio.nowplaying.%08x", DMFNV1aHash(bid));
        int token = 0;
        notify_register_check(name, &token);
        uint64_t state = 0;
        BOOL playing = token && notify_get_state(token, &state) == NOTIFY_STATUS_OK && state != 0 && (now - (CFAbsoluteTime)state) < kAudioIdleWindow;
        if (token) notify_cancel(token);
        if (playing) [ids addObject:bid];
    }
    return ids.array;
}
// (F13) Why an app's level can't be changed right now, or nil. "MixAudio runs in it" = the app's current pid published itself (MixAudio.x, alive
// state); an app relaunched without tweaks or excluded in Choicy never does, and a new launch with tweaks does at once.
static int DMAudioAliveToken(NSString *bid) {
    static NSMutableDictionary<NSString *, NSNumber *> *tokens;
    if (!tokens) tokens = [NSMutableDictionary dictionary];
    NSNumber *cached = tokens[bid];
    if (cached) return cached.intValue;
    char name[64];
    snprintf(name, sizeof name, "com.besiktasliseba.mixaudio.alive.%08x", DMFNV1aHash(bid));
    int token = 0;
    notify_register_check(name, &token);
    if (token) tokens[bid] = @(token);
    return token;
}
static NSString *DMAudioBlockedHint(NSString *bid) {
    if (!bid.length) return nil;
    if (DMAudioInCall(bid)) return @"In a call";
    if ([gDMAudioWebOnly containsObject:bid]) return @"Can't be adjusted";
    if (!gDMAudioPidToBundle) return nil;   // (no process list yet: unknown, left adjustable as before)
    uint64_t st = 0; int t = DMAudioAliveToken(bid);
    if (t && notify_get_state(t, &st) == NOTIFY_STATUS_OK && st != 0 && [gDMAudioPidToBundle[@((int)st)] isEqualToString:bid]) return nil;
    return @"Can't be adjusted";
}
static NSHashTable<DMSliderRow *> *gDMAudioRows = nil;   // the Audio menu's rows while it is open (weak)
static void DMAudioRefreshOpenRows(void) {
    for (DMSliderRow *row in gDMAudioRows.allObjects) if (row.window) row.blockedHint = DMAudioBlockedHint(row.bundleID);
}
// The Audio menu's rows (the menu, and our own Control Center's Sound page, CCTiles.h): Audio Mixing, then a row per app that plays audio -- its
// own level and mute -- or "No Apps Playing Audio". *countOut: the apps' rows.
static NSArray *DMAudioMenuItems(NSUInteger *countOut) {
    NSMutableArray *items = [NSMutableArray array];

    DMRow *toggle = [[DMRow alloc] initWithTitle:@"Audio Mixing" enabled:YES handler:DMCloseThen(^{
        BOOL now = !DMMixAudioOn();
        CFPreferencesSetValue(CFSTR("mixAudio"), now ? kCFBooleanTrue : kCFBooleanFalse, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        DMLoadPrefs();   // reuses DMLoadPrefs's own existing mix-audio block, which posts com.besiktasliseba.mixaudio.disabled -- not duplicated here
        DMLog([NSString stringWithFormat:@"[audio] Audio Mixing switched %@", now ? @"on" : @"off"]);
        DMAudioSingleSourceUpdate(gAudioPlayingBundleIDs, YES);
    })];
    toggle.checked = DMMixAudioOn();
    [items addObject:toggle];

    NSArray<NSString *> *bids = DMAudioCandidateBundleIDs();
    [items addObject:[NSNull null]];
    if (bids.count) {
        for (NSString *bid in bids) {
            NSString *name = DMCall(DMProxyForBundle(bid), @"localizedName") ?: bid;
            float vol = DMAudioVolumeForBundle(bid);
            DMSliderRow *row = [[DMSliderRow alloc] initWithBundleID:bid title:name volume:vol];
            row.onChange = ^(float value, BOOL commit) { DMSetAudioVolumeAndNotify(bid, value, commit); };
            __weak DMSliderRow *weakRow = row;
            row.onMakeSource = ^{
                DMAudioMakeSource(bid);
                for (UIView *v in weakRow.superview.subviews) if ([v isKindOfClass:[DMSliderRow class]]) ((DMSliderRow *)v).sourceMuted = DMAudioIsSourceMuted(((DMSliderRow *)v).bundleID);
            };
            row.sourceMuted = DMAudioIsSourceMuted(bid);
            row.blockedHint = DMAudioBlockedHint(bid);
            if (!gDMAudioRows) gDMAudioRows = [NSHashTable weakObjectsHashTable];
            [gDMAudioRows addObject:row];
            [items addObject:row];
        }
    } else {
        [items addObject:[[DMRow alloc] initWithTitle:@"No Apps Playing Audio" enabled:NO handler:nil]];
    }
    if (countOut) *countOut = bids.count;
    return items;
}
static void DMOpenAudioMenu(UIButton *btn) {
    if (DMTitleTapWithMenuOpen(btn)) return;
    NSUInteger n = 0;
    NSArray *items = DMAudioMenuItems(&n);
    DMPresentMenu(btn, kAudioLabelKey, kAudioPillKey, items);
    DMLog([NSString stringWithFormat:@"[audio] menu opened with %lu app row(s)", (unsigned long)n]);
}


// ==== END SECTION: AudioMenu ====

// ==== SECTION: MuteIcon ====
// ---- Mute icon (Settings > Status Bar > Audio > Show Mute Icon, on by default) ----
// While the ringer is muted (Silent Mode: Control Center's bell, our Tab key, anything else going through SpringBoard's ringer control) a bell with a
// slash shows just left of the status icons, drawn like our SSH/VPN icons (same symbol size, weight and colour as the time). iPadOS 15/16's status
// bar has no silent-mode item of its own (only Focus/quiet mode), so the icon is ours. Event-driven: -[SBRingerControl setRingerMuted:] re-lays out
// the status bars when the state changes; each layout also reads the ringer control's own answer, so nothing can leave it stale. No polling.
// Single Mute (82Flex) installed and switched on: it shows its own icon, so ours steps aside (OtherTweaks.h).
static id gRingerControl = nil;   // SBRingerControl (SpringBoard keeps exactly one for its whole life)
#if DEBUG
static BOOL DMMuteOursAnyway(void) { return access("/tmp/msb-mute-ours", F_OK) == 0; }   // (tests: ours shows even beside Single Mute, to measure it on the M1)
#else
static BOOL DMMuteOursAnyway(void) { return NO; }
#endif
static BOOL DMMuteIconWanted(void) { return gShowMuteIcon && gRingerMuted && (DMMuteOursAnyway() || !MSBDOtherTweakDoing(kMSBDDupMuteIcon, YES)); }
static void DMRingerChanged(BOOL muted, NSString *why) {
    if (![NSThread isMainThread]) { dispatch_async(dispatch_get_main_queue(), ^{ DMRingerChanged(muted, why); }); return; }   // (views: main thread only)
    if (muted == gRingerMuted) return;
    gRingerMuted = muted;
    DMLog([NSString stringWithFormat:@"[mute] ringer %@ (%@): mute icon %@", muted ? @"muted" : @"unmuted", why, DMMuteIconWanted() ? @"shown" : @"hidden"]);
    for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout];
}
// The ringer's state now (1 muted, 0 not, -1 unknown), read where SpringBoard keeps it; also Finder's "Trash emptied" sound asks it (Finder.h).
static int DMRingerMutedState(void) {
    if (!gRingerControl) {
        id app = [UIApplication sharedApplication];
        SEL rc = NSSelectorFromString(@"ringerControl");
        if ([app respondsToSelector:rc]) gRingerControl = ((id (*)(id, SEL))objc_msgSend)(app, rc);
    }
    // (where SpringBoard keeps the state first: SBAVSystemControllerCache's -isRingerMuted (17.5.1: a sharedInstance, B16@0:8); then the ringer
    //  control's own getter -- 15/16 -- and last its accessibility one, which comes from SpringBoard's accessibility bundle and is not there on every
    //  device: read only through it, the icon's first state after a respring stayed unknown -- ios17 logic test F3)
    static id cache = nil; static BOOL cacheLooked = NO;
    SEL get = NSSelectorFromString(@"isRingerMuted"), getAX = NSSelectorFromString(@"_accessibilityIsRingerMuted");
    if (!cacheLooked) {
        cacheLooked = YES;
        Class c = objc_getClass("SBAVSystemControllerCache");
        Method m = c ? class_getInstanceMethod(c, get) : NULL;
        if (m && !strcmp(method_getTypeEncoding(m) ?: "", "B16@0:8") && [c respondsToSelector:@selector(sharedInstance)]) cache = ((id (*)(id, SEL))objc_msgSend)(c, @selector(sharedInstance));
    }
    if (cache) return ((BOOL (*)(id, SEL))objc_msgSend)(cache, get) ? 1 : 0;
    if ([gRingerControl respondsToSelector:get]) return ((BOOL (*)(id, SEL))objc_msgSend)(gRingerControl, get) ? 1 : 0;
    if ([gRingerControl respondsToSelector:getAX]) return ((BOOL (*)(id, SEL))objc_msgSend)(gRingerControl, getAX) ? 1 : 0;
    return -1;
}
static void DMReadRingerState(void) {   // (from each status bar layout: one getter call; nothing at all while switched off)
    if (!gShowMuteIcon) return;
    int m = DMRingerMutedState();
    if (m >= 0) DMRingerChanged(m == 1, @"read");
}
// The mute icon's picture (1.4.3, S-2): the bell with a slash at our Wi-Fi icon's size. Its ink is exactly as tall as the Wi-Fi fan's (the fan's
// height less its half-point margins) and sits centred in a picture of the fan's height, so both icons share their top, middle and bottom in the
// bar. It used to be the symbol at the time's point size + 0.5, whose ink came out about 13 pt tall beside the fan's 9 (too big beside it).
// The ink is measured, not assumed: the symbol font is iPadOS's own and differs between versions. Semibold, like the VPN and SSH icons.

// (Menu Bar Size, 1.7.3: at the Wi-Fi fan's height on that bar -- kWiFiIconH x the size's scale, DMWiFiIconHeight -- one picture per height)
static UIImage *DMMuteGlyph(CGFloat iconH) {
    static NSMutableDictionary<NSNumber *, UIImage *> *glyphs;
    if (!glyphs) glyphs = [NSMutableDictionary dictionary];
    UIImage *glyph = glyphs[@(iconH)];
    if (glyph) return glyph;
    UIImage *(^symbol)(CGFloat) = ^UIImage *(CGFloat pt) {
        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:pt weight:UIImageSymbolWeightSemibold];
        return [UIImage systemImageNamed:@"bell.slash.fill" withConfiguration:cfg] ?: [UIImage systemImageNamed:@"bell.slash" withConfiguration:cfg];
    };
    const CGFloat probe = 40.0, inkH = iconH - 1.0;
    CGRect big = DMImageInkRect(symbol(probe));
    if (CGRectIsNull(big) || big.size.height < 1.0) return nil;
    UIImage *g = symbol(probe * inkH / big.size.height);
    CGRect ink = DMImageInkRect(g);   // (again at the size drawn: small sizes round)
    if (CGRectIsNull(ink)) return nil;
    CGSize size = CGSizeMake(ceil(ink.size.width) + 2.0, iconH);
    UIImage *out = [[[UIGraphicsImageRenderer alloc] initWithSize:size] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        [g drawAtPoint:CGPointMake((size.width - ink.size.width) / 2.0 - ink.origin.x, (size.height - ink.size.height) / 2.0 - ink.origin.y)];
    }];
    glyph = [out imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    glyphs[@(iconH)] = glyph;
#if DEBUG
    CGRect fan = DMImageInkRect(DMWiFiFanImage(3, iconH)), drawn = DMImageInkRect(glyph);   // (the measurement S-2 is checked by)
    DMLog([NSString stringWithFormat:@"[mute] icon %.1fx%.1f pt (symbol %.2f pt): ink %.2fx%.2f pt at y %.2f; Wi-Fi fan %.1fx%.1f pt: ink %.2fx%.2f pt at y %.2f",
           size.width, size.height, probe * inkH / big.size.height, drawn.size.width, drawn.size.height, drawn.origin.y,
           DMWiFiFanImage(3, iconH).size.width, iconH, fan.size.width, fan.size.height, fan.origin.y]);
#endif
    return glyph;
}
static UIImageView *DMMuteIcon(UIView *fg, CGFloat k) {   // (k: our items' scale on that bar, DMBarItemScale)
    UIImageView *icon = objc_getAssociatedObject(fg, kMuteIconKey);
    if (!icon) {
        icon = [UIImageView new];
        icon.contentMode = UIViewContentModeScaleAspectFit;
        icon.userInteractionEnabled = NO;   // (only a sign, like Apple's own status icons)
        icon.isAccessibilityElement = YES;   // (read like Apple's own status icons: 1.3.7, audit M-3)
        icon.accessibilityLabel = @"Silent Mode";
        icon.accessibilityValue = @"On";
        icon.accessibilityTraits = UIAccessibilityTraitStaticText;
        icon.hidden = YES;
        [fg addSubview:icon];
        objc_setAssociatedObject(fg, kMuteIconKey, icon, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    UIImage *glyph = DMMuteGlyph(DMWiFiIconHeight(k));
    if (glyph && icon.image != glyph) icon.image = glyph;
    return icon;
}

// ==== END SECTION: MuteIcon ====

// ==== MSBDSystemMenus Module Exports & State Accessors ====
MSBD_INTERNAL void MSBDSystemMenusOpenWiFi(UIButton *btn) { DMOpenWiFiMenu(btn); }
MSBD_INTERNAL void MSBDSystemMenusOpenBattery(UIButton *btn) { DMOpenBatteryMenu(btn); }
MSBD_INTERNAL void MSBDSystemMenusOpenAirPods(UIButton *btn) { DMOpenAirPodsMenu(btn); }
MSBD_INTERNAL void MSBDSystemMenusOpenAudio(UIButton *btn) { DMOpenAudioMenu(btn); }
MSBD_INTERNAL void MSBDSystemMenusOpenAboutThisIPad(UIView *host) { DMShowAbout(host); }
MSBD_INTERNAL void MSBDSystemMenusOpenAboutApp(UIView *host, SBApplication *app) { DMShowAppAbout(host, app); }
MSBD_INTERNAL void MSBDAudioRepublishSaved(void) { DMAudioRepublishSaved(); }

MSBD_INTERNAL BOOL *MSBDAboutStyleClassicPtr(void) { return &gAboutStyleClassic; }
MSBD_INTERNAL BOOL *MSBDAudioTabShownPtr(void) { return &gAudioTabShown; }
MSBD_INTERNAL BOOL *MSBDAudioCheckNowPtr(void) { return &gDMAudioCheckNow; }
MSBD_INTERNAL id __strong *MSBDRingerControlPtr(void) { return &gRingerControl; }
MSBD_INTERNAL UIView *MSBDWiFiPanelGet(void) { return gWiFiPanel; }
MSBD_INTERNAL BOOL *MSBDWiFiScanningPtr(void) { return &gWiFiScanning; }
MSBD_INTERNAL CFTimeInterval *MSBDWiFiOpenedAtPtr(void) { return &gWiFiOpenedAt; }
MSBD_INTERNAL id MSBDWiFiListGet(void) { return gWiFiList; }
MSBD_INTERNAL DMWiFiListing *MSBDWiFiListingGet(void) { return gWiFiListing; }
MSBD_INTERNAL NSMutableArray<NSString *> *__strong *MSBDWiFiMenuOrderPtr(void) { return &gWiFiMenuOrder; }
MSBD_INTERNAL NSArray<NSString *> *__strong *MSBDWiFiLastOrderPtr(void) { return &gWiFiLastOrder; }
MSBD_INTERNAL const void *MSBDLAPillsKey(void) { return kLAPillsKey; }
MSBD_INTERNAL NSArray<NSString *> *MSBDAudioPlayingBundleIDsGet(void) { return gAudioPlayingBundleIDs; }   // (Auto-Quit asks it, MSBDSystemUtilities.m: in every build)
#if DEBUG
MSBD_INTERNAL int *MSBDWiFiFakeStatePtr(void) { return &gWiFiFakeState; }
MSBD_INTERNAL NSArray *MSBDWiFiFakeGet(void) { return gWiFiFake; }
MSBD_INTERNAL NSString *MSBDAudioSourceGet(void) { return gDMAudioSource; }
#endif

MSBD_INTERNAL void MSBDWiFiApplyPref(BOOL want) { DMWiFiApplyPref(want); }
MSBD_INTERNAL BOOL MSBDWiFiOSOK(void) { return DMWiFiOSOK(); }
MSBD_INTERNAL BOOL MSBDWiFiSupported(void) { return DMWiFiSupported(); }
MSBD_INTERNAL BOOL MSBDWiFiPowered(void) { return DMWiFiPowered(); }
MSBD_INTERNAL void MSBDWiFiSetPower(BOOL on) { DMWiFiSetPower(on); }
MSBD_INTERNAL BOOL MSBDWiFiAssociated(void) { return DMWiFiAssociated(); }
MSBD_INTERNAL NSString *MSBDWiFiCurrentName(void) { return DMWiFiCurrentName(); }
MSBD_INTERNAL NSString *MSBDWiFiDiagLine(void) { return DMWiFiDiagLine(); }
MSBD_INTERNAL NSString *MSBDWiFiTag(NSString *ssid) { return DMWiFiTag(ssid); }
MSBD_INTERNAL CGFloat MSBDWiFiLayoutIcon(UIView *fg, CGFloat left, CGFloat midY, CGFloat k) { return DMWiFiLayoutIcon(fg, left, midY, k); }
MSBD_INTERNAL void MSBDWiFiRefreshIcon(UIView *fg) { DMWiFiRefreshIcon(fg); }
MSBD_INTERNAL void MSBDWiFiMenuGone(NSString *why) { DMWiFiMenuGone(why); }
MSBD_INTERNAL id MSBDWiFiListController(void) { return DMWiFiListController(); }
MSBD_INTERNAL NSArray *MSBDWiFiRecords(void) { return DMWiFiRecords(); }
MSBD_INTERNAL BOOL MSBDWiFiRecKnown(id r) { return DMWiFiRecKnown(r); }
MSBD_INTERNAL NSArray *MSBDWiFiMenuItems(NSString **signatureOut) { return DMWiFiMenuItems(signatureOut); }
MSBD_INTERNAL void MSBDWiFiStartScanning(void) { DMWiFiStartScanning(); }
MSBD_INTERNAL void MSBDWiFiStopScanning(NSString *why) { DMWiFiStopScanning(why); }
MSBD_INTERNAL void MSBDWiFiListChanged(void) { DMWiFiListChanged(); }
MSBD_INTERNAL void MSBDWiFiLogMenu(NSString *what) { DMWiFiLogMenu(what); }
MSBD_INTERNAL CGFloat MSBDWiFiIconHeightForScale(CGFloat k) { return DMWiFiIconHeight(k); }

MSBD_INTERNAL void MSBDBattApplyPref(BOOL on) { DMBattApplyPref(on); }
MSBD_INTERNAL MSBDBattRightSide MSBDBattCCLayout(UIView *fg, BOOL rtl, CGFloat clockEdge, CGFloat midY, UIFont *timeFont, CGFloat k, BOOL spot, CGFloat spotW, CGFloat spotSlop, CGFloat gap) { return DMBattCCLayout(fg, rtl, clockEdge, midY, timeFont, k, spot, spotW, spotSlop, gap); }
MSBD_INTERNAL void MSBDBattCCLight(BOOL lit) { DMBattCCLight(lit); }
MSBD_INTERNAL void MSBDBattOpenControlCenter(UIButton *btn) { DMBattOpenControlCenter(btn); }
MSBD_INTERNAL void MSBDBattMenuGone(NSString *why) { DMBattMenuGone(why); }
MSBD_INTERNAL void MSBDBattLayoutButton(UIView *fg, CGFloat left, CGFloat k) { DMBattLayoutButton(fg, left, k); }
MSBD_INTERNAL void MSBDBattLockLayout(UIView *fg) { DMBattLockLayout(fg); }
MSBD_INTERNAL Class MSBDBattItemClass(void) { return DMBattItemClass(); }
MSBD_INTERNAL void MSBDBattHoldBar(UIView *fg) { DMBattHoldBar(fg); }
MSBD_INTERNAL BOOL MSBDBattHoldTakes(id battery, long long *state) { return DMBattHoldTakes(battery, state); }
MSBD_INTERNAL void MSBDBattInsideApplyPref(BOOL on) { DMBattInsideApplyPref(on); }
MSBD_INTERNAL void MSBDBattInsideBar(UIView *fg) { DMBattInsideBar(fg); }
MSBD_INTERNAL BOOL MSBDBattInsideBarOurs(UIView *fg) { return DMBattInsideBarOurs(fg); }
MSBD_INTERNAL void MSBDBattInsideLeftToIOS(UIView *fg) { DMBattInsideLeftToIOS(fg); }
MSBD_INTERNAL void MSBDBattInsideLockLayout(UIView *fg, BOOL wasOurs) { DMBattInsideLockLayout(fg, wasOurs); }
MSBD_INTERNAL BOOL MSBDBattInsideNumberIn(UIView *fg) { return DMBattInsideNumberIn(fg); }

MSBD_INTERNAL void MSBDAirPodsApplyPref(BOOL on) { DMAirPodsApplyPref(on); }
MSBD_INTERNAL void MSBDAirPodsLayoutButton(UIView *fg, CGFloat left, CGFloat k) { DMAirPodsLayoutButton(fg, left, k); }
MSBD_INTERNAL CGFloat MSBDAirPodsLayoutOwnIcon(UIView *fg, CGFloat left, CGFloat midY, CGFloat k) { return DMAirPodsLayoutOwnIcon(fg, left, midY, k); }
MSBD_INTERNAL void MSBDAirPodsLockLayout(UIView *fg) { DMAirPodsLockLayout(fg); }
MSBD_INTERNAL void MSBDAirPodsMenuGone(NSString *why) { DMAirPodsMenuGone(why); }

MSBD_INTERNAL void MSBDLAApplyPrefs(BOOL on, BOOL np, BOOL timers, BOOL calls, BOOL apps) { DMLAApplyPrefs(on, np, timers, calls, apps); }
MSBD_INTERNAL CGFloat MSBDLALayoutPills(UIView *fg, CGFloat left, CGFloat midY, CGFloat k) { return DMLALayoutPills(fg, left, midY, k); }
MSBD_INTERNAL void MSBDLAHidePills(UIView *fg) { DMLAHidePills(fg); }
MSBD_INTERNAL void MSBDLAMenuGone(NSString *why) { DMLAMenuGone(why); }
MSBD_INTERNAL void MSBDLAOpenCard(DMLAPill *pill) { DMLAOpenCard(pill); }
MSBD_INTERNAL DMLAPill *MSBDLAPillAt(UIView *fg, CGPoint p) { return DMLAPillAt(fg, p); }
MSBD_INTERNAL BOOL MSBDLAPillsEdge(UIView *fg, UIWindow *w, BOOL rtl, CGFloat *edge) { return DMLAPillsEdge(fg, w, rtl, edge); }
MSBD_INTERNAL void MSBDLAScreenOn(void) { DMLAScreenOn(); }

MSBD_INTERNAL NSString *MSBDPackageVersionLookup(NSString *package) { return DMPackageVersion(package); }
MSBD_INTERNAL NSString *MSBDJailbreakTitleNow(void) { return DMJailbreakTitle(); }
MSBD_INTERNAL NSString *MSBDJailbreakAfterRestartNow(void) { return DMJailbreakAfterRestart(); }

MSBD_INTERNAL BOOL MSBDMixAudioOn(void) { return DMMixAudioOn(); }
MSBD_INTERNAL void MSBDWatchAudioPlaying(void) { DMWatchAudioPlaying(); }
MSBD_INTERNAL NSArray<NSString *> *MSBDAudioCandidateBundleIDs(void) { return DMAudioCandidateBundleIDs(); }
MSBD_INTERNAL NSArray *MSBDAudioMenuItems(NSUInteger *countOut) { return DMAudioMenuItems(countOut); }
MSBD_INTERNAL void MSBDAudioRefreshOpenRows(void) { DMAudioRefreshOpenRows(); }
MSBD_INTERNAL void MSBDAudioSingleSourceUpdate(NSArray<NSString *> *playing, BOOL mixingJustChanged) { DMAudioSingleSourceUpdate(playing, mixingJustChanged); }
MSBD_INTERNAL float MSBDAudioVolumeForBundle(NSString *bid) { return DMAudioVolumeForBundle(bid); }
MSBD_INTERNAL int MSBDAudioVolumeToken(NSString *bid) { return DMAudioVolumeToken(bid); }
MSBD_INTERNAL void MSBDSetAudioVolumeAndNotify(NSString *bid, float value, BOOL commit) { DMSetAudioVolumeAndNotify(bid, value, commit); }

MSBD_INTERNAL BOOL MSBDMuteIconWanted(void) { return DMMuteIconWanted(); }
MSBD_INTERNAL UIImageView *MSBDMuteIcon(UIView *fg, CGFloat k) { return DMMuteIcon(fg, k); }
MSBD_INTERNAL UIImage *MSBDMuteGlyphForHeight(CGFloat iconH) { return DMMuteGlyph(iconH); }
MSBD_INTERNAL void MSBDRingerChanged(BOOL muted, NSString *why) { DMRingerChanged(muted, why); }
MSBD_INTERNAL int MSBDRingerMutedState(void) { return DMRingerMutedState(); }
MSBD_INTERNAL void MSBDReadRingerState(void) { DMReadRingerState(); }

#if DEBUG
MSBD_INTERNAL BOOL MSBDWiFiTrigger(NSString *cmd) { return DMWiFiTrigger(cmd); }
MSBD_INTERNAL BOOL MSBDBattTrigger(NSString *cmd) { return DMBattTrigger(cmd); }
MSBD_INTERNAL BOOL MSBDAPTrigger(NSString *cmd) { return DMAPTrigger(cmd); }
MSBD_INTERNAL void MSBDAPFakeBarItem(NSString *args) { DMAPFakeBarItem(args); }
MSBD_INTERNAL void MSBDAPFakeBarRecheck(UIView *bar) { DMAPFakeBarRecheck(bar); }
MSBD_INTERNAL BOOL MSBDLATrigger(NSString *cmd) { return DMLATrigger(cmd); }
#endif

#ifdef MSBD_M05_UNIT_TEST
MSBD_INTERNAL void MSBDTestBattResetService(void) { DMBattServiceForget(); }
MSBD_INTERNAL NSArray *MSBDTestBattMenuItems(NSString **sigOut) { return DMBattMenuItems(sigOut); }
MSBD_INTERNAL NSString *MSBDTestBattAXValue(void) { return DMBattAXValue(); }
MSBD_INTERNAL int MSBDTestBattFromNow(void) { return (int)gBattFrom; }
MSBD_INTERNAL void MSBDTestBattWhyNote(void) { DMBattWhyNote(); }
MSBD_INTERNAL void MSBDTestBattInsideOne(UIView *v, BOOL shown) { DMBattInsideOne(v, shown, DMBattNow()); }
MSBD_INTERNAL void MSBDTestBattHoldEveryBar(void) { DMBattHoldEveryBar(); }
#endif
