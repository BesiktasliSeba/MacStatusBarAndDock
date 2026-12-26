// MSBDWindowMinimize.x -- the window core module (M07), one of its unit files: minimize and full screen: Minimize, Home Minimizes Windows, windows
// behind full-screen apps, the tiled layouts' swaps and a third window's side. Moved out of MSBDWindowCore.x unchanged after 1.8.9.8 (behaviour as in
// 1.8.9.8); what the module's files share is in MSBDWindowCoreInternal.h.
#define MSBD_WINDOW_CORE_TU 1
#ifndef DM_LOCK_BYPASS
#define DM_LOCK_BYPASS 0
#endif
#import <mach-o/loader.h>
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
#include <signal.h>
#if __has_include(<substrate.h>)
#include <substrate.h>
#endif
extern int proc_pid_rusage(int pid, int flavor, rusage_info_t *buffer);
extern int proc_pidpath(int pid, void *buffer, uint32_t buffersize);
#define MSB_DOMAIN CFSTR("com.besiktasliseba.macstatusbar")
#define MSB_NOTIFY CFSTR("com.besiktasliseba.macstatusbar/prefsChanged")
#define MSBD_MEM_MODEL_NO_IMPL 1
// (1.8.9.9 split) kept out of line, as in the one-file build where more than one function called them: alone in this file the
// compiler would build them into their caller, and a crash in their code would then turn off the caller's switch (tools/crashmap-rules.txt)
static inline BOOL MSBDGuidedAccessActive(void) __attribute__((noinline));   // (common/GuidedAccess.h; alone here in DMHomeAwayRun)
#import "MSBDCoreInternal.h"
#import "MSBDNativeWindowFinder.h"
#import "MSBDGenie.h"
#define MSBD_DMFINDERWINDOW_DECLARED 1
#define MSBD_DMQUICKLOOK_DECLARED 1
#define MSBD_DMFINDERITEM_DECLARED 1
#import "MSBDDesktopNotes.h"
#import "MSBDMacSwitcher.h"
#import "MSBDSystemUtilities.h"
#import "MSBDDebugTriggers.h"
#import "MSBDCrashReporter.h"
#import "MSBDDisplayRegistry.h"
#import "MSBDInputRouter.h"
#import "../common/VersionGate.h"
#import "../common/WelcomeRule.h"
#import "../common/CrashGuard.h"
#import "../common/RestoreReveal.h"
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
#import "../common/AppBridgeRoute.h" // (scene-action transport to active client scenes and action responses)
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
#import "../common/WindowSceneRule.h"
#import "../common/SmoothDrag.h"
#import "../common/DisplayPrefs.h"
#import "../common/MenuBarHeight.h"
#import "../common/MenuBarSize.h"
#import "../common/BarEnds.h"
#import "../common/MacCardLook.h"
#include "../common/IdlePulse.h"   // (the window watcher's pace follows the shared idle rule)
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunused-function"   // (their helpers StatusBar.x alone calls)
#include "SMWindowKey.h"   // (StatusBar.x includes it before the moved code too)
#include "TitleBarRule.h"   // (StatusBar.x includes it before the moved code too)
#include "../common/LightFeel.h"   // (1.8.9.7: the traffic lights' symbols fade; the finger's pill follows the finger directly)
#include "../common/WindowOrder.h"   // (StatusBar.x includes it before the moved code too)
#include "FitPlan.h"   // (StatusBar.x includes it before the moved code too)
#pragma clang diagnostic pop
#define _logos_orig$_ungrouped$FBScene$updateSettings$withTransitionContext$ _logos_orig$MSBDWindowCoreMain$FBScene$updateSettings$withTransitionContext$   // (Wave 2 M07: its hook is in %group MSBDWindowCoreMain now)
#define _logos_orig$_ungrouped$FBScene$updateSettings$withTransitionContext$completion$ _logos_orig$MSBDWindowCoreMain$FBScene$updateSettings$withTransitionContext$completion$   // (Wave 2 M07: its hook is in %group MSBDWindowCoreMain now)
#include "MSBDPublishedExports.h"   // (the 17 published symbols defined here stay exported, as in 1.8.9.5.1)
#import "MSBDWindowCoreCore.h"
#import "MSBDWindowCore.h"
#import "MSBDWindowCoreInternal.h"
// (forward declarations StatusBar.x had for the code below)
static NSString *DMOtherHalfQuarter(NSString *halfSlot, BOOL first);
static void DMMinimizeAllForHome(void);
static void DMMinimizeNativeWindowsForHome(void);
MSBD_WINDOW_CORE_SHARED BOOL DMSwitcherVisible(void);
MSBD_WINDOW_CORE_SHARED NSString *DMCurrentLayoutName(void);   // defined with the Window menu
static void DMPromptForSide(UIView *stage, NSString *newBundle, NSString *leftBundle, NSString *rightBundle);
static void DMPromptBeforeLaunch(NSString *newBundle, NSString *leftBundle, NSString *rightBundle, void (^launch)(CGRect frame));
static void DMHomeAwayLift(void);
static BOOL DMHomeAwayPressCovered(void);
static void DMHomeAwayPress(BOOL handled, BOOL coveredBefore);
MSBD_WINDOW_CORE_SHARED NSUInteger DMMinimizeAllWindowsOn(UIScreen *screen);
// ==== the prewarm quit set ========================================================================================================================
// Settings > Windows & Multitasking > Home Minimizes Windows (homeMinimizesWindows, on unless switched off, for every user, updaters too: KT,
// 1.7.9): going Home -- a swipe up from the bottom, four fingers or the trackpad, the Home button -- minimizes every window of the desktop, so the
// Home Screen shows, as Stage Manager and an iPad without windows do; opening an app brings its window back. Off, the windows stay over the Home
// Screen at Home (the desktop, as with Aerial). Stage Manager engine: its Home rule (SMHomeRule.h DMSMHomeHide); the other engines and our own
// windows: HomeAway.h. Our own simulated Home press (DMMinimize: a full-screen app minimized, sent away by the Mac Switcher, ...) is never the
// user's Home: it minimizes nothing else. Nor is a Home from the keyboard (DMHomeFromKeys below): the switch is not about the keyboard (KT).
static BOOL gHomeMinimizes = NO;   // (DMLoadPrefs: on unless switched off)
static CFTimeInterval gDMOwnHomeAt = -100;   // (DMMinimize's last press, and while it runs: SpringBoard handles it inside, or right after)
static int gDMOwnHomeDepth = 0;
static BOOL DMHomeIsOurs(void) { return gDMOwnHomeDepth > 0 || CACurrentMediaTime() - gDMOwnHomeAt < 1.0; }
// A Home from the keyboard: Cmd-H is SpringBoard's Home shortcut, -[SpringBoard _handleGotoHomeScreenShortcut:], which runs the Home button's
// single press inside ([[SBUIController buttonActions] performSinglePressUpActions], 16.7.7; there on 15-18) -- so the press alone cannot tell it
// from the button. It keeps its Home as before Home Minimizes Windows (KT 2 Nov: "it doesn't actually affect the keyboard use"): marked as our own
// press is, while the shortcut runs and for a second after (the Stage Manager engine's Home transition is finalized after it: SMHome.h).
static CFTimeInterval gDMKeysHomeAt = -100;
static int gDMKeysHomeDepth = 0;
static BOOL DMHomeFromKeys(void) { return gDMKeysHomeDepth > 0 || CACurrentMediaTime() - gDMKeysHomeAt < 1.0; }
// Our own Home -- Minimize below, a full-screen app sent home on its way into an Aerial window (the Window menu's layouts, the green light, the window
// keys' arrangements; a cold start that goes full screen first) -- is never the user's: Home Minimizes Windows leaves the other windows alone. Marked
// while it runs, and for a second from its start (SpringBoard handles the press inside, or right after; a user's Home a second after ours is the
// user's again); the mark ends whatever happens in it. Aerial's way into a window went home unmarked, and the window keys' arrangement from a
// full-screen app minimized the window it had just put beside it (regression 1.8.4 F3, A12Z: Zetsu and MilkyWay4 go through Minimize; the review of
// the fixes, L1).
MSBD_WINDOW_CORE_SHARED void DMOwnHome(void (^home)(void)) {
    gDMOwnHomeAt = CACurrentMediaTime();
    gDMOwnHomeDepth++;
    @try { home(); }
    @finally { gDMOwnHomeDepth--; }
}
// "Minimize": send the app to the background (the same as pressing Home) without killing it.
static void DMMinimizeBody(void);
MSBD_WINDOW_CORE_SHARED void DMMinimize(void) { DMOwnHome(^{ DMMinimizeBody(); }); }
static void DMMinimizeBody(void) {
    if (DMGARefuses(@"minimize")) return;   // (Home is Guided Access's to refuse; SBUIController's own handler below would not ask it)
    SpringBoard *sb = (SpringBoard *)[UIApplication sharedApplication];
    SEL home = NSSelectorFromString(@"_simulateHomeButtonPress");
    if ([sb respondsToSelector:home]) {
        DMLog(@"[action] minimize via -[SpringBoard _simulateHomeButtonPress]");
        ((void (*)(id, SEL))objc_msgSend)(sb, home);
        return;
    }
    // This build's SpringBoard renamed it to take a completion block (confirmed live via methsearch_SpringBoard on this iPad: the plain
    // -_simulateHomeButtonPress is gone, only -_simulateHomeButtonPressWithCompletion: is registered now) -- unrelated to Zetsu/Aerial, just this
    // OS build's API, so the old selector above silently found nothing and fell all the way through. A nil completion is the normal, safe way
    // to call an Apple completion-block API when the result is not needed (every such API checks the block before calling it).
    SEL homeC = NSSelectorFromString(@"_simulateHomeButtonPressWithCompletion:");
    if ([sb respondsToSelector:homeC]) {
        DMLog(@"[action] minimize via -[SpringBoard _simulateHomeButtonPressWithCompletion:]");
        ((void (*)(id, SEL, id))objc_msgSend)(sb, homeC, nil);
        return;
    }
    id ui = nil;
    Class uiClass = objc_getClass("SBUIController");
    SEL shared = NSSelectorFromString(@"sharedInstance");
    if ([uiClass respondsToSelector:shared]) ui = ((id (*)(id, SEL))objc_msgSend)(uiClass, shared);
    for (NSString *name in @[@"clickedMenuButton", @"handleHomeButtonSinglePressUp"]) {
        SEL sel = NSSelectorFromString(name);
        if ([ui respondsToSelector:sel]) {
            DMLog([NSString stringWithFormat:@"[action] minimize via -[SBUIController %@]", name]);
            ((void (*)(id, SEL))objc_msgSend)(ui, sel);
            return;
        }
    }
    // Same rename pattern, this build's SBUIController also wants the front window scene (confirmed via methsearch_SBUIController: only
    // -handleHomeButtonSinglePressUpForWindowScene: and the ...ForWindowScene:withSourceType: variant exist now, not the plain one above).
    SEL sceneSel = NSSelectorFromString(@"handleHomeButtonSinglePressUpForWindowScene:");
    if (ui && [ui respondsToSelector:sceneSel]) {
        id scene = MSBDMainWindowScene();   // (the iPad's scene: with an external display the first scene could be the TV's)
        if ([scene isKindOfClass:[UIWindowScene class]]) {
            DMLog(@"[action] minimize via -[SBUIController handleHomeButtonSinglePressUpForWindowScene:]");
            ((void (*)(id, SEL, id))objc_msgSend)(ui, sceneSel, scene);
            return;
        }
    }
    DMLog(@"[action] minimize: no known selector available");
}
// The home bar under the Dock (Settings > Mac Settings > Home Bar, 1.9.3; dock/DockHomeBar.m finds this with dlsym): a click on it is the user's Home, the
// same single press as above and NOT marked as our own (DMOwnHome), so whatever hangs on a press of the Home button hears it: Home Minimizes Windows with
// Adapt to Trackpad & Mouse and pinned windows (DMHomeAwayPress), Stage Manager's Home rule (SMHome.h), the Mac Switcher's view closing (DMMSWHomeSingle).
// 1: pressed, 0: not now (locked).
MSBD_EXPORT_USED int MSBDDockHomeBarHome(void) {
    if (![NSThread isMainThread]) return 0;
    id lock = DMSBManager("SBLockScreenManager");
    if (lock && DMLockUp(lock)) return 0;
    DM_FEATURE_MARK("dock-home-bar-home");
    DMLog(@"[action] Home: a click on the home bar under the Dock");
    DMMinimizeBody();
    return 1;
}

// ---- MilkyWay windows behind full-screen apps ------------------------------------------------------------------
static BOOL gDMWatcherStarted = NO;   // (the 0.2 s watcher has run once: the desktop's start-up look hands over to it, Desktop.h)
// The window watcher's state signature: every engine's front and window state, the App Library, menus, folders, keyboard, orientation, screen
// bounds and the front app, so any of them changing restarts the full 0.2 s pace (MSBDIdleWatcherStep).
static uint64_t DMSigString(uint64_t h, NSString *s) {
    const char *p = s.UTF8String ?: "";
    h = MSBDIdleMix(h, (uint64_t)strlen(p));
    for (; *p; p++) h = MSBDIdleMix(h, (unsigned char)*p);
    return h;
}
static uint64_t DMSyncWindowsSignature(void) {
    uint64_t h = MSBD_IDLE_SEED;
    DMEngine eng = DMActiveEngine();
    BOOL sm = DMSMEngine();
    h = MSBDIdleMix(h, (uint64_t)eng);
    h = MSBDIdleMix(h, (uint64_t)sm);
    h = MSBDIdleMix(h, (uint64_t)DMWindowWorkNeeded());
    h = MSBDIdleMix(h, (uint64_t)DMSwitcherVisible());
    h = MSBDIdleMix(h, (uint64_t)DMCoverSheetShown());
    h = MSBDIdleMix(h, (uint64_t)DMLibraryVisible());
    h = MSBDIdleMix(h, (uint64_t)(gDockMenuOpen ? 1 : 0));
    h = MSBDIdleMix(h, (uint64_t)MSBDCoreHomeFolderOpenNow());
    h = MSBDIdleMixDouble(h, gSoftKeyboardH);
    h = MSBDIdleMix(h, (uint64_t)DMRealInterfaceOrientation());
    CGSize scr = [UIScreen mainScreen].bounds.size;
    h = MSBDIdleMixDouble(h, scr.width);
    h = MSBDIdleMixDouble(h, scr.height);
    h = DMSigString(h, [DMFrontApp() bundleIdentifier]);
    if (sm) {
        h = DMSigString(h, DMSMFrontWindowKey());
    } else if (eng == DMEngineMilkyWay) {
        h = MSBDIdleMix(h, (uint64_t)(uintptr_t)(__bridge void *)DMTopWindow());
    } else if (eng == DMEngineAerial || eng == DMEngineZetsu) {
        NSArray<UIView *> *stages = DMAerialStages();
        h = MSBDIdleMix(h, (uint64_t)stages.count);
        for (UIView *st in stages) {
            h = MSBDIdleMix(h, (uint64_t)(uintptr_t)(__bridge void *)st);
            h = MSBDIdleMix(h, (uint64_t)st.hidden);
            h = MSBDIdleMix(h, (uint64_t)DMStageMinimized(st));
        }
    }
    return h;
}
static void DMSyncWindowsForLibrary(void) {
    if (!gDMWatcherStarted) DMInitSwitcherLog();   // (1.8.8.3: with every engine and none -- iPadOS's App Switcher on its way closes our menus at once,
                                                  //  DMSwitcherEnvCloseMenus; before, only the window engines and the windows' cards installed it)
    gDMWatcherStarted = YES;
#if DEBUG
    if (CACurrentMediaTime() < MSBDDebugIdleQuietUntil()) return;
#endif
    CFTimeInterval began = CACurrentMediaTime();
    DMSnapBegin();
    DM_PERF("watcher", DMSyncWindowsForLibraryBody());
    uint64_t sig = DMSyncWindowsSignature();
    DMSnapEnd();
    double ms = (CACurrentMediaTime() - began) * 1000.0;
    if (ms > 3.0 && DMTestFlag("/tmp/macstatusbar-debug")) {   // (rate-limited: on the iPad 2 nearly every tick takes 5-11 ms, and one line per tick grew the log to 90 MB)
        static CFTimeInterval lastPerf = 0; static int slow = 0; static double worst = 0;
        slow++; worst = MAX(worst, ms);
        CFTimeInterval now = CACurrentMediaTime();
        if (ms > 30.0 || now - lastPerf >= 60.0) {
            DMLog([NSString stringWithFormat:@"[perf] 0.2 s watcher took %.1f ms (%d ticks over 3 ms since the last line, worst %.1f ms)", ms, slow, worst]);
            lastPerf = now; slow = 0; worst = 0;
        }
    }
    DMPerfReport();
    MSBDIdleWatcherStep(sig);
}
// The App Switcher and the windows. Aerial hides its whole window layer while the switcher is up and shows it again when the switcher goes away, driven by
// SpringBoard's transition events; a gesture that ends some other way can leave the layer hidden for good (the windows are gone, the apps still run, and
// only a respring brought them back). So: when no switcher is showing and the layer is still hidden after a moment, it is shown again. While the debug
// flag exists, every change of the state around it is logged, to have a timeline of a gesture.
MSBD_WINDOW_CORE_SHARED BOOL DMSwitcherVisible(void) {
    id sw = DMSwitcherController();
    for (NSString *name in @[@"isAnySwitcherVisible", @"isMainSwitcherVisible"]) {
        SEL sel = NSSelectorFromString(name);
        if ([sw respondsToSelector:sel] && ((BOOL (*)(id, SEL))objc_msgSend)(sw, sel)) return YES;
    }
    return NO;
}
static BOOL gWindowsUnderCover = NO;   // (green: the windows are pictured in the cover's still and hidden under it, DMAerialToFullScreen)
static void DMWatchSwitcher(void) {
    static CFTimeInterval hiddenSince = 0; static NSString *lastState = nil;
    if (DMActiveEngine() != DMEngineAerial) return;
    if (!DMWindowWorkNeeded()) { hiddenSince = 0; return; }   // (no stage: nothing to show again)
    UIWindow *layer = DMWindowLayer();
    if (!layer) return;
    BOOL switcher = DMSwitcherVisible();
    BOOL hiddenNow = layer.hidden || layer.alpha < 0.05;
    BOOL library = gWindowsHiddenForLibrary;
    CFTimeInterval now = CACurrentMediaTime();
    if (DMTestFlag("/tmp/macstatusbar-debug")) {   // (the full line only when the cheap inputs changed)
        static uint64_t lastKey = UINT64_MAX;
        uint64_t key = (uint64_t)switcher | ((uint64_t)layer.hidden << 1) | ((uint64_t)library << 2) | ((uint64_t)llround(layer.alpha * 100) << 3) | ((uint64_t)llround(layer.windowLevel) << 12);
        if (key != lastKey) {
            lastKey = key;
            NSString *state = [NSString stringWithFormat:@"switcher %d, layer hidden %d alpha %.2f level %.1f transform %@, front %@, stages %lu, library %d", switcher, layer.hidden, layer.alpha, layer.windowLevel, NSStringFromCGAffineTransform(layer.transform), [DMFrontApp() bundleIdentifier], (unsigned long)DMAerialStages().count, library];
            if (![state isEqualToString:lastState]) { lastState = state; DMLog([NSString stringWithFormat:@"[switcher] %@", state]); }
        }
    }
    if (!hiddenNow || switcher || library || gWindowsUnderCover || DMAerialStages().count == 0) { hiddenSince = 0; return; }
    if (hiddenSince == 0) { hiddenSince = now; return; }
    if (now - hiddenSince < 0.3) return;
    hiddenSince = 0;
    DMLog(@"[switcher] the windows were still hidden with no App Switcher showing: showing them again");
    layer.hidden = NO; layer.alpha = 1.0; layer.transform = CGAffineTransformIdentity;
    DMApplyWindowLevel();
}
// (forward declarations StatusBar.x had for the code below)
// ---- "which side?" for a third window ----------------------------------------------------------------------------------------------------
// Two windows each cover a side of the screen and a third one opens: the two halves light up as targets, over the dimmed screen, and one tap picks the
// side the new window goes on (that side is split in two, the new window on top). Tapping elsewhere, or waiting, uses the default arrangement.
// (a panel is where the window goes: the window's own frame for that layout, as every engine draws it -- FitQuestionPlace.h; Aerial 5.x's larger
//  stage made its panels 6 pt wider at each side and 9 pt taller than Stage Manager's, 1.8.3 item 6)
static UIControl *DMSidePanel(NSString *side, NSString *title, NSString *subtitle) {
    CGRect f = MSBDFitQuestionPanel(DMLayoutFrameWindow(side));
    UIControl *panel = [[UIControl alloc] initWithFrame:f];
    panel.layer.cornerRadius = 24.0; panel.layer.cornerCurve = kCACornerCurveContinuous;
    panel.layer.borderWidth = 2.0; panel.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.35].CGColor;
    panel.clipsToBounds = YES;
    UIVisualEffectView *blur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterial]];
    blur.frame = panel.bounds; blur.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight; blur.userInteractionEnabled = NO;
    [panel addSubview:blur];
    NSDictionary *symbols = @{@"left": @"rectangle.lefthalf.inset.filled", @"right": @"rectangle.righthalf.inset.filled", @"top": @"rectangle.tophalf.inset.filled", @"bottom": @"rectangle.bottomhalf.inset.filled",
                              @"topleft": @"rectangle.inset.topleading.filled", @"topright": @"rectangle.inset.topright.filled", @"bottomleft": @"rectangle.inset.bottomleading.filled", @"bottomright": @"rectangle.inset.bottomright.filled"};
    NSString *symbol = symbols[side] ?: @"rectangle.righthalf.inset.filled";
    UIImageView *glyph = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbol withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:64.0 weight:UIImageSymbolWeightRegular]]];
    glyph.tintColor = [UIColor labelColor]; glyph.contentMode = UIViewContentModeCenter; glyph.userInteractionEnabled = NO;
    glyph.frame = CGRectMake(0, f.size.height / 2.0 - 96.0, f.size.width, 80.0);
    UILabel *t = [UILabel new]; t.text = title; t.font = [UIFont systemFontOfSize:30.0 weight:UIFontWeightSemibold]; t.textColor = [UIColor labelColor]; t.textAlignment = NSTextAlignmentCenter;
    t.frame = CGRectMake(0, f.size.height / 2.0 - 4.0, f.size.width, 38.0);
    UILabel *st = [UILabel new]; st.text = subtitle; st.font = [UIFont systemFontOfSize:15.0]; st.textColor = [UIColor secondaryLabelColor]; st.textAlignment = NSTextAlignmentCenter;
    st.frame = CGRectMake(16.0, f.size.height / 2.0 + 38.0, f.size.width - 32.0, 22.0);
    for (UIView *v in @[glyph, t, st]) { v.userInteractionEnabled = NO; [panel addSubview:v]; }
    panel.isAccessibilityElement = YES;   // ("Left, Shares this side with Notes, button": one element per side -- 1.3.7, audit M-3)
    panel.accessibilityLabel = title; panel.accessibilityValue = subtitle; panel.accessibilityTraits = UIAccessibilityTraitButton;
    __weak UIControl *wp = panel;
    [panel addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { [UIView animateWithDuration:0.12 animations:^{ wp.transform = CGAffineTransformMakeScale(0.97, 0.97); wp.layer.borderColor = [UIColor systemBlueColor].CGColor; }]; }] forControlEvents:UIControlEventTouchDown];
    UIAction *reset = [UIAction actionWithHandler:^(__kindof UIAction *a) { [UIView animateWithDuration:0.12 animations:^{ wp.transform = CGAffineTransformIdentity; wp.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.35].CGColor; }]; }];
    [panel addAction:reset forControlEvents:UIControlEventTouchUpOutside | UIControlEventTouchCancel];
    return panel;
}
// The prompt survives a turn (2026-09-24): while it is up, a turn (or any change of the screen's shape) rebuilds it for the new orientation -- the
// panels re-measured from DMLayoutFrame, the same entrance, the 12 s deadline kept -- and a choice is ALWAYS applied in the end: a tap on a side, a tap
// elsewhere or the deadline (the default arrangement), and closing it for any other reason (another menu, a lock...) applies the default too, so the
// third window is never left un-tiled. One 0.2 s timer per prompt watches all of that.
static void DMShowSidePrompt(NSMutableDictionary *ctx, BOOL rebuilt);
static void DMPromptForSideApply(UIView *stage, NSString *newBundle, NSString *leftBundle, NSString *rightBundle, void (^apply)(NSString *side));
static void DMPromptForSide(UIView *stage, NSString *newBundle, NSString *leftBundle, NSString *rightBundle) { DMPromptForSideApply(stage, newBundle, leftBundle, rightBundle, nil); }
// apply: the engine's own way of placing the choice (the Stage Manager engine's layouts); nil: the Aerial/MilkyWay/Zetsu path below.
static void DMPromptForSideApply(UIView *stage, NSString *newBundle, NSString *leftBundle, NSString *rightBundle, void (^apply)(NSString *side)) {
    DM_FEATURE_MARK("fit-side-question");
    NSMutableDictionary *ctx = [NSMutableDictionary dictionary];
    ctx[@"new"] = newBundle; ctx[@"left"] = leftBundle; ctx[@"right"] = rightBundle;
    if (apply) ctx[@"apply"] = [apply copy];
    if (stage) ctx[@"stageRef"] = stage;   // (strong: the stage stays valid until the choice is applied; none when asked before the launch)
    gSidePromptCtx = ctx;
    ctx[@"deadline"] = @(CACurrentMediaTime() + (DMTestFlag("/tmp/msb-side-wait") ? 120.0 : 12.0));   // (debug: time for a test to look before it taps)
    DMShowSidePrompt(ctx, NO);
    NSTimer *t = [NSTimer timerWithTimeInterval:0.2 repeats:YES block:^(NSTimer *timer) {
        if ([ctx[@"decided"] boolValue]) { [timer invalidate]; return; }
        void (^decide)(NSString *, NSString *) = ctx[@"choose"];
        UIView *o = ctx[@"overlay"];
        CGSize screen = [UIScreen mainScreen].bounds.size;
        long orientation = ((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"activeInterfaceOrientation"));
        BOOL turned = orientation != [ctx[@"orientation"] longValue] || fabs(screen.width - [ctx[@"screenW"] doubleValue]) > 1.0;
        if (CACurrentMediaTime() >= [ctx[@"deadline"] doubleValue]) { decide(nil, @"no choice within 12 s: the default arrangement"); [timer invalidate]; return; }
        if (turned) {
            if (o && gOverlay == o) { ctx[@"rebuilding"] = @YES; DMRemoveOverlayNow(); ctx[@"rebuilding"] = @NO; }
            DMLog([NSString stringWithFormat:@"[aerial] the iPad turned (orientation %ld -> %ld) while asking which side %@ goes on: asked again for the new shape", [ctx[@"orientation"] longValue], orientation, ctx[@"new"]]);
            DMShowSidePrompt(ctx, YES);
            ctx[@"deadline"] = @(MAX([ctx[@"deadline"] doubleValue], CACurrentMediaTime() + 8.0));   // a rebuilt question gets time to be read again (iPad 2 cross-test: 7 s were left)
            return;
        }
        if (!o || gOverlay != o || !o.window) { decide(nil, @"the question was closed: the default arrangement"); [timer invalidate]; }
    }];
    [[NSRunLoop mainRunLoop] addTimer:t forMode:NSRunLoopCommonModes];
}
// The third window asked about BEFORE its app is launched (the owner, 27 Sep): opened behind the question at the default window size and squeezed into its
// tile after the pick, apps laid themselves out twice (Reddit's content shifted, a scroll bar sat in the middle for a second). Now the question comes
// first, and on the pick the app is started straight into its tile (its size is published before the launch).
static void DMPromptBeforeLaunch(NSString *newBundle, NSString *leftBundle, NSString *rightBundle, void (^launch)(CGRect frame)) {
    DMPromptForSide(nil, newBundle, leftBundle, rightBundle);
    NSMutableDictionary *ctx = gSidePromptCtx;
    if (ctx && ![ctx[@"decided"] boolValue]) ctx[@"prelaunch"] = [launch copy];
    else launch(DMNewWindowFrame());   // (the question could not be shown: an ordinary launch, tiled when it appears)
    DMLog([NSString stringWithFormat:@"[aerial] %@: asked which side before launching it", newBundle]);
}
// The choice applied: the engine's way (apply), the launch it held, or the window that is up.
static void DMSideChoiceFinish(NSMutableDictionary *c, NSString *side) {
    void (^apply)(NSString *) = c[@"apply"];
    if (apply) { [c removeObjectForKey:@"apply"]; [c removeObjectForKey:@"choose"]; apply(side); return; }
    void (^launch)(CGRect) = c[@"prelaunch"];
    if (launch) {   // (asked before the launch: the app now opens straight into its tile; DMCascadeStage applies the choice when its window appears)
        gPreSideBundle = [c[@"new"] copy]; gPreSide = side ?: @""; gPreSideUntil = CACurrentMediaTime() + 8.0;
        CGRect f = DMSideChoiceFrame(c[@"new"], c[@"left"], c[@"right"], side);
        gPreSideFrame = f;
        [c removeObjectForKey:@"prelaunch"]; [c removeObjectForKey:@"choose"];
        launch(f);
        MSBDFitRunAfterLaunch(c);   // (an open's URL and actions, held with it: FitPlan.h)
        return;
    }
    DMApplySideChoice(c[@"stageRef"], c[@"new"], c[@"left"], c[@"right"], side);
    [c removeObjectForKey:@"stageRef"]; [c removeObjectForKey:@"choose"];
}
static void DMShowSidePrompt(NSMutableDictionary *ctx, BOOL rebuilt) {
    NSString *newBundle = ctx[@"new"], *leftBundle = ctx[@"left"], *rightBundle = ctx[@"right"];
    ctx[@"orientation"] = @(((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"activeInterfaceOrientation")));
    ctx[@"screenW"] = @([UIScreen mainScreen].bounds.size.width);
    if (!ctx[@"choose"]) {
        __weak NSMutableDictionary *wctx = ctx;
        ctx[@"choose"] = [^(NSString *side, NSString *why) {
            NSMutableDictionary *c = wctx; if (!c || [c[@"decided"] boolValue]) return;
            c[@"decided"] = @YES;
            UIView *o = c[@"overlay"];
            if (o && gOverlay == o) DMCloseOverlay();
            // (Guided Access began over the question: it closes, and that was an answer -- the app it held opened inside the session, which keeps the
            //  iPad in one app, 701. Nothing opens; it is opened again when the session is over)
            if (MSBDGuidedAccessActive()) {
                DMLog([NSString stringWithFormat:@"[guided] %@: the question goes, nothing is opened or moved", c[@"new"]]);
                [c removeObjectsForKeys:@[@"apply", @"prelaunch", @"stageRef", @"choose"]];
                return;
            }
            DMLog([NSString stringWithFormat:@"[aerial] %@ goes on the %@ (%@)", c[@"new"], [side isEqualToString:@"none"] ? @"middle, untiled" : (side ?: @"default side"), why]);
            // (the launch it holds: the lock state read again, the screen may have gone off during the question -- SBLaunchRule.h)
            if (DMLaunchWaitsForBack(c[@"prelaunch"] != nil || [c[@"heldOpen"] boolValue])) {
                DMLog([NSString stringWithFormat:@"[aerial] %@: the screen is off or the iPad locked: its launch waits for the user to be back", c[@"new"]]);
                DMHoldUntilBack(^{ DMSideChoiceFinish(c, side); });
                return;
            }
            DMSideChoiceFinish(c, side);
        } copy];
    }
    void (^choose)(NSString *, NSString *) = ctx[@"choose"];
    UIView *host = DMMenuHost();
    if (!host) { choose(nil, @"no place to ask"); return; }
    // (the Stage Manager engine asks about windows: a window key names its app, SMWindowKey.h)
    NSString *newName = DMCall(DMProxyForBundle(DMSMKeyBundle(newBundle) ?: newBundle), @"localizedName") ?: DMSMKeyBundle(newBundle) ?: newBundle;
    NSString *leftName = DMCall(DMProxyForBundle(DMSMKeyBundle(leftBundle) ?: leftBundle), @"localizedName") ?: DMSMKeyBundle(leftBundle) ?: leftBundle;
    NSString *rightName = DMCall(DMProxyForBundle(DMSMKeyBundle(rightBundle) ?: rightBundle), @"localizedName") ?: DMSMKeyBundle(rightBundle) ?: rightBundle;
    UIControl *o = DMMakeOverlay(host, 0.32);
    gOverlayOpenedOverSpotlight = DMSpotlightShown();   // (an app picked in Spotlight is asked about while that Spotlight goes away: OverlayClose.h)
    gOverlayOpenedOverCover = DMCoverSheetShown();      // (... and one tapped in Notification Center while that Cover Sheet goes away)
    ctx[@"overlay"] = o;
    [o addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { choose(@"none", @"a tap outside the sides: No Fit"); }] forControlEvents:UIControlEventTouchUpInside];
    objc_setAssociatedObject(o, kOverlayEscapeKey, ^{ choose(@"none", @"escape (assistive feature): No Fit"); }, OBJC_ASSOCIATION_COPY_NONATOMIC);   // (as Esc does)
    NSMutableArray<UIView *> *panels = [NSMutableArray array];
    for (NSString *side in @[@"left", @"right"]) {
        BOOL left = [side isEqualToString:@"left"];
        UIControl *panel = DMSidePanel(side, left ? @"Left" : @"Right", [NSString stringWithFormat:@"Shares this side with %@", left ? leftName : rightName]);
        [panel addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { choose(side, @"tapped"); }] forControlEvents:UIControlEventTouchUpInside];
        [o addSubview:panel]; [panels addObject:panel];
    }
    // "No Fit" (the owner's sketch, 27 Sep): a round button on the seam between the two sides -- the app opens untiled in the middle.
    UIControl *noFit = [[UIControl alloc] initWithFrame:CGRectMake(0, 0, 88.0, 88.0)];
    noFit.center = CGPointMake((CGRectGetMaxX(panels[0].frame) + CGRectGetMinX(panels[1].frame)) / 2.0, CGRectGetMidY(panels[0].frame) + 96.0);
    noFit.layer.cornerRadius = 44.0; noFit.clipsToBounds = YES;
    noFit.layer.borderWidth = 2.0; noFit.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.35].CGColor;
    UIVisualEffectView *nfBlur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterial]];
    nfBlur.frame = noFit.bounds; nfBlur.userInteractionEnabled = NO; [noFit addSubview:nfBlur];
    UIImageView *nfGlyph = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"macwindow" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:24.0 weight:UIImageSymbolWeightMedium]]];
    nfGlyph.tintColor = [UIColor labelColor]; nfGlyph.contentMode = UIViewContentModeCenter; nfGlyph.frame = CGRectMake(0, 16.0, 88.0, 32.0); nfGlyph.userInteractionEnabled = NO;
    UILabel *nfLabel = [UILabel new]; nfLabel.text = @"No Fit"; nfLabel.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightSemibold]; nfLabel.textColor = [UIColor labelColor];
    nfLabel.textAlignment = NSTextAlignmentCenter; nfLabel.frame = CGRectMake(0, 50.0, 88.0, 20.0); nfLabel.userInteractionEnabled = NO;
    [noFit addSubview:nfGlyph]; [noFit addSubview:nfLabel];
    noFit.isAccessibilityElement = YES; noFit.accessibilityLabel = @"No Fit"; noFit.accessibilityTraits = UIAccessibilityTraitButton;
    noFit.accessibilityHint = @"Opens the window in the middle, untiled.";
    __weak UIControl *wnf = noFit;
    [noFit addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { [UIView animateWithDuration:0.12 animations:^{ wnf.transform = CGAffineTransformMakeScale(0.94, 0.94); }]; }] forControlEvents:UIControlEventTouchDown];
    [noFit addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { [UIView animateWithDuration:0.12 animations:^{ wnf.transform = CGAffineTransformIdentity; }]; }] forControlEvents:UIControlEventTouchUpOutside | UIControlEventTouchCancel];
    [noFit addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { choose(@"none", @"No Fit tapped"); }] forControlEvents:UIControlEventTouchUpInside];
    [o addSubview:noFit]; [panels addObject:noFit];   // (it comes in with the panels, after them)
    UIVisualEffectView *pill = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterial]];
    UILabel *q = [UILabel new]; q.text = [NSString stringWithFormat:@"Where should %@ go?", newName]; q.font = [UIFont systemFontOfSize:17.0 weight:UIFontWeightSemibold]; q.textColor = [UIColor labelColor];
    q.accessibilityTraits = UIAccessibilityTraitHeader;
    [q sizeToFit];
    CGRect usable = DMLayoutFrameWindow(@"fill");   // (the windows' desktop, as the panels: FitQuestionPlace.h)
    CGFloat pillW = MIN(q.bounds.size.width + 44.0, host.bounds.size.width - 24.0), pillX = (host.bounds.size.width - pillW) / 2.0;   // (a very long name: cut in its middle, not at both edges of the screen, 702)
    q.lineBreakMode = NSLineBreakByTruncatingMiddle;
    // (Settings > Dock > Position: the panels stand in the desktop beside a side Dock, and the title over their seam, No Fit's middle -- centred on the screen it was
    //  26 to 34 pt off it, over one panel, M1 F2 / A12Z F7, 1.8.2.2. At the bottom the seam is the screen's middle: as before.)
    if (!DMIsExtMenuHost(host) && DMDockSideNow([UIScreen mainScreen].bounds.size)) pillX = MSBDDockSideTitleX(noFit.center.x, pillW, host.bounds.size.width, 12.0);
    pill.frame = CGRectMake(pillX, MSBDFitQuestionTitleY(usable), pillW, 40.0);
    pill.layer.cornerRadius = 20.0; pill.clipsToBounds = YES; pill.userInteractionEnabled = NO;
    q.frame = CGRectMake(22.0, 0, pillW - 44.0, 40.0);
    [pill.contentView addSubview:q]; [o addSubview:pill];
    // in: the dim fades up, the two halves rise into place one after the other, the question drops in from above
    o.alpha = 0.0;
    // (Reduce Motion: everything fades in together in one short ease-in-out, the panels with only a tiny scale, the question without the drop)
    BOOL rmIn = MSBReduceMotion();
    for (UIView *pn in panels) { pn.alpha = 0.0; pn.transform = rmIn ? CGAffineTransformMakeScale(kMSBRMScale, kMSBRMScale) : CGAffineTransformMakeScale(0.9, 0.9); }
    pill.alpha = 0.0; pill.transform = rmIn ? CGAffineTransformIdentity : CGAffineTransformMakeTranslation(0, -16.0);
    if (rmIn) {
        [UIView animateWithDuration:kMSBRMDuration delay:0 options:UIViewAnimationOptionCurveEaseInOut animations:^{
            o.alpha = 1.0; pill.alpha = 1.0;
            for (UIView *pn in panels) { pn.alpha = 1.0; pn.transform = CGAffineTransformIdentity; }
        } completion:nil];
    } else {
    [UIView animateWithDuration:0.2 animations:^{ o.alpha = 1.0; }];
    for (NSUInteger i = 0; i < panels.count; i++) {
        UIView *pn = panels[i];
        [UIView animateWithDuration:0.5 delay:0.05 + 0.07 * i usingSpringWithDamping:0.78 initialSpringVelocity:0.3 options:0 animations:^{ pn.alpha = 1.0; pn.transform = CGAffineTransformIdentity; } completion:nil];
    }
    [UIView animateWithDuration:0.45 delay:0.12 usingSpringWithDamping:0.8 initialSpringVelocity:0.2 options:0 animations:^{ pill.alpha = 1.0; pill.transform = CGAffineTransformIdentity; } completion:nil];
    }
    DMLog([NSString stringWithFormat:@"[aerial] asking which side %@ goes on (left %@, right %@)%@, panels %@ / %@", newBundle, leftBundle, rightBundle, rebuilt ? @" -- rebuilt after a turn" : @"",
           NSStringFromCGRect(panels[0].frame), NSStringFromCGRect(panels[1].frame)]);
}

// ---- swap the windows of a tiled layout ---------------------------------------------------------------------------------------------------
// Left/right (horizontally opposed) or top/bottom (vertically opposed) windows exchange places: the layout is mirrored. A swap is only offered
// when at least two windows are open, all of them sit in one of the tile slots, and mirroring moves at least one of them.
static BOOL DMSwapPlan(BOOL horizontal, NSMutableArray<UIView *> *stagesOut, NSMutableArray<NSString *> *slotsOut) {
    NSMutableArray<UIView *> *open = [NSMutableArray array];
    for (UIView *st in DMAerialStages()) if (!st.hidden && !DMStageMinimized(st) && DMStageBundle(st).length) [open addObject:st];
    if (open.count < 2) return NO;
    NSMutableSet *used = [NSMutableSet set];
    BOOL changes = NO;
    for (UIView *st in open) {
        NSString *slot = DMSlotNameForFrame(st.frame);
        if (!slot) return NO;
        NSString *target = DMMirrorSlot(slot, horizontal);
        if ([used containsObject:target]) return NO;
        [used addObject:target];
        if (![target isEqualToString:slot]) changes = YES;
        [stagesOut addObject:st]; [slotsOut addObject:target];
    }
    return changes;
}
// (Stage Manager as the engine: the same plans from each window's frame on the screen, applied to the stage in one go)
static BOOL DMSMSwapPlan(BOOL horizontal, NSMutableDictionary<NSString *, NSString *> *out) {
    id work = DMSMWorkingStage();
    NSDictionary<NSString *, NSValue *> *open = DMSMOpenWindowFrames();
    if (open.count < 2) return NO;
    NSMutableSet *used = [NSMutableSet set];
    BOOL changes = NO;
    for (NSString *b in open) {
        NSString *slot = DMSMSlotNameForFrameIn(open[b].CGRectValue, work);
        if (!slot) return NO;
        NSString *target = DMMirrorSlot(slot, horizontal);
        if ([used containsObject:target]) return NO;
        [used addObject:target];
        if (![target isEqualToString:slot]) changes = YES;
        out[b] = target;
    }
    return changes;
}
static BOOL DMSMHalfQuarterPlan(NSString **halfB, NSString **halfSlot, NSArray<NSString *> **quarterBs, NSArray<NSString *> **quarterSlots) {
    id work = DMSMWorkingStage();
    NSDictionary<NSString *, NSValue *> *open = DMSMOpenWindowFrames();
    if (open.count != 3) return NO;
    NSString *half = nil, *halfName = nil; NSMutableDictionary<NSString *, NSString *> *bySlot = [NSMutableDictionary dictionary];
    for (NSString *b in open) {
        NSString *slot = DMSMSlotNameForFrameIn(open[b].CGRectValue, work);
        if (!slot) return NO;
        bySlot[slot] = b;
        if ([@[@"left", @"right", @"top", @"bottom"] containsObject:slot]) { if (half) return NO; half = b; halfName = slot; }
    }
    if (!half) return NO;
    NSString *a = bySlot[DMOtherHalfQuarter(halfName, YES)], *c = bySlot[DMOtherHalfQuarter(halfName, NO)];
    if (!a || !c) return NO;
    if (halfB) *halfB = half;
    if (halfSlot) *halfSlot = halfName;
    if (quarterBs) *quarterBs = @[a, c];
    if (quarterSlots) *quarterSlots = @[DMOtherHalfQuarter(halfName, YES), DMOtherHalfQuarter(halfName, NO)];
    return YES;
}
MSBD_WINDOW_CORE_SHARED BOOL DMSwapAvailable(BOOL horizontal) {
    if (DMSMEngine()) return DMSMSwapPlan(horizontal, [NSMutableDictionary dictionary]);
    return DMActiveEngine() != DMEngineNone && DMSwapPlan(horizontal, [NSMutableArray array], [NSMutableArray array]);
}
MSBD_WINDOW_CORE_SHARED void DMSwapWindows(BOOL horizontal) {
    if (DMSMEngine()) {
        NSMutableDictionary *plan = [NSMutableDictionary dictionary];
        if (DMSMSwapPlan(horizontal, plan)) { DMTitleRecordSMPlan(plan, DMSMWorkingStage()); DMSMApplyLayouts(plan); }   // (each a placement of ours, P4-1)
        return;
    }
    NSMutableArray<UIView *> *stages = [NSMutableArray array]; NSMutableArray<NSString *> *slots = [NSMutableArray array];
    if (!DMSwapPlan(horizontal, stages, slots)) return;
    gMoveKeepsOrder = YES;
    for (NSUInteger i = 0; i < stages.count; i++) {
        NSString *b = DMStageBundle(stages[i]);
        DMTitleRecordEngineTo(stages[i], DMLayoutFrame(slots[i]));   // (a placement of ours, P4-1)
        DMAerialMoveStage(stages[i], DMLayoutFrame(slots[i]), nil);
        if (gFitGroup && [gFitGroup containsObject:b]) { if (!gFitSlots) gFitSlots = [NSMutableDictionary dictionary]; gFitSlots[b] = slots[i]; }
    }
    gMoveKeepsOrder = NO;
    DMLog([NSString stringWithFormat:@"[window] swapped %@ opposed windows (%lu)", horizontal ? @"horizontally" : @"vertically", (unsigned long)stages.count]);
}

// Which layout the active app's window is in right now (a tick in the Window menu): its frame is compared with every layout's frame, so moving or resizing
// the window takes the tick away (or moves it to the layout the window ends up matching).
MSBD_WINDOW_CORE_SHARED NSString *DMCurrentLayoutName(void) {
    NSString *bundleID = [DMActiveApp() bundleIdentifier];
    if (!bundleID.length) return nil;
    CGRect f = CGRectNull;
    if (DMActiveEngine() == DMEngineAerial || DMActiveEngine() == DMEngineZetsu) {
        UIView *stage = DMStageForBundle(bundleID);
        if (stage && !stage.hidden && !DMStageMinimized(stage) && ![objc_getAssociatedObject(stage, kStageClosingKey) boolValue]) f = stage.frame;
    } else if (DMActiveEngine() == DMEngineMilkyWay) {
        UIView *window = DMFindMilkyWayWindow(bundleID);
        if (window && !DMWindowMinimized(window)) f = window.frame;
    } else if (DMSMEngine()) {   // (the whole window: the card and our title bar above it -- the active app's front window, M-2)
        NSString *smKey = DMSMFrontWindowKey();
        if (![DMSMKeyBundle(smKey) isEqualToString:bundleID]) smKey = bundleID;
        UIView *card = DMSMCardFor(smKey);
        if (card) { CGRect c = [card convertRect:card.bounds toCoordinateSpace:(card.window.screen ?: [UIScreen mainScreen]).coordinateSpace]; f = CGRectMake(c.origin.x, c.origin.y - kSMBarH, c.size.width, c.size.height + kSMBarH); }   // (the switcher window is in the native portrait space of the screen)
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[sm] layout name for %@: card %@, window frame %@, left would be %@", bundleID, card, NSStringFromCGRect(f), NSStringFromCGRect(DMLayoutFrame(@"left"))]);
    }
    if (CGRectIsNull(f)) return nil;
    for (NSString *name in @[@"fill", @"center", @"left", @"right", @"top", @"bottom", @"topleft", @"topright", @"bottomleft", @"bottomright", @"small", @"medium", @"large"]) {
        CGRect t = DMLayoutFrame(name);
        if (CGRectIsNull(t)) continue;
        if (fabs(t.origin.x - f.origin.x) < 6.0 && fabs(t.origin.y - f.origin.y) < 6.0 && fabs(t.size.width - f.size.width) < 6.0 && fabs(t.size.height - f.size.height) < 6.0) return name;
    }
    return nil;
}
// ---- swap a half with a quarter ---------------------------------------------------------------------------------------------------------------
// Three windows: one has a half of the screen, the other two the quarters of the other half. The half's window and one of the quarter windows change places;
// with two quarter windows to choose from, the two quarters light up over the dimmed screen and a tap picks the one that trades with the half.
static NSString *DMOtherHalfQuarter(NSString *halfSlot, BOOL first) {
    static NSDictionary *q;
    if (!q) q = @{@"left": @[@"topright", @"bottomright"], @"right": @[@"topleft", @"bottomleft"], @"top": @[@"bottomleft", @"bottomright"], @"bottom": @[@"topleft", @"topright"]};
    return q[halfSlot][first ? 0 : 1];
}
static BOOL DMHalfQuarterPlan(UIView **halfStage, NSString **halfSlot, NSArray<UIView *> **quarterStages, NSArray<NSString *> **quarterSlots) {
    NSMutableArray<UIView *> *open = [NSMutableArray array];
    for (UIView *st in DMAerialStages()) if (!st.hidden && !DMStageMinimized(st) && DMStageBundle(st).length) [open addObject:st];
    if (open.count != 3) return NO;
    UIView *half = nil; NSString *halfName = nil; NSMutableDictionary<NSString *, UIView *> *bySlot = [NSMutableDictionary dictionary];
    for (UIView *st in open) {
        NSString *slot = DMSlotNameForFrame(st.frame);
        if (!slot) return NO;
        bySlot[slot] = st;
        if ([@[@"left", @"right", @"top", @"bottom"] containsObject:slot]) { if (half) return NO; half = st; halfName = slot; }
    }
    if (!half) return NO;
    UIView *a = bySlot[DMOtherHalfQuarter(halfName, YES)], *b = bySlot[DMOtherHalfQuarter(halfName, NO)];
    if (!a || !b) return NO;
    if (halfStage) *halfStage = half;
    if (halfSlot) *halfSlot = halfName;
    if (quarterStages) *quarterStages = @[a, b];
    if (quarterSlots) *quarterSlots = @[DMOtherHalfQuarter(halfName, YES), DMOtherHalfQuarter(halfName, NO)];
    return YES;
}
MSBD_WINDOW_CORE_SHARED BOOL DMHalfQuarterAvailable(void) {
    if (DMSMEngine()) return DMSMHalfQuarterPlan(NULL, NULL, NULL, NULL);
    // (every engine of ours, as the Swap rows above: the plan and the move take MilkyWay4's windows as they take Aerial's and Zetsu's, and the row
    //  was left greyed on MilkyWay4 by naming the other two here -- audit L30 of 1.8.7.2; Mac test tools/test-swaphalfquarter.sh)
    return DMActiveEngine() != DMEngineNone && DMHalfQuarterPlan(NULL, NULL, NULL, NULL);
}
static void DMApplyHalfQuarterSwap(UIView *half, NSString *halfSlot, UIView *quarter, NSString *quarterSlot) {
    if (!half || !quarter) return;
    gMoveKeepsOrder = YES;
    NSString *hb = DMStageBundle(half), *qb = DMStageBundle(quarter);
    DMTitleRecordEngineTo(half, DMLayoutFrame(quarterSlot)); DMTitleRecordEngineTo(quarter, DMLayoutFrame(halfSlot));   // (placements of ours, P4-1)
    DMAerialMoveStage(half, DMLayoutFrame(quarterSlot), nil);
    DMAerialMoveStage(quarter, DMLayoutFrame(halfSlot), nil);
    if (gFitGroup) {
        if ([gFitGroup containsObject:hb]) { if (!gFitSlots) gFitSlots = [NSMutableDictionary dictionary]; gFitSlots[hb] = quarterSlot; }
        if ([gFitGroup containsObject:qb]) { if (!gFitSlots) gFitSlots = [NSMutableDictionary dictionary]; gFitSlots[qb] = halfSlot; }
    }
    gMoveKeepsOrder = NO;
    DMLog([NSString stringWithFormat:@"[window] swapped the half (%@, %@) with the quarter (%@, %@)", hb, halfSlot, qb, quarterSlot]);
}
MSBD_WINDOW_CORE_SHARED void DMSwapHalfWithQuarter(void) {
    // (the plan as apps and slots, whichever engine; apply(i): the half trades places with quarter i)
    NSString *halfB = nil, *halfSlot = nil; NSArray<NSString *> *quarterBs = nil, *slots = nil;
    void (^apply)(NSInteger) = nil;
    if (DMSMEngine()) {
        if (!DMSMHalfQuarterPlan(&halfB, &halfSlot, &quarterBs, &slots)) return;
        NSString *hb = halfB, *hs = halfSlot; NSArray *qb = quarterBs, *qs = slots;
        apply = ^(NSInteger i) { NSDictionary *plan = @{hb: qs[i], qb[i]: hs}; DMTitleRecordSMPlan(plan, DMSMWorkingStage()); DMSMApplyLayouts(plan); };   // (placements of ours, P4-1)
    } else {
        UIView *half = nil; NSArray<UIView *> *quarters = nil;
        if (!DMHalfQuarterPlan(&half, &halfSlot, &quarters, &slots)) return;
        halfB = DMStageBundle(half); quarterBs = @[DMStageBundle(quarters[0]) ?: @"", DMStageBundle(quarters[1]) ?: @""];
        NSString *hs = halfSlot; NSArray *qs = slots;
        apply = ^(NSInteger i) { DMApplyHalfQuarterSwap(half, hs, quarters[i], qs[i]); };
    }
    UIView *host = DMMenuHost();
    if (!host) { apply(0); return; }
    NSString *halfName = DMCall(DMProxyForBundle(DMSMKeyBundle(halfB) ?: halfB), @"localizedName") ?: DMSMKeyBundle(halfB) ?: halfB;   // (a window key: its app's name)
    UIControl *o = DMMakeOverlay(host, 0.32);
    __block BOOL decided = NO;
    void (^choose)(NSInteger) = ^(NSInteger index) {
        if (decided) return; decided = YES;
        DMCloseOverlay();
        if (index >= 0) apply(index);
    };
    [o addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { choose(-1); }] forControlEvents:UIControlEventTouchUpInside];
    objc_setAssociatedObject(o, kOverlayEscapeKey, ^{ choose(-1); }, OBJC_ASSOCIATION_COPY_NONATOMIC);   // (the escape gesture: as a tap outside, nothing traded)
    NSMutableArray<UIView *> *panels = [NSMutableArray array];
    for (NSInteger i = 0; i < 2; i++) {
        NSString *qName = DMCall(DMProxyForBundle(DMSMKeyBundle(quarterBs[i]) ?: quarterBs[i]), @"localizedName") ?: DMSMKeyBundle(quarterBs[i]) ?: quarterBs[i];
        UIControl *panel = DMSidePanel(slots[i], qName, [NSString stringWithFormat:@"Trades places with %@", halfName]);
        [panel addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { choose(i); }] forControlEvents:UIControlEventTouchUpInside];
        [o addSubview:panel]; [panels addObject:panel];
    }
    UIVisualEffectView *pill = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterial]];
    UILabel *q = [UILabel new]; q.text = [NSString stringWithFormat:@"Which app should trade places with %@?", halfName]; q.font = [UIFont systemFontOfSize:17.0 weight:UIFontWeightSemibold]; q.textColor = [UIColor labelColor];
    q.accessibilityTraits = UIAccessibilityTraitHeader;
    [q sizeToFit];
    CGRect usable = DMLayoutFrameWindow(@"fill");   // (the windows' desktop, as the panels: FitQuestionPlace.h)
    CGFloat pillW = MIN(q.bounds.size.width + 44.0, host.bounds.size.width - 24.0), pillX = (host.bounds.size.width - pillW) / 2.0;   // (as the side question's)
    q.lineBreakMode = NSLineBreakByTruncatingMiddle;
    // (beside a side Dock over the desktop's middle, as the side question's title: DMShowSidePrompt)
    if (!DMIsExtMenuHost(host) && DMDockSideNow([UIScreen mainScreen].bounds.size)) pillX = MSBDDockSideTitleX(CGRectGetMidX(usable), pillW, host.bounds.size.width, 12.0);
    pill.frame = CGRectMake(pillX, MSBDFitQuestionTitleY(usable), pillW, 40.0);
    pill.layer.cornerRadius = 20.0; pill.clipsToBounds = YES; pill.userInteractionEnabled = NO;
    q.frame = CGRectMake(22.0, 0, pillW - 44.0, 40.0);
    [pill.contentView addSubview:q]; [o addSubview:pill];
    // in: the dim fades up, the two quarters rise into place one after the other, the question drops in from above
    o.alpha = 0.0;
    // (Reduce Motion: everything fades in together in one short ease-in-out, the panels with only a tiny scale, the question without the drop)
    BOOL rmIn = MSBReduceMotion();
    for (UIView *pn in panels) { pn.alpha = 0.0; pn.transform = rmIn ? CGAffineTransformMakeScale(kMSBRMScale, kMSBRMScale) : CGAffineTransformMakeScale(0.9, 0.9); }
    pill.alpha = 0.0; pill.transform = rmIn ? CGAffineTransformIdentity : CGAffineTransformMakeTranslation(0, -16.0);
    if (rmIn) {
        [UIView animateWithDuration:kMSBRMDuration delay:0 options:UIViewAnimationOptionCurveEaseInOut animations:^{
            o.alpha = 1.0; pill.alpha = 1.0;
            for (UIView *pn in panels) { pn.alpha = 1.0; pn.transform = CGAffineTransformIdentity; }
        } completion:nil];
    } else {
    [UIView animateWithDuration:0.2 animations:^{ o.alpha = 1.0; }];
    for (NSUInteger i = 0; i < panels.count; i++) {
        UIView *pn = panels[i];
        [UIView animateWithDuration:0.5 delay:0.05 + 0.07 * i usingSpringWithDamping:0.78 initialSpringVelocity:0.3 options:0 animations:^{ pn.alpha = 1.0; pn.transform = CGAffineTransformIdentity; } completion:nil];
    }
    [UIView animateWithDuration:0.45 delay:0.12 usingSpringWithDamping:0.8 initialSpringVelocity:0.2 options:0 animations:^{ pill.alpha = 1.0; pill.transform = CGAffineTransformIdentity; } completion:nil];
    }
    __weak UIControl *wo = o;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(12.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (gOverlay && gOverlay == wo) choose(-1); });
    DMLog([NSString stringWithFormat:@"[window] asking which quarter trades places with the half %@", halfName]);
}

// (Home Minimizes Windows: the iPad's windows a Home takes -- on screen, not pinned)
static NSUInteger DMUnpinnedVisibleWindowCount(void) {
    if (DMSMEngine()) return 0;
    if (DMActiveEngine() == DMEngineZetsu) {
        NSUInteger z = 0;
        for (UIView *s in DMAerialStages()) if (!s.hidden && !DMStageMinimized(s) && !DMPinKeepsAtHome(s)) z++;
        return z;
    }
    NSUInteger n = 0;
    for (UIWindow *zw in DMZetsuWindows()) if (!DMPinKeepsAtHome(zw)) n++;
    if (DMActiveEngine() == DMEngineAerial) {
        for (UIView *s in DMAerialStages()) if (!s.hidden && !DMStageMinimized(s) && !DMPinKeepsAtHome(s)) n++;
        return n;
    }
    UIWindow *layer = DMMilkyWayLayer();
    if (layer && !layer.hidden && layer.alpha > 0.05) {
        Class viewClass = objc_getClass("AXWindowView");
        for (UIView *v in layer.subviews) {
            if (!viewClass || ![v isKindOfClass:viewClass] || v.hidden || DMWindowMinimized(v)) continue;
            if ([objc_getAssociatedObject(v, kMSWAwayKey) boolValue] || [objc_getAssociatedObject(v, kStageClosingKey) boolValue]) continue;
            if (!DMPinKeepsAtHome(v)) n++;
        }
    }
    return n;
}
static NSUInteger DMNativeUnpinnedVisibleWindowCount(void) {
    NSUInteger n = 0;
    for (DMNativeWindow *w in gNativeWindows) if (!w.hidden && !w.dm_wasMinimized && w.superview && !DMPinKeepsAtHome(w)) n++;   // (not one on its way into the Dock)
    return n;
}
// Minimizes every open window (or Aerial stage) at once, the same way each one minimizes individually, not a distinct "all windows"
// concept of its own, just DMMinimizeStage/DMMinimizeWindow called once per window currently on screen. Already-minimized or hidden
// windows are skipped (nothing to do, and re-minimizing would just restart their own animation pointlessly). Our own windows (Finder,
// TextEdit) go too, into the Dock's Finder icon as with their yellow light, whichever engine runs (they were left on screen: seen on 27 Oct).
// On the display it was chosen from (1.9.3): only the windows on that screen, each by the screen its view is on (DMSnapScreenOf; a Stage Manager card
// through DMSMWindowKeysOn). It took every display's: the iPad's Window menu at the iPad's Home Screen minimized the TV's Tips, and the TV's menu bar
// took the iPad's windows. nil: every display (Spotlight's Show Desktop, which puts every window aside).
// DMMinimizeAllTaken: the engine's windows it takes there (every engine but Stage Manager, whose windows are keys), in the order it takes them.
static BOOL DMMinimizeAllIsOn(UIView *v, UIScreen *screen) { return !screen || DMSnapScreenOf(v) == screen; }
static NSArray<UIView *> *DMMinimizeAllTaken(UIScreen *screen) {
    NSMutableArray<UIView *> *out = [NSMutableArray array];
    DMEngine e = DMActiveEngine();
    if (e == DMEngineZetsu || e == DMEngineAerial) {   // (Zetsu as the engine: each window fades away like an Aerial stage, not Zetsu's own title-bar pill)
        for (UIView *st in DMAerialStages())
            if (!st.hidden && !DMStageMinimized(st) && (e == DMEngineZetsu || DMStageBundle(st).length) && DMMinimizeAllIsOn(st, screen)) [out addObject:st];
    } else if (e == DMEngineMilkyWay) {   // (as DMMilkyWayWindowCount: not one on another desktop, not one on its way out)
        Class viewClass = objc_getClass("AXWindowView");
        for (UIView *v in DMMilkyWayLayer().subviews) {
            if (!viewClass || ![v isKindOfClass:viewClass] || v.hidden || DMWindowMinimized(v) || !DMMinimizeAllIsOn(v, screen)) continue;
            if ([objc_getAssociatedObject(v, kMSWAwayKey) boolValue] || [objc_getAssociatedObject(v, kStageClosingKey) boolValue]) continue;
            [out addObject:v];
        }
    }
    return out;
}
// Zetsu's own windows beside the engine (Zetsu parity: they can be open alongside or instead of the others; as the engine they are its stages, above).
static NSArray<UIWindow *> *DMMinimizeAllZetsuBeside(UIScreen *screen) {
    if (DMSMEngine() || DMActiveEngine() == DMEngineZetsu) return @[];
    NSMutableArray<UIWindow *> *out = [NSMutableArray array];
    for (UIWindow *zw in DMZetsuWindows()) if (DMMinimizeAllIsOn(zw, screen)) [out addObject:zw];
    return out;
}
static NSArray<DMNativeWindow *> *DMMinimizeAllOurs(UIScreen *screen) {
    NSMutableArray<DMNativeWindow *> *out = [NSMutableArray array];
    for (DMNativeWindow *nw in gNativeWindows) if (!nw.hidden && !nw.dm_wasMinimized && nw.superview && DMMinimizeAllIsOn(nw, screen)) [out addObject:nw];
#if MSBD_EXT15
    if (DM_DISPDESK) for (DMNativeWindow *nw in MSBDDisplayWinList()) if (!nw.hidden && !nw.dm_wasMinimized && nw.superview && DMMinimizeAllIsOn(nw, screen)) [out addObject:nw];   // (ours on an external display)
#endif
    return out;
}
// Several windows put away at once go with the Scale Effect, not the Genie (MSBDGenie.h): from now until this turn is over, or
// `seconds` longer (Stage Manager takes them one after the other).
static void DMGenieRests(double seconds) {
    MSBDGenieRest(YES);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(seconds * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ MSBDGenieRest(NO); });
}
MSBD_WINDOW_CORE_SHARED NSUInteger DMMinimizeAllWindowsOn(UIScreen *screen) {   // (how many it took)
    NSArray<DMNativeWindow *> *ours = DMMinimizeAllOurs(screen);
    NSUInteger all = ours.count + (DMSMEngine() ? DMSMWindowKeysOn(screen).count : DMMinimizeAllTaken(screen).count);
    if (all > 1) DMGenieRests(DMSMEngine() ? all * 0.15 + 0.1 : 0.0);
    for (DMNativeWindow *nw in ours) [nw minimize];
    if (DMSMEngine()) {   // Stage Manager: each window's own Minimize, a moment apart (one stage transition at a time) -- every window, two of one app too
        NSArray<NSString *> *bundles = DMSMWindowKeysOn(screen);
        for (NSUInteger i = 0; i < bundles.count; i++) {
            NSString *b = bundles[i];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(i * 0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSMWindowAction(b, @"removeFromSet"); });
        }
        return ours.count + bundles.count;
    }
    // (the Recent Windows Strip, 1.8.8.4: every window this takes gets its slot first, so each flies into its place in the final list, 30 ms
    //  apart -- RecentStrip.h; nil with the strip off)
    NSArray<UIView *> *taking = DMMinimizeAllTaken(screen), *burst = DMRStripBurstBeginForViews(taking);
    BOOL milkyWay = DMActiveEngine() == DMEngineMilkyWay;
    for (UIView *w in taking) { if (milkyWay) DMMinimizeWindow(w); else DMMinimizeStage(w); }
    DMRStripBurstEnd(burst);
    // -MinibtnEvent is a real, existing ZetsuAppController method (confirmed via methsearch on a live instance) -- the same one its own minimize button
    // already calls; this fires it directly the way DMForceQuitBundle already does for -CloseAppWindow:, not a reimplementation of what it does.
    NSArray<UIWindow *> *beside = DMMinimizeAllZetsuBeside(screen);
    for (UIWindow *zw in beside) {
        id appCtl = nil; @try { appCtl = [zw valueForKey:@"ZetsuApp"]; } @catch (id e) {}
        SEL miniSel = NSSelectorFromString(@"MinibtnEvent");
        if ([appCtl respondsToSelector:miniSel]) ((void (*)(id, SEL))objc_msgSend)(appCtl, miniSel);
    }
    return ours.count + taking.count + beside.count;
}
// The Window menu's "Minimize All Windows" (its three forms: an app's with Aerial, Zetsu or MilkyWay4, Stage Manager's, ours with a native window in
// front): for the display of the bar it hangs from (DMExternalScreenOf: a TV's bar, else the iPad's own screen), enabled while that display shows a
// window it takes. The row holds that screen: a TV unplugged meanwhile (its menu closes) leaves nothing to take, never the iPad's windows.
MSBD_WINDOW_CORE_SHARED DMRow *DMMinimizeAllRowFor(UIView *barItem) {
    UIScreen *screen = DMExternalScreenOf(barItem) ?: [UIScreen mainScreen];
    NSUInteger n = DMMinimizeAllOurs(screen).count + (DMSMEngine() ? DMSMWindowKeysOn(screen).count : DMMinimizeAllTaken(screen).count + DMMinimizeAllZetsuBeside(screen).count);
    return [[DMRow alloc] initWithTitle:@"Minimize All Windows" enabled:n > 0 handler:DMCloseThen(^{ DMMinimizeAllWindowsOn(screen); })];
}
__attribute__((noinline)) static void DMMinimizeNativeWindowsForHome(void) {
    for (DMNativeWindow *nw in [gNativeWindows copy]) {
        if (!nw.hidden && !nw.dm_wasMinimized && nw.superview && !DMPinKeepsAtHome(nw)) [nw minimize];
    }
}
__attribute__((noinline)) static void DMMinimizeAllForHome(void) {
    NSUInteger all = DMUnpinnedVisibleWindowCount() + DMNativeUnpinnedVisibleWindowCount();   // (a pinned window stays: one that goes alone goes as a Genie)
    if (all > 1) DMGenieRests(0.0);
    DMMinimizeNativeWindowsForHome();
    if (DMSMEngine()) {
        DMSMMinimizeUnpinnedForHome(@"Home");
        return;
    }
    NSMutableArray<UIView *> *taking = [NSMutableArray array];
    DMEngine e = DMActiveEngine();
    if (e == DMEngineZetsu) {
        for (UIView *w in [DMAerialStages() copy]) if (!w.hidden && !DMStageMinimized(w) && !DMPinKeepsAtHome(w)) [taking addObject:w];
        NSArray<UIView *> *burst = DMRStripBurstBeginForViews(taking);
        for (UIView *w in taking) DMMinimizeStage(w);
        DMRStripBurstEnd(burst);
        return;
    }
    if (e == DMEngineAerial) {
        for (UIView *stage in [DMAerialStages() copy]) {
            if (stage.hidden || DMStageMinimized(stage) || !DMStageBundle(stage).length || DMPinKeepsAtHome(stage)) continue;
            [taking addObject:stage];
        }
    } else if (e == DMEngineMilkyWay) {
        Class viewClass = objc_getClass("AXWindowView");
        for (UIView *v in [DMMilkyWayLayer().subviews copy]) {
            if (viewClass && [v isKindOfClass:viewClass] && !v.hidden && !DMWindowMinimized(v) && !DMPinKeepsAtHome(v)) [taking addObject:v];
        }
    }
    NSArray<UIView *> *burst = DMRStripBurstBeginForViews(taking);
    if (e == DMEngineAerial) {
        for (UIView *stage in taking) DMMinimizeStage(stage);
    } else if (e == DMEngineMilkyWay) {
        for (UIView *v in taking) DMMinimizeWindow(v);
    }
    DMRStripBurstEnd(burst);
    for (UIWindow *zw in DMZetsuWindows()) {
        if (DMPinKeepsAtHome(zw)) continue;
        id appCtl = nil; @try { appCtl = [zw valueForKey:@"ZetsuApp"]; } @catch (id e) {}
        SEL miniSel = NSSelectorFromString(@"MinibtnEvent");
        if ([appCtl respondsToSelector:miniSel]) ((void (*)(id, SEL))objc_msgSend)(appCtl, miniSel);
    }
}
// ---- Home Minimizes Windows (1.7.9; the switch: gHomeMinimizes, above DMMinimize) ----
// A Home the user makes -- the Home gesture's lift that SpringBoard activates as Home (MacSwitcher.h DMMSWActOrig: the bottom edge, four fingers,
// the trackpad), a Home button press (not Cmd-H's, which runs the same press: DMHomeFromKeys) -- minimizes the windows on screen, as Minimize All
// Windows does: into their Dock icons (with Reduce Motion: a fade), each back when its app is opened (DMSurfaceWindowForApp) or from the Dock,
// the windows of other desktops untouched (they are not on screen). SpringBoard's own Home goes on as always (a full-screen app goes to the
// background). With Aerial, Zetsu and MilkyWay4 the windows float over the Home Screen, where SpringBoard often is already: such a Home makes no
// transition, and these two are what there is to see. The Stage Manager engine's windows go with SpringBoard's Home transition itself (SMHome.h);
// only our own windows are left for this there. The rule: HomeAway.h (Mac-tested, tools/test-homeaway.sh).
// Crash map: every DMHomeAway... function and block is Home Minimizes Windows' (tools/crashmap-rules.txt homeMinimizes): a crash in them turns that
// switch off, which stops all of them. The ones another part's code calls stay out of line (noinline), so -Os does not put them inside that
// part's function and the crash with them (the Home button's hooks, the gesture's lift, the tick, the preferences' read: 1.8.8.1, B13).
#include "HomeAway.h"
static double gHomeAwayLiftAt = -100, gHomeAwayPressAt = -100;
// Adapt to Trackpad & Mouse (1.8.8.1; HomeAway.h DMHomeAwayOn): Settings > Windows & Multitasking > Adapt to Trackpad & Mouse, under Home Minimizes
// Windows (homeMinimizesAdapt, on unless switched off, for every user, updaters too: nothing stored changes meaning). With a trackpad or mouse
// connected Home leaves the windows where they are, as on a Mac; used by hand Home minimizes them. Asked fresh at each Home that would minimize,
// after every other answer (ours, the keyboard's, the Cover Sheet or Control Center, Guided Access, no window on screen), so the pointer is read only
// for a Home it can change; with Adapt off (the crash guard's off for it) none of this runs and Home is 1.8.8's. The engines' Homes and our own
// windows: DMHomeAwayRun below; the Stage Manager engine's: SMHome.h (its Home transition, and the Home gesture's look, once per gesture). The Home
// hooks go in and the early outs keep reading the switch itself: this is always a subset of it, and the hooks must be in for the Homes by hand.
static BOOL gHomeAdapt = NO;   // (DMLoadPrefs: on unless switched off)
// A trackpad or mouse connected now: the Haptic Touch menus' answer (DMCtxPointerNow), SpringBoard's pointer manager asked fresh (Smart Connector and
// Bluetooth, keyboards with a built-in trackpad; a keyboard alone is not one), the 2 s poll only where the manager cannot be asked. Our test vmouse
// (ptrtool) counts, as the device rows need. (When "Use iPad as Trackpad" lands, its own virtual mouse must not count here: the hands are on the
// iPad then -- plans/virtual-pointer-design.md, the isHardwarePointingDeviceAttached audit.) Main thread. Debug builds only: /tmp/msb-noptr = none,
// /tmp/msb-fakeptr = one (DMTestFlag: release builds read no flag). Out of line: the crash map's rule for it (tools/crashmap-rules.txt homeAdapt).
__attribute__((noinline)) static int DMHomeAdaptPointer(void) {
    if (DMTestFlag("/tmp/msb-noptr")) return 0;
    if (DMTestFlag("/tmp/msb-fakeptr")) return 1;
    static int sig = -1;   // (-[SBMousePointerManager isHardwarePointingDeviceAttached] as we call it, B@:, checked once)
    id mgr = DMCall([UIApplication sharedApplication], @"mousePointerManager");
    SEL s = NSSelectorFromString(@"isHardwarePointingDeviceAttached");
    if (mgr && sig < 0) {
        Method m = class_getInstanceMethod(object_getClass(mgr), s);
        sig = m && [DMSMSigOfMethod(m) isEqualToString:DMSMExpect(@encode(BOOL), NULL)] ? 1 : 0;
        if (!sig) DMLog(@"[homeaway] SpringBoard's pointer manager is not as expected here: Adapt to Trackpad & Mouse goes by the 2 s pointer check");
    }
    if (sig == 1 && [mgr respondsToSelector:s]) return ((BOOL (*)(id, SEL))objc_msgSend)(mgr, s) ? 1 : 0;
    return gDMPointerAttached ? 1 : 0;
}
// Home Minimizes Windows as it applies to this Home (HomeAway.h DMHomeAwayOn): the switch, unless Adapt to Trackpad & Mouse is on and a trackpad or
// mouse is connected. The pointer is read only with both on. *pointer (or NULL): what was read, -1 when nothing was (the debug lines). Out of line, as
// DMHomeAdaptPointer.
__attribute__((noinline)) static BOOL DMHomeAdaptMinimizes(int *pointer) {
    int p = gHomeMinimizes && gHomeAdapt ? DMHomeAdaptPointer() : -1;
    if (pointer) *pointer = p;
    if (p == 1) DM_FEATURE_MARK("home-adapt-keeps-windows");
    if (p >= 0 && DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[homeaway] Adapt to Trackpad & Mouse: %@", p ? @"a trackpad or mouse is connected (pointer 1): this Home leaves the windows"
                                                                                                                 : @"no trackpad or mouse (pointer 0): this Home minimizes the windows"]);
    return DMHomeAwayOn(gHomeMinimizes, gHomeAdapt, p == 1);
}
// (the Cover Sheet or Control Center over the screen: a Home press closes that, not the desktop -- read before SpringBoard handles the press, whose
//  own handling starts their dismissal; for a lift, SpringBoard's switcher gesture ran, so neither was up)
static BOOL DMHomeAwayCovered(void) { return DMCoverSheetShown() || DMControlCenterActive(); }
__attribute__((noinline)) static BOOL DMHomeAwayPressCovered(void) { return gHomeMinimizes && DMHomeAwayCovered(); }   // (MacSwitcherButton.h: nothing read with the switch off)
static void DMHomeAwayRun(NSString *how, BOOL ours, BOOL keys, BOOL coveredBefore) {   // (after SpringBoard's own handling of the lift or the press, on the next turn)
    dispatch_async(dispatch_get_main_queue(), ^{
        BOOL sm = DMSMEngine();
        unsigned engineWins = sm ? 0 : (unsigned)DMUnpinnedVisibleWindowCount(), ourWins = (unsigned)DMNativeUnpinnedVisibleWindowCount();
        int what = DMHomeAwayWhat(gHomeMinimizes, ours, keys, coveredBefore || DMHomeAwayCovered(), MSBDGuidedAccessActive(), sm, engineWins, ourWins), pointer = -1;
        // (Adapt to Trackpad & Mouse: asked last, only for a Home that would minimize -- never ours, the keyboard's, a covered one, Guided Access's
        //  or one with no window on screen)
        if (what != DMHomeAwayNone && !DMHomeAdaptMinimizes(&pointer)) what = DMHomeAwayNone;
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[homeaway] %@: %@ (ours %d, keyboard %d, adapt %d, pointer %d, %u engine windows, %u of ours%@)", how,
            what == DMHomeAwayAll ? @"every unpinned window minimized" : what == DMHomeAwayOurs ? @"our own unpinned windows minimized (the engine's go with its Home)"
            : pointer == 1 ? @"nothing (a trackpad or mouse is connected: Adapt to Trackpad & Mouse)" : @"nothing",
            ours, keys, gHomeAdapt, pointer, engineWins, ourWins, sm ? @", Stage Manager engine" : @""]);
        if (what == DMHomeAwayNone) return;
        DM_FEATURE_MARK("home-minimizes-windows");
        if (what == DMHomeAwayOurs) { DMMinimizeNativeWindowsForHome(); return; }
        DMMinimizeAllForHome();
    });
}
__attribute__((noinline)) static void DMHomeAwayLift(void) {   // (MacSwitcher.h: SpringBoard is given Home for the gesture's lift -- once per gesture, HomeAway.h)
    if (!gHomeMinimizes || !DMHomeAwayOnce(CACurrentMediaTime(), &gHomeAwayLiftAt)) return;
    DMHomeAwayRun(@"a Home gesture", DMHomeIsOurs(), NO, NO);
}
__attribute__((noinline)) static void DMHomeAwayPress(BOOL handled, BOOL coveredBefore) {   // (MacSwitcherButton.h: SpringBoard has handled a single press -- once, whichever variant ran)
    if (!gHomeMinimizes || !DMHomeAwayOnce(CACurrentMediaTime(), &gHomeAwayPressAt)) return;
    DMHomeAwayRun([NSString stringWithFormat:@"a Home press (SpringBoard's answer %d%@)", handled, coveredBefore ? @", over the Cover Sheet or Control Center" : @""], DMHomeIsOurs(), DMHomeFromKeys(), coveredBefore);
}
// iPadOS's App Switcher closes to the Home Screen by a tap beside its cards too (-[SBFluidSwitcherViewController _handleDismissTapGesture:], the
// event SBTapOutsideToDismissSwitcherModifierEvent: Home, read on 15.6.1): with the windows' own cards there (WindowCards.h), that is a Home from
// the windows as Stage Manager's is (its Home rule sees that one as a Home from the App Switcher). Only for iPadOS's main App Switcher (Slide
// Over's floating one closes the same way and is no Home); a card's tap is didSelectContainer:'s (DMCardTakes).
static void (*o_HomeAwayDismissTap)(id, SEL, id);
static void DMHomeAwayDismissTap(id self, SEL _cmd, id recognizer) {
    BOOL main = gHomeMinimizes && !DMSMEngine() && self == DMMainSwitcherContent() && DMMainSwitcherVisible();
    o_HomeAwayDismissTap(self, _cmd, recognizer);
    if (main) DMHomeAwayRun(@"a tap beside the App Switcher's cards", DMHomeIsOurs(), NO, NO);
}
static void DMHomeAwayHookBarClick(void);   // (below)
__attribute__((noinline)) static void DMHomeAwayHookDismissTap(void) {   // (once, when Home Minimizes Windows is first on; the exact type only)
    static BOOL done = NO;
    if (done) return;
    done = YES;
    DMHomeAwayHookBarClick();
    Class c = objc_getClass("SBFluidSwitcherViewController");
    SEL s = NSSelectorFromString(@"_handleDismissTapGesture:");
    Method m = c ? class_getInstanceMethod(c, s) : NULL;
    if (!m || ![DMSMSigOfMethod(m) isEqualToString:DMSMExpect(@encode(void), @encode(id), NULL)]) { DMLog(@"[homeaway] the App Switcher's tap beside its cards is not as expected here: it minimizes nothing"); return; }
    MSHookMessageEx(c, s, (IMP)DMHomeAwayDismissTap, (IMP *)&o_HomeAwayDismissTap);
}
// A click on iPadOS's own home bar, under a full-screen app or window (-[SBFluidSwitcherGestureManager homeGrabberViewDidReceiveClick:], 15 to 18): Home by
// SpringBoard's switcher, with no gesture's lift and no button's press, so Home Minimizes Windows did not hear it and the engines' windows stayed (seen with
// Adapt to Trackpad & Mouse off; on, a click comes from a pointer, so they stay by design). The bar under the Dock (1.9.3) is heard as a press: both do the
// same now. Slide Over's small bar puts Slide Over away and is no Home.
static void (*o_HomeAwayBarClick)(id, SEL, id);
static void DMHomeAwayBarClick(id self, SEL _cmd, id bar) {
    UIView *v = gHomeMinimizes && [bar isKindOfClass:[UIView class]] ? bar : nil;
    UIScreen *s = v.window.windowScene.screen ?: v.window.screen;
    BOOL home = v.window && s == [UIScreen mainScreen] && v.bounds.size.width >= s.bounds.size.width * 0.9;
    o_HomeAwayBarClick(self, _cmd, bar);
    if (home) DMHomeAwayRun(@"a click on iPadOS's home bar", DMHomeIsOurs(), NO, NO);
}
__attribute__((noinline)) static void DMHomeAwayHookBarClick(void) {   // (once, when Home Minimizes Windows is first on; the exact type only)
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class c = objc_getClass("SBFluidSwitcherGestureManager");
    SEL s = NSSelectorFromString(@"homeGrabberViewDidReceiveClick:");
    Method m = c ? class_getInstanceMethod(c, s) : NULL;
    if (!m || ![DMSMSigOfMethod(m) isEqualToString:DMSMExpect(@encode(void), @encode(id), NULL)]) { DMLog(@"[homeaway] a click on iPadOS's home bar is not as expected here: it minimizes nothing"); return; }
    MSHookMessageEx(c, s, (IMP)DMHomeAwayBarClick, (IMP *)&o_HomeAwayBarClick);
}
// Cmd-H: SpringBoard's Home shortcut marked while it runs and when it is done (DMHomeFromKeys: its Home stays SpringBoard's own, as before).
static void (*o_HomeAwayKeysHome)(id, SEL, id);
static void DMHomeAwayKeysHome(id self, SEL _cmd, id sender) {
#if MSBD_EXT15
    if (DM_EXT15 && MSBExt15KeyHide()) return;   // (typed in a window on the iPadOS 15 TV desktop: that window hides, as on a Mac; the iPad stays as it is)
#endif
    gDMKeysHomeAt = CACurrentMediaTime();
    gDMKeysHomeDepth++;
    o_HomeAwayKeysHome(self, _cmd, sender);
    gDMKeysHomeDepth--;
    gDMKeysHomeAt = CACurrentMediaTime();
}
__attribute__((noinline)) static void DMHomeAwayHookKeys(void) {   // (once, when Home Minimizes Windows is first on; the exact type only)
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class c = objc_getClass("SpringBoard");
    SEL s = NSSelectorFromString(@"_handleGotoHomeScreenShortcut:");
    Method m = c ? class_getInstanceMethod(c, s) : NULL;
    if (!m || ![DMSMSigOfMethod(m) isEqualToString:DMSMExpect(@encode(void), @encode(id), NULL)]) { DMLog(@"[homeaway] SpringBoard's Home shortcut (Cmd-H) is not as expected here: its Home is read as the Home button's"); return; }
    MSHookMessageEx(c, s, (IMP)DMHomeAwayKeysHome, (IMP *)&o_HomeAwayKeysHome);
}
// Any other Home shortcut of SpringBoard's -- Globe-H, if it has an action of its own (not found yet: 15.6.1's Globe-Up has its own,
// _handleOpenAppSwitcherShortcut:, plans/v1.4-integration.md) --: once SpringBoard is up, its key commands for H (-[SpringBoard keyCommands])
// are read, and each action other than Cmd-H's is marked the same way, on its exact type only (the debug log lists what was found).
enum { kDMHomeKeysMax = 4 };
static SEL gDMHomeKeysSel[kDMHomeKeysMax];
static void (*gDMHomeKeysOrig[kDMHomeKeysMax])(id, SEL, id);
static int gDMHomeKeysCount = 0;
static void DMHomeAwayKeysOther(id self, SEL _cmd, id sender) {
    void (*orig)(id, SEL, id) = NULL;
    for (int i = 0; i < gDMHomeKeysCount; i++) if (sel_isEqual(gDMHomeKeysSel[i], _cmd)) orig = gDMHomeKeysOrig[i];
    gDMKeysHomeAt = CACurrentMediaTime();
    gDMKeysHomeDepth++;
    if (orig) orig(self, _cmd, sender);
    gDMKeysHomeDepth--;
    gDMKeysHomeAt = CACurrentMediaTime();
}
__attribute__((noinline)) static void DMHomeAwayScanKeys(void) {   // (once, with SpringBoard up and Home Minimizes Windows on: DMTickBody)
    static BOOL done = NO;
    if (done || !gHomeMinimizes) return;
    done = YES;
    UIApplication *sb = [UIApplication sharedApplication];
    Class k = sb ? object_getClass(sb) : Nil;
    NSArray *cmds = [sb respondsToSelector:@selector(keyCommands)] ? [sb keyCommands] : nil;
    NSMutableString *seen = [NSMutableString string];
    for (UIKeyCommand *c in cmds) {
        if (![c isKindOfClass:[UIKeyCommand class]] || ![[c.input lowercaseString] isEqualToString:@"h"] || !c.action) continue;
        [seen appendFormat:@" %@ (mod 0x%lx)", NSStringFromSelector(c.action), (long)c.modifierFlags];
        if (sel_isEqual(c.action, NSSelectorFromString(@"_handleGotoHomeScreenShortcut:")) || gDMHomeKeysCount >= kDMHomeKeysMax) continue;
        BOOL known = NO;
        for (int i = 0; i < gDMHomeKeysCount; i++) if (sel_isEqual(gDMHomeKeysSel[i], c.action)) known = YES;
        Method m = known || !k ? NULL : class_getInstanceMethod(k, c.action);
        if (!m || ![DMSMSigOfMethod(m) isEqualToString:DMSMExpect(@encode(void), @encode(id), NULL)]) continue;
        gDMHomeKeysSel[gDMHomeKeysCount] = c.action;
        MSHookMessageEx(k, c.action, (IMP)DMHomeAwayKeysOther, (IMP *)&gDMHomeKeysOrig[gDMHomeKeysCount]);
        gDMHomeKeysCount++;
    }
    DMLog([NSString stringWithFormat:@"[homeaway] SpringBoard's key commands for H:%@ -- %d other action(s) marked as the keyboard's", seen.length ? seen : @" none", gDMHomeKeysCount]);
}
// ==== the trampolines the rest of MacStatusBarCore calls (MSBDWindowCore.h) ============================================================
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMApplyHalfQuarterSwap(UIView *half, NSString *halfSlot, UIView *quarter, NSString *quarterSlot) { DMApplyHalfQuarterSwap(half, halfSlot, quarter, quarterSlot); }
#endif
#if DEBUG
MSBD_INTERNAL BOOL MSBDWin_DMHalfQuarterPlan(UIView **halfStage, NSString **halfSlot, NSArray<UIView *> **quarterStages, NSArray<NSString *> **quarterSlots) { return DMHalfQuarterPlan(halfStage, halfSlot, quarterStages, quarterSlots); }
#endif
MSBD_INTERNAL BOOL MSBDWin_DMHomeAdaptMinimizes(int *pointer) { return DMHomeAdaptMinimizes(pointer); }
MSBD_INTERNAL void MSBDWin_DMHomeAwayHookDismissTap(void) { DMHomeAwayHookDismissTap(); }
MSBD_INTERNAL void MSBDWin_DMHomeAwayHookKeys(void) { DMHomeAwayHookKeys(); }
MSBD_INTERNAL void MSBDWin_DMHomeAwayLift(void) { DMHomeAwayLift(); }
MSBD_INTERNAL void MSBDWin_DMHomeAwayPress(BOOL handled, BOOL coveredBefore) { DMHomeAwayPress(handled, coveredBefore); }
MSBD_INTERNAL BOOL MSBDWin_DMHomeAwayPressCovered(void) { return DMHomeAwayPressCovered(); }
MSBD_INTERNAL void MSBDWin_DMHomeAwayScanKeys(void) { DMHomeAwayScanKeys(); }
MSBD_INTERNAL BOOL MSBDWin_DMHomeFromKeys(void) { return DMHomeFromKeys(); }
MSBD_INTERNAL BOOL MSBDWin_DMHomeIsOurs(void) { return DMHomeIsOurs(); }
MSBD_INTERNAL void MSBDWin_DMMinimize(void) { DMMinimize(); }
MSBD_INTERNAL void MSBDWin_DMMinimizeAllForHome(void) { DMMinimizeAllForHome(); }
MSBD_INTERNAL NSUInteger MSBDWin_DMMinimizeAllWindowsOn(UIScreen *screen) { return DMMinimizeAllWindowsOn(screen); }
MSBD_INTERNAL DMRow *MSBDWin_DMMinimizeAllRowFor(UIView *barItem) { return DMMinimizeAllRowFor(barItem); }
MSBD_INTERNAL void MSBDWin_DMMinimizeNativeWindowsForHome(void) { DMMinimizeNativeWindowsForHome(); }
#if DEBUG
MSBD_INTERNAL NSUInteger MSBDWin_DMNativeUnpinnedVisibleWindowCount(void) { return DMNativeUnpinnedVisibleWindowCount(); }
MSBD_INTERNAL NSUInteger MSBDWin_DMUnpinnedVisibleWindowCount(void) { return DMUnpinnedVisibleWindowCount(); }
#endif
MSBD_INTERNAL void MSBDWin_DMOwnHome(void (^home)(void)) { DMOwnHome(home); }
MSBD_INTERNAL void MSBDWin_DMPromptBeforeLaunch(NSString *newBundle, NSString *leftBundle, NSString *rightBundle, void (^launch)(CGRect frame)) { DMPromptBeforeLaunch(newBundle, leftBundle, rightBundle, launch); }
MSBD_INTERNAL void MSBDWin_DMPromptForSide(UIView *stage, NSString *newBundle, NSString *leftBundle, NSString *rightBundle) { DMPromptForSide(stage, newBundle, leftBundle, rightBundle); }
MSBD_INTERNAL void MSBDWin_DMPromptForSideApply(UIView *stage, NSString *newBundle, NSString *leftBundle, NSString *rightBundle, void (^apply)(NSString *side)) { DMPromptForSideApply(stage, newBundle, leftBundle, rightBundle, apply); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDWin_DMSMHalfQuarterPlan(NSString **halfB, NSString **halfSlot, NSArray<NSString *> **quarterBs, NSArray<NSString *> **quarterSlots) { return DMSMHalfQuarterPlan(halfB, halfSlot, quarterBs, quarterSlots); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMSwapHalfWithQuarter(void) { DMSwapHalfWithQuarter(); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMSwapWindows(BOOL horizontal) { DMSwapWindows(horizontal); }
#endif
MSBD_INTERNAL BOOL MSBDWin_DMSwitcherVisible(void) { return DMSwitcherVisible(); }
MSBD_INTERNAL void MSBDWin_DMSyncWindowsForLibrary(void) { DMSyncWindowsForLibrary(); }
MSBD_INTERNAL void MSBDWin_DMWatchSwitcher(void) { DMWatchSwitcher(); }
MSBD_INTERNAL __typeof__(gDMWatcherStarted) *MSBDWin_gDMWatcherStarted_ref(void) { return &gDMWatcherStarted; }
MSBD_INTERNAL __typeof__(gHomeAdapt) *MSBDWin_gHomeAdapt_ref(void) { return &gHomeAdapt; }
MSBD_INTERNAL __typeof__(gHomeMinimizes) *MSBDWin_gHomeMinimizes_ref(void) { return &gHomeMinimizes; }
MSBD_INTERNAL __typeof__(gWindowsUnderCover) *MSBDWin_gWindowsUnderCover_ref(void) { return &gWindowsUnderCover; }
