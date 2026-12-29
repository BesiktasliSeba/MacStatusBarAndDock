// MSBDCoreInit.x -- the start of MacStatusBarCore (Wave 2 M02): the ONE %ctor (every module's init, in today's order, every
// DMCtorSkip guard), Use Stock Status Bar (StockBar.h), SpringBoard's start-up assertion (StartupAssertion.h), the preferences
// (DMLoadPrefs / DMPrefsChanged), the tick (DMTickBody / DMTick), Welcome, Skip Lock, the context menus' init, the shared state
// they own. Mechanical move from StatusBar.x; the one %ctor of MacStatusBarCore, 0 ungrouped hooks.
// Mechanical move from StatusBar.x (Wave 2 M02); behaviour-preserving.
#define MSBD_CORE_INIT_TU 1
#import <mach-o/loader.h>
#ifndef DM_LOCK_BYPASS
#define DM_LOCK_BYPASS 0
#endif
#import <UIKit/UIKit.h>
#import <UIKit/UIGestureRecognizerSubclass.h>
#import <objc/runtime.h>
#import <stdio.h>
#import <spawn.h>
#import <unistd.h>
#import <sys/time.h>
#import <sys/sysctl.h>
#import <sys/utsname.h>
#import <dlfcn.h>
#import <mach-o/dyld.h>
#include <ptrauth.h>
#import <mach/mach.h>
#import <pthread.h>
#import <objc/message.h>
#import <sys/resource.h>
#import <NetworkExtension/NetworkExtension.h>
#import <sys/stat.h>
#import <notify.h>
#import <CoreText/CoreText.h>
#import <stdatomic.h>
#if __has_include(<substrate.h>)
#include <substrate.h>
#endif
extern int proc_pid_rusage(int pid, int flavor, rusage_info_t *buffer);
#define MSB_DOMAIN CFSTR("com.besiktasliseba.macstatusbar")
#define MSB_NOTIFY CFSTR("com.besiktasliseba.macstatusbar/prefsChanged")
#define MSB_PREWARM_REPUBLISH "com.besiktasliseba.macstatusbar.prewarm.republish"   // (as MSBDWindowCore.x: sshtoggled asks SpringBoard to republish its prewarm quit set)
#define MSBD_MEM_MODEL_NO_IMPL 1
#import "MSBDCoreInternal.h"
#import "MSBDNativeWindowFinder.h"
#define MSBD_DMFINDERWINDOW_DECLARED 1
#define MSBD_DMQUICKLOOK_DECLARED 1
#define MSBD_DMFINDERITEM_DECLARED 1
#import "MSBDDesktopNotes.h"
#import "MSBDMacSwitcher.h"
#import "MSBDSystemUtilities.h"
#import "MSBDDebugTriggers.h"
#import "MSBDCrashReporter.h"
__attribute__((visibility("hidden"))) void MSBDWebAppUnloadNoteStart(void);                   // (695: web apps that run on over SpringBoard's end)
__attribute__((visibility("hidden"))) void MSBDWebAppUnloadNoteFront(NSString *bundleID);   // (1.9.0 Web Apps WA4: MSBDWebAppUnload.m, common/WebAppUnload.h)
__attribute__((visibility("hidden"))) void MSBDWebAppSiteIconNoteLeft(NSString *bundleID);   // (1.9.0 Web Apps WA6, 291b: MSBDWebAppDock.m)
__attribute__((visibility("hidden"))) void MSBDWebAppLinksNoteFront(NSString *bundleID);    // (1.9.0 Web Apps, 273d: MSBDWebAppLinks.m, common/WebAppLinks.h)
__attribute__((visibility("hidden"))) void MSBDWebAppDockNoteFront(NSString *bundleID);     // (1.9.0 Web Apps, 291e: MSBDWebAppDock.m)
__attribute__((visibility("hidden"))) void MSBDDownloadPlaceInit(void);                       // (F64: Save Downloads To, MSBDDownloadPlace.m)
__attribute__((visibility("hidden"))) void MSBDIconZoomInit(void);                            // (a window grows out of its icon after SnowBoard's reload, MSBDIconZoom.m)
__attribute__((visibility("hidden"))) void MSBDWebAppHomeInit(void);                         // (307: Delete App and Rename on web app icons, MSBDWebAppHome.m)
#import "MSBDDisplayRegistry.h"
#import "MSBDInputRouter.h"
#import "MSBDControlCenterToday.h"
#import "../common/VersionGate.h"
#import "../common/KeyboardPillRule.h"   // (the Keyboard Button's iPadOS gate and stored default, shared with the Settings row and SpringBoard's move)
#import "../common/WelcomeRule.h"
#import "../common/LockedKeys.h"   // (whose a hardware key is while the Lock Screen or the Cover Sheet shows)
#import "../common/CrashGuard.h"
#import "../common/AerialTap.h"   // (Aerial's switch off for the length of a tap)
#import "../common/EngineBuilds.h"
#import "../common/MacPointerActive.h"
#import "../common/MacPointerStatus.h"
#import "../common/MacResizeCursor.h"
#import "../common/PointerAnim.h"
#import "../common/StageManagerAvailable.h"
#import "../common/SettingsRoot.h"
#import "../common/AlertQueue.h"
#import "../common/CCController.h"
#import "../common/Hypervisor.h"
#import "../common/ReduceMotion.h"
#import "../common/ShotMode.h"
#import "../common/OtherTweaks.h"
#import "../common/UpdateCheck.h"
#import "../common/VPNRespring.h"
#import "../common/GuidedAccess.h"
#import "../common/AXText.h"
#import "../common/FocusLock.h"
#import "../common/MenuKeys.h"
#import "../common/BarBackground.h"
#import "../common/DesktopCheck.h"
#import "../common/Relaunch.h"
#import "../common/SSHSwitch.h"
#import "../common/BatteryInside.h"
#import "../common/BatteryMenu.h"
#import "../common/SleepGuard.h"
#import "../common/FinderFolders.h"
#import "../common/HomeFolderRule.h"
#import "../common/BatteryHealthLink.h"
#import "../common/ScrollTurn.h"
#import "../common/NativeTurn.h"
#import "../common/SmoothDrag.h"
#import "../common/DisplayPrefs.h"
#import "../common/MenuBarHeight.h"
#import "../common/MenuBarSize.h"
#import "../common/BarEnds.h"
#import "../common/MacCardLook.h"
#import "../common/AppMenuRules.h"
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunused-function"   // (their helpers StatusBar.x alone calls)
#import "../common/Diag.h"   // (StatusBar.x includes it before the moved code too)
#import "../common/PointerShake.h"   // (StatusBar.x includes it before the moved code too)
#import "../common/ModifierTap.h"   // (StatusBar.x includes it before the moved code too)
#import "BarUnlock.h"   // (StatusBar.x includes it before the moved code too)
#import "../common/WindowSize.h"   // (StatusBar.x includes it before the moved code too)
#pragma clang diagnostic pop
#include "MSBDPublishedExports.h"
#import "MSBDCoreInitCore.h"
#import "MSBDCoreInit.h"

#import "StartupAssertion.h"         // (MSBDGiveBackStartupAssertion: SpringBoard's start-up power assertion given back once it is up, 1.7.8)
// ---- right-to-left system languages (1.3.3, audit H-1) ----
// With Arabic, Hebrew, Persian or Urdu as the iPad's language, iPadOS mirrors its status bar: the time and date region sits at the right end and the
// status icons at the left. A Mac's menu bar is mirrored the same way in those languages: the Apple menu at the right end with the menus going left
// from it, the clock and the menu extras at the left end. So our bar is worked out in leading coordinates -- x measured from the leading edge, the
// left in English and the right in Hebrew -- and each frame and sideways shift is turned into the view's own through these helpers (before 1.3.3
// the bar looked for the clock in the left half only: with a right-to-left language it took the battery percentage for the clock, or found nothing
// and kept every new status bar copy invisible for 30 s). Left-to-right languages: each helper hands back its input.
static unsigned gDMAppsGen = 0;
MSBD_INTERNAL unsigned MSBDAppsGen(void) { return gDMAppsGen; }   // (MSBDCoreInternal.h)
static unsigned gDMLocaleGen = 0;   // (+1 whenever the region, language or 12/24-hour setting changes: NSCurrentLocaleDidChangeNotification, %ctor)



static BOOL DMCoverSheetShown(void);
static void DMKeysLockSync(void);
// (Stage Manager engine: a window is named by its KEY -- "<bundle>|<scene identifier>", or the bundle alone for "the app's newest window"; SMWindowKey.h)
#include "../common/PointerShake.h"
static void DMStickyEnd(NSString *why) { MSBDStickyEnd(why); }           // (MSBDDesktopNotes.m: a sticky note being typed in ends, saved)
#ifndef MSBD_KSMBARH_DECLARED
#define MSBD_KSMBARH_DECLARED 1
#endif
#ifndef MSBD_DMSMATTRIBUTEDSIZE_DECLARED
#define MSBD_DMSMATTRIBUTEDSIZE_DECLARED 1
#endif
// (1.8.8.2, B69: each display's own menu bar -- the front a copy shows, its menus, its lights; below, with the displays' switchers, and common/BarFront.h)
@class SBApplication;
// (1.8.8.2, B81: the display in use with another display up -- set by the user's touch, click or bring-forward of a window there, held against
//  the transition an action from the other display's bar asks; below, with the displays' switchers, and common/DisplayInUse.h)
// ---- battery: one screen-on/off gate for SpringBoard's periodic work ----
// With the screen off nothing of ours needs to watch anything: every repeating timer registered here (DMGateTimer) stops (its next fire date is put
// far away), the 0.25 s DMTick chain parks itself and the Aerial 5.0 per-frame watch pauses; all of it starts again the moment the screen comes on.
// The signal is SpringBoard's own "com.apple.springboard.hasBlankedScreen" (state 1 = blank).
static BOOL gDMScreenOff = NO, gDMTickParked = NO;
static NSHashTable<NSTimer *> *gDMGatedTimers = nil;
static void DMGateTimer(NSTimer *t) {
    if (!t) return;
    if (!gDMGatedTimers) gDMGatedTimers = [NSHashTable weakObjectsHashTable];
    [gDMGatedTimers addObject:t];
    if (gDMScreenOff) t.fireDate = [NSDate distantFuture];
}
static void DMScreenPowerResume(void);
static void DMPruneSceneNotes(void);
static void DMWelcomeDismissForLock(void);
static BOOL gDMOffSinceBack = NO;   // the screen went off since the user was last back (DMWatchLock: the unlock's window follow-ups are due)
static CFTimeInterval gDMScreenOffAt = 0;   // when the screen last went off (DMAerial5WatchLock: the lock's chip restore on a device whose UI lock never flips)
// The device-orientation feed we start (DMRealInterfaceOrientation's UIDevice fallback, the Mac pointer's turn) runs only while the screen is on.
// UIKit keeps the accelerometer streaming to SpringBoard for as long as anyone in it asked for orientation notifications, screen off included, on
// iPadOS 15/16 (SpringBoard's CoreMotion thread with the screen off and locked: 1.28 s per 10 min on the M1 15.6.1, 1.53 s on the iPad 2 16.7.7;
// 17/18 quiet it themselves: 34 ms / 4 ms, battery-drain notes 1 Nov). UIDevice counts begins against ends, so ours are kept to one, here.
static BOOL gDMOrientFeedWanted = NO, gDMOrientFeedOn = NO;
static void DMOrientationFeedApply(void) {
    BOOL want = gDMOrientFeedWanted && !gDMScreenOff;
    if (want == gDMOrientFeedOn) return;
    gDMOrientFeedOn = want;
    if (want) [[UIDevice currentDevice] beginGeneratingDeviceOrientationNotifications];
    else [[UIDevice currentDevice] endGeneratingDeviceOrientationNotifications];
}
static void DMOrientationFeedWant(BOOL want) { gDMOrientFeedWanted = want; DMOrientationFeedApply(); }
static void DMScreenPowerChanged(BOOL off) {
    if (off == gDMScreenOff) return;
    gDMScreenOff = off;
    DMOrientationFeedApply();   // (first: the screen on again, a reading is due before anything asks for one)
    if (off) { gDMOffSinceBack = YES; gDMScreenOffAt = CACurrentMediaTime(); }
    if (off) DMWelcomeDismissForLock();   // (the welcome alert never waits on the Lock Screen)
    if (off) DMCloseOverlaysForScreenOff();   // (menus and panels too: a quick Face ID unlock showed the old menu for a moment, layering audit F11)
    if (off) DMStickyEnd(@"the screen went off");   // (a sticky note being typed in: saved, the focus lock given back before the Lock Screen, 1.8.8.1)
    if (off) DMKeysLockSync();   // (1.9.5.2: our windows and the desktop give the keyboard back before the Lock Screen; the watcher sleeps with the screen)
    for (NSTimer *t in gDMGatedTimers.allObjects) if (t.valid) t.fireDate = off ? [NSDate distantFuture] : [NSDate dateWithTimeIntervalSinceNow:0.05];
    if (!off) DMScreenPowerResume();
}
static void DMScreenPowerWatch(void) {
    static int token = 0; if (token) return;
    notify_register_dispatch("com.apple.springboard.hasBlankedScreen", &token, dispatch_get_main_queue(), ^(int t) {
        uint64_t st = 0; notify_get_state(t, &st);
        DMScreenPowerChanged(st != 0);
    });
    static int lockToken = NOTIFY_TOKEN_INVALID;   // (a lock or unlock: the bar look and the watcher follow at once)
    if (lockToken == NOTIFY_TOKEN_INVALID) notify_register_dispatch("com.apple.springboard.lockstate", &lockToken, dispatch_get_main_queue(), ^(int t) { (void)t; MSBDIdleWakeAll(); });
    uint64_t st = 0; notify_get_state(token, &st); gDMScreenOff = st != 0;
    DMOrientationFeedApply();   // (a SpringBoard started with the screen off: the feed asked for earlier waits for the screen)
}
// ---- Use Stock Status Bar (Settings > Status Bar; off by default): the whole run is one mode, decided in %ctor (a change needs a respring). ----
// On: none of our status bar, menus, windowing, engine integration or audio mixing runs (StockBar.h starts only what stays); the gates below are the
// few places shared code must also know it.
static BOOL gStockBar = NO;      // this SpringBoard runs with the stock status bar
static BOOL gStockStored = NO;   // the switch as stored now (a full run sees it turned on before its respring)
static BOOL DMStockBarPending(void) { return !gStockBar && gStockStored; }
static BOOL DMStockBarSwitch(void) {   // (missing = off: new installs and updaters keep the Mac status bar, no freeze needed)
    CFPreferencesAppSynchronize(MSB_DOMAIN);
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("stockStatusBar"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL on = v && CFGetTypeID(v) == CFBooleanGetTypeID() && CFBooleanGetValue(v);
    if (v) CFRelease(v);
    return on;
}
static void DMStockPendingChanged(void);
#include "../common/WindowSize.h"   // (the size a new window opens at, Window Size, on every engine: 1.8.0 item 4 -- plain C, tools/test-windowsize.sh)
#include "../common/ModifierTap.h"   // (the volume and backlight chords beside those keys, and the switch's name -- plain C, tools/test-modifiertap.sh)
#include "TitleBarRule.h"   // (a double tap on a window's title bar: Fill, Zoom, Minimize or nothing, as macOS's setting, 1.8.3 item 8 -- plain C, tools/test-titlebar.sh)
#include "../common/WindowOrder.h"   // (windows brought to the front as on a Mac, and Keep Covered Windows in Front: 1.8.4.1 items 6 and 7 -- plain C, tools/test-windoworder.sh)
#include "A5FitPass.h"   // (Aerial 5.x's fit-to-screen pass as it shows from outside: 1.7.2 -- plain C, tools/test-a5fitpass.sh)
#include "A5WakeFollow.h"   // (the steps after Aerial 5's round-icon minimize, each when Aerial's animation has run out: 1.7.4 -- plain C, tools/test-a5wake.sh)
#include "A5LockCatch.h"    // (what that catch makes of a window: the lock's, back by itself, or kept as it was -- 1.7.9 G-4b -- plain C, tools/test-a5lockcatch.sh)
#include "DisplayDesk.h"
#include "../common/IdlePulse.h"   // (the shared idle rule: full for the settle, then a slower fallback -- plain C, tools/test-idletimers.sh)
static BOOL gOwnBarUnderFloor = NO;   // our own field's input bar (hardware keyboard) is up in keyboard windows under the Dock's floor (set by DMPlaceKeyboardPill)
static id DMCall(id obj, NSString *name) {
    SEL sel = NSSelectorFromString(name);
    if (!obj || ![obj respondsToSelector:sel]) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(obj, sel);
}
// SpringBoard's managers (lock screen, backlight, Cover Sheet). iPadOS 17+: asked the way SpringBoard itself asks, +sharedInstanceIfExists -- the first
// +sharedInstance creates the manager and crashes on purpose when that is too early, and its -init can run our hooks again inside that same run-once
// block (issue #1: iPad 7, 18.2.1, the Mac status bar crashed at every respring). nil = not made yet. 15/16: +sharedInstance, as before.
static id DMSBManager(const char *cls) {
    Class c = objc_getClass(cls);
    if (!c) return nil;
    static int newOS = -1; if (newOS < 0) newOS = [NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 17;
    if (newOS) { SEL e = NSSelectorFromString(@"sharedInstanceIfExists"); if ([c respondsToSelector:e]) return ((id (*)(id, SEL))objc_msgSend)((id)c, e); }
    return DMCall(c, @"sharedInstance");
}
// A manager only if SpringBoard has made it already (+sharedInstanceIfExists); nil where the class has no such method (never made by us).
static id DMSBManagerExisting(const char *cls) {
    Class c = objc_getClass(cls);
    SEL e = NSSelectorFromString(@"sharedInstanceIfExists");
    return c && [c respondsToSelector:e] ? ((id (*)(id, SEL))objc_msgSend)((id)c, e) : nil;
}
static NSString *DMBoolStr(id obj, NSString *name) {
    SEL sel = NSSelectorFromString(name);
    if (!obj || ![obj respondsToSelector:sel]) return @"n/a";
    return ((BOOL (*)(id, SEL))objc_msgSend)(obj, sel) ? @"Y" : @"N";
}

// Is Control Center on screen at all (presenting, open, or animating away)?
// Bug (reported): Control Center came down and went away by itself right after resprings, on both iPads. The [ccshow] log caught the cause on the M1:
// this check, called from the status bar's setAlpha: hook during startup, asked for +[SBControlCenterController sharedInstance] before SpringBoard had
// created Control Center, which made SpringBoard create it on the spot -- and creating it shows its window for a moment. Now the controller is only
// asked once SpringBoard has made the Control Center window on its own (our SBControlCenterWindow hook sets gCCWindowSeen); before that the answer is
// simply "not active".
static BOOL gCCWindowSeen = NO;
static id DMControlCenterController(void) {   // (15-17: the shared instance as SpringBoard made it, never made by us; 18: the main scene's -- CCController.h)
#if DEBUG
    if (DMTestFlag("/tmp/msb-ccquery-asbuilt")) {   // (debug: +sharedInstance, which makes it when it is not there, as before 1.8.0.1)
        Class c = objc_getClass("SBControlCenterController"); SEL s = NSSelectorFromString(@"sharedInstance");
        if (c && [(id)c respondsToSelector:s]) return ((id (*)(id, SEL))objc_msgSend)((id)c, s);
    }
#endif
    return MSBDControlCenterController();
}
static BOOL DMControlCenterActive(void) {
    if (!gCCWindowSeen) return NO;
    id cc = DMControlCenterController();
    return [DMBoolStr(cc, @"isPresented") isEqualToString:@"Y"] || [DMBoolStr(cc, @"isVisible") isEqualToString:@"Y"];
}




// ===== private SpringBoard declarations (compile-time only; every call is guarded) =====
#ifndef MSBD_SBAPPLICATION_DECLARED
#define MSBD_SBAPPLICATION_DECLARED 1
@interface SBApplication : NSObject
- (NSString *)bundleIdentifier;
- (NSString *)displayName;
@end
#endif
// MilkyWay4's window (title bar with its own red/yellow/green circles); only touched when MilkyWay is installed
@interface AXWindowView : UIView
- (NSString *)bundleIdentifier;
- (void)closeButtonAction:(id)sender;
- (void)updateLayers;
@end
@interface SBBacklightController : NSObject
+ (instancetype)sharedInstance;
- (BOOL)screenIsOn;
- (void)turnOnScreenFullyWithBacklightSource:(long long)source;
@end
@interface LSApplicationWorkspace : NSObject
+ (instancetype)defaultWorkspace;
- (BOOL)openSensitiveURL:(NSURL *)url withOptions:(NSDictionary *)options;
- (BOOL)openApplicationWithBundleID:(NSString *)bundleID;
@end

// ===== actions ==========================================================
// SpringBoard sends itself the one request sbreload sends (common/Relaunch.h: reason "respring", options 5), on every iPadOS; sbreload itself only where
// this iPadOS has no such request. Until 1.8.4.3 sbreload came first where SpringBoard may start it (15-17), and that restarted SpringBoard twice on
// 16 and 17: sbreload stops SpringBoard and backboardd through launchd when they haven't restarted 2 s after its request, and on the A12Z (18.5, run
// by hand) the new SpringBoard and backboardd came up and were stopped again 2 s later, the second pair 5 s on (pid poll, 10 Nov: 7 s and a second
// fade to black lost on every respring); the request alone gave one start. (18 refuses SpringBoard's spawn of sbreload anyway: EPERM.) Until 1.7.4
// the fallback was -_relaunchSpringBoardNow, gone since iPadOS 17 (1.7.4 item 6).
// SpringBoard's start-up power assertion (iPadOS 16-18, StartupAssertion.h) given back: a minute after the start, and before any respring of ours.
static void DMGiveBackStartupAssertionNow(NSString *when) {
    NSString *what = nil;
    int n = MSBDGiveBackStartupAssertion(&what);
    if (n) DM_FEATURE_MARK("startup-assertion-given-back");
    DMLog([NSString stringWithFormat:@"[power] start-up assertion %@: %@", when, what ?: @"-"]);
}


static void DMOpenURL(NSString *urlString, NSString *tag);   // (defined below)
static void DMNativeStepBackForOpen(NSString *what);   // (an app or link opened by us for the user: the native windows step back -- defined after NativeWindow.h)





// openSensitiveURL is a synchronous round trip; on the main thread it froze
// SpringBoard for a moment, so it always runs in the background.
static void DMOpenURL(NSString *urlString, NSString *tag) {
#if MSBD_EXT15
    if (DM_EXT15 && [NSThread isMainThread] && [urlString hasPrefix:@"prefs:"]) MSBExt15AfterTVMenuOpen(@"com.apple.Preferences");   // (a Settings page from a TV menu: Settings on the TV)
#endif
    DMNativeStepBackForOpen(tag);   // (the app the link opens comes forward, the one already in front behind Finder too)
    urlString = MSBDSettingsLink(urlString);   // (a link into our Settings pages as Settings' root list needs it: iPadOS 18's is in General, common/SettingsRoot.h)
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSURL *url = [NSURL URLWithString:urlString];
        LSApplicationWorkspace *ws = [objc_getClass("LSApplicationWorkspace") defaultWorkspace];
        BOOL ok = [ws respondsToSelector:@selector(openSensitiveURL:withOptions:)] &&
                  [ws openSensitiveURL:url withOptions:nil];
        DMLog([NSString stringWithFormat:@"[action] %@, opened=%d", tag, ok]);
    });
}






@class AXWindowView;
// ---- The status bar's classes (1.2.4, issue #5). iPadOS 15/16: SpringBoard's status bar is UIKit's (UIStatusBarWindow > UIStatusBar_Modern >
// SpringBoard is still starting: the first 8 s after our constructor ran (1.8.0.1). It was the process's age from its exec, and a SpringBoard
// spawned while the one before it was still going (an install's respring) ran its tweaks' constructors 10.4 s after that: everything that waits for
// the start took SpringBoard for up from our first line, and our Control Center asked SpringBoard to make its controller before SpringBoard's
// launch had made what that needs -- SpringBoard went down at its start (iPad 2 16.7.7, ElleKit's Safe Mode after it). Our constructor runs in
// SpringBoard's own start, before its launch, however late that is. Debug /tmp/msb-starting-asbuilt: the process's age, as before.
static CFTimeInterval gDMLoadedAt = 0;   // (our constructor's first line, CACurrentMediaTime: set in %ctor)
static BOOL DMStarting(void) {
    static BOOL over = NO;
    if (over) return NO;
#if DEBUG
    if (DMTestFlag("/tmp/msb-starting-asbuilt")) { if (DMProcessAge() >= 8.0) { over = YES; return NO; } return YES; }
#endif
    if (gDMLoadedAt > 0 && CACurrentMediaTime() - gDMLoadedAt >= 8.0) { over = YES; return NO; }
    return YES;
}
// (forward declarations StatusBar.x had for the code below)
static BOOL DMWelcomePref(CFStringRef key);
static void DMWelcomeSetPref(CFStringRef key, CFPropertyListRef value);
static void DMDotsApply(void);   // (Hide Multitasking Dots: only while an engine runs, defined with DMLoadPrefs)
// ---- Stage Manager as the engine (active engine below) ----
static UIView *DMFindMilkyWayWindow(NSString *bundleID);
// ---- smooth transitions ------------------------------------------------------------------------------------------


// The app's MilkyWay window: never one on its way out (MilkyWay keeps a closed window in its layer for its animation), and of two windows of one
// app the front-most one shown (1.4.2: the Window menu took the back-most one, a second window of the same app that MilkyWay had made -- both show
// the app's one scene -- and DMWindowLayout's bring-to-front then made every other layout pick the other window: a layout to the frame that window
// already had changed nothing and sent the app no size, so its content stayed at the size of the last layout).
static UIView *DMFindMilkyWayWindow(NSString *bundleID) {
    Class layerClass = objc_getClass("AXPassthroughWindow");
    Class viewClass = objc_getClass("AXWindowView");
    UIWindow *layer = [layerClass respondsToSelector:@selector(sharedInstance)] ? ((id (*)(id, SEL))objc_msgSend)((id)layerClass, @selector(sharedInstance)) : nil;
    UIView *found = nil, *shown = nil;
    for (UIView *v in layer.subviews) {   // (back to front)
        if (!viewClass || ![v isKindOfClass:viewClass] || ![[(AXWindowView *)v bundleIdentifier] isEqualToString:bundleID]) continue;
        if ([objc_getAssociatedObject(v, kStageClosingKey) boolValue]) continue;
        found = v;
        if (!v.hidden && !DMWindowMinimized(v)) shown = v;
    }
    return shown ?: found;
}

// (forward declarations StatusBar.x had for the code below)
static void DMWatchLock(void);
// ---- after an unlock: wake every window's app ----
%group SkipLock
%hook SBBootDefaults
- (BOOL)dontLockAfterCrash {
    return DMSkipLockWanted() && DMNoPasscodeSet() ? YES : %orig;
}
%end
%end
static void DMSkipLockInit(void) {   // (only where SpringBoard has that switch, as a BOOL getter)
    Class c = objc_getClass("SBBootDefaults");
    Method m = c ? class_getInstanceMethod(c, NSSelectorFromString(@"dontLockAfterCrash")) : NULL;
    char ret[8] = {0};
    if (m) method_getReturnType(m, ret, sizeof(ret));
    if (!m || (ret[0] != 'B' && ret[0] != 'c')) { DMLog(@"[lock] -[SBBootDefaults dontLockAfterCrash] not found here: skip Lock Screen after respring is off"); return; }
    %init(SkipLock);
}
static void DMSkipLockAfterRespring(id mgr, BOOL locked) {
    static CFTimeInterval started = 0, last = 0; static BOOL done = NO, issued = NO;
    if (done) return;
    if (!DMSkipLockWanted()) { done = YES; return; }
    if (!started) started = CACurrentMediaTime();
    if (CACurrentMediaTime() - started > 15.0 || (issued && !locked)) { done = YES; return; }   // (only during the first seconds after SpringBoard starts)
    // Once SpringBoard has been seen unlocked for 2 s, any Cover Sheet that comes down later is the user's (or the status bar clock's Today
    // View), not the post-respring Lock Screen: never "unlock" it (seen on the iPad 2: it fired at a Today View opened 16 s after a respring).
    static CFTimeInterval unlockedSince = 0;
    if (!locked) { if (!unlockedSince) unlockedSince = CACurrentMediaTime(); else if (CACurrentMediaTime() - unlockedSince > 2.0) done = YES; return; }
    unlockedSince = 0;
    if (!DMNoPasscodeSet()) { done = YES; return; }
    if (![mgr respondsToSelector:NSSelectorFromString(@"_unlockWithRequest:cancelPendingRequests:completion:")] || !NSClassFromString(@"SBLockScreenUnlockRequest")) { done = YES; return; }
    if (CACurrentMediaTime() - last < 1.0) return;
    last = CACurrentMediaTime(); issued = YES;
    DMLog(@"[lock] no passcode set: skipping the Lock Screen after the respring");
    if (!DMTryUnlock(mgr, 2, 1)) done = YES;   // (an unlock request from source 1; unlockUIFromSource:withOptions: with source 0 did nothing)
}
// The Lock Screen clock (SBFLockScreenDateViewController) subscribes to SBUIPreciseClockTimer, a per-frame display link that finds the exact minute
// change, and unsubscribes when the Lock Screen goes away. A respring that skips the Lock Screen (dontLockAfterCrash above) never shows or hides it,
// so the subscription stays for good: with the display link running, SpringBoard and backboardd wake on every frame of the ProMotion screen
// (~120 times a second) on an idle Home Screen (M1, 2026-09-25: 1 of the 2 subscribers there). The controller's own -_updateState, which it runs
// itself when it appears or disappears, sees it is not visible and ends the subscription; it starts again as usual when the Lock Screen shows.
// Only a controller that is not visible but still subscribed (that stale state) is touched.
static void DMSettleLockScreenClock(void) {
    id dvc = DMCall(DMCall(DMSBManager("SBLockScreenManager"), @"coverSheetViewController"), @"dateViewController");
    SEL update = NSSelectorFromString(@"_updateState");
    if (!dvc || ![dvc respondsToSelector:update]) return;
    id visible = nil, token = nil;
    @try { visible = [dvc valueForKey:@"_isVisible"]; token = [dvc valueForKey:@"_timerToken"]; } @catch (id e) { return; }
    if (![visible isKindOfClass:[NSNumber class]] || [visible boolValue] || !token) return;
    ((void (*)(id, SEL))objc_msgSend)(dvc, update);
    id after = nil; @try { after = [dvc valueForKey:@"_timerToken"]; } @catch (id e) {}
    DMLog([NSString stringWithFormat:@"[lock] the Lock Screen clock was still ticking while not shown: %@", after ? @"still subscribed" : @"stopped"]);
}
// K-5 (iPad mini 4, 15.8.8, Touch ID: the Home Screen with only the Apple menu after an unlock): every status bar copy remembers whether its last
// layout was the locked one (the Lock Screen or the Cover Sheet down: only the Apple menu, no lights, no titles), and the 0.2 s watcher compares
// that with the state now on every tick, laying the copy out again when they differ -- not only when it sees isUILocked or the Cover Sheet change.
// A lock and its unlock can both fall outside the watcher's ticks (it is parked while the screen is off, and a Touch ID wake can unlock before its
// first tick), and then it sees no change: a copy laid out during the Lock Screen moment kept its locked look on the Home Screen. "Locked" is the
// layout's own test (DMBarLockedNow), so the real Lock Screen and the Cover Sheet never show more than before.
static const void *kBarLaidOutLockedKey = &kBarLaidOutLockedKey;   // @YES / @NO: the copy's last full layout was / was not the locked one
// The Cover Sheet (the Lock Screen, or Notification Center pulled down) over the status bar, for the bar's locked look: shown and NOT on its way out
// (the rule: BarUnlock.h, Mac-tested). 1.7.1 item 11 (KT, M1: after an unlock our items came back late, and all at once): the locked look followed
// -isPresented / -isVisible, which stay YES until the Cover Sheet's dismissal has finished -- 2.0 s after a wake on the M1 (measured 30 Oct, wake at
// 0: from 0.5 s on the Home Screen showed, -isPresented 0, -dismissingCoverSheet 1, -isTransitioning 1, -isVisible 1 until 2.05 s; our titles and
// lights came at 2.07 s, in one frame). -isVisibleAndNotDisappearing turns NO as the dismissal starts: the unlocked look is built while the Cover
// Sheet leaves, and its returning items fade in once (DMBarFadeBack). (cs: the manager, nil = not made yet.)
#include "BarUnlock.h"
// A pull of Notification Center that has not committed yet (the finger still on it, or let go short of the line): the Cover Sheet shows, but it
// is not over the bar yet -- before 1.7.4 the bar took its locked look as the pull began and faded its items back in when a pull was let go,
// a flash (1.7.1 leftover, 1.7.4 item 3a). SpringBoard's own calls (DMCoverSheetPullInit): the user's present gesture began / the sliding
// controller commits to the presented or the dismissed end. A pull that commits takes the locked look then; a pull let go never changed the bar.
static BOOL gDMCSPullPending = NO;
static CFTimeInterval gDMCSPullAt = 0;   // (when it began: a pull with no commit is forgotten after 10 s)
static BOOL DMCoverSheetCoversBarOf(id cs) {
    NSString *v = DMBoolStr(cs, @"isVisibleAndNotDisappearing");
    int vnl = [v isEqualToString:@"n/a"] ? -1 : [v isEqualToString:@"Y"];
    int pulling = gDMCSPullPending && CACurrentMediaTime() - gDMCSPullAt < 10.0;
#if DEBUG
    if (DMTestFlag("/tmp/msb-nopullhold")) pulling = 0;   // (debug: as before 1.7.4)
#endif
    return MSBDCoverSheetCoversBarPulled(MSBDCoverSheetCoversBar(vnl, [DMBoolStr(cs, @"isPresented") isEqualToString:@"Y"], [DMBoolStr(cs, @"isVisible") isEqualToString:@"Y"]), pulling);
}
static BOOL DMCoverSheetCoversBar(void) { return DMCoverSheetCoversBarOf(DMSBManager("SBCoverSheetPresentationManager")); }
static BOOL DMBarLockedNow(void) {   // (issue #1: on 17+ never off the main thread while SpringBoard starts; the managers only as they exist, DMSBManager)
    // (iPadOS 17 start on the Lock Screen: this answered NO for the first 8 s, so the Lock Screen's copy -- no clock there -- was taken for one still
    //  being built, held, given up by the safety release and left stock; the unlock then refilled it without a layout pass: the stock bar until
    //  something laid it out (KT, 17.5.1). The managers are asked the way SpringBoard asks them (+sharedInstanceIfExists: never made by us, nil =
    //  not made yet = not locked as far as we know), on the main thread, which is what issue #1 needed.)
    if (DMNewOS() && DMStarting()) {   // (only managers SpringBoard has made: +sharedInstanceIfExists, never +sharedInstance -- review finding 1)
        if (![NSThread isMainThread]) return NO;
        id lock = DMSBManagerExisting("SBLockScreenManager"), cs = DMSBManagerExisting("SBCoverSheetPresentationManager");
        return MSBDBarLockedLook(DMLockUp(lock), DMCoverSheetCoversBarOf(cs));
    }
    return MSBDBarLockedLook(DMLockUp(DMSBManager("SBLockScreenManager")), DMCoverSheetCoversBar());
}
// The Cover Sheet starts to leave (an unlock, Notification Center pushed up): every status bar copy is laid out now, in its unlocked look when the
// bar's lock test says so (DMBarLockedNow), instead of at the watcher's next tick (up to 0.2 s later). Hooked only where SpringBoard's own call is
// there with the expected types (DMCoverSheetLeavingInit); the watcher does the same otherwise.
static void DMRelayoutUnattachedBars(NSString *why);
static void DMBackAfterScreenOff(NSString *why, double zetsuDelay);
// Every live status bar copy that is in a window but not ours yet (no logo) is laid out again: after an unlock, the Cover Sheet going up or coming
// down, the end of the start-up (17+), and when its leading region gets its time label (17+). iPadOS fills the leading region at the unlock without
// a layout pass of the foreground view, so a copy that was not ours stayed stock (17.5.1; 18.5 the same, plans/ipados18-compat.md). 15/16 too: the
// time label comes back with no layout pass there either (iPad 2 16.7.7 frame bursts, 30 Oct: DMBarLayoutAgainBeforeDraw's note); until 1.8.7.7 this
// returned on 15/16, taking the unlock's own pass for granted, and the Lock Screen's copy after a respring (never ours: no clock there) stayed stock
// after any unlock past DMEnsureLogo's last look, ~42 s (GitHub issue #14, 16.3.1). setNeedsLayout: our layout runs in this run loop's layout pass,
// before the frame is drawn -- no stock frame; held by it (its -layoutSubviews hook) and released as ours, iOS's items asked then.
static void DMRelayoutUnattachedBars(NSString *why) {
    int n = 0;
    for (UIView *fg in gAllBarCopies.allObjects) {
        if (!fg.window || objc_getAssociatedObject(fg, kLogoKey)) continue;
        [fg setNeedsLayout]; n++;
    }
    static CFTimeInterval lastLog = 0;
    if (n && DMTestFlag("/tmp/macstatusbar-debug") && CACurrentMediaTime() - lastLog > 1.0) { lastLog = CACurrentMediaTime(); DMLog([NSString stringWithFormat:@"[attach] %d status bar copy(ies) not ours yet laid out again (%@)", n, why]); }
}
static void DMHideAppBarItemsNow(void) {
    for (UIView *fg in gCopies.allObjects) {
        DMHideAppBarItemsOf(fg);
        [fg setNeedsLayout];
    }
}
static int gDMTouchWatchArm = 5;   // (debug touchwatch: the next touch sequences traced -- the first ones after SpringBoard starts and after each unlock)
static NSString *gDMTouchWatchWhy = @"SpringBoard start";
// The windows' follow-ups once the user is back after the screen was off: Zetsu's windows the lock collapsed into their pills opened again
// (DMZetsuAfterUnlock), every window's app woken (DMWakeAllStages). Run at most once a second: as the Cover Sheet starts to leave (DMBarCoverLeaving,
// since 1.7.4), and from the watcher (DMWatchLock: the reported unlock, or the screen-off cue) where that was not seen -- they can meet.
// (locked again right after an unlock, or dark: what an unlock had put off does not run then, 677 -- the apps of every window were woken in the dark, and
//  windows opened behind the Lock Screen; the next unlock does it)
static BOOL DMAwayAgain(void) { return gDMScreenOff || DMLockUp(DMSBManager("SBLockScreenManager")); }
static void DMBackAfterScreenOff(NSString *why, double zetsuDelay) {
    static CFTimeInterval lastAt = -10;
    gDMOffSinceBack = NO;
    DMRunHeldForBack();
    if (gStockBar || CACurrentMediaTime() - lastAt < 1.0) return;   // (stock status bar: the engine's windows are its own business)
    lastAt = CACurrentMediaTime();
    extern void DMZetsuAfterUnlock(void);
    // (zetsuDelay: 0.4 s at the reported unlock -- the Cover Sheet may still be on its way up then --; none once the Cover Sheet is gone: the pills
    //  showed for 0.4 s more after the swipe up, M1 7 Oct)
    if (zetsuDelay <= 0) DMZetsuAfterUnlock();
    else dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(zetsuDelay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (DMAwayAgain()) { lastAt = -10; return; } DMZetsuAfterUnlock(); });
    for (NSNumber *ms in @[@600, @1600]) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(ms.intValue * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ if (DMAwayAgain()) { lastAt = -10; return; } DMWakeAllStages([NSString stringWithFormat:@"%d ms after %@", ms.intValue, why]); });
}
static void DMWatchLock(void) {
    static BOOL wasLocked = NO, seenFirst = NO;
    id mgr = DMSBManager("SBLockScreenManager");
    SEL sel = NSSelectorFromString(@"isUILocked");
    if (![mgr respondsToSelector:sel]) return;
    BOOL locked = ((BOOL (*)(id, SEL))objc_msgSend)(mgr, sel);
    DMSkipLockAfterRespring(mgr, locked);
    {   // (the first minute after SpringBoard starts and 2-10 s after each unlock, every 2 s while unlocked)
        static CFTimeInterval firstSeen = 0, unlockedAt = 0, lastSettle = 0;
        CFTimeInterval now = CACurrentMediaTime();
        if (!firstSeen) firstSeen = now;
        if (locked) unlockedAt = 0; else if (!unlockedAt) unlockedAt = now;
        if (!locked && now - lastSettle > 2.0 && (now - firstSeen < 60.0 || (now - unlockedAt > 2.0 && now - unlockedAt < 10.0))) { lastSettle = now; DMSettleLockScreenClock(); }
    }
    {   // the Cover Sheet coming down or going up while unlocked: the status bars lay out again (only the Apple menu while it is down; back as
        //  soon as it starts to leave: DMCoverSheetCoversBar)
        static BOOL wasCover = NO;
        BOOL cover = DMCoverSheetCoversBar();
        if (cover != wasCover) {
            wasCover = cover;
            if (cover) DMStickyEnd(@"the Cover Sheet came down");   // (1.8.8.1: a sticky note's typing never goes on under it)
            if (cover) DMHideAppBarItemsNow(); else for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout];
            DMRelayoutUnattachedBars(cover ? @"Cover Sheet down" : @"Cover Sheet up");
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout]; DMRelayoutUnattachedBars(@"Cover Sheet, 0.4 s later"); });
        }
    }
    // (the user back after the screen was off although iPadOS never reported the UI locked -- no passcode: the wake showed the Cover Sheet while
    //  -isUILocked stayed NO, so no locked/unlocked change was seen here and Zetsu's windows stayed in the pills the lock had put them in (M1
    //  7 Oct, pre-existing since the Zetsu engine came). Back = the screen on, not locked, the Cover Sheet gone. Since 1.7.4 the follow-ups
    //  start as the Cover Sheet starts to leave (DMBarCoverLeaving): this is the fallback where that call is not hooked.)
    if (gDMOffSinceBack && !gDMScreenOff && !locked && !DMCoverSheetShown() && seenFirst && !wasLocked) {
        DMLog(@"[lock] back after the screen was off (no lock reported): the unlock's window follow-ups run");
        DMBackAfterScreenOff(@"the screen was off", 0);
    }
    {   // K-5: each copy's last layout against the state now (kBarLaidOutLockedKey) -- whatever was or was not seen changing
        BOOL barLocked = DMBarLockedNow(), hid = NO;
        NSArray *copies = gCopies.allObjects;
#if DEBUG
        if (DMTestFlag("/tmp/msb-nok5")) copies = @[];   // (debug kill switch: the re-check off, for the before/after test)
#endif
        for (UIView *fg in copies) {
            NSNumber *laid = objc_getAssociatedObject(fg, kBarLaidOutLockedKey);
            if (!laid || laid.boolValue == barLocked) continue;
            if (barLocked && !hid) { hid = YES; DMHideAppBarItemsNow(); }   // (locked: the titles go at once, as on a reported lock)
            objc_setAssociatedObject(fg, kBarLaidOutLockedKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (asked once; its layout records it again)
            [fg setNeedsLayout];
            static CFTimeInterval lastLog = 0;
            if (CACurrentMediaTime() - lastLog > 2.0) { lastLog = CACurrentMediaTime(); DMLog([NSString stringWithFormat:@"[lock] a status bar laid out %@ while the screen is %@ (isUILocked %d, Cover Sheet %d): laid out again", laid.boolValue ? @"locked" : @"unlocked", barLocked ? @"locked or covered" : @"unlocked", DMLockUp(mgr), DMCoverSheetShown()]); }
        }
    }
    if (!seenFirst) { seenFirst = YES; wasLocked = locked; return; }
    if (locked == wasLocked) return;
    wasLocked = locked;
    DMLog([NSString stringWithFormat:@"[lock] screen %@", locked ? @"locked" : @"unlocked"]);
    if (locked) DMStickyEnd(@"locked");   // (1.8.8.1: a sticky note being typed in ends, saved; no focus lock left for the passcode field)
    if (!locked) { gDMTouchWatchArm = 3; gDMTouchWatchWhy = @"unlock"; }
    // every status bar copy lays out again: locked, only the Apple menu (no traffic lights, no menu titles); unlocked, everything back
    if (locked) DMHideAppBarItemsNow(); else for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout];
    DMRelayoutUnattachedBars(locked ? @"locked" : @"unlocked");
    if (!locked) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout]; DMRelayoutUnattachedBars(@"unlocked, 0.5 s later"); });
    if (!locked) DMBackAfterScreenOff(@"unlock", 0.4);   // (Zetsu's collapsed windows opened again, every window's app woken)
}
// (forward declarations StatusBar.x had for the code below)
// ---- resize-corner grip: a small, non-interactive hint that a window's corner can be dragged to resize it ----
static BOOL gShowWindowButtons;   // the preference itself is set further down
// ---- launching an app that already has a window shows that window (either engine) ----
static UIView *DMFindMilkyWayWindow(NSString *bundleID);
// ===== Finder + Edit menus ====================================================
// NativeWindow, MacFolder, Finder, FinderFolders, TextWindow, DriveEject, DriveStyle, DockTrash & ICleanerPanel live in MSBDNativeWindowFinder.m (Wave 1 M11).
// Our own code opens an app or a link for the user (a menu row, a notice's button, Take Me There, Choose Engine, Edit Go Menu…, Finder or Spotlight
// opening an app): that app comes forward, as on a Mac, so an active native window (Finder) steps back -- also when the app is the one already in
// front behind it, whose coming forward the front-app watcher (DMNativeTick) can't see as a change (iPad 2 16.7.7, 1.6.0, Stage Manager and Zetsu:
// Edit Go Menu… with Finder active over a Settings window put Settings full screen behind Finder's window, the menu bar still saying Finder; the
// Dock's icon tap had the same cause, SBIconView's hook). Left alone while Finder drags to an app (its share drag opens the target itself).
static void DMNativeStepBackForOpen(NSString *what) {
    if (![NSThread isMainThread]) { dispatch_async(dispatch_get_main_queue(), ^{ DMNativeStepBackForOpen(what); }); return; }
    if (!gNativeActive || (gFD && !gFD.finished)) return;
    DMLog([NSString stringWithFormat:@"[native] %@ opened for the user: native windows inactive", what ?: @"an app"]);
    DMNativeSetActive(nil);
}
#include "../common/EditMenuRule.h"
static void DMDesktopStartEarly(void) { MSBDDesktopStartEarly(); }
static void DMWPApplyPref(void) { MSBDWallpaperApplyPref(); }
static void DMWPTick(void) { MSBDWallpaperTick(); }
// (the forward declarations MacSwitcher.h gave the code below; MacSwitcher.h moved into MSBDMacSwitcher.m, Wave 1 M13)
// (the forward declarations RecentStrip.h gave the code below; RecentStrip.h moved into MSBDMacSwitcher.m, Wave 1 M13)
// (the forward declarations MacSwitcherButton.h gave the code below; MacSwitcherButton.h moved into MSBDMacSwitcher.m, Wave 1 M13)
// ===== preferences (Settings > Mac Status Bar) ===============================
static BOOL gShowSeconds = NO;   // (off for new installs, like macOS; an update keeps it on: sshtoggled --freeze-defaults)
static BOOL gShowWindowButtons = YES;   // Settings > Mac Status Bar > Window Buttons
static BOOL gHideMultitaskingDots = YES;   // Settings > Mac Status Bar > Multitasking: the three dots at the top centre of full-screen apps
static __weak UIView *gDotsAffordance = nil;   // SpringBoard's _SBTopAffordanceView (the last one laid out)
static BOOL gDotsOwnChange = NO;   // (set while we change the dots view ourselves: not SpringBoard's wish)
static const void *kDotsWantHiddenKey = &kDotsWantHiddenKey, *kDotsWantAlphaKey = &kDotsWantAlphaKey;   // (SpringBoard's own wishes for the dots view)
static NSHashTable<UIView *> *gDotsViews = nil;   // (every dots view laid out while ours: all of them follow a switch change, not only the last one)
static BOOL gShowSpotlight = YES;       // Settings > Mac Status Bar > Search
static BOOL gBlockPointerPull = NO;   // Settings > Pointer > Block Pointer Pull-Down (on by default: DMReadBlockPointerPull)
// ---- Today View section tail (preferences below) ----


// Hide Multitasking Dots: only while windowing is on AND a window engine really runs (with none, the dots are the only way to Split View / Slide
// Over). The engine is decided a few seconds after the start (Aerial's crash-loop guard, engines loading after us), so "no engine" counts only
// from 12 s on; DMActiveEngine calls this again whenever its answer changes.
static BOOL gHideDotsWanted = YES, gDotsEngineSettled = NO;
static void DMDotsApply(void) {
    BOOL wasHidden = gHideMultitaskingDots;
    // (Stage Manager picked as the engine: no third-party engine is coming, and its own chrome hides the dots -- SMEngine's
    //  -[SBTopAffordanceDotsView setAlpha:] -- so the affordance views are left alone from the start, not hidden for the first 12 s)
    gHideMultitaskingDots = gHideDotsWanted && (DMActiveEngine() != DMEngineNone || (!gDotsEngineSettled && !DMSMEnginePicked()));
    if (wasHidden != gHideMultitaskingDots) dispatch_async(dispatch_get_main_queue(), ^{   // (switched: the dots showing now follow at once, not at the next app)
        NSMutableArray<UIView *> *views = [NSMutableArray arrayWithArray:gDotsViews.allObjects ?: @[]];
        if (gDotsAffordance && ![views containsObject:gDotsAffordance]) [views addObject:gDotsAffordance];
        for (UIView *aff in views) {   // (every app's dots, not only the last one laid out: the others stayed hidden until SpringBoard set them again)
            if (!gHideMultitaskingDots) {   // (SpringBoard's own last wishes, which our hide overrode)
                NSNumber *h = objc_getAssociatedObject(aff, kDotsWantHiddenKey), *a = objc_getAssociatedObject(aff, kDotsWantAlphaKey);
                gDotsOwnChange = YES;
                aff.hidden = h ? h.boolValue : NO;
                aff.alpha = a ? a.doubleValue : 1.0;
                gDotsOwnChange = NO;
            }
            [aff setNeedsLayout]; [aff layoutIfNeeded];
        }
    });
}
static void DMReadBlockPointerPull(void) {   // Settings > Pointer > Block Pointer Pull-Down (also read in stock mode, StockBar.h)
    BOOL blockPull = YES;   // on unless switched off in Settings
    CFPropertyListRef pullRef = CFPreferencesCopyValue(CFSTR("noTopEdgePull"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (pullRef) {
        if (CFGetTypeID(pullRef) == CFBooleanGetTypeID()) blockPull = CFBooleanGetValue(pullRef);
        CFRelease(pullRef);
    }
    gBlockPointerPull = blockPull;
}
// Strict lookup of only our own domain (CFPreferencesCopyAppValue also walks the global search list
// and once returned a stray value for a generic key on this device).
// Tint Resize Handles, said to MacAppBridge in every app (state 1 on / 2 off): off, an app does not look for its window's color. Posted when it
// changes: the app in front starts or stops at once. Also said when nothing of the windows runs here (Use Stock Status Bar, Mac Status Bar off).
__attribute__((noinline)) static void DMTintSwitchSay(BOOL tint) {
    static int tintToken = NOTIFY_TOKEN_INVALID; static uint64_t tintPublished = 0;   // (0 is a token like any other)
    if (tintToken == NOTIFY_TOKEN_INVALID && notify_register_check("com.besiktasliseba.appbridge.tintgrips", &tintToken) != NOTIFY_STATUS_OK) { tintToken = NOTIFY_TOKEN_INVALID; return; }
    uint64_t want = tint ? 1 : 2;
    if (want == tintPublished) return;
    uint64_t was = 0; notify_get_state(tintToken, &was);
    notify_set_state(tintToken, want); tintPublished = want;
    if (was != want) notify_post("com.besiktasliseba.appbridge.tintgrips");
}
static void DMLoadPrefs(void) {
    CFPreferencesAppSynchronize(MSB_DOMAIN);
    MSBDSpotlightReadPrefs();
    BOOL show = NO;
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("showSeconds"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (v) {
        if (CFGetTypeID(v) == CFBooleanGetTypeID()) show = CFBooleanGetValue(v);
        CFRelease(v);
    }
    gShowSeconds = show;

    BOOL showSpot = YES;
    CFPropertyListRef spotRef = CFPreferencesCopyValue(CFSTR("showSpotlight"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (spotRef) {
        if (CFGetTypeID(spotRef) == CFBooleanGetTypeID()) showSpot = CFBooleanGetValue(spotRef);
        CFRelease(spotRef);
    }
    gShowSpotlight = showSpot;
    {   // the Dock's "Swipe Down Opens App Library" takes the swipe only while this button is shown (Dock.x): the state is this SpringBoard's pid
        // while shown, else 0 (stock mode, the line off or safe mode never reach here, so a stale pid from an earlier SpringBoard never matches)
        static int spotToken = 0;
        if (!spotToken) notify_register_check("com.besiktasliseba.macstatusbar.spotlightshown", &spotToken);
        if (spotToken) notify_set_state(spotToken, showSpot ? (uint64_t)getpid() : 0);
    }

    BOOL today = YES;
    CFPropertyListRef todayRef = CFPreferencesCopyValue(CFSTR("clockOpensToday"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (todayRef) { if (CFGetTypeID(todayRef) == CFBooleanGetTypeID()) today = CFBooleanGetValue(todayRef); CFRelease(todayRef); }
    {
        BOOL tn = YES;   // Notifications in Today View: on unless switched off
        CFPropertyListRef tnRef = CFPreferencesCopyValue(CFSTR("todayNotifications"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (tnRef) { if (CFGetTypeID(tnRef) == CFBooleanGetTypeID()) tn = CFBooleanGetValue(tnRef); CFRelease(tnRef); }
        gTodayNotifications = tn;
    }
    gClockOpensToday = today;   // (applied to the Home Screen by the tick, never from here: DMLoadPrefs also runs in %ctor, and asking
                                // SBIconController for its sharedInstance that early hung SpringBoard at start -- Phase 2b, build 155)

    DMReadBlockPointerPull();

    BOOL showButtons = YES;
    {   // Settings > Turn Off Traffic Lights (full-screen apps); an older install only has "Show Window Buttons", which stays in force until the new switch is used
        CFPropertyListRef hideRef = CFPreferencesCopyValue(CFSTR("hideTrafficLights"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (hideRef && CFGetTypeID(hideRef) == CFBooleanGetTypeID()) showButtons = !CFBooleanGetValue(hideRef);
        else {
            CFPropertyListRef buttonsRef = CFPreferencesCopyValue(CFSTR("showWindowButtons"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            if (buttonsRef) { if (CFGetTypeID(buttonsRef) == CFBooleanGetTypeID()) showButtons = CFBooleanGetValue(buttonsRef); CFRelease(buttonsRef); }
        }
        if (hideRef) CFRelease(hideRef);
    }
    gShowWindowButtons = showButtons;
    {   // Magnify Traffic Lights (1.8.6, KT 10 Nov; the pointer 1.8.8): on unless switched off -- a finger or the pointer on the lights grows them: a finger into a pill to pick from, the pointer a little where they are (LightMagnify.h)
        BOOL mag = YES;
        CFPropertyListRef magRef = CFPreferencesCopyValue(CFSTR("magnifyTrafficLights"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (magRef) { if (CFGetTypeID(magRef) == CFBooleanGetTypeID()) mag = CFBooleanGetValue(magRef); CFRelease(magRef); }
        if (mag != gLightMagnify) DMLog([NSString stringWithFormat:@"[lights] Magnify Traffic Lights %@", mag ? @"on: a finger or the pointer on the lights grows them" : @"off: the lights as before"]);
        gLightMagnify = mag;
        BOOL stays = YES;   // Tap to Enlarge (453, KT 22 Dec): on unless switched off -- a finger's tap makes the lights big, the next tap acts (LightLatch.h); only with Magnify Traffic Lights
        CFPropertyListRef staysRef = CFPreferencesCopyValue(CFSTR("tapEnlargesTrafficLights"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (staysRef) { if (CFGetTypeID(staysRef) == CFBooleanGetTypeID()) stays = CFBooleanGetValue(staysRef); CFRelease(staysRef); }
        if (stays != gLightTapStays) DMLog([NSString stringWithFormat:@"[lights] Tap to Enlarge %@", stays ? @"on: a tap makes the lights big, the next one acts" : @"off: a tap acts at once"]);
        gLightTapStays = stays;
    }
    {
        BOOL hideDots = YES;
        CFPropertyListRef dotsRef = CFPreferencesCopyValue(CFSTR("hideMultitaskingDots"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (dotsRef) { if (CFGetTypeID(dotsRef) == CFBooleanGetTypeID()) hideDots = CFBooleanGetValue(dotsRef); CFRelease(dotsRef); }
        gHideDotsWanted = hideDots && DMWindowingEnabled();   // (windowing off: the dots are iPadOS's own way to multitask, so they come back)
        static BOOL settleQueued = NO;   // (the engine is decided a few seconds after the start: until then the dots stay as wanted)
        if (!settleQueued) { settleQueued = YES; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(12 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ gDotsEngineSettled = YES; DMDotsApply(); }); }
        DMDotsApply();
    }
    {   // Prewarm Apps (Windows & Multitasking, 1.7.5): a boolean stored, else off on a 2 GB iPad and on with more (1.7.7: common/PrewarmDefault.h,
        // as the switch in Settings shows it; the default is never written); off, dasd refuses every prewarm (the quit set's file says so)
        CFPropertyListRef pw = CFPreferencesCopyValue(CFSTR("prewarmApps"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        int stored = MSBDPrewarmAppsStored(pw);
        if (pw) CFRelease(pw);
        DMPrewarmAppsSet(MSBDPrewarmAppsOn(stored, MSBDPrewarmRAM()) != 0);
    }
    {   // Keyboard Button in Status Bar (iPadOS 15-18: common/KeyboardPillRule.h): on unless switched off across supported iPadOS versions
        BOOL tidy = YES;
        CFPropertyListRef pillRef = CFPreferencesCopyValue(CFSTR("tidyKeyboardPill"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (pillRef) { if (CFGetTypeID(pillRef) == CFBooleanGetTypeID()) tidy = CFBooleanGetValue(pillRef); CFRelease(pillRef); }
        gTidyKeyboardPill = MSBDKeyboardPillOn(tidy, [NSProcessInfo processInfo].operatingSystemVersion.majorVersion);
    }
    DMPill16ApplyPref(gTidyKeyboardPill && !gStockBar);
    {   // Window Size (Windows & Multitasking, 1.8.0 item 4): "small" / "large" stored; never set (the default, never written) or anything else Default
        CFPropertyListRef ws = CFPreferencesCopyValue(CFSTR(kMSBDWindowSizeKey), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        int size = MSBDWindowSizeFromStored(ws);
        if (ws) CFRelease(ws);
        if (size != gWindowSizeChoice) DMLog([NSString stringWithFormat:@"[winsize] Window Size: %s (new windows from now on)", MSBDWindowSizeName(size)]);
        gWindowSizeChoice = size;
    }
    DMAppSizesLoad();   // (App Window Sizes, 1.8.8: each app's own size over Window Size; a change forgets that app's places, never on the first read)
    {   // New Windows Open at Fill (Windows & Multitasking, 1.8.3 item 2): off unless switched on. Window Tiling Keys (Keyboard, item 3): never set,
        // on (1.8.7, new installs; an update had it written off where it was never set: sshtoggled's defaults v5)
        BOOL fill = NO, keys = YES;
        CFPropertyListRef fr = CFPreferencesCopyValue(CFSTR(kMSBDNewWindowsFillKey), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (fr) { if (CFGetTypeID(fr) == CFBooleanGetTypeID()) fill = CFBooleanGetValue(fr); CFRelease(fr); }
        CFPropertyListRef kr = CFPreferencesCopyValue(CFSTR(kMSBDWindowKeysKey), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (kr) { if (CFGetTypeID(kr) == CFBooleanGetTypeID()) keys = CFBooleanGetValue(kr); CFRelease(kr); }
        if (fill != gNewWindowsFill) DMLog([NSString stringWithFormat:@"[winsize] New Windows Open at Fill %@", fill ? @"on" : @"off"]);
        if (keys != gWindowKeysOn) DMLog([NSString stringWithFormat:@"[winkeys] Window Tiling Keys %@", keys ? @"on" : @"off"]);
        CFPropertyListRef tr = CFPreferencesCopyValue(CFSTR(kMSBDTitleDoubleTapKey), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        int title = MSBDTitleActionFromStored(tr && CFGetTypeID(tr) == CFStringGetTypeID() ? [(__bridge NSString *)tr UTF8String] : NULL);
        if (tr) CFRelease(tr);
        BOOL titleChanged = title != gTitleDoubleTap;
        if (titleChanged) DMLog([NSString stringWithFormat:@"[titlebar] Double-Tap a Title Bar to: %s", MSBDTitleActionName(title)]);
        gNewWindowsFill = fill; gWindowKeysOn = keys; gTitleDoubleTap = title;
        DMWindowKeysApply();
        if (titleChanged) DMTitleTapSettingChanged();
        // Keep Covered Windows in Front (Windows & Multitasking, 1.8.4.1 item 7): off unless switched on (common/WindowOrder.h, KeepCovered.h)
        CFPropertyListRef kc = CFPreferencesCopyValue(CFSTR(kMSBDKeepCoveredKey), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        BOOL keepCovered = kc && CFGetTypeID(kc) == CFBooleanGetTypeID() && CFBooleanGetValue(kc);
        if (kc) CFRelease(kc);
        if (keepCovered != gKeepCoveredInFront) {
            DMLog([NSString stringWithFormat:@"[keepcovered] Keep Covered Windows in Front %@", keepCovered ? @"on" : @"off"]);
            DMKeepCoveredReset();   // (nothing kept from before the change, review 1.8.4.1 L5)
        }
        gKeepCoveredInFront = keepCovered;
    }
    {   // Recent Windows Strip (Aerial, Zetsu and MilkyWay4, 1.8.8.2 F29): off unless switched on (1.8.8.2.1), a boolean only (RecentStrip.h; it runs where
        // common/RecentStripRule.h MSBDRecentStripOS says, the row's own rule)
        CFPropertyListRef rs = CFPreferencesCopyValue(CFSTR("recentStrip"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        BOOL recentStrip = (rs && CFGetTypeID(rs) == CFBooleanGetTypeID() && CFBooleanGetValue(rs));
        if (rs) CFRelease(rs);
        if (recentStrip != gRStripPref) DMLog([NSString stringWithFormat:@"[recentstrip] Recent Windows Strip %@", recentStrip ? @"on" : @"off"]);
        if (gRStripPref && !recentStrip) DMRStripSwitchedOff();   // (1.8.8.4: the windows a swap or a drag put there come back; minimized ones stay)
        gRStripPref = recentStrip;
    }
    {   // Recent Apps with Left-Edge Swipe (Stage Manager engine, 1.8.4.2): off unless switched on (DMSMStripRevealBegin)
        static BOOL stripLoaded = NO;
        CFPropertyListRef sw = CFPreferencesCopyValue(CFSTR("smStripSwipe"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        BOOL stripSwipe = sw && CFGetTypeID(sw) == CFBooleanGetTypeID() && CFBooleanGetValue(sw);
        if (sw) CFRelease(sw);
        // (only on iPadOS 16 to 18, where Stage Manager has its strip: the rule of common/OwnPageRows.h MSBDStripSwipeOS, which leaves the row out
        //  elsewhere and is not included here)
        long stripMajor = [NSProcessInfo processInfo].operatingSystemVersion.majorVersion;
        if (stripMajor < 16 || stripMajor > 18) stripSwipe = NO;
        if (stripSwipe != gSMStripSwipe) DMLog([NSString stringWithFormat:@"[smengine] Recent Apps with Left-Edge Swipe %@", stripSwipe ? @"on" : @"off"]);
        // (turned on again by the user, not at a start: a stop for a slow end on this build is cleared, DMSMStripEndSlow, review 1.8.4.5 M1)
        if (stripLoaded && stripSwipe && !gSMStripSwipe) DMSMStripClearSlowEnd();
        stripLoaded = YES;
        gSMStripSwipe = stripSwipe;
    }
    {   // Resize Handles (Stage Manager engine): ours (default) or Stage Manager's own
        CFPropertyListRef hs = CFPreferencesCopyValue(CFSTR("resizeHandleStyle"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        gSMAppleHandles = hs && CFGetTypeID(hs) == CFStringGetTypeID() && [(__bridge NSString *)hs isEqualToString:@"stagemanager"];
        if (hs) CFRelease(hs);
        dispatch_async(dispatch_get_main_queue(), ^{ if (DMSMEngine()) DMSMRefreshBars(); });   // (Stage Manager engine only: logic test C1)
    }
    {   // Tint Resize Handles: off unless switched on (1.1.0: untinted handles for everyone who never chose tinting -- deliberately NOT
        // frozen for updates in the root helper's OldDefaults: only Settings ever writes this key, so a stored "on" is someone's own choice and stays)
        BOOL tint = NO;
        CFPropertyListRef tintRef = CFPreferencesCopyValue(CFSTR("tintResizeHandles"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (tintRef) { if (CFGetTypeID(tintRef) == CFBooleanGetTypeID()) tint = CFBooleanGetValue(tintRef); CFRelease(tintRef); }
        gTintGrips = tint;
        DMTintSwitchSay(tint);
    }
    DMShowResizeHandlesLoadPref();   // (Show Resize Handles: Always / Front Window Only / Never, ShowResizeHandles.h)
    {   // Esc Ends Typing in Windows (on unless switched off): published for MacAppBridge in every app (apps cannot read these preferences), state 1 on / 2 off
        BOOL esc = YES;
        CFPropertyListRef escRef = CFPreferencesCopyValue(CFSTR("escEndsTyping"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (escRef) { if (CFGetTypeID(escRef) == CFBooleanGetTypeID()) esc = CFBooleanGetValue(escRef); CFRelease(escRef); }
        static int escToken = 0; static uint64_t escPublished = 0;
        if (!escToken) notify_register_check("com.besiktasliseba.appbridge.escends", &escToken);
        uint64_t want = esc ? 1 : 2;
        if (escToken && want != escPublished) { notify_set_state(escToken, want); escPublished = want; DMLog([NSString stringWithFormat:@"[prefs] Esc Ends Typing in Windows: %@", esc ? @"on" : @"off"]); }
    }
    {   // Show Apps' Own Menus (1.8.5 item 3, AppMenus.h): on unless switched off (1.8.6, KT 10 Nov); published for MacAppBridge in every app as well (DMAMApplyPref)
        BOOL amOn = YES;
        CFPropertyListRef amRef = CFPreferencesCopyValue(CFSTR("appOwnMenus"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (amRef) { if (CFGetTypeID(amRef) == CFBooleanGetTypeID()) amOn = CFBooleanGetValue(amRef); CFRelease(amRef); }
        DMAMApplyPref(amOn);
    }
    {   // Scroll Menus That Don't Fit (1.8.8.2, MenuStrip.h): on unless switched off; not offered in 1.8.9.5 (MSBD_SCROLL_MENUS_SHIPPED 0): off, a stored YES ignored
        BOOL scroll = YES;
        CFPropertyListRef scrollRef = CFPreferencesCopyValue(CFSTR("scrollMenus"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (scrollRef) { if (CFGetTypeID(scrollRef) == CFBooleanGetTypeID()) scroll = CFBooleanGetValue(scrollRef); CFRelease(scrollRef); }
        scroll = MSBD_SCROLL_MENUS_SHIPPED && scroll;
        if (scroll != gScrollMenus) DMLog([NSString stringWithFormat:@"[menustrip] Scroll Menus That Don't Fit %@", scroll ? @"on" : @"off"]);
        gScrollMenus = scroll;
    }
    {
        BOOL mute = YES;   // Show Mute Icon: on unless switched off
        CFPropertyListRef muteRef = CFPreferencesCopyValue(CFSTR("showMuteIcon"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (muteRef) { if (CFGetTypeID(muteRef) == CFBooleanGetTypeID()) mute = CFBooleanGetValue(muteRef); CFRelease(muteRef); }
        gShowMuteIcon = mute;
    }
    {   // Wi-Fi Menu: on unless switched off, where this iPad has what it needs (DMWiFiSupported; DMWiFiApplyPref: iPadOS 15-17, DMWiFiOSOK, and only
        // once iOS's Wi-Fi item could be left out)
        BOOL wifi = YES;
        CFPropertyListRef wifiRef = CFPreferencesCopyValue(CFSTR("wifiMenu"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (wifiRef) { if (CFGetTypeID(wifiRef) == CFBooleanGetTypeID()) wifi = CFBooleanGetValue(wifiRef); CFRelease(wifiRef); }
        DMWiFiApplyPref(wifi && (gSBItemHooks & 16) && DMWiFiSupported());
    }
    {   // Battery Menu: on unless switched off, updaters too (BatteryMenu.h DMBattApplyPref; common/BatteryMenu.h MSBDBattMenuOn)
        CFPropertyListRef bmRef = CFPreferencesCopyValue(CFSTR(MSBD_BATT_MENU_KEY), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        BOOL isBool = bmRef && CFGetTypeID(bmRef) == CFBooleanGetTypeID();
        DMBattApplyPref(MSBDBattMenuOn(isBool, isBool && CFBooleanGetValue(bmRef)));
        if (bmRef) CFRelease(bmRef);
    }
    {   // AirPods Menu (1.8.8.1): on unless switched off, updaters too (AirPodsMenu.h DMAirPodsApplyPref; common/AirPodsMenu.h MSBDAirPodsMenuOn)
        CFPropertyListRef apRef = CFPreferencesCopyValue(CFSTR(MSBD_AIRPODS_MENU_KEY), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        BOOL isBool = apRef && CFGetTypeID(apRef) == CFBooleanGetTypeID();
        DMAirPodsApplyPref(MSBDAirPodsMenuOn(isBool, isBool && CFBooleanGetValue(apRef)));
        if (apRef) CFRelease(apRef);
    }
    {   // Battery Percentage in Icon (1.8.4.2): off unless switched on (BatteryMenu.h, common/BatteryInside.h)
        CFPropertyListRef bi = CFPreferencesCopyValue(CFSTR(kMSBDBatteryInsideKey), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        DMBattInsideApplyPref(bi && CFGetTypeID(bi) == CFBooleanGetTypeID() && CFBooleanGetValue(bi));
        if (bi) CFRelease(bi);
    }
    {   // Live Activities in Menu Bar (1.8.4 item 1) and its page's kinds: each on unless switched off, updaters too (LiveActivities.h DMLAApplyPrefs:
        // applied once SpringBoard has been up 8 s; common/LiveActivities.h MSBDLASwitchOn)
        static const char *const laKeys[5] = { MSBD_LA_KEY, MSBD_LA_NP_KEY, MSBD_LA_TIMERS_KEY, MSBD_LA_CALLS_KEY, MSBD_LA_APPS_KEY };
        BOOL la[5];
        for (int i = 0; i < 5; i++) {
            CFStringRef key = CFStringCreateWithCString(NULL, laKeys[i], kCFStringEncodingUTF8);
            CFPropertyListRef laRef = key ? CFPreferencesCopyValue(key, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost) : NULL;
            BOOL isBool = laRef && CFGetTypeID(laRef) == CFBooleanGetTypeID();
            la[i] = MSBDLASwitchOn(isBool, isBool && CFBooleanGetValue(laRef));
            if (laRef) CFRelease(laRef);
            if (key) CFRelease(key);
        }
        DMLAApplyPrefs(la[0] && !DMCtorSkip("liveact"), la[1], la[2], la[3], la[4]);
    }
    {   // Activity Monitor in the App Library: on unless switched off (MSBDSystemUtilities.m MSBDAppLibraryApplyPref)
        BOOL al = YES;
        CFPropertyListRef alRef = CFPreferencesCopyValue(CFSTR("activityMonitorInLibrary"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (alRef) { if (CFGetTypeID(alRef) == CFBooleanGetTypeID()) al = CFBooleanGetValue(alRef); CFRelease(alRef); }
        MSBDAppLibraryApplyPref(al && !DMCtorSkip("applib"));
        // (iPadOS's Command-Tab lists it while its window exists whatever that switch says -- KT, 1.7.8 review m2: its hooks at the start, once, where
        //  read; classes only, as our constructor needs: MSBDSystemUtilities.m MSBDActMonCmdTabInstall)
        if (!DMCtorSkip("cmdtab")) MSBDActMonCmdTabInstall();
    }
    {   // Home Minimizes Windows (1.7.9): on unless switched off, for every user, updaters too (KT 2 Nov; no OldDefaults line in the root helper) --
        // going Home minimizes the windows (above DMMinimize). Its hooks once, when it is first on: the gesture's lift (MacSwitcher.h
        // DMMSWHookActivation), the App Switcher's tap beside its cards, Cmd-H's shortcut (to leave it out) and the Home button's single press
        // (DMMSWHookHomeButton, below)
        BOOL hm = YES;
        CFPropertyListRef hmRef = CFPreferencesCopyValue(CFSTR("homeMinimizesWindows"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (hmRef) { if (CFGetTypeID(hmRef) == CFBooleanGetTypeID()) hm = CFBooleanGetValue(hmRef); CFRelease(hmRef); }
        hm = hm && !DMCtorSkip("homeaway");
        if (hm != gHomeMinimizes) DMLog([NSString stringWithFormat:@"[homeaway] Home Minimizes Windows %@", hm ? @"on: going Home minimizes the windows" : @"off: the windows stay at Home"]);
        gHomeMinimizes = hm;
        // Adapt to Trackpad & Mouse (1.8.8.1): on unless switched off, for every user, updaters too (no OldDefaults line in the root helper) -- with a
        // trackpad or mouse connected Home leaves the windows (DMHomeAdaptMinimizes, above DMHomeAwayRun). Nothing of its own to hook: Home
        // Minimizes Windows' hooks serve it
        BOOL ha = YES;
        CFPropertyListRef haRef = CFPreferencesCopyValue(CFSTR("homeMinimizesAdapt"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (haRef) { if (CFGetTypeID(haRef) == CFBooleanGetTypeID()) ha = CFBooleanGetValue(haRef); CFRelease(haRef); }
        if (ha != gHomeAdapt) DMLog([NSString stringWithFormat:@"[homeaway] Adapt to Trackpad & Mouse %@", ha ? @"on: with a trackpad or mouse connected, Home leaves the windows" : @"off: Home Minimizes Windows alone decides"]);
        gHomeAdapt = ha;
        if (hm) { DMMSWHookActivation(); DMHomeAwayHookDismissTap(); DMHomeAwayHookKeys(); }
    }
    {   // Snap Windows to Edges (1.8.6): on unless switched off (DMSnapOff)
        BOOL sn = YES;
        CFPropertyListRef snRef = CFPreferencesCopyValue(CFSTR("snapWindowsToEdges"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (snRef) { if (CFGetTypeID(snRef) == CFBooleanGetTypeID()) sn = CFBooleanGetValue(snRef); CFRelease(snRef); }
        if (sn != gSnapWindows) DMLog([NSString stringWithFormat:@"[snap] Snap Windows to Edges %@", sn ? @"on" : @"off: windows stay where they are let go"]);
        gSnapWindows = sn;
    }
    {   // Drag a Corner to Make a Window (1.8.9.11, 225): off unless switched on (MSBDWindowState.x, section CornerGrab.h)
        BOOL cg = NO;
        CFPropertyListRef cgRef = CFPreferencesCopyValue(CFSTR("cornerDragToWindow"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (cgRef) { if (CFGetTypeID(cgRef) == CFBooleanGetTypeID()) cg = CFBooleanGetValue(cgRef); CFRelease(cgRef); }
        DMCornerGrabApply(cg);
    }
    {   // Mac Switcher: off unless switched on (DMMSWApplyPref: iPadOS 15-17, DMMSWOSOK, and only when its self-check passed)
        BOOL msw = NO;
        CFPropertyListRef mswRef = CFPreferencesCopyValue(CFSTR("macSwitcher"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (mswRef) { if (CFGetTypeID(mswRef) == CFBooleanGetTypeID()) msw = CFBooleanGetValue(mswRef); CFRelease(mswRef); }
        DMMSWApplyPref(msw && !DMCtorSkip("macswitcher"));
        DMMSWHookHomeButton();   // (once, when it or Home Minimizes Windows is first on: the Home button's presses, MacSwitcherButton.h)
        // Go to the App's Desktop (1.7.1): off unless switched on -- opening an app whose windows are all on other desktops brings its window here
        // (MacSwitcher.h DMMSWBringHere, MacSwitcherSM.h); on, that desktop comes, as before
        BOOL go = NO;
        CFPropertyListRef goRef = CFPreferencesCopyValue(CFSTR("goToAppDesktop"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (goRef) { if (CFGetTypeID(goRef) == CFBooleanGetTypeID()) go = CFBooleanGetValue(goRef); CFRelease(goRef); }
        if (go != gMSWGoToAppDesk) DMLog([NSString stringWithFormat:@"[macswitcher] Go to the App's Desktop %@", go ? @"on: an app opened goes to its window's desktop" : @"off: an app's window comes to the desktop it is opened on"]);
        gMSWGoToAppDesk = go;
        // Swipe Up to Quit (1.8.6, KT 10 Nov): on unless switched off -- in the view a window flicked up, or swiped up with two fingers on a trackpad,
        // quits its app as the App Switcher's swipe-up does (MacSwitcher.h DMMSWFlickEnd / DMMSWScrollPan, the rule in MSWFlick.h)
        BOOL sq = YES;
        CFPropertyListRef sqRef = CFPreferencesCopyValue(CFSTR("mswSwipeUpQuit"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (sqRef) { if (CFGetTypeID(sqRef) == CFBooleanGetTypeID()) sq = CFBooleanGetValue(sqRef); CFRelease(sqRef); }
        if (sq != gMSWSwipeQuit) DMLog([NSString stringWithFormat:@"[macswitcher] Swipe Up to Quit %@", sq ? @"on: a window flicked up in the view quits its app" : @"off: a flick up is a drag, as before"]);
        gMSWSwipeQuit = sq;
    }
    {
        CGFloat scale = 0.82;
        BOOL stored = NO;
        CFPropertyListRef ccRef = CFPreferencesCopyValue(CFSTR("controlCenterScale"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (ccRef) { double d = 0; if (CFGetTypeID(ccRef) == CFNumberGetTypeID() && CFNumberGetValue(ccRef, kCFNumberDoubleType, &d)) { scale = d; stored = YES; } CFRelease(ccRef); }
        gCCScale = MIN(1.0, MAX(0.5, scale));
        // (the same slider sizes our own Control Center, 1.8.0: CCPanel.h -- never set, ours stays at 1, as it was; 0.82 is BigSurCenter's own default)
        if (stored != gCCPSizeStored || (stored && scale != gCCPSizeValue)) DMLog([NSString stringWithFormat:@"[ccpanel] Control Center Size %@", stored ? [NSString stringWithFormat:@"%.3f", scale] : @"never set (1)"]);
        gCCPSizeStored = stored; gCCPSizeValue = stored ? scale : 1.0;
    }
    {   // "Mix Audio Between Apps": published as notification state for the MixAudio tweak in every app (1 = mixing off; an app that never heard of it sees 0 = on)
        BOOL mix = YES;
        CFPropertyListRef mixRef = CFPreferencesCopyValue(CFSTR("mixAudio"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (mixRef) { if (CFGetTypeID(mixRef) == CFBooleanGetTypeID()) mix = CFBooleanGetValue(mixRef); CFRelease(mixRef); }
        static int mixToken = 0;
        if (!mixToken) notify_register_check("com.besiktasliseba.mixaudio.disabled", &mixToken);
        uint64_t before = 0;
        if (mixToken) notify_get_state(mixToken, &before);
        if (mixToken && before != (mix ? 0 : 1)) { notify_set_state(mixToken, mix ? 0 : 1); notify_post("com.besiktasliseba.mixaudio.disabled"); }
    }
    {   // "Use Stock Status Bar" switched while this (full) run goes on: takes effect after a respring, but the engines get their settings back now
        BOOL was = gStockStored;
        gStockStored = DMStockBarSwitch();
        if (was != gStockStored) DMStockPendingChanged();
    }
    BOOL styleMW = YES;   // (the windows always have the same button look, a darker title bar and no app name: "Style Windows" is not a choice any more)
    gStyleMilkyWay = styleMW;
    CFPropertyListRef engineRef = CFPreferencesCopyValue(CFSTR("windowEngine"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    NSString *engineText = engineRef ? CFBridgingRelease(engineRef) : nil;
    gEnginePref = [engineText isKindOfClass:[NSString class]] ? engineText : nil;
    if ([gEnginePref isEqualToString:@"milkyway"] && [[NSProcessInfo processInfo] isOperatingSystemAtLeastVersion:(NSOperatingSystemVersion){16, 0, 0}]) gEnginePref = nil;   // (MilkyWay4 does not run on iOS 16: whatever is installed)
    if (MSBDAerialTapMend()) DMLog(@"[prefs] the last SpringBoard ended in the middle of a tap with Aerial's switch off: on again");
    {   // "Open Apps as Windows" starts unticked on a fresh install (a person turns it on once they are ready, rather than every icon tap already
        // opening a window from the first respring). Only touched once, ever, and only if truly untouched (Aerial or MilkyWay already has a real
        // value here, on an existing setup, and this leaves it alone).
        CFPropertyListRef doneRef = CFPreferencesCopyValue(CFSTR("windowedLaunchInitialized"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (!doneRef) {
            Boolean aerialValid = false, milkywayValid = false;
            CFPreferencesAppSynchronize(CFSTR("com.uzra.aerial"));
            CFPreferencesGetAppBooleanValue(CFSTR("AerialEnabled"), CFSTR("com.uzra.aerial"), &aerialValid);
            CFPropertyListRef mwRef = CFPreferencesCopyValue(CFSTR("openAsWindows"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            milkywayValid = mwRef != NULL; if (mwRef) CFRelease(mwRef);
            // (Aerial's own domain is written only while Aerial is installed, so nothing of Aerial's is left on a device that never had it; until it
            // is installed, this first-run step stays pending and runs again at the next start)
            BOOL aerialHere = access("/var/jb/usr/lib/TweakInject/Aerial.dylib", F_OK) == 0 || access("/var/jb/usr/lib/TweakInject/Aerial.disabled", F_OK) == 0;
            if (!aerialValid && aerialHere) { CFPreferencesSetAppValue(CFSTR("AerialEnabled"), kCFBooleanFalse, CFSTR("com.uzra.aerial")); CFPreferencesAppSynchronize(CFSTR("com.uzra.aerial")); }
            if (!milkywayValid) { CFPreferencesSetValue(CFSTR("openAsWindows"), kCFBooleanFalse, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost); }
            if (aerialValid || aerialHere) {
                CFPreferencesSetValue(CFSTR("windowedLaunchInitialized"), kCFBooleanTrue, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
                DMLog([NSString stringWithFormat:@"[prefs] first run: Open Apps as Windows set to off (Aerial already had a value: %d, MilkyWay already had a value: %d)", aerialValid, milkywayValid]);
            }
        }
        if (doneRef) CFRelease(doneRef);
    }
    BOOL flex = YES;
    CFPropertyListRef flexRef = CFPreferencesCopyValue(CFSTR("flexResizeWindows"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (flexRef) {
        if (CFGetTypeID(flexRef) == CFBooleanGetTypeID()) flex = CFBooleanGetValue(flexRef);
        CFRelease(flexRef);
    }
    gFlexResize = flex;
    BOOL behind = YES;
    CFPropertyListRef behindRef = CFPreferencesCopyValue(CFSTR("windowsBehindApps"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (behindRef) {
        if (CFGetTypeID(behindRef) == CFBooleanGetTypeID()) behind = CFBooleanGetValue(behindRef);
        CFRelease(behindRef);
    }
    gWindowsBehindApps = behind;

    CFPropertyListRef modeRef = CFPreferencesCopyValue(CFSTR("backgroundMode"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    NSString *modeText = modeRef ? CFBridgingRelease(modeRef) : nil;
    gBgMode = [modeText isEqual:@"on"] ? DMBackgroundOn : ([modeText isEqual:@"off"] ? DMBackgroundOff : DMBackgroundAuto);
    CFPropertyListRef colorRef = CFPreferencesCopyValue(CFSTR("backgroundColor"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    NSString *colorText = colorRef ? CFBridgingRelease(colorRef) : nil;
    gBgColor = ([colorText isKindOfClass:[NSString class]] ? DMParseHexColor(colorText) : nil) ?: DMParseHexColor(@"#242225");
    CFPropertyListRef opacityRef = CFPreferencesCopyValue(CFSTR("backgroundOpacity"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    id opacityValue = opacityRef ? CFBridgingRelease(opacityRef) : nil;
    gBgOpacity = [opacityValue isKindOfClass:[NSNumber class]] ? MIN(1.0, MAX(0.0, [opacityValue doubleValue])) : 0.70;
    {   // (the text on a bar of this colour: the bars follow at their next layout, DMPrefsChanged -- BarBackground.h)
        CGFloat r = 0, g = 0, b = 0;
        BOOL rgb = [gBgColor getRed:&r green:&g blue:&b alpha:NULL];
        gBgColorLight = rgb && MSBDBarColorIsLight(r, g, b);
        gBgTextDark = rgb && MSBDBarTextDarkAnywhere(r, g, b, gBgOpacity);
        gBgRGB[0] = rgb ? r : 0; gBgRGB[1] = rgb ? g : 0; gBgRGB[2] = rgb ? b : 0;
    }
    DMLog([NSString stringWithFormat:@"[prefs] blockPointerPull=%d showSeconds=%d spotlight=%d background=%@ color=%@ opacity=%.2f (%@ colour, %@ text)", gBlockPointerPull, show, showSpot,
           gBgMode == DMBackgroundOn ? @"on" : (gBgMode == DMBackgroundOff ? @"off" : @"auto"), colorText ?: @"(default)", gBgOpacity, gBgColorLight ? @"light" : @"dark",
           gBgTextDark ? @"black" : gBgColorLight ? @"by what is behind" : @"iPadOS's"]);

    MSBDMemoryMonitorLoadPrefs();
    MSBDCrashReporterLoadPrefs();
    {
        CFPropertyListRef aboutSt = CFPreferencesCopyValue(CFSTR("aboutWindowStyle"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        const char *aboutC = (aboutSt && CFGetTypeID(aboutSt) == CFStringGetTypeID()) ? [(__bridge NSString *)aboutSt UTF8String] : NULL;
        gAboutStyleClassic = MSBDAboutStyleIsClassic(aboutC) != 0;
        if (aboutSt) CFRelease(aboutSt);
    }
    // The picker in Settings (AltList) stores the choice as an ARRAY of bundle ids. First run: pre-tick the apps the
    // Go menu has always shown, so the picker matches the menu. An older build saved a dictionary, which crashes the
    // picker, so convert that to an array too.
    NSArray *original = kDMGoAppsSeed;   // (new installs: Calendar, Terminal, Maps, Reynard; an update keeps its list, see sshtoggled --freeze-defaults)
    CFPropertyListRef goApps = CFPreferencesCopyValue(CFSTR("goApps"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    id current = goApps ? CFBridgingRelease(goApps) : nil;
    if (!current) {
        CFPreferencesSetValue(CFSTR("goApps"), (__bridge CFPropertyListRef)original, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSetValue(CFSTR("goAppsOrdered"), kCFBooleanTrue, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);   // (the seed is in order)
        CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        DMLog(@"[prefs] seeded goApps (array) with the default apps");
    } else if ([current isKindOfClass:[NSDictionary class]]) {
        NSMutableArray *ids = [NSMutableArray array];
        for (NSString *bid in current) if ([current[bid] boolValue]) [ids addObject:bid];
        CFPreferencesSetValue(CFSTR("goApps"), (__bridge CFPropertyListRef)ids, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        DMLog(@"[prefs] converted goApps from a dictionary to an array");
    }
}

static void DMPrefsChanged(CFNotificationCenterRef c, void *o, CFNotificationName n, const void *obj, CFDictionaryRef info) {
    DMInvalidateFitCache();
    DMInvalidateEngineCache();
    dispatch_async(dispatch_get_main_queue(), ^{ DMAutoHideRefreshTimerIfStarted(); });
    DMLoadPrefs();
    DMQuitPublishCmdQYours();
    MSBDIdleWakeAll();
    DMCCPPrefsChanged();   // (Control Center Style: Mac and iPadOS switch while running, applied once Control Center is closed -- CCPanel.h)
    DMCC18PrefsChanged();  // (... the same on 18: CC18Shape.h)
    for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout];   // show the new format right away
}

// ---- Welcome (2026-09-25): a one-time alert after a FIRST install ------------------------------------------------------------------------------
// The root helper decides at install time (sshtoggled --welcome-check, first thing in the postinst): only a first install gets the file
// welcome-pending; an upgrade (or old settings of ours / the old packages) is marked welcomeShown silently. It is shown once SpringBoard has started,
// unlocked, on the Home Screen with nothing else up (no app full screen or window in front, Control Center, App Switcher, App Library, Spotlight,
// Notification Center, a menu of ours or another alert of ours); otherwise it waits (checked once a second from the tick). Once shown -- either
// button, or put away any other way (locking) -- welcomeShown is set and it never comes back. When it is not (or no longer) needed the whole check
// is one test of a flag. Not on untested iPadOS versions ("Enable Anyway"): the welcome is for supported installs, and since 1.6.0 that is final for
// the install (welcomeShown is written: an update that makes the version tested must not greet an existing user, common/WelcomeRule.h). Presented like the engine
// warnings above (a UIAlertController on its own window at alert level: SpringBoard's own alert-item queue would need a subclass of a private class).
// Debug builds: /tmp/msb-welcome-test forces it once per write of the file (for devices that already have our settings).
#define MSBD_WELCOME_DOMAIN CFSTR("com.besiktasliseba.macstatusbaranddock")
#define MSBD_WELCOME_PENDING "/var/jb/var/lib/macstatusbaranddock/welcome-pending"
#define MSBD_OPENPAGE_STATE "com.besiktasliseba.macstatusbaranddock.openstatusbarpage"   // (Settings opens the Status Bar page: StatusBarSettingsRow.x)
static int gWelcomeState = 0;   // 0 not looked at yet, 1 waiting for the right moment, 2 done (shown, or not needed)
static BOOL DMWelcomePref(CFStringRef key) {
    CFPreferencesAppSynchronize(MSBD_WELCOME_DOMAIN);
    CFPropertyListRef v = CFPreferencesCopyValue(key, MSBD_WELCOME_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL on = v && CFGetTypeID(v) == CFBooleanGetTypeID() && CFBooleanGetValue(v);
    if (v) CFRelease(v);
    return on;
}
static void DMWelcomeSetPref(CFStringRef key, CFPropertyListRef value) {
    CFPreferencesSetValue(key, value, MSBD_WELCOME_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSBD_WELCOME_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}
// Opens an app full screen whatever the window engine would do: a window of it goes full screen the way its green light does it, otherwise a plain
// full-screen launch (gForceFullScreenLaunch: not turned into a window, "Open Apps as Windows" or not).
// Stage Manager as the engine (and on): Stage Manager opens an app in its window -- Settings stayed at its window tile for "Choose Engine", "Take Me
// There" and the other ways into our pages, where the other engines show it full screen (iPad 2 16.7.7, 1.6.0) -- so the app's window is made full
// screen inside its stage the way its green does it (DMSMToggleZoom), once it is the front window and nothing is moving; left as it is when it is
// full screen already.
static void DMSMFullScreenSettled(void (^then)(void), int attempt) {   // (then, once the full-screen transition is over: Settings laid out at its new size)
    if (!then) return;
    if (DMSMWorkspaceBusy() && attempt < 15) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSMFullScreenSettled(then, attempt + 1); }); return; }
    then();
}
static void DMSMOpenAppFullScreenStep(NSString *bundleID, int attempt, void (^then)(void)) {
    NSString *front = DMSMFrontWindowKey();
    BOOL inFront = front && [DMSMKeyBundle(front) isEqualToString:bundleID];
    if (!inFront || DMSMWorkspaceBusy()) {
        if (attempt < 20) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSMOpenAppFullScreenStep(bundleID, attempt + 1, then); }); return; }
        DMLog([NSString stringWithFormat:@"[welcome] %@ not the front window 4 s later: left as Stage Manager opened it", bundleID]);
        if (then) then();
        return;
    }
    id attrs = nil;
    id item = DMSMItemFor(DMSMStageOf(front), front, &attrs);
    if (!item || !attrs) { DMLog([NSString stringWithFormat:@"[welcome] %@: no window of it in its stage", bundleID]); if (then) then(); return; }
    if (DMSMAttrsFullScreen(attrs)) { DMLog([NSString stringWithFormat:@"[welcome] %@ is full screen already", bundleID]); if (then) then(); return; }
    BOOL ok = DMSMToggleZoom(front);
    DMLog([NSString stringWithFormat:@"[welcome] %@ full screen in its stage, as its green (try %d): %d", DMSMKeyText(front), attempt, ok]);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSMFullScreenSettled(then, 0); });
}
// then: run once the app is full screen (Stage Manager: after its window's full screen; the other engines: at once, as before).
static void DMOpenAppFullScreenThen(NSString *bundleID, void (^then)(void)) {
    DMNativeStepBackForOpen(bundleID);   // (Take Me There, Choose Engine, Edit Go Menu…, the notices: that app in front of Finder's windows)
    DMEngine e = DMActiveEngine();
    UIView *stage = (e == DMEngineAerial || e == DMEngineZetsu) ? DMStageForBundle(bundleID) : nil;
    UIView *mw = e == DMEngineMilkyWay ? DMFindMilkyWayWindow(bundleID) : nil;
    DMLog([NSString stringWithFormat:@"[welcome] open %@ full screen (%@)", bundleID, stage || mw ? @"from its window" : @"launch"]);
    if (stage) DMStageLightAction(stage, 2);
    else if (mw) DMMilkyWayToFullScreen((AXWindowView *)mw, bundleID, nil);   // (as its green: the same as DMStageLightAction's for Aerial and Zetsu)
    else {
        DMOpenFullScreen(bundleID);
        if (DMSMEngine()) { DMSMOpenAppFullScreenStep(bundleID, 0, then); return; }   // (Stage Manager: into its window first, then full screen as its green)
    }
    if (then) then();
}
static void DMOpenAppFullScreen(NSString *bundleID) { DMOpenAppFullScreenThen(bundleID, nil); }
// A Settings link from another part of ours (the Dock's "Downloads From…", Finder's settings, our pages on iPadOS 18: DMOpenStatusBarSettings), as
// Open Apps as Windows says, like every other launch: with it on (2026-09-26), Settings opens as a window, launched through the link (our windowed
// launch makes the window), and the link is opened again once its window is there; with it off, Settings is opened full screen first and the link
// once Settings is in front (then it only moves to the page; a link opened before that could be turned into a window by our windowed launch).
// windowed: the caller's reading of Open Apps as Windows, taken once for the whole open.
static void DMOpenSettingsLinkAs(NSString *link, BOOL windowed, int attempt) {
    BOOL sm = DMSMEngine();
    BOOL frontApp = [[DMFrontApp() bundleIdentifier] isEqualToString:@"com.apple.Preferences"];
    BOOL smFull = NO, winReady = NO;
    if (windowed && !sm && !frontApp) {   // (a window never counts as the front app: its window being there is what counts)
        DMEngine e = DMActiveEngine();
        BOOL hasWin = (e == DMEngineAerial || e == DMEngineZetsu) ? DMStageForBundle(@"com.apple.Preferences") != nil
                    : e == DMEngineMilkyWay ? DMFindMilkyWayWindow(@"com.apple.Preferences") != nil : NO;
        winReady = hasWin && (attempt > 0 || [DMLiveRunningBundleIDs() containsObject:@"com.apple.Preferences"]);
    } else if (!windowed && sm) {
        NSString *fk = DMSMFrontWindowKey();
        id attrs = nil;
        id item = (fk && [DMSMKeyBundle(fk) isEqualToString:@"com.apple.Preferences"]) ? DMSMItemFor(DMSMStageOf(fk), fk, &attrs) : nil;
        smFull = item && attrs && DMSMAttrsFullScreen(attrs) && !DMSMWorkspaceBusy();
    }
    MSBDSettingsLinkAct act = MSBDSettingsLinkAction(windowed, sm, frontApp, smFull, winReady, attempt);
    if (attempt == 0) DMLog([NSString stringWithFormat:@"[settingslink] %@: Settings %@ first", link, windowed ? @"as a window" : @"full screen"]);
    if (act == MSBDSettingsLinkLaunchWindowAndWait) {
        DMOpenURL(link, [NSString stringWithFormat:@"settings link %@ (launch as a window)", link]);
    } else if (act == MSBDSettingsLinkLaunchFullScreenAndWait) {
        DMOpenAppFullScreen(@"com.apple.Preferences");
    } else if (act == MSBDSettingsLinkFullScreenThenOpen) {
        DMOpenAppFullScreenThen(@"com.apple.Preferences", ^{ DMOpenURL(link, [NSString stringWithFormat:@"settings link %@ (Settings full screen in stage)", link]); });
        return;
    } else if (act == MSBDSettingsLinkOpenNow) {
        BOOL inFront = windowed ? (sm || frontApp || winReady) : (sm ? smFull : frontApp);
        DMOpenURL(link, [NSString stringWithFormat:@"settings link %@ (Settings in front %d)", link, inFront]);
        return;
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMOpenSettingsLinkAs(link, windowed, attempt + 1); });
}
static void DMOpenSettingsLink(NSString *link) { DMOpenSettingsLinkAs(link, DMWindowedLaunchOn(), 0); }
static void DMWelcomeClose(NSString *how, BOOL putAway) {   // putAway: the alert is still up (not closed by one of its buttons)
    if (!gWelcomeWindow) return;
    UIViewController *root = gWelcomeWindow.rootViewController;
    if (putAway && root.presentedViewController) [root dismissViewControllerAnimated:NO completion:nil];
    gWelcomeWindow.hidden = YES; gWelcomeWindow = nil;
    DMLog([NSString stringWithFormat:@"[welcome] closed: %@", how]);
}
static void DMWelcomeDismissForLock(void) { if (gWelcomeWindow) DMWelcomeClose(@"locked (counts as dismissed)", YES); }   // (never over the Lock Screen)
static BOOL DMCoverSheetShown(void) {
    id cs = DMSBManager("SBCoverSheetPresentationManager");
    return [DMBoolStr(cs, @"isPresented") isEqualToString:@"Y"] || [DMBoolStr(cs, @"isVisible") isEqualToString:@"Y"];
}
// A key pressed now is not for our windows or the desktop: the Lock Screen or the Cover Sheet shows, or the screen is off (common/LockedKeys.h, 1.9.5.2).
static BOOL DMKeysLocked(void) {
    if (DMTestFlag("/tmp/msb-lockkeys-off")) return NO;   // (debug: as before 1.9.5.2, to compare)
    if (gDMScreenOff) return YES;
    if (DMNewOS() && DMStarting()) return DMBarLockedNow();   // (its way of asking while SpringBoard starts on 17 and later: only what SpringBoard has made, issue #1)
    return MSBDKeysLockedNow(NO, DMLockUp(DMSBManager("SBLockScreenManager")), DMCoverSheetShown());
}
// What ours hold of the keyboard follows: at every look of the watcher (DMNativeTick), and at once as the screen goes off.
static void DMKeysLockSync(void) {
    BOOL locked = DMKeysLocked();
    MSBDNativeKeysForLock(locked);
    MSBDDesktopKeysForLock(locked);
}
static NSString *DMWelcomeBlocker(void) {   // why not now (nil: the Home Screen is showing, unlocked, nothing else up)
    if (DMProcessAge() < 10.0) return @"SpringBoard starting";
    if (!DMScreenOnAndUnlocked()) return @"locked or screen off";
    if (DMCoverSheetShown()) return @"Notification Center / Lock Screen";
    if (DMActiveApp()) return @"an app in front";
    if (DMSwitcherVisible()) return @"App Switcher";
    if (DMControlCenterActive()) return @"Control Center";
    if (DMLibraryVisible()) return @"App Library";
    if (DMSpotlightShown()) return @"Spotlight";
    if ((gMenuWindow && !gMenuWindow.hidden) || DMExtMenuVisible()) return @"a menu";
    if (gEngineWarningWindow || gRestoringWindows || MSBDAlertBusy(nil)) return @"another alert / window restore";
    return nil;
}
// Our Status Bar page in Settings, as Open Apps as Windows says (the welcome alert's "Take Me There", and the crash guard's notice: loader/CrashNotice.m): the page
// opener's target 0 -- on 15-17 the same notify request as before (the time of the request, target 0), on iPadOS 18 Settings' own link to the page,
// which the request alone never reached there (Settings leaves a request without a link on the SwiftUI root: StatusBarSettingsRow.x OpenPage).
__attribute__((visibility("default"))) void MSBDOpenStatusBarPage(void) {
    DMOpenStatusBarSettings(0);
}
static void DMCheckWelcome(void) {
    static double looked = -1.0;
    if (gWelcomeWindow) {   // shown: put away if the Lock Screen or Notification Center comes over it
        if (!DMScreenOnAndUnlocked() || DMCoverSheetShown()) DMWelcomeClose(@"Lock Screen / Notification Center (counts as dismissed)", YES);
        return;
    }
    BOOL forced = NO;
#if DEBUG
    static time_t testStamp = 0;
    BOOL due = MSBDIdleEvery(&looked, CACurrentMediaTime(), 0.85);
    if (due) {
        struct stat st;
        if (stat("/tmp/msb-welcome-test", &st) == 0 && st.st_mtime != testStamp) {
            if (!testStamp) {
                CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("welcomeTestStamp"), MSBD_WELCOME_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
                if (v && CFGetTypeID(v) == CFNumberGetTypeID()) CFNumberGetValue((CFNumberRef)v, kCFNumberLongType, &testStamp);
                if (v) CFRelease(v);
            }
            forced = st.st_mtime != testStamp;
        }
    }
    if (!forced && gWelcomeState == 2) return;
#else
    if (gWelcomeState == 2) return;
    if (!MSBDIdleEvery(&looked, CACurrentMediaTime(), 0.85)) return;   // (once a second)
#endif
    if (!forced && gWelcomeState == 0) {
        struct stat st;
        BOOL pending = stat(MSBD_WELCOME_PENDING, &st) == 0 && S_ISREG(st.st_mode);
        MSBDWelcomeStart w = MSBDWelcomeAtStart(pending, DMWelcomePref(CFSTR("welcomeShown")), MSBDVersionTested());
        if (w != kMSBDWelcomeShow) {
            gWelcomeState = 2;
            if (w == kMSBDWelcomeDoneUnshown) DMWelcomeSetPref(CFSTR("welcomeShown"), kCFBooleanTrue);   // (this install runs here without it: never later either)
            DMLog([NSString stringWithFormat:@"[welcome] not needed (%@)", !pending ? @"not a first install" : w == kMSBDWelcomeDoneUnshown ? @"untested iPadOS version: marked as shown" : @"shown before"]);
            return;
        }
        gWelcomeState = 1;
    }
#if DEBUG
    if (!forced && !due) return;   // (once a second)
#endif
    NSString *blocker = DMWelcomeBlocker();
    if (blocker) {
        static NSString *logged = nil;
        if (![blocker isEqualToString:logged]) { logged = blocker; DMLog([NSString stringWithFormat:@"[welcome] waiting: %@", blocker]); }
        return;
    }
    gWelcomeState = 2;
    DMWelcomeSetPref(CFSTR("welcomeShown"), kCFBooleanTrue);   // (set as it appears: whatever happens next, it is never shown again)
#if DEBUG
    if (forced) {
        struct stat st;
        if (stat("/tmp/msb-welcome-test", &st) == 0) {
            testStamp = st.st_mtime;
            long stamp = (long)testStamp; CFNumberRef num = CFNumberCreate(NULL, kCFNumberLongType, &stamp);
            DMWelcomeSetPref(CFSTR("welcomeTestStamp"), num); CFRelease(num);
        }
        unlink("/tmp/msb-welcome-test");   // (only works if mobile made it; the stamp covers the rest)
    }
#endif
    UIWindow *w = MSBDMakeAlertWindow(UIWindowLevelAlert + 10.0); DMSnapInvalidate();   // (marked: other alerts of ours wait for it)
    gWelcomeWindow = w;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Welcome to your new iPad" message:@"Check out Settings for exciting customizations." preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Dismiss" style:UIAlertActionStyleCancel handler:^(UIAlertAction *act) { DMWelcomeClose(@"Dismiss", NO); }]];
    UIAlertAction *go = [UIAlertAction actionWithTitle:@"Take Me There" style:UIAlertActionStyleDefault handler:^(UIAlertAction *act) {
        DMWelcomeClose(@"Take Me There", NO);
        MSBDOpenStatusBarPage();
    }];
    [a addAction:go];
    a.preferredAction = go;
    [w.rootViewController presentViewController:a animated:YES completion:nil];
    DMLog([NSString stringWithFormat:@"[welcome] shown%@", forced ? @" (test file)" : @""]);
}
// 291b (KT 15 Dec, ADD 1 / 2: a web app named "Settings" in the menu bar, no Dock icon): each time the app the menu bar names changes, the debug
// log says where every surface takes its app from -- the name the bar shows, SpringBoard's own front app (a Stage Manager stage's FIRST app,
// not its window in front), the engine's front window, whether the app runs -- so a row that sees a wrong name shows which source said it.
static void DMLogIdentity(NSString *bid, NSString *realBid) {
    SBApplication *app = MSBDNativeActiveApp() ? nil : DMActiveApp();
    DMEngine e = DMActiveEngine();
    NSString *engineFront = @"-";
    if (DMSMEngine()) engineFront = DMSMFrontWindowBundle() ?: @"none";
    else if (e == DMEngineAerial || e == DMEngineZetsu) { UIView *st = DMTopStage(); engineFront = st ? (DMStageBundle(st) ?: @"?") : @"none"; }
    DMLog([NSString stringWithFormat:@"[identity] bar \"%@\" (%@), SpringBoard front %@, engine %d%@ front window %@, running %d, own window %d",
           [app displayName] ?: @"-", bid, realBid.length ? realBid : @"none", (int)e, DMSMEngine() ? @" (Stage Manager)" : @"", engineFront,
           [DMLiveRunningBundleIDs() containsObject:bid] ? 1 : 0, MSBDNativeActiveApp() ? 1 : 0]);
}
// ---- Stage Manager engine notice (tick below) ----
// The tick's pace (IdlePulse.h): full 0.25 s while state changes, events or touches arrive and MSBD_IDLE_SETTLE after the last, then once a second
// on the wall second; screen off parks the chain (gDMTickParked). MSBDIdleWakeAll restarts the settle and, at rest, arms the next look now,
// coalesced on the main queue's next turn.
static NSTimer *gDMLibraryWatchTimer = nil;   // (the 0.2 s window watcher, created at 8 s; its fireDate follows the idle rule)
static BOOL gDMTickStarted = NO, gDMTickRunning = NO, gDMTickWakeQueued = NO;
static unsigned long gDMTickGen = 0;   // (cancels an older armed tick when a wake or a newer plan replaces it)
static CFTimeInterval gDMTickChangedAt = 0.0;
static uint64_t gDMTickSig = 0; static int gDMTickSigHave = 0;
static CFTimeInterval gDMWatcherChangedAt = 0.0;
static uint64_t gDMWatcherSig = 0; static int gDMWatcherSigHave = 0;
static void DMTickBody(void);
static void DMTick(void);
static void DMTickArm(double delay);
static void DMTickPlanNext(void);

static uint64_t DMTickSigString(uint64_t h, NSString *s) {
    const char *p = s.UTF8String ?: "";
    h = MSBDIdleMix(h, (uint64_t)strlen(p));
    for (; *p; p++) h = MSBDIdleMix(h, (unsigned char)*p);
    return h;
}
// The tick's state signature: the values the tick already read (front, active, own bar, bar fronts, Control Center) plus cheap reads only; no
// Spotlight / Cover Sheet / Lock Screen look when nothing of ours is open (those are read in the overlay block while gOverlay is set).
static uint64_t DMTickSignature(NSString *realBid, NSString *bid, BOOL ownNow, NSString *bars, BOOL ccActive) {
    uint64_t h = MSBD_IDLE_SEED;
    h = DMTickSigString(h, realBid);
    h = DMTickSigString(h, bid);
    h = DMTickSigString(h, bars);
    h = MSBDIdleMix(h, (uint64_t)ownNow);
    h = MSBDIdleMix(h, (uint64_t)ccActive);
    h = MSBDIdleMix(h, (uint64_t)(gOverlay != nil));
    h = MSBDIdleMix(h, (uint64_t)DMSwitcherVisible());
    h = MSBDIdleMix(h, (uint64_t)(gKbLowered != nil));
    h = MSBDIdleMix(h, (uint64_t)gOwnBarUnderFloor);
    h = MSBDIdleMix(h, (uint64_t)gDockMenuOpen);
    h = MSBDIdleMix(h, (uint64_t)gHomeMenuOpen);
    h = MSBDIdleMixDouble(h, gSoftKeyboardH);
    h = MSBDIdleMix(h, (uint64_t)gSSHActive);
    h = MSBDIdleMix(h, (uint64_t)DMActiveEngine());
    UIView *top = DMWindowWorkNeeded() ? DMTopStage() : nil;
    h = MSBDIdleMix(h, (uint64_t)(uintptr_t)(__bridge void *)top);
    if (top) h = DMTickSigString(h, DMStageBundle(top));
    return h;
}
static void DMTickArm(double delay) {
    unsigned long gen = ++gDMTickGen;
    if (!isfinite(delay) || delay < 0.0) delay = 0.0;
    gDMTickWakeQueued = (delay == 0.0);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (gen != gDMTickGen) return;   // (replaced by a wake or a newer plan)
        gDMTickWakeQueued = NO;
        DMTick();
    });
}
// Touches are seen: DMBarRevealInit has hooked -sendEvent:. Without that hook (stock status bar, a part the crash guard left out) nobody would
// wake a timer at rest, so none of them slows down.
static BOOL gDMIdleSees = NO;
MSBD_INTERNAL void MSBDIdleTouchesSeen(void) { gDMIdleSees = YES; }
// Somebody uses the iPad by voice, by a switch or by the keyboard alone (VoiceOver, Switch Control, Voice Control, Full Keyboard Access): their
// actions are no touches SpringBoard sees. Asked every 2 s at most.
static BOOL DMIdleAssisted(void) {
    static Boolean (*fka)(void) = NULL, (*voice)(void) = NULL; static BOOL loaded = NO, on = NO; static double askedAt = -1.0;
    if (!loaded) {
        loaded = YES; void *h = dlopen("/usr/lib/libAccessibility.dylib", RTLD_LAZY);
        if (h) { fka = (Boolean (*)(void))dlsym(h, "_AXSFullKeyboardAccessEnabled"); voice = (Boolean (*)(void))dlsym(h, "_AXSCommandAndControlEnabled"); }
    }
    if (MSBDIdleEvery(&askedAt, CACurrentMediaTime(), 2.0 - MSBD_IDLE_SLACK))
        on = UIAccessibilityIsVoiceOverRunning() || UIAccessibilityIsSwitchControlRunning() || (fka && fka()) || (voice && voice());
    return on;
}
// A desktop of ours really stands on a display: a mouse there is no touch here. On iPadOS 15 DM_DISPDESK says yes from the moment Extended Display is
// switched on, also with no display at all (XExt15Arm), so there the desktop itself is asked. On iPadOS 16 to 18 a display can carry iPadOS's own
// desktop with a bar of ours on it, Mac Desktop for displays off (as it comes): a mouse at work there is no touch here either.
static BOOL DMIdleDeskUp(void) {
#if MSBD_EXT15
    if (DM_EXT15) return MSBExt15DesktopUp();
#endif
    return DM_DISPDESK || DMBarFrontTV() != nil;
}
MSBD_INTERNAL BOOL MSBDIdleMayRest(void) {
    return gDMIdleSees && !DMIdleDeskUp() && !DMIdleAssisted();
}
// Never at rest: nobody would tell (MSBDIdleMayRest), a menu or panel of ours open, a Home Screen folder open (the Home button closes it without a
// touch), the App Library open where its own transition is not hooked (iPadOS 15: only a look sees it close), the first minute after a start, and
// windows being brought back (looks wait there for things that come without an event).
static BOOL DMIdleHold(void) {
    static BOOL up = NO;
    if (!MSBDIdleMayRest()) return YES;
    if (!up) { if (DMProcessAge() < 60.0) return YES; up = YES; }
    return gOverlay != nil || gRestoringWindows || MSBDCoreHomeFolderOpenNow() || (!gLibraryTransitionHooked && DMLibraryVisible());
}
static void DMTickDockDotsPace(void);
static void DMTickPlanNext(void) {
    CFTimeInterval now = CACurrentMediaTime();
    BOOL hold = DMIdleHold();
    if (hold && gDMIdleSees) DMTickDockDotsPace();   // (what holds the looks here holds the Dock's dots too)
    double delay = hold ? 0.25 : MSBDIdleInterval(now - gDMTickChangedAt, 0.25, 1.0, MSBD_IDLE_SETTLE);
    if (delay > 0.5) delay = MSBDIdleAlignedDelay([[NSDate date] timeIntervalSince1970], 1.0, 0.05);   // (idle: the next wall second, 0.05 s at least)
    DMTickArm(delay);
}
static void DMTickWakeAfter(double delay);
// A tick at once, on the main queue's next turn (never inside a hook before its %orig), coalesced in one hop.
MSBD_INTERNAL void MSBDIdleTickWake(void) { DMTickWakeAfter(0.0); }
static void DMTickWakeAfter(double delay) {
    if (![NSThread isMainThread]) { dispatch_async(dispatch_get_main_queue(), ^{ DMTickWakeAfter(delay); }); return; }
    if (!gDMTickStarted || gDMScreenOff) return;   // (not started (Stock status bar) or screen off: nothing to wake)
    CFTimeInterval now = CACurrentMediaTime();
    BOOL rest = MSBDIdleAtRest(now - gDMTickChangedAt, MSBD_IDLE_SETTLE);
    MSBDIdleTouch(&gDMTickChangedAt, now);
    if (!rest || gDMTickRunning || gDMTickWakeQueued) return;   // (at its full rate the next look is 0.25 s away at most, as it always was)
    DMTickArm(delay);
}
// The 0.2 s window watcher's step: the signature's change restarts the settle, then its next fire follows the idle rule (0.2 s full, 1 s idle).
MSBD_INTERNAL void MSBDIdleWatcherStep(uint64_t signature) {
    if (![NSThread isMainThread]) { dispatch_async(dispatch_get_main_queue(), ^{ MSBDIdleWatcherStep(signature); }); return; }
    CFTimeInterval now = CACurrentMediaTime();
    MSBDIdleObserve(&gDMWatcherSig, &gDMWatcherSigHave, signature, &gDMWatcherChangedAt, now);
    if (!gDMLibraryWatchTimer || !gDMLibraryWatchTimer.valid) return;
    if (gDMScreenOff || MSBDCoreIsScreenOff()) return;   // (screen off: DMGateTimer's distantFuture park stays)
    double delay = DMIdleHold() || DMBarRevealWatching() ? 0.2 : MSBDIdleInterval(now - gDMWatcherChangedAt, 0.2, 1.0, MSBD_IDLE_SETTLE);   // (the pointer pushed to the top edge over a full-screen app is no touch: read from this watcher)
    gDMLibraryWatchTimer.tolerance = delay > 0.5 ? 0.15 : 0.02;   // (idle tolerance 0.15 s; full rate 0.02 s as before)
    gDMLibraryWatchTimer.fireDate = [NSDate dateWithTimeIntervalSinceNow:delay];
}
static void DMWatcherWakeNow(void) {
    if (gDMScreenOff || !gDMLibraryWatchTimer || !gDMLibraryWatchTimer.valid) return;
    CFTimeInterval now = CACurrentMediaTime();
    BOOL rest = MSBDIdleAtRest(now - gDMWatcherChangedAt, MSBD_IDLE_SETTLE);
    MSBDIdleTouch(&gDMWatcherChangedAt, now);
    if (!rest) return;   // (0.2 s away at most, as it always was)
    gDMLibraryWatchTimer.tolerance = 0.02;
    gDMLibraryWatchTimer.fireDate = [NSDate date];
}
static void DMTickDockDotsPace(void) {   // (the Dock's dots look every 0.75 s again for the settle)
    static void (*pace)(void) = NULL; static int tries = 0;
    if (!pace && tries < 40) { tries++; pace = (void (*)(void))dlsym(RTLD_DEFAULT, "MSBDDockDotsPace"); }
    if (pace) pace();
}
// Every event that can change our state: hops to the main queue first, then wakes the tick, pointer bridge, watcher and the dots' pace.
MSBD_INTERNAL void MSBDIdleWakeAll(void) {
    if (![NSThread isMainThread]) { dispatch_async(dispatch_get_main_queue(), ^{ MSBDIdleWakeAll(); }); return; }
    if (gDMScreenOff) return;
    DMWatcherWakeNow();   // (after a rest the three looks come one after the other, not all in one frame of the first scroll: the windows now, the
    DMTickWakeAfter(0.05);           //  bar 0.05 s and the pointer 0.1 s later -- each still sooner than the 0.125 s it took on the average before)
    MSBDInput_DMPointerBridgeWake();
    if (gDMIdleSees) DMTickDockDotsPace();
}
// A touch, a wheel's turn or a press that SpringBoard sees (its -sendEvent: gets every touch, an app's too: BarReveal.h's hook calls this):
// somebody is at the iPad, and every look keeps the pace it always had. Called for each step of a finger's path: one comparison, twice a second a wake.
MSBD_INTERNAL void MSBDIdleActivity(void) {
    static CFTimeInterval last = 0;
    CFTimeInterval now = CACurrentMediaTime();
    if (now - last < 0.5) return;
    last = now;
    MSBDIdleWakeAll();
}
static void DMTickDockDotsRefresh(void) {   // (the Dock's dots look again when the front app or our own-bar state changed)
    static void (*refresh)(void) = NULL; static int tries = 0;
    if (!refresh && tries < 40) { tries++; refresh = (void (*)(void))dlsym(RTLD_DEFAULT, "MSBDDockDotsRefresh"); }
    if (refresh) refresh();
}
static void DMTick(void) {
    if (gDMTickRunning) return;
    gDMTickStarted = YES;
    gDMTickWakeQueued = NO;
#if DEBUG
    if (CACurrentMediaTime() < MSBDDebugIdleQuietUntil()) { DMTickArm(0.25); return; }
#endif
    gDMTickRunning = YES;
    CFTimeInterval began = CACurrentMediaTime();
    DMSnapBegin();
    DM_PERF("tick", DMTickBody());
    DMSnapEnd();
    gDMTickRunning = NO;
    double ms = (CACurrentMediaTime() - began) * 1000.0;
    if (ms > 15.0 && DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[perf] DMTick took %.1f ms", ms]);
}
static void DMTickBody(void) {
    DMCheckEngineWarnings();
    DMCheckWelcome();
    DMCheckExtDisplayNotice();
    DMCheckSMEngineNotice();
    DMCheckStageManagerNote();
    DMCheckAerialNote();
    DMFinderICleanAfterTick();   // (Clean and Respring's result, shown once SpringBoard is back: ICleanerPanel.h, 1.8.8.1)
    DM_PERF("t-today", DMWatchTodayView());
    { static CFTimeInterval lastToday = -1.0; CFTimeInterval nowToday = CACurrentMediaTime();   // (~every 2 s once SpringBoard is up: the Home Screen may be rebuilt)
      if (lastToday < 0.0) lastToday = nowToday;
      if (DMProcessAge() > 8.0 && nowToday - lastToday >= 1.85) { lastToday = nowToday; DMApplyHomeScreenTodayPage(); } }
    if (gHomeMinimizes && DMProcessAge() > 8.0) DMHomeAwayScanKeys();   // (once: SpringBoard's other Home key commands, Globe-H's, marked as Cmd-H's)
    DMWindowKeysPublish();   // (Window Tiling Keys offered or not, told to the volume and backlight chords when it changes: the engine settles after a respring)
    DMKeepCoveredTick();   // (Keep Covered Windows in Front, off unless switched on: a window the engine brought forward itself, Stage Manager's front window)
    DMWindowPinTick();
    static BOOL engineLogged = NO;   // once per SpringBoard start: which engine is picked, and which engine libraries really loaded (engine exclusivity check)
    if (!engineLogged && CACurrentMediaTime() > 0) {
        engineLogged = YES;
        NSMutableArray *loaded = [NSMutableArray array];
        for (uint32_t i = 0; i < _dyld_image_count(); i++) {
            const char *p = _dyld_get_image_name(i);
            if (!p || !(strstr(p, "DynamicLibraries") || strstr(p, "TweakInject"))) continue;
            NSString *n = [[@(p) lastPathComponent] stringByDeletingPathExtension];
            if ([@[@"Aerial", @"MilkyWay4", @"MilkyWay3SubModule", @"Zetsu"] containsObject:n]) [loaded addObject:n];
        }
        DMLog([NSString stringWithFormat:@"[engine] picked %@; engine libraries loaded in SpringBoard: %@%@; root helper installed %d", gEnginePref ?: @"(default)", loaded.count ? [loaded componentsJoinedByString:@" "] : @"none", ([loaded containsObject:@"Aerial"] + ([loaded containsObject:@"MilkyWay4"] || [loaded containsObject:@"MilkyWay3SubModule"]) + [loaded containsObject:@"Zetsu"]) > 1 ? @" -- MORE THAN ONE ENGINE LOADED" : @"",
               DMEngineHelperInstalled()]);
        // MacSettings' root helper keeps the other engines from loading, in Choicy or (without it) through iCleaner Pro's renames; it re-reads the
        // choice itself -- the picked engine, or the default when none is picked (see MacSettings/sshtoggled/main.m). Asked at every start, which
        // also covers an engine update that brought a disabled engine back. If a second engine really loaded this time AND the helper then really
        // switched one off (it says so, naming this SpringBoard), the user is asked once to respring (DMCheckEngineWarnings).
        NSUInteger engines = [loaded containsObject:@"Aerial"] + ([loaded containsObject:@"MilkyWay4"] || [loaded containsObject:@"MilkyWay3SubModule"]) + [loaded containsObject:@"Zetsu"];
        // (Also when NO engine loaded while windowing is on: e.g. the user denied the default engine in Choicy themselves with none picked, so the
        //  helper switches the next one on -- without a respring the iPad would have no windows and nothing would say why.)
        // (none installed at all -- no engine library, not even one switched off -- then the helper can't switch one on: nothing to wait for)
        BOOL anyEngineFile = NO;
        for (NSString *lib in @[@"Aerial", @"MilkyWay4", @"Zetsu"]) for (NSString *ext in @[@"dylib", @"disabled"])
            if (access([NSString stringWithFormat:@"/var/jb/usr/lib/TweakInject/%@.%@", lib, ext].fileSystemRepresentation, F_OK) == 0) anyEngineFile = YES;
        gEngineAskNone = engines == 0 && DMWindowingEnabled() && anyEngineFile && !DMSMEnginePicked();   // (Stage Manager as the engine: none of them is meant to load)
        // (Stage Manager picked and its self-check passes again -- an update that supports this iPadOS -- while the default engine that stood in
        //  for it still loaded: the helper switches that one off, and the user is asked the same way)
        gEngineAskSMBack = engines >= 1 && [gEnginePref isEqualToString:@"stagemanager"] && gSMCheckOK && DMWindowingEnabled();
        // (Control Center Style, 1.8.0: BigSurCenter loaded although another style is chosen, or chosen but not loaded -- the helper switches it
        //  the same way, and the user is asked the same way; CCStyleSB.h)
        DMCCStyleLook(@"SpringBoard up");
        DMBannerStyleLook(@"SpringBoard up");   // (Banner Style, 1.8.0: Destra loaded the wrong way -- the same, BannerStyleSB.h)
        BOOL engineAsk = engines > 1 || gEngineAskNone || gEngineAskSMBack;
        gEngineAskCC = DMCCStyleSwitchDue();
        gEngineAskBanners = DMBannerStyleSwitchDue();
        if ((engineAsk || gEngineAskCC || gEngineAskBanners) && DMEngineHelperInstalled()) {
            gEngineAskWaiting = YES;
            static int changedToken = 0;
            notify_register_dispatch("com.besiktasliseba.msb.engines.changed", &changedToken, dispatch_get_main_queue(), ^(int t) {
                uint64_t st = 0; notify_get_state(t, &st);
                if ((st & 0xffffffffULL) != (uint64_t)getpid()) return;
                unsigned what = (unsigned)(st >> 32) ?: 1;   // (what the helper changed, above the pid: 1 the engines, 2 BigSurCenter, 4 Destra -- sshtoggled TellSpringBoardChanged)
                gEngineAskWhat = ((what & 1) && engineAsk ? 1 : 0) | ((what & 2) && gEngineAskCC ? 2 : 0) | ((what & 4) && gEngineAskBanners ? 4 : 0);
                if (!gEngineAskWhat) return;   // (nothing that this start found loaded the wrong way: no question)
                gEngineRespringAsk = YES; gEngineAskWaiting = NO;
                DMLog(gEngineAskWhat == 2 ? @"[ccstyle] the helper switched BigSurCenter" : gEngineAskWhat == 4 ? @"[bannerstyle] the helper switched Destra"
                      : gEngineAskNone ? @"[engine] the helper switched an engine on" : @"[engine] the helper switched the extra engine off");
                MSBDIdleWakeAll();
            });
        }
        notify_post("com.besiktasliseba.msb.engines.apply");
    }
    NSString *realBid = [DMFrontApp() bundleIdentifier] ?: @"";
    static NSString *gLastReal = nil;
    BOOL realChanged = ![realBid isEqualToString:gLastReal ?: @""];
    gLastReal = realBid;
    NSString *bid = [DMActiveApp() bundleIdentifier] ?: @"";   // the active app: the topmost window's app while windows are in front
    BOOL frontChanged = ![bid isEqualToString:gLastFront ?: @""];
    NSString *leftFront = frontChanged ? gLastFront : nil;   // (291b: the app that was in front until now)
    gLastFront = bid;
    if (leftFront.length && [leftFront hasPrefix:@"local.webapp."]) MSBDWebAppSiteIconNoteLeft(leftFront);   // (WA6: its website's icon, once fetched; the prefix: WebAppsRule.h kMSBDWebAppIDPrefix)
    if (realChanged) DMNoteAppInFront(realBid);   // (only an app in front since SpringBoard started can leave a stale App Switcher card, SwitcherStale.h)
    if (frontChanged) DMNoteAppInFront(bid);
    if (realChanged || frontChanged) DMCSFrontChanged();
    if (realChanged || frontChanged) MSBDCrashReporterNoteFront();   // (which apps are in view, and since when they run)
    else MSBDCrashReporterLookAgain();
    DMCSKeyboardTick();   // (Custom Shortcuts: the apps take a shortcut's key only while SpringBoard would run it, a keyboard attached)
    // (the same app going full screen -> window (the green light) or back keeps the front app, but its traffic lights move between the status
    // bar and the window: without a layout here the status bar kept its full-screen lights until the next minute, M1 portrait, 26 Sep)
    static BOOL lastOwn = NO;
    BOOL ownNow = DMWindowsOwnStatusBar(), ownChanged = ownNow != lastOwn;
    lastOwn = ownNow;
    // (B69: each display's bar follows its own display's front -- a window there changed with the same active app: the bars are laid out too.
    //  Empty with the iPad alone: nothing more than before)
    static NSString *lastBars = nil;
    NSString *bars = DMBarFrontsSig();
    if (![bars isEqualToString:lastBars ?: @""]) { lastBars = [bars copy]; ownChanged = YES; }
    DMIdleWindowFrontTick(ownNow, bid);   // (Auto-Lock: an engine's window in front keeps the whole time, as with an app in front -- 1.7.3 item 8)
    long second = (long)[[NSDate date] timeIntervalSince1970];
    long stamp = gShowSeconds ? second : second / 60;   // seconds tick each second, otherwise each minute
    BOOL secondChanged = stamp != gLastSecond;
    gLastSecond = stamp;
    if (realChanged) {
        gWindowsPinnedForward = NO; gFullScreenActivatedBundle = nil; gFullScreenRaised = NO;
        // A full-screen app came to the front and the windows went behind it: an app in a window that was typing puts its keyboard away (it stayed
        // over the full-screen app, belonging to a window nobody could see).
        if (realBid.length && gWindowsBehindApps && DMActiveEngine() != DMEngineNone) {
            UIView *host = DMKeyboardPresentingHost();
            if (host && [NSStringFromClass([host.window class]) isEqualToString:@"AerialKeyboardWindow"]) {
                DMResignWindowedKeyboards(nil);
                DMLog([NSString stringWithFormat:@"[focus] %@ came to the front over the windows: the windows' keyboard put away", realBid]);
            }
        }
        // Tells DockMagnification's Downloads panel to close itself if it is open: switching to a different front app (very often a full-
        // screen one) out from under an open panel left it in a stale state (anchored to a Dock icon that is no longer the reason it is
        // being looked at). Simplest correct trigger: this already-computed "the real frontmost app changed" flag, not a narrower "just
        // went full screen" check — any real app switch is a reasonable moment to close it, not only that one case.
        notify_post("com.besiktasliseba.dockmagnification/frontAppChanged");
    }
    {   // a new (or newly raised) window on top clears the full-screen app's reclaimed status bar too, the same as a tap on that window would
        BOOL stageEngine = DMActiveEngine() == DMEngineAerial || DMActiveEngine() == DMEngineZetsu;
        UIView *top = !DMWindowWorkNeeded() ? nil : (stageEngine ? DMTopStage() : DMTopWindow());
        NSString *topBundle = top ? (stageEngine ? DMStageBundle(top) : [(AXWindowView *)top bundleIdentifier]) : nil;
        static NSString *gLastTop = nil;
        if (![topBundle isEqualToString:gLastTop]) { gLastTop = topBundle; if (topBundle.length) gFullScreenActivatedBundle = nil; }
    }
    if (gDockMenuOpen) {   // never stay lowered if the menu is gone
        BOOL present = NO;
        for (UIWindow *w in DMAllWindows())
            if ([NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) {
                NSMutableArray *names = [NSMutableArray array];
                DMCollectClassNames(w, 0, names);
                if ([names containsObject:@"_UIContextMenuContainerView"]) present = YES;   // (any Dock: with an external display there are two)
            }
        if (!present) { gDockMenuOpen = NO; gDockMenuWindow = nil; DMLog(@"[lights] dock menu gone (safety reset)"); }
    }
    if (gHomeMenuOpen) {   // never stay faded if the Home Screen icon menu is gone
        BOOL present = NO;
        for (UIWindow *w in DMAllWindows())
            if ([NSStringFromClass([w class]) isEqualToString:@"SBHomeScreenWindow"]) {
                NSMutableArray *names = [NSMutableArray array];
                DMCollectClassNames(w, 0, names);
                if ([names containsObject:@"_UIContextMenuContainerView"]) present = YES;
            }
        if (!present) { gHomeMenuOpen = NO; DMLog(@"[lights] Home Screen icon menu gone (safety reset)"); DMSyncWindowFade(); }
    }
    DM_PERF("t-level", DMApplyWindowLevel());
    DMStartClockBalanceIfNeeded();
    DMPill16Publish();   // (iPadOS 16-18's keyboard button: a bar that faded without a layout)
    DM_PERF("t-save", DMSaveWindowState());
    // DEVELOPMENT AID: while /tmp/macstatusbar-dim exists the screen is held at its lowest brightness (a respring puts it back up)
    if (DMTestFlag("/tmp/macstatusbar-dim") && [UIScreen mainScreen].brightness > 0.02) {
        void *bks = dlopen("/System/Library/PrivateFrameworks/BackBoardServices.framework/BackBoardServices", RTLD_LAZY);
        void (*setBrightness)(float, int) = bks ? dlsym(bks, "BKSDisplayBrightnessSet") : NULL;
        void (*setAuto)(int) = bks ? dlsym(bks, "BKSDisplayBrightnessSetAutoBrightnessEnabled") : NULL;
        if (setAuto) setAuto(0);
        if (setBrightness) setBrightness(0.0f, 1);
    }
    static CFTimeInterval lastSSH = -1.0;   // (perf step 8: the SSH state file is read once a second; the icon follows <= 1 s later)
    CFTimeInterval nowSSH = CACurrentMediaTime();
    BOOL sshRead = lastSSH < 0.0 || nowSSH - lastSSH >= 0.85;   // (0.85 s: a tick at rest can come 0.1 s late and the next one in time: no second skipped)
    if (sshRead) lastSSH = nowSSH;
    BOOL sshNow = sshRead ? DMSSHOn() : gSSHActive, sshChanged = sshNow != gSSHActive;
    if (sshChanged) { gSSHActive = sshNow; DMLog([NSString stringWithFormat:@"[ssh] status bar icon %@", sshNow ? @"on" : @"off"]); }
    { static CFTimeInterval lastVPN = -1.0; CFTimeInterval nowVPN = CACurrentMediaTime();   // asks NetworkExtension, so not every tick (every 3.75 s)
      if (lastVPN < 0.0 || nowVPN - lastVPN >= 3.70) { lastVPN = nowVPN; DMRefreshVPNState(); } }
    {   // Dock recent apps: the app in use counts as used, windowed or full screen, on EVERY engine (DockMagnification puts it at the front of the
        // Dock's recents). 291b (KT 15 Dec, ADD 2: "no active app icon on the dock for the open web app"): only Aerial / Zetsu's top window was
        // handed over; on the Stage Manager engine (and iPadOS's own Stage Manager) a window that joins a desktop is no layout transition of
        // SpringBoard's, so its app never became a recent: on iPadOS 16.7.7's Stage Manager the Dock showed three other web apps and not the one in
        // front (273b, 15 Dec 15:30). Now the app the menu bar names (bid: DMActiveApp, the same identity), once it runs -- an app named for a moment
        // while nothing of it runs (SpringBoard's start) is not used.
        static NSString *lastNoted = nil;
        NSString *tb = (bid.length && DMScreenOnAndUnlocked() && !MSBDNativeActiveApp()) ? bid : nil;
        if (tb.length && ![tb isEqualToString:lastNoted ?: @""] && [DMLiveRunningBundleIDs() containsObject:tb]) {
            void (*note)(NSString *) = (void (*)(NSString *))dlsym(RTLD_DEFAULT, "DMDockNoteWindowedApp");
            if (note) note(tb);
            lastNoted = [tb copy];
        } else if (!tb.length) lastNoted = nil;
    }
    // (perf: with seconds shown, only the time changes most seconds. The time label uses tabular digits, so its width stays the same within a
    // minute: its text is set directly instead of re-laying out the whole status bar every second (~3.5 ms each on the M1). A new minute, a
    // front app change, the SSH icon, or a label that is not set up yet (no tabular font) still get the full layout.)
    static long lastMinute = -1;
    BOOL minuteChanged = second / 60 != lastMinute;
    lastMinute = second / 60;
    // (the seconds switch just changed, e.g. turned on in Settings: the label is still sized for the old text, so the first ticks after it must be
    // full layouts, or the longer "10:23:45 AM" overflows its old width and the AM is pushed right and cut off: iPad 2, landscape, 26 Sep)
    static BOOL lastShowSeconds = NO; static int fullTicksLeft = 0;
    if (gShowSeconds != lastShowSeconds) { lastShowSeconds = gShowSeconds; fullTicksLeft = 3; secondChanged = YES; }
    BOOL mustFull = fullTicksLeft > 0; if (mustFull) fullTicksLeft--;
    if (secondChanged && gShowSeconds && !mustFull && !minuteChanged && !frontChanged && !ownChanged && !sshChanged && !DMTestFlag("/tmp/msb-fullsecondlayout")) DM_PERF("t-secfast", {
        NSString *clockText = DMTimeString();
        BOOL allSet = YES;
        for (UIView *fg in gCopies.allObjects) {
            if (!fg.window || fg.window.hidden) continue;
            UIView *container = DMLeadingContainer(fg);
            UIView *tl = container ? DMFirstStringView(container) : nil;
            UIFont *tabular = tl ? objc_getAssociatedObject(tl, kTabularFontKey) : nil;
            if (![tl isKindOfClass:[UILabel class]] || !tabular || ![((UILabel *)tl).font isEqual:tabular]) { allSet = NO; break; }
            if (((UILabel *)tl).text.length != clockText.length) { allSet = NO; break; }   // (a different length needs a new width: full layout)
            if (![((UILabel *)tl).text isEqualToString:clockText]) ((UILabel *)tl).text = clockText;
        }
        if (allSet) secondChanged = NO;
    });
    if (frontChanged || ownChanged || secondChanged || sshChanged) {
        for (UIView *fg in gCopies.allObjects) {
            if ((frontChanged || ownChanged) && fg.window) [(_UIStatusBarForegroundView *)fg dm_layoutLogo];   // now, even if not on screen
            if (fg.window && !fg.window.hidden) [fg setNeedsLayout];
        }
        if (frontChanged && bid.length) DMLogIdentity(bid, realBid);   // (291b: every source of the name, for the identity rows)
        if (frontChanged) DMLog([NSString stringWithFormat:@"[front] now \"%@\"", bid.length ? bid : @"(home screen)"]);
    }
    if (frontChanged) {   // (1.8.9.9, 190-F6 fault 3: another app came forward without a touch on the bar: its menu left open closes, as on a Mac)
        int barMenu = DMBarMenuOpen();
        if (MSBDMenuClosesOnFront(barMenu != 0, barMenu == 1, frontChanged) && !DMTestFlag("/tmp/msb-overlay-keep")) {
            DMLog([NSString stringWithFormat:@"[overlay] \"%@\" came forward while a menu of the bar was open: closed", bid.length ? bid : @"(home screen)"]);
            DMCloseOverlay();
        }
    }
    if (frontChanged || ownChanged) DMTickDockDotsRefresh();   // (the Dock's dots follow the front app and our own-bar state at once)
    // (an app in front is one the user has opened again, by whatever way -- an App Switcher card, Command-Tab, Spotlight, a link --: off the prewarm
    //  quit set, as an icon tap and our launches already take it off. Left on it, the Mac Switcher's kept desktops took it for quit after a
    //  respring, 1.5.2 logic recheck R1, and dasd went on refusing to prewarm an app in use)
    // (not an app that has just exited: a Zetsu window of an app quit from its App Switcher card came back with the other windows as the switcher
    //  closed and was the front window for a moment -- "opened by the user" 270 ms after its quit, off the set, M1 15.6.1 28 Oct, 1.7.0)
    if (frontChanged && bid.length && !(DMAppJustExited(bid) && ![DMLiveRunningBundleIDs() containsObject:bid])) DMPrewarmQuitClear(bid);
    if (frontChanged && bid.length) MSBDWebAppUnloadNoteFront(bid);   // (1.9.0 Web Apps WA4: a web app in front starts the background unloading, once; MSBDWebAppUnload.m)
    if (frontChanged && bid.length) MSBDWebAppLinksNoteFront(bid);    // (1.9.0 Web Apps, 273d: a web app in front starts its links' way to Reynard / the browser, once; MSBDWebAppLinks.m)
    if (frontChanged && bid.length) MSBDWebAppDockNoteFront(bid);     // (1.9.0 Web Apps, 291e: new icons shown at once from the first app in front on; a web app in front told to Settings' Open)
    if (frontChanged && bid.length) {   // (Stage Manager engine: a minimized window in front again, by any path, is a window again -- that window, M-2)
        NSString *k = DMSMEngine() ? (DMSMFrontWindowKey() ?: bid) : bid;
        // (in front by a switcher gesture's own switch -- the previous app by a swipe along the bottom edge, SMDesktop.h: SpringBoard's slide
        //  brings it back, so no picture grows out of the Dock over that slide; 1.5.2)
        if (DMSMEngine() && DMSMGestureLive()) DMSMShownByGesture([NSSet setWithObject:k]);
        else DMSMSetMinimized(k, NO);
    }
    if (frontChanged) DMLightGroupsRefresh();   // (window lights: colored on the active app's window only)
    static BOOL ccWasActive = NO;
    BOOL ccActive = DMControlCenterActive();
    if (ccWasActive && !ccActive) {
        DMBattCCLight(NO);   // (a close whose -_didDismiss we did not see: the Control Center icon is not left lit)
        for (UIView *fg in gCopies.allObjects) {
            UIView *modern = fg.superview.superview;
            NSNumber *intended = modern ? objc_getAssociatedObject(modern, kIntendedAlphaKey) : nil;
            if (!intended) continue;
            objc_setAssociatedObject(modern, kIntendedAlphaKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            if (fabs(modern.alpha - intended.doubleValue) > 0.01) {
                DMLog([NSString stringWithFormat:@"[keepbar] Control Center closed: applying the held-back alpha %.2f", intended.doubleValue]);
                modern.alpha = intended.doubleValue;
            }
        }
    }
    ccWasActive = ccActive;
    // A menu, dialog or chooser left open (the Fit "Where should ... go?" question stayed on top of the App Switcher until its 12 s deadline, iPad 2)
    // goes away when the App Switcher, Control Center or the Lock Screen comes up, like menus on a Mac when Mission Control opens. Seen on two ticks
    // in a row (0.5 s), so a passing reading during an app's opening never closes one; Spotlight closes them too. The Today View drop-down closes too: it is an overlay in our
    // menu window like the menus (it sat on top of the App Switcher); the Lock Screen's Today View is the Cover Sheet's own page, never an overlay.
    // Closing the Fit question this way applies the default arrangement, as any other close does. Our Mac Switcher closes them as it opens, with
    // the same close the App Switcher takes here (DMCloseMenusForSwitcher, 1.8.8.2 B71).
    {
        static int systemUITicks = 0;
        NSString *systemUI = nil;
        BOOL spotNow = gOverlay && DMSpotlightShown();
        gOverlayOpenedOverSpotlight = MSBDSpotlightStillFromOpen(spotNow, gOverlayOpenedOverSpotlight);
        BOOL coverNow = gOverlay && DMCoverSheetShown();
        gOverlayOpenedOverCover = MSBDCoverSheetStillFromOpen(coverNow, gOverlayOpenedOverCover);
        BOOL appSwitcher = NO;   // (iPadOS's App Switcher closes with the switchers' one close, DMCloseMenusForSwitcher: 1.8.8.2 B71)
#if MSBD_EXT15
        // (the iPadOS 15 TV desktop: this rule takes the menu and the system UI to share one display. Spotlight, Control Center, the App Switcher or
        //  Notification Center on the iPad closed every menu opened on the TV ~0.4 s later. A menu on the TV closes only for the Lock Screen: the TV
        //  desktop hides then anyway)
        if (DM_EXT15 && gOverlay && MSBExt15IsTVView(gOverlay)) {
            if (DMLockUp(DMSBManager("SBLockScreenManager"))) systemUI = @"the Lock Screen";
        } else
#endif
        if (gOverlay) {
            if (DMSwitcherVisible()) { systemUI = @"the App Switcher"; appSwitcher = YES; }
            else if (ccActive) systemUI = @"Control Center";
            else if (DMLockUp(DMSBManager("SBLockScreenManager"))) systemUI = @"the Lock Screen";
            // (layering audit F11: the menu stayed open behind Spotlight and was still there after; but not the Spotlight the side question was opened
            //  from by a pick, on its way out -- OverlayClose.h, 1.8.1 item 11)
            else if (MSBDSpotlightCameUp(spotNow, gOverlayOpenedOverSpotlight)) systemUI = @"Spotlight";
            else if (MSBDCoverSheetCameUp(coverNow, gOverlayOpenedOverCover)) systemUI = @"Notification Center";   // (pulled down while unlocked: it is not "locked"; layering audit #10)
        }
        if (gOverlay || gKbLowered) DMMenuKeyboardOrder();
        if (!systemUI) systemUITicks = 0;
        // (a switcher transition event to mode 2, or Control Center's own window, is not a passing reading: one tick is enough there; the Today
        // panel sat over the App Switcher / Control Center for ~0.6 s with two, M1 26 Sep)
        // (Control Center at once only while it is really presented: during its dismissal it still reads "visible" for ~0.3 s, and a menu opened
        // then must not close on the next tick -- two ticks there, like any passing reading; layering audit #11)
        else if ((++systemUITicks >= 2 || (gEnvMode == 2 && DMSwitcherVisible())
                  || (ccActive && [DMBoolStr(DMControlCenterController(), @"isPresented") isEqualToString:@"Y"]))
                 && !DMTestFlag("/tmp/msb-overlay-keep")) {
            systemUITicks = 0;
            if (appSwitcher) DMCloseMenusForSwitcher(systemUI);   // (the same close and line, and the Downloads stack's panel with the menu)
            else {
                DMLog([NSString stringWithFormat:@"[overlay] %@ came up while a menu or question was open: closed", systemUI]);
                DMCloseOverlay();
            }
        }
    }
    {   // the Dock above any window that overlaps it, and back to its own level when none does (Dock part: DMDockReassertLevel, layering audit F4)
        static void (*reassert)(BOOL) = NULL; static CFTimeInterval lastLookup = -1.0;
        CFTimeInterval nowDock = CACurrentMediaTime();
        if (!reassert && (lastLookup < 0.0 || nowDock - lastLookup >= 4.85)) { lastLookup = nowDock; reassert = (void (*)(BOOL))dlsym(RTLD_DEFAULT, "DMDockReassertLevel"); }   // (the Dock part may load later, or not at all)
        static CFTimeInterval lastIdle = -1.0;   // (no window: once a second only, to put back a Dock left raised; idle cost trimmed like the rest of the tick)
        if (lastIdle < 0.0) lastIdle = nowDock;
        // (a software keyboard up counts as system UI too: the floor, 1034, would sit above a windowed app's keyboard on MilkyWay4, 1033, and
        // Zetsu, 1003, and cover its middle keys -- the Dock keeps its own level while one is up; layering audit #1. Since 1.6.0 also our own field's
        // input bar with a hardware keyboard where its keyboard windows lie under the floor: Finder with Zetsu, M1 15.6.1, gOwnBarUnderFloor)
        // (and while the Dock is under our own on-screen keyboard or a desktop menu for its own reasons, Desktop.h DMDesktopDockIsUnder: the floor
        //  had turned that level into its own and covered the keyboard's bottom row with a window over the Dock, 1.6.0)
        BOOL dockWork = DMWindowWorkNeeded();
        if (reassert && (dockWork || nowDock - lastIdle >= 0.85)) { if (!dockWork) lastIdle = nowDock; reassert(DMSwitcherVisible() || ccActive || gSoftKeyboardH > 100.0 || gOwnBarUnderFloor || (MSBDDockLevelIsActive() && !DMTestFlag("/tmp/msb-dockunder-old"))); }
    }
#if DEBUG
    MSBDDebugCheckTrigger();
    MSBDDebugUpdateFlashRecorder();
    if (DMWatching()) MSBDDebugWatchState();
#endif
    static int snapTick = 0;
    DM_PERF("t-a5lights", DMAerial5Lights());   // Aerial 5.0 only (no-op otherwise)
    DM_PERF("t-a5watch", DMAerial5Watch());    // Aerial 5.0 only (no-op otherwise)
    DMAerial5PrefsWatch();   // Aerial 5.0's own settings: held while it is our engine, given back otherwise
    DMEnginePrefsWatch();   // Zetsu's and MilkyWay4's own settings: the same
    DM_PERF("t-stylewatch", DMEngineStyleWatch());   // the engines' window chrome follows a Light / Dark switch at once (DMEngineStyleWatch)
    if (ccActive) DMCCPStyleFollow();   // our Control Center panel too, while it shows (DMCCPStyleFollow)
    DMOverlayStyleFollow();   // and an open menu, dialog or panel of ours (1.8.9.9, 190-F3; nothing open: nothing done)
    MSBDFinderDropCascadeStyleFollow();   // and a drag's nested folder menus (1.9.0, 261; none open: nothing done)
#if DEBUG
    if (++snapTick % 12 == 0 && DMTestFlag("/tmp/macstatusbar-snapshots")) MSBDDebugSnapshot();
#else
    (void)snapTick;
#endif   // its own flag: rendering the PNG costs ~50 ms on the main thread, which stutters every animation
    DM_PERF("t-minscenes", DMSyncMinimizedScenes());
    { static CFTimeInterval lastPrune = -1.0, lastAutoHide = -1.0; CFTimeInterval nowPrune = CACurrentMediaTime();   // (every 30 s; the auto-hide setting every 5 s, for a change made without Settings' notification)
      if (lastPrune < 0.0) lastPrune = nowPrune;
      if (lastAutoHide < 0.0) lastAutoHide = nowPrune;
      if (nowPrune - lastPrune >= 29.95) { lastPrune = nowPrune; DMPruneSceneNotes(); }
      if (nowPrune - lastAutoHide >= 4.85) { lastAutoHide = nowPrune; DMAutoHideRefreshTimerIfStarted(); } }
    if (gDMScreenOff) {   // (screen off: the chain rests until it comes on, DMScreenPowerChanged)
        gDMTickParked = YES;
#if DEBUG
        if (DMTestFlag("/tmp/macstatusbar-debug")) MSBDDebugPollWhileOff();   // (debug builds only: test triggers still work, once a second)
#endif
        return;
    }
    uint64_t sig = DMTickSignature(realBid, bid, ownNow, bars, ccActive);
    MSBDIdleObserve(&gDMTickSig, &gDMTickSigHave, sig, &gDMTickChangedAt, CACurrentMediaTime());
    DMTickPlanNext();
}
// Growth: the per-scene notes are dropped when their scene is gone (they were never removed: one entry per scene ever seen).
static void DMPruneSceneNotes(void) {
    NSMutableSet *alive = [NSMutableSet set];
    for (NSString *sid in [gSceneByID allKeys]) { if (gSceneByID[sid].scene) [alive addObject:sid]; else [gSceneByID removeObjectForKey:sid]; }
    CFTimeInterval now = CACurrentMediaTime();
    for (NSString *sid in [gSceneUpdateTime allKeys]) if (![alive containsObject:sid] && now - gSceneUpdateTime[sid].doubleValue > 60.0) [gSceneUpdateTime removeObjectForKey:sid];
    for (NSString *sid in [gSaneSceneFrames allKeys]) if (![alive containsObject:sid]) [gSaneSceneFrames removeObjectForKey:sid];
    for (NSString *sid in [gKeepFgFlood allKeys]) if (![alive containsObject:sid]) [gKeepFgFlood removeObjectForKey:sid];
    for (NSString *sid in [gAccessibilitySceneFrame allKeys]) if (![alive containsObject:sid]) [gAccessibilitySceneFrame removeObjectForKey:sid];
    if (gVeilSnap && !gStageCover && CACurrentMediaTime() - gVeilColorTime > 10.0) gVeilSnap = nil;   // (a transition's picture, long finished)
}
static void DMScreenPowerResume(void) {   // (the screen came on: see DMScreenPowerChanged)
    CFTimeInterval now = CACurrentMediaTime();
    MSBDIdleTouch(&gDMTickChangedAt, now);
    MSBDIdleTouch(&gDMWatcherChangedAt, now);
    if (gDMLibraryWatchTimer && gDMLibraryWatchTimer.valid) gDMLibraryWatchTimer.tolerance = 0.02;
    MSBDInput_DMPointerBridgeWake();
    gDMAudioCheckNow = YES;   // (which app is heard is checked again on the first tick, audio audit F10)
    DMLAScreenOn();           // (Live Activities' sources that changed while it was off are read again, 1.8.4)
    if (gDMTickParked) { gDMTickParked = NO; DMTick(); }
    else if (gDMTickStarted && !gDMTickRunning) DMTickArm(0.0);   // (a brief off/on before the tick parked: look now, not up to a second later)
    DMAerial5StartFrameWatcher();
#if DEBUG
    DMA5WakeTraceStart(@"the screen coming on");
#endif
}

// ===== FrontBoard's scene monitor released without being invalidated =============================================================================
static void DMContextMenusInit(void) {
    static BOOL done; if (done) return; done = YES;
    MSBDMenuBarContextMenusInit(gStockBar);
    if (objc_getClass("FBSceneMonitor")) MSBDWin_SceneMonitorGuardInit();
    MSBDDebugInitSceneAndKillHooks();
}
// ===== end macOS-style Haptic Touch menus =========================================================================================================

// ==== SECTION: StockBar.h ====
// StockBar.h -- "Use Stock Status Bar" (Settings > Status Bar, off by default). Included by StatusBar.x just before its %ctor (plain code, no Logos).
// On, after a respring, SpringBoard keeps iPadOS's own status bar and our window work is off. StatusBar.x's %ctor then runs only DMStockBarStart:
//  - not installed: every ungrouped hook of StatusBar.x (the status bar and its menus, clock Today View, Spotlight / keyboard buttons, background,
//    traffic lights, Control Center from the bar, multitasking dots, our scene hooks) and every engine / windowing group;
//  - not started: DMTick, the 0.2 s window watcher, the startup display link, the menu window, window restore, engine hooks and styling, windowed
//    launch, the Aerial 5.0 frame watcher, the switcher timer, Control Center prewarm, auto-hide, the status bar over games;
//  - the engine gets its own settings back (the give-back used when MacStatusBar is switched off) and runs on its own. Engine exclusivity (only the
//    picked engine loads) stays: it is about stability, not our look. Stage Manager comes back if the user had it on (as with windowing off);
//  - audio: mixing is published as off and Loader.c does not load MixAudio into apps, so one app plays at a time and no per-app level applies.
// What stays here: skip Lock Screen after respring, Mac banners, Haptic Touch menus and their crash guards, the Mac pointer bridge, Block Pointer
// Pull-Down, the welcome alert,
// Control Center's RAM/CPU and uptime tiles (while it shows; not the panel scale).
// Everything else that stays (Dock, MacSettings, Home Screen, keyboard, Force Quit / App Size / Folder rows) is a payload of its own.
// Switched on during a full run: the engines get their settings back at once (DMStockPendingChanged), so the respring comes up clean.

#define MSBD_STOCK_STATE "com.besiktasliseba.macstatusbar.stock"   // (notify state, 1 = stock status bar; read by Loader.c)

static void DMStockPublish(void) {
    static int token = 0;   // (kept registered: the state lives as long as this SpringBoard)
    if (!token) notify_register_check(MSBD_STOCK_STATE, &token);
    if (token) notify_set_state(token, gStockBar ? 1 : 0);
    if (!gStockBar) DMLog(@"[stock] Use Stock Status Bar: off (the Mac status bar runs)");
}

static void DMStockGiveBackEngines(NSString *why) {
    gA5PrefsState = 2;
    DMAerial5GiveBackPrefs(why);
    DMEnginePrefsGiveBack(@"Zetsu", why);
    DMEnginePrefsGiveBack(@"MilkyWay", why);
}
static void DMStockPendingChanged(void) {
    if (gStockBar) return;
    if (DMStockBarPending()) {
        DMStockGiveBackEngines(@"Use Stock Status Bar switched on");
        DMLog(@"[stock] switched on: the engine has its own settings again; the stock status bar comes with the respring");
    } else DMLog(@"[stock] switched off again before a respring: the engine's settings are held again");
}

// Stage Manager: what DMStageManagerWatch does once no engine of ours runs (the user's wish, kept while it was held off, comes back).
#include "SMSwitchOn.h"   // (DMSMConsent: whose yes it was)
// On only because Stage Manager was the window engine (stageManagerOnForEngine): off again, as the full run and the root helper give it back; it stayed on, with
// windows nobody had asked for on this bar (692). Only with no app in front: switched off with several windows there, SpringBoard aborted (iPadOS 16.7.7, 4 Oct).
// Not while Stage Manager is still the picked engine: with this bar the engine works on its own, and the root helper keeps every other one from loading for that
// pick. Switched off, no app had a window any more (a reader of the whole version, SG-1). The note stays, for another pick or a removal. (Asked as the helper
// asks: the pick, and that it can run here; a check that failed on this iPadOS lets the default engine load instead.)
static BOOL DMStockStageManagerPicked(void) {
    id pick = CFBridgingRelease(CFPreferencesCopyValue(CFSTR("windowEngine"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
    return [pick isKindOfClass:[NSString class]] && [pick isEqualToString:@"stagemanager"] && MSBDStageManagerAvailable() && MSBDStageManagerVerdict(NULL, NULL) != 0;
}
static void DMStockStageManagerOff(int looks) {
    if (DMStockStageManagerPicked()) return;
    CFPropertyListRef mine = CFPreferencesCopyValue(CFSTR("stageManagerOnForEngine"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (!mine) return;
    CFRelease(mine);
    id sd = DMSwitcherDefaults();
    SEL set = NSSelectorFromString(@"setChamoisWindowingEnabled:");
    if (![sd respondsToSelector:set]) return;
    if (DMFrontApp()) {
        if (looks > 0) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMStockStageManagerOff(looks - 1); });
        return;   // (never at the Home Screen in ten minutes: the note stays, the next start looks again)
    }
    ((void (*)(id, SEL, BOOL))objc_msgSend)(sd, set, NO);
    // (off by us, not by the user: a done consent goes back to yes, so Stage Manager as the engine again asks nothing)
    CFPropertyListRef c = CFPreferencesCopyValue(CFSTR("smConsentOn"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL done = DMSMConsentFrom((__bridge id)c) == DMSMConsentDone;
    if (c) CFRelease(c);
    if (done) CFPreferencesSetValue(CFSTR("smConsentOn"), (__bridge CFNumberRef)@(DMSMConsentYes), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSetValue(CFSTR("stageManagerOnForEngine"), NULL, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    DMLog(@"[stock] Stage Manager was on only as the window engine: back off");
}
static void DMStockGiveBackStageManager(void) {
    DMStockStageManagerOff(120);
    CFPropertyListRef saved = CFPreferencesCopyValue(CFSTR("stageManagerUserOn"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (!saved) return;
    CFRelease(saved);
    id sd = DMSwitcherDefaults();
    SEL set = NSSelectorFromString(@"setChamoisWindowingEnabled:");
    if (![sd respondsToSelector:set]) return;
    ((void (*)(id, SEL, BOOL))objc_msgSend)(sd, set, YES);
    CFPreferencesSetValue(CFSTR("stageManagerUserOn"), NULL, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    DMLog(@"[stock] Stage Manager is back on, as the user had it");
}

// The one light timer (0.5 s, stops with the screen): the skip-Lock-Screen fallback and Lock Screen clock settle (DMWatchLock) while that setting is
// on, and the welcome alert while it is pending. With neither it stops for good.
static NSTimer *gStockLightTimer;
static void DMStockLightTick(void) {
    BOOL lock = DMSkipLockWanted();
    if (lock) DMWatchLock();
    if (gWelcomeState != 2) DMCheckWelcome();
    if (!lock && gWelcomeState == 2) { [gStockLightTimer invalidate]; gStockLightTimer = nil; DMLog(@"[stock] light timer stopped: nothing left to watch"); }
}

static void DMStockBarStart(void) {
    DMStockGiveBackEngines(@"stock status bar");   // (now: Zetsu and MilkyWay4 load after us, Aerial 5.0 reads its settings when it sets up its window)
    {   // audio: iPadOS's own rule (MixAudio is not loaded into apps either, see Loader.c)
        static int mixToken = 0;
        if (!mixToken) notify_register_check("com.besiktasliseba.mixaudio.disabled", &mixToken);
        if (mixToken) { notify_set_state(mixToken, 1); notify_post("com.besiktasliseba.mixaudio.disabled"); }
    }
    if (!DMTestFlag("/tmp/msb-noorientnotes")) DMOrientationFeedWant(YES);   // (the Mac pointer's turn; while the screen is on, StatusBar.x)
    DMScreenPowerWatch();
    DMBannerStyleInit(YES);   // (Banner Style, 1.8.0: the Mac-style banners' hooks unless Destra is the style, BannerStyleSB.h)
    {   // Block Pointer Pull-Down (Settings > Pointer): the one hook and its one setting, followed live
        CFPreferencesAppSynchronize(MSB_DOMAIN);
        DMReadBlockPointerPull();
        DMPointerPullInit();
        int t = 0;
        notify_register_dispatch("com.besiktasliseba.macstatusbar/prefsChanged", &t, dispatch_get_main_queue(), ^(int tok) { CFPreferencesAppSynchronize(MSB_DOMAIN); DMReadBlockPointerPull(); });
    }
    DMContextMenusInit();   // (without the status bar over games)
    DMStockCCTilesInit();   // (Control Center's RAM/CPU and uptime tiles, only while it shows)
    { int t = 0; if (notify_register_check("com.besiktasliseba.macstatusbar.alive", &t) == NOTIFY_STATUS_OK) notify_set_state(t, (uint64_t)getpid()); }   // heartbeat (sshtoggled)
    // The Dock's "Downloads From…" sends its Settings link here whenever the heartbeat above names this SpringBoard (Downloads.m). In stock mode the
    // window engine runs on its own, so the link is simply opened: iOS brings Settings up full screen and shows the page (no engine code involved).
    { int t = 0; notify_register_dispatch("com.besiktasliseba.macstatusbaranddock.opendownloadsfrom", &t, dispatch_get_main_queue(), ^(int tok) {
        DMOpenURL(@"prefs:root=DOCK_MAGNIFICATION&path=DOWNLOADS", @"[stock] Downloads From: Settings link opened"); }); }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMPointerBridgeStart(); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ notify_post("com.besiktasliseba.msb.engines.apply"); });   // (exclusivity, as at every start)
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(10 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMStockGiveBackStageManager(); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{   // (when the full run's watcher starts too)
        gStockLightTimer = [NSTimer timerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *timer) { DMStockLightTick(); }];
        gStockLightTimer.tolerance = 0.1;
        [[NSRunLoop mainRunLoop] addTimer:gStockLightTimer forMode:NSRunLoopCommonModes];
        DMGateTimer(gStockLightTimer);
        DMStockLightTick();
    });
#if DEBUG
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{   // (test builds: the triggers still work)
        NSTimer *t = [NSTimer timerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *timer) { DMCheckTrigger(); }];
        [[NSRunLoop mainRunLoop] addTimer:t forMode:NSRunLoopCommonModes];
    });
#endif
    DMLog([NSString stringWithFormat:@"[stock] Use Stock Status Bar: ON. Running: skip-lock hook (%@), Mac banners, Haptic Touch menus + crash guards, pointer bridge (0.25 s), "
           "screen power watch, light timer (0.5 s, from 8 s; %@). Not running: status bar hooks, DMTick, window watcher, startup display link, menu window, "
           "window restore, engine hooks/styling/prefs hold, windowed launch, A5 frame watcher, switcher timer, CC prewarm, auto-hide, bar over games, audio mixing.",
           DMSkipLockWanted() ? @"setting on" : @"setting off", DMSkipLockWanted() ? @"lock watch + welcome" : @"welcome check only, then stops"]);
}
// ==== END SECTION: StockBar.h ====
// ===== end of the code above this one in StatusBar.x =====
// Untested iPadOS (17+ with Enable Anyway, common/Diag.h): which of our hooked methods do not exist on this iOS -- a hook on a missing method is
// simply skipped, so these are features that silently do nothing. Only the parts running in SpringBoard (statusbar/, dock/). Names only.
#include "../common/HookList.h"
#include "../common/Diag.h"
static void DMDiagHooks(void) {
    if (!MSBDDiagEnabled()) return;
    NSMutableArray *noClass = [NSMutableArray array], *noMethod = [NSMutableArray array];
    NSUInteger checked = 0;
    for (size_t i = 0; i < sizeof(kMSBDHookList) / sizeof(kMSBDHookList[0]); i++) {
        const char *file = kMSBDHookList[i][3];
        if (strncmp(file, "statusbar/", 10) != 0 && strncmp(file, "dock/", 5) != 0) continue;
        if (DMSMHookNotForThisOS(kMSBDHookList[i][0], kMSBDHookList[i][1])) continue;   // (the Stage Manager engine's other-iPadOS hooks: never meant to exist here)
        checked++;
        const char *cn = DMSBNameC(kMSBDHookList[i][0]);   // (a status bar hook: the class it really went on -- 17+: SystemStatusUI's)
        Class c = objc_getClass(cn);
        NSString *name = [NSString stringWithFormat:@"%s%s[%s %s]", kMSBDHookList[i][2], "", cn, kMSBDHookList[i][1]];
        if (!c) { if (![noClass containsObject:@(cn)]) [noClass addObject:@(cn)]; continue; }
        SEL sel = sel_registerName(kMSBDHookList[i][1]);
        BOOL has = kMSBDHookList[i][2][0] == '+' ? [c respondsToSelector:sel] : [c instancesRespondToSelector:sel];
        if (!has) [noMethod addObject:name];
    }
    NSOperatingSystemVersion v = [NSProcessInfo processInfo].operatingSystemVersion;
    MSBDDiagWrite(@"Hooks", [NSString stringWithFormat:@"iPadOS %ld.%ld.%ld: %lu hooks checked\nmissing methods (%lu): %@\nmissing classes (%lu): %@",
        (long)v.majorVersion, (long)v.minorVersion, (long)v.patchVersion, (unsigned long)checked,
        (unsigned long)noMethod.count, [noMethod componentsJoinedByString:@", "], (unsigned long)noClass.count, [noClass componentsJoinedByString:@", "]]);
    // (the status bar's own record: once the bar has had time to lay out, and once more later -- DMSBDiagFlush)
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(20.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSBDiagFlush(); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(90.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSBDiagFlush(); });
}
// ---- Stage Manager engine helpers (tail) ----
static void DMCtorOver(BOOL *inCtor) { gDMInCtor = NO; }   // (every way out of %ctor, its returns too: the cleanup of its first line)
#include "../common/DndSwitchShim.h"   // (a WORKAROUND for another tweak's Do Not Disturb listener, GitHub #14 crash 4: see there)
#if DEBUG
#define MSBD_FOLDER_PUSH_NOTE(location, given, kept) DMLog([NSString stringWithFormat:@"[folderpush] %@: completion %s %p, handed on as %s %p", location, \
    (given) ? object_getClassName(given) : "none", (__bridge const void *)(given), (kept) ? object_getClassName(kept) : "none", (__bridge const void *)(kept)])
#endif
#include "../common/FolderPushGuard.h"   // (a WORKAROUND for another tweak's folder push, which keeps its caller's block without copying it: see there)
%ctor {
    BOOL inCtor __attribute__((cleanup(DMCtorOver), unused)) = gDMInCtor = YES;   // (SpringBoard's start: no UIKit screens or windows from here, gDMInCtor)
#if DEBUG
    {   // (debug /tmp/msb-slowstart, its seconds: this constructor runs that much later, as in a SpringBoard whose tweaks load late -- 1.8.0.1)
        double late = [[NSString stringWithContentsOfFile:@"/tmp/msb-slowstart" encoding:NSUTF8StringEncoding error:nil] doubleValue];
        if (late > 0 && late <= 15) { DMLog([NSString stringWithFormat:@"[start] debug: the constructor waits %.1f s (a late start; SpringBoard is %.1f s old)", late, DMProcessAge()]); usleep((useconds_t)(late * 1e6)); }
    }
#endif
    gDMLoadedAt = CACurrentMediaTime();   // (SpringBoard is starting from here on: DMStarting)
#if DEBUG
    DMTestFlagTurnsInit();   // (the test switches' look-once-per-turn, above)
#endif
    // SpringBoard's start-up power assertion given back a minute after the start (battery drain F1b, StartupAssertion.h): a later death of this
    // SpringBoard leaves no SystemIsActive behind. First thing, before the returns below: the leak is SpringBoard's whatever bar shows -- Use
    // Stock Status Bar on, or Mac Status Bar switched off, too.
    if (!DMCtorSkip("power")) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(60 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        DMGiveBackStartupAssertionNow(@"a minute after the start");
    });
    if (MSBDDiagEnabled()) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMDiagHooks(); });
    // (before the two ways out below: with either, Aerial runs on its own, and a tap cut short had left its switch off)
    if (MSBDAerialTapMend()) DMLog(@"[prefs] the last SpringBoard ended in the middle of a tap with Aerial's switch off: on again");
    {   // Settings > Mac Status Bar (a separate, minimal entry, alongside the other installed tweaks' own on/off switches): fully off means fully off — not
        // one hook of this file runs, the same as if the tweak were not installed. Checked before %init, so nothing is even hooked yet to undo.
        CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("tweakEnabled"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        BOOL enabled = !v || (CFGetTypeID(v) == CFBooleanGetTypeID() && CFBooleanGetValue(v));
        if (v) CFRelease(v);
        if (!enabled) {   // switched off: Aerial 5.0's own settings (held while it was our engine) go back to the user's
            DMPill16ApplyPref(NO);
            DMTintSwitchSay(NO);   // (no window's handles of ours: no app looks for its color)
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMPointerAnimSync(NO, @"Mac Status Bar is switched off"); });   // (and Pointer Animations)
            MSBDSpotlightPublishOff();   // (nothing of ours in Spotlight either)
            DMKeysLetGo();
            DMPrewarmBlockOff(@"Mac Status Bar is switched off");   // (and no prewarm refused for a quit set nothing keeps now)
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMAerial5GiveBackPrefs(@"Mac Status Bar is switched off"); });
            if (!DMCtorSkip("disppresent")) DMDisplayPresentInit(YES);   // (1.9.5: no Displays row in Settings)
            if (!DMCtorSkip("dispprefs")) MSBDDispStoreDropConnected();   // (1.8.7: the displays' registry is not kept while off: its connected list let go, DisplayRowStore.h)
            return;
        }
    }
    // Another tweak's class named DndSwitch, a Do Not Disturb listener without the listener's method (common/DndSwitchShim.h, a WORKAROUND): given an
    // empty one once, at the first turn of the main queue, when SpringBoard has loaded its libraries (never from here: dyld's loading). Either bar style.
    if (!DMCtorSkip("dndswitch")) dispatch_async(dispatch_get_main_queue(), ^{ MSBDDndShimResult r = MSBDDndSwitchShim(); DMLog([NSString stringWithFormat:@"[dndswitch] %s", MSBDDndShimText(r)]); });
    // Another tweak's SpringBoard folder push that keeps its caller's completion block without copying it (common/FolderPushGuard.h, a WORKAROUND): a
    // controller's HOME button, which opens the App Library's games, crashed SpringBoard. At the first turn of the main queue, after every tweak's
    // constructor, so that the guard is the outermost. Either bar style.
    if (!DMCtorSkip("folderpush")) dispatch_async(dispatch_get_main_queue(), ^{ MSBDFolderPushResult r = MSBDFolderPushGuardInstall(); DMLog([NSString stringWithFormat:@"[folderpush] %s", MSBDFolderPushText(r)]); });
    gStockStored = gStockBar = DMStockBarSwitch();   // "Use Stock Status Bar": decided once, before anything is hooked
    DMStockPublish();
    if (!DMCtorSkip("chargequiet")) MSBDChargeQuietInit();   // (the end of the Charge Limit's adapter cut kept quiet, with either bar style: ChargeQuiet.x)
#if DEBUG
    // (debug flag /tmp/msb-autounlock: after every SpringBoard start -- a respring, a crash -- the debug twin opens the Lock Screen itself, from inside
    //  SpringBoard, so an unattended test run never ends on a Lock Screen whose screen goes dark and whose Wi-Fi then sleeps (17.5 iPad, 24 Oct))
    if (DMTestFlag("/tmp/msb-autounlock")) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(14 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        DMLog(@"[lockcycle] auto-unlock after the start (debug flag /tmp/msb-autounlock)"); DMLockCycleStep(0); });
#endif
    {   // the package is being removed (sshtoggled --uninstall): Pointer Animations go back now, while our code still runs (either status bar style)
        static int removeToken = 0;
        notify_register_dispatch("com.besiktasliseba.macpointer.removing", &removeToken, dispatch_get_main_queue(), ^(int t) { gDMPtrAnimRemoving = YES; DMPointerAnimSync(NO, @"removal"); });
    }
    // (307: a web app's icon offers Delete App and Rename as any app's -- with either status bar style; nothing hooked before Web Apps is used)
    if (!DMCtorSkip("webapphome")) { MSBDWebAppHomeInit(); MSBDWebAppUnloadNoteStart(); }
    // (F64: Save Downloads To -- the choice for the apps, and finished downloads put in their place; Finder's file rules, with either status bar style)
    if (!DMCtorSkip("saveto")) MSBDDownloadPlaceInit();
    // (a window grows out of its icon, not in from the side, after another tweak has reloaded the Home Screen's icons; classes and one notification only)
    if (!DMCtorSkip("iconzoom")) MSBDIconZoomInit();
    if (!DMCtorSkip("noiconlift")) MSBDInput_MacPointerIconsInit();   // (no icon lift with the Mac pointer, see there; with either status bar style, as the Mac pointer
                                                             //  runs with both -- StockBar.h starts its bridge too)
    if (gStockBar) { MSBDSpotlightPublishOff(); DMKeysLetGo(); DMTintSwitchSay(NO); if (!DMCtorSkip("disppresent")) DMDisplayPresentInit(YES); DMPill16ApplyPref(NO); DMSMCheckReadOnly(); DMSkipLockInit(); DMPrewarmBlockOff(@"Use Stock Status Bar"); if (!DMCtorSkip("dispprefs")) MSBDDispStoreDropConnected(); if (!DMCtorSkip("ccstyle")) DMCCStyleInit(); if (!DMCtorSkip("ccautoadd")) DMCCAutoAddInit(); DMStockBarStart(); return; }   // only the parts that stay (StockBar.h); the rest below never runs
    if (!DMCtorSkip("barsize")) DMBarSizeInit();   // (Menu Bar Size, 1.7.3: iOS's bar at Medium / Large, before SpringBoard makes its first bar; Small: nothing)
    // (the status bar hooks go on the classes SpringBoard's bar uses: 15/16 UIKit's, the same as a plain %init; 17+ SystemStatusUI's, DMSBClass)
    if (!DMCtorSkip("mainhooks")) {
        MSBDControlCenterMainHooksInit();
        MSBDWindowCoreMainHooksInit();
        MSBDMenuBarMainHooksInit();
        MSBDStageManagerMainHooksInit();
    }
    if (!DMSBUseSTUI() && !DMCtorSkip("clockback")) MSBDMenuBar_SBClockBackInit();   // (15/16: the time label's return after an unlock lays the copy out)
    if (DMSBUseSTUI() && !DMCtorSkip("attach17")) {   // (17+: a copy is made ours when its leading region fills, not only in iOS's own layout passes -- DMRelayoutUnattachedBars)
        MSBDMenuBar_SBAttach17Init();
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(8.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMRelayoutUnattachedBars(@"start-up over"); });
    }
    if (!DMCtorSkip("coverleave")) DMCoverSheetLeavingInit();   // (the bar's unlocked look as the Cover Sheet starts to leave: 1.7.1 item 11)
    if (!DMCtorSkip("coverpull")) DMCoverSheetPullInit();   // (and its look kept through a Notification Center pull until it commits: 1.7.4 item 3a)
    if (!DMCtorSkip("ccregion")) DMCCRegionInit();   // (Control Center's pull region takes in our status icons: 1.7.2 item 12)
    if (!DMCtorSkip("idlewindow")) DMIdleWindowFrontInit();   // (Auto-Lock: Apple's Home Screen half not while an engine's window is in front: 1.7.3 item 8)
    if (!DMCtorSkip("stockvpn")) DMStockVPNInit();
    if (!DMCtorSkip("barfg")) DMBarForegroundInit();   // (a light Status Bar Background's dark text: the bar's own foreground colour, 1.8.7.5)
    if (!DMCtorSkip("stockwifi")) DMStockWiFiInit();   // (the Wi-Fi Menu: iOS's own Wi-Fi item can be left out of our bars; before the prefs are read)
    if (!DMCtorSkip("smengine")) DMSMEngineInit();
    if (!DMCtorSkip("editmenu")) DMEditMenuRoomInit();   // (UIKit's edit menus by the keyboard in a turned SpringBoard, not pinned above the top: EditMenuRoom.h)
    if (!DMCtorSkip("applibgallery")) MSBDAppLibraryGalleryInit();   // (18: Activity Monitor's section in Control Center's gallery, before Control Center is made)
    DMFinderApplyPref();    // (Finder: its hooks, the Dock's Finder icon -- only while switched on)
#if DEBUG
    DMMSWInstallProbes();   // (Mac Switcher Phase 1a: read-only gesture logging, debug builds only)
#endif
    { static int finderPrefToken; notify_register_dispatch("com.besiktasliseba.macstatusbar.finder.pref", &finderPrefToken, dispatch_get_main_queue(), ^(int t) { DMFinderApplyPref(); }); }
    { static int prewarmRepubToken; notify_register_dispatch(MSB_PREWARM_REPUBLISH, &prewarmRepubToken, dispatch_get_main_queue(), ^(int t) { if (gPrewarmQuitSet && !gStockBar) DMPrewarmQuitPublish(); }); }
    { static int wallpaperPrefToken; notify_register_dispatch(kMSBDWallpaperNotify, &wallpaperPrefToken, dispatch_get_main_queue(), ^(int t) { DMWPApplyPref(); DMWPTick(); }); }   // (Desktop Picture, DesktopWallpaper.h)
    // SSH (1.7.6): the root helper says when it has written OpenSSH's state (common/SSHSwitch.h): the menu bar's SSH icon follows at once, whoever
    // switched -- Settings, this bar's menu or the Control Center control (the once-a-second read stays for a helper from before)
    { static int sshStateToken; notify_register_dispatch(kMSBDSSHStateNote, &sshStateToken, dispatch_get_main_queue(), ^(int t) {
        BOOL on = DMSSHOn();
        if (on == gSSHActive) return;
        gSSHActive = on;
        DMLog([NSString stringWithFormat:@"[ssh] status bar icon %@ (the helper's answer)", on ? @"on" : @"off"]);
        for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout];
    }); }
    // The RAM & CPU Control Center panel's "Open Activity Monitor" button: dismiss Control Center, then open the window.
    { static int actmonToken; notify_register_dispatch(MSBD_ACTMON_OPEN_NOTE, &actmonToken, dispatch_get_main_queue(), ^(int t) {
        id cc = DMControlCenterController();
        if ([cc respondsToSelector:@selector(dismissAnimated:)]) ((void (*)(id, SEL, BOOL))objc_msgSend)(cc, @selector(dismissAnimated:), YES);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ MSBDActivityMonitorOpen(); });
    }); }
    MSBDWallpaperStartAtLoad();   // (the Desktop Picture's start-up look from here, not from the main queue: on 15.6.1 UIKit commits SpringBoard's first frame
                                  //  as the main run loop is first entered, before the main queue is served -- MSBDDesktopNotes.m DMWPStartEarly, 1.8.9.8)
    dispatch_async(dispatch_get_main_queue(), ^{ DMDesktopStartEarly(); });   // (the desktop as soon as page 1 of the Home Screen is on screen, Desktop.h)
    if (!DMCtorSkip("pointerpull")) DMPointerPullInit();
    if (!DMCtorSkip("barreveal")) DMBarRevealInit();   // (the menu bar over a full-screen app that hides it, on a deliberate gesture: BarReveal.h)
    if (!DMCtorSkip("ccseen")) DMCCPresentSeenInit();   // (Control Center seen from its controller too: F13)
    if (!DMCtorSkip("ccpanel")) DMCCPanelInit();   // (our own Control Center: its API check on 15-17, its hooks only with Control Center Style Mac -- CCPanel.h)
    if (!DMCtorSkip("cc18")) DMCC18Init();   // (... and on 18: its own check, its hooks only with Control Center Style Mac -- CC18Shape.h)
    if (!DMCtorSkip("ccautoadd")) DMCCAutoAddInit();   // (RAM & CPU in Control Center by itself where there is room, once per iPad: 1.7.7 item 8)
    if (!DMCtorSkip("skiplock")) DMSkipLockInit();
    if (!DMCtorSkip("todayoffset")) DMTodayKeepOffsetInit();
    if (!DMCtorSkip("scrollturn")) DMScrollTurnInit();   // (a trackpad's scroll in our turned menus and windows: up is up, DMScrollDeltaToFixed)
    if (!DMCtorSkip("ccstyle")) DMCCStyleInit();   // (Control Center Style: the style published for Settings, followed as our settings change -- CCStyleSB.h)
    if (!DMCtorSkip("todaynotifications")) DMTNWatchInit();   // (the Today panel's notifications box: when the Cover Sheet's list changes)
#if MSBD_EXT15
    if (!DMCtorSkip("ext15")) MSBExt15Init(^(NSString *line) { DMLog(line); });   // (iPadOS 15: Settings > Displays > Use As > Extended Display, off by default; Ext15Desktop.m; nothing on 16-18)
#endif
#if DEBUG
    DMTNTestInit();   // (tests: our own test notifications)
#endif
    if (!DMCtorSkip("touchfix")) DMTouchFixInit();
    if (!DMCtorSkip("topedgebar")) DMTopEdgeTitleBarInit();   // (a window's title bar at the top edge: the edge's pulls leave its touches to the window, 1.7.4 item 17)
    MSBDDebugTriggersInitInCtor();
    if (!DMTestFlag("/tmp/msb-nomedusa") && !DMCtorSkip("medusa")) MSBDWin_EngineMedusaInit();   // (checks the engine itself on every call; kill switch /tmp/msb-nomedusa)
    if (!DMTestFlag("/tmp/msb-nodockturn") && !DMCtorSkip("dockturn")) MSBDWin_EngineDockTurnInit();   // (checks the engine itself at each app transition; kill switch /tmp/msb-nodockturn)
    if (!DMCtorSkip("scenefollow")) MSBDWin_SceneFollowInit();   // (16.x, every engine and none)
    // Aerial 5.0 reads some of its settings when it sets up its window: the ones our integration needs are written before that, when the loaded
    // Aerial is a tested 5.0 build (3.0 keeps its real method names and has no such settings).
    if (objc_getClass("AerialCore") && objc_getClass("AerialStage") && DMAerialBuildTested() && ![objc_getClass("AerialStage") instancesRespondToSelector:NSSelectorFromString(@"minimizeStage")] && DMWindowingEnabled()) {
        CFPropertyListRef e = CFPreferencesCopyValue(CFSTR("windowEngine"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);   // gEnginePref is not loaded yet here
        NSString *engine = e ? CFBridgingRelease(e) : nil;
        BOOL ios16 = [[NSProcessInfo processInfo] isOperatingSystemAtLeastVersion:(NSOperatingSystemVersion){16, 0, 0}];
        BOOL other = [engine isKindOfClass:[NSString class]] && (([engine isEqualToString:@"milkyway"] && !ios16) || [engine isEqualToString:@"zetsu"]);   // (MilkyWay4 saved on iOS 16 = Aerial runs)
#if DEBUG
        unlink("/tmp/msb-a5-heldoff");   // debug pause of the trigger a5giveback: lasts until the next SpringBoard start
#endif
        if (!other && !DMCtorSkip("a5prefs")) { gA5PrefsState = 1; DMAerial5SwallowPrefs(@"startup, before Aerial sets up its window"); }
    }
    {   // Zetsu / MilkyWay4 picked (a tested build): their settings are held before they load and read them (see DMEnginePrefsWatch)
        CFPropertyListRef e = CFPreferencesCopyValue(CFSTR("windowEngine"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        NSString *engine = e ? CFBridgingRelease(e) : nil;
        if (DMWindowingEnabled() && [engine isKindOfClass:[NSString class]]) {
            if ([engine isEqualToString:@"zetsu"] && DMEngineBuildTested(@"Zetsu")) DMZetsuHoldPrefs(@"startup, before Zetsu reads them");
            if ([engine isEqualToString:@"milkyway"] && DMEngineBuildTested(@"MilkyWay4")) DMMilkyWayHoldPrefs(@"startup, before MilkyWay4 reads them");
        }
    }
    if (!DMCtorSkip("windowingoff")) MSBDWin_WindowingOffInit();   // the default group; MilkyWayGreen is initialised later, when MilkyWay's class exists
    if (!DMCtorSkip("icontap17")) DMHookIconTap17Common();   // (iPadOS 17's icon tap: the two -_handleTap hooks above for every engine, see there)
    if (!DMCtorSkip("foldertap")) DMHomeFolderTapInstall();   // (an app icon tapped: a Home Screen folder left open behind it no longer has the windows step aside)
    if (!DMCtorSkip("folderbar")) DMFolderBarInstall();   // (a Home Screen folder open: the menu bar stays over it, no stand-in bar under the folder)
    if (!DMCtorSkip("overlayesc")) DMInstallOverlayEsc();   // (Esc closes our menus and dialogs with a hardware keyboard, see there)
    if (!DMCtorSkip("libraryfade")) DMLibraryTransitionInstall();   // (the windows follow the App Library's own transition, see there)
#if DEBUG
    {   // is our FBScene hook inside MilkyWay's (installed before it) or outside it? Compare the method's implementation later.
        Method m = class_getInstanceMethod(objc_getClass("FBScene"), NSSelectorFromString(@"updateSettings:withTransitionContext:"));
        IMP mine = m ? method_getImplementation(m) : NULL;
        DMLog([NSString stringWithFormat:@"[order] FBScene updateSettings IMP right after our hook: %p", mine]);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(20 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            Method now = class_getInstanceMethod(objc_getClass("FBScene"), NSSelectorFromString(@"updateSettings:withTransitionContext:"));
            IMP current = now ? method_getImplementation(now) : NULL;
            DMLog([NSString stringWithFormat:@"[order] 20 s later: %p -> %@", current, current == mine ? @"nobody hooked after us (we are the OUTER hook, or MilkyWay hooked before us)" : @"someone hooked after us (we are INNER, as intended)"]);
        });
    }
#endif
    gDMShowHandlesSMCardFn = DMShowResizeHandlesForSMCard;
    if (!DMCtorSkip("loadprefs")) { DMLoadPrefs(); MSBDWin_DMWindowingNoteStart(); }
    if (!DMCtorSkip("disppresent")) DMDisplayPresentInit(NO);   // (1.9.5: an external display is there or not, for Settings' Displays row)
    if (!DMCtorSkip("dispprefs")) DMDispInit();   // (1.8.7: the per-display settings' registry and caches, DisplayPrefs.h)
    if (!DMCtorSkip("dispsettings")) DMDispSettingsInit();
    if (!DMCtorSkip("morespace")) DMMoreSpaceInit();   // (1.8.7 commit 13: a scale change never kept taken back, the scales read, Settings' requests; MoreSpace.h)   // (1.8.7 commit 11: the Display title comes and goes with a display, DisplaySettings.h)
    DMPrewarmQuitLoad();   // (the prewarm quit set from last time, and its file for dasd: the block is on)
    if (!DMCtorSkip("spotlight")) MSBDSpotlightBridgeInit();   // (the Spotlight app's requests and picks: MSBDSystemUtilities.m; the files part starts in its own initializer after this one, MSBDSpotlightFilesCtor, as SpotlightFiles.x's %ctor did)
    // DMRealInterfaceOrientation()'s UIDevice fallback (used by the menu/keyboard orientation fixes) needs a genuinely live reading, not whatever
    // SpringBoard's own unrelated subsystems happen to leave [UIDevice currentDevice].orientation at -- without this, that property can return
    // UIDeviceOrientationUnknown depending on what else in-process has (or hasn't) turned the accelerometer feed on. Explicitly starting it
    // ourselves removes that as a variable. Public API, read-only effect (starts a system sensor feed, nothing more), while the screen is on.
    if (!DMTestFlag("/tmp/msb-noorientnotes")) DMOrientationFeedWant(YES);   // (debug kill switch: idle-cost test)
    if (!DMCtorSkip("startup")) dispatch_async(dispatch_get_main_queue(), ^{ DMStartStartupWatcher(); });   // as soon as the main run loop is up
#if DEBUG
    {   // debug probe: app lifecycle events sent by the debug build of MixAudio (state = hash of the bundle id)
        static const char *names[] = { "will resign active", "did become active", "did enter background", "will enter foreground", "scene will deactivate", "scene did activate", "scene did enter background", "scene will enter foreground", "audio interruption" };
        for (int i = 0; i < 9; i++) {
            char name[48]; snprintf(name, sizeof name, "com.besiktasliseba.appstate.%d", i + 1);
            int token = 0; const char *what = names[i];
            notify_register_dispatch(name, &token, dispatch_get_main_queue(), ^(int t) {
                if (!DMTestFlag("/tmp/macstatusbar-debug")) return;
                uint64_t state = 0; notify_get_state(t, &state);
                NSString *who = nil;
                for (UIView *st in DMAerialStages()) { NSString *b = DMStageBundle(st); uint32_t h = 2166136261u; for (const char *c = b.UTF8String; c && *c; c++) { h ^= (uint8_t)*c; h *= 16777619u; } if (h == (uint32_t)state) who = b; }
                DMLog([NSString stringWithFormat:@"[appstate] %@: %s", who ?: [NSString stringWithFormat:@"(hash %08x)", (uint32_t)state], what]);
            });
        }
    }
#endif
    if (!DMCtorSkip("hooks3s")) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMTryHookMilkyWay(0); DMTryHookAerial(0); DMTryHookWindowLaunch(0); DMInstallIconMenuFilter(); DMTryHookBigSurCenter(0); DMTryHookZetsu(0); });
    if (!DMCtorSkip("cc")) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(14 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMPrewarmControlCenter(0); });
    // (the windows' restore: from 3.5 s, once the engine's hooks and SpringBoard's Dock are in -- DMRestoreStartReady --, at the latest at 9 s as before 1.8.9.8)
    if (!DMCtorSkip("restore")) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMRestoreWindows(0); });
    if (!DMCtorSkip("menuwin")) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMCreateMenuWindow(); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(20 * NSEC_PER_SEC)), dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{ MSBDPackageVersion(MSBD_PACKAGE_ID); });   // (S-2: the Apple menu's installed version, read once off the main thread)
#if DM_LOCK_BYPASS
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSkipLockTick(0); });
#endif
#if DEBUG
    // DEV AID: /tmp/macstatusbar-orient containing "p" or "r" forces that orientation right after SpringBoard starts (before the menu
    // window is made), which emulates a respring done while the iPad is held in that orientation.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        NSString *want = [[NSString stringWithContentsOfFile:@"/tmp/macstatusbar-orient" encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (!want.length) return;
        id mgr = DMCall(objc_getClass("SBOrientationLockManager"), @"sharedInstance");
        SEL on = NSSelectorFromString(@"enableLockOverrideForReason:forceOrientation:");
        long long o = [want isEqualToString:@"p"] ? 1 : ([want isEqualToString:@"r"] ? 3 : 4);
        DMLog([NSString stringWithFormat:@"[orient] startup override %@ (%lld)", want, o]);
        if ([mgr respondsToSelector:on]) ((void (*)(id, SEL, id, long long))objc_msgSend)(mgr, on, @"macstatusbar-test", o);
    });
#endif
    if (!DMCtorSkip("library")) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        NSTimer *libraryWatch = [NSTimer timerWithTimeInterval:0.2 repeats:YES block:^(NSTimer *timer) { DMSyncWindowsForLibrary(); }];
        libraryWatch.tolerance = 0.02;   // (perf step 10: the system may fire it up to 20 ms late, so its wakeup can be shared with others)
        [[NSRunLoop mainRunLoop] addTimer:libraryWatch forMode:NSRunLoopCommonModes];
        DMGateTimer(libraryWatch);
        gDMLibraryWatchTimer = libraryWatch;
    });
    if (!DMCtorSkip("switcher")) { DMRinger18Init(); DMSwitcherHooksInit(); }   // iOS 16: the App Switcher coordinator (hooks only)
    if (!DMCtorSkip("switcher")) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMStartSwitcherGCTimer(); });
    if (!DMCtorSkip("pointer")) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMPointerBridgeStart(); });   // MacPointer (pointeruid): early, the arrow waits for it after a respring
    if (!DMCtorSkip("power")) DMScreenPowerWatch();   // battery: the screen-off gate for our timers (reads a notification state only)
    // Reduce Motion is read live on every animation (MSBReduceMotion); a change is logged here so a test run shows which mode each animation used.
    DMLog([NSString stringWithFormat:@"[motion] Reduce Motion is %@ at start", MSBReduceMotion() ? @"ON: cross-fades" : @"off"]);
    [[NSNotificationCenter defaultCenter] addObserverForName:NSCurrentLocaleDidChangeNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
        gDMLocaleGen++;   // (the clock and date formats are worked out again: 12/24 hour, region -- at once, not up to a minute later)
        for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout];
        MSBDIdleWakeAll();
        DMLog(@"[clock] region / 12-24 hour setting changed: the clock format is worked out again");
    }];
    [[NSNotificationCenter defaultCenter] addObserverForName:NSSystemTimeZoneDidChangeNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
        gDMLocaleGen++;   // (another time zone: the bar's time and date at once, not with the next minute, 699)
        for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout];
        MSBDIdleWakeAll();
        DMLog(@"[clock] another time zone: the bar's time and date are written again");
    }];
    // (an app installed, updated or removed: its orientations, whether it needs the full screen and what files it takes were kept until the next respring, and a
    //  browser installed since had no progress in the Dock, 699. The Dock looks 5 s later, once the app is in its place)
    [[NSNotificationCenter defaultCenter] addObserverForName:@"SBInstalledApplicationsDidChangeNotification" object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
        gDMAppsGen++;
        unsigned gen = gDMAppsGen;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (gen == gDMAppsGen) notify_post("com.besiktasliseba.dockmagnification/downloadsSourcesChanged"); });   // (MSBD_DL_SOURCES_NOTIFY)
    }];
    [[NSNotificationCenter defaultCenter] addObserverForName:UIAccessibilityReduceMotionStatusDidChangeNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
        MSBDIdleWakeAll();
        DMLog([NSString stringWithFormat:@"[motion] Reduce Motion turned %@: the next animations %@", MSBReduceMotion() ? @"ON" : @"off", MSBReduceMotion() ? @"cross-fade" : @"move and zoom again"]);
    }];
    for (NSString *n in @[UIScreenDidConnectNotification, UIScreenDidDisconnectNotification]) [[NSNotificationCenter defaultCenter] addObserverForName:n object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *note) { MSBDIdleWakeAll(); }];
    // (the software keyboard: the keyboard pill, focus and the Dock floor follow at once)
    [[NSNotificationCenter defaultCenter] addObserverForName:UIKeyboardWillShowNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) { MSBDIdleWakeAll(); }];
    [[NSNotificationCenter defaultCenter] addObserverForName:UIKeyboardWillHideNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) { MSBDIdleWakeAll(); }];
    // (iPadOS 15: the small keyboard button opens into a bar and closes again with a new frame alone; at rest that was seen up to a second later, the bar cut
    //  out up in the menu bar meanwhile, 1089. Only the windows' look wakes: the bar's, the pointer's and the Dock's rest on. Debug /tmp/msb-barwake-old)
    if (MSBDKeyboardPillWindowMoveOS([NSProcessInfo processInfo].operatingSystemVersion.majorVersion))
        [[NSNotificationCenter defaultCenter] addObserverForName:UIKeyboardWillChangeFrameNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) { if (gTidyKeyboardPill && !DMTestFlag("/tmp/msb-barwake-old")) DMWatcherWakeNow(); }];
    DMBannerStyleInit(!DMCtorSkip("banners"));   // Banner Style and the Mac-style notification banners (their hooks unless Destra is the style; nothing asked of SpringBoard)
    if (!DMCtorSkip("ctxmenus")) DMContextMenusInit();   // macOS-style Haptic Touch menus (UIKit's context menu views; hooks only)
    if (!DMCtorSkip("audio")) dispatch_async(dispatch_get_main_queue(), ^{ DMAudioRepublishSaved(); });   // per-app audio levels (notify state is lost on a respring); on the first main-queue turn, before any app can start playing (audio audit F16: it waited 2 s, and apps played at full volume meanwhile)
    if (!DMCtorSkip("autohide")) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMAutoHideStart(); });   // auto-hiding status bar (off by default)
    if (!DMCtorSkip("ptrregion")) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMPtrStart(); });   // (1.8.7: the pointer's place with another display, PointerRegion.h)
    { int t = 0; notify_register_dispatch("com.besiktasliseba.macstatusbaranddock.opendownloadsfrom", &t, dispatch_get_main_queue(), ^(int tok) {   // the Dock's "Downloads From…"
        DMOpenSettingsLink(@"prefs:root=DOCK_MAGNIFICATION&path=DOWNLOADS"); }); }
    DMKeyPilotOpenWatch();   // (Settings > Keyboard's KeyPilot row: its OPEN, when Settings cannot open the app itself -- WindowAPI.h)
    if (!DMCtorSkip("shortcuts")) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMCustomShortcutsStart(); });   // Custom Shortcuts (on for new installs since 1.8.7, no key taken without a shortcut; CustomShortcuts.h)
#if DEBUG
    else DMKCYoursNone();   // (skipped: nothing of the key tweaks' is yours -- 1.8.7, common/KeyboardChords.h)
#endif
    { int t = 0; if (notify_register_check("com.besiktasliseba.macstatusbar.alive", &t) == NOTIFY_STATUS_OK) notify_set_state(t, (uint64_t)getpid()); }   // heartbeat: MacSettings' root helper (sshtoggled) sees Mac Status Bar is running (see its "switched off" check)
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), NULL, DMPrefsChanged, MSB_NOTIFY, NULL,
                                    CFNotificationSuspensionBehaviorCoalesce);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
#if DEBUG
        if (DMCtorSkip("tick")) {   // (bisect: no tick, but the debug triggers still work)
            NSTimer *t = [NSTimer timerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *timer) { DMCheckTrigger(); }];
            [[NSRunLoop mainRunLoop] addTimer:t forMode:NSRunLoopCommonModes];
            return;
        }
#endif
        DMEnsureLogo(0); DMTick(); });
}

// ==== the trampolines the rest of MacStatusBarCore calls (MSBDCoreInit.h) ============================================================
MSBD_INTERNAL void MSBDInit_DMBackAfterScreenOff(NSString *why, double zetsuDelay) { DMBackAfterScreenOff(why, zetsuDelay); }
MSBD_INTERNAL BOOL MSBDInit_DMBarLockedNow(void) { return DMBarLockedNow(); }
MSBD_INTERNAL NSString *MSBDInit_DMBoolStr(id obj, NSString *name) { return DMBoolStr(obj, name); }
MSBD_INTERNAL id MSBDInit_DMCall(id obj, NSString *name) { return DMCall(obj, name); }
MSBD_INTERNAL BOOL MSBDInit_DMControlCenterActive(void) { return DMControlCenterActive(); }
MSBD_INTERNAL id MSBDInit_DMControlCenterController(void) { return DMControlCenterController(); }
MSBD_INTERNAL BOOL MSBDInit_DMCoverSheetShown(void) { return DMCoverSheetShown(); }
MSBD_INTERNAL BOOL MSBDKeysLocked(void) { return DMKeysLocked(); }
MSBD_INTERNAL void MSBDKeysLockSync(void) { DMKeysLockSync(); }
MSBD_INTERNAL void MSBDInit_DMDotsApply(void) { DMDotsApply(); }
MSBD_INTERNAL UIView *MSBDInit_DMFindMilkyWayWindow(NSString *bundleID) { return DMFindMilkyWayWindow(bundleID); }
MSBD_INTERNAL void MSBDInit_DMGateTimer(NSTimer *t) { DMGateTimer(t); }
MSBD_INTERNAL void MSBDInit_DMGiveBackStartupAssertionNow(NSString *when) { DMGiveBackStartupAssertionNow(when); }
MSBD_INTERNAL void MSBDInit_DMHideAppBarItemsNow(void) { DMHideAppBarItemsNow(); }
MSBD_INTERNAL void MSBDInit_DMLoadPrefs(void) { DMLoadPrefs(); }
MSBD_INTERNAL void MSBDInit_DMNativeStepBackForOpen(NSString *what) { DMNativeStepBackForOpen(what); }
MSBD_INTERNAL void MSBDInit_DMOpenAppFullScreen(NSString *bundleID) { DMOpenAppFullScreen(bundleID); }
MSBD_INTERNAL void MSBDInit_DMOpenAppFullScreenThen(NSString *bundleID, void (^then)(void)) { DMOpenAppFullScreenThen(bundleID, then); }
MSBD_INTERNAL void MSBDInit_DMOpenSettingsLink(NSString *link) { DMOpenSettingsLink(link); }
MSBD_INTERNAL void MSBDInit_DMOpenSettingsLinkAs(NSString *link, BOOL windowed, int attempt) { DMOpenSettingsLinkAs(link, windowed, attempt); }
MSBD_INTERNAL void MSBDInit_DMOpenURL(NSString *urlString, NSString *tag) { DMOpenURL(urlString, tag); }
#if DEBUG
MSBD_INTERNAL void MSBDInit_DMOrientationFeedWant(BOOL want) { DMOrientationFeedWant(want); }
#endif
MSBD_INTERNAL void MSBDInit_DMRelayoutUnattachedBars(NSString *why) { DMRelayoutUnattachedBars(why); }
MSBD_INTERNAL id MSBDInit_DMSBManager(const char *cls) { return DMSBManager(cls); }
MSBD_INTERNAL BOOL MSBDInit_DMStarting(void) { return DMStarting(); }
MSBD_INTERNAL BOOL MSBDInit_DMStockBarPending(void) { return DMStockBarPending(); }
MSBD_INTERNAL BOOL MSBDInit_DMStockBarSwitch(void) { return DMStockBarSwitch(); }
MSBD_INTERNAL void MSBDInit_DMWPTick(void) { DMWPTick(); }
MSBD_INTERNAL void MSBDInit_DMWatchLock(void) { DMWatchLock(); }
MSBD_INTERNAL NSString *MSBDInit_DMWelcomeBlocker(void) { return DMWelcomeBlocker(); }
MSBD_INTERNAL void MSBDInit_DMWelcomeDismissForLock(void) { DMWelcomeDismissForLock(); }
MSBD_INTERNAL BOOL MSBDInit_DMWelcomePref(CFStringRef key) { return DMWelcomePref(key); }
MSBD_INTERNAL void MSBDInit_DMWelcomeSetPref(CFStringRef key, CFPropertyListRef value) { DMWelcomeSetPref(key, value); }
MSBD_INTERNAL __typeof__(gBlockPointerPull) *MSBDInit_gBlockPointerPull_ref(void) { return &gBlockPointerPull; }
MSBD_INTERNAL __typeof__(gCCWindowSeen) *MSBDInit_gCCWindowSeen_ref(void) { return &gCCWindowSeen; }
MSBD_INTERNAL __typeof__(gDMCSPullAt) *MSBDInit_gDMCSPullAt_ref(void) { return &gDMCSPullAt; }
MSBD_INTERNAL __typeof__(gDMCSPullPending) *MSBDInit_gDMCSPullPending_ref(void) { return &gDMCSPullPending; }
#if DEBUG
MSBD_INTERNAL __typeof__(gDMGatedTimers) *MSBDInit_gDMGatedTimers_ref(void) { return &gDMGatedTimers; }
#endif
MSBD_INTERNAL __typeof__(gDMLocaleGen) *MSBDInit_gDMLocaleGen_ref(void) { return &gDMLocaleGen; }
MSBD_INTERNAL __typeof__(gDMOffSinceBack) *MSBDInit_gDMOffSinceBack_ref(void) { return &gDMOffSinceBack; }
MSBD_INTERNAL __typeof__(gDMScreenOff) *MSBDInit_gDMScreenOff_ref(void) { return &gDMScreenOff; }
MSBD_INTERNAL __typeof__(gDMScreenOffAt) *MSBDInit_gDMScreenOffAt_ref(void) { return &gDMScreenOffAt; }
MSBD_INTERNAL __typeof__(gDMTouchWatchArm) *MSBDInit_gDMTouchWatchArm_ref(void) { return &gDMTouchWatchArm; }
MSBD_INTERNAL __typeof__(gDMTouchWatchWhy) *MSBDInit_gDMTouchWatchWhy_ref(void) { return &gDMTouchWatchWhy; }
MSBD_INTERNAL __typeof__(gDotsAffordance) *MSBDInit_gDotsAffordance_ref(void) { return &gDotsAffordance; }
MSBD_INTERNAL __typeof__(gDotsOwnChange) *MSBDInit_gDotsOwnChange_ref(void) { return &gDotsOwnChange; }
MSBD_INTERNAL __typeof__(gDotsViews) *MSBDInit_gDotsViews_ref(void) { return &gDotsViews; }
MSBD_INTERNAL __typeof__(gHideMultitaskingDots) *MSBDInit_gHideMultitaskingDots_ref(void) { return &gHideMultitaskingDots; }
MSBD_INTERNAL __typeof__(gOwnBarUnderFloor) *MSBDInit_gOwnBarUnderFloor_ref(void) { return &gOwnBarUnderFloor; }
MSBD_INTERNAL __typeof__(gShowSeconds) *MSBDInit_gShowSeconds_ref(void) { return &gShowSeconds; }
MSBD_INTERNAL __typeof__(gShowSpotlight) *MSBDInit_gShowSpotlight_ref(void) { return &gShowSpotlight; }
MSBD_INTERNAL __typeof__(gShowWindowButtons) *MSBDInit_gShowWindowButtons_ref(void) { return &gShowWindowButtons; }
MSBD_INTERNAL __typeof__(gStockBar) *MSBDInit_gStockBar_ref(void) { return &gStockBar; }
MSBD_INTERNAL __typeof__(kBarLaidOutLockedKey) *MSBDInit_kBarLaidOutLockedKey_ref(void) { return &kBarLaidOutLockedKey; }
MSBD_INTERNAL __typeof__(kDotsWantAlphaKey) *MSBDInit_kDotsWantAlphaKey_ref(void) { return &kDotsWantAlphaKey; }
MSBD_INTERNAL __typeof__(kDotsWantHiddenKey) *MSBDInit_kDotsWantHiddenKey_ref(void) { return &kDotsWantHiddenKey; }
