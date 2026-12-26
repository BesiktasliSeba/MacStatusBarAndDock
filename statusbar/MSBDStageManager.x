// MSBDStageManager.x -- Stage Manager windowing engine module (Wave 2 M08).
#ifndef DM_LOCK_BYPASS
#define DM_LOCK_BYPASS 0
#endif
#define MSBD_STAGE_MODULE_TU 1
#if !DEBUG
#pragma clang diagnostic ignored "-Wunused-function"
#pragma clang diagnostic ignored "-Wunneeded-internal-declaration"
#pragma clang diagnostic ignored "-Wunused-variable"
#pragma clang diagnostic ignored "-Wunused-const-variable"
#endif
#import <UIKit/UIKit.h>
#import <UIKit/UIGestureRecognizerSubclass.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <stdio.h>
#import <stdarg.h>
#import <unistd.h>
#import <dlfcn.h>
#include <ptrauth.h>
#import <mach/mach.h>
#include <mach/mach_time.h>
#import <pthread.h>
#import <sys/stat.h>
#import <sys/sysctl.h>
#import <sys/time.h>
#import <notify.h>
#include <os/lock.h>
#import <CoreText/CoreText.h>
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunused-function"
// (1.9.0.0 split) kept out of line, as the one-file build (published 1.8.9.9) had them: in this file the compiler would build them
// into their one caller, and a crash in their code would then turn off the caller's switch instead of their own (tools/crashmap-rules.txt)
static void DMSMSelfCheck(void) __attribute__((noinline));   // (this module; alone here in DMSMEngineInit)
static void DMSyncWindowsForLibraryBody(void) __attribute__((noinline));   // (this module; alone here in MSBDStage_DMSyncWindowsForLibraryBody)
#import "../common/VersionGate.h"
#import "../common/WelcomeRule.h"
#import "../common/CrashGuard.h"
#import "../common/EngineBuilds.h"
#import "../common/MacPointerActive.h"
#include "../common/MacResizeCursor.h"
#import "../common/StageManagerAvailable.h"
#import "../common/StripPause.h"
#import "../common/SettingsRoot.h"
#import "../common/AlertQueue.h"
#import "../common/CCController.h"
#import "../common/ReduceMotion.h"
#import "../common/ShotMode.h"
#import "../common/OtherTweaks.h"
#import "../common/GuidedAccess.h"
#import "../common/AXText.h"
#import "../common/AppBridgeRoute.h" // (scene-action transport to active client scenes and action responses)
#import "../common/FocusLock.h"
#import "../common/MenuKeys.h"
#import "../common/FinderFolders.h"
#import "../common/HomeFolderRule.h"
#import "../common/SmoothDrag.h"
#include "../common/DisplayPrefs.h"
#include "../common/MenuBarHeight.h"
#include "../common/MenuBarSize.h"
#include "../common/PixelGrid.h"
#include "../common/BarFront.h"
#include "../common/DisplayInUse.h"
#include "../common/WindowSize.h"
#include "../common/AppWindowSize.h"
#include "../common/WindowOrder.h"
#include "../common/DockSide.h"
#include "../common/DockAutoHide.h"
#include "../common/BarAutoHide.h"
#include "../common/HookList.h"
#include "../common/Diag.h"
#include "../common/IdlePulse.h"   // (once a second by the clock, not by counting ticks: MSBDIdleEvery)
#include "../common/TapRule.h"
#include "SMWindowKey.h"
#include "SMOneFullScreen.h"   // (1.8.9.6: one full-screen window per stage, and which is the stage's -- Mac test tools/test-smonefull.sh)
#include "WindowMinSize.h"
#include "TitleBarRule.h"
#include "WindowSnap.h"
#include "FitPlan.h"
#include "SBLaunchRule.h"
#include "KeyboardDock.h"
#include "TurnPlace.h"
#import "MSBDCoreInternal.h"
#import "MSBDSystemMenus.h"
#define MSBD_DMWIFIHEADERROW_DECLARED 1
#import "MSBDCrashReporter.h"
#import "MSBDNativeWindowFinder.h"
#define MSBD_DMFINDERWINDOW_DECLARED 1
#define MSBD_DMQUICKLOOK_DECLARED 1
#define MSBD_DMFINDERITEM_DECLARED 1
#import "MSBDDesktopNotes.h"
#import "MSBDSystemUtilities.h"
#import "MSBDMacSwitcher.h"
#import "MSBDDisplayRegistry.h"
#import "MSBDDebugTriggers.h"
#import "MSBDInputRouter.h"
#pragma clang diagnostic pop
#import "MSBDStageManager.h"

#ifndef MSBD_WELCOME_PENDING
#define MSBD_WELCOME_PENDING "/var/jb/var/lib/macstatusbaranddock/welcome-pending"
#endif
#ifndef kMSBDKeyboardSMDockLevel
#define kMSBDKeyboardSMDockLevel 5.5
#endif

@interface SpringBoard : UIApplication
- (SBApplication *)_accessibilityFrontMostApplication;
- (BOOL)launchApplicationWithIdentifier:(NSString *)identifier suspended:(BOOL)suspended;
@end
@interface SBIconView : UIView
@end
@interface SBWorkspaceApplicationSceneTransitionContext : NSObject
- (long long)interfaceOrientation;
@end
@interface _UIStatusBarForegroundView : UIView
- (void)dm_layoutLogo;
@end
#if DEBUG
@interface DMBlockLink : NSObject
@property (nonatomic, copy) BOOL (^block)(void);
@property (nonatomic, strong) CADisplayLink *link;
- (void)start;
@end
#endif
#import "MSBDStageManagerInternal.h"
// (forward declarations StatusBar.x had for the code below)
// (moved here from MSBDStageManager.x's SECTION: SMEngineAPI.h)
MSBD_STAGE_MODULE_SHARED void DMSM17DiagSoon(void);   // (iPadOS 17 layout engine only: the diagnostics record for Report a Problem, StatusBar.x)
// (moved here from MSBDStageManager.x, outside its SECTION blocks)
MSBD_STAGE_MODULE_SHARED void DMSnapForgetSMFront(void);
MSBD_STAGE_MODULE_SHARED BOOL DMSMFree(void);
MSBD_STAGE_MODULE_SHARED void DMSMFullScreenActiveEnd(void);
MSBD_STAGE_MODULE_SHARED void DMSnapForgetSMFront(void);
MSBD_STAGE_MODULE_SHARED NSString *DMSMNewestKeyNow(void);


// Intra-module forward declarations
static void DMSMHookBottomInsets17(void);   // (Apple's bottom limit for a window, hooked from the first Left or Right: with the Stage Manager engine's 17 hooks)
MSBD_STAGE_MODULE_SHARED void DMSMReapplyGrabbers(UIView *card);
MSBD_STAGE_MODULE_SHARED BOOL DMSMEngine(void);
MSBD_STAGE_MODULE_SHARED BOOL DMSMStripPresentationEnd(NSString *why);   // (Recent Apps with Left-Edge Swipe: a strip a swipe brought out goes, as an app's touch has it; YES: one was out)
static BOOL DMSMStripPresented(void);                  // (Stage Manager presents a strip now: its own answer)
MSBD_STAGE_MODULE_SHARED BOOL DMSMStripHoldsBack(NSString *what, dispatch_block_t act);   // (an action SpringBoard lays out waits while a strip is still presented: YES, it waits)
static void DMSMStripTouch(UIEvent *event);
#if DEBUG
static NSString *DMSMStripStateText(void);   // (debug trigger smstripshown)
#endif
static void DMSyncWindowFade(void);
static void DMSyncWindowsForLibraryBody(void);
MSBD_STAGE_MODULE_SHARED void DMSnapForgetSMFront(void);
static void DMSMStripClearSlowEnd(void);   // (below, by DMSMStripRevealBegin: review 1.8.4.5 M1's stop for a slow end, cleared when the switch is turned on)
MSBD_STAGE_MODULE_SHARED BOOL DMSMFree(void);
static void DMSMSyncKeyboardDockLevel(void);

// ---- The status bar's classes (1.2.4, issue #5). iPadOS 15/16: SpringBoard's status bar is UIKit's (UIStatusBarWindow > UIStatusBar_Modern >
// ---- The status bar's classes (1.2.4, issue #5). iPadOS 15/16: SpringBoard's status bar is UIKit's (UIStatusBarWindow > UIStatusBar_Modern >
// ---- The status bar's classes (1.2.4, issue #5). iPadOS 15/16: SpringBoard's status bar is UIKit's (UIStatusBarWindow > UIStatusBar_Modern >
#include "SMSwitchOn.h"    // (when and how the engine switches Stage Manager on: unlocked only, Apple's first-time path only if no key says it was on; Mac test tools/test-smswitchon.sh)
// ---- Stage Manager as the engine (iPadOS 16+, 2026-09-28, branch stage-manager) ----
// Picked as "stagemanager" in Settings > Window Engine: Apple's own Stage Manager does the windowing (natively on M1/M2 iPads, through TrollPad on
// older ones). None of the third-party engines is loaded (the root helper treats it like windowing off), and for all of their code paths there is NO
// engine (DMActiveEngine() == DMEngineNone): only the Stage Manager parts below run -- Stage Manager kept on, apps opened from the Home Screen and the
// Dock added to the current stage, the traffic lights running the window's own Close / Minimize / Enter Full Screen, the stage below our status bar,
// the recent-stages strip hidden. Notes: Release/docs/stage-manager-engine.md.
NSString *DMSMFrontWindowBundle(void);   // (Stage Manager engine, defined before %ctor)
NSString *DMSMFrontWindowKey(void);      // (... the front window itself: SMWindowKey.h)
// A status bar copy inside a Stage Manager window card that fills the screen (native full screen): there it is the top bar.
MSBD_STAGE_MODULE_SHARED BOOL DMSMCardIsFullSize(UIView *card) {   // (a window card as big as the screen: a full-screen app)
    if (!card || !card.window) return NO;
    CGSize scr = card.window.bounds.size, c = card.bounds.size;
    CGFloat longSide = MAX(scr.width, scr.height), shortSide = MIN(scr.width, scr.height);
    return MAX(c.width, c.height) >= longSide - 2.0 && MIN(c.width, c.height) >= shortSide - 2.0;
}
// A status bar copy inside a window card is the menu bar only in the TOP full-screen card: a full-screen app behind another one (both in the stage)
// kept its copy visible, and the clock balancing gave the time to that hidden copy -- the menu bar on screen had no clock.
MSBD_STAGE_MODULE_SHARED BOOL DMSMInFullScreenCard(UIView *v) {
    Class cc = objc_getClass("SBFluidSwitcherItemContainer");
    UIView *card = v;
    while (card && !(cc && [card isKindOfClass:cc])) card = card.superview;
    if (!DMSMCardIsFullSize(card)) return NO;
    NSArray *sibs = card.superview.subviews;
    NSUInteger i = [sibs indexOfObjectIdenticalTo:card];
    for (NSUInteger j = i + 1; i != NSNotFound && j < sibs.count; j++) {
        UIView *o = sibs[j];
        if (cc && [o isKindOfClass:cc] && !o.hidden && o.alpha > 0.01 && DMSMCardIsFullSize(o)) return NO;
    }
    return YES;
}
// One menu bar per screen. The screen's own -- SpringBoard's status bar window -- as SpringBoard wants it now (model values, not a fade in flight):
// iPadOS 16 fades it out over a window in native full screen, and that card's status bar strip becomes the top bar (our menu bar, with the lights).
// iPadOS 17 leaves it on over our full screen inside a shared stage (round 2 of the port: both bars at full opacity, the strip's battery, search
// and percentage showing through the main bar's translucent background some 50 pt off). So a full-screen card's strip is the menu bar only while
// the screen's own bar is faded out; otherwise it is hidden, as every other card's strip is.
// Every copy in a window counts, ours or not yet (gAllBarCopies: a new main bar copy after a respring, or the pool's copy handed over at an unlock,
// is held -- its alpha forced to 0 by us -- before it becomes ours; looking at our dressed copies only, the strip took the bar during that moment,
// logic test F1). A held copy is judged by the opacity iOS asked for, kept aside while we hold it. iPadOS 17's bar classes only (F6): 15/16's bar
// window is UIStatusBarWindow, where this was never asked by name anyway.
MSBD_STAGE_MODULE_SHARED UIView *DMSMMainBarOn(UIScreen *scr, UIView *strip) {   // (that copy of the screen's own bar, while it shows; nil on 15 and 16)
    if (!DMSBUseSTUI()) return nil;
    for (UIView *fg in gAllBarCopies.allObjects) {
        UIWindow *w = fg.window;
        if (fg == strip || !w || w.hidden || w.screen != scr || fg.bounds.size.width <= 300.0 || ![NSStringFromClass([w class]) isEqualToString:@"SBStatusBarWindow"]) continue;
        CGFloat own = fg.alpha;
        if ([objc_getAssociatedObject(fg, kHoldKey) boolValue]) { NSNumber *want = objc_getAssociatedObject(fg, kHoldWantAlphaKey); own = want ? want.doubleValue : 1.0; }
        BOOL shown = !fg.hidden && own >= 0.01;
        for (UIView *x = fg.superview; x && shown; x = x.superview) if (x.hidden || x.alpha < 0.01) shown = NO;
        if (shown) return fg;
    }
    return nil;
}
static BOOL DMSMMainBarShown(UIView *strip) { return DMSMMainBarOn(strip.window.screen, strip) != nil; }
// The screen's own bar changed whose it is (became ours, or was released): every full-screen card's strip decides again now, not at its next
// unrelated layout (F1: after a respring nothing asked again until the front window changed). Stage Manager engine, iPadOS 17's bar only.
static void DMSMMainBarChanged(UIView *fg) {
    if (!DMSBUseSTUI() || !DMSMEngine() || ![NSStringFromClass([fg.window class]) isEqualToString:@"SBStatusBarWindow"]) return;
    dispatch_async(dispatch_get_main_queue(), ^{ DMSMRefreshBars(); });
}
MSBD_STAGE_MODULE_SHARED BOOL DMSMStripIsMenuBar(UIView *strip) { return DMSMInFullScreenCard(strip) && !DMSMMainBarShown(strip); }
// A window card's strip that is not the top bar: held hidden (our layout, the alpha hook), and nothing of ours is on it then -- our background
// hides with it, so our black text ends too (DMApplyBarItemColor): the strip keeps iPadOS's colour for its app, which the screen's own bar reads
// over that window (DMBarWindowTextOn). (1.8.7.6 FULLBAR round 1: our black stayed on a strip that stopped being the top bar, and with Background
// Off the screen's bar over it found no text of the window's: iPadOS's white on Settings' white.)
static BOOL DMSMStripHidden(UIView *strip) {
    return DMSMEngine() && [NSStringFromClass([strip.window class]) isEqualToString:@"SBMainSwitcherWindow"] && !DMSMStripIsMenuBar(strip);
}
#if DEBUG
// (debug test, the 1.5.2 top-bar item: a bar refresh at a chosen moment -- the file holds how many ms after the moment named; one refresh)
MSBD_STAGE_MODULE_SHARED void DMSMTestBarRefreshSoon(const char *flag, NSString *moment) {
    if (!DMTestFlag(flag)) return;
    double ms = [[NSString stringWithContentsOfFile:@(flag) encoding:NSUTF8StringEncoding error:nil] doubleValue];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(MAX(0.0, ms) * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{
        DMLog([NSString stringWithFormat:@"[smstrips] test refresh %.0f ms after %@", ms, moment]);
        DMSMRefreshBars();
    });
}
#endif
void DMSMFlattenStages(NSString *why);
// (only once no third-party engine is loaded in this SpringBoard: right after the pick, before the respring that unloads it, the old engine still
// runs -- the two window systems must never run together)
static BOOL DMSMThirdPartyLoaded(void) {
    static CFTimeInterval at = -100; static BOOL loaded = NO;
    if (CACurrentMediaTime() - at < 5.0) return loaded;
    at = CACurrentMediaTime(); loaded = NO;
    for (uint32_t i = 0; i < _dyld_image_count() && !loaded; i++) {
        const char *n = _dyld_get_image_name(i);
        if (n && (strstr(n, "/Aerial.dylib") || strstr(n, "/Zetsu.dylib") || strstr(n, "/MilkyWay4.dylib"))) loaded = YES;
    }
    return loaded;
}
// Picked, possible here and verified -- whether Stage Manager is on right now aside (the watcher switches it on for the engine: DMSMEnginePicked).
static BOOL DMSMPickUsable(void);
static BOOL DMSMEnginePicked(void) { return DMSMPickUsable() && !DMSMThirdPartyLoaded(); }
// Stage Manager is the pick and can be the engine here, but a third-party engine loaded in this SpringBoard anyway (an engine update or a newly
// installed engine that Choicy / iCleaner Pro did not keep out yet): it stands in for this one start -- the root helper switches it off now and the
// user is asked to respring (DMCheckEngineWarnings, gEngineAskSMBack). Its windows are not the user's windows of that engine.
static BOOL DMSMStandInRun(void) { return DMSMPickUsable() && DMSMThirdPartyLoaded(); }
static BOOL DMSMPickUsable(void) {
    static int ios16 = -1;
    if (ios16 < 0) {
        ios16 = [NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 16 && objc_getClass("SBSwitcherChamoisSettings") != nil;
        // (and Stage Manager can really run here: a model that has it, or TrollPad installed -- logic test F6: with TrollPad removed, Stage
        //  Manager stayed "the engine", no engine of ours loaded and nothing had windows; then it counts as not picked. The same file test as
        //  Settings and the root helper (common/StageManagerAvailable.h): whether TrollPad is LOADED can't be asked this early -- it loads after
        //  us, and the first try cached "no" on the iPad 2, 29 Sep 07:22)
        if (ios16 && !MSBDStageManagerAvailable()) {
            ios16 = 0;
            if ([gEnginePref isEqualToString:@"stagemanager"]) DMLog(@"[smengine] Stage Manager is picked but can't run on this iPad (no Stage Manager, no TrollPad): not the engine");
        }
    }
    // (gSMCheckOK: every private class, method and signature the engine uses was found as expected at start, and its hooks went in -- DMSMSelfCheck.
    //  Otherwise it is not the engine: the default engine runs, and Stage Manager is not switched on for it)
    return ios16 && gSMCheckOK && [gEnginePref isEqualToString:@"stagemanager"] && DMWindowingEnabled();
}
// The engine acts only while Stage Manager is really on (review: DMSMEngine never looked): before it is switched on for the engine -- the first
// seconds after the pick, Apple's introduction on a first switch-on -- or while the user turned it off (switched back on within 0.4 s), apps
// launch the normal way and none of the engine's hooks rewrites anything in a switcher that is not Stage Manager's.
static int gSMOnNow = -1;   // (Stage Manager on: the watcher's reading, every 0.4 s; -1 = not read yet)
static BOOL DMSMStageManagerOnNow(void);
MSBD_STAGE_MODULE_SHARED BOOL DMSMEngine(void) {
    return DMSMEnginePicked() && DMSMStageManagerOnNow();
}
// ---- Stage Manager is held off while one of our window engines is on ------------------------------------------------------------------------
// iPadOS 16's own Stage Manager (on the iPads that have it, and on older ones through TrollPad, which switches Apple's feature on and keeps its
// setting under its own key) is a second window system: with one of ours running they fight over the same apps. SpringBoard's own switcher
// setting (SBAppSwitcherDefaults chamoisWindowingEnabled -- what Settings and the Control Center button change; TrollPad maps it to its own
// key) is kept off. If it gets switched on (Settings, Control Center) while our engine runs, it is switched off again at once and the user's
// wish is remembered: it goes back on when windowing is switched off, or Mac Status Bar is switched off or removed (here, on the root helper's off
// marker, and in sshtoggled GiveBackStageManager). TrollPad itself stays loaded (its external
// display support is independent of Stage Manager). iOS 15 has no such setting: nothing happens there.
static id DMSwitcherDefaults(void) {
    Class c = objc_getClass("SBDefaults");
    SEL local = NSSelectorFromString(@"localDefaults"), sw = NSSelectorFromString(@"appSwitcherDefaults");
    id d = [c respondsToSelector:local] ? ((id (*)(id, SEL))objc_msgSend)(c, local) : nil;
    return [d respondsToSelector:sw] ? ((id (*)(id, SEL))objc_msgSend)(d, sw) : nil;
}
// The stored com.apple.springboard key that says Stage Manager was on here (SMSwitchOn.h), read directly: TrollPad maps SpringBoard's own
// NSUserDefaults reads of SBChamois* keys to its TPSBChamois* copies, CFPreferences it leaves alone. nil: no key says so.
static NSString *DMSMStoredEverKey(void) {
    CFStringRef sb = CFSTR("com.apple.springboard");
    CFPreferencesAppSynchronize(sb);
    NSMutableDictionary *stored = [NSMutableDictionary dictionary];
    for (NSString *k in DMSMEverKeys()) {
        CFPropertyListRef v = CFPreferencesCopyAppValue((__bridge CFStringRef)k, sb);
        if (v) { stored[k] = (__bridge id)v; CFRelease(v); }
    }
    return DMSMEverKeyIn(stored);
}
// ---- Stage Manager consent (1.5.1, Havoc rule 2.5; the rules and the steps: SMSwitchOn.h) ---------------------------------------------------------
// smConsentOn: switching it on as the engine. smHoldConsent: keeping it off while another engine runs. DMSMConsent values; absent = unasked.
#define kDMSMConsentOnKey   CFSTR("smConsentOn")
#define kDMSMHoldConsentKey CFSTR("smHoldConsent")
static int DMSMConsentRead(CFStringRef key) {   // (Settings' Turn On Stage Manager writes it and posts prefsChanged; DMLoadPrefs synchronizes the domain then)
    CFPropertyListRef v = CFPreferencesCopyValue(key, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    int c = DMSMConsentFrom((__bridge id)v);
    if (v) CFRelease(v);
    return c;
}
static void DMSMConsentWrite(CFStringRef key, int c, NSString *why) {
    if (DMSMConsentRead(key) == c) return;
    CFPreferencesSetValue(key, (__bridge CFNumberRef)@(c), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    notify_post("com.besiktasliseba.macstatusbar.smconsent");   // (an open Settings page shows the new state)
    DMLog([NSString stringWithFormat:@"[smconsent] %@ = %d (%@)", (__bridge NSString *)key, c, why]);
}
// Whether Stage Manager is on, for Settings (it shows the engine's "Stage Manager is off" note and its Turn On Stage Manager button from it):
// 1 on, 2 off; 0 not known. The token is kept, so the state lives as long as SpringBoard.
static void DMSMPublishOn(BOOL on) {
    static int token = 0;
    if (!token && notify_register_check("com.besiktasliseba.macstatusbar.smon", &token) != NOTIFY_STATUS_OK) token = 0;
    if (!token) return;
    uint64_t want = on ? 1 : 2, cur = 0;
    notify_get_state(token, &cur);
    if (cur != want) { notify_set_state(token, want); notify_post("com.besiktasliseba.macstatusbar.smon"); }
}
// The two questions, each asked once (until answered), one of our alerts at a time and never over the Lock Screen or the Cover Sheet (AlertQueue.h).
static UIWindow *gSMConsentWindow;
static void DMSMAsk(BOOL turnOn, NSString *engine) {
    if (gSMConsentWindow || MSBDAlertBusy(nil) || MSBDAlertLockedOrCovered()) return;
    UIWindow *w = MSBDMakeAlertWindow(UIWindowLevelAlert + 10.0); DMSnapInvalidate();
    gSMConsentWindow = w;
    NSString *msg = turnOn ? @"MacStatusBar&Dock would like to turn on Stage Manager to show apps as Mac windows. You can change this later in Window Engine."
                           : [NSString stringWithFormat:@"MacStatusBar&Dock would like to turn off Stage Manager while %@ shows apps as Mac windows. It comes back on when you turn off windowing. You can change this later in Window Engine.", engine ?: @"the window engine"];
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Stage Manager" message:msg preferredStyle:UIAlertControllerStyleAlert];
    CFStringRef key = turnOn ? kDMSMConsentOnKey : kDMSMHoldConsentKey;
    [a addAction:[UIAlertAction actionWithTitle:@"Not Now" style:UIAlertActionStyleCancel handler:^(UIAlertAction *act) {
        DMSMConsentWrite(key, DMSMConsentNo, @"Not Now");
        if (gSMConsentWindow == w) { w.hidden = YES; gSMConsentWindow = nil; }
    }]];
    [a addAction:[UIAlertAction actionWithTitle:turnOn ? @"Turn On" : @"Turn Off" style:UIAlertActionStyleDefault handler:^(UIAlertAction *act) {
        DMSMConsentWrite(key, DMSMConsentYes, turnOn ? @"Turn On" : @"Turn Off");
        if (gSMConsentWindow == w) { w.hidden = YES; gSMConsentWindow = nil; }
    }]];
    [w.rootViewController presentViewController:a animated:YES completion:nil];
    MSBDAlertCloseOnLock(w, ^{   // (put away for the Lock Screen: not an answer -- asked again after the unlock)
        if (gSMConsentWindow == w) gSMConsentWindow = nil;
        DMLog(@"[smconsent] question put away for the Lock Screen (asked again after the unlock)");
    });
    DM_FEATURE_MARK("sm-consent-question");
    DMLog([NSString stringWithFormat:@"[smconsent] asked: %@", turnOn ? @"turn Stage Manager on for the engine" : [NSString stringWithFormat:@"keep Stage Manager off while %@ runs", engine]]);
}
static BOOL DMSMStageManagerOnNow(void) {
    if (gSMOnNow < 0) {   // (not read yet: asked now; SpringBoard's defaults not there yet this early -- asked again next time, not cached as off)
        id sd = DMSwitcherDefaults();
        SEL get = NSSelectorFromString(@"chamoisWindowingEnabled");
        if (![sd respondsToSelector:get]) return NO;
        gSMOnNow = ((BOOL (*)(id, SEL))objc_msgSend)(sd, get) ? 1 : 0;
    }
    return gSMOnNow == 1;
}
// SpringBoard's own test in its Stage Manager switch handler (-[SBFluidSwitcherViewController _chamoisWindowingUIEnabledDefaultChangeHandler], 16.7.7):
// the iPad switcher's layout state is "application" (unlockedEnvironmentMode 3) -- only then does a switch make a transition. 1 yes, 0 no, -1 not
// readable (the caller asks SpringBoard's front app instead).
static int DMSMSwitcherShowsApp(void) {
    @try {
        id coord = DMSMCoordinator();
        UIWindowScene *scene = MSBDMainWindowScene();
        SEL forScene = NSSelectorFromString(@"switcherControllerForWindowScene:");
        id sc = scene && [coord respondsToSelector:forScene] ? ((id (*)(id, SEL, id))objc_msgSend)(coord, forScene, scene) : DMCall(coord, @"_activeDisplaySwitcherController");
        id state = DMCall(DMCall(DMCall(sc, @"contentViewController"), @"layoutContext"), @"layoutState");
        SEL m = NSSelectorFromString(@"unlockedEnvironmentMode");
        if (state && DMSMSigOK(state, m, DMSMSigTime(), "unlockedEnvironmentMode")) return ((long long (*)(id, SEL))objc_msgSend)(state, m) == 3 ? 1 : 0;
    } @catch (NSException *e) {}
    return -1;
}
static void DMSMInstallOffWait(void);   // (SpringBoard's Stage Manager switch waits while windows would be dropped: below, after the hooks' declarations)
static void DMSMRunWaitingOff(void);
void DMInitStageManagerButtonHook(void);
// The picked engine's library is loaded in SpringBoard but runs on its own -- an untested build (picked with "Runs on Its Own"), or Aerial not
// activated yet: none of our window features, but it IS this SpringBoard's window engine (only the picked engine loads: the helper sets Choicy).
// Stage Manager is kept off for it as for our own engines: with Aerial 5.1 picked before it was tested, Stage Manager came back on "as the user had
// it" ten seconds after the start and both engines ran at once -- every app opened as a Stage Manager window next to Aerial (iPad 2, 16.7.7 +
// TrollPad, 1.5.0~rc4, 24 Oct 2026).
static BOOL DMPlainEngineLoaded(void) { return DMWindowingEnabled() && DMActiveEngine() == DMEngineNone && DMSMThirdPartyLoaded(); }
// Apple's first-time path (SMSwitchOn.h): when we took it in this SpringBoard, and whether its introduction was seen on screen since (logic test W1:
// a no only when it was seen and closed with Stage Manager still off). File-static, so Settings' Turn On Stage Manager can start over (W2).
static CFTimeInterval gSMEverAskedAt = 0;
static BOOL gSMIntroSeen = NO;
// Apple's Stage Manager introduction on screen. It is not SpringBoard's own view: the SpringBoardEducation app (com.apple.SpringBoardEducation, with
// its ChamoisTutorial) draws it, shown by SpringBoard as a remote transient overlay -- on 17.5.1 an SBTransientOverlayWindow whose
// SBRemoteTransientOverlayViewController holds an SBRemoteTransientOverlayHostViewController, a _UIRemoteViewController whose service is that app
// (a check for SpringBoard classes from SpringBoardEducation found nothing there, 25 Oct). So: any visible window holding a remote view controller
// of that service -- the root view controller, what it presents, or a child a few levels down -- whatever the classes around it are called.
static NSString *DMSMRemoteService(UIViewController *vc) {   // (a remote view controller's service bundle identifier; nil for any other)
    static Class remote; static SEL sel;
    if (!sel) { remote = objc_getClass("_UIRemoteViewController"); sel = NSSelectorFromString(@"serviceBundleIdentifier"); }
    if (!remote || ![vc isKindOfClass:remote] || ![vc respondsToSelector:sel]) return nil;
    id b = ((id (*)(id, SEL))objc_msgSend)(vc, sel);
    return [b isKindOfClass:[NSString class]] ? b : nil;
}
static BOOL DMSMIntroVC(UIViewController *vc, int depth) {
    for (; vc && depth < 8; vc = vc.presentedViewController, depth++) {
        if ([DMSMRemoteService(vc) containsString:@"SpringBoardEducation"]) return YES;
        for (UIViewController *c in vc.childViewControllers) if (DMSMIntroVC(c, depth + 1)) return YES;
    }
    return NO;
}
static BOOL DMSMIntroShown(void) {
    for (UIWindow *w in DMAllWindows()) if (!w.hidden && w.alpha >= 0.01 && DMSMIntroVC(w.rootViewController, 0)) return YES;
    return NO;
}
// The check can see the introduction here at all: the remote view controller class and its service identifier (an object) are there. Not there
// (another iPadOS built differently): never "not seen", the rule from before the check -- still off 45 s later is a no, never a blind write (N3).
static BOOL DMSMIntroSeeable(void) {
    static int ok = -1;
    if (ok < 0) {
        Class remote = objc_getClass("_UIRemoteViewController");
        Method m = remote ? class_getInstanceMethod(remote, NSSelectorFromString(@"serviceBundleIdentifier")) : NULL;
        const char *enc = m ? method_getTypeEncoding(m) : NULL;
        ok = enc && enc[0] == '@' && method_getNumberOfArguments(m) == 2;
        if (!ok) DMLog(@"[smengine] Apple's Stage Manager introduction can't be seen on this iPadOS: still off 45 s after its first-time path counts as declined");
    }
    return ok;
}
#if DEBUG
static const char *DMSMImageOf(id o) {   // (debug: the last path component of the image a class comes from)
    const char *img = o ? class_getImageName(object_getClass(o)) : NULL;
    const char *slash = img ? strrchr(img, '/') : NULL;
    return slash ? slash + 1 : img ?: "?";
}
static void DMSMIntroDiag(void) {   // (debug: what is on screen during the first-time wait -- each window, its view controllers and their images)
    NSMutableString *out = [NSMutableString stringWithString:@"[smengine] first-time wait, windows:"];
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || w.alpha < 0.01) continue;
        [out appendFormat:@"\n  %@ (%s) level %.0f", NSStringFromClass([w class]), DMSMImageOf(w), w.windowLevel];
        for (UIViewController *vc = w.rootViewController; vc; vc = vc.presentedViewController) {
            [out appendFormat:@" > %@ (%s)%@", NSStringFromClass([vc class]), DMSMImageOf(vc), DMSMRemoteService(vc) ? [NSString stringWithFormat:@" service %@", DMSMRemoteService(vc)] : @""];
            for (UIViewController *c in vc.childViewControllers)
                [out appendFormat:@" [%@ (%s)%@]", NSStringFromClass([c class]), DMSMImageOf(c), DMSMRemoteService(c) ? [NSString stringWithFormat:@" service %@", DMSMRemoteService(c)] : @""];
        }
    }
    DMLog(out);
}
#endif
static void DMStageManagerWatch(void) {
    static CFTimeInterval last = 0, notSince = 0;
    {   // Settings' Turn On Stage Manager (MSBRootListController): a yes given now -- a wait for Apple's introduction starts over, so a tap made while
        // it ran (the introduction just declined) is not read as part of that no (logic test W2)
        static int turnOnToken = 0;
        if (!turnOnToken) notify_register_dispatch("com.besiktasliseba.macstatusbar.smturnon", &turnOnToken, dispatch_get_main_queue(), ^(int t) {
            CFPreferencesAppSynchronize(MSB_DOMAIN);
            if (gSMEverAskedAt) DMLog(@"[smengine] Turn On Stage Manager in Settings: the wait for Apple's introduction is over, switched on as the engine");
            gSMEverAskedAt = 0; gSMIntroSeen = NO;
        });
    }
    CFTimeInterval now = CACurrentMediaTime();
    if (now - last < 0.4) return;
    last = now;
    DMInitStageManagerButtonHook();
    DMSMInstallOffWait();
    DMSMRunWaitingOff();
    if (DMTestFlag("/tmp/msb-nosmguard")) return;   // (test: Stage Manager together with our engine, the guard down; debug builds only)
    id sd = DMSwitcherDefaults();
    SEL get = NSSelectorFromString(@"chamoisWindowingEnabled"), set = NSSelectorFromString(@"setChamoisWindowingEnabled:");
    if (![sd respondsToSelector:get] || ![sd respondsToSelector:set]) return;
    BOOL on = ((BOOL (*)(id, SEL))objc_msgSend)(sd, get);
    if (gSMOnNow != (int)on) { gSMOnNow = on; DMLog([NSString stringWithFormat:@"[stagemgr] Stage Manager is %@", on ? @"on" : @"off"]); DMSM17DiagSoon(); }   // (iPadOS 17 diagnostics: the engine's state)
    DMSMPublishOn(on);
    BOOL off = access("/var/jb/var/lib/sshtoggled-engines/msb-off-restored", F_OK) == 0   // (switched off or being removed: given back now, no 10 s wait)
            || access("/var/jb/Library/MobileSubstrate/DynamicLibraries/MacStatusBar.dylib", F_OK) != 0;   // (removed: the postrm deletes that marker, so
                                                      //  the loader's absence says it, as in the engine holds -- the helper's give-back is never undone)
    if (DMSMEnginePicked() && !off) {   // (Stage Manager IS the engine: kept on; turning it off in Control Center / Settings is undone like the hold below.
                                        //  Switched off or removed: not the engine any more -- the give-back below; it was undone here until 1.3.4)
        notSince = 0;
        if (on) {
            gSMEverAskedAt = 0; gSMIntroSeen = NO;   // (Apple's first-time path is over: on)
            DMSMNoteOwnStageUI();   // (its UI is ours for this SpringBoard: SpringBoard's own switch-off of it waits for a safe moment, SMEngineAPI.h)
            // (on: the user's from now on -- an iPad where it already was on is never asked; after a yes, done; after a no, the user turned it on)
            int c = DMSMConsentRead(kDMSMConsentOnKey);
            if (c != DMSMConsentDone) DMSMConsentWrite(kDMSMConsentOnKey, DMSMConsentDone, c == DMSMConsentYes ? @"switched on after the yes" : c == DMSMConsentNo ? @"switched on by the user" : @"already on: not asked");
            // (and a kept "the user had it on" -- stageManagerUserOn, from a hold for another engine -- is satisfied now: cleared, so the user's next
            //  switch-off is their no, never taken for giving back that old "on"; it stayed when Stage Manager came on another way than the give-back,
            //  e.g. Control Center in SpringBoard's first seconds -- 1.5.1 re-check N2)
            CFPropertyListRef userOn = CFPreferencesCopyValue(CFSTR("stageManagerUserOn"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            if (userOn) {
                CFRelease(userOn);
                CFPreferencesSetValue(CFSTR("stageManagerUserOn"), NULL, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
                CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
                DMLog(@"[smengine] Stage Manager is on as the engine: the kept \"the user had it on\" is satisfied, cleared");
            }
        }
        // (switched on only once SpringBoard is well up -- never in its first seconds, the review's likeliest Safe Mode cause on a first install --
        //  and only after the self-check passed, which DMSMEnginePicked() includes; and only on an unlocked screen with no Cover Sheet: SMSwitchOn.h)
        if (!on) {
            // (the way Control Center's own Stage Manager button does it -- decoded on 16.7.7: -[SBContinuousExposeModuleController
            //  setContinuousExposeEnabled:YES] writes SBChamoisWindowingEnabled only once Stage Manager was EVER on; the very first time it writes
            //  SBChamoisWindowingEverEnabled instead, and SpringBoard (-[SBMainSwitcherControllerCoordinator
            //  _chamoisWindowingUIEverEnabledDefaultChangeHandler]) closes Control Center and shows Apple's Stage Manager introduction
            //  (SpringBoardEducation), whose Continue switches it on. We do the same: a first switch-on by us never skips Apple's first-time
            //  path (review (A) option 1: a first install on an iPad that never had Stage Manager on). If it has not come on 45 s later -- the
            //  introduction declined or not there -- that is a no (1.5.1, consent: nothing is written; until 1.5.0 the setting was written then).
            //  All of it only after the user's yes to our own question (SMSwitchOn.h, Consent). "Never on" means no key says it was: with
            //  TrollPad loaded SpringBoard reads TrollPad's copies of the keys, so Apple's own ones are read too (SMSwitchOn.h, A12Z 18.5).)
            SEL everGet = NSSelectorFromString(@"chamoisEverEnabled"), everSet = NSSelectorFromString(@"setChamoisEverEnabled:");
            BOOL unlocked = DMScreenOnAndUnlocked() && !DMCoverSheetShown();
            int everSB = [sd respondsToSelector:everGet] && [sd respondsToSelector:everSet] ? (((BOOL (*)(id, SEL))objc_msgSend)(sd, everGet) ? 1 : 0) : -1;
            int consent = DMSMConsentRead(kDMSMConsentOnKey);
            CFPropertyListRef userOnRef = CFPreferencesCopyValue(CFSTR("stageManagerUserOn"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            BOOL userOnSaved = userOnRef != NULL; if (userOnRef) CFRelease(userOnRef);   // (the user's own "on", held off while another engine ran)
            int intro = 0;   // (Apple's introduction since the first-time path: 0 not seen, 2 on screen, 1 seen and gone, -1 can't be seen here)
            if (gSMEverAskedAt) {
                if (!DMSMIntroSeeable()) intro = -1;
                else {
                    BOOL up = DMSMIntroShown();
                    if (up && !gSMIntroSeen) { gSMIntroSeen = YES; DMLog(@"[smengine] Apple's Stage Manager introduction is on screen"); }
                    intro = up ? 2 : gSMIntroSeen ? 1 : 0;
                }
#if DEBUG
                static int diags = 0;   // (what is on screen, also where the check can't see: for the device checks of other iPadOS versions)
                if (diags < 3 && now - gSMEverAskedAt > 3.0 * (diags + 1)) { diags++; DMSMIntroDiag(); }
#endif
            }
            NSString *everKey = everSB == 0 && !gSMEverAskedAt && unlocked && DMProcessAge() >= 12.0 && consent == DMSMConsentYes && !userOnSaved ? DMSMStoredEverKey() : nil;   // (read only when it decides something)
            DMSMOnStep step = DMSMSwitchOnStep(NO, consent, DMProcessAge(), unlocked, everSB, everKey, gSMEverAskedAt ? now - gSMEverAskedAt : -1.0, intro, userOnSaved);
            static BOOL lockWaitLogged = NO, leftOffLogged = NO;
            if (step == DMSMOnWait) {
                if (!unlocked && DMProcessAge() >= 12.0 && !lockWaitLogged) { lockWaitLogged = YES; DMLog(@"[smengine] Stage Manager goes on for the engine once the iPad is unlocked (not on the Lock Screen or under the Cover Sheet)"); }
                return;
            }
            if (step == DMSMOnGiveBack) {   // (the user had it on; another engine of ours held it off: theirs again, no question -- logic test B2)
                ((void (*)(id, SEL, BOOL))objc_msgSend)(sd, set, YES);
                gSMOnNow = ((BOOL (*)(id, SEL))objc_msgSend)(sd, get) ? 1 : 0;
                CFPreferencesSetValue(CFSTR("stageManagerUserOn"), NULL, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
                CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
                if (gSMOnNow != 1) DMSMConsentWrite(kDMSMConsentOnKey, DMSMConsentYes, @"the user's own on, given back, reads back off: switched on as the engine");
                DMLog([NSString stringWithFormat:@"[smengine] Stage Manager is the window engine: back on, as the user had it before another engine held it off (now %d)", gSMOnNow]);
                return;
            }
            if (step == DMSMOnAsk) { DMSMAsk(YES, nil); return; }   // (our one-time question; until it is answered nothing is switched on)
            // ("on for the engine" goes with the no: it was noted before Apple's introduction was answered, and a Stage Manager the user switched on later
            //  was switched off with the engine or at a removal, as if it had been ours, 708)
            if (step == DMSMOnDeclined || step == DMSMOnUserOff) {
                CFPreferencesSetValue(CFSTR("stageManagerOnForEngine"), NULL, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
                CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            }
            if (step == DMSMOnDeclined) { gSMEverAskedAt = 0; gSMIntroSeen = NO; DMSMConsentWrite(kDMSMConsentOnKey, DMSMConsentNo, @"Apple's introduction declined"); return; }
            if (step == DMSMOnUserOff) { DMSMConsentWrite(kDMSMConsentOnKey, DMSMConsentNo, @"switched off by the user"); return; }
            if (step == DMSMOnLeftOff) {
                if (!leftOffLogged) { leftOffLogged = YES; DMLog(@"[smengine] Stage Manager is the engine but off, as the user chose: nothing written (Settings > Windows & Multitasking shows how to turn it on)"); }
                return;
            }
            leftOffLogged = NO;
            if (step == DMSMOnFirstTime) {
                gSMEverAskedAt = now; gSMIntroSeen = NO;
                ((void (*)(id, SEL, BOOL))objc_msgSend)(sd, everSet, YES);
                CFPreferencesSetValue(CFSTR("stageManagerOnForEngine"), kCFBooleanTrue, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);   // (on for the engine, as below)
                CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
                DMSMNoteOwnStageUI();
                DM_FEATURE_MARK("sm-first-time-unlocked");
                DMLog(@"[smengine] Stage Manager was never on here: Apple's first-time path (its introduction; Continue switches it on)");
                return;
            }
            if (gSMEverAskedAt) {   // (the first-time path was taken but SpringBoard never showed its introduction: the yes stands, written -- W1)
                DMLog(@"[smengine] Apple's Stage Manager introduction did not appear: switched on directly, after the user's yes");
                gSMEverAskedAt = 0;
            }
            if (everKey) {   // (once: SpringBoard's own reading said never, a stored key says it was on -- no introduction again)
                static BOOL everLogged = NO;
                if (!everLogged) { everLogged = YES; DMLog([NSString stringWithFormat:@"[smengine] Stage Manager was on here before (%@ is set; SpringBoard reads %@): switched on directly, without Apple's introduction", everKey, MSBDStageManagerTrollPad() ? @"TrollPad's copy of the key, which is empty" : @"no ever-enabled mark"]); }
            }
            // (a setting that does not stay on -- iPadOS 16.0 keeps Stage Manager off where Apple's feature flag says so -- is written again after a
            //  pause that grows to a minute, not every 0.4 s; 1.3.4 logic test)
            static int notStaying = 0; static CFTimeInterval retryAt = 0;
            if (now < retryAt) return;
            ((void (*)(id, SEL, BOOL))objc_msgSend)(sd, set, YES);
            gSMOnNow = ((BOOL (*)(id, SEL))objc_msgSend)(sd, get) ? 1 : 0;
            if (gSMOnNow != 1) {
                notStaying++;
                retryAt = now + MIN(60.0, 2.0 * notStaying);
                if (notStaying == 3) {
                    DMLog(@"[smengine] Stage Manager does not stay on here: tried again less often now (recorded with the Stage Manager check)");
                    DMSMRecordRuntimeFailure(@"Stage Manager does not stay on (setting written, read back off)");
                }
            } else notStaying = 0;
            // (switched on BY US -- or written, if it did not stay: remembered, so it goes back off when the engine changes, windowing goes off, or we're
            //  switched off/removed -- logic test F5: the hold below took our own "on" for the user's wish and brought Stage Manager back after the engine)
            CFPreferencesSetValue(CFSTR("stageManagerOnForEngine"), kCFBooleanTrue, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            DMSMNoteOwnStageUI();
            if (gSMOnNow == 1) DMLog(@"[smengine] Stage Manager is the window engine: switched on");
            else if (notStaying < 3) DMLog([NSString stringWithFormat:@"[smengine] Stage Manager is the window engine: switched on, but it reads back off (try %d)", notStaying]);
        }
        // the menu bar follows the front window: laid out again when another window of the stage comes to the front
        DMSMLimitTick();   // (more than four windows per desktop: ours still answers Apple's limit -- TrollPad loads after us, SMLimit.h)
        DMDockAutoHideSMTick(on);   // (Automatically Hide and Show the Dock: Stage Manager's own Dock tick kept matching it)
        DMSMFitTick(NO);   // (Fit to Window: re-tiles only when the set of windows changed)
        static NSString *lastFront = nil;
        NSString *front = DMSMFrontWindowKey();   // (the window: another window of the same app coming forward changes the lights too, M-2)
        if (!(front == lastFront || [front isEqualToString:lastFront])) {
            lastFront = front;
            for (UIView *fg in gCopies.allObjects) if (fg.window && !fg.window.hidden) [fg setNeedsLayout];
            DMSMRefreshBars();
        }
        return;
    }
    {   // Stage Manager was on only because it was our engine: back off (whatever comes next), and never taken for the user's wish
        CFPropertyListRef mine = CFPreferencesCopyValue(CFSTR("stageManagerOnForEngine"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (mine) {
            CFRelease(mine);
            DMSMNoteOwnStageUI();   // (on only for the engine: its UI stays ours after the key goes -- SpringBoard's own switch may still be on its way)
            if (!notSince && !off) notSince = now;
            // (only where SpringBoard's own switch-off makes no transition that drops windows -- SMEngineAPI.h, DMSMEngineOffStep: with three windows in
            //  front it aborted SpringBoard, iPad 2 4 Oct 11:58 -- and the multi-window stages cut back first)
            int shows = DMSMSwitcherShowsApp();
            BOOL appInFront = shows >= 0 ? shows == 1 : DMFrontApp() != nil;
            NSUInteger frontWindows = appInFront ? DMSMStageItemsMap(DMSMFrontStage()).count : 0;
            int step = DMSMEngineOffStep(notSince ? now - notSince : -1, off, on, appInFront, frontWindows);
            static BOOL waitLogged = NO;
            if (step == DMSMOffWait) {
                if (on && appInFront && frontWindows > 1 && (off || now - notSince >= 10.0) && !waitLogged) {
                    waitLogged = YES;
                    DMLog([NSString stringWithFormat:@"[stagemgr] Stage Manager is not the engine any more: it goes off once no app is in front or the stage in front has one window (%lu windows in front now)", (unsigned long)frontWindows]);
                }
                return;
            }
            notSince = 0; waitLogged = NO;
            if (step == DMSMOffNow) {
                DMSMFlattenStages(@"Stage Manager goes back off after being the engine");
                ((void (*)(id, SEL, BOOL))objc_msgSend)(sd, set, NO); on = NO;
                DM_FEATURE_MARK("sm-off-when-safe");
            }
            // (off by US -- windowing off, another engine, switched off or removed, a start whose self-check failed --, or already off on the way: never
            //  the user's switch-off. A done consent goes back to yes, so the next time Stage Manager is the engine it comes on again with no question
            //  -- read as the user's no until 1.5.1's logic test, B2. The user's own switch-off while it was the engine was recorded as a no there.)
            if (DMSMConsentRead(kDMSMConsentOnKey) == DMSMConsentDone) DMSMConsentWrite(kDMSMConsentOnKey, DMSMConsentYes, @"switched off by us, not by the user");
            CFPreferencesSetValue(CFSTR("stageManagerOnForEngine"), NULL, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            DMLog([NSString stringWithFormat:@"[stagemgr] Stage Manager is not the engine any more: %@ (it was on only for the engine; %@, %lu window(s) in front)", step == DMSMOffNow ? @"switched back off" : @"already off",
                   appInFront ? @"an app in front" : @"no app in front", (unsigned long)frontWindows]);
        }
    }
    BOOL engine = !off && DMWindowingEnabled() && (DMActiveEngine() != DMEngineNone || DMPlainEngineLoaded());   // (ours, or the picked one on its own)
    CFPropertyListRef savedRef = CFPreferencesCopyValue(CFSTR("stageManagerUserOn"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL saved = savedRef != NULL; if (savedRef) CFRelease(savedRef);
    if (engine) {
        notSince = 0;
        if (!on) return;
        // (keeping it off needs the same yes once: a pick of this engine in Settings -- its confirmation says so; every pick before 1.5.1 too --, or
        //  the answer to our question for an engine nobody picked, SMSwitchOn.h DMSMHoldStepFor; a no leaves Stage Manager as the user has it)
        static BOOL holdLeaveLogged = NO;
        BOOL picked = [gEnginePref isEqualToString:@"aerial"] || [gEnginePref isEqualToString:@"milkyway"] || [gEnginePref isEqualToString:@"zetsu"];
        DMSMHoldStep hold = DMSMHoldStepFor(YES, YES, DMSMConsentRead(kDMSMHoldConsentKey), picked, DMProcessAge(), DMScreenOnAndUnlocked() && !DMCoverSheetShown());
        if (hold == DMSMHoldWait) return;
        if (hold == DMSMHoldAsk) {
            if (DMSMStandInRun()) return;   // (Stage Manager is the pick: an engine standing in for it until the respring is not asked about -- I4)
            DMEngine e = DMActiveEngine();
            DMSMAsk(NO, e == DMEngineAerial ? @"Aerial" : e == DMEngineZetsu ? @"Zetsu" : e == DMEngineMilkyWay ? @"MilkyWay4" : @"the window engine");
            return;
        }
        if (hold == DMSMHoldLeave) {
            if (!holdLeaveLogged) { holdLeaveLogged = YES; DMLog(@"[stagemgr] Stage Manager is on while our window engine runs: left on, as the user chose (Not Now)"); }
            return;
        }
        holdLeaveLogged = NO;
        if (!saved) {
            CFPreferencesSetValue(CFSTR("stageManagerUserOn"), kCFBooleanTrue, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        }
        ((void (*)(id, SEL, BOOL))objc_msgSend)(sd, set, NO);
        DMSMFlattenStages(@"Stage Manager switched off for our window engine");
        if (DMSMConsentRead(kDMSMConsentOnKey) == DMSMConsentDone) DMSMConsentWrite(kDMSMConsentOnKey, DMSMConsentYes, @"switched off by us for another engine, not by the user");   // (B2, as above)
        DMLog([NSString stringWithFormat:@"[stagemgr] Stage Manager was switched on while our window engine runs: switched off again (now %d); it comes back when windowing is off",
               ((BOOL (*)(id, SEL))objc_msgSend)(sd, get)]);
        return;
    }
    if (!saved) return;
    if (notSince == 0 && !off) { notSince = now; return; }
    if (now - notSince < 10.0 && !off) return;   // (not during start-up, before the engine is known)
    ((void (*)(id, SEL, BOOL))objc_msgSend)(sd, set, YES);
    CFPreferencesSetValue(CFSTR("stageManagerUserOn"), NULL, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    DMLog(@"[stagemgr] no window engine of ours any more: Stage Manager is back on, as the user had it");
}
// Control Center's Stage Manager button, tapped on while our engine runs: the tap is not passed on (the wish is remembered, as above). Letting it
// through and switching Stage Manager off again at once left the button lit although Stage Manager was off (iPad 2 + TrollPad, 2026-09-25):
// the button draws the state its own tap set and does not follow the setting back. Tapping it off still works.
static BOOL DMStageManagerHeldNow(void) {
    if (DMTestFlag("/tmp/msb-nosmguard")) return NO;
    if (DMSMEngine()) return NO;
    if (!DMWindowingEnabled() || (DMActiveEngine() == DMEngineNone && !DMPlainEngineLoaded())) return NO;   // (no window engine at all: the button is the user's)
    {   // (held only with the user's yes to keeping it off -- 1.5.1: without one the tap goes through, and the question comes when Stage Manager is on)
        BOOL picked = [gEnginePref isEqualToString:@"aerial"] || [gEnginePref isEqualToString:@"milkyway"] || [gEnginePref isEqualToString:@"zetsu"];
        int hc = DMSMConsentRead(kDMSMHoldConsentKey);
        if (hc == DMSMConsentNo || (!picked && hc != DMSMConsentYes && hc != DMSMConsentDone)) return NO;
    }
    id sd = DMSwitcherDefaults();
    SEL get = NSSelectorFromString(@"chamoisWindowingEnabled");
    return [sd respondsToSelector:get] && !((BOOL (*)(id, SEL))objc_msgSend)(sd, get);
}
static void DMSyncWindowsForLibraryBody(void) {
    DM_PERF("guided", DMWatchGuidedAccess());
    DM_PERF("stagemgr", DMStageManagerWatch());
    if (gSMCheckOK) DM_PERF("smrestyle", DMSMDeskWatchEngine());   // (Stage Manager engine on or off without a respring: the Home Screen behind the windows follows at once)
    if (gSMCheckOK) DM_PERF("smrestore", DMSMRestoreDesktopTick());   // (Stage Manager engine: once after a respring, the desktop comes back by itself -- cheap after that)
    if (gSMCheckOK) DMSMRefitOldTopTick();   // (Home-button iPads: windows placed with the 24 pt bar's top, re-fitted once -- 1.7.2 item 9)
    DM_PERF("dock", DMWatchDockChanges());   // (the Dock changed for good: windows follow its new height, every engine)
    DM_PERF("native", DMNativeTick());   // (native windows: their level follows the engine's windows; kept on screen after a turn)
    MSBDActMonCmdTabTick();   // (Activity Monitor in iPadOS's Command-Tab: the apps in front since it was, once SpringBoard has settled)
    DM_PERF("smturn", DMSMWatchTurn());   // (Stage Manager engine: windows keep their layouts, and stay reachable, when the iPad turns)
    DM_PERF("switcher", DMWatchSwitcher());
    DMMSWTick();   // (Mac Switcher: nothing to do while it is closed)
    DMMSWHomeTick();   // (and its view goes when the Home Screen comes)
    DM_PERF("lock", DMWatchLock());
    if (!DMTestFlag("/tmp/macstatusbar-nobsc")) DM_PERF("ccscale", DMApplyControlCenterScale());
    DM_PERF("orient", DMWatchOrientation());
    DM_PERF("menustale", DMCloseMenuIfOrientationStale());   // a menu left open across a real rotation must not keep showing the old turn -- see its own comment
    DM_PERF("audio", DMWatchAudioPlaying());
    DM_PERF("fittoggle", DMWatchFitToggle());
    DM_PERF("fitclosures", DMWatchFitClosures());
    DMAppExitPlacesTick();   // (a window still open when its app exited keeps its place until it is gone with the app not running)
    MSBDMemoryRelaunchTick();   // (MSBDSystemUtilities.m: a Relaunch that waits for its app's old window to go -- nothing to do unless one waits)
    DM_PERF("focuscatch", DMUpdateFocusCatchers());
    DM_PERF("sofa", DMWatchSofaScore());   // SofaScore only: quick relaunch into its phone/iPad layout when its window crosses 700 pt
    DM_PERF("kbpill", DMPlaceKeyboardPill());
    DM_PERF("kbturn", DMKeepKeyboardFocusOnWindowAfterTurn());
    DM_PERF("kbfollow", DMKeyboardFocusFollowsFrontWindow());
    DM_PERF("kbbehind", DMKeyboardFocusBehindWindows());
    DM_PERF("wincards", DMWinCardsTick());
    if (DMRStripTickNeeded()) DM_PERF("rstrip", DMRStripTick());   // (the recent windows strip, RecentStrip.h: skipped while off)
    DM_PERF("zetsu", DMWatchZetsu());
    DM_PERF("grips", DMWindowedGripsFollow());   // (Tint Resize Handles, light or dark, an app's tint: every engine's grips at once, 1.8.7.5)
    if (DMShowResizeHandlesTickNeeded()) DM_PERF("handles", DMShowResizeHandlesFollow());   // (Show Resize Handles, ShowResizeHandles.h: skipped at rest when Always)
    DM_PERF("gamebar", DMWatchBarOverHidingApp());
    DM_PERF("fade", DMSyncWindowFade());
}
// The windows fade away while the App Library shows, and while a Home Screen icon's Haptic Touch menu is open (layering audit F8: that menu lives in
// the Home Screen's own window, level -2, under every window; raising that window would put the whole Home Screen over the windows, and lowering
// the windows below it would put them under the wallpaper, so they step out of the way the App Library's way instead and come back when it closes).
extern BOOL gZetsuHiddenForSwitcherFlag;
static BOOL gMilkyWayHiddenForSwitcher = NO;   // (DMZetsuSwitcherCheck: MilkyWay's layer is faded out for the App Switcher)
static void DMSyncWindowFade(void) {
    BOOL folder = DMHomeFolderShowing();   // (first, whatever the engine: every tick looks, so a folder's opening is seen as it happens)
    if (DMSMEngine() || DMSMDeskIsFaded()) {   // (Stage Manager: its window cards, the same triggers; a fade still on when the engine stopped -- an engine
        DMSMDeskSyncFade();                     //  change while the App Library was up -- is given back, 1.3.5 logic test L1)
        if (DMSMEngine()) return;
    }
    BOOL zetsu = DMActiveEngine() == DMEngineZetsu;
    UIWindow *layer = DMWindowLayer();
    if (!layer && !zetsu) return;
    BOOL want = DMLibraryVisible() || gHomeMenuOpen || folder;
    if (want == gWindowsHiddenForLibrary) return;
    // The App Switcher opened from the App Library dismisses the Library: bringing the windows back then faded them in OVER the switcher's cards
    // (Zetsu, iPad 2, 26 Sep; layering audit row 17 / F15). While the switcher shows they stay away; this runs again on the next tick once it is gone.
    if (!want && DMSwitcherVisible()) return;
    gWindowsHiddenForLibrary = want;
    static NSString *fadedFor = @"App Library";   // (log only: a closing icon menu was reported as "App Library is gone")
    if (want) fadedFor = gHomeMenuOpen ? @"Home Screen icon menu" : (folder ? @"Home Screen folder" : @"App Library");
    DMLog([NSString stringWithFormat:@"[lights] %@ %@: windows %@", fadedFor, want ? @"is showing" : @"is gone", want ? @"fade away" : @"come back"]);
    NSArray *faders = zetsu ? DMZetsuAllWindows() : @[layer];   // Zetsu has no single layer: every one of its windows fades
    // (layering audit F15: the App Library going away because the App Switcher came up from it must not bring MilkyWay's / Zetsu's windows back
    // OVER the switcher -- they stayed there at full opacity on the M1, 26 Sep. The switcher check brings them back when the switcher is gone.)
    BOOL switcherHolds = !want && (zetsu ? gZetsuHiddenForSwitcherFlag : (DMActiveEngine() == DMEngineMilkyWay && gMilkyWayHiddenForSwitcher));
    if (switcherHolds) DMLog(@"[lights] ... but the App Switcher is showing: the windows stay faded until it is gone");
    CGFloat alpha = (want || switcherHolds) ? 0.0 : 1.0;
    double len = want ? (gLibraryFadeOut > 0 ? gLibraryFadeOut : 0.16) : (gLibraryFadeIn > 0 ? gLibraryFadeIn : 0.22);   // (with the App Library's own transition: about its length)
    [UIView animateWithDuration:len delay:0 options:(gLibraryFadeIn > 0 ? UIViewAnimationOptionCurveEaseOut : UIViewAnimationOptionCurveEaseInOut) | UIViewAnimationOptionBeginFromCurrentState
                     animations:^{ for (UIView *f in faders) f.alpha = alpha; } completion:nil];
}
// "Bring All to Front" / "Send All to Back" (Window menu): one row, its title and action following which of the two is currently true.
static void DMToggleWindowsForward(void) {
    gWindowsPinnedForward = !gWindowsPinnedForward;
    DMApplyWindowLevel();
}

// Calls a completion block whose signature we don't know at compile time with "success" arguments (nil / YES / nothing).
// Returns NO, without calling it, when the block has an argument shape we don't recognise.
struct DMBlockLiteral { void *isa; int flags; int reserved; void *invoke; void **descriptor; };
static char DMCompletionShape(id block) {   // 'v' no argument, '@' an object, 'B' a BOOL; 0 unknown
    Class blockClass = NSClassFromString(@"NSBlock");
    if (!blockClass || ![block isKindOfClass:blockClass]) return 0;   // (not a block: never called as one)
    struct DMBlockLiteral *b = (__bridge struct DMBlockLiteral *)block;
    if (!(b->flags & (1 << 30))) return 0;   // no signature recorded
    const char *sig = (const char *)b->descriptor[(b->flags & (1 << 25)) ? 4 : 2];
    if (!sig) return 0;
    NSMethodSignature *ms = [NSMethodSignature signatureWithObjCTypes:sig];
    DMLog([NSString stringWithFormat:@"[workspace] completion block signature %s (%lu args)", sig, (unsigned long)ms.numberOfArguments - 1]);
    NSUInteger n = ms.numberOfArguments - 1;   // index 0 is the block itself
    if (n == 0) return 'v';
    const char *type = n == 1 ? [ms getArgumentTypeAtIndex:1] : "";
    return type[0] == '@' ? '@' : type[0] == 'B' || type[0] == 'c' ? 'B' : 0;
}
static BOOL DMCallCompletion(id block) {
    if (!block) return YES;
    switch (DMCompletionShape(block)) {
        case 'v': ((void (^)(void))block)(); return YES;
        case '@': ((void (^)(id))block)(nil); return YES;
        case 'B': ((void (^)(BOOL))block)(YES); return YES;
    }
    return NO;
}
// The answer to an open request that becomes the window launch: at once for an app that runs, else once it does (SBLaunchRule.h MSBDOpenAnswerNow;
// the app's process looked up as iPadOS does for the answer). NO, nothing called now or later: a block of an unknown shape, as above.
static BOOL DMOpenedAppRuns(NSString *bundleID) {
    if (MSBDMemoryLaunchWaits(bundleID)) return NO;   // (quit a moment ago: that process is there and ends, the one asked for is still to come)
    id pm = NSClassFromString(@"FBProcessManager");
    SEL shared = NSSelectorFromString(@"sharedInstance"), find = NSSelectorFromString(@"processesForBundleIdentifier:");
    pm = [pm respondsToSelector:shared] ? ((id (*)(id, SEL))objc_msgSend)(pm, shared) : nil;
    if (![pm respondsToSelector:find]) return YES;   // (cannot be asked: answered at once)
    id found = ((id (*)(id, SEL, id))objc_msgSend)(pm, find, bundleID);
    if (!found) return NO;   // (no answer for an app without a process: not running yet, looked at again; the limit is MSBDOpenAnswerNow's)
    return ![found respondsToSelector:@selector(count)] || [found count] > 0;
}
static void DMAnswerOpenLook(id block, NSString *bundleID, int looks) {
    BOOL runs = DMOpenedAppRuns(bundleID);
    if (MSBDOpenAnswerNow(runs, looks)) {
        if (looks) DMLog([NSString stringWithFormat:@"[workspace] open request for %@ answered after %.2f s: %@", bundleID, looks * kMSBDOpenAnswerEvery, runs ? @"it runs" : @"not started yet"]);
        DMCallCompletion(block);
        return;
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kMSBDOpenAnswerEvery * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMAnswerOpenLook(block, bundleID, looks + 1); });
}
static BOOL DMAnswerOpenOnceRunning(id block, NSString *bundleID) {
    if (!block) return YES;
    if (!DMCompletionShape(block)) return NO;
    DMAnswerOpenLook([block copy], bundleID, 0);
    return YES;
}

// ===== drop-down UI (drawn by us, inside the status bar window) =============
static BOOL gSMEngineNoticeForce = NO;   // (debug trigger smnotice_show: the Stage Manager engine notice now; DMCheckSMEngineNotice)
// ---- Stage Manager engine notice (1.1.0, 2026-09-29): once ever, on an UPDATE on iPadOS 16 -----------------------------------------------------
// Stage Manager became a window engine in 1.1.0. Existing iPadOS 16 users hear about it once, on the Home Screen with nothing else up (the welcome's
// waits, DMWelcomeBlocker): where this iPad can run Stage Manager (common/StageManagerAvailable.h) with Choose Engine (Settings > Status Bar, where
// Window Engine is) or Not Now; where it can't, that TrollPad turns it on (OK only). Not when Stage Manager is already the engine, never on iPadOS
// 15, never after a first install (the root helper marks it shown there: new installs start on Stage Manager). The pref is set as it appears.
// Debug: `smnotice_show` (now, whatever the conditions) / `smnotice_reset`.
static UIWindow *gSMEngineNoticeWindow;
static void DMCheckSMEngineNotice(void) {
    static int state = 0;   // 0 not looked at yet, 1 not shown yet, 2 done
    static double looked = -1.0;
    BOOL forced = gSMEngineNoticeForce;
    if (gSMEngineNoticeWindow || (state == 2 && !forced)) return;
    if (!MSBDIdleEvery(&looked, CACurrentMediaTime(), 0.85) && !forced) return;   // (once a second)
    if (state == 0 && !forced) {
        struct stat st;
        BOOL firstInstall = stat(MSBD_WELCOME_PENDING, &st) == 0;
        if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 16 || DMWelcomePref(CFSTR("stageManagerEngineNoticeShown")) || firstInstall
            || !MSBDVersionTested() || [gEnginePref isEqualToString:@"stagemanager"]) { state = 2; return; }
        // (Stage Manager is here but the engine's self-check failed on this iPadOS: nothing to offer -- not marked shown, so an update that
        //  supports this version can still show it)
        if (MSBDStageManagerAvailable() && gSMCheckDone && !gSMCheckOK) { state = 2; DMLog(@"[smnotice] not shown: the engine is not supported on this iPadOS version"); return; }
        state = 1;
    }
    if (!forced) {
        if (DMProcessAge() < 30.0) return;
        // (logic test F4: 17 s after a respring it came up over windows Aerial was still restoring: it waits for the restore, then for the
        //  welcome's own "Home Screen, nothing in front")
        NSString *blocker = gWelcomeWindow ? @"the welcome" : (gRestoringWindows ? @"windows being restored" : DMWelcomeBlocker());
        if (blocker) {
            static NSString *logged = nil;
            if (![blocker isEqualToString:logged]) { logged = blocker; DMLog([NSString stringWithFormat:@"[smnotice] waiting: %@", blocker]); }
            return;
        }
    }
    gSMEngineNoticeForce = NO;
    state = 2;
    DMWelcomeSetPref(CFSTR("stageManagerEngineNoticeShown"), kCFBooleanTrue);   // (set as it appears: whatever happens next, it is never shown again)
    BOOL available = MSBDStageManagerAvailable();
    UIWindow *w = MSBDMakeAlertWindow(UIWindowLevelAlert + 10.0); DMSnapInvalidate();
    gSMEngineNoticeWindow = w;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"New: Stage Manager Window Engine"
        message:available
            ? @"MacStatusBar&Dock can now use iPadOS's own Stage Manager as its window engine, with Mac-style windows, traffic lights and window menus."
            : [NSString stringWithFormat:@"MacStatusBar&Dock can now use iPadOS's own Stage Manager as its window engine. This iPad doesn't have Stage Manager: TrollPad can turn it on, and then Stage Manager appears in %@.", MSBDWindowEngineSettingsPath()]
        preferredStyle:UIAlertControllerStyleAlert];
    void (^close)(NSString *) = ^(NSString *how) {
        if (!gSMEngineNoticeWindow) return;
        gSMEngineNoticeWindow.hidden = YES; gSMEngineNoticeWindow = nil;
        DMLog([NSString stringWithFormat:@"[smnotice] closed: %@", how]);
    };
    if (available) {
        [a addAction:[UIAlertAction actionWithTitle:@"Not Now" style:UIAlertActionStyleCancel handler:^(UIAlertAction *act) { close(@"Not Now"); }]];
        UIAlertAction *choose = [UIAlertAction actionWithTitle:@"Choose Engine" style:UIAlertActionStyleDefault handler:^(UIAlertAction *act) { close(@"Choose Engine");
            // (windows minimized first: logic test F4 -- Settings opening full screen made Fit to Window re-tile a window over the picker; the
            //  iPad's, where Settings opens)
            BOOL windows = DMMinimizeAllWindowsOn([UIScreen mainScreen]) > 0;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((windows ? 0.8 : 0.0) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMOpenStatusBarSettings(2); });   // (straight to the Window Engine picker)
        }];
        [a addAction:choose];
        a.preferredAction = choose;
    } else [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:^(UIAlertAction *act) { close(@"OK"); }]];
    [w.rootViewController presentViewController:a animated:YES completion:nil];
    MSBDAlertCloseOnLock(w, ^{ gSMEngineNoticeWindow = nil; DMLog(@"[smnotice] put away: locked (counts as shown)"); });
    DMLog([NSString stringWithFormat:@"[smnotice] shown (%@)%@", available ? @"Stage Manager available" : @"needs TrollPad", forced ? @" (debug trigger)" : @""]);
}
// Aerial installed but not activated yet (Aerial 5.0 checks its license in its own Settings page and then resprings; until then it opens no
// windows, DMAerialCheckItWorked): apps quietly opened full screen and nothing said why (2026-09-26). Now a note says so and leads to
// Aerial's page, once per SpringBoard run in which it is seen (after the activation's respring Aerial works and it never comes again).
static UIWindow *gAerialNoteWindow;
static void DMCheckAerialNote(void) {
    if (!gAerialNotePending || gAerialNoteWindow) return;
    if (!DMScreenOnAndUnlocked() || DMCoverSheetShown() || MSBDAlertLockedOrCovered() || DMSwitcherVisible() || DMControlCenterActive() || gOverlay
        || gWelcomeWindow || gEngineWarningWindow || gExtNoticeWindow || gRestoringWindows || MSBDAlertBusy(nil)) return;
    gAerialNotePending = NO;
    UIWindow *w = MSBDMakeAlertWindow(UIWindowLevelAlert + 10.0); DMSnapInvalidate();
    gAerialNoteWindow = w;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Aerial Isn't Active Yet"
        message:@"Aerial opens windows only after it has been activated in its own settings. Until then, apps open full screen. Open Aerial's settings, activate it, and let it respring."
        preferredStyle:UIAlertControllerStyleAlert];
    void (^close)(NSString *) = ^(NSString *how) {
        if (!gAerialNoteWindow) return;
        gAerialNoteWindow.hidden = YES; gAerialNoteWindow = nil;
        DMLog([NSString stringWithFormat:@"[aerialnote] closed: %@", how]);
    };
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:^(UIAlertAction *act) { close(@"OK"); }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Open Aerial Settings" style:UIAlertActionStyleDefault handler:^(UIAlertAction *act) {
        close(@"Open Aerial Settings");
        DMOpenURL(@"prefs:root=Aerial", @"Aerial's settings (not activated note)");
    }]];
    [w.rootViewController presentViewController:a animated:YES completion:nil];
    MSBDAlertCloseOnLock(w, ^{ gAerialNoteWindow = nil; DMLog(@"[aerialnote] put away: locked"); });
    DMLog(@"[aerialnote] shown");
}
// Control Center's Stage Manager button does nothing while our window engine runs (DMStageManagerHeldNow): the first time it is tapped, a one-time
// note says why and how to get it, once Control Center has closed (the same waits as the external display note). The pref is set as it appears.
static BOOL gStageNotePending = NO;
static UIWindow *gStageNoteWindow;
static void DMCheckStageManagerNote(void) {
    if (!gStageNotePending || gStageNoteWindow) return;
    if (DMWelcomePref(CFSTR("stageManagerNoteShown"))) { gStageNotePending = NO; return; }
    if (!DMScreenOnAndUnlocked() || DMCoverSheetShown() || MSBDAlertLockedOrCovered() || DMSwitcherVisible() || DMControlCenterActive() || gOverlay
        || gWelcomeWindow || gEngineWarningWindow || gExtNoticeWindow || gRestoringWindows || MSBDAlertBusy(nil)) return;
    gStageNotePending = NO;
    DMWelcomeSetPref(CFSTR("stageManagerNoteShown"), kCFBooleanTrue);
    UIWindow *w = MSBDMakeAlertWindow(UIWindowLevelAlert + 10.0); DMSnapInvalidate();
    gStageNoteWindow = w;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Stage Manager Is Off"
        message:[NSString stringWithFormat:@"Stage Manager stays off while windowing is on. To use it, turn off Enable Windowing in %@.", MSBDWindowsSettingsPath()]   // (1.6.0: on the Windows & Multitasking page)
        preferredStyle:UIAlertControllerStyleAlert];
    void (^close)(NSString *) = ^(NSString *how) {
        if (!gStageNoteWindow) return;
        gStageNoteWindow.hidden = YES; gStageNoteWindow = nil;
        DMLog([NSString stringWithFormat:@"[stagemgr] note closed: %@", how]);
    };
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:^(UIAlertAction *act) { close(@"OK"); }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Open Settings" style:UIAlertActionStyleDefault handler:^(UIAlertAction *act) { close(@"Open Settings"); DMOpenStatusBarSettings(3); }]];   // (the Windows & Multitasking page: Enable Windowing is there since 1.6.0)
    [w.rootViewController presentViewController:a animated:YES completion:nil];
    MSBDAlertCloseOnLock(w, ^{ gStageNoteWindow = nil; DMLog(@"[stagemgr] note put away: locked (counts as shown)"); });
    DMLog(@"[stagemgr] one-time note shown: Stage Manager is off while windowing is on");
}
// Clean and Respring's result after the respring (ICleanerPanel.h DMFinderICleanAfterTick, 1.8.8.1): why it waits (nil: shown now). As the notes
// above wait, and for what would close its panel at once (the tick closes a menu or panel for the App Switcher, Control Center, the Lock Screen,
// Spotlight and Notification Center): a respring that lands on the Lock Screen shows it after the unlock, never over it.
static NSString *DMFinderICleanAfterBlocker(void) {
    if (DMProcessAge() < 10.0) return @"SpringBoard starting";
    if (!DMScreenOnAndUnlocked() || DMCoverSheetShown() || MSBDAlertLockedOrCovered()) return @"locked or covered";
    if (DMSwitcherVisible() || DMControlCenterActive() || DMSpotlightShown()) return @"App Switcher / Control Center / Spotlight";
    if (gOverlay || (gMenuWindow && !gMenuWindow.hidden) || DMExtMenuVisible()) return @"a menu or panel";
    if (gWelcomeWindow || gEngineWarningWindow || gExtNoticeWindow || gRestoringWindows || MSBDAlertBusy(nil)) return @"another alert / window restore";
    if (!DMMenuHost()) return @"no place for the panel yet";
    return nil;
}
// ===== end Stage Manager previous section =====
// (see DMStageManagerHeldNow; iPadOS 16 only: the class is looked for before the group is started)
%group StageManagerButton
%hook SBContinuousExposeModuleViewController
- (void)_toggleSelected {
    if (DMStageManagerHeldNow()) {
        CFPreferencesSetValue(CFSTR("stageManagerUserOn"), kCFBooleanTrue, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        DMLog(@"[stagemgr] Control Center's Stage Manager button tapped while our window engine runs: not switched on (it comes on when windowing is off)");
        gStageNotePending = YES;   // (the one-time note, after Control Center closes: DMCheckStageManagerNote)
        return;
    }
    %orig;
}
%end
%end
// Control Center's module bundle may load after us (Control Center is built a while after a respring): hooked as soon as its class exists
// ---- Stage Manager switched off with windows in front: SpringBoard's own reaction waits (1.3.4, the 11:58 abort) ----
// Whoever writes the switch-off -- our watcher, the root helper when Mac Status Bar is switched off or removed, Control Center's button, iPadOS
// Settings -- SpringBoard's handler (-[SBFluidSwitcherViewController _chamoisWindowingUIEnabledDefaultChangeHandler]) reacts at once: with an app in
// front it makes a transition that keeps roles 1-2 and empties 5-9, and with a stage of three windows its Dosido modifier does not find the stage
// among the app layouts and SpringBoard aborts (reproduced on the iPad 2, 16.7.7: the published 1.3.3's engine switch, 13:18:56; a write of the
// key by another process, as the root helper does, 13:24:50). While Stage Manager is or was our engine, that handler waits when it would switch
// off with more than one window in front, and runs when it is safe -- no app in front (the Home Screen: no transition) or one window -- from the
// watcher's tick; if the setting is back on by then (our engine switched it on again), there is nothing left to do. Elsewhere it runs as Apple's.
static void (*o_SMDefaultChange)(id, SEL);
static NSHashTable *gSMOffWaiting;   // (switcher view controllers whose switch-off waits; weak)
// The switcher's state for the handler: the setting now, its windowing UI now, its layout state's environment (3 = an app in front) and windows.
static BOOL DMSMSwitcherState(id vc, BOOL *settingOn, BOOL *uiOn, BOOL *appMode, NSUInteger *windows) {
    @try {
        id sd = DMSwitcherDefaults();
        // (16/17: the hook's object is the switcher's view controller; 18: the switcher controller itself -- its handler of the setting is
        //  -[SBSwitcherController _handleMultitaskingEnablementChange] -- and its layout state comes through its content view controller)
        BOOL isVC = [vc respondsToSelector:NSSelectorFromString(@"switcherController")];
        id sc = isVC ? DMCall(vc, @"switcherController") : vc;
        id state = DMCall(DMCall(isVC ? vc : DMCall(sc, @"contentViewController"), @"layoutContext"), @"layoutState");
        SEL get = NSSelectorFromString(@"chamoisWindowingEnabled"), ui = NSSelectorFromString(@"isChamoisWindowingUIEnabled"), mode = NSSelectorFromString(@"unlockedEnvironmentMode");
        if (!sd || !sc || !state || !DMSMSigOK(sd, get, DMSMSigBool(), "chamoisWindowingEnabled") || !DMSMSigOK(sc, ui, DMSMSigBool(), "isChamoisWindowingUIEnabled") || !DMSMSigOK(state, mode, DMSMSigTime(), "unlockedEnvironmentMode")) return NO;
        *settingOn = ((BOOL (*)(id, SEL))objc_msgSend)(sd, get);
        *uiOn = ((BOOL (*)(id, SEL))objc_msgSend)(sc, ui);
        *appMode = ((long long (*)(id, SEL))objc_msgSend)(state, mode) == 3;
        id els = DMCall(state, @"elements");
        *windows = [els respondsToSelector:@selector(count)] ? [els count] : 0;
        return YES;
    } @catch (NSException *e) { return NO; }
}
static BOOL DMSMOursForSwitchOff(void) {   // (Stage Manager's UI went on for our engine in this SpringBoard: SMEngineAPI.h, DMSMOwnsStageUIWith)
    if (gSMOwnsStageUI) return YES;
    CFPropertyListRef mine = CFPreferencesCopyValue(CFSTR("stageManagerOnForEngine"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (mine) CFRelease(mine);
    return DMSMOwnsStageUIWith(DMSMEngine(), mine != NULL);
}
// iPadOS 17+: SpringBoard's reaction to the setting is -[SBFluidSwitcherViewController _reevaluateWindowManagementStyle], run by the observer block
// of -_createChamoisWindowingUIObserver, which calls -[SBSwitcherController setChamoisWindowingUIEnabled:] (17.5.1 runtime trace, round 2 of the
// port: the setting written off -> that block -> _reevaluateWindowManagementStyle -> setChamoisWindowingUIEnabled:0). The 16 handler's name is gone.
// That method re-evaluates the whole window management style, so on 17 it only ever WAITS (a switch-off that would drop windows) and otherwise
// always runs as Apple's -- "nothing to switch" is not skipped there, as it is for 16's handler, which did nothing else.
static SEL gSMOffWaitSel = NULL;
static BOOL gSMOffWaitReevaluates = NO;
static void DMSMDefaultChangeHook(id self, SEL _cmd) {
    BOOL settingOn = YES, uiOn = YES, appMode = NO; NSUInteger windows = 0;
    BOOL known = DMSMSwitcherState(self, &settingOn, &uiOn, &appMode, &windows);
    BOOL waiting = [gSMOffWaiting containsObject:self];
    int step = DMSMHandlerStep(known, waiting || DMSMOursForSwitchOff(), settingOn, uiOn, appMode, windows);
    if (step == DMSMHandlerSkip && gSMOffWaitReevaluates) {   // (17+: the re-evaluation runs as Apple's; a waiting switch-off undone meanwhile is dropped)
        if (waiting) { [gSMOffWaiting removeObject:self]; DMLog(@"[stagemgr] the waiting Stage Manager switch-off is dropped: the setting is on again, so there is nothing to switch"); }
        o_SMDefaultChange(self, _cmd);
        return;
    }
    if (step == DMSMHandlerWait) {
        if (!gSMOffWaiting) gSMOffWaiting = [NSHashTable weakObjectsHashTable];
        if (!waiting) DMLog([NSString stringWithFormat:@"[stagemgr] Stage Manager switched off with %lu windows in front: SpringBoard's own switch waits until no app is in front or one window is", (unsigned long)windows]);
        [gSMOffWaiting addObject:self];
        DM_FEATURE_MARK("sm-off-waits");
        return;
    }
    [gSMOffWaiting removeObject:self];
    if (step == DMSMHandlerSkip) {   // (a switch-off undone before it ran)
        DMLog(waiting ? @"[stagemgr] the waiting Stage Manager switch-off is dropped: the setting is on again, so there is nothing to switch"
                      : @"[stagemgr] Stage Manager's setting is as SpringBoard shows it: nothing to switch");
        return;
    }
    if (known && !settingOn && uiOn && DMSMOursForSwitchOff()) DMSMFlattenStages(@"Stage Manager is switched off");   // (no stage of several windows left behind for the switcher without Stage Manager)
    o_SMDefaultChange(self, _cmd);
}
static void DMSMInstallOffWait(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 16 || !objc_getClass("SBSwitcherChamoisSettings")) return;   // (no Stage Manager here)
    Class c = objc_getClass("SBFluidSwitcherViewController");
    SEL s = NSSelectorFromString(@"_chamoisWindowingUIEnabledDefaultChangeHandler");   // (iPadOS 16)
    Method m = c ? class_getInstanceMethod(c, s) : NULL;
    BOOL reevaluates = NO;
    if (!m && c) {   // (iPadOS 17+: the re-evaluation the setting's observer runs, see DMSMDefaultChangeHook; checked by name and signature like 16's)
        s = NSSelectorFromString(@"_reevaluateWindowManagementStyle");
        m = class_getInstanceMethod(c, s);
        reevaluates = m != NULL;
    }
    if (!m) {   // (iPadOS 18: the setting's observer runs -[SBSwitcherController _handleMultitaskingEnablementChange], which switches the window
                //  management style and then has the switcher react -- -noteWindowManagementStyleDidChange --, traced on 18.5 (fstrace, A12Z 24 Oct);
                //  on 16 that reaction aborted SpringBoard with three windows in front. Waited on in the same way; it re-reads the setting, as 17's.)
        Class c18 = objc_getClass("SBSwitcherController");
        SEL s18 = NSSelectorFromString(@"_handleMultitaskingEnablementChange");
        Method m18 = c18 ? class_getInstanceMethod(c18, s18) : NULL;
        if (m18) { c = c18; s = s18; m = m18; reevaluates = YES; }
    }
    if (!m || ![DMSMSigOfMethod(m) isEqualToString:DMSMSigVoid()]) { DMLog(@"[stagemgr] SpringBoard's Stage Manager switch handler is not as expected here: left as Apple has it"); return; }
    gSMOffWaitSel = s; gSMOffWaitReevaluates = reevaluates;
    MSHookMessageEx(c, s, (IMP)DMSMDefaultChangeHook, (IMP *)&o_SMDefaultChange);
    if (reevaluates) DM_FEATURE_MARK("sm-off-waits-17");
    DMLog([NSString stringWithFormat:@"[stagemgr] SpringBoard's Stage Manager switch waits while windows would be dropped (Stage Manager as our engine; %s)", sel_getName(s)]);
}
// The watcher's tick: a waiting switch-off runs once it is safe (or is dropped when the setting is on again: the hook sees nothing to switch).
static void DMSMRunWaitingOff(void) {
    if (!gSMOffWaiting.count) return;
    for (id vc in [gSMOffWaiting allObjects]) {
        BOOL settingOn = YES, uiOn = YES, appMode = NO; NSUInteger windows = 0;
        if (DMSMSwitcherState(vc, &settingOn, &uiOn, &appMode, &windows) && !settingOn && uiOn && DMSMEngineOffStep(10, YES, YES, appMode, windows) == DMSMOffWait) continue;
        DMLog([NSString stringWithFormat:@"[stagemgr] the waiting Stage Manager switch runs now (setting %d, %@, %lu window(s))", settingOn, appMode ? @"an app in front" : @"no app in front", (unsigned long)windows]);
        if (gSMOffWaitSel) ((void (*)(id, SEL))objc_msgSend)(vc, gSMOffWaitSel);   // (through the hook: runs or drops)
    }
}
void DMInitStageManagerButtonHook(void) {
    static BOOL done = NO;
    if (done || !objc_getClass("SBContinuousExposeModuleViewController")) return;
    done = YES;
    %init(StageManagerButton);
    DMLog(@"[stagemgr] Control Center's Stage Manager button hooked");
}

// DEVELOPMENT AID (kept in every build while the owner wants it: "after every respring, go straight to the Home Screen"): while /tmp/macstatusbar-skiplock exists
//  - the screen is kept awake (the idle timer is reset every few seconds), so the iPad never times out and locks in the middle of testing
//    (a locked iPad needs Face ID / the passcode, which nothing can bypass), and
//  - whenever the lock screen is up while the device is still authenticated (for instance right after a respring), it is dismissed at once.
#if DM_LOCK_BYPASS
static int DMKeybagLockState(void) {   // MobileKeyBag: 0 = unlocked, 1 = locked (passcode needed), 2 = passcode off, 3 = ?
    static int (*fn)(CFDictionaryRef) = NULL;
    static BOOL tried = NO;
    if (!tried) {
        tried = YES;
        void *h = dlopen("/System/Library/PrivateFrameworks/MobileKeyBag.framework/MobileKeyBag", RTLD_LAZY);
        if (h) fn = (int (*)(CFDictionaryRef))dlsym(h, "MKBGetDeviceLockState");
    }
    return fn ? fn(NULL) : -1;
}
static void DMSkipLockTick(int n) {
    if (DMTestFlag("/tmp/macstatusbar-skiplock")) {
        id sb = [UIApplication sharedApplication];
        if (n % 8 == 0) for (NSString *name in @[@"resetIdleTimerAndUndim", @"_resetIdleTimerAndUndim"]) {
            SEL s = NSSelectorFromString(name);
            if ([sb respondsToSelector:s]) { ((void (*)(id, SEL))objc_msgSend)(sb, s); break; }
        }
        id mgr = DMSBManager("SBLockScreenManager");
        SEL lockedSel = NSSelectorFromString(@"isUILocked");
        BOOL locked = [mgr respondsToSelector:lockedSel] && ((BOOL (*)(id, SEL))objc_msgSend)(mgr, lockedSel);
        if (locked) {
            id backlight = DMSBManager("SBBacklightController");
            SEL onSel = NSSelectorFromString(@"screenIsOn");
            BOOL screenOn = [backlight respondsToSelector:onSel] && ((BOOL (*)(id, SEL))objc_msgSend)(backlight, onSel);
            id auth = DMCall(objc_getClass("SBFUserAuthenticationController"), @"sharedInstance");
            SEL a1 = NSSelectorFromString(@"isAuthenticated"), a2 = NSSelectorFromString(@"hasAuthenticatedAtLeastOnceSinceBoot"), a3 = NSSelectorFromString(@"_isInBioUnlockState");
            int isAuth = [auth respondsToSelector:a1] ? (int)((BOOL (*)(id, SEL))objc_msgSend)(auth, a1) : -1;
            int once = [auth respondsToSelector:a2] ? (int)((BOOL (*)(id, SEL))objc_msgSend)(auth, a2) : -1;
            int bio = [auth respondsToSelector:a3] ? (int)((BOOL (*)(id, SEL))objc_msgSend)(auth, a3) : -1;
            if (n % 4 == 0 || n < 6) DMLog([NSString stringWithFormat:@"[skiplock] tick %d: lock screen is up (keybag %d, screen on %d, authenticated %d, authenticated-since-boot %d, bio-unlock-state %d), dismissing", n, DMKeybagLockState(), screenOn, isAuth, once, bio]);
            SEL unlock = NSSelectorFromString(@"unlockUIFromSource:withOptions:");   // the call that worked before; _finishUIUnlock... CRASHES SpringBoard
            if ([mgr respondsToSelector:unlock]) ((void (*)(id, SEL, int, id))objc_msgSend)(mgr, unlock, 1, nil);
        }
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSkipLockTick(n + 1); });
}
#endif


// With windowing switched off, Aerial's own Control Center toggle ("open new apps as windows") must not work either: for the moment an icon
// is tapped the toggle is seen as off, and put back right after.
// ---- several windows at once: the Window menu's Fit to Window and Swap rows, with Stage Manager as the engine ----------------------------------------
%group SMEngine
// A background window comes forward when the finger lifts (DMSMActivateOnTouch). In the release build too: it was only called from the debug
// build's own sendEvent: hook, so the feature never shipped in 1.1.0/1.1.1 (logic test K1).
%hook SpringBoard
- (void)sendEvent:(UIEvent *)event {
    if (event.type == UIEventTypeTouches && DMSMEngine()) { DMSMActivateOnTouch(event); DMSMStripTouch(event); DMBarFrontInUsePress(event); }
    %orig;
}
%end
__attribute__((visibility("hidden"))) BOOL MSBDWebAppEngineBlocksOpen(NSString *bundleID);   // (372: MSBDWebAppDock.m)
%hook SBIconView
- (void)_handleTap {
    NSString *bundle = DMIconViewApp(self);   // (none for Activity Monitor's icon: no app to add, its tap is its own launch)
    BOOL was = gSMInIconTap;
    if (!was && [bundle isKindOfClass:[NSString class]] && MSBDWebAppEngineBlocksOpen(bundle)) return;   // (372: refuse before adding or closing App Library)
    BOOL library = !was && [bundle isKindOfClass:[NSString class]] && DMLibraryVisible();   // (an app opened while the App Library shows: DMSMLibraryLaunched)
    if (!was && [bundle isKindOfClass:[NSString class]]) {   // (not again inside iPadOS 17's tap handler, DMSMIconTapMods)
        DMSMLogIconTap(bundle, (UIView *)self, @"_handleTap");
        gSMInIconTap = YES;
        BOOL added = DMSMAddToStage(bundle, (UIView *)self);
        gSMInIconTap = was;
        if (added) { if (library) DMSMLibraryLaunched(bundle); return; }
    }
    gSMInIconTap = YES;   // (and the other way round: a -_handleTap that hands the tap to -_handleTapWithModifierFlags: is handled once)
    %orig;
    gSMInIconTap = was;
    if (library) DMSMLibraryLaunched(bundle);
}
%end
// Free placement, like a Mac: Stage Manager's auto-layout re-spaces, compacts, centres the group, snaps to edges and pushes covered windows to a
// visible edge -- a window put somewhere (by us or a drag) did not stay there. Only its first step stays: windows are kept inside the stage area
// (_constrainModel...). debug: /tmp/msb-sm-applelayout = Apple's full layout, to compare.
MSBD_STAGE_MODULE_SHARED BOOL DMSMFree(void) { return DMSMEngine() && !DMTestFlag("/tmp/msb-sm-applelayout"); }
// Stage Manager's recent-stages strip: our engine has none (the Dock is where apps are; prefersStripHidden keeps it hidden) -- but a swipe in from the
// left edge still revealed it (iPad 2, 3 Oct: every recent stage, the other Mac Switcher desktops' windows too, and the stage on screen squeezed
// aside for it). The gesture's own gate answers NO while our engine runs. Optional (not in the start-up check): a gate of another name or signature
// on another iPadOS leaves the strip's gesture as Apple has it, and says so.
static BOOL (*o_SMStripRevealBegin)(id, SEL, id);
static BOOL gSMStripRevealing = NO, gSMStripBaseKnown = NO, gSMStripRose = NO;   // (a swipe's reveal of the strip is under way, DMSMStripIsRevealed)
static double gSMStripRevealAt = 0, gSMStripBaseX = 0;
// The swipe that brings the strip out still has its finger on it (its recognizer began or changed): the strip is left to it meanwhile. Put away from
// under the finger, the swipe's next move or its end could bring it out again while an action went ahead (review 1.8.4.4 L1).
static __weak UIGestureRecognizer *gSMStripRevealGesture;
static BOOL DMSMStripSwipeHeld(void) {
    UIGestureRecognizer *g = gSMStripRevealGesture;
    if (!g) return NO;
    UIGestureRecognizerState s = g.state;
    return s == UIGestureRecognizerStateBegan || s == UIGestureRecognizerStateChanged;
}
static BOOL DMSMStripEndKnown(void);   // (below: Stage Manager's own end of a presented strip, there as read)
// Fail closed at run time too (review 1.8.4.5 M1). On iPadOS 17 and 18 a strip Stage Manager still presents right after it was asked to go (an iPadOS
// whose end does not take at once, where 18.5's and 17.5.1's did) leaves SpringBoard's own window removals to be laid out under it: 18.5's and
// 17.5.1's assertion. The first such end turns the swipe off for this iPadOS build, kept in our prefs (MSBD_STRIP_SLOW_KEY: the build it was seen on),
// so a crash it may still lead to isn't repeated after the respring. Turning the switch off and on again clears it (DMLoadPrefs); a new iPadOS build
// starts clean. 16 ran without it: as before.
// (common/StripPause.h: the key, and what Settings says while it is so)
static int gSMStripSlowEnd = -1;   // (-1: not read yet; 1: seen on this build)
static BOOL DMSMStripEndSlow(void) {
    if (gSMStripSlowEnd < 0) {
        CFPropertyListRef v = CFPreferencesCopyValue(MSBD_STRIP_SLOW_KEY, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        NSString *b = MSBDOSBuild();
        gSMStripSlowEnd = (v && CFGetTypeID(v) == CFStringGetTypeID() && b && [(__bridge NSString *)v isEqualToString:b]) ? 1 : 0;
        if (v) CFRelease(v);
    }
    return gSMStripSlowEnd == 1;
}
static void DMSMStripNoteSlowEnd(NSString *where) {
    if (!DMNewOS() || DMSMStripEndSlow()) return;
    gSMStripSlowEnd = 1;
    NSString *b = MSBDOSBuild();
    if (b) {
        CFPreferencesSetValue(MSBD_STRIP_SLOW_KEY, (__bridge CFStringRef)b, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    }
    DM_FEATURE_MARK("sm-strip-end-slow");
    DMLog([NSString stringWithFormat:@"[smengine] Stage Manager still presents the strip right after it was asked to go (%@): Recent Apps with Left-Edge Swipe brings no strip out on this iPadOS build (%@) until the switch is turned off and on again", where ?: @"?", b ?: @"?"]);
}
static void DMSMStripClearSlowEnd(void) {
    if (gSMStripSlowEnd == 0) return;
    gSMStripSlowEnd = 0;
    CFPreferencesSetValue(MSBD_STRIP_SLOW_KEY, NULL, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}
// A window SpringBoard removes was just seen (DMSMAnimForRequest): no new reveal until its transition has been laid out, about a second (review
// 1.8.4.5 L1: a swipe begun between the switcher's animation and its block brought the strip out under the delete's layout)
static double gSMStripRemovalUntil = 0;
static id (*o_SMAnimForRequest)(id, SEL, id);   // (below, DMSMHookStripRemovalEnd: SpringBoard's own window removals put the strip away first; set once hooked)
static BOOL DMSMStripRevealBegin(id self, SEL _cmd, id g) {
    // (Settings > Recent Apps with Left-Edge Swipe, 1.8.4.2, off unless switched on: Apple's gate decides -- not over the Mac Switcher's view)
    // (the Dock at Left stands on that edge: the strip's cards came out under it, iPad 2 s02, 10 Nov; the swipe stays the Dock's there)
    if (DMSMFree() && (!gSMStripSwipe || gMSWOpen || gMSWSwitching || DMDockSideNow([UIScreen mainScreen].bounds.size) == MSBDDockLeft)) { DM_FEATURE_MARK("sm-no-strip-reveal"); return NO; }
    // (iPadOS 17 and 18: only where our surfaces can put the strip away again (DMSMStripPresentationEnd). Without that end a strip the swipe brings
    //  out stays under our lights, keys and menus, and on 18.5 a window closed there ended in SpringBoard's own assertion: review 1.8.4.4 M1. 16 ran
    //  without the end: as before. Said once, by DMSMStripEndKnown)
    if (DMSMFree() && DMNewOS() && !DMSMStripEndKnown()) { DM_FEATURE_MARK("sm-no-strip-reveal-no-end"); return NO; }
    // (and only where SpringBoard's own window removals put it away first, DMSMHookStripRemovalEnd: on 17.5.1 a Command-W under it was the same
    //  assertion, s05. Our hook is in place before the first swipe can begin: it is installed with this gate)
    if (DMSMFree() && DMNewOS() && gSMStripSwipe && !o_SMAnimForRequest) { DM_FEATURE_MARK("sm-no-strip-reveal-no-removal-end"); return NO; }
    // (nor where Stage Manager's end was seen not to take at once on this build, DMSMStripEndSlow, review 1.8.4.5 M1; nor while a window SpringBoard
    //  removes is being laid out, L1)
    if (DMSMFree() && DMNewOS() && gSMStripSwipe && DMSMStripEndSlow()) { DM_FEATURE_MARK("sm-no-strip-reveal-slow-end"); return NO; }
    if (DMSMFree() && gSMStripSwipe && CACurrentMediaTime() < gSMStripRemovalUntil) { DM_FEATURE_MARK("sm-no-strip-reveal-removal"); return NO; }
    BOOL begins = o_SMStripRevealBegin(self, _cmd, g);
    if (begins && DMSMFree() && gSMStripSwipe) {
        gSMStripRevealing = YES; gSMStripBaseKnown = NO; gSMStripRose = NO; gSMStripRevealAt = CACurrentMediaTime(); DM_FEATURE_MARK("sm-strip-swipe-reveal");
        gSMStripRevealGesture = [g isKindOfClass:[UIGestureRecognizer class]] ? g : nil;
    }
    return begins;
}
// With the strip's gesture held off, the same swipe in from the left edge went on to Stage Manager's window drag (the split-view "unpin" recognizer,
// which is also how every window is moved by its title bar, so it stays): a window touching the left edge -- ours may, Fit's left tile does;
// Apple's keep 48 pt away -- was dragged off by the swipe (iPad 2: App Store's tile ended behind Books). A drag that STARTS in the strip's edge
// zone (20 pt) is refused while our engine runs: the edge swipe does nothing, as on a Mac.
// While the Mac Switcher's view is open or a desktop is sliding in, Stage Manager's own window gestures (system gestures: they see the touches under
// our full-screen view) do not begin -- a tap on a thumbnail also brought the window under it forward (iPad 2: Books came forward, then the picked
// Stocks), and a drag over a thumbnail could have moved or resized the window beneath. The Home gesture stays.
static BOOL DMSMOverWindows(void) { return DMSMFree() && (gMSWOpen || gMSWSwitching); }
// While one of our menus is open, Stage Manager's tap that brings a window forward does not begin either: a tap on a Window menu row over another
// window also brought that window forward first, and the menu's layout then went to it (1.3.4 logic test P1, iPad 2: "Bottom Left" for Settings
// moved Clock). The menu takes the touch, as a Mac menu does.
// One of our menus, cards or dialogs is open on that screen -- its catch-all takes every point there: the iPad's menu window with an overlay in it,
// or an external display's menu window shown (Stage Manager extended, 16+). Only that screen's gestures are refused for it: a menu on the TV
// has no catch-all on the iPad, and refused every window of the iPad's own screen, and the other way round (review 1.8.4 P3-L3).
static UIScreen *DMSMGestureScreen(id g) { UIView *v = [g isKindOfClass:[UIGestureRecognizer class]] ? ((UIGestureRecognizer *)g).view : nil; return v.window.screen ?: [UIScreen mainScreen]; }
static UIScreen *DMSMTouchScreen(id t) { return ([t isKindOfClass:[UITouch class]] ? ((UITouch *)t).window.screen : nil) ?: [UIScreen mainScreen]; }
static BOOL DMSMOurMenuOpenOn(UIScreen *screen) {
    UIScreen *main = [UIScreen mainScreen];
    if (!screen) screen = main;
    if (gMenuWindow && !gMenuWindow.hidden && gOverlay && (gMenuWindow.screen ?: main) == screen) return YES;
    for (UIWindow *w in gExtMenuWindows) if (!w.hidden && (w.screen ?: main) == screen) return YES;
    return NO;
}
static BOOL (*o_SMTapForwardBegin)(id, SEL, id), (*o_SMLiveResizeBegin)(id, SEL, id);
// A touch or click on one of our traffic lights is the light's, never Stage Manager's tap-to-front: a window behind another, minimized with its
// yellow light, was first brought in front by that tap (SpringBoard's own "DismissSwitcherNoninteractive" activation on the touch's end, just
// before the light's action) and then shrank into the Dock from in front -- a raise and a jump (A12Z 18.5, 24 Oct). Close and minimize act in place.
static BOOL DMSMScreenPointOnOurLights(CGPoint sp, UIScreen *screen) {
    for (DMSMTitleBar *bar in gSMBars.allObjects) {
        if (!bar.window || bar.hidden || bar.alpha < 0.01 || (bar.window.screen ?: [UIScreen mainScreen]) != screen) continue;
        for (UIButton *b in bar.lights) {
            if (b.hidden || b.alpha < 0.01 || !b.userInteractionEnabled) continue;
            CGPoint p = [b convertPoint:sp fromCoordinateSpace:screen.coordinateSpace];
            if (CGRectContainsPoint(CGRectInset(b.bounds, -4.0, -4.0), p)) return YES;
        }
    }
    return NO;
}
static BOOL DMSMTouchOnOurLights(UITouch *t) {
    UIWindow *w = t.window;
    if (!w || !gSMBars.count) return NO;
    UIScreen *screen = w.screen ?: [UIScreen mainScreen];
    return DMSMScreenPointOnOurLights([w convertPoint:[t locationInView:w] toCoordinateSpace:screen.coordinateSpace], screen);
}
static BOOL DMSMGestureOnOurLights(UIGestureRecognizer *g) {
    UIView *v = [g isKindOfClass:[UIGestureRecognizer class]] ? g.view : nil;
    if (!v.window || !gSMBars.count) return NO;
    UIScreen *screen = v.window.screen ?: [UIScreen mainScreen];
    return DMSMScreenPointOnOurLights([v convertPoint:[g locationInView:v] toCoordinateSpace:screen.coordinateSpace], screen);
}
static BOOL DMSMTapForwardBegin(id self, SEL _cmd, id g) {
    if (DMSMOverWindows()) return NO;
    if (DMSMFree() && DMSMGestureOnOurLights(g)) return NO;   // (our lights: the light's own action, in place)
    if (DMSMFree() && DMSMGestureOnMenuBar(g)) { DM_FEATURE_MARK("sm-menubar-tap-not-forward"); return NO; }   // (the menu bar's: DMSMScreenPointOnMenuBar)
    if (DMSMFree() && DMSMGestureOnDock(g)) { DM_FEATURE_MARK("sm-dock-tap-not-forward"); return NO; }   // (the Dock's: DMSMScreenPointOnDock, GitHub #20)
    if (DMSMFree() && DMSMGestureFullScreenOwn(g)) return NO;   // (a full-screen window stays behind the windows over it: DMSMFullScreenActivate at our lift)
    if (DMSMFree() && DMSMOurMenuOpenOn(DMSMGestureScreen(g))) { DM_FEATURE_MARK("sm-menu-tap-not-forward"); return NO; }
    if (DMSMFree() && MSBDGuidedAccessActive()) return NO;   // (a Guided Access session: no other window comes forward -- 1.3.7, audit M-7)
    return o_SMTapForwardBegin(self, _cmd, g);
}
// (the same at touch-down: the recogniser is asked whether it begins only when the tap ends -- by then a row's action may have closed the menu; a
//  touch that starts while one of our menus is open, or over the Mac Switcher's view, never reaches it. 1.3.5 logic test R2-N1)
static BOOL (*o_SMTapForwardTouch)(id, SEL, id, id);
static BOOL DMSMTapForwardTouch(id self, SEL _cmd, id g, id touch) {
    if (DMSMOverWindows() || (DMSMFree() && (DMSMOurMenuOpenOn([touch isKindOfClass:[UITouch class]] ? DMSMTouchScreen(touch) : DMSMGestureScreen(g)) || MSBDGuidedAccessActive()))) return NO;
    if (DMSMFree() && [touch isKindOfClass:[UITouch class]] && DMSMTouchOnOurLights(touch)) { DM_FEATURE_MARK("sm-lights-act-in-place"); return NO; }   // (the light's, in place)
    if (DMSMFree() && [touch isKindOfClass:[UITouch class]] && (DMSMTouchOnMenuBar(touch) || DMSMTouchFullScreenOwn(touch))) return NO;   // (the menu bar's; a full-screen window under windows: its own)
    if (DMSMFree() && [touch isKindOfClass:[UITouch class]] && DMSMTouchOnDock(touch)) {   // (the Dock's: DMSMScreenPointOnDock, GitHub #20)
        DM_FEATURE_MARK("sm-dock-touch-not-forward");
#if DEBUG   // (Apple's own answer to such a touch, read on the devices: 1 on 16.7.7, the window under the icon came forward; 0 on 17.5.1)
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog(@"[smchrome] a touch on the Dock: Stage Manager's tap-to-front left out");
#endif
        return NO;
    }
    return o_SMTapForwardTouch(self, _cmd, g, touch);
}
// (a pointer's click-down on a window behind brings it forward through its own gesture: not on our lights either)
static BOOL (*o_SMClickForwardBegin)(id, SEL, id);
static BOOL DMSMClickForwardBegin(id self, SEL _cmd, id g) {
    if (DMSMOverWindows() || (DMSMFree() && MSBDGuidedAccessActive())) return NO;   // (the Mac Switcher's view, a Guided Access session: no other window comes forward, as with a finger's tap -- 660)
    if (DMSMFree() && (DMSMGestureOnOurLights(g) || DMSMGestureOnMenuBar(g))) return NO;   // (our lights, the menu bar)
    if (DMSMFree() && DMSMGestureOnDock(g)) { DM_FEATURE_MARK("sm-dock-click-not-forward"); return NO; }   // (the Dock's, GitHub #20)
    if (DMSMFree() && DMSMOurMenuOpenOn(DMSMGestureScreen(g))) { DM_FEATURE_MARK("sm-menu-click-not-forward"); return NO; }   // (one of our menus open: the click is the menu's, as a finger's tap)
    if (DMSMFree() && DMSMGestureFullScreenOwn(g)) {   // (a full-screen window under windows: it stays behind them and becomes the active one, as with a finger's tap)
        NSString *k = [DMSMFullScreenUnderWindows() copy];
        if (k && ![k isEqualToString:gSMFullActive]) dispatch_async(dispatch_get_main_queue(), ^{ DMSMFullScreenActivate(k); });
        return NO;
    }
    return o_SMClickForwardBegin(self, _cmd, g);
}
static BOOL DMSMLiveResizeBegin(id self, SEL _cmd, id g) {   // (the Mac Switcher's view; one of our menus open: the touch is the menu's, as for the window drag below)
    if (DMSMOverWindows()) return NO;
    if (DMSMFree() && DMSMOurMenuOpenOn(DMSMGestureScreen(g))) { DM_FEATURE_MARK("sm-menu-no-live-resize"); return NO; }
    if (DMSMFree() && DMSMGestureStartOnDock(g)) { DM_FEATURE_MARK("sm-dock-no-live-resize"); return NO; }   // (begun on the Dock over a window's corner: the Dock's, GitHub #20)
    return o_SMLiveResizeBegin(self, _cmd, g);
}
// Split View's divider: SpringBoard's own gate for it (read on 18.5; the same method on 16.7.7 and 17.5.1) takes a touch in a 44 x 84 pt box at the middle of the seam
// between the primary and the side window, and never asks whether those two are Stage Manager's. One finger there, on two windows side by side, began Split View's
// resize on a stage: its layout for "no app" followed and the iPad stood on the Home Screen (P24). A stage has no divider: not while our engine runs.
static BOOL (*o_SMDividerTouch)(id, SEL, id, id);
static BOOL DMSMDividerTouch(id self, SEL _cmd, id g, id touch) {
    if (!DMSMFree()) return o_SMDividerTouch(self, _cmd, g, touch);
#if DEBUG
    if (DMTestFlag("/tmp/macstatusbar-debug") && o_SMDividerTouch(self, _cmd, g, touch)) DMLog(@"[smchrome] a touch at Split View's divider between two windows of a stage: left out");
#endif
    DM_FEATURE_MARK("sm-no-divider-resize");
    return NO;
}
// Stage Manager's window drag takes a touch on the top card that holds the point and begins in that card's top part, up to the screen's edge above it (-[SBFluidSwitcherGestureManager
// _shouldSplitViewApplicationUnpinGesture:receiveTouch:], read on 18.5; a full-screen Clock there: down to some 105 pt, its toolbar, sideways too), knowing nothing of the menu bar over it
// or of the windows we keep in front of it. Three kinds of touch stay out of it from their start: one on the menu bar (above), one on a full-screen window under windows, which stays
// behind them (DMSMFullScreenUnderWindows, as with Stage Manager's tap and click): it could not move there, the drag only brought it over them, also when the slide began just under the
// bar -- and any touch while one of our menus, cards or dialogs is open on its screen (DMSMOurMenuOpenOn): our menu window's catch-all takes every point there, so the touch is the menu's, as Stage
// Manager's tap-to-front already leaves it (1.3.5) and as on the other engines, whose windows never see it. The system gesture window sees every touch all the same: dragging the Now
// Playing card's scrubber over a window's top part moved that window and did not seek (1.8.4 device pass, A12Z 18.5). A full-screen window with none in front keeps Apple's drag, and a
// plain window behind another its own (it moves with the finger, as a window dragged on a Mac comes forward). At the touch, not at the begin question: that comes after the recogniser's
// hysteresis (10 pt outside the card's top edge), and its translation no longer leads to where the finger went down.
static BOOL DMSMWindowDragLeavesTouch(id manager, UIGestureRecognizer *g, UITouch *t) {
    if (!t || !g || !DMSMFree() || !DMSMIsWindowDrag(manager, g)) return NO;
    BOOL onBar = DMSMTouchOnMenuBar(t), own = !onBar && DMSMTouchFullScreenOwn(t);
    BOOL menu = !onBar && !own && DMSMOurMenuOpenOn(DMSMTouchScreen(t));   // (one of our menus, cards or dialogs is open on its screen: every touch there is its own, see above)
    BOOL dock = !onBar && !own && !menu && DMSMTouchOnDock(t);   // (a touch on the Dock over a window's top part: the Dock's, GitHub #20)
    if (dock) { DM_FEATURE_MARK("sm-dock-drag-not-window"); if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog(@"[smchrome] a touch on the Dock: Stage Manager's window drag left out"); return YES; }
    if (onBar) DM_FEATURE_MARK("sm-menubar-drag-not-window");
    if (own) DM_FEATURE_MARK("sm-full-screen-no-window-drag");
    if (menu) DM_FEATURE_MARK("sm-menu-drag-not-window");
    if ((onBar || own || menu) && DMTestFlag("/tmp/macstatusbar-debug"))
        DMLog(onBar ? @"[smchrome] a touch on the menu bar: Stage Manager's window drag left out" : own ? @"[smchrome] a touch on a full-screen window under windows: Stage Manager's window drag left out"
                    : @"[smchrome] a touch while one of our menus or cards is open: Stage Manager's window drag left out");
    return onBar || own || menu;
}
static BOOL (*o_SMUnpinBegin)(id, SEL, id);
static BOOL DMSMUnpinBegin(id self, SEL _cmd, id g) {
    if (DMSMOverWindows()) return NO;
    CGPoint start = CGPointMake(NAN, NAN); UIScreen *scr = nil;
    if (DMSMFree() && [g isKindOfClass:[UIPanGestureRecognizer class]] && ((UIGestureRecognizer *)g).view) {
        UIPanGestureRecognizer *pan = g;
        CGPoint now = [pan locationInView:pan.view], moved = [pan translationInView:pan.view];
        scr = pan.view.window.screen ?: [UIScreen mainScreen];
        start = [pan.view convertPoint:CGPointMake(now.x - moved.x, now.y - moved.y) toCoordinateSpace:scr.coordinateSpace];
        if (start.x <= 20.0) { DM_FEATURE_MARK("sm-no-edge-window-drag"); return NO; }
        if (DMSMScreenPointOnMenuBar(start, scr)) { DM_FEATURE_MARK("sm-menubar-drag-not-window"); return NO; }   // (a slide along the menu bar: the bar's)
    }
    BOOL r = o_SMUnpinBegin(self, _cmd, g);
    if (r) DMSMAppleDragBegins(start, scr);   // (1.8.9, B114: the window it drags, for a window let go past an edge -- DMSMAppleDragNote)
    return r;
}
// The strip is hidden while our engine runs (prefersStripHidden), but a stage LEAVING the screen still went into it: its window cards and app icons
// flew from their places to the strip's slot past the left edge, fading in (1.4 logic test I-5 / O-1: at the window cap the full desktop's stage
// showed as a small group at the left edge for a moment after the live slide to the new desktop). The strip takes the left stage in some 260 ms
// after the new stage is drawn -- iPad 2 drawlog 8 Oct: the cards came back 48 x 107 at x 110 -> -7 -> -37, opacity 0.41 -> 0.77, after the
// switch had already seen the new desktop stand still -- so no waiting covers it every time. A hidden strip draws none of its stages: the
// strip's own opacity answers (each window card, the icons and titles under them) are 0 for every stage that is not the one on the stage.
// Optional (not in the start-up check): another name or signature leaves the strip's drawing as Apple has it, and says so.
static double (*o_SMStripOpacity)(id, SEL, long long, id, unsigned long long), (*o_SMStripIconOpacity)(id, SEL, unsigned long long);
static SEL gSMStripOnStageSel, gSMStripEffSel, gSMStripLayoutsSel;
static BOOL DMSMStripOffStage(id mod, id al) {   // (an app layout of the strip's that is not on the stage, as the strip itself sees it)
    if (!al) return NO;
    id on = ((id (*)(id, SEL))objc_msgSend)(mod, gSMStripOnStageSel);
    if (on && [on isEqual:al]) return NO;
    return !((BOOL (*)(id, SEL, id))objc_msgSend)(mod, gSMStripEffSel, al);
}
#if DEBUG
static BOOL DMSMStripDebugApple(void) { return DMTestFlag("/tmp/msb-sm-stripdraw"); }   // (debug A/B of I-5: the strip's stages drawn as Apple has it)
static void DMSMStripDebugLog(NSString *what, double o) {
    static CFTimeInterval last[2];   // (cards and icons each their own pace: a layout pass asks both)
    int k = [what hasSuffix:@"title"] ? 1 : 0;
    if (!DMTestFlag("/tmp/msw-sm-drawlog") || CACurrentMediaTime() - last[k] < 0.05) return;
    last[k] = CACurrentMediaTime();
    DMLog([NSString stringWithFormat:@"[smstrip] %@ not drawn (Apple's opacity %.2f)", what, o]);
}
#else
#define DMSMStripDebugApple() NO
#define DMSMStripDebugLog(...) do {} while (0)
#endif
// Recent Apps with Left-Edge Swipe (1.8.4.2): while a swipe has the strip out, its stages are drawn as Apple has them (the two hooks here hide them only for a strip that stays hidden: the
// strip came out empty, review 1.8.4.2 H1, iPad 2). Out or not is the strip's own place: a swipe's reveal starts at the place it has when the gate opens; it is over once the strip is back there.
static BOOL DMSMStripPresentedFor(id stage);   // (below: Stage Manager's own answer, where it has one, from the switcher of that stage's display)
static BOOL DMSMStripIsRevealed(id mod, id al) {
    if (!gSMStripSwipe) { gSMStripRevealing = NO; return NO; }
    // (a strip a swipe brought out and Stage Manager now presents: out, whatever its place says -- on 18.5 the place was back at once while Stage
    //  Manager still presented it, so its cards were not drawn, A12Z s02, 10 Nov. Asked of the display the stage al is on: the other display's
    //  strip stays hidden, and a stage leaving it is not drawn going into it, review 1.8.4.4 L4)
    if (DMSMStripPresentedFor(al)) return YES;
    if (!gSMStripRevealing) return NO;
    static SEL originSel; if (!originSel) originSel = NSSelectorFromString(@"_appStripOriginX");
    Method m = class_getInstanceMethod(object_getClass(mod), originSel);
    if (!m || strcmp(method_getTypeEncoding(m) ?: "", "d16@0:8") != 0) {   // (no such place here: the swipe's first 30 s)
        if (CACurrentMediaTime() - gSMStripRevealAt > 30.0) gSMStripRevealing = NO;
        return gSMStripRevealing;
    }
    double x = ((double (*)(id, SEL))objc_msgSend)(mod, originSel);
    if (!gSMStripBaseKnown) { gSMStripBaseKnown = YES; gSMStripBaseX = x; }
    if (x > gSMStripBaseX + 1.0) gSMStripRose = YES;
    else if (gSMStripRose || CACurrentMediaTime() - gSMStripRevealAt > 3.0) { gSMStripRevealing = NO; DMLog(@"[smengine] the strip is hidden again"); }
    return gSMStripRevealing;
}
// A strip a swipe brought out stays out until something ends it. Stage Manager ends it in -[SBFluidSwitcherViewController eventSource:userTouchedApplication:]
// -- a touch in an app: it clears the switcher's strips presentation and lays the stage out again without the strip (18.5's SpringBoard.framework, read
// 10 Nov) -- and through a strip card's own tap. Our engine adds surfaces Stage Manager knows nothing of: the desktop, the Dock's touches outside every
// window, the menu bar, our title bars and lights, our menus and keys, the Mac Switcher. A touch or action there left the strip presented, so:
//  - on 18.5 a window closed with our light (or a key, a menu) while the strip was out ended in SpringBoard's own assertion: the closing modifier asks
//    -[SBFullScreenContinuousExposeSwitcherModifier frameForLayoutRole:inAppLayout:withBounds:], which, while the strip is presented over a hidden strip
//    (continuousExposeStripProgress 1, prefersStripHidden), finds the window's item in the auto-layout space of the stage that contains it -- after
//    the close that stage no longer has it, and -[SBContinuousExposeAutoLayoutSpace autoLayoutItemForDisplayItem:] asserts (A12Z z04, 10 Nov 05:57);
//  - a tap on the empty desktop left the strip out (iPad 2, 1.8.4.3's Low).
// They now end it as a touch in an app does: Apple's own method, which reads none of its arguments. Only with the switch on, only where both methods
// are there as read; else nothing changes.
static NSHashTable *gSMSwitcherVCs;   // (the switchers that asked prefersStripHidden: one per display)
static void DMSMNoteSwitcherVC(id vc) {
    if (!vc) return;
    if (!gSMSwitcherVCs) gSMSwitcherVCs = [NSHashTable weakObjectsHashTable];
    if (![gSMSwitcherVCs containsObject:vc]) [gSMSwitcherVCs addObject:vc];
}
static SEL gSMStripProgSel, gSMStripTouchedSel;
static BOOL DMSMStripEndKnown(void) {
    static int ok = -1;
    if (ok >= 0) return ok;
    Class c = objc_getClass("SBFluidSwitcherViewController");
    gSMStripProgSel = NSSelectorFromString(@"continuousExposeStripProgress"); gSMStripTouchedSel = NSSelectorFromString(@"eventSource:userTouchedApplication:");
    Method mp = c ? class_getInstanceMethod(c, gSMStripProgSel) : NULL, mt = c ? class_getInstanceMethod(c, gSMStripTouchedSel) : NULL;
    ok = mp && mt && [DMSMSigOfMethod(mp) isEqualToString:DMSMExpect(@encode(double), NULL)] && [DMSMSigOfMethod(mt) isEqualToString:DMSMExpect(@encode(void), @encode(id), @encode(id), NULL)];
    if (!ok) DMLog(DMNewOS() ? @"[smengine] the strip's end on an app touch is not as expected here: Recent Apps with Left-Edge Swipe leaves the strip hidden on this iPadOS (a strip nothing of ours can put away is 18.5's assertion on a window closed under it)"
                             : @"[smengine] the strip's end on an app touch is not as expected here: a strip a swipe brought out stays until Stage Manager ends it");
    return ok;
}
// (stage: only the switcher of the display that stage is on, each display has a strip of its own (review 1.8.4.4 L4); nil: any display's. A switcher
//  on no screen now counts for every display, as before)
static BOOL DMSMStripPresentedFor(id stage) {
    if (!gSMStripSwipe || !gSMSwitcherVCs.count || !DMSMStripEndKnown()) return NO;
    for (id vc in gSMSwitcherVCs.allObjects) {
        if (!(((double (*)(id, SEL))objc_msgSend)(vc, gSMStripProgSel) > 0.0)) continue;
        UIScreen *sc = stage && [vc isKindOfClass:[UIViewController class]] ? ((UIViewController *)vc).viewIfLoaded.window.screen : nil;
        if (!sc) return YES;
        id identity = DMSMStageDisplayIdentity(stage);
        if (sc == [UIScreen mainScreen] ? DMSMIsMainIdentity(identity) : (identity && [identity isEqual:DMSMIdentityOfScreen(sc)])) return YES;
    }
    return NO;
}
static BOOL DMSMStripPresented(void) { return DMSMStripPresentedFor(nil); }
// YES: a strip was out, and it was asked to go. Gone or not is Stage Manager's own answer after the ask (DMSMStripPresented): its end may run its
// course, and an iPadOS whose end reads the app it is given may do nothing (review 1.8.4.4 M1); the log says which. While the swipe's finger is
// still on the strip it is not asked (DMSMStripSwipeHeld): YES all the same, the strip is out -- unless forced (a window SpringBoard removes can't
// wait for the finger: review 1.8.4.5 L1). Still presented right after the ask on 17 or 18: the swipe stops for this build (DMSMStripNoteSlowEnd, M1).
static BOOL DMSMStripPresentationEndEx(NSString *why, BOOL force) {
    if (!DMSMFree() || !gSMStripSwipe || !gSMSwitcherVCs.count || !DMSMStripEndKnown()) return NO;
    BOOL out = NO, asked = NO, held = !force && DMSMStripSwipeHeld();
    for (id vc in gSMSwitcherVCs.allObjects) {
        double p = ((double (*)(id, SEL))objc_msgSend)(vc, gSMStripProgSel);
        if (!(p > 0.0)) continue;
        out = YES;
        if (held) continue;
        ((void (*)(id, SEL, id, id))objc_msgSend)(vc, gSMStripTouchedSel, nil, nil);
        asked = YES;
    }
    if (!asked) return out;
    gSMStripRevealing = NO;
    DM_FEATURE_MARK("sm-strip-ended-by-ours");
    BOOL still = DMSMStripPresented();
    DMLog([NSString stringWithFormat:@"[smengine] the strip a swipe brought out %@ (%@), as a touch in an app puts it away", still ? @"is asked to go, Stage Manager still presents it" : @"is put away", why ?: @"?"]);
    if (still) DMSMStripNoteSlowEnd(why);
    return YES;
}
MSBD_STAGE_MODULE_SHARED BOOL DMSMStripPresentationEnd(NSString *why) { return DMSMStripPresentationEndEx(why, NO); }
// A window action SpringBoard lays out (a close, a minimize, a move to the other display) never runs under a presented strip (review 1.8.4.4 M1): the
// strip is asked to go first, and while Stage Manager still presents it (its end running its course, an iPadOS whose end does not take) the action
// waits, a quarter second at a time, and runs once the strip is gone. Still out a second later: the action is left, and the log says so (on 18.5 a
// close under it ended in SpringBoard's own assertion, A12Z z04: a click lost is the lesser harm). Asked for again while it waits (a second click on
// the light): one action, as DMSMAfterGestureUsers has it. NO: no strip is out (never with the switch off or another engine), the caller goes on.
static NSMutableSet<NSString *> *gSMStripWaiting;   // (the actions waiting for the strip to go, by name)
// (step: the quarter seconds waited with no finger on the strip, the second counts from the finger's lift, L1; ticks: all of them, 30 s at most)
static void DMSMStripWaitStep(NSString *what, dispatch_block_t act, int step, int ticks) {
    BOOL held = DMSMStripSwipeHeld();
    DMSMStripPresentationEnd(what);   // (asked again: the first ask may not have taken, or the swipe's finger was still on it)
    if (!DMSMStripPresented()) {
        [gSMStripWaiting removeObject:what];
        DMLog([NSString stringWithFormat:@"[smengine] %@: the strip is gone (%.2f s), it goes ahead", what, ticks * 0.25]);
        act();
        return;
    }
    if ((!held && step >= 4) || ticks >= 120) {
        [gSMStripWaiting removeObject:what];
        DM_FEATURE_MARK("sm-strip-action-left"); MSBDWin_DMWindowActionLeft(what);
        DMLog([NSString stringWithFormat:@"[smengine] %@: Stage Manager still presents the strip %.2f s after it was asked to go: left (SpringBoard can't lay out a window leaving under it)", what, ticks * 0.25]);
        return;
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSMStripWaitStep(what, act, held ? step : step + 1, ticks + 1); });
}
// SpringBoard's own window removals put a presented strip away first too. Our window actions wait for the strip (DMSMStripHoldsBack), but SpringBoard
// removes windows on its own: iPadOS's Command-W (the app asks for its scene's end), an app ending its scene, the switcher's delete, a force quit. On
// 17.5.1 a Command-W with the strip out ended in the same assertion as 18.5's (s05, 10 Nov 14:12: -[SBContinuousExposeAutoLayoutSpace
// autoLayoutItemForDisplayItem:] from -[SBWindowDeleteSwitcherModifier frameForLayoutRole:inAppLayout:withBounds:], under -[SBFluidSwitcherViewController
// performTransitionWithContext:animated:completion:] in the block of -animationControllerForTransitionRequest:). Every one of them is a workspace
// transition whose request names the leaving scenes (-[SBWorkspaceTransitionRequest applicationContext] -entitiesWithRemovalContexts: what
// -[SBMainSwitcherControllerCoordinator transitionEventForContext:identifier:phase:animated:] turns into the event's removal contexts, and those into the
// window-delete modifier), and the switcher is asked for that transition's animation before any of it is laid out. There the strip is put away as a
// touch in an app puts it away (DMSMStripPresentationEnd: Stage Manager's own end, which clears the presentation at once), so the delete's layout runs
// with no strip presented, as with Apple's own UI, where every close begins with a touch in the app or on the strip. Only with the switch on, the
// engine ours and a strip out; a request of another kind, or accessors not there, leave the transition as it was (and are said once).
// (the number of leaving scenes the request names, read as the other removal readers read them: DMSMPlacesInClose; 0 for a request of another kind
//  or none named. Both accessors are checked once at install, DMSMHookStripRemovalEnd: review 1.8.4.5 L3)
static NSUInteger DMSMRequestRemovals(id request) {
    static SEL ac, ents; if (!ac) { ac = NSSelectorFromString(@"applicationContext"); ents = NSSelectorFromString(@"entitiesWithRemovalContexts"); }
    id ctx = [request respondsToSelector:ac] && DMSMSigOK(request, ac, DMSMSigObj(), "applicationContext") ? ((id (*)(id, SEL))objc_msgSend)(request, ac) : nil;
    if (!ctx) return 0;
    id list = [ctx respondsToSelector:ents] && DMSMSigOK(ctx, ents, DMSMSigObj(), "entitiesWithRemovalContexts") ? ((id (*)(id, SEL))objc_msgSend)(ctx, ents) : nil;
    return [list isKindOfClass:[NSArray class]] ? [list count] : 0;
}
static id DMSMAnimForRequest(id self, SEL _cmd, id request) {
    // (17 and 18 only: 16 ran 1.8.4.4 without it, a Command-W under the strip there does no harm, review 1.8.4.5 L4)
    if (DMSMFree() && DMNewOS() && gSMStripSwipe && DMSMStripPresented()) {
        NSUInteger n = DMSMRequestRemovals(request);
        if (!n) DMLog(@"[smengine] a transition under the strip names no leaving scene: left as it is");   // (review 1.8.4.5 L2: which ones)
        else {
            DM_FEATURE_MARK("sm-strip-ended-before-removal");
            gSMStripRemovalUntil = CACurrentMediaTime() + 1.0;
            // (the swipe's finger still on the strip: its gesture is cancelled, so its lift can't bring the strip out again under the delete, L1)
            UIGestureRecognizer *g = gSMStripRevealGesture;
            if (g && DMSMStripSwipeHeld()) { g.enabled = NO; g.enabled = YES; }
            DMSMStripPresentationEndEx([NSString stringWithFormat:@"a window SpringBoard removes, %lu leaving", (unsigned long)n], YES);
            if (DMSMStripPresented()) DMLog(@"[smengine] a window SpringBoard removes: Stage Manager still presents the strip after it was asked to go");
        }
    }
    return o_SMAnimForRequest(self, _cmd, request);
}
static void DMSMHookStripRemovalEnd(void) {
    Class c = objc_getClass("SBFluidSwitcherViewController");
    SEL s = NSSelectorFromString(@"animationControllerForTransitionRequest:");
    Method m = c ? class_getInstanceMethod(c, s) : NULL;
    // (and the request's leaving scenes readable as read: without them every removal would read "none" and the strip stay out under it, so no hook,
    //  and on 17 and 18 the swipe brings nothing out: review 1.8.4.5 L3)
    Class rq = objc_getClass("SBWorkspaceTransitionRequest"), cx = objc_getClass("SBWorkspaceApplicationSceneTransitionContext");
    Method ma = rq ? class_getInstanceMethod(rq, NSSelectorFromString(@"applicationContext")) : NULL;
    Method me = cx ? class_getInstanceMethod(cx, NSSelectorFromString(@"entitiesWithRemovalContexts")) : NULL;
    if (!m || ![DMSMSigOfMethod(m) isEqualToString:DMSMExpect(@encode(id), @encode(id), NULL)]
        || !ma || ![DMSMSigOfMethod(ma) isEqualToString:DMSMSigObj()] || !me || ![DMSMSigOfMethod(me) isEqualToString:DMSMSigObj()]) {
        DMLog(@"[smengine] the switcher's transition animation or a request's leaving scenes are not as expected here: SpringBoard's own window removals don't put a swipe's strip away first");
        return;
    }
    MSHookMessageEx(c, s, (IMP)DMSMAnimForRequest, (IMP *)&o_SMAnimForRequest);
}
MSBD_STAGE_MODULE_SHARED BOOL DMSMStripHoldsBack(NSString *what, dispatch_block_t act) {
    if (!DMSMFree() || !act) return NO;
    DMSMStripPresentationEnd(what);
    if (!DMSMStripPresented()) return NO;
    if (!gSMStripWaiting) gSMStripWaiting = [NSMutableSet set];
    if ([gSMStripWaiting containsObject:what]) { DMLog([NSString stringWithFormat:@"[smengine] %@: asked for again while it waits for the strip to go: one action", what]); return YES; }
    NSString *w = [what copy];
    dispatch_block_t a = [act copy];
    [gSMStripWaiting addObject:w];
    DM_FEATURE_MARK("sm-strip-action-waits");
    BOOL held = DMSMStripSwipeHeld();
    DMLog([NSString stringWithFormat:@"[smengine] %@: Stage Manager still presents the strip%@, it waits for the strip to go", w, held ? @" (its swipe's finger is on it)" : @""]);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSMStripWaitStep(w, a, held ? 0 : 1, 1); });
    return YES;
}
#if DEBUG
static NSString *DMSMStripStateText(void) {
    NSMutableString *t = [NSMutableString stringWithFormat:@"switch %d, ours revealing %d, swipe's finger on it %d, end known %d;", gSMStripSwipe, gSMStripRevealing, DMSMStripSwipeHeld(), gSMSwitcherVCs.count ? DMSMStripEndKnown() : -1];
    for (id vc in gSMSwitcherVCs.allObjects) {
        double p = DMSMStripEndKnown() ? ((double (*)(id, SEL))objc_msgSend)(vc, gSMStripProgSel) : -1;
        UIScreen *sc = [vc isKindOfClass:[UIViewController class]] ? ((UIViewController *)vc).view.window.screen : nil;
        [t appendFormat:@" switcher %p (%@) strip progress %.2f;", vc, sc == [UIScreen mainScreen] ? @"iPad" : sc ? @"other screen" : @"no screen", p];
    }
    return t;
}
#endif
// A finger, pointer or pencil that comes down on one of our surfaces outside Stage Manager's own window: the Home Screen and desktop, the Dock, the menu
// bar, our menus. A touch on a strip card or in an app is Stage Manager's own (the app's ends the strip there already). Not our title bars: the stage
// stands aside for a presented strip, and ending it at the touch slid the window back from under the finger, so a tap on a light missed it (A12Z s03,
// 10 Nov); a light's action ends the strip itself, just before it acts (DMSMWindowActionAs).
static void DMSMStripTouch(UIEvent *event) {
    if (!gSMStripSwipe || !gSMSwitcherVCs.count) return;
    for (UITouch *t in event.allTouches) {
        if (t.phase != UITouchPhaseBegan) continue;
        UIWindow *w = t.window;
        if (!w) continue;   // (none of our surfaces: each is a window. SpringBoard has such touches (DMSMTouchTarget), and one may be a strip card's copy, review 1.8.4.4 L5)
        NSString *wc = NSStringFromClass([w class]);
        // (the system gestures' own copy of a touch says nothing of where it landed: a strip card's tap has one too, and the card must stay Stage
        //  Manager's -- A12Z s02, 10 Nov; a touch in an app reaches SpringBoard only as that copy, and Stage Manager ends the strip for it itself)
        if ([wc isEqualToString:@"_UISystemGestureWindow"]) continue;
        if ([wc isEqualToString:@"SBMainSwitcherWindow"]) continue;
        NSString *where = [NSString stringWithFormat:@"a touch in %@", wc];
        dispatch_async(dispatch_get_main_queue(), ^{ DMSMStripPresentationEnd(where); });
        return;
    }
}
static double DMSMStripOpacity(id self, SEL _cmd, long long role, id al, unsigned long long i) {
    double o = o_SMStripOpacity(self, _cmd, role, al, i);
    if (o > 0.0 && DMSMFree() && !DMSMStripDebugApple() && !DMSMStripIsRevealed(self, al) && DMSMStripOffStage(self, al)) {
        DM_FEATURE_MARK("sm-strip-stages-not-drawn");
        DMSMStripDebugLog([NSString stringWithFormat:@"stage %p window card (role %lld)", al, role], o);
        return 0.0;
    }
    return o;
}
static double DMSMStripIconOpacity(id self, SEL _cmd, unsigned long long i) {
    double o = o_SMStripIconOpacity(self, _cmd, i);
    if (o <= 0.0 || !DMSMFree() || DMSMStripDebugApple()) return o;
    NSArray *als = ((id (*)(id, SEL))objc_msgSend)(self, gSMStripLayoutsSel);
    id al = [als isKindOfClass:[NSArray class]] && i < als.count ? als[i] : nil;
    if (DMSMStripIsRevealed(self, al) || !al || !DMSMStripOffStage(self, al)) return o;
    DMSMStripDebugLog([NSString stringWithFormat:@"stage %p icons and title", als[i]], o);
    return 0.0;
}
static void DMSMHookStripItems(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class c = objc_getClass("SBStripContinuousExposeSwitcherModifier");
    SEL op = NSSelectorFromString(@"opacityForLayoutRole:inAppLayout:atIndex:"), io = NSSelectorFromString(@"titleAndIconOpacityForIndex:");
    gSMStripOnStageSel = NSSelectorFromString(@"appLayoutOnStage"); gSMStripEffSel = NSSelectorFromString(@"_isAppLayoutEffectivelyOnStage:");
    gSMStripLayoutsSel = NSSelectorFromString(@"appLayouts");
    Method mop = c ? class_getInstanceMethod(c, op) : NULL, mio = c ? class_getInstanceMethod(c, io) : NULL;
    Method mon = c ? class_getInstanceMethod(c, gSMStripOnStageSel) : NULL, meff = c ? class_getInstanceMethod(c, gSMStripEffSel) : NULL, mls = c ? class_getInstanceMethod(c, gSMStripLayoutsSel) : NULL;
    BOOL asked = [DMSMSigOfMethod(mon) isEqualToString:DMSMExpect(@encode(id), NULL)] && [DMSMSigOfMethod(meff) isEqualToString:DMSMExpect(@encode(BOOL), @encode(id), NULL)]
              && [DMSMSigOfMethod(mls) isEqualToString:DMSMExpect(@encode(id), NULL)];
    BOOL opOK = [DMSMSigOfMethod(mop) isEqualToString:DMSMExpect(@encode(double), @encode(long long), @encode(id), @encode(unsigned long long), NULL)];
    BOOL ioOK = [DMSMSigOfMethod(mio) isEqualToString:DMSMExpect(@encode(double), @encode(unsigned long long), NULL)];
    // (both or neither: cards gone with their icons left, or the other way round, would still show half a stage leaving)
    if (!asked || !opOK || !ioOK) { DMLog([NSString stringWithFormat:@"[smengine] the strip's drawing is not as expected here (stage %d, cards %d, icons %d): a leaving stage may show going into the hidden strip", asked, opOK, ioOK]); return; }
    MSHookMessageEx(c, op, (IMP)DMSMStripOpacity, (IMP *)&o_SMStripOpacity);
    MSHookMessageEx(c, io, (IMP)DMSMStripIconOpacity, (IMP *)&o_SMStripIconOpacity);
    DMLog(o_SMStripOpacity && o_SMStripIconOpacity ? @"[smengine] the hidden strip draws none of its stages (a leaving stage does not show going into it)" : @"[smengine] the strip's drawing could not be replaced");
}
static void DMSMHookStripReveal(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class gm = objc_getClass("SBFluidSwitcherGestureManager");
    NSString *want = DMSMExpect(@encode(BOOL), @encode(id), NULL);
    // (each gate on its own: a selector of another kind leaves only that gesture as Apple has it -- iPadOS 16.0 has the window drag's but not the
    //  strip's selector, and the drag gate was skipped with it, 1.3.5 logic test L5)
    {   // (the tap-forward gates, shouldBegin and touch-down: menus over windows, the Mac Switcher's view)
        SEL tf = NSSelectorFromString(@"_shouldBeginTapToBringItemContainerForwardGesture:");
        Method mtf = gm ? class_getInstanceMethod(gm, tf) : NULL;
        if (mtf && [DMSMSigOfMethod(mtf) isEqualToString:want]) MSHookMessageEx(gm, tf, (IMP)DMSMTapForwardBegin, (IMP *)&o_SMTapForwardBegin);
        else DMLog(@"[smengine] Stage Manager's tap-to-front gesture is not as expected here: menus over windows and the Mac Switcher's view leave it as Apple has it");
        SEL tt = NSSelectorFromString(@"_shouldTapToBringItemContainerForward:receiveTouch:");
        Method mtt = gm ? class_getInstanceMethod(gm, tt) : NULL;
        if (mtt && [DMSMSigOfMethod(mtt) isEqualToString:DMSMExpect(@encode(BOOL), @encode(id), @encode(id), NULL)]) MSHookMessageEx(gm, tt, (IMP)DMSMTapForwardTouch, (IMP *)&o_SMTapForwardTouch);
        SEL cd = NSSelectorFromString(@"_shouldBeginClickDownToBringItemContainerForwardGesture:");   // (the pointer's click-down to front: our lights act in place)
        Method mcd = gm ? class_getInstanceMethod(gm, cd) : NULL;
        if (mcd && [DMSMSigOfMethod(mcd) isEqualToString:want]) MSHookMessageEx(gm, cd, (IMP)DMSMClickForwardBegin, (IMP *)&o_SMClickForwardBegin);
    }
    {   // (the live resize gate: the Mac Switcher's view, our open menus)
        SEL lr = NSSelectorFromString(@"_shouldBeginLiveWindowResizeGesture:");
        Method mlr = gm ? class_getInstanceMethod(gm, lr) : NULL;
        if (mlr && [DMSMSigOfMethod(mlr) isEqualToString:want]) MSHookMessageEx(gm, lr, (IMP)DMSMLiveResizeBegin, (IMP *)&o_SMLiveResizeBegin);
        else DMLog(@"[smengine] Stage Manager's live window resize gesture is not as expected here: it may act under the Mac Switcher's view and our menus");
    }
    {   // (Split View's divider, which a stage does not have)
        SEL dv = NSSelectorFromString(@"_shouldSceneResizeGesture:receiveTouch:");
        Method mdv = gm ? class_getInstanceMethod(gm, dv) : NULL;
        if (mdv && [DMSMSigOfMethod(mdv) isEqualToString:DMSMExpect(@encode(BOOL), @encode(id), @encode(id), NULL)]) MSHookMessageEx(gm, dv, (IMP)DMSMDividerTouch, (IMP *)&o_SMDividerTouch);
        else DMLog(@"[smengine] Split View's divider gesture is not as expected here: a touch between two windows of a stage may begin it");
    }
    SEL s = NSSelectorFromString(@"_shouldBeginContinuousExposeStripRevealGesture:"), u = NSSelectorFromString(@"_shouldBeginSplitViewApplicationUnpinGesture:");
    Method m = gm ? class_getInstanceMethod(gm, s) : NULL, mu = gm ? class_getInstanceMethod(gm, u) : NULL;
    if (mu && [DMSMSigOfMethod(mu) isEqualToString:want]) MSHookMessageEx(gm, u, (IMP)DMSMUnpinBegin, (IMP *)&o_SMUnpinBegin);
    if (!m || ![DMSMSigOfMethod(m) isEqualToString:want]) { DMLog([NSString stringWithFormat:@"[smengine] the strip's reveal gesture is not as expected here: left as Apple has it%@", o_SMUnpinBegin ? @" (no window drag starts in its edge zone)" : @""]); return; }
    MSHookMessageEx(gm, s, (IMP)DMSMStripRevealBegin, (IMP *)&o_SMStripRevealBegin);
    DMLog([NSString stringWithFormat:@"[smengine] the strip's reveal gesture is held off while Stage Manager is the engine%@", o_SMUnpinBegin ? @" (and no window drag starts in its edge zone)" : @""]);
    DMSMHookStripRemovalEnd();
}
// Stage Manager keeps overlapping windows 48 pt short of each screen edge (and above its Dock): with our engine a window may be as big as the screen
// (Fill Screen, a window dragged to the edges), like a Mac window.
// The "recent stages" strip on the left: every Stage Manager layout pass asks the switcher (SBSwitcherModifier -prefersStripHidden forwards to
// it) -- the one source; the settings' _shouldPreferStripHidden... alone arrived as NO and the strip came back wherever windows left room for it
// (Apple's own test automation switches this same flag: setChamoisPrefersStripHidden). Our engine has no strip: the Dock is where apps are.
// The Dock with Apple's windows in an app (-[SBFullScreenContinuousExposeSwitcherModifier shouldConfigureInAppDockHiddenAssertion], SpringBoard.framework
// 0x308d34, iPad 2 16.7.7): hidden while the switcher thinks the software keyboard is up, or while the stage's windows together are taller than
// the screen minus the Dock (117.4) and its margin (15.5), whatever their place; else the "hide Dock" preference. Both misfire with our engine:
//  - "keyboard up" was set with no keyboard anywhere after a respring (fixed at its source: -_updateSoftwareKeyboardVisibleWithKeyboardShowing: below);
//  - the height rule assumes Apple's own layout; two windows tiled above the Dock span more than that and hid it.
// Our engine, like a Mac: the Dock stays, except while an app's keyboard is really on screen (Apple's flag, made reliable below), in native full
// screen (a window maximized or zoomed-to-fill over the screen: DMSMAttrsFullScreen), or when the preference hides it.
static BOOL DMSMStageHasFullScreenWindow(void) {
    NSDictionary *map = DMSMStageItemsMap(DMSMFrontStage());
    for (id it in map) {
        id a = map[it];
        if (DMSMAttrsFullScreen(a)) return YES;
    }
    return NO;
}
// A keyboard of the Dock's own -- the Downloads stack's search field, a text field in SBFloatingDockWindow -- is not an app's keyboard: hidden for
// it, the Dock took the Downloads panel with it the moment the panel's keyboard came up, so its search could never be typed in (17.5.1 with the
// Stage Manager engine, round 2 of the port: "keyboard up" -> "in-app Dock hidden 1 (keyboard 1)" -> "the Dock left the screen: the panel closes
// with it" within 0.1 s). Apple's flag counts every software keyboard; the Dock's own one is left out here.
static uint32_t gSMKeyboardOwnsGen = 1;
static BOOL DMSMDockOwnsKeyboard(void) {
    if (!gSMKeyboardShown) return NO;
    static CFTimeInterval cachedAt = -1.0; static uint32_t cachedGen = 0; static BOOL cachedVal = NO;
    CFTimeInterval now = CACurrentMediaTime();
    if (cachedGen == gSMKeyboardOwnsGen && now - cachedAt < 0.05) return cachedVal;
    BOOL ans = NO;
    Class dw = objc_getClass("SBFloatingDockWindow");
    if (dw) {
        SEL frSel = NSSelectorFromString(@"firstResponder");
        for (UIWindow *w in DMAllWindows()) {
            if (![w isKindOfClass:dw] || w.hidden || !w.isKeyWindow || ![w respondsToSelector:frSel]) continue;   // (and key: an app's keyboard while the search field
                                                                                                             //  stays first responder is the app's, logic test F5)
            id fr = ((id (*)(id, SEL))objc_msgSend)(w, frSel);
            if ([fr isKindOfClass:[UIResponder class]] && [fr isFirstResponder] && [fr conformsToProtocol:@protocol(UITextInput)]) { ans = YES; break; }
        }
    }
    cachedAt = now; cachedGen = gSMKeyboardOwnsGen; cachedVal = ans;
    return ans;
}
static NSHashTable *gSMSwitcherKBVCs;
static BOOL gSMKeyboardFromLook = NO;   // (gSMKeyboardShown came from DMSMKeyboardLook below, not from a notice)
static void DMSMSyncKeyboardDockLevel(void) {
    int dockSide = DMDockSideNow([UIScreen mainScreen].bounds.size);
    BOOL under = MSBDKeyboardSMDockUnder(DMSMFree(), gSMKeyboardShown, DMSMDockOwnsKeyboard(), dockSide);
    if (!under && !MSBDDockLevelHasReason(@"smKeyboard")) return;
    MSBDDockLevelSetReason(@"smKeyboard", under, kMSBDKeyboardSMDockLevel);
}
static BOOL DMSMUpdateKeyboardFromNotification(id n, CGRect *rawOut) {
    CGRect f = CGRectZero;
    if ([n isKindOfClass:[NSNotification class]]) { NSValue *v = ((NSNotification *)n).userInfo[UIKeyboardFrameEndUserInfoKey]; if ([v isKindOfClass:[NSValue class]]) f = v.CGRectValue; }
    if (rawOut) *rawOut = f;
    UIScreen *screen = [UIScreen mainScreen];
    CGSize scr = screen.bounds.size;
    CGRect g = [screen.fixedCoordinateSpace convertRect:f toCoordinateSpace:screen.coordinateSpace];
    BOOL docked = MSBDKeyboardNoteDocked(f, g, scr);
    if (!docked && MSBDKeyboardNoteForeignScene(f, g, scr)) {
        DMSMSyncKeyboardDockLevel();
        return gSMKeyboardShown;
    }
    gSMKeyboardShown = docked; gSMKeyboardFromLook = NO;
    gSMKeyboardOwnsGen++;
    gSMKeyboardFrame = docked ? MSBDKeyboardNoteOnScreen(f, g, scr) : CGRectZero;
    DMSMSyncKeyboardDockLevel();
    return docked;
}
// The keyboard's place said docked (or no longer) and no notice did: UIKit's record of the keyboard, read once this turn of the main thread is over --
// UIKit posts the place just before it changes that record (-[_UIRemoteKeyboards didHandleKeyboardChange:...], 16.7.7) -- decides (KeyboardDock.h
// MSBDKeyboardSMLook), and SpringBoard's switchers are told, so they decide the Dock again.
static BOOL gSMKeyboardSaid = NO, gSMKeyboardLookDue = NO;
static void DMSMKeyboardLook(void) {
    gSMKeyboardLookDue = NO;
    if (!DMSMFree()) return;
    CGRect f = CGRectZero, g = CGRectZero;
    BOOL on = DMRemoteKeyboardRects(&f, &g);
    CGSize scr = [UIScreen mainScreen].bounds.size;
    int now = MSBDKeyboardSMLook(gSMKeyboardSaid, gSMKeyboardShown, gSMKeyboardFromLook, on, f, g, scr);
    if (now < 0) return;
    DM_FEATURE_MARK("sm-keyboard-place-read");
    gSMKeyboardShown = gSMKeyboardFromLook = now != 0;
    gSMKeyboardOwnsGen++;
    gSMKeyboardFrame = now ? MSBDKeyboardNoteOnScreen(f, g, scr) : CGRectZero;
    DMSMSyncKeyboardDockLevel();
    DMLog([NSString stringWithFormat:@"[sm] the keyboard's place says %@ and no notice did: UIKit's record %@", now ? @"docked" : @"not docked", now ? NSStringFromCGRect(gSMKeyboardFrame) : @"agrees"]);
    SEL upd = NSSelectorFromString(@"_updateSoftwareKeyboardVisibleWithKeyboardShowing:");
    for (id c in [gSMSwitcherKBVCs allObjects]) if ([c respondsToSelector:upd]) ((void (*)(id, SEL, BOOL))objc_msgSend)(c, upd, now != 0);
}
static void DMSMKeyboardLookSoon(BOOL said) {
    gSMKeyboardSaid = said;
    if (gSMKeyboardLookDue) return;
    gSMKeyboardLookDue = YES;
    dispatch_async(dispatch_get_main_queue(), ^{ DMSMKeyboardLook(); });
}
static void DMSMWatchKeyboardFrameChanges(id vc) {
    if (!gSMSwitcherKBVCs) gSMSwitcherKBVCs = [NSHashTable weakObjectsHashTable];
    if (vc) [gSMSwitcherKBVCs addObject:vc];
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        [[NSNotificationCenter defaultCenter] addObserverForName:UIKeyboardWillChangeFrameNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *note) {
            BOOL was = gSMKeyboardShown;
            BOOL docked = DMSMUpdateKeyboardFromNotification(note, NULL);
            if (was == docked || !DMSMFree()) return;
            SEL upd = NSSelectorFromString(@"_updateSoftwareKeyboardVisibleWithKeyboardShowing:");
            for (id c in [gSMSwitcherKBVCs allObjects]) if ([c respondsToSelector:upd]) ((void (*)(id, SEL, BOOL))objc_msgSend)(c, upd, docked);
        }];
    });
}
// iPadOS's own home bar in full screen with other windows on the same stage (Settings > Mac Settings > Home Bar on). Stage Manager gives a stage the bar
// only while a full-screen window is ALONE on it (-[SBSwitcherModifier appLayoutContainsFullScreenDisplayItem:]: exactly one item, as large as the screen;
// read on 17.5.1 and 18.5; on 16.6 while no other window lies over it). With a second window there was no bar at all: the Dock, and with it the bar under
// it (dock/DockHomeBar.m), is away for the full-screen window. Now the bar is there whenever our engine sends the Dock away for a full-screen window: the
// same question as the Dock's (DMSMAttrsFullScreen, below). iPadOS's other conditions stay: its own stage, the iPad's display, an iPad with a home bar.
static BOOL (*o_SMStageHomeBar)(id, SEL, id) = NULL;
static BOOL DMSMHomeBarSwitchOn(void) {   // (read again only after the switch was used)
    static int token = 0, on = -1;
    int changed = 0;
    if (!token && notify_register_check("com.besiktasliseba.machomebar/changed", &token) != NOTIFY_STATUS_OK) { token = 0; changed = 1; }
    if (token) notify_check(token, &changed);
    if (on >= 0 && !changed) return on == 1;
    CFPreferencesAppSynchronize(CFSTR("com.besiktasliseba.machomebar"));
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("showHomeBar"), CFSTR("com.besiktasliseba.machomebar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    on = v && CFGetTypeID(v) == CFBooleanGetTypeID() && CFBooleanGetValue(v) ? 1 : 0;
    if (v) CFRelease(v);
    return on == 1;
}
static BOOL DMSMStageHomeBar(id self, SEL _cmd, id appLayout) {
    BOOL apple = o_SMStageHomeBar(self, _cmd, appLayout);
    if (apple || !appLayout || !DMSMFree() || !DMSMHomeBarSwitchOn()) return apple;
    Ivar stage = class_getInstanceVariable([self class], "_fullScreenAppLayout");
    id own = stage ? object_getIvar(self, stage) : nil;
    if (!own || ![appLayout isEqual:own]) return NO;
    SEL embedded = NSSelectorFromString(@"isDisplayEmbedded"), settings = NSSelectorFromString(@"homeGrabberSettings"), enabled = NSSelectorFromString(@"isEnabled");
    if (![self respondsToSelector:embedded] || !DMSMSigOK(self, embedded, DMSMSigBool(), "isDisplayEmbedded") || !((BOOL (*)(id, SEL))objc_msgSend)(self, embedded)) return NO;
    if (![self respondsToSelector:settings] || !DMSMSigOK(self, settings, DMSMSigObj(), "homeGrabberSettings")) return NO;
    id bar = ((id (*)(id, SEL))objc_msgSend)(self, settings);   // (off on an iPad with a Home button)
    if (![bar respondsToSelector:enabled] || !DMSMSigOK(bar, enabled, DMSMSigBool(), "homeGrabberSettings isEnabled") || !((BOOL (*)(id, SEL))objc_msgSend)(bar, enabled)) return NO;
    NSDictionary *items = DMSMStageItemsMap(own);
    for (id it in items) if (DMSMAttrsFullScreen(items[it])) { DM_FEATURE_MARK("sm-home-bar-full-screen"); return YES; }
    return NO;
}
static void DMSMHookStageHomeBar(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class c = objc_getClass("SBFullScreenContinuousExposeSwitcherModifier");
    SEL s = NSSelectorFromString(@"isHomeAffordanceSupportedForAppLayout:");
    Method m = c ? class_getInstanceMethod(c, s) : NULL;
    if (![DMSMSigOfMethod(m) isEqualToString:DMSMExpect(@encode(BOOL), @encode(id), NULL)]) { DMLog(@"[smengine] the stage's home bar is not asked for as expected here: none in full screen beside other windows"); return; }
    MSHookMessageEx(c, s, (IMP)DMSMStageHomeBar, (IMP *)&o_SMStageHomeBar);
}
%hook SBFullScreenContinuousExposeSwitcherModifier
- (BOOL)shouldConfigureInAppDockHiddenAssertion {
    BOOL apple = %orig;
    if (!DMSMFree()) return apple;
    id me = self;
    SEL pref = NSSelectorFromString(@"prefersDockHidden");
    BOOL prefers = [me respondsToSelector:pref] && DMSMSigOK(me, pref, DMSMSigBool(), "prefersDockHidden") && ((BOOL (*)(id, SEL))objc_msgSend)(me, pref);
    SEL kbSel = NSSelectorFromString(@"isSoftwareKeyboardVisible");
    BOOL appleKeyboard = [me respondsToSelector:kbSel] && DMSMSigOK(me, kbSel, DMSMSigBool(), "isSoftwareKeyboardVisible") && ((BOOL (*)(id, SEL))objc_msgSend)(me, kbSel);
    // (full screen of THIS modifier's stage -- the one on its own screen: with the iPad's stage only, the TV's Dock stayed over a full-screen TV app)
    BOOL full = NO;
    Ivar fsl = class_getInstanceVariable([me class], "_fullScreenAppLayout");
    id own = fsl ? object_getIvar(me, fsl) : nil;
    if (own) { NSDictionary *om = DMSMStageItemsMap(own); for (id it in om) if (DMSMAttrsFullScreen(om[it])) full = YES; }
    else full = DMSMStageHasFullScreenWindow();
    BOOL autoHide = DMDockAutoHides();   // (Settings > Dock > Automatically Hide and Show the Dock: hidden in a stage too, brought by Apple's own swipe and pointer --
                                         //  also where Apple's tick can't follow our switch, DMDockAutoHideSyncSM)
    // (1.8.7: by this modifier's own stage's display -- each display's stage has its own modifier, S5: a TV's Dock hides by the TV's own setting. Apple's
    //  "hide Dock" preference is Stage Manager's tick, kept equal to the iPad's switch (DMDockAutoHideSyncSM): on another display it counts only beyond that
    //  switch, so a TV switched off for itself keeps its Dock while the iPad's hides)
    id ownDisplay = own ? DMSMStageDisplayIdentity(own) : nil;
    BOOL otherDisplay = ownDisplay && !DMSMIsMainIdentity(ownDisplay);
    int dockSide = otherDisplay ? MSBDDockBottom : DMDockSideNow([UIScreen mainScreen].bounds.size);
    // (1.8.9.1: Apple's flag alone turned on from UIKeyboardDidChangeUIPosition == 3 even for a hardware keyboard's bar or before willShow, and a side
    //  Dock -- Left or Right -- was slid off the edge whenever typing started in an app. Require a real docked on-screen keyboard and a bottom Dock.)
    BOOL keyboard = MSBDKeyboardSMHidesDock(appleKeyboard, gSMKeyboardShown, DMSMDockOwnsKeyboard(), dockSide, otherDisplay);
    if (!otherDisplay) DMSMSyncKeyboardDockLevel();
    BOOL displayHides = otherDisplay ? DMDockAutoHidesForIdentity(ownDisplay) : autoHide;
    BOOL r = keyboard || full || MSBDAutoHideInAppPref(otherDisplay, prefers, autoHide, displayHides);   // (common/DockAutoHide.h)
#if DEBUG
    if (gDMDockHideTVTest) {   // (1.8.7 spike S5: this modifier's own stage's display, and the answer forced for one display only -- DisplaySpike.h dockhide_tv_<n>)
        id ownId = own ? DMSMStageDisplayIdentity(own) : nil;
        BOOL tv = ownId && !DMSMIsMainIdentity(ownId);
        BOOL forced = (gDMDockHideTVTest == 1 && tv) || (gDMDockHideTVTest == 2 && own && !tv);
        if (forced) r = YES;
        static NSString *lastSpike;
        NSString *line = [NSString stringWithFormat:@"[dockhide] modifier %p: its stage %@, answer %d (forced %d, test %d)", me, !own ? @"not readable" : (tv ? @"on the TV" : @"on the iPad"), r, forced, gDMDockHideTVTest];
        if (![line isEqualToString:lastSpike]) { lastSpike = line; DMLog(line); }
    }
#endif
    if (DMTestFlag("/tmp/macstatusbar-debug")) {
        static NSString *last;
        NSString *line = [NSString stringWithFormat:@"[sm] in-app Dock hidden %d (keyboard %d, full screen %d, preference %d, auto-hide %d, its display's %d%@; Apple said %d)", r, keyboard, full, prefers, autoHide, displayHides, otherDisplay ? @" (another display)" : @"", apple];
        if (![line isEqualToString:last]) { last = line; DMLog(line); }
    }
    return r;
}
%end
%hook SBFluidSwitcherViewController
// Root of the Dock hiding with no keyboard: SpringBoard sets "software keyboard visible" from UIKeyboardDidChangeUIPosition == 3 (docked) alone. UIKit
// posts that when a window gets focus after a respring with no keyboard at all, and before a real keyboard's willShow (10 ms later); the flag then
// stayed set until some keyboard showed and hid. Our engine: the flag is set only once a keyboard really announced itself (willShow) and cleared by
// willHide -- the willShow sets it itself, so SpringBoard's own change handling decides the Dock again.
// Only a DOCKED on-screen keyboard counts (logic test K3): the full width of the screen, down to its bottom edge and taller than the bar that is
// all that shows with a hardware keyboard -- that bar, a floating or a split keyboard leave the Dock alone, as Apple does.
- (void)_keyboardWillShow:(id)n {
    DMSMWatchKeyboardFrameChanges(self);
    CGRect f = CGRectZero;
    BOOL docked = DMSMUpdateKeyboardFromNotification(n, &f);
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[sm] keyboard will show: %@ (screen %@, docked %d)", NSStringFromCGRect(f), NSStringFromCGRect(gSMKeyboardFrame), docked]);
    %orig;
    SEL upd = NSSelectorFromString(@"_updateSoftwareKeyboardVisibleWithKeyboardShowing:");
    id me = self;
    if (DMSMFree() && [me respondsToSelector:upd]) ((void (*)(id, SEL, BOOL))objc_msgSend)(me, upd, docked);
}
// willHide clears the flag itself, as willShow sets it: SpringBoard clears it only from an app's keyboard (its UI position change), never for a
// keyboard of its own -- the Dock's Downloads search field. Set by our willShow for that one and never cleared, it hid the Dock at the next layout
// pass (a turn, a window opened) with no keyboard on screen, until some app's keyboard showed and hid (iPad 2, 16.7.7, 1.5.0 RC: the Downloads
// search in portrait, then a turn: "in-app Dock hidden 1 (keyboard 1)").
- (void)_keyboardWillHide:(id)n {
    gSMKeyboardShown = NO; gSMKeyboardFromLook = NO; gSMKeyboardFrame = CGRectZero;
    DMSMSyncKeyboardDockLevel();
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog(@"[sm] keyboard will hide");
    %orig;
    SEL upd = NSSelectorFromString(@"_updateSoftwareKeyboardVisibleWithKeyboardShowing:");
    id me = self;
    if (DMSMFree() && [me respondsToSelector:upd]) { DM_FEATURE_MARK("sm-keyboard-flag-cleared-at-hide"); ((void (*)(id, SEL, BOOL))objc_msgSend)(me, upd, NO); }
}
- (void)_updateSoftwareKeyboardVisibleWithKeyboardShowing:(BOOL)showing {
    DMSMWatchKeyboardFrameChanges(self);
    %orig(DMSMFree() ? (showing && gSMKeyboardShown) : showing);
    if (DMSMFree() && showing != gSMKeyboardShown) DMSMKeyboardLookSoon(showing);   // (a place no notice told us of: a floating keyboard dragged down to dock)
}
- (BOOL)prefersStripHidden {
    // (Recent Apps with Left-Edge Swipe keeps this YES too: a hidden strip is what Apple's own swipe reveals for a moment and hides again after a pick
    //  or a tap elsewhere. Passing Stage Manager's own answer during a reveal left the strip out for good, iPad 2 s01, 10 Nov; its cards are drawn
    //  during a reveal by DMSMStripIsRevealed)
    if (DMSMFree() && gSMStripSwipe) DMSMNoteSwitcherVC(self);   // (each display's switcher: a strip a swipe brought out is ended there, DMSMStripPresentationEnd)
    return DMSMFree() ? YES : %orig;
}
%end
// The container the attributes lay out in. Never through -containerBounds: on iPadOS 16.0 (20A8372, the M2 iPad Pro's factory build, Stage Manager
// switched on by hand) SpringBoard crashed inside it when our getter hooks below called it during a layout pass (issue #2, 1.1.3 frames
// symbolicated: the call in -maximumWindowWidthForOverlapping). Its backing ivar is read instead, only where it is a CGRect (16.5 and later);
// otherwise the largest connected screen -- these values only raise Stage Manager's caps, and each window is still kept inside its own screen
// by the stage area (_stageAreaForModel) and the size rounding (_nearestGridSizeForSize, capped to the bounds it is given).
static CGRect DMSMContainerBoundsOf(id attrs) {
    static Ivar iv; static dispatch_once_t once;
    dispatch_once(&once, ^{
        Class c = objc_getClass("SBSwitcherChamoisLayoutAttributes");
        Ivar i = c ? class_getInstanceVariable(c, "_containerBounds") : NULL;
        const char *t = i ? ivar_getTypeEncoding(i) : NULL;
        if (t && strncmp(t, "{CGRect=", 8) == 0) iv = i;
    });
    if (attrs && iv && [attrs isKindOfClass:objc_getClass("SBSwitcherChamoisLayoutAttributes")]) {
        CGRect r; memcpy(&r, (const char *)(__bridge const void *)attrs + ivar_getOffset(iv), sizeof r);
        if (isfinite(r.size.width) && isfinite(r.size.height) && r.size.width >= 100.0 && r.size.height >= 100.0 && r.size.width < 20000.0 && r.size.height < 20000.0) return r;
    }
    CGRect best = [UIScreen mainScreen].bounds;
    for (UIScreen *sc in [UIScreen screens]) if (sc.bounds.size.width * sc.bounds.size.height > best.size.width * best.size.height) best = sc.bounds;
    return best;
}
// 1.8.7 (Menu Bar Size per display, R6): Stage Manager's stage top is one value for every display -- -[SBSwitcherChamoisSettings _statusBarHeight],
// which we answer with the iPad's bar (and our title bar) -- so a TV whose bar is another size had its windows' tops under its bar (taller) or a band
// of wallpaper above them (shorter). A pass for a TV's container (DMSMScreenOfSize) whose top is our answer gets the TV's own: Stage Manager's own
// status bar height raised to the TV's bar (DMTVBarHeight), our title bar under it -- as the iPad's is. Any other top (not ours) is left as it is.
// 1.8.8.4 (engine parity): the answer is the screen's top edge (and our title bar) while the iPad's bar hides itself, so a TV's pass carrying it keeps
// its own bar's room still (also at the iPad's bar size: the room as before), and the iPad's own pass made from layout attributes of before the switch
// gets the top for now -- either answer is ours, the one without the bar's room once it was given (BarAutoHide.h MSBDBarAHPassTop).
static CGFloat gSMStatusBarOrigH = -1, gSMStatusBarAnswer = -1, gSMStatusBarTitle = 0;   // (Stage Manager's own status bar height, our answer to it, its title bar part: the _statusBarHeight hook)
static BOOL gSMStatusBarLowered = NO;   // (the answer without the bar's room was given since the start: the bar hid itself with our engine)
static CGRect DMSMStageTopByDisplay(CGRect r, CGRect b) {
    UIScreen *s = DMSMScreenOfSize(b.size);
    if (!s || !(gSMStatusBarAnswer > 0) || !(gSMStatusBarOrigH >= 0)) return r;
    BOOL tv = s != [UIScreen mainScreen];
    CGFloat was = CGRectGetMinY(r) - CGRectGetMinY(b), bar = DMMenuBarHeight();
    if (!MSBDBarAHIsOurTop(was, gSMStatusBarOrigH, bar, gSMStatusBarTitle, gSMStatusBarLowered)) {
        static CGFloat toldOther = -1;
        if (tv && fabs(toldOther - CGRectGetMinY(r)) > 0.25) { toldOther = CGRectGetMinY(r); DMLog([NSString stringWithFormat:@"[sm] a TV's stage top %.1f is not our answer %.1f: left as it is", CGRectGetMinY(r), gSMStatusBarAnswer]); }
        return r;
    }
    // (a TV whose bar is the iPad's size: the iPad's room, as before -- a Home-button iPad's 20 pt bar against the TV's 24 pt base moved every TV top
    //  4 pt with no setting touched, review of 1.8.7)
    CGFloat top = CGRectGetMinY(b) + MSBDBarAHPassTop(was, gSMStatusBarOrigH, bar, gSMStatusBarTitle, DMAutoHideLayout(), gSMStatusBarLowered, tv, DMTVBarSizeNow() == gDMBarSize, DMTVBarHeight());
    if (fabs(top - CGRectGetMinY(r)) < 0.25) return r;
    static CGFloat toldTV = -1, toldIPad = -1;
    CGFloat *told = tv ? &toldTV : &toldIPad;
    if (fabs(*told - top) > 0.25) {
        *told = top;
        if (tv) DMLog([NSString stringWithFormat:@"[sm] a TV's stage top %.1f (its own bar %.1f), not the iPad's %.1f", top, DMTVBarHeight(), CGRectGetMinY(r)]);
        else DMLog([NSString stringWithFormat:@"[sm] the iPad's stage top %.1f, the bar %@ (the pass carried %.1f)", top, DMAutoHideLayout() ? @"hiding itself" : @"shown", CGRectGetMinY(r)]);
    }
    return CGRectMake(CGRectGetMinX(r), top, CGRectGetWidth(r), MAX(100.0, CGRectGetMaxY(r) - top));
}
// Our engine's stage area, from Apple's (r) for a screen of `b` with this Dock height: one rule for both layout engines (iPadOS 16's
// -_stageAreaForModel:..., 17's -stageAreaForSpace:configuration:). Also records each screen's Dock height (gSMDockHeightBySize).
static CGRect DMSMOurStageArea(CGRect r, CGRect b, double dock, BOOL strip, BOOL dh) {
    if (dock > 0 && !CGRectIsEmpty(b)) {   // (each display's Dock height as Stage Manager lays out with it: the TV's layouts end above the TV's Dock)
        if (!gSMDockHeightBySize) gSMDockHeightBySize = [NSMutableDictionary dictionary];
        gSMDockHeightBySize[NSStringFromCGSize(b.size)] = @(dock);
    }
    // Our engine: the whole desktop is the stage -- no room kept for the (hidden) recent-stages strip on the left or for the Dock at the bottom
    // (a window may sit behind the Dock, as on a Mac); the top stays Apple's (menu bar + our title bar, see _statusBarHeight).
    // The bottom: above this screen's Dock while the Dock shows, so every window Stage Manager places itself (a new stage's first window at its
    // default size, a remembered stage, the switcher, Spotlight, links) ends above it -- logic test F1 (a report from use): the first window of a new
    // stage came up under the Dock. Apple's own area only ends 48 pt above the screen edge (it hides the Dock over windows; our Dock stays). While
    // a window is being dragged by its title bar (and a moment after, while its new place is laid out) the area reaches the screen's bottom edge:
    // a window can be put behind the Dock by hand, as on a Mac.
    CGRect apple = r;
    // (a full-screen layout -- Apple gives it the whole screen -- is left exactly as Apple has it: 1.1.0 shortened it to end above the Dock too,
    //  and a full-screen Safari came up 648 pt tall with its top cut off, iPad 2 29 Sep 08:09)
    BOOL fullScreenLayout = CGRectEqualToRect(CGRectIntegral(r), CGRectIntegral(b));
    if (DMSMFree() && !fullScreenLayout && !CGRectIsEmpty(r) && !CGRectIsEmpty(b)) r = DMSMStageTopByDisplay(r, b);   // (1.8.7: a TV's top under its own bar; 1.8.8.4: the iPad's by its bar now)
    // (Settings > Dock > Position: with the Dock at a screen side the area reaches the bottom edge and keeps out of its strip, as DMUsableArea has it, for this
    //  screen in either turn; during a title-bar drag the whole width, as the bottom's rule: the window is put back at the drop, DMSMAttrsFitScreen)
    CGSize mainSize = [UIScreen mainScreen].bounds.size;
    int dockSide = CGSizeEqualToSize(b.size, mainSize) || CGSizeEqualToSize(b.size, CGSizeMake(mainSize.height, mainSize.width)) ? DMDockSideNow(b.size) : MSBDDockBottom;
    if (dockSide && DMSMFree() && !fullScreenLayout && !CGRectIsEmpty(r) && !CGRectIsEmpty(b)) {
        BOOL dragging = CACurrentMediaTime() < gSMDragUntil;
        CGRect u = DMDockSideDesktopOf(b.size, dockSide);
        CGFloat x0 = dragging ? CGRectGetMinX(b) : CGRectGetMinX(u), x1 = dragging ? CGRectGetMaxX(b) : CGRectGetMaxX(u);
        CGRect o = CGRectMake(x0, CGRectGetMinY(r), x1 - x0, MAX(100.0, CGRectGetMaxY(b) - CGRectGetMinY(r)));
        static NSString *lastSide;
        NSString *l = [NSString stringWithFormat:@"[sm] stage area %@ with the Dock at a side (Apple's %@, bounds %@, dock %.0f, side %d)", NSStringFromCGRect(o), NSStringFromCGRect(apple), NSStringFromCGRect(b), dock, dockSide];
        if (![l isEqualToString:lastSide]) { lastSide = l; DMLog(l); }
        return o;
    }
    if (DMSMFree() && !fullScreenLayout && !CGRectIsEmpty(r) && !CGRectIsEmpty(b)) {
        BOOL dragging = CACurrentMediaTime() < gSMDragUntil;
        CGFloat line = CGRectGetMaxY(b) - dock - 2.0;
        // (a window put behind the Dock by hand keeps its place: the next layout pass kept every window inside the area and pulled it up.
        //  Which windows those are is recorded when a title-bar drag ends -- guessing it from sizes misfired after a turn, logic review R2)
        BOOL behind = NO;
        if (!dragging && !dh && dock > 0 && gSMBehindDock.count) {
            for (id al in DMSMRecentStages()) {
                BOOL onThis = DMSMIsMainIdentity(DMSMStageDisplayIdentity(al)) == CGSizeEqualToSize(b.size, [UIScreen mainScreen].bounds.size);
                if (!onThis) continue;
                for (id it in DMSMStageItemsMap(al)) if (DMSMKeySetHas(gSMBehindDock, DMSMItemKey(it))) { behind = YES; break; }
                break;
            }
        }
        CGFloat bottom = (dh || dock <= 0 || dragging || behind) ? CGRectGetMaxY(b) : MSBDAutoHideRoomEdge(DMDockAutoHidesOnSize(b.size), line, CGRectGetMaxY(b));   // (the Dock hiding itself: no room for it -- that display's, 1.8.7)
        r = CGRectMake(CGRectGetMinX(b), CGRectGetMinY(r), CGRectGetWidth(b), MAX(100.0, bottom - CGRectGetMinY(r)));
    }
    static NSString *last;
    NSString *line = [NSString stringWithFormat:@"[sm] stage area %@ (Apple's %@, bounds %@, dock %.0f, strip hidden %d, dock hidden %d)", NSStringFromCGRect(r), NSStringFromCGRect(apple), NSStringFromCGRect(b), dock, strip, dh];
    if (![line isEqualToString:last]) { last = line; DMLog(line); }
    return r;
}
%hook SBSwitcherChamoisLayoutAttributes
// (the window sizes Stage Manager allows: DMSMFineGrid, SMEngineAPI.h; the size lists' hooks are %group SMGridLists, installed where the check chose them)
- (double)stageOccludedAppScale {   // (a covered background window shrank: on a Mac windows keep their size)
    return DMSMFree() ? 1.0 : %orig;
}
- (double)stageOcclusionDodgingPeekScale {
    return DMSMFree() ? 1.0 : %orig;
}
- (double)maximumWindowWidthForOverlapping {
    double v = %orig;
    if (!DMSMFree()) return v;
    CGRect b = DMSMContainerBoundsOf(self);
    return MAX(v, CGRectGetWidth(b));
}
- (double)maximumWindowHeightWithDock {
    double v = %orig;
    if (!DMSMFree()) return v;
    CGRect b = DMSMContainerBoundsOf(self);
    return MAX(v, CGRectGetHeight(b));
}
%end
// Stage Manager's own resize grabbers (a luma-dodge pill in each corner, shown at the bottom and popping up on a touch): with our handles never
// visible; with Stage Manager's and Tint Resize Handles, drawn in the app's tint instead of white (a tinted view in place of the pill, inside the
// grabber's own corner-arc shape).
@interface SBAppResizeGrabberView : UIView
@end
static char kSMGrabberTintKey;
static char kSMGrabberAppleAlphaKey;
// Our own writes to a grabber's alpha (hiding it for our handles, putting Apple's back) are not Apple's wish: the hook below records only Apple's.
// It recorded ours too -- a grabber Apple had shown, hidden by us for our handles, was noted as "Apple wants 0", and switching to Stage Manager's
// own handles left it invisible until Apple set its alpha again (1.8.7.5, audit L42 of 1.8.7.2). Before our first write, a grabber Apple never
// set through the hook keeps the alpha it has as Apple's.
static int gSMGrabberOwnAlpha = 0;
static void DMSMGrabberAlphaOurs(UIView *g, CGFloat a) {
    if (!objc_getAssociatedObject(g, &kSMGrabberAppleAlphaKey)) objc_setAssociatedObject(g, &kSMGrabberAppleAlphaKey, @(g.alpha), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    gSMGrabberOwnAlpha++;
    g.alpha = a;   // (through the hook: 0 with our handles)
    gSMGrabberOwnAlpha--;
}
MSBD_STAGE_MODULE_SHARED void DMSMReapplyGrabbers(UIView *card) {   // (Settings > Resize Handles changed: each grabber shown as Apple last asked, or hidden)
    UIView *page = DMSMPageViewOf(card);
    for (UIView *g in page.subviews) {
        if (![NSStringFromClass([g class]) isEqualToString:@"SBAppResizeGrabberView"]) continue;
        NSNumber *a = objc_getAssociatedObject(g, &kSMGrabberAppleAlphaKey);
        DMSMGrabberAlphaOurs(g, a ? a.doubleValue : g.alpha);
        [g setNeedsLayout];
    }
}
// Every launch joins the desktop (logic test SM-1): an app opened from Spotlight, a notification, a link, our menus, the Home Screen or as a 5th
// window came in as the transition's "activating" app with no layout roles, and Stage Manager made it a stage of its own -- every open window
// vanished into the (hidden) strip. Here, as the transition is finalized: an app activated on the iPad's screen, with no roles set, while the
// desktop (the most recent stage there) has windows and not this app, is added to that desktop instead -- the windows keep their roles and places
// (on a full desktop -- every window role taken, SMRoles.h -- the oldest is left out, minimized as it were), the app joins as a window
// (DMSMJoinAttributes) in front.
// Our own requests set roles, so they pass untouched.
%hook SBWorkspaceApplicationSceneTransitionContext
- (void)finalize {
    id me = self;
#if DEBUG
    if (DMCtxTraceOn()) DMLog([NSString stringWithFormat:@"[ctxtrace] context %p finalize: activating %@", me, DMCtxTraceName([me respondsToSelector:NSSelectorFromString(@"activatingEntity")] ? DMCall(me, @"activatingEntity") : nil)]);
#endif
    // (a switcher gesture's own transition: the stage it comes from is held until the gesture's transition is over -- SMGestureHold.h)
    BOOL gesture = DMSMFree() && DMSMGestureCtx(me);
    if (gesture) DMSMGestureHold(DMSMStageShownBefore(me));
    if (DMSMFree()) {
        // (Home first: SpringBoard's Home transition becomes the desktop's windows, marked ours -- the join then leaves it alone. SMHome.h)
        @try { DMSMHomeKeepsDesktop(me); } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[smhome] keeping the windows at Home failed: %@", e.reason]); }
        @try { DMSMJoinDesktop(me); } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[smengine] joining the desktop failed: %@", e.reason]); }
        @try { DMSMPlacesInClose(me); } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[sm] the windows' places in a Close failed: %@", e.reason]); }
    }
    // (then one window, one role -- whoever built the context, the join included: SMRoleRepair.h, SMLimit.h DMSMRepairRoles)
    NSString *removing = DMSMRemovingNow();   // (our Minimize's window: the context that takes it out -- the role repair consumes the note -- also keeps the others' places)
    @try { DMSMRepairRoles(me); } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[smroles] checking the roles failed: %@", e.reason]); }
    if (removing && !DMSMRemovingNow()) @try { DMSMPlacesInMinimize(me, removing); } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[sm] the windows' places in a Minimize failed: %@", e.reason]); }
    // (last: no window of an app that was removed, whoever named it -- SpringBoard would start the app again for it and raise, 511)
    @try { DMSMDropGoneWindows(me); } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[smgone] checking the windows failed: %@", e.reason]); }
    %orig;
    if (gesture) @try { DMSMGestureHold(DMCall(DMCall(me, @"layoutState"), @"appLayout")); } @catch (NSException *e) {}   // (and the one it goes to)
    // (and where SpringBoard went, now that it is decided: the App Switcher's bookkeeping for the Home rule -- SMHome.h)
    if (DMSMFree()) @try { DMSMHomeNoteResult(me); } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[smhome] the App Switcher's bookkeeping failed: %@", e.reason]); }
}
%end
// Which corners a FINGER may resize a window from: Stage Manager allows only the trailing bottom corner for touch (the pointer may use any), and its
// live-resize gesture refuses a touch anywhere else (-[SBFluidSwitcherGestureManager _shouldLiveResizeItemContainerGestureWithTouch:receiveTouch:]
// reads this, SpringBoard.framework +0x605a20, 16.7.7). Our resize handles are drawn in BOTH bottom corners, like our other engines', so the left
// one did nothing (iPad 2, 29 Sep): with our handles, both bottom corners take a touch.
%hook SBFluidSwitcherItemContainer
- (unsigned long long)allowedTouchResizeCorners {
    unsigned long long c = %orig;
    if (DMSMFree() && !gSMAppleHandles && c) { DM_FEATURE_MARK("sm-resize-both-corners"); c |= UIRectCornerBottomLeft | UIRectCornerBottomRight; }
    return c;
}
%end
%hook SBAppResizeGrabberView
- (void)setAlpha:(CGFloat)a {
    if (!gSMGrabberOwnAlpha) objc_setAssociatedObject(self, &kSMGrabberAppleAlphaKey, @(a), OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (what Apple wants: back when the style changes -- never our own write)
    BOOL hide = DMSMEngine() && (!gSMAppleHandles || (gDMShowHandlesSMCardFn && !gDMShowHandlesSMCardFn(DMSMCardOfView((UIView *)self))));
    %orig(hide ? 0.0 : a);
}
- (void)layoutSubviews {
    %orig;
    if (!DMSMEngine()) return;
    UIView *me = (UIView *)self;
    if (!gSMAppleHandles && me.alpha > 0) DMSMGrabberAlphaOurs(me, 0);
    UIView *pill = nil;
    for (UIView *v in me.subviews) if ([NSStringFromClass([v class]) containsString:@"Pill"]) pill = v;
    // (iPadOS 18.2: the MTLumaDodgePillView sits inside a container view, _pillViewContainerView -- looked for one level down, 17+ only; on 16 and 17.0.3
    //  it is a direct subview, found above)
    if (!pill && DMNewOS()) for (UIView *v in me.subviews) for (UIView *w in v.subviews) if ([NSStringFromClass([w class]) containsString:@"Pill"]) pill = w;
    UIView *tint = objc_getAssociatedObject(me, &kSMGrabberTintKey);
    UIView *card = DMSMCardOfView(me);
    BOOL showGrabber = gSMAppleHandles && (!gDMShowHandlesSMCardFn || gDMShowHandlesSMCardFn(card));
    if (!showGrabber && me.alpha > 0) DMSMGrabberAlphaOurs(me, 0);
    BOOL dark = me.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    UIColor *tc = card ? DMResizeGripColorFor(DMSMCardBundle(card), dark) : nil;
    BOOL tinted = tc && ![tc isEqual:DMResizeGripColor(dark)];   // (an app with no tint of its own keeps Apple's white arc)
    BOOL want = showGrabber && gTintGrips && pill && card && tinted;
    pill.hidden = want;
    if (!want) { tint.hidden = YES; return; }
    if (!tint) {
        tint = [UIView new]; tint.userInteractionEnabled = NO;
        CAShapeLayer *arc = [CAShapeLayer layer];
        arc.fillColor = nil; arc.lineWidth = 4.0; arc.lineCap = kCALineCapRound;
        [tint.layer addSublayer:arc];
        objc_setAssociatedObject(me, &kSMGrabberTintKey, tint, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [me addSubview:tint];
    }
    tint.hidden = NO;
    tint.frame = me.bounds;
    // (Apple's grabber: a quarter circle hugging the window's corner -- its centre is the grabber's corner that points into the window)
    UIView *page = me.superview;
    BOOL right = me.center.x > page.bounds.size.width / 2.0, bottom = me.center.y > page.bounds.size.height / 2.0;
    CGFloat w = me.bounds.size.width, h = me.bounds.size.height, r = MIN(w, h) - 3.0;
    CGPoint c = CGPointMake(right ? 0 : w, bottom ? 0 : h);
    CGFloat start = right ? (bottom ? 0 : -M_PI_2) : (bottom ? M_PI_2 : M_PI);
    CAShapeLayer *arc = (CAShapeLayer *)tint.layer.sublayers.firstObject;
    arc.frame = tint.bounds;
    arc.path = [UIBezierPath bezierPathWithArcCenter:c radius:r startAngle:start endAngle:start + M_PI_2 clockwise:YES].CGPath;
    arc.strokeColor = [tc colorWithAlphaComponent:0.95].CGColor;
}
%end
%hook SBAppSwitcherPageView
- (void)setMaskedCorners:(unsigned long long)m {
    objc_setAssociatedObject(self, &kSMAppleCornersKey, @(m), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (DMSMEngine() && DMSMCardHasBar(DMSMCardOfView((UIView *)self))) m &= (kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner);   // (bottom corners only: the bar has the top ones)
    %orig(m);
}
- (void)layoutSubviews {
    %orig;
    if (!DMSMEngine()) return;
    UIView *me = (UIView *)self;
    if (gSMGrowing.count) DMSMHoldGrowingCard(DMSMCardOfView(me));   // (a window growing out of its Dock icon: its page stays out of sight)
    if (!DMSMCardHasBar(DMSMCardOfView(me))) return;
    unsigned long long top = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner;
    if ([self maskedCorners] & top) [self setMaskedCorners:[self maskedCorners]];   // (the page was built after our bar: its top corners now, via the hook above)
    Class sc = objc_getClass("SBAppSwitcherPageShadowView");
    for (UIView *v in me.subviews) if (sc && [v isKindOfClass:sc]) {   // (one shadow for bar and window)
        CGRect want = CGRectMake(0, -kSMBarH, me.bounds.size.width, me.bounds.size.height + kSMBarH);
        if (!CGRectEqualToRect(v.frame, want)) v.frame = want;
    }
}
%end
%hook SBFluidSwitcherItemContainer
- (void)layoutSubviews {
    %orig;
    DMSMChrome((UIView *)self);
}
%end
%hook SBReusableSnapshotItemContainer   // (the window card class overrides -layoutSubviews without passing through the one above)
- (void)layoutSubviews {
    %orig;
    DMSMChrome((UIView *)self);
}
// (a new card lays itself out before it is named "card:<app>:..." -- the bar comes when it gets its name, or enters a window)
- (void)setAccessibilityIdentifier:(NSString *)ident {
    %orig;
    UIView *me = (UIView *)self;
    if (DMSMEngine()) DMSMHoldGrowingCard(me);   // (named: a window growing out of its Dock icon is held out of sight before it is drawn)
    dispatch_async(dispatch_get_main_queue(), ^{ DMSMChrome(me); });
}
- (void)didMoveToWindow {
    %orig;
    if (((UIView *)self).window) DMSMChrome((UIView *)self);
}
// the card's touch area includes our title bar above it -- while the bar takes touches: during a Guided Access session it takes none
// (DMGALightsContainerInert), and handing it the touch anyway (the "?: bar") let its tap and drag bring the window forward (logic test 6 Oct)
- (BOOL)pointInside:(CGPoint)p withEvent:(UIEvent *)e {
    UIView *bar = objc_getAssociatedObject(self, kSMBarKey);
    if (bar && !bar.hidden && bar.userInteractionEnabled && CGRectContainsPoint(bar.bounds, [self convertPoint:p toView:bar])) return YES;
    return %orig;
}
- (UIView *)hitTest:(CGPoint)p withEvent:(UIEvent *)e {
    UIView *bar = objc_getAssociatedObject(self, kSMBarKey);
    if (bar && !bar.hidden && bar.userInteractionEnabled) {
        CGPoint bp = [self convertPoint:p toView:bar];
        if (CGRectContainsPoint(bar.bounds, bp)) return [bar hitTest:bp withEvent:e] ?: bar;
    }
    return %orig;
}
%end
// Apple's "..." window menu dots: our title bar and traffic lights do their work
%hook SBTopAffordanceDotsView
- (void)setAlpha:(CGFloat)a {
#if DEBUG
    if (CACurrentMediaTime() < MSBDDebugDotsTraceUntil()) DMLog([NSString stringWithFormat:@"[dotstrace] %p alpha %.2f -> %.2f (SM engine %d) <- %@", self, ((UIView *)self).alpha, a, DMSMEngine(), DMSWStack()]);
#endif
    %orig(DMSMEngine() && !DMTestFlag("/tmp/msb-sm-nochrome") ? 0.0 : a);
}
%end
%hook SBSwitcherChamoisSettings
// the stage starts below the menu bar -- iOS's status bar height raised to our bar's -- and our title bar under it; while the bar hides itself (auto-hide
// on and a pointer attached) at the screen's top edge, as every engine's windows then reach it (1.8.8.4, engine parity: BarAutoHide.h MSBDBarAHSMStageTop;
// it was the bar's room kept, so our windows stopped 24 pt lower than Aerial's, Zetsu's and MilkyWay4's). 18.5 asks it each time it makes a window
// scene's layout attributes (-layoutAttributesForWindowScene:..., the stage area's padding and the size grid); a pass made from older ones has its top
// put right by DMSMStageTopByDisplay.
// (1.7.1 item 14: this was at least 24, so on a Home-button iPad, whose bar is 20 pt, every window stood 4 pt below the bar)
- (CGFloat)_statusBarHeight {
    CGFloat h = %orig;
    static BOOL logged; if (!logged) { logged = YES; DMLog([NSString stringWithFormat:@"[smengine] Stage Manager's status bar height %.1f", h]); }
    BOOL ours = DMSMEngine(), hides = ours && DMAutoHideLayout();
    CGFloat title = DMTestFlag("/tmp/msb-sm-nochrome") ? 0.0 : kSMBarH;   // (our title bar above each window)
    CGFloat a = ours ? MSBDBarAHSMStageTop(h, DMMenuBarHeight(), title, hides) : h;
    gSMStatusBarOrigH = h; gSMStatusBarAnswer = ours ? a : -1; gSMStatusBarTitle = title;   // (a pass's top by display: DMSMStageTopByDisplay)
    if (hides && !gSMStatusBarLowered) { gSMStatusBarLowered = YES; DM_FEATURE_MARK("sm-autohide-stage-top"); DMLog([NSString stringWithFormat:@"[smengine] the menu bar hides itself: Stage Manager's stage top %.1f (the screen's top edge and our title bar)", a]); }
    return a;
}
// no recent-stages strip on the left: like a Mac, other apps are in the Dock (minimized windows too)
- (BOOL)_shouldPreferStripHiddenForWindowScene:(id)scene interfaceOrientation:(long long)o {
    return DMSMEngine() && !DMTestFlag("/tmp/msb-sm-strip") ? YES : %orig;
}
%end
%end
// The size grid of 16.1 and later (the "size grid" group's lists variant): the window size lists and the snap to them -- installed only where the
// self-check chose it (16.0 rounds sizes with a grid object instead: SMGrid160; 1.3.4 logic test L3).
%group SMGridLists
%hook SBSwitcherChamoisLayoutAttributes
- (id)gridWidths {
    id v = %orig;
    {   // (Stage Manager's smallest window width for this container, for the tiles: DMSMMinWindowWidth -- read only, checked)
        static SEL mw; if (!mw) mw = NSSelectorFromString(@"minimumWindowWidth");
        id me = (id)self;
        if ([me respondsToSelector:mw] && DMSMSigOK(me, mw, DMSMSigDouble(), "minimumWindowWidth")) {
            double minW = ((double (*)(id, SEL))objc_msgSend)(me, mw);
            NSString *k = NSStringFromCGSize(DMSMContainerBoundsOf(self).size);
            if (isfinite(minW) && minW >= 100.0 && minW <= 1000.0 && fabs(gSMMinWidthBySize[k].doubleValue - minW) > 0.5) {
                if (!gSMMinWidthBySize) gSMMinWidthBySize = [NSMutableDictionary dictionary];
                gSMMinWidthBySize[k] = @(minW);
                DMLog([NSString stringWithFormat:@"[sm] Stage Manager's smallest window width on %@: %.0f pt (Apple's widths %@ .. %@)", k, minW, [v isKindOfClass:[NSArray class]] ? [(NSArray *)v firstObject] : @"?", [v isKindOfClass:[NSArray class]] ? [(NSArray *)v lastObject] : @"?"]);
            }
        }
    }
    if (!DMSMFree()) return v;
    CGRect cb = DMSMContainerBoundsOf(self);
    id l = DMSMFineGrid(v, CGRectGetWidth(cb), 0);
    DMSMPastEdgeGridNote(cb.size, 0, l);   // (1.8.9: its first width, the narrowest window Stage Manager lays out there -- DMSMPastEdgeLaid)
    return l;
}
- (id)gridHeights {
    id v = %orig;
    if (!DMSMFree()) return v;
    CGRect cb = DMSMContainerBoundsOf(self);
    id l = DMSMFineGrid(v, CGRectGetHeight(cb), 1);
    DMSMPastEdgeGridNote(cb.size, 1, l);   // (1.8.9: its first height, the shortest window Stage Manager lays out there -- DMSMPastEdgeLaid)
    return l;
}
%end
%hook SBSwitcherChamoisSettings
// (sizes snap to Stage Manager's grid of window sizes; with our engine a window keeps the size it is given, like a Mac window -- inside the screen)
- (CGSize)_nearestGridSizeForSize:(CGSize)size gridWidths:(id)gw gridHeights:(id)gh bounds:(CGRect)b {
    CGSize o = %orig;
    if (!DMSMFree() || size.width <= 0 || size.height <= 0) return o;
    CGFloat maxW = CGRectGetWidth(b) > 0 ? CGRectGetWidth(b) : size.width;
    CGFloat maxH = CGRectGetHeight(b) > 0 ? CGRectGetHeight(b) : size.height;
    // (and no taller than the stage area, which ends above this screen's Dock: a new window at Stage Manager's own size, 672 pt in landscape, is
    //  taller than the area once the Dock is up, and Stage Manager kept its bottom above the Dock by pushing its top under the menu bar -- the
    //  title bar and traffic lights hidden, iPad 2 29 Sep 21:12, Reynard)
    NSNumber *dock = gSMDockHeightBySize[NSStringFromCGSize(b.size)];
    {   // (Settings > Dock > Position: no Dock at the bottom, the strip kept out at the side)
        CGSize main = [UIScreen mainScreen].bounds.size;
        int dockSide = CGSizeEqualToSize(b.size, main) || CGSizeEqualToSize(b.size, CGSizeMake(main.height, main.width)) ? DMDockSideNow(b.size) : MSBDDockBottom;
        if (dockSide) { dock = nil; maxW = MIN(maxW, DMDockSideDesktopOf(b.size, dockSide).size.width); maxH = MIN(maxH, CGRectGetHeight(b) - (DMSMTopBarOf(b.size) + kSMBarH)); }
    }
    if (dock.doubleValue > 0 && CGRectGetHeight(b) > 0) maxH = MIN(maxH, CGRectGetHeight(b) - dock.doubleValue - 2.0 - (DMSMTopBarOf(b.size) + kSMBarH));
    CGSize r = CGSizeMake(MIN(size.width, maxW), MIN(size.height, maxH));
    // (and never smaller than the lists' first sizes, as Apple's own rounding: those are the smallest window -- DMSMFineGrid, 1.7.0 -- here as small
    //  as the room allows)
    CGFloat lw = [gw isKindOfClass:[NSArray class]] && [[(NSArray *)gw firstObject] isKindOfClass:[NSNumber class]] ? [[(NSArray *)gw firstObject] doubleValue] : 0;
    CGFloat lh = [gh isKindOfClass:[NSArray class]] && [[(NSArray *)gh firstObject] isKindOfClass:[NSNumber class]] ? [[(NSArray *)gh firstObject] doubleValue] : 0;
    if (isfinite(lw) && lw > r.width) r.width = MIN(lw, maxW);
    if (isfinite(lh) && lh > r.height) r.height = MIN(lh, maxH);
    static int logged = 0;
    if (logged < 3) {
        logged++;
        DMLog([NSString stringWithFormat:@"[sm] grid size %@ -> kept %@ (the grid: %@)", NSStringFromCGSize(size), NSStringFromCGSize(r), NSStringFromCGSize(o)]);
    }
    return r;
}
%end
%end
// iPadOS 16's layout engine (SBChamoisOverlappingController): SMLayout161 (16.1+'s pass) and SMLayout16 (what every 16.x shares), below.
// Apple's auto-layout (-_modelByPerformingAutoLayoutForModel:...stageInset:, SpringBoard.framework 0x12ad90, iPad 2 16.7.7): after the two
// centering steps, when nothing is being dragged, a stage with ONE window gets that window's center y set to the middle of the stage area
// (inline code: items.count == 1 -> centerForItem: -> setCenter:{x, midY(stage area)} forItem:). That is why a lone window never kept the height it
// was put at (Left Half 60 pt low). Our engine: that one setCenter keeps the window's own y. The flag is set by the horizontal-centering step, which
// runs right before it, and cleared when the pass ends.
static BOOL gSMLoneCenterNext = NO;
static BOOL gSMLoneCenterBoth = NO;   // (iPadOS 16.0's pass centres the lone window's x too: then both are kept -- %group SMLayout160)
static id gSMDragItem16;   // (1.8.9, B114: the window the layout pass running now has under a drag -- its draggingItem; DMSMPastEdgeBefore16)
// iPadOS 16.1+'s layout pass (the "auto layout" group's 16.1 variant: the tested one, always chosen on 16.1 and later): installed only where the
// self-check chose it, so on 16.0 nothing is hooked that is not there (16.0's own pass: SMLayout160; 1.3.4 logic test L3).
%group SMLayout161
%hook SBChamoisOverlappingController
- (CGRect)_stageAreaForModel:(id)m chamoisLayoutAttributes:(id)a floatingDockHeight:(double)dock bounds:(CGRect)b prefersStripHidden:(BOOL)strip prefersDockHidden:(BOOL)dh widthThresholdToHideContinuousExposeStrip:(double)w {
    CGRect r = %orig;
    return DMSMOurStageArea(r, b, dock, strip, dh);
}
- (id)_modelByPerformingAutoLayoutForModel:(id)m chamoisLayoutAttributes:(id)a draggingItem:(id)d modelBeforeDragging:(id)b floatingDockHeight:(double)dock bounds:(CGRect)r screenScale:(double)sc prefersStripHidden:(BOOL)sh prefersDockHidden:(BOOL)dh stageInset:(UIEdgeInsets)inset {
    gSMLoneCenterNext = NO;
    id wasDrag = gSMDragItem16; gSMDragItem16 = d;
    id out = %orig;
    gSMDragItem16 = wasDrag;
    gSMLoneCenterNext = NO;
    return out;
}
- (void)_compactSpacingHorizontallyForModel:(id)m withColumns:(id)c chamoisLayoutAttributes:(id)a {
    if (!DMSMFree()) %orig;
}
- (void)_compactSpacingVerticallyForModel:(id)m withColumns:(id)c chamoisLayoutAttributes:(id)a {
    if (!DMSMFree()) %orig;
}
- (void)_expandSpacingHorizontallyForModel:(id)m withColumns:(id)c modelBeforeDragging:(id)b chamoisLayoutAttributes:(id)a draggingItem:(id)d stageArea:(CGRect)r {
    if (!DMSMFree()) %orig;
}
- (void)_expandSpacingVerticallyForModel:(id)m withColumns:(id)c chamoisLayoutAttributes:(id)a stageArea:(CGRect)r {
    if (!DMSMFree()) %orig;
}
- (void)_horizontallyCenterModel:(id)m stageArea:(CGRect)r {
    if (!DMSMFree()) %orig;
    else gSMLoneCenterNext = YES;
}
- (void)_verticallyCenterModel:(id)m withColumns:(id)c stageArea:(CGRect)r {
    if (!DMSMFree()) %orig;
}
- (void)_dodgeFullyOccludedWindowsToNearestVisibleEdgeInModel:(id)m chamoisLayoutAttributes:(id)a draggingItem:(id)d bounds:(CGRect)r {
    if (!DMSMFree()) %orig;
}
%end
%end
// iPadOS 16's layout engine, the parts every 16.x has under these names (snap, the lone window's centre): installed with SMEngine when the
// self-check picked the 16 table (DMSMLayoutGen).
%group SMLayout16
%hook SBChamoisOverlappingController
- (void)_snapPositionToNearestEdgesIfNecessary:(id)m draggingItem:(id)d {
    if (!DMSMFree()) %orig;
}
%end
@interface SBMutableChamoisOverlappingModel : NSObject
@end
%hook SBMutableChamoisOverlappingModel
- (void)setCenter:(CGPoint)c forItem:(id)item {
    if (gSMPostPass160 && DMSMFree()) {   // (iPadOS 16.0's group shift after its layout pass -- SMEngineAPI.h, DMSMShift160X: the window keeps its x)
        SEL get = NSSelectorFromString(@"centerForItem:");
        if (DMSMSigOK(self, get, DMSMSigCenterFor(), "centerForItem:")) c.x = DMSMShift160X(YES, c.x, ((CGPoint (*)(id, SEL, id))objc_msgSend)(self, get, item).x);
    }
    if (gSMLoneCenterNext && DMSMFree()) {   // (the lone-window re-centering, see above: keep the y the window has -- and on iPadOS 16.0 the x too)
        BOOL both = gSMLoneCenterBoth;
        gSMLoneCenterNext = NO; gSMLoneCenterBoth = NO;
        SEL get = NSSelectorFromString(@"centerForItem:");
        if (DMSMSigOK(self, get, DMSMSigCenterFor(), "centerForItem:")) {   // (checked at start too; a coordinate that is not a number is not kept)
            CGPoint own = ((CGPoint (*)(id, SEL, id))objc_msgSend)(self, get, item);
            if (isfinite(own.y)) c.y = own.y;
            if (both && isfinite(own.x)) c.x = own.x;
        }
    }
    %orig(c, item);
}
%end
%end
// iPadOS 16: Stage Manager's own step that keeps every window inside the stage area (-[SBChamoisOverlappingController _constrainModelVertically:
// toStageArea:] / ...Horizontally:) keeps a window TALLER than the area with its bottom on the area's bottom: its top goes above the area, under the
// menu bar, our title bar and traffic lights out of reach (iPad 2, 3 Oct: Settings back from full screen, 737 pt tall in the 649 pt landscape area,
// its top at -40). Our engine's rule, as in the iPadOS 17 pass (DMSMClampCenter): the TOP edge wins -- such a window starts at the area's top and
// reaches down behind the Dock; too wide, its LEFT edge (the traffic lights) wins. Our own requests never ask for a window bigger than the desktop
// (DMSMPlanFitted); this rule is for the windows Stage Manager brings back by itself (a stage kept from the other shape: one left hidden while the
// iPad turned, the App Switcher). Full-screen-sized windows are Apple's (SMFit.h DMSMFitEdgesWin). Optional (not in the start-up check): another
// name or signature on another iPadOS leaves Apple's step as it is, and says so.
static void (*o_SMConstrainV)(id, SEL, id, CGRect), (*o_SMConstrainH)(id, SEL, id, CGRect);
static void DMSMConstrainEdges16(id m, CGRect area, int vertical) {
    if (!DMSMFree() || !DMSMRectSane(area)) return;
    SEL itemsS = NSSelectorFromString(@"items"), sizeS = NSSelectorFromString(@"sizeForItem:"), centerS = NSSelectorFromString(@"centerForItem:");
    SEL setS = NSSelectorFromString(@"setCenter:forItem:"), contS = NSSelectorFromString(@"containerBounds");
    if (!DMSMSigOK(m, itemsS, DMSMSigObj(), "items") || !DMSMSigOK(m, sizeS, DMSMSigSizeFor(), "sizeForItem:") || !DMSMSigOK(m, centerS, DMSMSigCenterFor(), "centerForItem:")
        || !DMSMSigOK(m, setS, DMSMSigSetCenter(), "setCenter:forItem:")) return;
    CGSize container = CGSizeZero;
    if (DMSMSigOK(m, contS, DMSMSigRect(), "containerBounds")) { CGRect cb = ((CGRect (*)(id, SEL))objc_msgSend)(m, contS); if (DMSMRectSane(cb)) container = cb.size; }
    if (!(container.width > 0) || !(container.height > 0)) return;   // (no container known: a full-screen window can't be told apart -- Apple's step as it is)
    id items = ((id (*)(id, SEL))objc_msgSend)(m, itemsS);
    NSArray *list = [items isKindOfClass:[NSArray class]] ? [(NSArray *)items copy] : [items isKindOfClass:[NSOrderedSet class]] ? [(NSOrderedSet *)items array]
                  : [items isKindOfClass:[NSSet class]] ? [(NSSet *)items allObjects] : nil;   // (a copy: the centers change while we go through them)
    for (id it in list) {
        CGSize s = ((CGSize (*)(id, SEL, id))objc_msgSend)(m, sizeS, it);
        CGPoint c = ((CGPoint (*)(id, SEL, id))objc_msgSend)(m, centerS, it), was = c;
        if (!DMSMFitEdgesWin(&c, s, area, container, vertical)) continue;
        BOOL lone = gSMLoneCenterNext; gSMLoneCenterNext = NO;   // (our move is not the lone window's re-centring, which our setCenter: hook keeps out)
        ((void (*)(id, SEL, CGPoint, id))objc_msgSend)(m, setS, c, it);
        gSMLoneCenterNext = lone;
        DM_FEATURE_MARK("sm-top-edge-wins");
        static int logged = 0;
        if (logged < 30) { logged++; DMLog([NSString stringWithFormat:@"[sm] %@ (%.0f x %.0f pt) bigger than the stage area %@: %@ edge kept inside, center %@ -> %@", DMSMItemBundle(it) ?: @"a window", s.width, s.height, NSStringFromCGRect(area), vertical ? @"top" : @"left", NSStringFromCGPoint(was), NSStringFromCGPoint(c)]); }
    }
}
// 1.8.8.3 (SMPastEdge.h): a window the user let go partly past the screen's edge, standing at that very place (DMSMPastEdgeHeldAt), keeps it through
// this step: its place read before Apple's constraint (by the rule against the desktop as it is now: its top under the menu bar; the window a resize
// by hand of one is changing too, DMSMPastEdgeHeld) and given back after it (and after the rule above). Its top above the area's top, or the container
// unknown: kept inside as any other. nil: no such window.
static NSArray<NSArray *> *DMSMPastEdgeBefore16(id m, CGRect area) {
    id dragged = gSMDragItem16 && DMSMWindowDragLive() ? gSMDragItem16 : nil;   // (1.8.9, B114: the window under Stage Manager's own drag, DMSMAppleDragNote)
    if ((!gSMPastEdge.count && !dragged) || !DMSMFree() || !DMSMRectSane(area)) return nil;
    SEL itemsS = NSSelectorFromString(@"items"), sizeS = NSSelectorFromString(@"sizeForItem:"), centerS = NSSelectorFromString(@"centerForItem:");
    SEL setS = NSSelectorFromString(@"setCenter:forItem:"), contS = NSSelectorFromString(@"containerBounds");
    if (!DMSMSigOK(m, itemsS, DMSMSigObj(), "items") || !DMSMSigOK(m, sizeS, DMSMSigSizeFor(), "sizeForItem:") || !DMSMSigOK(m, centerS, DMSMSigCenterFor(), "centerForItem:")
        || !DMSMSigOK(m, setS, DMSMSigSetCenter(), "setCenter:forItem:") || !DMSMSigOK(m, contS, DMSMSigRect(), "containerBounds")) return nil;
    CGRect cb = ((CGRect (*)(id, SEL))DMSM_MSG_STRET)(m, contS);
    if (!DMSMRectSane(cb)) return nil;
    id items = ((id (*)(id, SEL))objc_msgSend)(m, itemsS);
    NSArray *list = [items isKindOfClass:[NSArray class]] ? items : [items isKindOfClass:[NSOrderedSet class]] ? [(NSOrderedSet *)items array]
                  : [items isKindOfClass:[NSSet class]] ? [(NSSet *)items allObjects] : nil;
    NSMutableArray<NSArray *> *held = nil;
    for (id it in list) {
        CGSize s = ((CGSize (*)(id, SEL, id))objc_msgSend)(m, sizeS, it);
        CGPoint c = ((CGPoint (*)(id, SEL, id))objc_msgSend)(m, centerS, it);
        if (dragged && [it isEqual:dragged]) (void)DMSMAppleDragNote(DMSMItemKey(it), &c, s, cb.size);   // (where the finger has it, held by the rule: past an edge, recorded there)
        CGPoint k = c;
        // (its top as kept under the area's top: one recorded at the top edge while the menu bar hid itself is kept under the bar again, past its edge
        //  still -- 1.8.8.4; a window whose kept top is above the area is clamped as before)
        if (!isfinite(c.x) || !isfinite(c.y) || !DMSMPastEdgeHeldAt(c, s, cb.size, &k) || k.y - s.height / 2.0 < CGRectGetMinY(area) - 0.5) continue;
        if (!held) held = [NSMutableArray array];
        [held addObject:@[it, [NSValue valueWithCGPoint:k]]];
    }
    return held;
}
static void DMSMPastEdgeAfter16(id m, NSArray<NSArray *> *held) {
    if (!held.count) return;
    SEL centerS = NSSelectorFromString(@"centerForItem:"), setS = NSSelectorFromString(@"setCenter:forItem:");
    for (NSArray *e in held) {
        CGPoint want = [e[1] CGPointValue], now = ((CGPoint (*)(id, SEL, id))objc_msgSend)(m, centerS, e[0]);
        if (fabs(now.x - want.x) < 0.5 && fabs(now.y - want.y) < 0.5) continue;
        BOOL lone = gSMLoneCenterNext; gSMLoneCenterNext = NO;   // (our move is not the lone window's re-centring, which our setCenter: hook keeps out)
        ((void (*)(id, SEL, CGPoint, id))objc_msgSend)(m, setS, want, e[0]);
        gSMLoneCenterNext = lone;
        DM_FEATURE_MARK("sm-past-edge-kept16");
        static int logged = 0;
        if (logged < 30) { logged++; DMLog([NSString stringWithFormat:@"[smpast] %@ let go past the screen's edge: kept at %@ (Stage Manager's step had %@)", DMSMItemBundle(e[0]) ?: @"a window", NSStringFromCGPoint(want), NSStringFromCGPoint(now)]); }
    }
}
static void DMSMConstrainV16(id self, SEL _cmd, id m, CGRect area) { NSArray *held = DMSMPastEdgeBefore16(m, area); o_SMConstrainV(self, _cmd, m, area); DMSMConstrainEdges16(m, area, 1); DMSMPastEdgeAfter16(m, held); }
static void DMSMConstrainH16(id self, SEL _cmd, id m, CGRect area) { NSArray *held = DMSMPastEdgeBefore16(m, area); o_SMConstrainH(self, _cmd, m, area); DMSMConstrainEdges16(m, area, 0); DMSMPastEdgeAfter16(m, held); }
static void DMSMHookConstrain16(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class oc = objc_getClass("SBChamoisOverlappingController"), mc = objc_getClass("SBMutableChamoisOverlappingModel");
    SEL v = NSSelectorFromString(@"_constrainModelVertically:toStageArea:"), h = NSSelectorFromString(@"_constrainModelHorizontally:toStageArea:");
    NSString *want = DMSMExpect(@encode(void), @encode(id), @encode(CGRect), NULL);
    Method mv = oc ? class_getInstanceMethod(oc, v) : NULL, mh = oc ? class_getInstanceMethod(oc, h) : NULL;
    // (the model's readers and writer as the rule uses them, on the mutable model Apple's pass works on)
    Method ms = mc ? class_getInstanceMethod(mc, NSSelectorFromString(@"sizeForItem:")) : NULL, mcf = mc ? class_getInstanceMethod(mc, NSSelectorFromString(@"centerForItem:")) : NULL;
    Method mset = mc ? class_getInstanceMethod(mc, NSSelectorFromString(@"setCenter:forItem:")) : NULL, mit = mc ? class_getInstanceMethod(mc, NSSelectorFromString(@"items")) : NULL;
    Method mcb = mc ? class_getInstanceMethod(mc, NSSelectorFromString(@"containerBounds")) : NULL;   // (tells a full-screen window, which the rule leaves alone)
    BOOL model = ms && mcf && mset && mit && mcb && [DMSMSigOfMethod(ms) isEqualToString:DMSMSigSizeFor()] && [DMSMSigOfMethod(mcf) isEqualToString:DMSMSigCenterFor()]
              && [DMSMSigOfMethod(mset) isEqualToString:DMSMSigSetCenter()] && [DMSMSigOfMethod(mit) isEqualToString:DMSMSigObj()]
              && [DMSMSigOfMethod(mcb) isEqualToString:DMSMSigRect()];
    if (!model || !mv || !mh || ![DMSMSigOfMethod(mv) isEqualToString:want] || ![DMSMSigOfMethod(mh) isEqualToString:want]) {
        DMLog(@"[smengine] Stage Manager's stage-area constraint is not as expected here: windows bigger than the stage area are kept as Apple keeps them");
        return;
    }
    MSHookMessageEx(oc, v, (IMP)DMSMConstrainV16, (IMP *)&o_SMConstrainV);
    MSHookMessageEx(oc, h, (IMP)DMSMConstrainH16, (IMP *)&o_SMConstrainH);
    DMLog(@"[smengine] a window bigger than the stage area keeps its top and left edges inside (title bar and traffic lights on the screen)");
}
// ---- MSBDCoreDesk* hidden cross-TU bridge functions consumed by MSBDDesktopNotes.m (M12) ----
// The windows' corner radius (Stage Manager's own: rounder than a Mac window): under whichever name this iPadOS has (stageCornerRaddii, sic,
// through 17; stageCornerRadii from 18.2 -- kSMNeeds' alt name, DMSMCornerRadiusSelector).
%group SMCornerRaddii
%hook SBSwitcherChamoisLayoutAttributes
- (double)stageCornerRaddii {   // (sic) the windows' corner radius
    return DMSMFree() ? kSMCornerR : %orig;
}
%end
%end
%group SMCornerRadii
%hook SBSwitcherChamoisLayoutAttributes
- (double)stageCornerRadii {
    return DMSMFree() ? kSMCornerR : %orig;
}
%end
%end
// iPadOS 16.0's layout pass (sm-160; installed only where the check chose the "auto layout" group's 16.0 variant). The same steps as 16.1's under other
// names and argument lists -- decompiled from 20A371 and 20A5349b, -[SBChamoisOverlappingController modelForPreferredModel:initialStageFrame:
// layoutAttributes:draggingItem:modelBeforeDragging:]: snap, keep inside the stage frame, compact and expand the spacing, centre vertically and
// horizontally, a lone window centred on the stage frame (x and y here, 16.1+ only y), dodge. The stage frame is -[SBDisplayItemLayoutAttributesCalculator
// initialStageFrameForAppLayout:...] (16.1+: -_stageAreaForModel:...): ours, full width under the menu bar, above this screen's Dock. After the pass
// the 16.0 calculator moves the whole group sideways toward the middle when it lies right of the centred place (not zero with a full-width frame:
// 1.3.4 logic test, decoded from its block) -- held off for our engine, the windows keep their x (SMEngineAPI.h, DMSMShift160X; the bounding box
// here, the centres in SMLayout16's -setCenter:forItem:). Snap and the lone window's centre are hooked in SMLayout16 (same names on 16.0). Never run
// on a device: Settings says "untested".
%group SMLayout160
%hook SBDisplayItemLayoutAttributesCalculator
- (CGRect)initialStageFrameForAppLayout:(id)al containerOrientation:(long long)o chamoisLayoutAttributes:(id)a floatingDockHeight:(double)dock screenScale:(double)sc bounds:(CGRect)b prefersStripHidden:(BOOL)strip prefersDockHidden:(BOOL)dh {
    CGRect r = %orig;
    return DMSMOurStageArea(r, b, dock, strip, dh);
}
- (id)_appLayoutByPerformingAutoLayoutIfNeededInAppLayout:(id)al containerOrientation:(long long)o chamoisLayoutAttributes:(id)a floatingDockHeight:(double)dock screenScale:(double)sc draggingItem:(id)d overlappingModelBeforeDragging:(id)b bounds:(CGRect)r prefersStripHidden:(BOOL)strip prefersDockHidden:(BOOL)dh {
    DMSMCalc160Enter();   // (its layout pass, then the group shift: DMSMPass160End marks the pass over)
    id out = %orig;
    DMSMCalc160Exit();
    return out;
}
%end
%hook SBChamoisOverlappingModel
- (void)setBoundingBox:(CGRect)box {
    if (gSMPostPass160 && DMSMFree()) {   // (16.0's group shift: the bounding box keeps its x, as its windows do)
        SEL get = NSSelectorFromString(@"boundingBox");
        if (DMSMSigOK(self, get, DMSMSigRect(), "boundingBox")) {
            CGRect cur = ((CGRect (*)(id, SEL))objc_msgSend)(self, get);
            CGFloat x = DMSMShift160X(YES, box.origin.x, cur.origin.x);
            static int logged = 0;
            if (x != box.origin.x && logged < 3) { logged++; DMLog([NSString stringWithFormat:@"[sm] iPadOS 16.0's group shift held off: the windows keep their x (%.1f pt asked)", box.origin.x - x]); }
            box.origin.x = x;
        }
    }
    %orig(box);
}
%end
%hook SBChamoisOverlappingController
- (id)modelForPreferredModel:(id)m initialStageFrame:(CGRect)f layoutAttributes:(id)a draggingItem:(id)d modelBeforeDragging:(id)b {
    gSMLoneCenterNext = NO; gSMLoneCenterBoth = NO;
    DMSMPass160Begin();
    id wasDrag = gSMDragItem16; gSMDragItem16 = d;
    id out = %orig;
    gSMDragItem16 = wasDrag;
    gSMLoneCenterNext = NO; gSMLoneCenterBoth = NO;
    DMSMPass160End();   // (inside the calculator: its group shift comes next)
    return out;
}
- (void)_compactSpacingHorizontallyForModel:(id)m withColumns:(id)c layoutAttributes:(id)a {
    if (!DMSMFree()) %orig;
}
- (void)_compactSpacingVerticallyForModel:(id)m withColumns:(id)c layoutAttributes:(id)a {
    if (!DMSMFree()) %orig;
}
- (void)_expandSpacingHorizontallyForModel:(id)m withColumns:(id)c previousResolvedModelIfAny:(id)p layoutAttributes:(id)a draggingItem:(id)d {
    if (!DMSMFree()) %orig;
}
- (void)_expandSpacingVerticallyForModel:(id)m withColumns:(id)c layoutAttributes:(id)a {
    if (!DMSMFree()) %orig;
}
- (void)_horizontallyCenterModel:(id)m {
    if (!DMSMFree()) %orig;
    else { gSMLoneCenterNext = YES; gSMLoneCenterBoth = YES; }   // (the lone window's centring right after: keep its own place)
}
- (void)_verticallyCenterModel:(id)m withColumns:(id)c {
    if (!DMSMFree()) %orig;
}
- (void)_dodgeFullyOccludedWindowsToNearestVisibleEdgeInModel:(id)m layoutAttributes:(id)a draggingItem:(id)d {
    if (!DMSMFree()) %orig;
}
%end
%end
// iPadOS 16.0's size grid (sm-160; "size grid" chose its 16.0 variant): sizes are rounded by -[SBDisplayItemLayoutGrid nearestGridSizeForProposedSize:...]
// (16.1+: the gridWidths / gridHeights lists and -_nearestGridSizeForSize:..., hooked in SMEngine). Our engine: a window keeps the size it is given,
// from Apple's smallest grid size up to the bounds, and no taller than the stage area above this screen's Dock -- as on 16.1+.
%group SMGrid160
%hook SBDisplayItemLayoutGrid
- (CGSize)nearestGridSizeForProposedSize:(CGSize)size inBounds:(CGRect)b contentOrientation:(long long)o layoutRestrictionInfo:(id)info screenScale:(double)sc chamoisLayoutAttributes:(id)a {
    CGSize g = %orig;
    if (!DMSMFree() || !isfinite(size.width) || !isfinite(size.height) || size.width <= 0 || size.height <= 0) return g;
    CGSize mn = CGSizeZero;
    SEL minSel = NSSelectorFromString(@"minGridSizeForBounds:contentOrientation:layoutRestrictionInfo:screenScale:chamoisLayoutAttributes:");
    if (DMSMSigOK(self, minSel, DMSMSigMinGrid(), "minGridSizeForBounds:")) mn = ((CGSize (*)(id, SEL, CGRect, long long, id, double, id))objc_msgSend)(self, minSel, b, o, info, sc, a);
    CGFloat maxW = CGRectGetWidth(b) > 0 ? CGRectGetWidth(b) : size.width, maxH = CGRectGetHeight(b) > 0 ? CGRectGetHeight(b) : size.height;
    NSNumber *dock = gSMDockHeightBySize[NSStringFromCGSize(b.size)];
    {   // (Settings > Dock > Position, as -_nearestGridSizeForSize:)
        CGSize main = [UIScreen mainScreen].bounds.size;
        int dockSide = CGSizeEqualToSize(b.size, main) || CGSizeEqualToSize(b.size, CGSizeMake(main.height, main.width)) ? DMDockSideNow(b.size) : MSBDDockBottom;
        if (dockSide) { dock = nil; maxW = MIN(maxW, DMDockSideDesktopOf(b.size, dockSide).size.width); maxH = MIN(maxH, CGRectGetHeight(b) - (DMSMTopBarOf(b.size) + kSMBarH)); }
    }
    if (dock.doubleValue > 0 && CGRectGetHeight(b) > 0) maxH = MIN(maxH, CGRectGetHeight(b) - dock.doubleValue - 2.0 - (DMSMTopBarOf(b.size) + kSMBarH));
    CGSize r = CGSizeMake(MIN(size.width, maxW), MIN(size.height, maxH));
    if (isfinite(mn.width) && isfinite(mn.height)) r = CGSizeMake(MAX(r.width, mn.width), MAX(r.height, mn.height));
    static int logged = 0;
    if (logged < 3) { logged++; DMLog([NSString stringWithFormat:@"[sm] grid size %@ -> kept %@ (16.0's grid: %@)", NSStringFromCGSize(size), NSStringFromCGSize(r), NSStringFromCGSize(g)]); }
    return r;
}
%end
%end
// ---- iPadOS 17's layout engine (SBContinuousExposeAutoLayoutController) -------------------------------------------------------------------------
// iPadOS 17 replaced SBChamoisOverlappingController / SBMutableChamoisOverlappingModel (the hooks of SMLayout16) with an auto-layout controller
// working on a "space" of "items" (SMEngineAPI.h). NOT RUN ON A DEVICE BY US: written from the 17.0.3 runtime headers (MTACS) and the 17.6.1
// decompile (SuperChaoM/iPhone15-3_17.6.1_21G101_Restore, SpringBoard.framework). What that decompile shows the 17 pass does:
//  -spaceByPerformingAutoLayoutWithSpace:previousSpace:configuration:options: -- with a previous space: (options & 1) new windows go to the stage's
//   left edge, vertically centred, and the whole group is re-centred; or, one window fewer than before (3+), the rest is compacted, dodged and the
//   group re-centred. Then -_performAutoLayoutWithSpace:configuration:stageInset: and bookkeeping (stage area, bounding box, strip visibility,
//   compacted frames for the switcher, peeking items).
//  -_performAutoLayoutWithSpace:... -- every window's center kept inside the container inset by the screen edge padding; windows with no place
//   (0,0) centred; ONE window "in its default position" centred in the stage area (the 16 lone-window re-centring, now x and y); otherwise snap to
//   edges and centre, dodge fully covered windows, scale anchors, and (covered windows peeking) the pass again with insets.
// Our engine keeps windows where they were put, like a Mac (as SMLayout16 does on 16):
//  - the stage area: the same rule as 16 (DMSMOurStageArea), with the bounds and Dock height from the configuration;
//  - no previous space handed to the pass (both of its re-arranging branches are skipped; nil is what Apple's own window-drag modifier passes);
//  - compaction, dodging and snapping skipped;
//  - the lone window keeps its place (its "default position" flag hidden from that one pass, then put back as it was);
//  - windows kept inside OUR stage area instead of the padded container (as 16 kept them inside the stage area): full-width windows, the top below
//    the menu bar and our title bar. A full-screen-sized window, a new window with no place yet, and anything unreadable: Apple's result as it is.
// Everything read or written through SMEngineAPI.h's checked wrappers; a refusal leaves Apple's pass alone. Diagnostics: DMSM17DiagSoon.
static unsigned gSM17Count[8];   // (how often each part acted, for the diagnostics record: 0 stage area, 1 no previous space, 2 compaction skipped,
                                 //  3 dodge skipped, 4 snap skipped, 5 lone window kept, 6 windows kept inside our stage area, 7 passes)
static NSString *gSM17LastArea;
static void DMSM17Note(int k) { if (k >= 0 && k < 8 && gSM17Count[k] < 1000) { gSM17Count[k]++; if (gSM17Count[k] == 1 || gSM17Count[k] == 50) DMSM17DiagSoon(); } }
static __thread int gSM17Depth = 0;   // (_performAutoLayout... runs itself again for peeking windows: only the outer pass is adjusted)
%group SMLayout17
%hook SBContinuousExposeAutoLayoutController
- (CGRect)stageAreaForSpace:(id)space configuration:(id)cfg {
    CGRect r = %orig;
    CGRect b; double dock = 0;
    // (the configuration unreadable, or Apple's area not a rectangle: Apple's area as it is)
    if (!DMSMRectSane(r) || !DMSMCfgBounds(cfg, &b) || !DMSMCfgDock(cfg, &dock)) return r;
    BOOL strip = DMSMCfgChamoisFlag(cfg, @"prefersStripHidden"), dh = DMSMCfgChamoisFlag(cfg, @"prefersDockHidden");
    CGRect o = DMSMOurStageArea(r, b, dock, strip, dh);
    if (!DMSMRectSane(o)) return r;
    if (!CGRectEqualToRect(o, r)) DMSM17Note(0);
    if (gSM17Count[0] < 20) {
        NSString *l = [NSString stringWithFormat:@"stage area %@ (Apple's %@, bounds %@, dock %.1f, strip hidden %d, dock hidden %d)", NSStringFromCGRect(o), NSStringFromCGRect(r), NSStringFromCGRect(b), dock, strip, dh];
        if (![l isEqualToString:gSM17LastArea]) { gSM17LastArea = l; DMSM17DiagSoon(); }
    }
    return o;
}
- (id)spaceByPerformingAutoLayoutWithSpace:(id)space previousSpace:(id)prev configuration:(id)cfg options:(unsigned long long)opt {
    if (!DMSMFree() || !prev) return %orig;
    DMSM17Note(1);
    if (DMTestFlag("/tmp/macstatusbar-debug") && gSM17Count[1] <= 3) DMLog([NSString stringWithFormat:@"[sm17] auto-layout without the previous space (options %llu): no re-centring of the group", opt]);
    return %orig(space, nil, cfg, opt);
}
- (CGRect)_performAutoLayoutWithSpace:(id)space configuration:(id)cfg stageInset:(UIEdgeInsets)inset {
    if (!DMSMFree() || gSM17Depth > 0) {
        gSM17Depth++;
        CGRect inner = %orig;
        gSM17Depth--;
        return inner;
    }
    DMSM17Note(7);
    // (each window's place and size before Apple's pass, and a lone system-managed window's flag hidden from it: SMEngineAPI.h DMSM17PassBegin)
    CGRect container = CGRectZero;
    BOOL haveContainer = DMSMCfgBounds(cfg, &container);
    DMSM17Pass pass = DMSM17PassBegin(space, haveContainer, container);
    pass.kept = DMSMPastEdgeHeldAt;   // (1.8.8.3: a window the user let go partly past the screen's edge, at that place, keeps it: SMPastEdge.h)
    pass.dragged = DMSMAppleDragPass17;   // (1.8.9, B114: and the window under Stage Manager's own drag, where the finger has it -- DMSMAppleDragNote)
    BOOL lone = pass.loneHidden;
    gSM17Depth++;
    CGRect area = %orig;
    gSM17Depth--;
    // every window back at its place inside our stage area (what Apple's pass returns: the area of -stageAreaForSpace:, ours), not the padded
    // container; the lone window's flag back as it was
    int moved = DMSM17PassEnd(&pass, area);
    if (pass.keptPast > 0) {
        DM_FEATURE_MARK("sm-past-edge-kept17");
        static int logged = 0;
        if (logged < 30) { logged++; DMLog([NSString stringWithFormat:@"[smpast] %d window(s) let go past the screen's edge kept at their place (stage area %@)", pass.keptPast, NSStringFromCGRect(area)]); }
    }
    if (lone) DMSM17Note(5);
    if (moved > 0) DMSM17Note(6);
    if (DMTestFlag("/tmp/macstatusbar-debug") && moved > 0 && gSM17Count[6] <= 10) DMLog([NSString stringWithFormat:@"[sm17] %d window(s) kept at their place inside the stage area %@", moved, NSStringFromCGRect(area)]);
    return area;
}
- (void)_compactSpacingBetweenItemsInSpace:(id)space configuration:(id)cfg {
    if (DMSMFree()) { DMSM17Note(2); return; }
    %orig;
}
- (void)dodgeFullyOccludedWindowsToNearestVisibleEdgeForSpace:(id)space configuration:(id)cfg {
    if (DMSMFree()) { DMSM17Note(3); return; }
    %orig;
}
- (void)snapPositionToNearestEdgesIfNecessaryForSpace:(id)space stageArea:(CGRect)area configuration:(id)cfg {
    if (DMSMFree()) { DMSM17Note(4); return; }
    %orig;
}
%end
%end

// The user quitting an app -- the App Switcher's swipe-up, and (since the quit fix) our own red light and Force Quit -- ends it as a graceful
// "User Initiated Quit" (reason 1, 0xDEADFA11). That is exactly the set that must not be prewarmed again, so it is recorded here, at the one place
// every one of them passes (FrontBoard runs in SpringBoard). Only reason 1 is taken (a crash, a jetsam, a background kill or a relaunch is not the
// user quitting). The set itself is only ever changed on the main thread (FrontBoard may call these on its own queue, while a tap or an open
// clears an app on the main thread: external logic test C3, 25 Oct).
// A quit also forgets the app's Mac Switcher desktop records (DMMSWForgetApp), whichever way it came: only our Force Quit did, so an app quit with
// the App Switcher's swipe-up while its window was on another desktop was opened again at its old place when that desktop came (DMMSWRelaunchClosed
// takes a record without its window for an app iPadOS closed), and one full screen there came back too (audit M9 of 1.8.7.2). Not inside
// DMPrewarmQuitAdd, which returns early for an app already on the set. Our Force Quit still forgets first, before it closes the windows; its kill
// then passes here and finds nothing left. MilkyWay4 keeps the window of a killed app, so its window on another desktop closes too, as our Force
// Quit closes it (DMMSWMWCloseQuitAway), once the kill itself is through: MilkyWay's close never runs inside FrontBoard's kill, and the quitting
// mark keeps the window away meanwhile.
static void DMPrewarmQuitAddFromKill(id process, long long reason) {
    if (reason != 1) return;
    NSString *b = DMCall(process, @"bundleIdentifier");
    if (![b isKindOfClass:[NSString class]]) return;
    NSString *bid = [b copy];
    DMNoteAppQuitting(bid);   // (the App Switcher clean-up: the app's next end is this quit)
    dispatch_async(dispatch_get_main_queue(), ^{ DMWindowPinOnBundleClosed(bid); });
    dispatch_block_t quit = ^{ DMPrewarmQuitAdd(bid); DMMSWForgetApp(bid); dispatch_async(dispatch_get_main_queue(), ^{ DMMSWMWCloseQuitAway(bid); }); };
    if ([NSThread isMainThread]) quit();
    else dispatch_async(dispatch_get_main_queue(), quit);
}
%group SMMainHooks
%hook FBApplicationProcess
- (void)killForReason:(long long)reason andReport:(BOOL)report withDescription:(id)desc completion:(id)completion {
    DMPrewarmQuitAddFromKill(self, reason);
    %orig;
}
- (void)killForReason:(long long)reason andReport:(BOOL)report withDescription:(id)desc {
    DMPrewarmQuitAddFromKill(self, reason);
    %orig;
}
%end
%end

// iPadOS 17: our full screen inside a desktop is laid out over the whole screen (green, DMSMSetFullScreenInStage).
// 17 works out the frame of a maximized window (sizing policy 2) that shares its stage with other windows as the largest window of the stage's size
// grid (884 x 1270 pt on a 1024 x 1366 pt portrait screen, 17.5.1), not the whole screen; its auto-layout pass then hands every window the sizing
// policy its laid-out size calls for, and a maximized window that is not as big as the container is put back to snap-to-grid (17.5.1 runtime trace,
// round 2 of the port: "policy 2 -> 0" right after an auto-layout of "Clock 884 x 1270 in a 1024 x 1366 container"; Apple's own Enter Full
// Screen moves the window into a stage of its own, where its frame is the container and the policy stays). Ours shares the desktop with its
// windows (they can come in front of it, as on 16.7.7 and with our other engines), so the frame of a maximized window in a shared stage is the
// container, here where SpringBoard works it out: the auto-layout then sees a whole-screen window and keeps it maximized. Only with our engine
// running (free placement) and Stage Manager's windowing on, only for a window role (not the floating or centre one) of a stage of more than one
// window whose own attributes say maximized; everything else gets Apple's frame as it is.
static unsigned gSMFull17;   // (how often a shared stage's maximized window got the whole screen: the diagnostics record)
static CGRect (*o_SMFrameForRole17)(id, SEL, long long, id, CGRect, long long, id, double, double, BOOL, BOOL, BOOL, BOOL);
static CGRect DMSMFrameForRole17(id self, SEL _cmd, long long role, id appLayout, CGRect bounds, long long orientation, id chamois, double dock, double scale, BOOL windowing, BOOL stripHidden, BOOL dockHidden, BOOL skip) {
    CGRect r = o_SMFrameForRole17(self, _cmd, role, appLayout, bounds, orientation, chamois, dock, scale, windowing, stripHidden, dockHidden, skip);
    if (!DMSMWholeScreenFrame17(windowing, DMSMFree(), role, r, bounds, 2, 2)) return r;   // (the cheap part first: no stage read for most calls)
    NSDictionary *map = DMSMStageItemsMap(appLayout);
    if (map.count < 2) return r;   // (a window alone in its stage: Apple's own full screen, already the container)
    for (id it in map) {
        if (DMSMRoleOr(appLayout, it, 0) != role) continue;
        if (!DMSMWholeScreenFrame17(windowing, YES, role, r, bounds, map.count, DMSMPolicyOr(map[it], 0))) return r;
        DM_FEATURE_MARK("sm-full-screen-17");
        if (gSMFull17 < 100000) gSMFull17++;
        if (gSMFull17 == 1) DMSM17DiagSoon();
        if (DMTestFlag("/tmp/macstatusbar-debug") && gSMFull17 <= 3) DMLog([NSString stringWithFormat:@"[sm17] full screen in a desktop of %lu windows: frame %@ (Apple's %@)", (unsigned long)map.count, NSStringFromCGRect(bounds), NSStringFromCGRect(r)]);
        return bounds;
    }
    return r;
}
// iPadOS 17 handles an icon tap in -[SBIconView _handleTapWithModifierFlags:] (the modifier keys of a pointer click, 0 for a finger) and no longer
// calls -_handleTap, the engine's tap hook (SMEngine group): a Dock or Home Screen tap was never added to the stage on screen -- every one was
// SpringBoard's own launch, which shows the app's last stage with every window that once shared it (KT 24 Oct, RC3: Sileo from the Dock
// brought Settings with it; root cause found with the debug twin: no tap reached DMSMAddToStage on 17). A plain tap is added to the stage as on
// 16; one with modifier keys stays SpringBoard's own (the launch join still makes it one window of the desktop). Optional: the method missing or
// of another signature leaves -_handleTap's hook alone, as on 16.
static void (*o_SMIconTapMods)(id, SEL, long long);
static void DMSMIconTapMods(id self, SEL _cmd, long long flags) {
    NSString *bundle = DMIconViewApp(self);   // (none for Activity Monitor's icon: no app to add, its tap is its own launch)
    BOOL was = gSMInIconTap;
    if (!was && [bundle isKindOfClass:[NSString class]] && MSBDWebAppEngineBlocksOpen(bundle)) return;   // (372: refuse including modifier-flag clicks, before closing App Library)
    BOOL library = !was && DMSMEngine() && [bundle isKindOfClass:[NSString class]] && DMLibraryVisible();   // (a click with modifier keys too)
    if (!was && !flags && DMSMEngine() && [bundle isKindOfClass:[NSString class]]) {
        DM_FEATURE_MARK("sm-icon-tap-17");
        DMSMLogIconTap(bundle, (UIView *)self, @"_handleTapWithModifierFlags:");
        gSMInIconTap = YES;
        BOOL added = DMSMAddToStage(bundle, (UIView *)self);
        gSMInIconTap = was;
        if (added) { if (library) DMSMLibraryLaunched(bundle); return; }
    }
    gSMInIconTap = YES;
    o_SMIconTapMods(self, _cmd, flags);
    gSMInIconTap = was;
    if (library) DMSMLibraryLaunched(bundle);
}
static void DMSMHookIconTap17(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class c = objc_getClass("SBIconView");
    SEL s = NSSelectorFromString(@"_handleTapWithModifierFlags:");
    Method m = c ? class_getInstanceMethod(c, s) : NULL;
    if (!m) return;   // (16: -_handleTap is the tap)
    if (![DMSMSigOfMethod(m) isEqualToString:DMSMExpect(@encode(void), @encode(long long), NULL)]) { DMLog(@"[smengine] -[SBIconView _handleTapWithModifierFlags:] is not as expected here: icon taps stay SpringBoard's own launches (joined to the desktop)"); return; }
    MSHookMessageEx(c, s, (IMP)DMSMIconTapMods, (IMP *)&o_SMIconTapMods);
}
static void DMSMHookFullScreen17(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class c = objc_getClass("SBDisplayItemLayoutAttributesCalculator");
    SEL s = NSSelectorFromString(@"_frameForLayoutRole:inAppLayout:containerBounds:containerOrientation:chamoisLayoutAttributes:floatingDockHeight:screenScale:isChamoisWindowingUIEnabled:prefersStripHidden:prefersDockHidden:skipAutoLayout:");
    Method m = c ? class_getInstanceMethod(c, s) : NULL;
    if (!m || ![DMSMSigOfMethod(m) isEqualToString:DMSMSigFrameForRole17()]) { DMLog(@"[smengine] iPadOS 17's window frame method is not as expected here: green makes a window as big as the desktop allows, not full screen"); return; }
    MSHookMessageEx(c, s, (IMP)DMSMFrameForRole17, (IMP *)&o_SMFrameForRole17);
}
// iPadOS 17+: how close to the screen's sides a window may come. Stage Manager caps every window that is not as big as the screen at the container
// less its "valid stage area insets" -- -[SBContinuousExposeAutoLayoutController valid{Leading,Trailing,Top,Bottom}StageAreaInsetsWith
// Configuration:], each a list of the insets that side may have, sorted largest first, the last (smallest) one the limit -- and, in a stage of two or
// more windows, less the occlusion-dodging peek too (-[SBSwitcherChamoisLayoutAttributes stageOcclusionDodgingPeekLength], the width a window
// pushed aside keeps showing). Read on the A12Z (18.5 22F76): leading [strip, strip / 2, padding] (or [strip, padding]), trailing and top [padding],
// bottom [padding + Dock, padding]; padding (the screen edge padding) 48 pt, peek 44 pt. The cap is -[SBDisplayItemLayoutAttributesCalculator
// _frameForLayoutRole:...] (a window's frame: width at most the container less both side limits and the peek, height less the top and bottom
// limits; size only, the place is the window's), the same at each step of a resize (-[SBItemResizeGestureSwitcherModifier
// _responseForGestureUpdateAtGestureEnd:], where a dragged side also snaps to the nearest inset of its list); the lists also make Apple's own stage
// area (-stageAreaForSpace:configuration:, ours instead: hooked above). 17.5.1 caps the same way (a maximized window sharing its stage: 884 x 1270
// pt in a 1024 x 1366 screen = 1024 less 48 + 48 + 44, 1366 less 48 + 48).
// Our engine's stage area is the whole desktop, side edge to side edge (DMSMOurStageArea), and dodging is off (-dodgeFully...: skipped above) -- but
// the cap still kept Apple's padding and peek: Window > Fill Screen came out 1270 pt wide and centred, 48 pt from both sides, and 1226 pt wide (70 pt
// from each side) with another window on the desktop (A12Z 18.5, KT 31 Oct: "gaps on the side"); Top and Bottom Half, Fit to Window's lone window
// With our engine both side lists and the top list are our stage area's -- no side inset unless the Dock stands there, and the top inset at our menu bar
// and title bar (24 pt while the menu bar hides itself, instead of iPadOS 18.5's 61 pt padding which snapped and clamped a dragged top edge 13 to 37 pt
// below the top) -- and the peek is none (nothing is pushed aside to peek). Optional: a method missing or of another
// signature leaves Apple's value there (and that part of the cap). debug: /tmp/msb-sm-appleinsets = Apple's lists and peek, to compare.
static id (*o_SMLeadingInsets17)(id, SEL, id), (*o_SMTrailingInsets17)(id, SEL, id), (*o_SMTopInsets17)(id, SEL, id);
static double (*o_SMPeekLength17)(id, SEL);
static unsigned gSMEdgeReach17;   // (how often a side's list or the peek was our engine's: the diagnostics record)
static BOOL DMSMEdgeReachOurs17(void) {
    if (!DMSMFree() || DMTestFlag("/tmp/msb-sm-appleinsets")) return NO;
    DM_FEATURE_MARK("sm-edge-reach-17");
    if (gSMEdgeReach17 < 100000 && ++gSMEdgeReach17 == 1) DMSM17DiagSoon();
    return YES;
}
// Settings > Dock > Position: the Dock's side has our desktop's limit, the strip it takes, not 0; and the bottom's list, [padding + Dock, padding] (A12Z 18.5: [141.5, 61]),
// is no longer "less than our Dock takes" with no Dock at the bottom: left alone it cut Fill 30 pt short of the bottom (window height at most the screen less the
// top's and the bottom's padding). There it is [0]: the screen's bottom edge is the limit and the place a resized bottom side snaps to. The same while the Dock hides
// itself (Settings > Dock > Automatically Hide and Show the Dock, 1.8.4: Fill again 30 pt short of the bottom, A12Z 18.5).
static NSArray *DMSMSideInsets17(BOOL leading) {
    CGSize scr = [UIScreen mainScreen].bounds.size;
    int dockSide = DMDockSideNow(scr);
    if (dockSide) {
        BOOL rtl = [UIApplication sharedApplication].userInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
        BOOL atLeft = rtl ? !leading : leading;
        if (atLeft == (dockSide == MSBDDockLeft)) { CGRect u = DMUsableArea(); return @[@(atLeft ? CGRectGetMinX(u) : scr.width - CGRectGetMaxX(u))]; }
    }
    return @[@0.0];
}
static id DMSMLeadingInsets17(id self, SEL _cmd, id cfg) { id v = o_SMLeadingInsets17(self, _cmd, cfg); return DMSMEdgeReachOurs17() ? DMSMSideInsets17(YES) : v; }
static id DMSMTrailingInsets17(id self, SEL _cmd, id cfg) { id v = o_SMTrailingInsets17(self, _cmd, cfg); return DMSMEdgeReachOurs17() ? DMSMSideInsets17(NO) : v; }
static id DMSMTopInsets17(id self, SEL _cmd, id cfg) {
    id v = o_SMTopInsets17(self, _cmd, cfg);
    if (!DMSMEdgeReachOurs17() || !(gSMStatusBarOrigH >= 0)) return v;
    CGRect b;
    UIScreen *s = DMSMCfgBounds(cfg, &b) ? DMSMScreenOfSize(b.size) : [UIScreen mainScreen];
    if (!s) return v;
    BOOL tv = s != [UIScreen mainScreen];
    CGFloat title = DMTestFlag("/tmp/msb-sm-nochrome") ? 0.0 : kSMBarH;
    CGFloat top = !tv ? MSBDBarAHSMStageTop(gSMStatusBarOrigH, DMMenuBarHeight(), title, DMAutoHideLayout())
                      : ((DMTVBarSizeNow() == gDMBarSize) ? MSBDBarAHSMStageTop(gSMStatusBarOrigH, DMMenuBarHeight(), title, 0)
                                                          : fmax(gSMStatusBarOrigH, DMTVBarHeight()) + title);
    return isfinite(top) ? @[@(MAX(0.0, top))] : v;
}
static id (*o_SMBottomInsets17)(id, SEL, id);
static id DMSMBottomInsets17(id self, SEL _cmd, id cfg) {
    id v = o_SMBottomInsets17(self, _cmd, cfg);
    CGRect b;   // (1.8.7: the display of the pass, by its container's size as the stage area's pass reads it: its own Dock hiding itself; unreadable, the iPad's)
    BOOL hides = DMSMCfgBounds(cfg, &b) ? DMDockAutoHidesOnSize(b.size) : DMDockAutoHides();
    return DMSMFree() && (DMDockSideNow([UIScreen mainScreen].bounds.size) || hides) ? @[@0.0] : v;
}
// (hooked from the first Left or Right on, or the first time the Dock hides itself, once the 17 / 18 hooks are in -- never at the bottom with the Dock shown, where
//  nothing of the side Dock is hooked: code review 1.8.2, 12. Asked by DMSMHookEdgeReach17 and wherever the position or the auto-hide answer is taken, DMDockSideNow,
//  DMDockChangedRelayout and DMDockAutoHides)
static BOOL gSMEdgeReach17In = NO;
static void DMSMHookBottomInsets17(void) {
    static BOOL done = NO;
    if (done || !gSMEdgeReach17In || (gDMDockPosition != MSBDDockLeft && gDMDockPosition != MSBDDockRight && gDMDockAutoHideTaken <= 0 && !DMDockAutoHideAnyTakenOn())) return;
    done = YES;
    Class c = objc_getClass("SBContinuousExposeAutoLayoutController");
    SEL bot = NSSelectorFromString(@"validBottomStageAreaInsetsWithConfiguration:");
    Method mb = c ? class_getInstanceMethod(c, bot) : NULL;
    NSString *list = DMSMExpect(@encode(id), @encode(id), NULL);
    if (mb && [DMSMSigOfMethod(mb) isEqualToString:list]) MSHookMessageEx(c, bot, (IMP)DMSMBottomInsets17, (IMP *)&o_SMBottomInsets17);
    else DMLog(@"[smengine] iPadOS 17's bottom insets for windows are not as expected here: with the Dock at a screen side a window stays Stage Manager's padding short of the bottom");
}
// 1.7.5 item 9: Stage Manager's own resize snap (17 / 18) takes a dragged side to the nearest place when it is closer than stageInterItemSpacing +
// stageOcclusionDodgingPeekLength (-[SBItemResizeGestureSwitcherModifier _responseForGestureUpdateAtGestureEnd:], 18.5 disassembled: the nearest
// side over the stage's windows, then "nearest < spacing + peek length", the peek length read there for nothing else). With our engine the spacing is
// our 6 pt gap and the peek length 0 (windows never dodge, below), so it reached 6 pt; our other engines' reach is 10 (WindowSnap.h). While that
// method runs the peek length is the difference, 4 pt: Stage Manager's snap reaches 10 pt and still puts the side one 6 pt gap from its neighbour.
// Debug: /tmp/msb-sm-applereach (the 6 pt reach of 1.7.4).
static int gSMResizeResponseDepth = 0;
static double DMSMPeekLength17(id self, SEL _cmd) {
    double v = o_SMPeekLength17(self, _cmd);
    if (!DMSMEdgeReachOurs17()) return v;
    if (gSMResizeResponseDepth > 0 && !DMTestFlag("/tmp/msb-sm-applereach")) { DM_FEATURE_MARK("sm-resize-snap-reach-10"); return kMSBDSnapResizeDistance - kMSBDSnapGap; }
    return 0.0;
}
static id (*o_SMResizeResponse)(id, SEL, BOOL);
static id DMSMResizeResponse(id self, SEL _cmd, BOOL atEnd) {
    gSMResizeResponseDepth++;
    id r = o_SMResizeResponse(self, _cmd, atEnd);
    gSMResizeResponseDepth--;
    return r;
}
// 1.7.4 item 15 (KT's default for the 1.7.3 snapping question): Stage Manager's own resize snap on 17 / 18 put a dragged side one
// -[SBSwitcherChamoisLayoutAttributes stageInterItemSpacing] (10 pt, 17.5.1 and 18.5) from a neighbour's side -- every snap of ours keeps windows
// our layouts' 6 pt apart (WindowSnap.h kMSBDSnapGap). With our engine that spacing is the 6 pt too: one gap on every engine and iPad. Apple's
// resize snap takes a side within one spacing of its place, so that reach is 6 pt now too (was 10: 18.5, a side let go 9 pt short of 680
// stayed); which sides it lines up stays its own. Its move snap reads the same spacing, a pass our engine skips (free placement). Debug:
// /tmp/msb-sm-applegap (Apple's own 10).
static double (*o_SMInterItem17)(id, SEL);
static double DMSMInterItem17(id self, SEL _cmd) {
    double v = o_SMInterItem17(self, _cmd);
#if DEBUG
    if (DMTestFlag("/tmp/msb-sm-gapcallers")) {   // (debug, 1.7.5 item 9: which of SpringBoard's code reads the gap -- each place once: image, offset, symbol)
        static NSMutableSet<NSNumber *> *seen; if (!seen) seen = [NSMutableSet set];
        void *ra = __builtin_return_address(0);
        if (![seen containsObject:@((uintptr_t)ra)] && seen.count < 60) {
            [seen addObject:@((uintptr_t)ra)];
            Dl_info di; memset(&di, 0, sizeof di); dladdr(ra, &di);
            const char *img = di.dli_fname ? (strrchr(di.dli_fname, '/') ? strrchr(di.dli_fname, '/') + 1 : di.dli_fname) : "?";
            DMLog([NSString stringWithFormat:@"[smgap] the gap read from %s+0x%lx (%s+0x%lx, return address %p)", img, (unsigned long)((uintptr_t)ra - (uintptr_t)di.dli_fbase),
                   di.dli_sname ?: "?", di.dli_saddr ? (unsigned long)((uintptr_t)ra - (uintptr_t)di.dli_saddr) : 0UL, ra]);
        }
    }
    if (DMTestFlag("/tmp/msb-sm-applegap")) return v;
#endif
    if (!DMSMEngine()) return v;
    static BOOL told = NO;
    if (!told) { told = YES; DMLog([NSString stringWithFormat:@"[sm17] Stage Manager's own gap between windows %.1f pt: %.1f with our engine (one gap with every engine's snapping)", v, kMSBDSnapGap]); }
    return kMSBDSnapGap;
}
static void DMSMHookInterItemGap17(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    {   // (1.7.5 item 9: the reach of Stage Manager's resize snap, DMSMPeekLength17 -- only where the method is there with its known type)
        Class rm = objc_getClass("SBItemResizeGestureSwitcherModifier");
        SEL resp = NSSelectorFromString(@"_responseForGestureUpdateAtGestureEnd:");
        Method mr = rm ? class_getInstanceMethod(rm, resp) : NULL;
        if (mr && [DMSMSigOfMethod(mr) isEqualToString:DMSMExpect(@encode(id), @encode(BOOL), NULL)]) MSHookMessageEx(rm, resp, (IMP)DMSMResizeResponse, (IMP *)&o_SMResizeResponse);
        else DMLog(@"[smengine] Stage Manager's resize gesture is not as expected here: its own resize snap reaches 6 pt");
    }
    Class a = objc_getClass("SBSwitcherChamoisLayoutAttributes");
    SEL gap = NSSelectorFromString(@"stageInterItemSpacing");
    Method m = a ? class_getInstanceMethod(a, gap) : NULL;
    if (m && [DMSMSigOfMethod(m) isEqualToString:DMSMSigDouble()]) { MSHookMessageEx(a, gap, (IMP)DMSMInterItem17, (IMP *)&o_SMInterItem17); DM_FEATURE_MARK("sm-resize-snap-gap-6"); }
    else DMLog(@"[smengine] Stage Manager's gap between windows is not as expected here: its own resize snap keeps its 10 pt");
}
static void DMSMHookEdgeReach17(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class c = objc_getClass("SBContinuousExposeAutoLayoutController"), a = objc_getClass("SBSwitcherChamoisLayoutAttributes");
    SEL lead = NSSelectorFromString(@"validLeadingStageAreaInsetsWithConfiguration:"), trail = NSSelectorFromString(@"validTrailingStageAreaInsetsWithConfiguration:");
    SEL peek = NSSelectorFromString(@"stageOcclusionDodgingPeekLength");
    Method ml = c ? class_getInstanceMethod(c, lead) : NULL, mt = c ? class_getInstanceMethod(c, trail) : NULL, mp = a ? class_getInstanceMethod(a, peek) : NULL;
    NSString *list = DMSMExpect(@encode(id), @encode(id), NULL);
    if (ml && mt && [DMSMSigOfMethod(ml) isEqualToString:list] && [DMSMSigOfMethod(mt) isEqualToString:list]) {
        MSHookMessageEx(c, lead, (IMP)DMSMLeadingInsets17, (IMP *)&o_SMLeadingInsets17);
        MSHookMessageEx(c, trail, (IMP)DMSMTrailingInsets17, (IMP *)&o_SMTrailingInsets17);
    } else DMLog(@"[smengine] iPadOS 17's side insets for windows are not as expected here: windows keep Stage Manager's side padding (48 pt from the sides)");
    SEL top = NSSelectorFromString(@"validTopStageAreaInsetsWithConfiguration:");
    Method mtop = c ? class_getInstanceMethod(c, top) : NULL;
    if (mtop && [DMSMSigOfMethod(mtop) isEqualToString:list]) MSHookMessageEx(c, top, (IMP)DMSMTopInsets17, (IMP *)&o_SMTopInsets17);
    else DMLog(@"[smengine] iPadOS 17's top insets for windows are not as expected here: windows keep Stage Manager's top padding");
    gSMEdgeReach17In = YES;
    DMSMHookBottomInsets17();   // (Settings > Dock > Position: Apple's bottom limit for a window, with Left or Right chosen only)
    if (mp && [DMSMSigOfMethod(mp) isEqualToString:DMSMSigDouble()]) MSHookMessageEx(a, peek, (IMP)DMSMPeekLength17, (IMP *)&o_SMPeekLength17);
    else DMLog(@"[smengine] iPadOS 17's occlusion peek is not as expected here: with two or more windows a window stays 44 pt short of the full width");
}
// iPadOS 17 (untested, "Enable Anyway" on): what the engine's check found and what the 17 layout hooks did, as a diagnostics record for Report a
// Problem (common/Diag.h, "StageManager"; names and numbers only). A release build writes no log, so this is how a tester's report tells us whether
// the 17 port works. Written 2 s after a change (at most every 2 s); counts stop at 1000, so the record settles.
static NSUInteger gSMChecked;
static NSArray<NSString *> *gSMCheckBad;
static void DMSM17DiagWrite(void) {
    if (!MSBDDiagEnabled() || DMSMLayoutGen() != 17) return;
    // (most important first: Report a Problem keeps only the first 900 / 600 / 300 characters of this record, common/Diag.h)
    NSOperatingSystemVersion v = [NSProcessInfo processInfo].operatingSystemVersion;
    NSMutableString *t = [NSMutableString stringWithFormat:@"%ld.%ld.%ld (%@) table 17: check %@, %lu rows\n", (long)v.majorVersion, (long)v.minorVersion, (long)v.patchVersion,
        MSBDOSBuild() ?: @"?", gSMCheckOK ? @"passed" : gSMCheckDone ? @"FAILED" : @"not run", (unsigned long)gSMChecked];
    if (gSMCheckBad.count) [t appendFormat:@"missing/different (%lu): %@\n", (unsigned long)gSMCheckBad.count, [[gSMCheckBad subarrayWithRange:NSMakeRange(0, MIN(gSMCheckBad.count, (NSUInteger)12))] componentsJoinedByString:@"; "]];
    // (whether the engine runs, and why not: picked in Settings, Stage Manager on, TrollPad; what it sees -- title bars on window cards, stages)
    [t appendFormat:@"engine %d (picked %d, Stage Manager on %d, TrollPad %d), free placement %d, sizes %@; title bars %lu, stages %lu\n", DMSMEngine(), DMSMEnginePicked(), gSMOnNow,
        MSBDStageManagerTrollPad(), DMSMFree(), gSMPointSizes < 0 ? @"-" : gSMPointSizes ? @"points" : @"fractions", (unsigned long)gSMBars.count, (unsigned long)[DMSMRecentStages() count]];
    if (gSMRolesNote) [t appendFormat:@"roles %@\n", gSMRolesNote];
    if (gSMAppleGridLo[0] > 0 || gSMAppleGridLo[1] > 0) [t appendFormat:@"Apple's smallest window %.0f x %.0f (ours: from %.0f x %.0f)\n", gSMAppleGridLo[0], gSMAppleGridLo[1],
        MAX(gSMAppleGridLo[0], kMSBDWindowMinWidth), DMSMLayoutGen() == 17 ? kSM17MinWindowHeight : MAX(gSMAppleGridLo[1], kMSBDWindowMinAppHeight)];   // (DMSMFineGrid)
    [t appendFormat:@"acted: placed by user %u, full screen %u, edge reach %u, stage area %u, no previous space %u, compaction skipped %u, dodge skipped %u, snap skipped %u, lone window kept %u, kept inside area %u, passes %u\n",
        gSMPlacedByUser, gSMFull17, gSMEdgeReach17, gSM17Count[0], gSM17Count[1], gSM17Count[2], gSM17Count[3], gSM17Count[4], gSM17Count[5], gSM17Count[6], gSM17Count[7]];
    if (gSMSpotKept) [t appendFormat:@"Spotlight kept its keyboard over the windows %u time(s)\n", gSMSpotKept];   // (SMSpotKeyboard.h)
    if (gMSWOn) [t appendFormat:@"%@\n", DMMSWSMDiagLine()];   // (Mac Switcher desktops on Stage Manager, MacSwitcherSM.h)
    if (gSMAPIFailures.count) [t appendFormat:@"refused (%lu): %@\n", (unsigned long)gSMAPIFailures.count, [[gSMAPIFailures.array subarrayWithRange:NSMakeRange(0, MIN(gSMAPIFailures.count, (NSUInteger)8))] componentsJoinedByString:@"; "]];
    if (gSM17LastArea) [t appendFormat:@"last %@\n", gSM17LastArea];
    MSBDDiagWrite(@"StageManager", t);
}
MSBD_STAGE_MODULE_SHARED void DMSM17DiagSoon(void) {
    if (DMSMLayoutGen() != 17 || !MSBDDiagEnabled()) return;
    static BOOL pending;
    if (pending) return;
    pending = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ pending = NO; DMSM17DiagWrite(); });
}
// The start-up self-check (SMEngineAPI.h): once, in %ctor, before anything of the engine runs. Every class, method and signature the engine and its
// hooks use (kSMNeeds); only if all are there as expected are the hooks installed, and then checked to have gone in. Otherwise the engine stays
// off for this run (DMSMEngine() NO: the default engine, Stage Manager not switched on for us), and the verdict tells the root helper and Settings.
// Where Stage Manager can't run at all (iPadOS 15, no Stage Manager, no TrollPad) nothing is checked and nothing is hooked, as before.
// debug /tmp/msb-sm-simulate-missing: its text "selector" (default), "encoding" or "hook" pretends that kind of difference; "optional": an optional
// row missing (-appLayoutByRemovingItemInLayoutRole:, as on iPadOS 16.2-16.3): the engine stays on and cuts stages back with the leaf instead.
static void DMSMSelfCheck(void) {
    DM_FEATURE_MARK("sm-self-check");
    if (gSMCheckDone) return;
    gSMCheckDone = YES;
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 16 || !objc_getClass("SBSwitcherChamoisSettings") || !MSBDStageManagerAvailable()) {
        DMLog(@"[smcheck] Stage Manager can't run here: no check, no engine hooks");
        return;
    }
    NSString *simulate = nil;
#if DEBUG
    if (DMTestFlag("/tmp/msb-sm-simulate-missing")) {
        simulate = [[NSString stringWithContentsOfFile:@"/tmp/msb-sm-simulate-missing" encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (!simulate.length) simulate = @"selector";
        DMLog([NSString stringWithFormat:@"[smcheck] SIMULATING a changed API (debug): %@", simulate]);
    }
#endif
    CFTimeInterval t0 = CACurrentMediaTime();
    // (which layout engine's rows count: iPadOS 16's SBChamoisOverlappingController or 17's SBContinuousExposeAutoLayoutController, SMEngineAPI.h)
    gSMLayoutGen = DMSMLayoutGenFor(simulate);
    DMLog([NSString stringWithFormat:@"[smcheck] layout engine table: %@", DMSMLayoutName(gSMLayoutGen)]);
    NSUInteger checked = 0;
    NSArray<NSString *> *bad = DMSMCheckAPILive(simulate, &checked);   // (also records the optional rows: DMSMRowPassed, the verdict)
    if (!bad.count) {
        NSArray *before = DMSMHookedIMPs();
        if (DMSMVariantIs("auto layout", "16.0")) %init(SMLayout160);     // (iPadOS 16.0's layout pass and size grid, where the check chose them -- sm-160)
        if (DMSMVariantIs("size grid", "grid object")) %init(SMGrid160);
        if (DMSMVariantIs("size grid", "lists")) %init(SMGridLists);      // (16.1+'s size lists: only where chosen, nothing hooked that is not there)
        %init(SMEngine);
        DMSMHookIconTap17();     // (optional: iPadOS 17's icon tap -- -_handleTap is not called there any more)
        DMInitSwitcherLog();     // (the switcher's environment: title bars hidden in the App Switcher and faded going Home, DMSMBarsForEnvironment)
        DMSMHookStripReveal();   // (optional: the recent-stages strip's reveal gesture, held off while our engine runs)
        DMSMHookStripItems();    // (optional: the hidden strip draws none of its stages -- a leaving stage flew into it, 1.4 logic test I-5)
        DMSMHookStageHomeBar();  // (optional: iPadOS's home bar in full screen also with other windows on the stage)
        DMSMDeskInstall();       // (optional: the Home Screen behind the windows, SMDesktop.h -- its own rows; missing = Apple's way, the engine runs)
        DMSMOpenRequestInstall();   // (optional: Fit's question for a third window before a Spotlight pick or a link opens it)
        DMSMSpotKeyboardInstall();   // (optional: Spotlight over the windows keeps its keyboard, SMSpotKeyboard.h -- missing = Apple's way: no typing there)
        DMSMLimitInstall();      // (optional: more than four windows per desktop, SMLimit.h -- SpringBoard's own role functions + one row; else four, as 1.3.5)
        DMSMHomeInstall();       // (optional: the windows stay at Home and keep still in a Home gesture, SMHome.h -- its kSMNeeds rows; else Apple's Home)
        DMSMGestureHoldInstall();   // (a switcher gesture's stage left alone until its transition is over, SMGestureHold.h -- else a moment after its end)
        DMSMAfterHomeInstall();     // (optional: the last window's stage taken out once the Home transition is over, SMAfterHome.h -- else 0.6 s after)
        DMSMCardsInstall();         // (optional: one App Switcher card per window, SMCards.h -- else a desktop of several windows is one card, as Apple has it)
        DMSMEdgesInstall();         // (optional: the top resize zone at our title bar's outer edge, SMResizeEdges.h -- else at the content's edge, as Apple has it)
        DMSMTouchCornersInstall();  // (optional: a finger's resize corner only where no window in front covers it, SMResizeEdges.h -- else Apple's nearest corner)
        DMNativeSysGesturesInit();  // (Stage Manager's window drag leaves a drag on our title bar to the bar, 1.7.4 item 13 -- the hook Finder's windows use)
        DMSMResizeAnchorInstall(gSMLayoutGen);   // (optional: a corner drag keeps the opposite corner, SMResizeAnchor.h -- else 16 resizes around the centre)
#if DEBUG
        DMSMHookOrientCheckDebug();   // (debug: a layout state whose elements and traits participants do not match is logged before Apple's check aborts)
#endif
        if (gSMLayoutGen == 17) {
            DM_FEATURE_MARK("sm-layout-17");
            DM_FEATURE_MARK("sm-sizes-points-17");   // (SMEngineAPI.h DMSMPointSizes / DMSMSizeFromApple / DMSMSizeForApple, asked at first use)
            %init(SMLayout17);
            DMSMHookFullScreen17();   // (optional: green's full screen inside a desktop laid out over the whole screen -- else the largest window)
            DMSMHookEdgeReach17();    // (optional: windows may reach the side edges, our stage area's -- else Stage Manager's 48 pt side padding and 44 pt peek)
            DMSMHookInterItemGap17(); // (optional: Stage Manager's own resize snap leaves our 6 pt between windows -- else its 10, 1.7.4 item 15)
        } else {
            if (DMSMVariantIs("auto layout", "16.1")) %init(SMLayout161);   // (16.1+'s layout pass: only where chosen)
            %init(SMLayout16);
            DMSMHookConstrain16();   // (optional: a window bigger than the stage area keeps its top and left edges inside)
        }
        const char *corner = DMSMCornerRadiusSelector();   // (checked above: one of the two names exists with our signature)
        if (corner && !strcmp(corner, "stageCornerRaddii")) %init(SMCornerRaddii);
        else if (corner) %init(SMCornerRadii);
        bad = DMSMHooksNotInstalled(before, [simulate isEqualToString:@"hook"]);
        if (bad.count) DMLog(@"[smcheck] hooks installed but not all took: the engine stays off (its hooks only ever act for the engine)");
    }
    gSMChecked = checked;
    gSMCheckBad = bad;
    gSMCheckOK = bad.count == 0;
    NSOperatingSystemVersion ov = [NSProcessInfo processInfo].operatingSystemVersion;
    gSMCheckReason = gSMCheckOK ? nil : [NSString stringWithFormat:@"iPadOS %ld.%ld.%ld (%@): %lu of the system methods the engine uses are missing or different",
        (long)ov.majorVersion, (long)ov.minorVersion, (long)ov.patchVersion, MSBDOSBuild() ?: @"?", (unsigned long)bad.count];
    DMSMPublishVerdict(gSMCheckOK, gSMCheckReason, bad);
    if (gSMCheckOK) {
        DMLog([NSString stringWithFormat:@"[smcheck] Stage Manager engine API verified: %lu classes/methods/signatures, hooks installed (%.1f ms; engine picked: %d)",
              (unsigned long)checked, (CACurrentMediaTime() - t0) * 1000.0, [gEnginePref isEqualToString:@"stagemanager"]]);
        // (an app's exit forgets the place its closed window left, as on every engine: AppExitForget was installed only from the Aerial, Zetsu and
        //  MilkyWay4 hook set-ups, so with this engine nothing heard an app exit. SpringBoard's own SBApplication hook)
        DMInstallAppExitForget();

    } else {
        DMLog([NSString stringWithFormat:@"[smcheck] Stage Manager engine NOT available: %@", gSMCheckReason]);
        for (NSString *l in bad) DMLog([@"[smcheck]   " stringByAppendingString:l]);
    }
    DMSM17DiagSoon();   // (iPadOS 17 with Enable Anyway: the check's result for Report a Problem)
}
static void DMSMEngineInit(void) {
    DMSMSelfCheck();
    DMSMWatchRemovedApps();
}
// Where SpringBoard starts without the engine's part (the stock status bar -- also what Automatic Crash Recovery switches to after a crash) the
// verdict was never written, and "not checked" counted as usable: Settings still offered Stage Manager on a build where it crashed (issue #2,
// iPadOS 16.0, stock bar after the crash). The same check, read-only (nothing hooked), so Settings and the root helper know this build.
static void DMSMCheckReadOnly(void) {
    DM_FEATURE_MARK("sm-check-readonly");
    if (gSMCheckDone) return;
    gSMCheckDone = YES;
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 16 || !objc_getClass("SBSwitcherChamoisSettings") || !MSBDStageManagerAvailable()) return;
    gSMLayoutGen = DMSMLayoutGenFor(nil);
    NSUInteger checked = 0;
    NSArray<NSString *> *bad = DMSMCheckAPILive(nil, &checked);
    gSMChecked = checked; gSMCheckBad = bad;
    NSOperatingSystemVersion ov = [NSProcessInfo processInfo].operatingSystemVersion;
    NSString *reason = bad.count ? [NSString stringWithFormat:@"iPadOS %ld.%ld.%ld (%@): %lu of the system methods the engine uses are missing or different",
        (long)ov.majorVersion, (long)ov.minorVersion, (long)ov.patchVersion, MSBDOSBuild() ?: @"?", (unsigned long)bad.count] : nil;
    DMSMPublishVerdict(bad.count == 0, reason, bad);
    DMLog([NSString stringWithFormat:@"[smcheck] read-only check (engine not started here, layout engine table %@): %@", DMSMLayoutName(gSMLayoutGen), reason ?: [NSString stringWithFormat:@"%lu verified", (unsigned long)checked]]);
    DMSM17DiagSoon();
}

// Leaving Stage Manager (another engine takes over): a stage of several windows is a multi-app layout, which iPadOS shows as Split View without
// Stage Manager (Clock opened next to Settings after switching back to Aerial, iPad 2, 28 Sep). Each such stage is cut back to its primary app
// (the switcher model's replaceAppLayout:withAppLayout:), so every app opens on its own again.
void DMSMFlattenStages(NSString *why) {
    // (every call through the checked wrappers: this runs when ANOTHER engine takes over, also where the Stage Manager engine's check failed;
    //  the cut itself, iPadOS 16.4+ or 16.2-16.3: DMSMStageCutToPrimary, SMEngineAPI.h)
    int n = 0;
    for (id al in [DMSMRecentStages() copy]) {
        BOOL unsupported = NO;
        id single = DMSMStageCutToPrimary(al, &unsupported);
        if (single && single != al && DMSMReplaceStage(al, single)) n++;
        static BOOL told;
        if (unsupported && !told) { told = YES; DMLog(@"[smengine] a multi-window stage stays as it is: this iPadOS has no way to cut it back that we know"); }
    }
    if (n) DMLog([NSString stringWithFormat:@"[smengine] %d multi-window stage(s) cut back to single apps (%@)", n, why]);
}
// The app of the front window of the stage on screen (the newest lastInteractionTime); nil on the Home Screen or with no stage.
// (S-1, 1.3.3: inside a tick scope -- the 0.2 s watcher, DMTick, a status bar layout pass -- the answer is worked out once and shared: the
//  Stage Manager engine asked SpringBoard's switcher model for its recent stages several times per tick, from the active app's every caller.
//  Our own changes to the model drop it at once, gDMSMModelChanged; outside a scope it is asked each time as before.)
// (M-2: the front WINDOW is what is worked out -- its key, SMWindowKey.h; its app is the menu bar's. The traffic lights, the touch that brings a
//  window forward and the full-screen checks compare windows: two windows of one app are two)
static NSString *DMSMFrontWindowKeyNow(void);
static BOOL gDMSnapSMFrontKnown = NO; static NSString *gDMSnapSMFront = nil;
MSBD_STAGE_MODULE_SHARED void DMSnapForgetSMFront(void) { gDMSnapSMFrontKnown = NO; gDMSnapSMFront = nil; gDMSnapSMShownKnown = NO; gDMSnapSMShown = nil; DMBarFrontForget(); }
NSString *DMSMFrontWindowKey(void) {
    if (gDMSnapDepth && gDMSnapSMFrontKnown) return gDMSnapSMFront;
    NSString *k = DMSMFrontWindowKeyNow();
    if (gDMSnapDepth) { gDMSnapSMFront = k; gDMSnapSMFrontKnown = YES; if (!gDMSMModelChanged) gDMSMModelChanged = DMSnapForgetSMFront; }
    return k;
}
NSString *DMSMFrontWindowBundle(void) { return DMSMKeyBundle(DMSMFrontWindowKey()); }
// The stage the active window is in: the most recent stage, the iPad's the one it shows (nil at the iPad's Home Screen with no TV stage in use);
// with another display up, the stage the display in use shows (B81, DMBarFrontInUseStage: nil at the iPad's Home Screen or the TV's empty desktop).
static id DMSMInUseStageNow(void) {
    id stage = [DMSMRecentStages() firstObject];
    int way = kMSBDInUseWayRecent;
    id inUse = DMBarFrontInUseStage(stage, &way);
    if (way != kMSBDInUseWayRecent) return inUse;
    if (!stage || DMSMIsMainIdentity(DMSMStageDisplayIdentity(stage))) {
        id shown = DMSMShownMainStage();   // (the stage on screen, not the one a quick switch left first: DMSMShownMainStage)
        if (shown) stage = shown;
        else if (DMSMIPadAtHome()) return nil;   // (291c, P24: the iPad at its Home Screen shows no stage, even while SpringBoard still names a front app)
    }
    if (DMSMIsMainIdentity(DMSMStageDisplayIdentity(stage)) && !DMFrontApp()) return nil;   // (the iPad's Home Screen, no TV stage in use)
    return stage;
}
// (the window in front by interaction order -- the newest -- of the stage on screen: DMSMFrontWindowKeyNow's, without a full-screen window made
//  active behind the windows)
MSBD_STAGE_MODULE_SHARED NSString *DMSMNewestKeyNow(void) {
    id stage = DMSMInUseStageNow();
    NSDictionary *map = DMSMStageItemsMap(stage);
    id best = nil; long newest = LONG_MIN;
    for (id item in map) { long t = DMSMAttrTimeOr(map[item], 0); if (t > newest) { newest = t; best = item; } }
    return best ? DMSMItemKey(best) : nil;
}
// The full-screen window made active behind the windows (DMSMFullScreenActivate) stays the active one while it is that stage's full-screen window
// behind them and the same window is in front; otherwise that ends, and the menu bar and the lights follow the window in front again.
MSBD_STAGE_MODULE_SHARED void DMSMFullScreenActiveEnd(void) {
    if (!gSMFullActive) return;
    DMLog([NSString stringWithFormat:@"[smengine] %@ is no longer the active window behind the windows", DMSMKeyText(gSMFullActive)]);
    gSMFullActive = nil; gSMFullActiveOver = nil;
    DMSnapForgetSMFront();
    dispatch_async(dispatch_get_main_queue(), ^{ DMSMRefreshBars(); for (UIView *fg in gCopies.allObjects) if (fg.window && !fg.window.hidden) [fg setNeedsLayout]; });
}
static NSString *DMSMFrontWindowKeyNow(void) {
    // (the ACTIVE window: the most recently used stage on any screen -- a window clicked on the TV is the active app, as on a Mac; with another display
    //  up, the front window of the display in use, B81: the one last touched or clicked; iPad-only checks -- Dock, full screen -- use DMSMFrontStage,
    //  the iPad's own stage)
    if (gSMFullActive) {   // (a full-screen window made active behind the windows: while it is still that)
        NSString *newest = DMSMNewestKeyNow();
        if ([gSMFullActiveOver isEqualToString:newest] && [gSMFullActive isEqualToString:DMSMFullScreenUnderWindows()]) return gSMFullActive;
        DMSMFullScreenActiveEnd();
        return newest;
    }
    id stage = DMSMInUseStageNow();   // (the most recent stage on any display, the iPad's the one it shows; with another display up the display in use's, B81)
    NSDictionary *map = DMSMStageItemsMap(stage);
    id best = nil; long newest = LONG_MIN;
    for (id item in map) {
        long t = DMSMAttrTimeOr(map[item], 0);
        if (t > newest) { newest = t; best = item; }
    }
    return best ? DMSMItemKey(best) : nil;
}
// ---- Stage Manager engine helpers (study, 28 Sep) ----
// The "..." menu controller of an app by its scene's app, anywhere on the screen (nil: the first one there is).
static id DMTopAffordanceOfApp(NSString *bundle) {
    Class c = objc_getClass("SBTopAffordanceViewController");
    if (c) for (UIWindow *w in DMAllWindows()) {
        NSMutableArray *todo = [NSMutableArray arrayWithObject:w];
        for (NSUInteger i = 0; i < todo.count && i < 4000; i++) {
            UIView *v = todo[i];
            UIResponder *r = v.nextResponder;
            if ([r isKindOfClass:c]) {
                id handle = DMCall(r, @"sceneHandle");
                NSString *b = DMCall(DMCall(handle, @"application"), @"bundleIdentifier") ?: DMCall(handle, @"bundleIdentifier");
                if (!bundle || [b isEqualToString:bundle]) return r;
            }
            [todo addObjectsFromArray:v.subviews];
        }
    }
    return nil;
}
// The window's own "..." menu controller (SBTopAffordanceViewController), found inside that window's card (its name says which window it shows), or
// through the view tree of the switcher window by its scene's app.
id DMSMTopAffordanceFor(NSString *bundle) {   // (bundle: a window key -- that very window -- or an app key, SMWindowKey.h)
    Class c = objc_getClass("SBTopAffordanceViewController");
    if (!c) return nil;
    id (^inside)(UIView *) = ^id(UIView *root) {
        NSMutableArray *todo = [NSMutableArray arrayWithObject:root];
        for (NSUInteger i = 0; i < todo.count && i < 1500; i++) {
            UIView *v = todo[i];
            if ([v.nextResponder isKindOfClass:c]) return v.nextResponder;
            [todo addObjectsFromArray:v.subviews];
        }
        return nil;
    };
    // (inside the window's own card first: exact and cheap -- the walk over every window gave up at 4000 views with the TV's second desktop
    //  connected and missed a window behind the front one; it stays only as the fallback)
    UIView *card = bundle ? DMSMCardFor(bundle) : nil;
    if (card) { id r = inside(card); if (r) return r; }
    if (bundle.length && !DMSMKeyIsApp(bundle)) {   // (a window: its card by name -- a full-screen card has no title bar of ours to find it by; never
                                                     //  another window's controller of the same app, M-2)
        Class cc = objc_getClass("SBFluidSwitcherItemContainer");
        for (UIWindow *w in DMAllWindows()) {
            NSMutableArray *todo = [NSMutableArray arrayWithObject:w];
            for (NSUInteger i = 0; i < todo.count && i < 4000; i++) {
                UIView *v = todo[i];
                if (cc && [v isKindOfClass:cc] && [DMSMCardKey(v) isEqualToString:bundle]) { id r = inside(v); if (r) return r; continue; }
                [todo addObjectsFromArray:v.subviews];
            }
        }
        // (its card not found: by its app only when the app has this one window -- then "the app's window" is this one, as before)
        NSString *app = DMSMKeyBundle(bundle);
        NSUInteger n = 0;
        for (id al in DMSMRecentStages()) for (id it in DMSMStageItemsMap(al)) if ([DMSMItemBundle(it) isEqualToString:app]) n++;
        if (n != 1) return nil;
        bundle = app;
    }
    return DMTopAffordanceOfApp(bundle);
}
// Runs a UIAction the way its menu would (its private handler, with the action itself).
void DMSMRunAction(UIAction *action, id sender) {
    SEL perform = NSSelectorFromString(@"performWithSender:target:");
    if ([action respondsToSelector:perform]) { ((void (*)(id, SEL, id, id))objc_msgSend)(action, perform, sender, nil); return; }
    void (^h)(UIAction *) = nil; @try { h = [action valueForKey:@"handler"]; } @catch (id e) {}
    if (h) h(action);
}

// The dots' own Close for one app of Split View or Slide Over (MSBDForceQuit.x, QuitPurge.h). NO: there is none (iPadOS 15), or it cannot be used now.
MSBD_INTERNAL BOOL MSBDStage_DMCloseHalf(NSString *bundleID) {
    id vc = bundleID.length ? DMTopAffordanceOfApp(bundleID) : nil;
    SEL s = NSSelectorFromString(@"closeAction");
    id action = [vc respondsToSelector:s] && DMSMSigOK(vc, s, DMSMSigObj(), "closeAction") ? DMCall(vc, @"closeAction") : nil;
    BOOL ok = [action isKindOfClass:[UIAction class]] && !([(UIAction *)action attributes] & UIMenuElementAttributesDisabled);
    DMLog([NSString stringWithFormat:@"[quitpurge] %@ shares the screen: its half %@", bundleID, ok ? @"closes first (the dots' Close)" : vc ? @"has no Close to use" : @"has no dots"]);
    if (ok) DMSMRunAction(action, vc);
    return ok;
}

// ===== end Stage Manager module body =====
MSBD_INTERNAL void MSBDStageManagerMainHooksInit(void) {
    %init(SMMainHooks);
}
MSBD_INTERNAL BOOL MSBDStage_DMCallCompletion(id block) { return DMCallCompletion(block); }
MSBD_INTERNAL BOOL MSBDStage_DMAnswerOpenOnceRunning(id block, NSString *bundleID) { return DMAnswerOpenOnceRunning(block, bundleID); }
MSBD_INTERNAL void MSBDStage_DMCheckAerialNote(void) { DMCheckAerialNote(); }
MSBD_INTERNAL void MSBDStage_DMCheckSMEngineNotice(void) { DMCheckSMEngineNotice(); }
MSBD_INTERNAL void MSBDStage_DMCheckStageManagerNote(void) { DMCheckStageManagerNote(); }
MSBD_INTERNAL NSString * MSBDStage_DMFinderICleanAfterBlocker(void) { return DMFinderICleanAfterBlocker(); }
MSBD_INTERNAL BOOL MSBDStage_DMPlainEngineLoaded(void) { return DMPlainEngineLoaded(); }
MSBD_INTERNAL void MSBDStage_DMSM17DiagSoon(void) { DMSM17DiagSoon(); }
MSBD_INTERNAL BOOL MSBDStage_DMSMCardIsFullSize(UIView *card) { return DMSMCardIsFullSize(card); }
MSBD_INTERNAL void MSBDStage_DMSMCheckReadOnly(void) { DMSMCheckReadOnly(); }
MSBD_INTERNAL BOOL MSBDStage_DMSMDockOwnsKeyboard(void) { return DMSMDockOwnsKeyboard(); }
MSBD_INTERNAL BOOL MSBDStage_DMSMEngine(void) { return DMSMEngine(); }
MSBD_INTERNAL void MSBDStage_DMSMEngineInit(void) { DMSMEngineInit(); }
MSBD_INTERNAL BOOL MSBDStage_DMSMEnginePicked(void) { return DMSMEnginePicked(); }
MSBD_INTERNAL NSSet<NSString *> * MSBDStage_DMSMFitClosedKeys(id<NSFastEnumeration> keys, NSSet<NSString *> *present, NSSet<NSString *> *pending) { return DMSMFitClosedKeys(keys, present, pending); }
#if DEBUG
MSBD_INTERNAL CGSize MSBDStage_DMSMFitSizeInPoints(CGSize normalized, CGRect reference, long long type, CGSize screen) { return DMSMFitSizeInPoints(normalized, reference, type, screen); }
#endif
MSBD_INTERNAL BOOL MSBDStage_DMSMFree(void) { return DMSMFree(); }
MSBD_INTERNAL void MSBDStage_DMSMFullScreenActiveEnd(void) { DMSMFullScreenActiveEnd(); }
MSBD_INTERNAL void MSBDStage_DMSMGrabberAlphaOurs(UIView *g, CGFloat a) { DMSMGrabberAlphaOurs(g, a); }
MSBD_INTERNAL void MSBDStage_DMSMHookBottomInsets17(void) { DMSMHookBottomInsets17(); }
MSBD_INTERNAL BOOL MSBDStage_DMSMInFullScreenCard(UIView *v) { return DMSMInFullScreenCard(v); }
MSBD_INTERNAL void MSBDStage_DMSMMainBarChanged(UIView *fg) { DMSMMainBarChanged(fg); }
MSBD_INTERNAL UIView * MSBDStage_DMSMMainBarOn(UIScreen *scr, UIView *strip) { return DMSMMainBarOn(scr, strip); }
MSBD_INTERNAL NSString * MSBDStage_DMSMSigObj(void) { return DMSMSigObj(); }
MSBD_INTERNAL NSString * MSBDStage_DMSMSigObjObj(void) { return DMSMSigObjObj(); }
MSBD_INTERNAL NSString * MSBDStage_DMSMSigRequestOnDisplay(void) { return DMSMSigRequestOnDisplay(); }
MSBD_INTERNAL NSString * MSBDStage_DMSMSigTime(void) { return DMSMSigTime(); }
#if DEBUG
MSBD_INTERNAL NSString * MSBDStage_DMSMSigVoidLong(void) { return DMSMSigVoidLong(); }
#endif
MSBD_INTERNAL NSString * MSBDStage_DMSMSigVoidObj(void) { return DMSMSigVoidObj(); }
MSBD_INTERNAL BOOL MSBDStage_DMSMStageManagerOnNow(void) { return DMSMStageManagerOnNow(); }
MSBD_INTERNAL BOOL MSBDStage_DMSMStandInRun(void) { return DMSMStandInRun(); }
MSBD_INTERNAL BOOL MSBDStage_DMSMThirdPartyLoaded(void);
MSBD_INTERNAL BOOL MSBDStage_DMSMThirdPartyLoaded(void) { return DMSMThirdPartyLoaded(); }
MSBD_INTERNAL void MSBDStage_DMSMStripClearSlowEnd(void) { DMSMStripClearSlowEnd(); }
MSBD_INTERNAL BOOL MSBDStage_DMSMStripHidden(UIView *strip) { return DMSMStripHidden(strip); }
MSBD_INTERNAL BOOL MSBDStage_DMSMStripHoldsBack(NSString *what, dispatch_block_t act) { return DMSMStripHoldsBack(what, act); }
MSBD_INTERNAL BOOL MSBDStage_DMSMStripIsMenuBar(UIView *strip) { return DMSMStripIsMenuBar(strip); }
MSBD_INTERNAL BOOL MSBDStage_DMSMStripPresentationEnd(NSString *why) { return DMSMStripPresentationEnd(why); }
#if DEBUG
MSBD_INTERNAL NSString * MSBDStage_DMSMStripStateText(void) { return DMSMStripStateText(); }
#endif
MSBD_INTERNAL void MSBDStage_DMSMSyncKeyboardDockLevel(void) { DMSMSyncKeyboardDockLevel(); }
#if DEBUG
MSBD_INTERNAL void MSBDStage_DMSMTestBarRefreshSoon(const char *flag, NSString *moment) { DMSMTestBarRefreshSoon(flag, moment); }
#endif
MSBD_INTERNAL BOOL MSBDStage_DMSMWindowDragLeavesTouch(id manager, UIGestureRecognizer *g, UITouch *t) { return DMSMWindowDragLeavesTouch(manager, g, t); }
#if DM_LOCK_BYPASS
MSBD_INTERNAL void MSBDStage_DMSkipLockTick(int n) { DMSkipLockTick(n); }
#endif
MSBD_INTERNAL void MSBDStage_DMSnapForgetSMFront(void) { DMSnapForgetSMFront(); }
MSBD_INTERNAL id MSBDStage_DMSwitcherDefaults(void) { return DMSwitcherDefaults(); }
MSBD_INTERNAL void MSBDStage_DMSyncWindowFade(void) { DMSyncWindowFade(); }
MSBD_INTERNAL void MSBDStage_DMSyncWindowsForLibraryBody(void) { DMSyncWindowsForLibraryBody(); }
MSBD_INTERNAL void MSBDStage_DMToggleWindowsForward(void) { DMToggleWindowsForward(); }
MSBD_INTERNAL BOOL *MSBDStage_gMilkyWayHiddenForSwitcher_ref(void) { return &gMilkyWayHiddenForSwitcher; }
MSBD_INTERNAL char *MSBDStage_kSMGrabberAppleAlphaKey_ref(void) { return &kSMGrabberAppleAlphaKey; }
#if DEBUG
MSBD_INTERNAL UIWindow * __strong *MSBDStage_gSMConsentWindow_ref(void) { return &gSMConsentWindow; }
#endif
#if DEBUG
MSBD_INTERNAL BOOL *MSBDStage_gSMEngineNoticeForce_ref(void) { return &gSMEngineNoticeForce; }
#endif
