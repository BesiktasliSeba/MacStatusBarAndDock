// MSBDAppMenusHost.x -- the menu bar module (M04), one of its unit files: the Finder, Edit, Go, SSH, VPN and app menus, the AppMenus and EditMenuRoom
// sections, the scene-action sender. Moved out of MSBDMenuBar.x unchanged in 1.8.9.8 (behaviour as in 1.8.9.7); what the module's files share is in
// MSBDMenuBarInternal.h.
#define MSBD_MENU_BAR_TU 1
#ifndef DM_LOCK_BYPASS
#define DM_LOCK_BYPASS 0
#endif
#import <UIKit/UIKit.h>
#import <UIKit/UIGestureRecognizerSubclass.h>
#import <QuartzCore/QuartzCore.h>
#import <CoreGraphics/CoreGraphics.h>
#import <CoreText/CoreText.h>
#import <NetworkExtension/NetworkExtension.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <dlfcn.h>
#include <notify.h>
#include <ptrauth.h>
#include <pthread.h>
#include <spawn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <unistd.h>
#include <stdatomic.h>
#include <os/lock.h>
#include <sys/time.h>
#include <sys/sysctl.h>
#include <sys/utsname.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <mach/mach.h>
#include <mach/mach_time.h>
#include <mach-o/dyld.h>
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
#define MSBD_MEM_MODEL_NO_IMPL 1
#import "MSBDCoreInternal.h"
#import "MSBDCrashReporter.h"
#define MSBD_CORE_MONOLITH_TU 1
#import "MSBDNativeWindowFinder.h"
#undef MSBD_CORE_MONOLITH_TU
#define MSBD_DMFINDERWINDOW_DECLARED 1
#define MSBD_DMQUICKLOOK_DECLARED 1
#define MSBD_DMFINDERITEM_DECLARED 1
#import "MSBDSystemMenus.h"
#define MSBD_DMWIFIHEADERROW_DECLARED 1
#define MSBD_DMROWSHOST_DECLARED 1
#import "MSBDDesktopNotes.h"
#import "MSBDSystemUtilities.h"
#import "MSBDMacSwitcher.h"
#import "MSBDDisplayRegistry.h"
#import "MSBDDebugTriggers.h"
#import "MSBDInputRouter.h"
#import "MSBDPublishedExports.h"
#include "BarUnlock.h"
#include "OverlayClose.h"
#include "TouchReplay.h"
#include "StartupAssertion.h"
#include "TitleBarRule.h"
#include "WindowMinSize.h"
#include "SMWindowKey.h"
#include "../common/ArchiveRule.h"   // (MSBD_ARCHIVES_SHIPPED)
#include "../common/HiddenApps.h"   // (D54: the hidden apps, one rule)
#include "../common/CrossPartAPI.h"
#include "../common/ShownWords.h"   // (our names as shown, apart from the keys)
#import "../common/AppBridgeRoute.h" // (scene-action transport to active client scenes and action responses)
#include "../common/VersionGate.h"
#include "../common/WelcomeRule.h"
#include "../common/CrashGuard.h"
#include "../common/CrashStep.h"
#include "../common/EngineBuilds.h"
#include "../common/MacPointerActive.h"
#include "../common/MacPointerStatus.h"
#include "../common/MacResizeCursor.h"
#include "../common/PointerAnim.h"
#include "../common/WebAppsRule.h"   // (1.9.0 WA5: MSBD_WEBAPPS_SHIPPED for File > Add to Dock...)
#include "../common/StageManagerAvailable.h"
#include "../common/SettingsRoot.h"
#include "../common/AlertQueue.h"
#include "../common/CCController.h"
#include "../common/Hypervisor.h"
#include "../common/ReduceMotion.h"
#include "../common/MenuFeel.h"   // (a menu opens at once, a picked row blinks -- plain C, tools/test-menufeel.sh)
#include "../common/ShotMode.h"
#include "../common/OtherTweaks.h"
#include "../common/UpdateCheck.h"
#include "../common/VPNRespring.h"
#include "../common/GuidedAccess.h"
#include "../common/AXText.h"
#include "../common/FocusLock.h"
#include "../common/MenuKeys.h"
#include "../common/BarBackground.h"
#include "../common/DesktopCheck.h"
#include "../common/Relaunch.h"
#include "../common/SSHSwitch.h"
#include "../common/BatteryInside.h"
#include "../common/BatteryMenu.h"
#include "../common/SleepGuard.h"
#include "../common/FinderFolders.h"
#include "../common/HomeFolderRule.h"
#include "../common/BatteryHealthLink.h"
#include "../common/ScrollTurn.h"
#include "../common/NativeTurn.h"
#include "../common/SmoothDrag.h"
#include "../common/DisplayPrefs.h"
#include "../common/MenuBarHeight.h"
#include "../common/MenuBarSize.h"
#include "../common/BarEnds.h"
#include "../common/DotsNotch.h"
#include "../common/MacCardLook.h"
#include "../common/AppMenuRules.h"
#include "../common/PixelGrid.h"
#include "../common/BarFront.h"
#include "../common/DisplayInUse.h"
#include "../common/WindowSize.h"
#include "../common/AppWindowSize.h"
#include "../common/WindowOrder.h"
#include "../common/DockSide.h"
#include "../common/DockAutoHide.h"
#include "../common/TapRule.h"
#include "../common/EditMenuRule.h"
#include "../common/EditMenuRoom.h"
#include "../common/MenuStrip.h"
#include "../common/BarAutoHide.h"
#include "../common/MenuArrow.h"
#include "../common/BarReveal.h"
#include "../common/KeyboardPillRule.h"
#include "../common/Diag.h"
#pragma clang diagnostic pop
#import "MSBDMenuBarCore.h"
#import "MSBDMenuBar.h"
#import "MSBDMenuBarInternal.h"
// ---- Intra-module forward declarations ----
static void DMOpenNativeWindowMenu(UIButton *btn);
static void DMOpenApp(NSString *bundleID);
static void DMVPNDisconnect(NEVPNManager *m);
static BOOL DMWindowedLaunch(NSString *bundleID);
__attribute__((visibility("hidden"))) void MSBDLaunchNameNoteWindowLaunch(NSString *bundleID);   // (291c, MSBDLegacyEngines.x: the bar names a new window's app from its launch on)
static BOOL DMHasHomeIcon(NSString *bundleID);
static BOOL DMWindowedLaunchEligible(NSString *bundleID);
__attribute__((visibility("hidden"))) BOOL MSBDWebAppEngineBlocksOpen(NSString *bundleID);   // (372d: MSBDWebAppDock.m)
static void DMLaunchIntoTile(NSString *bundleID, CGRect frame);
static void DMMinimizeActiveApp(void);
__attribute__((visibility("hidden"))) SBApplication *MSBDQuitAppInUse(SBApplication *front);   // (MSBDForceQuit.x: in Split View the app with the keyboard)
static BOOL DMBridgeSceneOK(id scene, NSString *bundleID);   // defined below
static id DMBridgeScene(NSString *bundleID);   // defined below
static BOOL DMBridgeSend(NSString *bundleID, unsigned long channel, uint64_t word, NSData *data, dispatch_queue_t queue, void (^answer)(NSArray<NSNumber *> *reports, NSData *answerData));   // defined below
static BOOL DMBridgeSendTo(id scene, NSString *bundleID, unsigned long channel, uint64_t word, NSData *data, dispatch_queue_t queue, void (^answer)(NSArray<NSNumber *> *reports, NSData *answerData));   // defined below
// ===== Finder + Edit menus ====================================================
#import <mach/mach_time.h>

static BOOL DMAppInstalled(NSString *bundleID) {
    id proxy = DMProxyForBundle(bundleID);
    return proxy && [DMBoolStr(proxy, @"isInstalled") isEqualToString:@"Y"] && [DMCall(proxy, @"localizedName") length] > 0;
}

// With "Open Apps as Windows" on, an app opened from anywhere opens as a window: an existing window is shown, otherwise a new one opens in the standard
// place. Returns NO when the normal full-screen launch should happen. `gWindowLaunchUntil` keeps the launch we start from being caught again by the
// launch hooks (Aerial's and MilkyWay's own launch code go through them too).
static NSMutableDictionary<NSString *, NSNumber *> *gWindowLaunchUntil = nil;
static BOOL DMHasHomeIcon(NSString *bundleID) {
    id ic = DMCall(objc_getClass("SBIconController"), @"sharedInstance");
    id model = DMCall(DMCall(ic, @"iconManager"), @"iconModel");
    SEL sel = NSSelectorFromString(@"applicationIconForBundleIdentifier:");
    return [model respondsToSelector:sel] && ((id (*)(id, SEL, id))objc_msgSend)(model, sel, bundleID) != nil;
}
static void DMLaunchIntoTile(NSString *bundleID, CGRect frame) {   // (the side question was answered before the launch)
    if (!gWindowLaunchUntil) gWindowLaunchUntil = [NSMutableDictionary dictionary];
    gWindowLaunchUntil[bundleID] = @(CACurrentMediaTime() + 4.0);
    MSBDLaunchNameNoteWindowLaunch(bundleID);   // (291c: the bar names it from now, not once its window is up -- common/LaunchName.h)
    if (CGRectIsNull(frame)) frame = DMNewWindowFrame();
    // (each engine's own launch into a window, at the tile's frame: the cascade then applies the choice when the window appears -- gPreSide --
    //  and the window opens where it goes: MilkyWay4's new window takes gPendingWindowFrame (DMEnlargeNewWindow), Zetsu's adopt the tile, DMPreSideTileFor)
    if (DMActiveEngine() == DMEngineMilkyWay) {
        DMLog([NSString stringWithFormat:@"[windowed] open %@ as a MilkyWay window, straight into its place %@", bundleID, NSStringFromCGRect(frame)]);
        gPendingWindowFrame = frame;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(4.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (CGRectEqualToRect(gPendingWindowFrame, frame)) gPendingWindowFrame = CGRectNull; });
        DMLaunchAsWindow(bundleID);
        return;
    }
    if (DMActiveEngine() == DMEngineZetsu) {
        DMLog([NSString stringWithFormat:@"[windowed] open %@ as a Zetsu window, straight into its place %@", bundleID, NSStringFromCGRect(frame)]);
        DMZetsuLaunch(bundleID);
        DMDismissLibraryForWindow(bundleID);
        return;
    }
    DMLog([NSString stringWithFormat:@"[windowed] open %@ as an Aerial window, straight into its place %@", bundleID, NSStringFromCGRect(frame)]);
    DMAerialTrigger(bundleID, frame);
    DMDismissLibraryForWindow(bundleID);
}
static BOOL DMWindowedLaunchEligible(NSString *bundleID) {   // would this launch open as a new window? (no side effects)
    if (!bundleID.length || gForceFullScreenLaunch || DMActiveEngine() == DMEngineNone || !DMWindowedLaunchOn()) return NO;
    if (DMAppNeedsFullScreen(bundleID)) return NO;   // a full-screen-only game: the normal full-screen launch
    if ([[DMFrontApp() bundleIdentifier] isEqualToString:bundleID]) return NO;   // already open full screen
    // Opened from inside an app that can only be full screen (the Camera's photo thumbnail opening Photos, a game's link): full screen too, as on
    // a stock iPad (2026-09-26, M1: Photos opened this way went straight into its photo view, then the window's size change made its split view
    // abort, three times, and Aerial's clean-up of that window took SpringBoard down with it).
    NSString *fromFS = [DMFrontApp() bundleIdentifier];
    if (fromFS.length && DMAppNeedsFullScreen(fromFS)) { DMLog([NSString stringWithFormat:@"[windowed] %@ opened from %@ (full screen only): full screen too", bundleID, fromFS]); return NO; }
    if ([bundleID isEqualToString:@"com.apple.springboard"] || !DMHasHomeIcon(bundleID)) return NO;   // only apps with an icon
    id lock = DMSBManager("SBLockScreenManager");
    if (DMLockUp(lock)) return NO;   // Camera from the lock screen etc.
    if (MSBDGuidedAccessActive()) return NO;   // (iPadOS's own way, which Guided Access refuses: a window of another app came up inside the session, 701)
    NSNumber *until = gWindowLaunchUntil[bundleID];
    if (until && CACurrentMediaTime() < until.doubleValue) return NO;   // the launch we started ourselves
    return YES;
}
static BOOL DMWindowedLaunch(NSString *bundleID) {
    if (!bundleID.length || gForceFullScreenLaunch || DMActiveEngine() == DMEngineNone) return NO;
    if (MSBDWebAppEngineBlocksOpen(bundleID)) return YES;   // (372d: refused, the alert shown; not opened full screen either)
    if (!gRestoringWindows) { DMNoteOpenedBeforeRestore(bundleID); DMPrewarmQuitClear(bundleID); }   // (not the restore's own launches)
    if (DMSurfaceWindowForApp(bundleID)) return YES;
    if (MSBDMemoryOpenIsHeld(bundleID)) return YES;   // (clicked again while its open waits for the end of its quit: that one opens it)
    if (gIconTapLaunch && DMBringFullScreenAppForward(bundleID)) return YES;   // (a Dock tap on the full-screen app in front, under the windows: over them)
    if (!DMWindowedLaunchEligible(bundleID)) return NO;
    if (!gWindowLaunchUntil) gWindowLaunchUntil = [NSMutableDictionary dictionary];
    gWindowLaunchUntil[bundleID] = @(CACurrentMediaTime() + 4.0);
    extern BOOL DMAerialWarmStartIfNeeded(NSString *bundleID);
    extern BOOL DMAerialNeedsWarmStartFlag(NSString *bundleID);
    {   // the third window: which side first, then the launch -- on every engine (DMThirdWindowSides)
        NSString *leftB = nil, *rightB = nil;
        if (!(DMActiveEngine() == DMEngineAerial && DMAerialNeedsWarmStartFlag(bundleID)) && DMThirdWindowSides(bundleID, &leftB, &rightB)) {
            NSString *b = [bundleID copy];
            DMPromptBeforeLaunch(b, leftB, rightB, ^(CGRect f) { DMLaunchIntoTile(b, f); });
            DMDismissLibraryForWindow(bundleID);
            return YES;
        }
    }
    if (DMActiveEngine() == DMEngineMilkyWay) { DMLog([NSString stringWithFormat:@"[windowed] open %@ as a MilkyWay window", bundleID]); MSBDLaunchNameNoteWindowLaunch(bundleID); DMLaunchAsWindow(bundleID); return YES; }
    if (DMActiveEngine() == DMEngineZetsu) {   // size, place and tiling are set when the window appears (DMZetsuAdopt)
        DMLog([NSString stringWithFormat:@"[windowed] open %@ as a Zetsu window", bundleID]);
        MSBDLaunchNameNoteWindowLaunch(bundleID);   // (291c: named from the request on: a cold start's window comes 1-2 s later)
        DMZetsuLaunch(bundleID);
        DMDismissLibraryForWindow(bundleID);
        return YES;
    }
    // (where we last had its window, else where a new window opens -- the app's own size, Window Size, or Fill: Aerial 3.0 opens at the frame asked,
    //  Aerial 5.x at its own remembered frame, corrected by DMCascadeStage to this same one. The place was never asked, so 3.0 opened at a new window's)
    CGRect target = DMAerialOpeningFor(bundleID, DMLayoutFrame(@"fill"));
    if (CGRectIsNull(target)) { [gWindowLaunchUntil removeObjectForKey:bundleID]; return NO; }
    MSBDLaunchNameNoteWindowLaunch(bundleID);   // (291c: also for the warm start's full-screen first step: it is the app opened)
    if (DMAerialWarmStartIfNeeded(bundleID)) { DMDismissLibraryForWindow(bundleID); return YES; }
    DMLog([NSString stringWithFormat:@"[windowed] open %@ as an Aerial window", bundleID]);
    DMAerialTrigger(bundleID, target);
    DMDismissLibraryForWindow(bundleID);
    return YES;
}
// Aerial 5.0, WhatsApp started straight into a window (M1, iOS 15): the window stays black. A cold windowed start brings up 7 of its scenes at
// once (its saved scene sessions are reconnected); WhatsApp draws into one the window does not show, and even full screen that window stays
// black. Started full screen it gets exactly one scene, and turning that into a window works. So for such an app, when it is not running, the
// known-good way is taken automatically: a still picture of the screen goes up (it hides the full-screen moment), the app opens full screen,
// once it is in front and has drawn it goes home and Aerial opens its window (the same steps as the status bar's green light), and the
// picture fades once the window's veil is gone. A running app (in the background) opens straight into its window as before. Aerial 5.0 only
// (the engine it was found and verified on). Kill switch /tmp/msb-a5-nowarmstart (debug builds).
// 1.8.7.1 (KT 13 Nov, M1 15.6.1 with Aerial 5.1): with Aerial 5.1 the detour only cost: WhatsApp opened from the Dock about 1.6 s late, the Home
// Screen moved as if the home bar were pulled (the way from full screen into the window, our own Home since 1.8.4 F3, showed around the picture),
// and the picture hid the Dock icon's bounce. Aerial 5.1 starts it straight into a window that draws: five cold starts with the detour off, each
// with 1 or 2 scenes and the content drawn in about 0.5 s, although SpringBoard keeps 137 saved WhatsApp scenes there. 5.0 is where the 7 scenes and
// the black window were seen (25 Sep, the scene veto already in), and no 5.0 is here to retest, so the detour stays for Aerial 5.0 and for a build
// we have not tested (its label unknown); every tested later build (5.1) opens it straight into its window, as every other app.
static BOOL DMAerialBuildNeedsWarmStart(void) {
    static int known = -1;
    if (known < 0) {
        NSString *uuid = DMAerialImageUUID();
        NSString *label = uuid ? MSBDEngineBuildLabel(@"Aerial", uuid) : nil;
        known = (!label || [label hasPrefix:@"5.0"]) ? 1 : 0;
        DMLog([NSString stringWithFormat:@"[windowed] Aerial build %@: WhatsApp's cold start %@", label ?: @"(not a tested build)", known ? @"full screen first, then the window" : @"straight into its window"]);
    }
    return known == 1;
}
static BOOL DMAerialNeedsWarmStart(NSString *bundleID) {
    if (!bundleID.length || DMActiveEngine() != DMEngineAerial || gAerialFlavor != 5 || DMTestFlag("/tmp/msb-a5-nowarmstart")) return NO;
    if (!DMAerialBuildNeedsWarmStart()) return NO;
    static NSSet<NSString *> *known;
    if (!known) known = [NSSet setWithObjects:@"net.whatsapp.WhatsApp", @"net.whatsapp.WhatsAppSMB", nil];
    if (![known containsObject:bundleID] || !DMAppSupportsMultipleScenes(bundleID) || DMAppNeedsFullScreen(bundleID)) return NO;
    if (DMStageForBundle(bundleID) || [DMLiveRunningBundleIDs() containsObject:bundleID]) return NO;   // a window already, or running: the direct way works
    return YES;
}
BOOL DMAerialNeedsWarmStartFlag(NSString *bundleID) { return DMAerialNeedsWarmStart(bundleID); }
BOOL DMAerialWarmStartIfNeeded(NSString *bundleID) {
    if (!DMAerialNeedsWarmStart(bundleID)) return NO;
    static NSMutableSet<NSString *> *busy;
    if (!busy) busy = [NSMutableSet set];
    if ([busy containsObject:bundleID]) return YES;   // (a second tap while it runs)
    [busy addObject:bundleID];
    if (!gWindowLaunchUntil) gWindowLaunchUntil = [NSMutableDictionary dictionary];
    gWindowLaunchUntil[bundleID] = @(CACurrentMediaTime() + 8.0);   // (our own full-screen launch is not turned into a window launch again)
    CFTimeInterval began = CACurrentMediaTime();
    NSString *before = [DMFrontApp() bundleIdentifier];   // a full-screen app it was opened over comes back behind the window (else the Home Screen)
    DMLog([NSString stringWithFormat:@"[windowed] %@: cold start of an app that stays black when started in a window -- full screen first (behind a picture of the screen), then into a window", bundleID]);
    DMCoverShowFor(9.0);
    DMOpenFullScreen(bundleID);
    void (^finish)(NSString *) = ^(NSString *why) {
        [busy removeObject:bundleID];
        [gWindowLaunchUntil removeObjectForKey:bundleID];
        DMLog([NSString stringWithFormat:@"[windowed] %@: %@ (%.2f s after the tap)", bundleID, why, CACurrentMediaTime() - began]);
        DMCoverFadeOut(0.0);
    };
    // as soon as it is in front and has drawn its first frame (FrontBoard's content state, checked every display frame): into the window
    extern void DMWhenAppDrawn(NSString *bundleID, BOOL needFront, double timeout, void (^done)(BOOL ready));
    DMWhenAppDrawn(bundleID, YES, 5.0, ^(BOOL drawn) {
        if (![[DMFrontApp() bundleIdentifier] isEqualToString:bundleID]) { finish(@"not in front after 5 s: left as it is"); return; }
        CGRect target = gLastWindowFrames[bundleID] ? gLastWindowFrames[bundleID].CGRectValue : DMOpeningWindowFrameFor(bundleID);   // (the app's own size, Window Size, or Fill)
        DMLog([NSString stringWithFormat:@"[windowed] %@: in front and %@ after %.2f s; now into a window at %@", bundleID, drawn ? @"drawn" : @"(timed out waiting for its first frame)", CACurrentMediaTime() - began, NSStringFromCGRect(target)]);
        void (^open)(void) = ^{
            DMAerialTrigger(bundleID, target);
            // the window sits above the picture (Aerial's layer is over the status bar window) with its own veil until the app has drawn in
            // it, so the picture can fade as soon as the window exists
            DMWaitFor(^BOOL{ return DMStageForBundle(bundleID) != nil; }, 60, ^(BOOL shown) { finish(shown ? @"window open, picture fades" : @"no window after 3 s, picture fades anyway"); });
        };
        SEL goHome = NSSelectorFromString(@"_returnToHomeScreenWithCompletion:");
        UIApplication *ui = [UIApplication sharedApplication];
        if (before.length && ![before isEqualToString:bundleID]) DMOpenFullScreen(before);
        else if (![ui respondsToSelector:goHome]) { open(); return; }
        else DMOwnHome(^{ ((void (*)(id, SEL, id))objc_msgSend)(ui, goHome, ^{}); });   // (our own Home on the way into the window, as DMWindowLayout's)
        CFTimeInterval homeAt = CACurrentMediaTime();
        DMWaitFor(^BOOL{ return (![[DMFrontApp() bundleIdentifier] isEqualToString:bundleID] && CACurrentMediaTime() - homeAt >= 0.1) || CACurrentMediaTime() - homeAt > 1.2; }, 30, ^(BOOL ok) { open(); });
    });
    return YES;
}
// Debug: per display frame, the on-screen (presentation) frame of the big views inside the Control Center window
@interface DMCCRecorder : NSObject
@property (nonatomic, strong) CADisplayLink *link;
@property (nonatomic) CFTimeInterval start, until;
@property (nonatomic, strong) NSMutableDictionary *last;
@end
@implementation DMCCRecorder
- (void)walk:(UIView *)v depth:(int)d path:(NSString *)path now:(CFTimeInterval)now {
    CALayer *pl = v.layer.presentationLayer ?: v.layer;
    NSString *me = [path stringByAppendingFormat:@"/%@", NSStringFromClass([v class])];
    if (pl.bounds.size.width > 150.0 && pl.bounds.size.height > 40.0 && d > 0 && d < 8) {
        NSString *state = [NSString stringWithFormat:@"%@ frame %@ alpha %.2f", me, NSStringFromCGRect(pl.frame), pl.opacity];
        NSString *key = [NSString stringWithFormat:@"%p", v];
        if (![self.last[key] isEqualToString:state]) { self.last[key] = state; DMLog([NSString stringWithFormat:@"[ccrec %4.0f ms] d%d %@", (now - self.start) * 1000.0, d, state]); }
    }
    if (d < 8) for (UIView *c in v.subviews) [self walk:c depth:d + 1 path:me now:now];
}
- (void)tick:(CADisplayLink *)l {
    CFTimeInterval now = CACurrentMediaTime();
    if (now > self.until) { [l invalidate]; DMLog(@"[ccrec] done"); return; }
    for (UIWindow *w in DMAllWindows())
        if ([NSStringFromClass([w class]) isEqualToString:@"SBControlCenterWindow"] && !w.hidden) [self walk:w depth:0 path:@"" now:now];
}
@end
static DMCCRecorder *gCCRecorder;
@interface DMGapWatcher : NSObject
@property (nonatomic, strong) CADisplayLink *link;
@property (nonatomic) CFTimeInterval last, until, start;
@property (nonatomic) int frames, slow;
@end
@implementation DMGapWatcher
- (void)tick:(CADisplayLink *)l {
    CFTimeInterval now = l.timestamp;
    if (self.last > 0) {
        double dt = (now - self.last) * 1000.0;
        self.frames++;
        if (dt > 18.0) { self.slow++; DMLog([NSString stringWithFormat:@"[gap] %6.0f ms into the run: frame took %.1f ms", (now - self.start) * 1000.0, dt]); }
    }
    self.last = now;
    if (CACurrentMediaTime() > self.until) { [l invalidate]; DMLog([NSString stringWithFormat:@"[gap] done: %d frames, %d slow (over 18 ms)", self.frames, self.slow]); }
}
@end
static DMGapWatcher *gGapWatcher;
static void DMWatchFrameGaps(double seconds) {
    gGapWatcher = [DMGapWatcher new];
    gGapWatcher.start = CACurrentMediaTime(); gGapWatcher.until = gGapWatcher.start + seconds;
    gGapWatcher.link = [CADisplayLink displayLinkWithTarget:gGapWatcher selector:@selector(tick:)];
    [gGapWatcher.link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    DMLog(@"[gap] start");
}
static void DMDumpViewTree(UIView *v, int depth) {   // debug aid
    DMLog([NSString stringWithFormat:@"[atree] %*s%@ frame %@ bounds %@ transform %@ alpha %.2f hidden %d bg %@ opaque %d clips %d id %@ %p", depth * 2, "", NSStringFromClass([v class]), NSStringFromCGRect(v.frame), NSStringFromCGRect(v.bounds), NSStringFromCGAffineTransform(v.transform), v.alpha, v.hidden, v.backgroundColor, v.opaque, v.clipsToBounds, v.accessibilityIdentifier, v]);
    if (depth < 11) for (UIView *c in v.subviews) DMDumpViewTree(c, depth + 1);
}
// Debug: every big, light-coloured view in every window right now (who draws the white during a launch?).
static void DMWhiteHunt(UIView *v, UIWindow *w, int depth) {
    CGFloat r = 0, g = 0, b = 0, a = 0;
    UIColor *bg = v.backgroundColor;
    BOOL light = bg && [bg getRed:&r green:&g blue:&b alpha:&a] && a > 0.3 && (r + g + b) / 3.0 > 0.8;
    if (!light && v.layer.backgroundColor) { UIColor *lc = [UIColor colorWithCGColor:v.layer.backgroundColor]; light = [lc getRed:&r green:&g blue:&b alpha:&a] && a > 0.3 && (r + g + b) / 3.0 > 0.8; }
    CGSize s = v.bounds.size;
    if (light && s.width * s.height > 40000.0 && !v.hidden && v.alpha > 0.05)
        DMLog([NSString stringWithFormat:@"[white] window %@ (level %.0f alpha %.2f) > %@ frame %@ alpha %.2f depth %d", NSStringFromClass([w class]), w.windowLevel, w.alpha, NSStringFromClass([v class]), NSStringFromCGRect(v.frame), v.alpha, depth]);
    if (depth < 9) for (UIView *c in v.subviews) DMWhiteHunt(c, w, depth + 1);
}
static void DMWhiteHuntAll(NSString *tag) {
    DMLog([NSString stringWithFormat:@"[white] ---- %@", tag]);
    for (UIWindow *w in DMAllWindows()) if (!w.hidden && w.alpha > 0.02) DMWhiteHunt(w, w, 0);
}
static void DMFindByClass(UIView *v, NSString *keyword, int depth, UIWindow *w) {
    NSString *cn = NSStringFromClass([v class]);
    if ([cn rangeOfString:keyword options:NSCaseInsensitiveSearch].location != NSNotFound)
        DMLog([NSString stringWithFormat:@"[class] window %@ (level %.0f) > %@ frame %@ hidden %d alpha %.2f", NSStringFromClass([w class]), w.windowLevel, cn, NSStringFromCGRect(v.frame), v.hidden, v.alpha]);
    if (depth < 10) for (UIView *c in v.subviews) DMFindByClass(c, keyword, depth + 1, w);
}
static void DMPointHunt(UIView *v, UIWindow *w, CGPoint pt, NSString *chain) {
    NSString *cn = NSStringFromClass([v class]);
    NSString *here = [chain stringByAppendingFormat:@"/%@", cn];
    CGRect fr = [v convertRect:v.bounds toCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
    if (!v.hidden && v.alpha > 0.02 && fr.size.width < 140.0 && fr.size.height < 60.0 && fr.size.width > 3.0 && CGRectContainsPoint(CGRectInset(fr, -25, -25), pt))
        DMLog([NSString stringWithFormat:@"[point] %@ lvl %.0f %@ screen-frame %@ alpha %.2f", NSStringFromClass([w class]), w.windowLevel, here.length > 220 ? [here substringFromIndex:here.length - 220] : here, NSStringFromCGRect(fr), v.alpha]);
    for (UIView *c in v.subviews) DMPointHunt(c, w, pt, here);
}
static UIView *DMFindIconView(UIView *v, NSString *bundleID) {   // the Home Screen / Dock icon view of an app (debug aid)
    if ([v isKindOfClass:objc_getClass("SBIconView")]) {
        NSString *vb = nil; @try { vb = [[v valueForKey:@"icon"] valueForKey:@"applicationBundleID"]; } @catch (id e) {}
        if ([vb isEqualToString:bundleID]) return v;
    }
    for (UIView *s in v.subviews) { UIView *f = DMFindIconView(s, bundleID); if (f) return f; }
    return nil;
}
// An open kept until its app's quit is over. One chosen in a menu on the iPadOS 15 TV still belongs there: MSBExt15AfterTVMenuOpen goes by the time of the
// click, and asked before the quit is over it would take the app that ends to the TV.
MSBD_INTERNAL dispatch_block_t MSBDOpenLater(dispatch_block_t open) {
#if MSBD_EXT15
    if (DM_EXT15 && MSBExt15TVMenuChosen()) return ^{ MSBExt15TVMenuChoose(); open(); };
#endif
    return open;
}
static void DMOpenApp(NSString *bundleID) {
    if (bundleID.length && MSBDWebAppEngineBlocksOpen(bundleID)) return;   // (372: refuse before stepping back native windows or clearing quit set)
    // (Finder, a menu: the app was quit a moment ago and its process still ends -- kept as an icon's tap is, and done once that is over. SpringBoard
    //  would bring the process forward that is ending, and nothing opens once it is gone)
    if ([NSThread isMainThread] && MSBDMemoryHoldLaunch(bundleID, MSBDOpenLater(^{ DMOpenApp(bundleID); }))) return;
#if MSBD_EXT15
    if (DM_EXT15 && [NSThread isMainThread]) MSBExt15AfterTVMenuOpen(bundleID);   // (an app opened from a menu on the iPadOS 15 TV desktop goes to the TV once it is up)
#endif
    DMNativeStepBackForOpen(bundleID);   // (the app comes forward, as on a Mac: also when it is the one already in front behind Finder)
    DMPrewarmQuitClear(bundleID);   // (the user is opening it: off the quit set)
    if ([NSThread isMainThread] ? DMWindowedLaunch(bundleID) : NO) return;
    // Its Zetsu window is still being built (asked < 4 s ago, or waiting for its closed window to go; not on screen yet): opening it the normal way
    // now ran it full screen AND in the new window at once (iPad 2, Settings opened twice right after a respring). The window on its way is the answer.
    if ([NSThread isMainThread] && DMActiveEngine() == DMEngineZetsu && DMZetsuWindowOnItsWay(bundleID) && !DMTestFlag("/tmp/msb-zetsu-nolaunchdedupe")) {
        DMLog([NSString stringWithFormat:@"[windowed] %@: opened again while its Zetsu window is still coming up: not opened full screen too", bundleID]);
        return;
    }
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ if (!DMWindowedLaunch(bundleID)) DMOpenApp(bundleID); });
        return;
    }
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        LSApplicationWorkspace *ws = [objc_getClass("LSApplicationWorkspace") defaultWorkspace];
        BOOL ok = [ws respondsToSelector:@selector(openApplicationWithBundleID:)] && [ws openApplicationWithBundleID:bundleID];
        DMLog([NSString stringWithFormat:@"[action] open app %@, ok=%d", bundleID, ok]);
    });
}
MSBD_INTERNAL void MSBDOpenApp(NSString *bundleID) { DMOpenApp(bundleID); }
#if MSBD_EXT15
void MSBExt15OpenWindowed(NSString *bundle) { if (bundle.length) DMOpenApp(bundle); }   // (the TV's Dock: a not-running app opens in a window first)
// (an app that opened one on the TV, or has moved there itself, leaves the iPad's screen: only while it is the full-screen app there)
void MSBExt15IPadHome(NSString *front) {
    UIApplication *ui = [UIApplication sharedApplication];
    SEL goHome = NSSelectorFromString(@"_returnToHomeScreenWithCompletion:");
    NSString *now = [DMFrontApp() bundleIdentifier];
    BOOL go = front.length && [now isEqualToString:front] && [ui respondsToSelector:goHome];
    DMLog([NSString stringWithFormat:@"[ext15] %@ went to the TV, or opened an app there: the iPad %@", front, go ? @"goes Home" : [NSString stringWithFormat:@"stays (%@ in front)", now ?: @"nothing"]]);
    if (go) DMOwnHome(^{ ((void (*)(id, SEL, id))objc_msgSend)(ui, goHome, ^{}); });
}
#endif

// The Home Screen folder that holds the jailbreak apps, found by what is inside it (so renaming it
// does not matter): the folder with the most of Dopamine, TrollStore, Sileo, Zebra, Cydia.
static id DMFindJailbreakFolderIcon(NSString **nameOut) {
    id mgr = DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager");
    id root = DMCall(DMCall(mgr, @"iconModel"), @"rootFolder");
    NSSet *jb = [NSSet setWithObjects:@"com.opa334.Dopamine", @"com.opa334.TrollStore", @"org.coolstar.SileoStore",
                 @"xyz.willy.Zebra", @"com.cydiaclassic.manager", nil];
    id best = nil;
    NSInteger bestCount = 0;
    for (id list in (NSArray *)DMCall(root, @"lists")) {
        for (id icon in (NSArray *)DMCall(list, @"icons")) {
            if (![DMBoolStr(icon, @"isFolderIcon") isEqualToString:@"Y"]) continue;
            NSInteger count = 0;
            for (id inner in (NSArray *)DMCall(DMCall(icon, @"folder"), @"lists"))
                for (id leaf in (NSArray *)DMCall(inner, @"icons"))
                    if ([jb containsObject:DMCall(leaf, @"leafIdentifier")]) count++;
            if (count > bestCount) { best = icon; bestCount = count; }
        }
    }
    if (best && nameOut) *nameOut = DMCall(best, @"displayName") ?: DMCall(DMCall(best, @"folder"), @"displayName");
    return best;
}

// Scroll the Home Screen to the folder's page, then open it (the jailbreak folder, and the folders attached to the Finder menu: FinderFolders.h). A
// folder in the Dock opens from the Dock, as a tap on it does (DMFFOpenDockFolder).
static void DMOpenHomeFolder(id icon, NSString *what) {
    id mgr = DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager");
    if (!icon || !mgr) { DMLog([NSString stringWithFormat:@"[folder] %@: not found", what]); return; }
    id dock = DMCall(DMCall(DMCall(mgr, @"iconModel"), @"rootFolder"), @"dock");
    SEL has = NSSelectorFromString(@"directlyContainsIcon:");
    if ([dock respondsToSelector:has] && ((BOOL (*)(id, SEL, id))objc_msgSend)(dock, has, icon)) { DMFFOpenDockFolder(icon, what); return; }
    SEL reveal = NSSelectorFromString(@"revealIcon:animated:completionHandler:");
    SEL open = NSSelectorFromString(@"openFolderIcon:location:animated:withCompletion:");
    if (![mgr respondsToSelector:open]) { DMLog(@"[folder] openFolderIcon:... is missing"); return; }
    __block BOOL opened = NO;
    void (^openIt)(void) = ^{
        if (opened) return;
        opened = YES;
        DMLog([NSString stringWithFormat:@"[folder] opening %@", what]);
        ((void (*)(id, SEL, id, id, BOOL, id))objc_msgSend)(mgr, open, icon, @"SBIconLocationRoot", YES, nil);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            DMLog([NSString stringWithFormat:@"[folder] hasOpenFolder=%@", DMBoolStr(mgr, @"hasOpenFolder")]);
        });
    };
    if ([mgr respondsToSelector:reveal]) {
        ((void (*)(id, SEL, id, BOOL, id))objc_msgSend)(mgr, reveal, icon, YES, ^{ dispatch_async(dispatch_get_main_queue(), openIt); });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), openIt);  // if it never calls back
    } else {
        openIt();
    }
}
static void DMOpenJailbreakFolder(void) { DMOpenHomeFolder(DMFindJailbreakFolderIcon(NULL), @"the jailbreak folder"); }

// Opens a drop-down under a menu title: an overlay to catch outside taps, the panel, and the highlight pill.
static void DMPresentMenu(UIButton *btn, const void *labelKey, const void *pillKey, NSArray *items) {
    // On the Lock Screen and the Cover Sheet (iOS reports both as UI-locked) the menus stay shut (M1 pipeline 2026-09-24): the menu window sits under the Cover Sheet, so a tap on a menu title there
    // opened a menu nobody could see (it showed up after unlocking), and nothing in the menus is meant to be used before unlocking anyway.
    { id lm = DMSBManager("SBLockScreenManager"); if (DMLockUp(lm) || DMCoverSheetShown()) { DMLog(@"[menu] the Lock Screen or Cover Sheet is up: menu not opened"); return; } }   // (pulled down while unlocked too: DMOpenMenu)
    if (DMGARefuses(@"menu")) return;
    UIView *fg = btn.superview;
    UIView *host = DMHostFor(fg);
    if (!host) return;
    UIControl *o = DMMakeOverlayFor(host, 0.0, YES);   // (a menu: the app keeps the keyboard, DMMenuKeysBegin)
    [o addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMCloseOverlay(); }]
        forControlEvents:UIControlEventTouchUpInside];
    DMAttachMenuHover(o, fg, host, btn);

    CGRect anchor = DMConvertToHost(fg, btn.frame, host);
    UIView *panel = DMMakeBarMenuPanel(items, host, anchor);
    CGRect pf = panel.frame;
    pf.origin = CGPointMake(DMMenuOriginX(fg, host, anchor, pf.size.width), CGRectGetMaxY(anchor) + 2.0);
    panel.frame = pf;
    [o addSubview:panel];
    DMAXMenuPanel(panel, btn.accessibilityLabel);

    gPill = objc_getAssociatedObject(fg, pillKey);
    gPill.backgroundColor = [[(UILabel *)objc_getAssociatedObject(fg, labelKey) textColor] colorWithAlphaComponent:0.25];
    gPill.hidden = NO;

    { id lab = objc_getAssociatedObject(fg, labelKey); DMLogMenuGeometry([lab isKindOfClass:[UILabel class]] ? ([(UILabel *)lab text] ?: @"?") : @"icon", fg, btn, host, panel); }
    if (MSBDMenuOpenFade() > 0.0) {   // (a menu is there at once, as a Mac's; the move held: the old fade in)
        panel.alpha = 0.0;
        [UIView animateWithDuration:MSBDMenuOpenFade() animations:^{ panel.alpha = 1.0; }];
    }
    static int styleLogs = 0;
    if (styleLogs++ < 6) DMLog([NSString stringWithFormat:@"[style] menu opened: window style=%ld, system (screen) style=%ld, menu uses %ld",
                                (long)host.window.traitCollection.userInterfaceStyle, (long)[UIScreen mainScreen].traitCollection.userInterfaceStyle,
                                (long)o.traitCollection.userInterfaceStyle]);
    DMMenuSwitchEndPending();   // (a switch from another title's own button ends here, in this frame: MSBDMenuWindow.x)
}

// ==== SECTION: AppMenus.h ====
// statusbar/AppMenus.h -- the app's own menus in the menu bar (1.8.5 item 3), SpringBoard's side. Included by StatusBar.x after Finder.h.
//
// With an app in front, the bar shows that app's own menus as on a Mac: File before our Edit, then Format, View, History, Bookmarks, Tabs and
// Actions -- each only when the app really has commands for it -- before our Go and Window. The app says what it has (appbridge/AppMenus.h: its
// main menu and its responders' key commands, only those that can act now, sorted by common/AppMenuRules.h); its Edit commands that our Edit menu
// doesn't have already are added under ours. A row picked is sent back to the app, which performs that command as its own shortcut would, so the
// menus work without a hardware keyboard. Every engine (the app in front is the bar's app, windowed or full screen); our Finder window keeps its
// own File, Edit and View.
//
// When the app is asked: when it comes to the front (DMAMFrontSeen, from the bar's layout), when MacAppBridge has just started in the app in front
// (its "menushere": the ask sent at a cold launch comes before it can hear it, B12), after a row of it is picked, a second after a tap in it or
// its "menuschanged" (a shortcut, another window made key, what it offers moving with no tap: B12's thin first answer; never while one of our
// menus, dialogs, questions or panels is open: gOverlay), and again when one of its titles is opened (the menu then shows the fresh answer, or the
// last one if the app is slow to answer, after 0.3 s). The titles fit in the room our own titles leave: ours (Go, Window, Audio) are laid out
// first, and an app title that doesn't fit whole is left out, last ones first (DMAMFitTitles) -- the bar never gets more crowded than the room it
// has. While one of our menus or panels is open, the bar keeps the app's titles it shows and lays out what came meanwhile once it is closed
// (DMAMTitlesToLay: no title moves under it, F-7); so it does while a finger is on one of its titles, until it lifts (F-7b).
//
// Settings > Status Bar > Show Apps' Own Menus, on unless switched off (1.8.6; gAMOn, DMAMApplyPref): off, no app is asked, no title shows, nothing is
// added under our Edit menu's Find, and MacAppBridge makes no snapshot in any app -- the bar is as it was before the feature.
#include <notify.h>
#include <sys/stat.h>

MSBD_MENU_BAR_SHARED BOOL gAMOn = YES;                                              // Show Apps' Own Menus (DMAMApplyPref, from DMLoadPrefs; on unless switched off)
#define kDMAMSwitchName "com.besiktasliseba.appbridge.appmenus"        // (published for MacAppBridge in every app: 1 on, 2 off; never published is on)
static NSMutableDictionary<NSString *, NSDictionary *> *gAMSnap;      // bundle -> the app's last answer (from its scene action: DMAMAsk)
static NSMutableDictionary<NSString *, NSNumber *> *gAMAskedAt;       // bundle -> when it was last asked (CACurrentMediaTime)
static NSMutableDictionary<NSString *, NSNumber *> *gAMReadyTokens;   // bundle -> its words' registrations made (once per app: touched, menuschanged, menushere)
static NSMutableDictionary<NSString *, NSNumber *> *gAMFailedAt;      // bundle -> when its answer last couldn't be read (asked again after 30 s)
static NSString *gAMPendingBundle;                                     // a title was opened: its menu waits for this app's fresh answer
static dispatch_block_t gAMPendingOpen;
// (1.8.8.2, B69: each display's bar names its own display's front, so the app a bar shows the menus of may not be the active one. The app each display's
//  bar last laid out -- 0 the iPad's bars, 1 another display's: DMAMFrontSeenOn --; an app on a bar is "in front" for the asks below, as the active app
//  is, so a bar's app that isn't the active one still gets its menus asked again after its "menushere", its thin first answer or its "menuschanged"
//  (B69 review: B12's late titles again on the other display's bar). The iPad alone: the active app only, as before)
static NSString *gAMBarLast[2];
static BOOL DMAMInFront(NSString *b) {
    if ([[DMActiveApp() bundleIdentifier] isEqualToString:b]) return YES;
#if MSBD_EXT15
    if (DM_EXT15 && b.length && ([gAMBarLast[0] isEqualToString:b] || [gAMBarLast[1] isEqualToString:b])) return YES;
#endif
    return b.length && DMBarFrontTV() && ([gAMBarLast[0] isEqualToString:b] || [gAMBarLast[1] isEqualToString:b]);
}

static uint32_t DMAMHash(NSString *b) { uint32_t h = 2166136261u; for (const char *c = b.UTF8String; *c; c++) { h ^= (uint8_t)*c; h *= 16777619u; } return h; }
static NSArray<NSString *> *DMAMTitlesIn(NSDictionary *snap) {
    NSMutableArray *t = [NSMutableArray array];
    for (NSDictionary *m in snap[@"m"]) if ([m isKindOfClass:[NSDictionary class]] && [m[@"t"] isKindOfClass:[NSString class]]) [t addObject:m[@"t"]];
    return t;
}
// 1.9.0 WA5 (statusbar/MSBDWebAppDock.m; rules common/WebAppRecord.h): File > Add to Dock... in Safari and Reynard, Settings... of a web app.
__attribute__((visibility("hidden"))) BOOL MSBDWebAppAddToDockRow(NSString *bundleID, NSDictionary *page, NSString **address, NSString **name);
__attribute__((visibility("hidden"))) void MSBDWebAppAddToDockPick(NSString *address, NSString *name);
__attribute__((visibility("hidden"))) BOOL MSBDWebAppOpenSettings(NSString *bundleID);
static BOOL DMAMAddToDockApp(NSString *b) {
#if MSBD_WEBAPPS_SHIPPED
    return [b isEqualToString:@"com.apple.mobilesafari"] || [b isEqualToString:@"com.minh-ton.Reynard"];
#else
    (void)b; return NO;   // (held: no row, no page kept)
#endif
}
// Validates and normalizes a snapshot dictionary: every field of the expected type, only known menu titles (MSBDAppMenuOrder, each once),
// at most kMSBDAppMenuMaxItems rows each. nil: not a valid answer for this bundle.
static NSDictionary *DMAMAskClean(NSDictionary *d, NSString *bundle) {
    if (![d isKindOfClass:[NSDictionary class]] || ![d[@"b"] isEqual:bundle] || ![d[@"m"] isKindOfClass:[NSArray class]]
        || ![d[@"n"] isKindOfClass:[NSNumber class]] || ![d[@"p"] isKindOfClass:[NSNumber class]]) return nil;   // (n: the process's nonce, p: its pid)
    NSArray<NSString *> *known = MSBDAppMenuOrder();
    NSMutableArray *menus = [NSMutableArray array];
    NSMutableSet<NSString *> *titles = [NSMutableSet set];
    for (NSDictionary *m in d[@"m"]) {
        if (![m isKindOfClass:[NSDictionary class]] || ![m[@"t"] isKindOfClass:[NSString class]] || ![m[@"r"] isKindOfClass:[NSArray class]]) continue;
        if (![known containsObject:m[@"t"]] || [titles containsObject:m[@"t"]]) continue;
        [titles addObject:m[@"t"]];
        NSMutableArray *rows = [NSMutableArray array];
        NSUInteger n = 0;
        for (NSDictionary *r in m[@"r"]) {
            if (![r isKindOfClass:[NSDictionary class]]) continue;
            if (r[@"s"]) { [rows addObject:@{@"s": @YES}]; continue; }
            if (![r[@"t"] isKindOfClass:[NSString class]] || ![(NSString *)r[@"t"] length] || ![r[@"x"] isKindOfClass:[NSNumber class]]) continue;
            if (n++ >= kMSBDAppMenuMaxItems) break;
            NSMutableDictionary *row = [@{@"t": r[@"t"], @"x": r[@"x"], @"e": @([r[@"e"] isKindOfClass:[NSNumber class]] && [r[@"e"] boolValue])} mutableCopy];
            if ([r[@"h"] isKindOfClass:[NSString class]]) row[@"h"] = r[@"h"];
            if ([r[@"k"] isKindOfClass:[NSNumber class]] && [r[@"k"] boolValue]) row[@"k"] = @YES;
            [rows addObject:row];
        }
        if (n) [menus addObject:@{@"t": m[@"t"], @"r": rows}];
    }
    NSMutableDictionary *out = [@{@"b": bundle, @"m": menus, @"n": d[@"n"], @"p": d[@"p"], @"partial": @([d[@"partial"] isKindOfClass:[NSNumber class]] && [d[@"partial"] boolValue])} mutableCopy];
    // (1.9.0 WA5: Safari's and Reynard's front page -- its address and title only -- for File > Add to Dock...; never logged)
    NSDictionary *w = [d[@"w"] isKindOfClass:[NSDictionary class]] ? d[@"w"] : nil;
    if (w && DMAMAddToDockApp(bundle) && [w[@"u"] isKindOfClass:[NSString class]] && [w[@"u"] length] <= 2048
        && (!w[@"t"] || ([w[@"t"] isKindOfClass:[NSString class]] && [w[@"t"] length] <= 512))) out[@"w"] = @{ @"u": w[@"u"], @"t": w[@"t"] ?: @"" };
    return out;
}
static void DMAMAskSoon(NSString *bundle, double delay);   // (below)
// Consumes the response bytes of MSBDABChanMenusAsk. Empty bytes mean no answer (switch off, uninjected process, or timeout) and leave current state
// unchanged; malformed bytes back off retries for 30 s.
static void DMAMAskTake(NSString *bundle, NSData *data) {
    if (!gAMOn || !data.length) return;   // (an answer that comes in after the switch went off; or none)
    id plist = data.length <= MSBD_AB_MAX_DATA ? [NSPropertyListSerialization propertyListWithData:data options:NSPropertyListImmutable format:NULL error:nil] : nil;
    NSDictionary *d = DMAMAskClean(plist, bundle);
    if (!d) {
        DMLog([NSString stringWithFormat:@"[appmenus] %@: no answer to read (not its own, or not a property list)", bundle]);
        if (!gAMFailedAt) gAMFailedAt = [NSMutableDictionary dictionary];
        gAMFailedAt[bundle] = @(CACurrentMediaTime());   // (DMAMFrontSeen asks again only after 30 s, not at every layout)
    } else {
        [gAMFailedAt removeObjectForKey:bundle];
        if (!gAMSnap) gAMSnap = [NSMutableDictionary dictionary];
        BOOL changed = ![DMAMTitlesIn(gAMSnap[bundle]) isEqualToArray:DMAMTitlesIn(d)];
        gAMSnap[bundle] = d;
        if (changed) {
            DMLog([NSString stringWithFormat:@"[appmenus] %@: menus %@", bundle, [DMAMTitlesIn(d) componentsJoinedByString:@", "] ?: @"none"]);
            for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout];
        }
        // (a thin answer, taken while the app was still coming forward: asked again in 1 s, at most 3 times in a row -- review M5)
        static NSMutableDictionary<NSString *, NSNumber *> *partialTries;
        if (!partialTries) partialTries = [NSMutableDictionary dictionary];
        if ([d[@"partial"] boolValue]) {
            NSUInteger n = partialTries[bundle].unsignedIntegerValue + 1;
            partialTries[bundle] = @(n);
            if (n <= 3) DMAMAskSoon(bundle, 1.0);
        } else [partialTries removeObjectForKey:bundle];
    }
    if (gAMPendingOpen && [gAMPendingBundle isEqualToString:bundle]) { dispatch_block_t b = gAMPendingOpen; gAMPendingOpen = nil; gAMPendingBundle = nil; b(); }
}
// Asks the app what it offers now (force: whatever the time since the last ask).
static void DMAMAsk(NSString *bundle, BOOL force) {
    if (!gAMOn || !bundle.length) return;
    if (!gAMAskedAt) { gAMAskedAt = [NSMutableDictionary dictionary]; gAMReadyTokens = [NSMutableDictionary dictionary]; }
    CFTimeInterval now = CACurrentMediaTime();
    if (!force && gAMAskedAt[bundle] && now - gAMAskedAt[bundle].doubleValue < 2.0) return;
    uint32_t h = DMAMHash(bundle);
    if (!gAMReadyTokens[bundle]) {
        gAMReadyTokens[bundle] = @YES;
        NSString *b = [bundle copy];
        // (a tap in the app -- MacAppBridge posts "touched" for every one --: what it offers may have changed with it, a page loaded, a field focused,
        //  another of its windows forward; asked again once its taps have stopped for 1 s, while it is the app in front -- review M5)
        char touched[96]; snprintf(touched, sizeof touched, "com.besiktasliseba.appbridge.touched.%08x", h);
        int tapToken = 0;
        notify_register_dispatch(touched, &tapToken, dispatch_get_main_queue(), ^(int t) { if (gAMOn && DMAMInFront(b)) DMAMAskSoon(b, 1.0); });
        // (... and a shortcut from a keyboard, Return, another of its windows made key: MacAppBridge's "menuschanged", the same way)
        char changed[96]; snprintf(changed, sizeof changed, "com.besiktasliseba.appbridge.menuschanged.%08x", h);
        int changedToken = 0;
        notify_register_dispatch(changed, &changedToken, dispatch_get_main_queue(), ^(int t) { if (gAMOn && DMAMInFront(b)) DMAMAskSoon(b, 1.0); });
        // (... and MacAppBridge has just registered in it (its "menushere", once per process): an ask sent before that was lost -- at a cold launch
        //  the one sent when it came to the front always is (B12: Reynard, Maps, Clock on the M1, 20 Nov; the titles waited up to a minute) --, so it
        //  is asked again at once, while it is the app in front)
        char here[96]; snprintf(here, sizeof here, "com.besiktasliseba.appbridge.menushere.%08x", h);
        int hereToken = 0;
        notify_register_dispatch(here, &hereToken, dispatch_get_main_queue(), ^(int t) { if (gAMOn && DMAMInFront(b)) DMAMAsk(b, YES); });
    }
    NSString *ab = [bundle copy];
    static NSMutableDictionary<NSString *, NSNumber *> *noSceneTries;
    if (!noSceneTries) noSceneTries = [NSMutableDictionary dictionary];
    BOOL sent = DMBridgeSend(bundle, MSBDABChanMenusAsk, 0, nil, nil, ^(NSArray<NSNumber *> *reports, NSData *data) { (void)reports; DMAMAskTake(ab, data); });
    if (sent) {
        gAMAskedAt[bundle] = @(now);
        [noSceneTries removeObjectForKey:bundle];
    } else {
        NSUInteger tries = noSceneTries[bundle].unsignedIntegerValue;
        if (tries < 3) {
            noSceneTries[bundle] = @(tries + 1);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                if (gAMOn && !gOverlay && !gAMSnap[ab] && DMAMInFront(ab)) DMAMAsk(ab, NO);
            });
        } else {
            gAMAskedAt[bundle] = @(now);
            [noSceneTries removeObjectForKey:bundle];
        }
    }
}
// Asked again a moment from now (a tap in the app, a row picked, a thin answer), once nothing else has asked for that in the meantime, and only
// while it is still the app in front (review M5: before, the titles stayed as the first answer had them while the app stayed in front). Not while
// one of our menus, dialogs, questions or panels is open (gOverlay; B12: the app says what it offers moved with no tap now, Maps' home card filling
// in): the bar keeps its titles under it anyway (DMAMTitlesToLay, F-7), so what moved meanwhile is asked once, at most a second after it is closed.
static void DMAMAskSoon(NSString *bundle, double delay) {
    static NSUInteger seq = 0;
    NSUInteger mine = ++seq;
    NSString *b = [bundle copy];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (mine != seq || !gAMOn || !DMAMInFront(b)) return;
        if (gOverlay) { DMAMAskSoon(b, 1.0); return; }
        DMAMAsk(b, YES);
    });
}
static int DMAMPid(SBApplication *app) {   // (the app's process now; 0: none, or not known)
    id ps = [app respondsToSelector:NSSelectorFromString(@"processState")] ? DMCall(app, @"processState") : nil;
    SEL pid = NSSelectorFromString(@"pid");
    return [ps respondsToSelector:pid] ? ((int (*)(id, SEL))objc_msgSend)(ps, pid) : 0;
}
// The bar's layout saw this app in front (nil: none -- the Home Screen, our Finder window --, so the same app coming back is asked again): asked
// when it is a new one in front, else only while no answer from its process is in (at most every 2 s). An answer from a process that has gone
// (the app was relaunched: its titles may differ) is dropped. The layout runs often; the app is not asked again for each one.
// (1.8.8.2, B69 E: each display's bar names its own display's front, so each has its own "last" -- display 0 the iPad's bars, 1 another display's;
//  with one "last", two bars with two apps asked both apps again at every layout)
MSBD_MENU_BAR_SHARED void DMAMFrontSeenOn(SBApplication *app, int display) {
    NSString * __strong *last = &gAMBarLast[display ? 1 : 0];
    NSString *bundle = [app bundleIdentifier];
    if (!bundle.length) { *last = nil; return; }
    if (![bundle isEqualToString:*last]) { *last = [bundle copy]; DMAMAsk(bundle, YES); return; }
    int pid = DMAMPid(app);
    if (gAMSnap[bundle] && pid > 0 && [gAMSnap[bundle][@"p"] intValue] != pid) {
        DMLog([NSString stringWithFormat:@"[appmenus] %@: its answer was from a process that has gone", bundle]);
        [gAMSnap removeObjectForKey:bundle];
        for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout];
    }
    if (gAMSnap[bundle]) return;
    NSNumber *failed = gAMFailedAt[bundle];   // (an answer it couldn't read: not every 2 s, review L4)
    if (failed && CACurrentMediaTime() - failed.doubleValue < 30.0) return;
    DMAMAsk(bundle, NO);
}
// The titles of the app's own menus the bar can show (Edit is ours: its rows go in our Edit menu).
static NSArray<NSString *> *DMAMTitles(NSString *bundle) {
    NSMutableArray *t = [NSMutableArray array];
    for (NSString *s in DMAMTitlesIn(gAMSnap[bundle])) if (![s isEqualToString:kMSBDAppMenuEdit] && t.count < kMSBDAppMenuSlots) [t addObject:s];
    return t;
}
// The titles a copy of the bar lays out for the app in front (bundle; nil: none, or Show Apps' Own Menus off). While one of our menus or panels
// is open on its screen they stay as that copy laid them out last with nothing of ours open, none for an app it hadn't laid out then (F-7, p08's
// rows on the 17.5, 20 Nov: Go opened in the first second of Maps' cold launch; the first answer, asked by Maps' word, laid File and View in under
// it, so Go and its highlight moved ~97 pt right while its menu hung where it was, and the closing tap opened Edit). Every answer still comes in
// (gAMSnap: the next menu's rows, our Edit's extras); only what the bar shows waits, whatever brought it (the app's word, a title's late answer,
// the minute's layout, a move asked for, a process gone, another app in front), until the last of ours is gone (DMAMOverlayGone). A menu on the
// TV holds only the TV's bars, and one on the iPad only the iPad's: the other screen stays in use beside it (DMSMOurMenuOpenOn's rule).
static const void *kAMLaidKey = &kAMLaidKey;   // (per copy: @[bundle, titles] as laid out with nothing of ours open)
static BOOL gAMHeld;                           // (a copy kept its titles under one of ours or a finger: laid out again once it is gone or lifts)
// A copy also keeps them while one of its titles is under a finger (UIKit tracks the touch on its button: the app's name, the app's own titles,
// ours). A layout then moved the button from under the finger, UIKit ended the touch outside it, and the tap opened nothing (F-7b, p08's device
// rows, 20 Nov: a tap on Go 23 ms before Maps' first answer re-laid the bar). The end of every title's touch, lifted inside or outside it or
// taken by a system gesture, lays the bar out again (DMAMTitleTouchEnded, from each title's button: DMLayoutTitle).
MSBD_MENU_BAR_SHARED const void *kAMTitleButtonsKey = &kAMTitleButtonsKey;   // (per copy: its titles' buttons, weak, added by DMLayoutTitle as it makes them)
static BOOL DMAMTitleTouched(UIView *fg) {
    for (UIControl *b in (NSHashTable *)objc_getAssociatedObject(fg, kAMTitleButtonsKey)) if (b.tracking) return YES;
    return NO;
}
// (noinline: a function of its own in a release build too, so the crash map has it under the AppMenus.h rule, Show Apps' Own Menus; -Os put it
//  inside the bar's layout, whose crash is Stock status bar mode's)
__attribute__((noinline)) MSBD_MENU_BAR_SHARED NSArray<NSString *> *DMAMTitlesToLay(UIView *fg, NSString *bundle) {
    NSArray<NSString *> *want = bundle.length ? DMAMTitles(bundle) : @[];
    NSArray *laid = objc_getAssociatedObject(fg, kAMLaidKey);
    UIScreen *ms = [UIScreen mainScreen];
    BOOL menu = gOverlay && (fg.window.screen ?: ms) == (gOverlay.window.screen ?: ms);   // (one of ours open on its screen)
    if (!menu && !(bundle.length && DMAMTitleTouched(fg))) {
        if (!bundle.length) { if (laid) objc_setAssociatedObject(fg, kAMLaidKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        else if (![laid[0] isEqual:bundle] || ![laid[1] isEqual:want]) objc_setAssociatedObject(fg, kAMLaidKey, @[[bundle copy], want], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return want;
    }
    NSArray<NSString *> *held = bundle.length && [laid[0] isEqual:bundle] ? laid[1] : @[];
    if (!gAMHeld && ![held isEqualToArray:want]) {
        gAMHeld = YES;
        DMLog([NSString stringWithFormat:menu ? @"[appmenus] %@: menus %@ wait for our menu or panel to close (the bar keeps %@)"
                                              : @"[appmenus] %@: menus %@ wait for the finger on a title to lift (the bar keeps %@)", bundle,
               want.count ? [want componentsJoinedByString:@", "] : @"none", held.count ? [held componentsJoinedByString:@", "] : @"none"]);
    }
    return held;
}
// The touch on one of the bar's titles ended (any copy's): a copy that kept its titles for it is laid out again, a turn later, once UIKit no longer
// tracks it (its actions run inside that touch's end). What the tap opened is open by then, and keeps them still until it closes.
// (noinline: called from the titles' buttons in StatusBar.x; its own crash-map place, Show Apps' Own Menus, as DMAMTitlesToLay's)
__attribute__((noinline)) MSBD_MENU_BAR_SHARED void DMAMTitleTouchEnded(void) {
    if (!gAMHeld) return;   // (nothing waited)
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!gAMHeld) return;
        gAMHeld = NO;
        DMLog(@"[appmenus] the finger on a title lifted: the bar is laid out again with the menus that waited");
        for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout];
    });
}
// One of our menus or panels went (closed, or removed at once for the next one: DMCloseOverlay, DMRemoveOverlayNow): a copy that kept its titles
// under it is laid out again. Removed for the next menu (a switch from one title to another), that layout comes after the next one is open and
// keeps them still; once the last is gone it shows what came meanwhile.
MSBD_MENU_BAR_SHARED void DMAMOverlayGone(void) {
    if (!gAMHeld) return;
    gAMHeld = NO;
    DMLog(@"[appmenus] our menu or panel is gone: the bar is laid out again with the menus that waited");
    for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout];
}
static void DMAMRowsPerform(NSString *bundle, uint32_t nonce, uint32_t key) {
    DMBridgeSend(bundle, MSBDABChanMenuAct, MSBDAppMenuActState(key, nonce), nil, nil, nil);
}
// The rows of one of the app's menus, from its last answer; a row picked is performed by the app.
static NSArray *DMAMRows(NSString *bundle, NSString *menu) {
    NSDictionary *snap = gAMSnap[bundle];
    uint32_t nonce = [snap[@"n"] unsignedIntValue];
    NSMutableArray *items = [NSMutableArray array];
    for (NSDictionary *m in snap[@"m"]) {
        if (![m isKindOfClass:[NSDictionary class]] || ![m[@"t"] isEqual:menu]) continue;
        for (NSDictionary *r in m[@"r"]) {
            if (![r isKindOfClass:[NSDictionary class]]) continue;
            if (r[@"s"]) { if (items.count && items.lastObject != [NSNull null]) [items addObject:[NSNull null]]; continue; }
            NSString *title = [r[@"t"] isKindOfClass:[NSString class]] ? r[@"t"] : nil;
            if (!title.length) continue;
            uint32_t key = [r[@"x"] unsignedIntValue];   // (what the command is: the app finds it in what it offers when the row is picked)
            NSString *b = [bundle copy];
            DMRow *row = [[DMRow alloc] initWithTitle:title enabled:[r[@"e"] boolValue] handler:DMCloseThen(^{
                DMLog([NSString stringWithFormat:@"[appmenus] %@ > row %08x picked: sent to %@", menu, key, b]);   // (its key, not its title: user content, review L9)
                DMAMRowsPerform(b, nonce, key);
                DMAMAsk(b, YES);   // (what it offers may change with it: Show/Hide, Back)
                DMAMAskSoon(b, 0.8);   // (... and once what it started has settled: a new tab, its address field focused -- review M5)
            })];
            if ([r[@"h"] isKindOfClass:[NSString class]]) row.hint = r[@"h"];
            row.checked = [r[@"k"] boolValue];
            [items addObject:row];
        }
    }
    while (items.lastObject == [NSNull null]) [items removeLastObject];
    if (DMAMAddToDockApp(bundle) && [menu isEqualToString:kMSBDAppMenuFile]) {   // (1.9.0 WA5: macOS Safari's File > Add to Dock..., its own group)
        NSString *address = nil, *name = nil;
        BOOL page = MSBDWebAppAddToDockRow(bundle, snap[@"w"], &address, &name);
        if (items.count) [items addObject:[NSNull null]];
        [items addObject:[[DMRow alloc] initWithTitle:@"Add to Dock…" enabled:page handler:DMCloseThen(^{
            DMLog([NSString stringWithFormat:@"[appmenus] File > Add to Dock… picked in %@", bundle]);   // (not the page: user content, L9)
            MSBDWebAppAddToDockPick(address, name);
        })]];
    }
    return items;
}

// The slots' titles as laid out for this copy (slot i -> the menu's title).
MSBD_MENU_BAR_SHARED const void *kAMShownKey = &kAMShownKey;
MSBD_MENU_BAR_SHARED void DMAMHideSlots(UIView *fg, NSUInteger from) {
    for (NSUInteger i = from; i < kMSBDAppMenuSlots; i++) {
        ((UIView *)objc_getAssociatedObject(fg, &gAMLabelKeys[i])).hidden = YES;
        ((UIView *)objc_getAssociatedObject(fg, &gAMButtonKeys[i])).hidden = YES;
        ((UIView *)objc_getAssociatedObject(fg, &gAMPillKeys[i])).hidden = YES;
    }
}
MSBD_MENU_BAR_SHARED NSInteger DMAMSlotOf(UIButton *b) {
    UIView *fg = b.superview;
    if (!fg) return -1;
    for (NSInteger i = 0; i < kMSBDAppMenuSlots; i++) if (b == objc_getAssociatedObject(fg, &gAMButtonKeys[i])) return i;
    return -1;
}
MSBD_MENU_BAR_SHARED void DMOpenAppOwnMenu(UIButton *btn) {
    UIView *kept = nil;   // (1.8.9.8, 167: another menu open stays until this one is ready, then gives way -- DMTitleTapWithMenuOpenKeep)
    if (DMTitleTapWithMenuOpenKeep(btn, &kept)) return;
    UIView *fg = btn.superview;
    NSInteger slot = DMAMSlotOf(btn);
    NSArray<NSString *> *shown = objc_getAssociatedObject(fg, kAMShownKey);
    if (slot < 0 || slot >= (NSInteger)shown.count) { if (kept) DMCloseOverlay(); return; }   // (nothing to open: the kept one goes, as before)
    NSString *menu = shown[slot];
    NSString *barKey = nil; BOOL otherBar = NO;   // (B69: the app of this bar's own display -- its own menus; the iPad alone: the active app, as before)
    SBApplication *barApp = DMExternalScreenOf(btn) || DMBarFrontTV() ? DMBarFrontOfTitle(btn, &barKey, &otherBar) : nil;
    NSString *bundle = [(otherBar ? barApp : DMActiveApp()) bundleIdentifier];
#if MSBD_EXT15
    if (DM_EXT15 && MSBExt15IsTVView(btn)) { barApp = DMBarFrontOfTitle(btn, &barKey, &otherBar); bundle = [barApp bundleIdentifier]; }
#endif
    // (309: View of ours with no app's answer to wait for -- Show Apps' Own Menus off, our own window or the Home Screen in front --: it opens at
    //  once, Fix View to First Page alone; the layout put it in, AppMenuRules.h MSBDAppMenuOursView. Our own window in front on the iPad's bar:
    //  the app behind it is still the active app, but the bar names our window, as the layout's front app, DMBarFrontToday)
    //  332 (review 329 309-F2): never on another display's bar -- the layout puts no View of ours there (AppMenuRules.h MSBDAppMenuOursView): its
    //  View is that display's app's own, also while one of our windows is the iPad's active one and that display is in use)
    BOOL ours = !DMExternalScreenOf(btn) && [menu isEqualToString:kMSBDAppMenuView] && (!gAMOn || !bundle.length || (!otherBar && DMNativeActiveApp() != nil));
#if MSBD_EXT15
    if (DM_EXT15 && MSBExt15IsTVView(btn)) ours = NO;   // (the iPadOS 15 TV desktop's bar, which DMExternalScreenOf does not count: its View is the TV app's own, also while a Finder window is the iPad's active one)
#endif
    if (!ours && (!bundle.length || !gAMOn)) { if (kept) DMCloseOverlay(); return; }
    __weak UIView *weakFg = fg, *weakKept = kept;
    __weak UIButton *weakBtn = btn;
    BOOL switching = kept != nil;
    dispatch_block_t open = ^{
        UIView *f = weakFg;
        if (!f || (switching ? !DMMenuSwitchKeptStill(weakKept, weakBtn) : gOverlay != nil)) return;   // (gone meanwhile, or another menu opened;
                                                                                                // the kept one closed, another title, or back on it)
        // (the fresh answer may have changed the titles -- History before Tabs now --: laid out first, the menu hangs under the slot that shows its
        //  title now; gone, it doesn't open. Before, it opened under the slot tapped, which the next layout renamed -- review L6)
        [f layoutIfNeeded];
        NSUInteger i = [(NSArray *)objc_getAssociatedObject(f, kAMShownKey) indexOfObject:menu];
        UIButton *b = i < kMSBDAppMenuSlots ? objc_getAssociatedObject(f, &gAMButtonKeys[i]) : nil;   // (NSNotFound: not shown)
        if ((!b || b.hidden) && DMStripReveal(f, menu)) {   // (put past the titles the scrolling strip shows: it moves to show it, 1.8.8.2 MenuStrip.h)
            i = [(NSArray *)objc_getAssociatedObject(f, kAMShownKey) indexOfObject:menu];
            b = i < kMSBDAppMenuSlots ? objc_getAssociatedObject(f, &gAMButtonKeys[i]) : nil;
        }
        if (!b || b.hidden) { DMLog([NSString stringWithFormat:@"[appmenus] %@ menu of %@ not shown any more: not opened", menu, bundle]); if (switching) DMCloseOverlay(); return; }
        NSArray *items = ours ? @[] : DMAMRows(bundle, menu);
        if ([menu isEqualToString:kMSBDAppMenuView]) items = MSBDLockFirstPageViewMenuRows(items, b);   // (309: Fix View to First Page at its end; ours: alone)
        if (!items.count) items = @[[[DMRow alloc] initWithTitle:@"Nothing here right now" enabled:NO handler:nil]];
        if (switching) DMMenuSwitchBegin();   // (the kept menu gives way now, as any switch: MSBDMenuSwitchFor)
        DMPresentMenu(b, &gAMLabelKeys[i], &gAMPillKeys[i], items);
        if (switching) DMMenuSwitchEnd();
        DMLog([NSString stringWithFormat:@"[appmenus] %@ menu of %@ opened (%lu rows)", menu, bundle, (unsigned long)items.count]);
    };
    if (ours) { gAMPendingOpen = nil; gAMPendingBundle = nil; open(); return; }   // (an earlier title's open still waiting gives way, as below)
    gAMPendingBundle = [bundle copy]; gAMPendingOpen = [open copy];
    DMAMAsk(bundle, YES);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (!gAMPendingOpen || ![gAMPendingBundle isEqualToString:bundle]) return;
        dispatch_block_t b = gAMPendingOpen; gAMPendingOpen = nil; gAMPendingBundle = nil;
        DMLog([NSString stringWithFormat:@"[appmenus] %@ didn't answer in 0.3 s: its last answer is shown", bundle]);
        b();
    });
}
// The app's Edit commands our Edit menu doesn't have, for under ours (none: an empty list).
static NSArray *DMAMEditExtras(NSString *bundle) { return gAMOn && bundle.length ? DMAMRows(bundle, kMSBDAppMenuEdit) : @[]; }

// Show Apps' Own Menus set (DMLoadPrefs: at the start, and after each change in Settings, which lays the bar out again): published for MacAppBridge,
// whose ask and pick handlers do nothing with it off; off, what the apps answered is forgotten. Posted too, at every change (and at SpringBoard's
// start): the apps read the state again only after a post (appbridge/AppMenus.h MABMenusOn).
// (noinline: a function of its own in a release build, so the crash map has it under the AppMenus.h rule, Show Apps' Own Menus; -Os put it inside
//  StatusBar.x's DMLoadPrefs, whose section is Clock Opens Today's)
__attribute__((noinline)) static void DMAMApplyPref(BOOL on) {
    static int token = 0; static uint64_t published = 0;   // (the token is kept: notifyd forgets a name's state once nobody holds it)
    if (!token && notify_register_check(kDMAMSwitchName, &token) != NOTIFY_STATUS_OK) token = 0;
    uint64_t want = on ? 1 : 2;
    if (token && want != published) { notify_set_state(token, want); notify_post(kDMAMSwitchName); published = want; }
    if (on == gAMOn) return;
    gAMOn = on;
    DMLog([NSString stringWithFormat:@"[appmenus] Show Apps' Own Menus %@", on ? @"on" : @"off"]);
    if (!on) { [gAMSnap removeAllObjects]; [gAMAskedAt removeAllObjects]; gAMPendingOpen = nil; gAMPendingBundle = nil; }
}

// The width a title takes in the bar (as DMLayoutTitle lays it out: the regular weight, the bar's font size). Measured once per size and text
// (review L3: the layout runs many times while an app opens or closes -- DMLayoutTitle keeps its sizes for the same reason, S-5).
MSBD_MENU_BAR_SHARED CGFloat DMAMTitleWidth(NSString *text, UIFont *baseFont) {
    static NSMutableDictionary<NSString *, NSNumber *> *widths;
    if (!widths) widths = [NSMutableDictionary dictionary];
    NSString *k = [NSString stringWithFormat:@"%.2f%d|%@", baseFont.pointSize, UIAccessibilityIsBoldTextEnabled(), text ?: @""];
    NSNumber *w = widths[k];
    if (!w) {
        UIFont *f = [UIFont systemFontOfSize:baseFont.pointSize weight:UIFontWeightRegular];
        w = @(ceil([text ?: @"" sizeWithAttributes:@{NSFontAttributeName: f ?: baseFont}].width));
        if (widths.count >= 64) [widths removeAllObjects];   // (our titles and the app menus' few, at three sizes: never near this)
        widths[k] = w;
    }
    return w.doubleValue;
}
// ==== END SECTION: AppMenus.h ====

// ==== SECTION: EditMenuRoom.h ====
// statusbar/EditMenuRoom.h: UIKit's edit menu over the keyboard in a turned SpringBoard (1.8.8.2): the keyboard's room under an edit menu worked
// out in one space. Included by StatusBar.x (SpringBoard only), put in by its %ctor (DMEditMenuRoomInit). The rule: common/EditMenuRoom.h. Mac test
// tools/test-editmenuroom.sh.
//
// The fault is UIKit's, in SpringBoard: an edit menu (Cut, Copy, Paste: a name renamed on the desktop, a sticky note, Finder's and TextEdit's
// fields, a Home Screen folder's name) gets its container's bounds less -[_UIEditMenuPresentation _preferredContentInsetsForContainerView]
// (iPadOS 16) or -[_UIEditMenuContentPresentation _preferredContentInsetsForContainerViewWithConfiguration:] (iPadOS 18, the same formula and
// one more guard). For a container in a text effects window that takes the keyboard from -[UIKeyboardSceneDelegate
// visibleInputViewFrameInView:], which converts it from the keyboard window's screen space into view.window.windowScene.coordinateSpace and
// stops there. In an app the scene's space is the window's. SpringBoard's window scene stays in the screen's fixed portrait space while its
// interface is turned: in landscape the docked keyboard {0, 360, 1024, 408} arrived as {0, 0, 408, 1024}, its top 0, the bottom inset 774 in a
// 768 point container, and UIKit pinned the menu above the top edge, under the menu bar (read on iPadOS 16.7.7 in landscape: 774 exactly).
// UIKit's other branch (any other window: -verticalOverlapForView:usingKeyboardInfo:) converts on from the scene's space into the view and is
// right in every space.
//
// So, in SpringBoard only, a pass-through of that method keeps UIKit's answer except where the two spaces differ (landscape either way, upside
// down) on the iPad's own screen, UIKit's own conditions for the keyboard branch hold and UIKit's bottom inset is its formula on the frame it read
// (MSBDEditMenuIsUIKits: an answer made another way, a guard or formula of an iPadOS not read here, or another tweak's change, is kept): there the
// bottom inset is UIKit's formula again with the keyboard taken the last step into the container, the call UIKit's other branch makes
// ([scene.coordinateSpace convertRect:toCoordinateSpace:]). Top, left and right stay UIKit's. A container on another display (the TV, which never
// turns; SpringBoard's keyboard is on the iPad's own screen) keeps UIKit's answer whatever its spaces. Both shapes are checked at the start by
// class, selector and type encoding, and so is every UIKit call the fix makes; anything missing or of another shape: no hook, UIKit's own. A piece
// of the status bar for the crash guard (tools/crashmap-rules.txt, editMenuRoom): its decision and start-up check are the piece's, the two
// pass-throughs transparent (on every SpringBoard edit menu's layout once in). It patches Apple's code inside SpringBoard: every SpringBoard edit
// menu in a turned SpringBoard benefits.
#include "../common/EditMenuRoom.h"
#define MSBD_EDIT_MENU_PIECE "editMenuRoom"   // (no Settings row: the crash guard turns it off as a piece, its target in tools/crashmap-rules.txt, until Turn Back On)

@protocol DMEditMenuKeyboard   // (UIKit's keyboard scene delegate as the fix calls it; checked at the start, DMEditMenuRoomInit)
- (BOOL)isOnScreen;
- (CGRect)visibleInputViewFrameInView:(UIView *)view;
@end
static Class gDMEditMenuKeyboardClass;   // (UIKeyboardSceneDelegate, once its calls are checked)
static NSString *gDMEditMenuSigObj, *gDMEditMenuSigBool;   // (the shapes of an object getter and a BOOL getter as the fix calls them, made at the start)

// The presentation's container: its -containerView (an object getter: 16's class, 18's in-process subclass), else its _containerView ivar.
static UIView *DMEditMenuContainer(id p) {
    SEL s = sel_registerName("containerView");
    Method m = p ? class_getInstanceMethod(object_getClass(p), s) : NULL;
    id c = nil;
    if (m && [DMSMSigOfMethod(m) isEqualToString:gDMEditMenuSigObj]) c = ((id (*)(id, SEL))objc_msgSend)(p, s);
    else if (p) {
        Ivar iv = class_getInstanceVariable(object_getClass(p), "_containerView");
        const char *t = iv ? ivar_getTypeEncoding(iv) : NULL;
        if (t && t[0] == '@') c = object_getIvar(p, iv);
    }
    return [c isKindOfClass:[UIView class]] ? c : nil;
}
// A BOOL getter of UIKit's, asked only where it answers one (the window's two were checked at the start; the configuration's here).
static BOOL DMEditMenuAsk(id o, const char *name) {
    SEL s = sel_registerName(name);
    if (!o || ![o respondsToSelector:s]) return NO;
    Method m = class_getInstanceMethod(object_getClass(o), s);
    if (!m || ![DMSMSigOfMethod(m) isEqualToString:gDMEditMenuSigBool]) return NO;
    return ((BOOL (*)(id, SEL))objc_msgSend)(o, s);
}
#if DEBUG
// How the container lies on the iPad's screen (1.8.8.2, B75 on iPadOS 17): on 17.5.1 in landscape the container lies in SpringBoard's fixed
// portrait space like its scene ({1024, 1366}: "the scene's space is the container's") and UIKit's bottom inset, 1372, puts the menu off the
// screen. 17's insets method is 16's formula (read in the 17.6.1 decompile, -[_UIEditMenuContentPresentation _preferredContentInsetsForContainerView],
// hooked there): the keyboard's frame is already in the container's space, so the room is not this fault's. Whether that container is drawn
// turned on the screen (its window turned by a layer above its view, unseen by view conversions) or upright for portrait decides the 17 fix,
// read on the device from this line: its frame in the screen's turned space and in the fixed one, the turn of its x axis there, its window's
// bounds, interface orientation and the two layers above the window's own, SpringBoard's orientation (the keyboard's frame on the screen: the
// [kbdock] lines).
static NSString *DMEditMenuLie(UIView *c) {
    UIWindow *w = c.window; UIScreen *s = [UIScreen mainScreen];
    if (!w || w.screen != s) return @"";
    id<UICoordinateSpace> scr = s.coordinateSpace;
    CGPoint o = [c convertPoint:CGPointZero toCoordinateSpace:scr], x = [c convertPoint:CGPointMake(100, 0) toCoordinateSpace:scr];
    long (^orient)(id) = ^long (id obj) {
        SEL io = sel_registerName([obj isKindOfClass:[UIWindow class]] ? "interfaceOrientation" : "activeInterfaceOrientation");
        Method m = obj ? class_getInstanceMethod(object_getClass(obj), io) : NULL;
        const char *t = m ? method_getTypeEncoding(m) : NULL;
        return t && (t[0] == 'q' || t[0] == 'l') ? ((long (*)(id, SEL))objc_msgSend)(obj, io) : -1;
    };
    NSString *(^tf)(CALayer *) = ^NSString *(CALayer *l) {
        if (!l) return @"-";
        CATransform3D t = l.transform;
        return [NSString stringWithFormat:@"[%.2f %.2f %.2f %.2f | %.1f %.1f]", t.m11, t.m12, t.m21, t.m22, t.m41, t.m42];
    };
    CALayer *above = w.layer.superlayer;
    return [NSString stringWithFormat:@"; on the screen %@ (its x axis at %.0f deg), in the fixed space %@; window %@ orientation %ld, layers above it %@ %@; SpringBoard's orientation %ld, screen %@",
        NSStringFromCGRect([c convertRect:c.bounds toCoordinateSpace:scr]), atan2(x.y - o.y, x.x - o.x) * 180.0 / M_PI, NSStringFromCGRect([c convertRect:c.bounds toCoordinateSpace:s.fixedCoordinateSpace]),
        NSStringFromCGSize(w.bounds.size), orient(w), tf(above), tf(above.superlayer), orient([UIApplication sharedApplication]), NSStringFromCGSize(s.bounds.size)];
}
// One line per container and case (and bottom inset): the method runs on every layout pass of a menu.
static void DMEditMenuNote(UIView *c, MSBDEditMenuCase why, UIEdgeInsets uikit, UIEdgeInsets mine, CGRect kb, CGRect kbIn) {
    static __weak UIView *lastC; static int lastWhy = -1; static double lastBottom = NAN;
    if (c == lastC && (int)why == lastWhy && (mine.bottom == lastBottom || (isnan(mine.bottom) && isnan(lastBottom)))) return;
    lastC = c; lastWhy = (int)why; lastBottom = mine.bottom;
    UIWindow *w = c.window;
    NSString *more = why == MSBDEditMenuRedo ? [NSString stringWithFormat:@": keyboard %@ in the scene's space, %@ in the container; bottom inset %.1f (UIKit's %.1f)",
                                                NSStringFromCGRect(kb), NSStringFromCGRect(kbIn), mine.bottom, uikit.bottom]
                   : why == MSBDEditMenuNotUIKits ? [NSString stringWithFormat:@": keyboard %@ in the scene's space; UIKit's formula on it %.1f, its answer %.1f", NSStringFromCGRect(kb),
                                                     MSBDEditMenuBottom(c.safeAreaInsets.bottom, CGRectGetMaxY(c.bounds), CGRectGetMinY(kb)), uikit.bottom] : @"";
    if (why == MSBDEditMenuSpacesSame || why == MSBDEditMenuRedo || why == MSBDEditMenuKept) more = [more stringByAppendingString:DMEditMenuLie(c)];
    DMLog([NSString stringWithFormat:@"[editmenu] %s; container %@ in %@ at level %.1f, scene space %@, insets %@%@", MSBDEditMenuCaseText(why), c ? NSStringFromCGRect(c.bounds) : @"-",
           w ? NSStringFromClass([w class]) : @"no window", w.windowLevel, w.windowScene ? NSStringFromCGRect(w.windowScene.coordinateSpace.bounds) : @"-", NSStringFromUIEdgeInsets(uikit), more]);
}
#endif
// The decision, out of line (the piece's): UIKit's answer, or its bottom inset worked out again with the keyboard in the container's space.
__attribute__((noinline)) static UIEdgeInsets DMEditMenuRoom(id presentation, UIEdgeInsets uikit, id configuration) {
    if (!pthread_main_np()) return uikit;   // (UIKit lays its menus out on the main thread)
    MSBDEditMenuCase why = MSBDEditMenuRedo;
    UIEdgeInsets mine = uikit;
    UIView *c = nil; CGRect kb = CGRectNull, kbIn = CGRectNull;
    double safe = 0.0, maxY = 0.0;   // (the container's safe area bottom and bounds' bottom, as UIKit's formula took them)
    @try {
        c = DMEditMenuContainer(presentation);
        UIWindow *w = c.window;
        id<UICoordinateSpace> space = w.windowScene.coordinateSpace;
        CGRect probe = MSBDEditMenuProbe();
        id<DMEditMenuKeyboard> ksd = nil;
#if DEBUG
        if (DMTestFlag("/tmp/msb-editmenu-uikit")) why = MSBDEditMenuKept;   // (debug: UIKit's answer, as 1.8.8.1, for a before and after on the device)
        else
#endif
        if (!c || !w || !space) why = MSBDEditMenuNoContainer;
        else if (MSBDEditMenuSpacesAgree(probe, [space convertRect:probe toCoordinateSpace:c])) why = MSBDEditMenuSpacesSame;
        else if (w.screen != [UIScreen mainScreen]) why = MSBDEditMenuOtherDisplay;   // (the TV: SpringBoard's keyboard is on the iPad's own screen)
        else if (DMEditMenuAsk(w, "_isRemoteKeyboardWindow")) why = MSBDEditMenuRemoteKeyboard;
        else if (configuration && DMEditMenuAsk(configuration, "_ignoresKeyboardAvoidance")) why = MSBDEditMenuIgnoresKeyboard;
        else if (!(ksd = ((id (*)(id, SEL))objc_msgSend)(gDMEditMenuKeyboardClass, sel_registerName("activeKeyboardSceneDelegate"))) || ![ksd isOnScreen]) why = MSBDEditMenuKeyboardOff;
        else if (!DMEditMenuAsk(w, "_isTextEffectsWindow")) why = MSBDEditMenuOtherBranch;
        else if (!MSBDEditMenuKeyboardUsable(kb = [ksd visibleInputViewFrameInView:c])) why = MSBDEditMenuKeyboardUnusable;
        else if (!MSBDEditMenuIsUIKits(uikit.bottom, safe = c.safeAreaInsets.bottom, maxY = CGRectGetMaxY(c.bounds), CGRectGetMinY(kb))) why = MSBDEditMenuNotUIKits;
        else if (!MSBDEditMenuKeyboardUsable(kbIn = [space convertRect:kb toCoordinateSpace:c])) why = MSBDEditMenuKeyboardUnusable;
        else {
            mine.bottom = MSBDEditMenuBottom(safe, maxY, CGRectGetMinY(kbIn));
            DM_FEATURE_MARK("edit-menu-room");
        }
    } @catch (NSException *e) { return uikit; }
#if DEBUG
    DMEditMenuNote(c, why, uikit, mine, kb, kbIn);
#else
    (void)why;   // (the case is only named in a DEBUG line)
#endif
    return mine;
}
// The pass-throughs, one per shape: UIKit's method first (or whoever hooked it before us), then the decision. Transparent for the crash guard.
static UIEdgeInsets (*o_DMEditMenuInsets16)(id, SEL);
static UIEdgeInsets DMEditMenuInsets16(id self, SEL _cmd) {
    UIEdgeInsets uikit = o_DMEditMenuInsets16(self, _cmd);
    return DMEditMenuRoom(self, uikit, nil);
}
static UIEdgeInsets (*o_DMEditMenuInsets18)(id, SEL, id);
static UIEdgeInsets DMEditMenuInsets18(id self, SEL _cmd, id configuration) {
    UIEdgeInsets uikit = o_DMEditMenuInsets18(self, _cmd, configuration);
    return DMEditMenuRoom(self, uikit, configuration);
}
// The method where the class has it itself, not from its superclass: the one place to hook it (iOS 18's _UIEditMenuContentPresentation is a
// _UIEditMenuPresentation).
static Method DMEditMenuOwnMethod(Class c, SEL s) {
    Method m = c ? class_getInstanceMethod(c, s) : NULL;
    Class up = c ? class_getSuperclass(c) : Nil;
    return m && (!up || class_getInstanceMethod(up, s) != m) ? m : NULL;
}
// At SpringBoard's start (StatusBar.x %ctor, with the Mac status bar): UIKit's calls the fix makes, each with the shape it calls them with, then
// each shape of the method, where one of the two classes has it itself, with its own type encoding: iPadOS 16's (_UIEditMenuPresentation, no
// argument), the iOS 18 code base's (_UIEditMenuContentPresentation, the configuration), and 17's (read on no Mac here: one of the two, on
// either class), each shape hooked once. Not after a crash in it (the piece on the guard's skip list).
__attribute__((noinline)) static void DMEditMenuRoomInit(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    if (MSBDCrashSkipped(MSBD_EDIT_MENU_PIECE)) { DMLog(@"[editmenu] off after a crash in it (the crash guard's piece editMenuRoom): UIKit's own edit menu room"); return; }
    NSString *obj = DMSMExpect(@encode(id), NULL), *yes = DMSMExpect(@encode(BOOL), NULL), *rect = DMSMExpect(@encode(CGRect), @encode(id), NULL);
    Class ksd = objc_getClass("UIKeyboardSceneDelegate"), win = objc_getClass("UIWindow");
    struct { Class c; const char *sel; BOOL meta; NSString *want; } calls[] = {
        { ksd, "activeKeyboardSceneDelegate", YES, obj }, { ksd, "isOnScreen", NO, yes }, { ksd, "visibleInputViewFrameInView:", NO, rect },
        { win, "_isRemoteKeyboardWindow", NO, yes }, { win, "_isTextEffectsWindow", NO, yes }, { win, "windowScene", NO, obj },
    };
    for (size_t i = 0; i < sizeof(calls) / sizeof(calls[0]); i++) {
        Method m = !calls[i].c ? NULL : calls[i].meta ? class_getClassMethod(calls[i].c, sel_registerName(calls[i].sel)) : class_getInstanceMethod(calls[i].c, sel_registerName(calls[i].sel));
        if (!m || ![DMSMSigOfMethod(m) isEqualToString:calls[i].want]) {
            DMLog([NSString stringWithFormat:@"[editmenu] %s is %s here: UIKit's own edit menu room", calls[i].sel, m ? method_getTypeEncoding(m) : "missing"]);
            return;
        }
    }
    gDMEditMenuKeyboardClass = ksd; gDMEditMenuSigObj = obj; gDMEditMenuSigBool = yes;
    Class classes[2] = { objc_getClass("_UIEditMenuPresentation"), objc_getClass("_UIEditMenuContentPresentation") };
    SEL s16 = sel_registerName("_preferredContentInsetsForContainerView"), s18 = sel_registerName("_preferredContentInsetsForContainerViewWithConfiguration:");
    NSString *want16 = DMSMExpect(@encode(UIEdgeInsets), NULL), *want18 = DMSMExpect(@encode(UIEdgeInsets), @encode(id), NULL);
    NSMutableArray<NSString *> *found = [NSMutableArray array];
    for (int i = 0; i < 2; i++) for (int k = 0; k < 2; k++) {
        SEL s = k ? s18 : s16;
        Method m = DMEditMenuOwnMethod(classes[i], s);
        if (!m) continue;
        BOOL shape = [DMSMSigOfMethod(m) isEqualToString:k ? want18 : want16], first = k ? !o_DMEditMenuInsets18 : !o_DMEditMenuInsets16;
        if (shape && first && !k) MSHookMessageEx(classes[i], s, (IMP)DMEditMenuInsets16, (IMP *)&o_DMEditMenuInsets16);
        if (shape && first && k) MSHookMessageEx(classes[i], s, (IMP)DMEditMenuInsets18, (IMP *)&o_DMEditMenuInsets18);
        [found addObject:[NSString stringWithFormat:@"-[%s %s] %@", class_getName(classes[i]), sel_getName(s), !shape ? [NSString stringWithFormat:@"of another shape (%s): not hooked", method_getTypeEncoding(m)]
                          : !first ? @"its shape hooked already" : (k ? (void *)o_DMEditMenuInsets18 : (void *)o_DMEditMenuInsets16) ? @"hooked" : @"NOT hooked"]];
    }
    if (o_DMEditMenuInsets16 || o_DMEditMenuInsets18) DM_FEATURE_MARK("edit-menu-room-hook");
    DMLog([NSString stringWithFormat:@"[editmenu] the edit menu's keyboard room in one space: %@", found.count ? [found componentsJoinedByString:@"; "] : @"none of UIKit's shapes here: UIKit's own"]);
}
// ==== END SECTION: EditMenuRoom.h ====

static void DMNativeMenuBarChanged(void) { for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout]; }
// A row of the bar's Finder menus: it acts on f, the Finder window the menu was opened for (Finder.h DMFinderMenuWindow), while that is still open
// and not minimized -- never on a Finder window looked up when it fires, which could be one minimized behind TextEdit (audit M7 of 1.8.7.2). No
// window: greyed.
static DMRow *DMFinderRow(NSString *title, NSString *keys, DMFinderWindow *f, BOOL enabled, void (^h)(DMFinderWindow *f)) {
    __weak DMFinderWindow *wf = f;
    DMRow *r = [[DMRow alloc] initWithTitle:title enabled:enabled && f != nil handler:DMCloseThen(^{
        DMFinderWindow *w = wf;
        if (DMFinderMenuCanAct(w)) h(w);
        else DMLog([NSString stringWithFormat:@"[finder] %@: its Finder window was closed or minimized meanwhile, nothing done", title]);
    })];
    r.hint = keys;
    return r;
}
MSBD_MENU_BAR_SHARED void DMOpenFinderFileMenu(UIButton *btn) {
    if (DMTitleTapWithMenuOpen(btn)) return;
    DMFinderWindow *f = DMFinderMenuWindow(); BOOL sel = [f dm_selectedItem] != nil;
    BOOL change = sel && [f dm_canChangeSelection], here = f && [f dm_canWriteHere], inTrash = f && DMFinderInOwnTrash(f.path);   // (read-only places: greyed, as on a Mac)
    NSArray *items = @[
        [[DMRow alloc] initWithTitle:@"New Finder Window" enabled:YES handler:DMCloseThen(^{ DMFinderOpen(nil, YES); })],
        DMFinderRow(@"New Folder", @"⇧⌘N", f, here, ^(DMFinderWindow *w) { [w dm_newFolder]; }),
        DMFinderRow([f dm_selectedItems].count > 1 ? [NSString stringWithFormat:@"New Folder with Selection (%lu Items)", (unsigned long)[f dm_selectedItems].count] : @"New Folder with Selection", @"⌃⌘N", f, sel && [f dm_canGroup], ^(DMFinderWindow *w) { [w dm_groupSelected]; }),
        DMFinderRow(@"New Text File", nil, f, here, ^(DMFinderWindow *w) { [w dm_newTextFile]; }),
        [NSNull null],
        DMFinderRow(@"Open", @"⌘O", f, sel, ^(DMFinderWindow *w) { [w dm_openSelected]; }),
        DMFinderRow(@"Quick Look", @"Space", f, sel, ^(DMFinderWindow *w) { [w dm_quickLookSelected]; }),
        DMFinderRow(@"Get Info", @"⌘I", f, sel, ^(DMFinderWindow *w) { [w dm_infoSelected]; }),
        [f dm_selectedItems].count > 1 ? DMFinderRow([NSString stringWithFormat:@"Rename %lu Items…", (unsigned long)[f dm_selectedItems].count], nil, f, change, ^(DMFinderWindow *w) { [w dm_renameManySelected]; })
            : DMFinderRow(@"Rename", @"\u21A9\uFE0E", f, change, ^(DMFinderWindow *w) { [w dm_renameSelected]; }),
        DMFinderRow(@"Duplicate", @"⌘D", f, sel && here, ^(DMFinderWindow *w) { [w dm_duplicateSelected]; }),
#if MSBD_ARCHIVES_SHIPPED
        DMFinderRow(@"Compress", nil, f, sel && [f dm_canCompressSelected], ^(DMFinderWindow *w) { [w dm_compressSelected]; }),
#endif
        DMFinderRow(@"Make Alias", @"⌃⌘A", f, sel && [f dm_canMakeAlias], ^(DMFinderWindow *w) { [w dm_makeAliases]; }),
        DMFinderRow(@"Show Original", @"⌘R", f, sel && [f dm_canShowOriginal], ^(DMFinderWindow *w) { [w dm_showOriginal]; }),
        [NSNull null],
        inTrash ? DMFinderRow(@"Put Back", @"⌘⌫", f, sel, ^(DMFinderWindow *w) { [w dm_trashSelected]; })
                : DMFinderRow(@"Move to Trash", @"⌘⌫", f, change, ^(DMFinderWindow *w) { [w dm_trashSelected]; }),
        [NSNull null],
        DMFinderRow(@"Close Window", @"⌘W", f, f != nil, ^(DMFinderWindow *w) { [w close]; }),
    ];
    items = DMDriveEjectMenuWith(items, f);   // (1.7.3: Eject after Move to Trash, where this iPadOS can eject -- DriveEject.h)
    DMPresentMenu(btn, kFileLabelKey, kFilePillKey, items);
}
// The Window menu while a native window is active: Minimize / Zoom / Minimize All Windows, the same layouts as for app windows (placed in the
// desktop above the Dock), and the native windows by name -- a minimized one comes back from here.
static void DMOpenNativeWindowMenu(UIButton *btn) {
    DMNativeWindow *w = DMNativeActiveApp();
    NSArray<DMNativeWindow *> *all = [gNativeWindows copy] ?: @[];
    BOOL there = NO;   // (opened on an external display's bar: that display's windows of ours)
#if MSBD_EXT15
    if (DM_DISPDESK && MSBDDeskIsView(btn)) { there = YES; w = MSBDDisplayWinActiveNow(); all = MSBDDisplayWinList(); }
#endif
    NSMutableArray *items = [NSMutableArray array];
    // (174: a row that would do nothing to this window -- Minimize of one that has none, Zoom or a sizing layout of one of a fixed size -- is greyed,
    //  as a Mac's Window menu has them for About This Mac; AboutWindowMove.h MSBDOwnWindowLayoutAllowed)
    DMRow *(^RE)(NSString *, NSString *, BOOL, dispatch_block_t) = ^DMRow *(NSString *t, NSString *k, BOOL can, dispatch_block_t h) { DMRow *r = [[DMRow alloc] initWithTitle:t enabled:w != nil && can handler:DMCloseThen(h)]; r.hint = k; return r; };
    DMRow *(^R)(NSString *, NSString *, dispatch_block_t) = ^DMRow *(NSString *t, NSString *k, dispatch_block_t h) { return RE(t, k, YES, h); };
    [items addObject:RE(@"Minimize", @"⌘M", w.minimizable, ^{ [w minimize]; })];
    [items addObject:RE(@"Zoom", nil, w.resizable, ^{ [w zoom]; })];
    [items addObject:DMMinimizeAllRowFor(btn)];
    [items addObject:[NSNull null]];
    NSArray *sections = @[ @[ @[@"Fill Screen", @"fill"], @[@"Center", @"center"] ],
                           @[ @[@"Left Half", @"left"], @[@"Right Half", @"right"], @[@"Top Half", @"top"], @[@"Bottom Half", @"bottom"] ],
                           @[ @[@"Top Left", @"topleft"], @[@"Top Right", @"topright"], @[@"Bottom Left", @"bottomleft"], @[@"Bottom Right", @"bottomright"] ] ];
    for (NSArray *sec in sections) {
        for (NSArray *e in sec) {
            NSString *name = e[1];
            [items addObject:RE(e[0], nil, MSBDOwnWindowLayoutAllowed(w.resizable, name.UTF8String), ^{ DMNativeLayout(w, name); })];   // (WindowAPI.h: also the window API's and the window keys')
        }
        [items addObject:[NSNull null]];
    }
    if (!there) [items addObject:R(@"Bring All to Front", nil, ^{ DMNativeBringAllToFront(w); })];
    // (the Recent Windows Strip, 1.8.8.4: the same rows as the engines' Window menu -- Move to Strip, this window into it, as its Minimize with the
    //  switch on; Show Recent Windows, the strip stepped aside brought out over the windows)
    if (w && !there && DMRStripOn()) [items addObject:RE(@"Move to Strip", nil, w.minimizable, ^{ [w minimize]; })];
    if (!there && DMRStripMenuOffered()) [items addObject:[[DMRow alloc] initWithTitle:@"Show Recent Windows" enabled:YES handler:DMCloseThen(^{ DMRStripMenuReveal(); })]];
    if (items.lastObject != [NSNull null]) [items addObject:[NSNull null]];
    for (DMNativeWindow *x in all) {
        DMRow *r = [[DMRow alloc] initWithTitle:x.title ?: @"Finder" enabled:YES handler:DMCloseThen(^{ [x show]; })];
        r.checked = x == w;
        [items addObject:r];
    }
    DMPresentMenu(btn, kWinLabelKey, kWinPillKey, items);
}
MSBD_MENU_BAR_SHARED void DMOpenFinderViewMenu(UIButton *btn) {
    if (DMTitleTapWithMenuOpen(btn)) return;
#if MSBD_EXT15
    if (DM_DISPDESK && MSBDDeskIsView(btn)) { DMFinderDesktopViewMenuOpen(btn); return; }   // (an external display's bar: its View menu is that display's desktop's, whatever is in front on the iPad)
#endif
    DMFinderWindow *f = DMFinderMenuWindow();
    NSMutableArray *items = [NSMutableArray arrayWithArray:@[
        DMFinderRow(@"as Icons", @"⌘1", f, f != nil, ^(DMFinderWindow *w) { [w dm_setIcons:YES]; }),
        DMFinderRow(@"as List", @"⌘2", f, f != nil, ^(DMFinderWindow *w) { [w dm_setIcons:NO]; }),
        [NSNull null],
    ]];
#ifdef MSBD_LOCK_FIRST_PAGE_MENU_ROW
    MSBD_LOCK_FIRST_PAGE_MENU_ROW(items, btn);
#endif
    // Sort By (1.8.4.2 item 4): the front window's folder, its choice ticked; the list's and the icons' alike. Our bar menus have no submenus, so
    // its keys are a group under a "Sort By" heading (the window's own menu on empty space has the Mac's Sort By submenu, Finder.h).
    [items addObject:[[DMRow alloc] initWithTitle:@"Sort By" enabled:NO handler:nil]];
    MSBDSortChoice now = f ? [f dm_sort] : kMSBDSortDefault;
    for (int k = 0; k < MSBD_SORT_MENU_COUNT; k++) {
        int key = kMSBDSortMenuKeys[k];
        DMRow *r = DMFinderRow(@(MSBDSortTitle(key)), nil, f, f != nil, ^(DMFinderWindow *w) { [w dm_sortBy:key]; });
        r.checked = f != nil && now.key == key;
        [items addObject:r];
    }
    [items addObject:[NSNull null]];
    [items addObject:DMFinderRow([f dm_showsHidden] ? @"Hide Hidden Files" : @"Show Hidden Files", @"⇧⌘.", f, f != nil, ^(DMFinderWindow *w) { [w dm_toggleHidden]; })];
    DMPresentMenu(btn, kViewLabelKey, kViewPillKey, items);
}
MSBD_MENU_BAR_SHARED NSString *DMNativeActiveAppName(void) { return DMNativeActiveApp().appName; }

// The Finder window a bar's Finder menu is about: the one in front on its own display (649: Empty Trash there turned the iPad's window to the Trash).
static DMFinderWindow *DMFinderFrontForBar(UIView *bar) {
#if MSBD_EXT15
    if (DM_DISPDESK && MSBDDeskIsView(bar)) return MSBDFinderFrontOnDisplay();
#endif
    return DMFinderFront();
}
static void DMOpenFinderMenu(UIButton *btn) {
    NSMutableArray *finder = [NSMutableArray array];
    if (gFinderOn) [finder addObject:[[DMRow alloc] initWithTitle:@"New Finder Window" enabled:YES handler:DMCloseThen(^{ DMFinderOpen(nil, YES); })]];
    __weak UIView *bar = btn;
    if (DMFinderFrontForBar(btn)) { DMRow *empty = [[DMRow alloc] initWithTitle:@"Empty Trash…" enabled:YES handler:DMCloseThen(^{ DMFinderWindow *f = bar ? DMFinderFrontForBar(bar) : nil; [f go:kFinderTrash]; [f emptyTrash]; })];
        empty.hint = @"⇧⌘⌫"; [finder addObject:empty];
    }
    {
#if MSBD_EXT15
        DMRow *pinRow = (DM_EXT15 && MSBExt15IsTVView(btn)) ? nil : DMWindowPinMenuRow(nil, NO);
#else
        DMRow *pinRow = DMWindowPinMenuRow(nil, NO);
#endif
        if (pinRow) [finder addObject:pinRow];
    }
    NSMutableArray *apps = [NSMutableArray array];
    for (NSString *bid in @[@"com.tigisoftware.Filza", @"com.apple.DocumentsApp"]) {
        if (!DMAppInstalled(bid) || [MSBDSystemHiddenApps() containsObject:bid]) continue;   // only what is really on this iPad, and not hidden with Face ID (D54)
        [apps addObject:[[DMRow alloc] initWithTitle:DMCall(DMProxyForBundle(bid), @"localizedName") enabled:YES
                                             handler:DMCloseThen(^{ DMOpenApp(bid); })]];
    }
    NSMutableArray *jailbreak = [NSMutableArray array];
    NSString *folderName = nil;
    id jbFolder = DMFindJailbreakFolderIcon(&folderName);
    if (jbFolder) {
        [jailbreak addObject:[[DMRow alloc] initWithTitle:folderName.length ? folderName : @"Jailbreak" enabled:YES
                                                  handler:DMCloseThen(^{ DMOpenJailbreakFolder(); })]];
    } else if (DMAppInstalled(@"com.opa334.TrollStore") && ![MSBDSystemHiddenApps() containsObject:@"com.opa334.TrollStore"]) {
        [jailbreak addObject:[[DMRow alloc] initWithTitle:DMCall(DMProxyForBundle(@"com.opa334.TrollStore"), @"localizedName") enabled:YES
                                                  handler:DMCloseThen(^{ DMOpenApp(@"com.opa334.TrollStore"); })]];
    }
    // the Home Screen folders attached to this menu (their Haptic Touch menu's "Show in Finder Menu"): with the jailbreak folder, after it -- folders
    // together, TrollStore's row (an app) in its own section before them
    NSArray<DMRow *> *folders = DMFFRows(jbFolder);
    NSMutableArray *items = [NSMutableArray arrayWithArray:finder];
    for (NSArray *section in @[apps, jailbreak, folders]) {
        if (!section.count) continue;
        if (items.count && !(section == folders && jbFolder)) [items addObject:[NSNull null]];
        [items addObjectsFromArray:section];
    }
    if (!items.count) [items addObject:[[DMRow alloc] initWithTitle:@"Nothing to open" enabled:NO handler:nil]];
    DMPresentMenu(btn, kAppLabelKey, kAppPillKey, items);
    DMLog([NSString stringWithFormat:@"[finder] menu opened with %lu items (%lu attached folders)", (unsigned long)items.count, (unsigned long)folders.count]);
}

// (B69 D: the Edit menu of another display's bar -- its keys go to the active app, so that bar's window is made the active one first, gDMRowsBarKey; the
//  other engines can't make a TV's app active: greyed, gDMRowsBarStuck. Set only while that menu makes its rows)
static NSString *gDMRowsBarKey = nil;
static BOOL gDMRowsBarStuck = NO;
static DMRow *DMShortcutRow(NSString *title, NSString *hint, BOOL enabled, uint32_t usage, BOOL shift) {
    enabled = enabled && DMHardwareKeyboardAttached() && !gDMRowsBarStuck;   // these rows press keys for the app; without a hardware keyboard that would disturb its on-screen keyboard
    NSString *barKey = gDMRowsBarKey;
    DMRow *row = [[DMRow alloc] initWithTitle:title enabled:enabled handler:DMCloseThen(^{ if (barKey) DMBarFrontWhenActive(barKey, YES, ^{ DMSendShortcut(usage, shift); }); else DMSendShortcut(usage, shift); })];
    row.hint = hint;
    return row;
}

// The Edit menu while a Finder window is active: Finder's own Undo, Copy and Paste of files (a Mac Finder's Edit menu), not the app behind it.
static void DMOpenFinderEditMenu(UIButton *btn, DMFinderWindow *f) {
    NSArray *items = @[
        DMFinderRow([f dm_undoTitle], @"⌘Z", f, [f dm_canUndo], ^(DMFinderWindow *w) { [w dm_undo]; }),
        DMFinderRow([f dm_redoTitle], @"⇧⌘Z", f, [f dm_canRedo], ^(DMFinderWindow *w) { [w dm_redo]; }),
        [NSNull null],
        [[DMRow alloc] initWithTitle:@"Cut" enabled:NO handler:nil],
        DMFinderRow(@"Copy", @"⌘C", f, [f dm_selectedItem] != nil, ^(DMFinderWindow *w) { [w dm_keyCopy:nil]; }),
        DMFinderRow(gFinderClipboard.count > 1 ? [NSString stringWithFormat:@"Paste %lu Items", (unsigned long)gFinderClipboard.count] : @"Paste Item", @"⌘V", f, gFinderClipboard.count && [f dm_canWriteHere], ^(DMFinderWindow *w) { [w dm_keyPaste:nil]; }),
        DMFinderRow(gFinderClipboard.count > 1 ? [NSString stringWithFormat:@"Move %lu Items Here", (unsigned long)gFinderClipboard.count] : @"Move Item Here", @"⌥⌘V", f, [f dm_canMoveHere], ^(DMFinderWindow *w) { [w dm_moveHere]; }),
        [NSNull null],
        DMFinderRow(@"Find…", @"⌘F", f, YES, ^(DMFinderWindow *w) { [w dm_keyFind:nil]; }),
    ];
    DMPresentMenu(btn, kEditLabelKey, kEditPillKey, items);
    DMLog(@"[edit] Finder's Edit menu opened");
}
static UIResponder *DMFirstResponderInWindow(UIWindow *win) {
    if (!win) return nil;
    UIResponder *fr = nil;
    @try { fr = [win valueForKey:@"firstResponder"]; } @catch (id e) { fr = nil; }
    if ([fr isKindOfClass:[UIResponder class]]) return fr;
    NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:win];
    int seen = 0;
    while (q.count && seen < 1024) {
        UIView *v = q.firstObject; [q removeObjectAtIndex:0]; seen++;
        if (v.isFirstResponder) return v;
        if (!v.hidden) [q addObjectsFromArray:v.subviews];
    }
    return nil;
}

static void DMOpenNativeEditMenu(UIButton *btn, DMNativeWindow *nw, BOOL hasClip) {
    UIResponder *fr = DMFirstResponderInWindow(nw.window ?: gNativeLayer);
    if ([fr isKindOfClass:[UIView class]] && ![(UIView *)fr isDescendantOfView:nw]) fr = nil;
    MSBDEditProbes p = {0};
    if (fr && [fr conformsToProtocol:@protocol(UITextInput)]) {
        p.isTextInput = YES;
        if ([fr isKindOfClass:[UITextField class]]) {
            UITextField *tf = (UITextField *)fr;
            p.isStandardText = YES; p.isEditable = tf.isEnabled && !tf.hidden; p.isSecure = tf.isSecureTextEntry; p.hasText = tf.text.length > 0;
        } else if ([fr isKindOfClass:[UITextView class]]) {
            UITextView *tv = (UITextView *)fr;
            p.isStandardText = YES; p.isEditable = tv.isEditable && !tv.hidden; p.isSecure = tv.isSecureTextEntry; p.hasText = tv.text.length > 0;
        }
        @try {
            UITextRange *sel = ((id<UITextInput>)fr).selectedTextRange;
            p.hasSelection = sel && !sel.isEmpty;
        } @catch (id e) {}
    }
    NSUndoManager *um = nil;
    @try { um = fr.undoManager; } @catch (id e) { um = nil; }
    if (um) { p.hasUndoManager = YES; @try { p.umCanUndo = um.canUndo; p.umCanRedo = um.canRedo; } @catch (id e) {} }
    BOOL isAM = [nw isKindOfClass:[DMActivityMonitorWindow class]];
    p.hasFind = isAM;
    uint32_t mask = MSBDEditEffectiveMask(true, MSBDEditMaskFromProbes(p), hasClip, false, true);
    __weak UIResponder *wfr = fr;
    __weak DMNativeWindow *wnw = nw;
    DMRow *(^mk)(NSString *, NSString *, uint32_t, dispatch_block_t) = ^DMRow *(NSString *t, NSString *h, uint32_t bit, dispatch_block_t act) {
        DMRow *r = [[DMRow alloc] initWithTitle:t enabled:(mask & bit) != 0 handler:DMCloseThen(act)];
        r.hint = h;
        return r;
    };
    NSArray *items = @[
        mk(@"Undo", @"⌘Z", kMSBDEditUndo, ^{ @try { [wfr.undoManager undo]; } @catch (id e) {} }),
        mk(@"Redo", @"⇧⌘Z", kMSBDEditRedo, ^{ @try { [wfr.undoManager redo]; } @catch (id e) {} }),
        [NSNull null],
        mk(@"Cut", @"⌘X", kMSBDEditCut, ^{ @try { UIResponder *r = wfr; if ([r respondsToSelector:@selector(cut:)]) { [(id)r cut:nil]; DMNoteOwnPasteboardCopy(); } } @catch (id e) {} }),
        mk(@"Copy", @"⌘C", kMSBDEditCopy, ^{ @try { UIResponder *r = wfr; if ([r respondsToSelector:@selector(copy:)]) { [(id)r copy:nil]; DMNoteOwnPasteboardCopy(); } } @catch (id e) {} }),
        mk(@"Paste", @"⌘V", kMSBDEditPaste, ^{ @try { UIResponder *r = wfr; if ([r respondsToSelector:@selector(paste:)]) [(id)r paste:nil]; } @catch (id e) {} }),
        mk(@"Select All", @"⌘A", kMSBDEditSelectAll, ^{ @try { UIResponder *r = wfr; if ([r respondsToSelector:@selector(selectAll:)]) [(id)r selectAll:nil]; } @catch (id e) {} }),
        [NSNull null],
        mk(@"Find…", @"⌘F", kMSBDEditFind, ^{ DMNativeWindow *w = wnw; if ([w isKindOfClass:[DMActivityMonitorWindow class]]) [(DMActivityMonitorWindow *)w dm_focusSearch]; }),
        [NSNull null],
        [[DMRow alloc] initWithTitle:DMClipboardSummary() enabled:NO handler:nil],
        [[DMRow alloc] initWithTitle:@"Clear Clipboard" enabled:hasClip handler:DMCloseThen(^{
            [UIPasteboard generalPasteboard].items = @[];
            DMLog(@"[edit] clipboard cleared");
        })],
    ];
    DMPresentMenu(btn, kEditLabelKey, kEditPillKey, items);
    DMLog([NSString stringWithFormat:@"[edit] native Edit menu opened for %@ (mask 0x%02x)", nw.appName ?: nw.title, mask]);
}

static dispatch_queue_t DMEditPasteQueue(void);
static void DMEditLiveAnswer(NSString *b, uint32_t seq, uint64_t w);
static uint32_t gDMEditLiveSeq;

// Scene-action sender to active client scenes (common/AppBridgeRoute.h): selects the window's scene (else FrontBoard's active foreground scene for
// that bundle), verifies clientProcess.bundleIdentifier, -isValid and -isActive on every send.
static NSString *DMSceneClientBundle(id scene) {
    id proc = nil, b = nil;
    @try { proc = [scene respondsToSelector:NSSelectorFromString(@"clientProcess")] ? [scene valueForKey:@"clientProcess"] : nil;
           b = [proc respondsToSelector:NSSelectorFromString(@"bundleIdentifier")] ? [proc valueForKey:@"bundleIdentifier"] : nil; } @catch (id e) { b = nil; }
    return [b isKindOfClass:[NSString class]] ? b : nil;
}
static int DMSceneClientPid(id scene, NSString *bundleID) {
    SEL pidSel = NSSelectorFromString(@"pid");
    @try {
        id proc = [scene respondsToSelector:NSSelectorFromString(@"clientProcess")] ? [scene valueForKey:@"clientProcess"] : nil;
        if (proc && [proc respondsToSelector:pidSel]) {
            int p = ((int (*)(id, SEL))objc_msgSend)(proc, pidSel);
            if (p > 0) return p;
        }
        if (bundleID.length) {
            SBApplication *app = DMAppForBundle(bundleID);
            id ps = [app respondsToSelector:NSSelectorFromString(@"processState")] ? DMCall(app, @"processState") : nil;
            if (ps && [ps respondsToSelector:pidSel]) {
                int p = ((int (*)(id, SEL))objc_msgSend)(ps, pidSel);
                if (p > 0) return p;
            }
        }
    } @catch (id e) {}
    return 0;
}
__attribute__((noinline)) static BOOL DMBridgeSceneOK(id scene, NSString *bundleID) {
    if (!scene || ![DMSceneClientBundle(scene) isEqualToString:bundleID]) return NO;
    BOOL valid = NO, active = NO;
    @try { valid = [scene respondsToSelector:@selector(isValid)] && ((BOOL (*)(id, SEL))objc_msgSend)(scene, @selector(isValid));
           active = [scene respondsToSelector:NSSelectorFromString(@"isActive")] && ((BOOL (*)(id, SEL))objc_msgSend)(scene, NSSelectorFromString(@"isActive")); } @catch (id e) { return NO; }
    return MSBDABMaySend(valid, active, [scene respondsToSelector:NSSelectorFromString(@"sendActions:")]);
}
__attribute__((noinline)) static id DMBridgeScene(NSString *bundleID) {
    if (!bundleID.length) return nil;
    id sc = DMSceneForBundle(bundleID);
    if (DMBridgeSceneOK(sc, bundleID)) return sc;
    sc = DMFrontBoardSceneForBundle(bundleID);
    return DMBridgeSceneOK(sc, bundleID) ? sc : nil;
}
static long DMBridgeInstallSec(void) {
    static long sec = 0; static dispatch_once_t once;
    dispatch_once(&once, ^{
        Dl_info info; memset(&info, 0, sizeof info);
        NSString *p = nil;
        if (dladdr((const void *)&DMBridgeInstallSec, &info) && info.dli_fname) {
            NSString *dir = [NSString stringWithUTF8String:info.dli_fname].stringByDeletingLastPathComponent;
            if (dir.length) p = [dir stringByAppendingPathComponent:@"MacAppBridge.dylib"];
        }
        struct stat st;
        if ((!p.length || stat(p.fileSystemRepresentation, &st) != 0) && stat("/var/jb/usr/lib/MacStatusBarAndDock/MacAppBridge.dylib", &st) != 0) return;
        sec = (long)st.st_ctimespec.tv_sec;
        if (sec <= 0) sec = (long)st.st_mtimespec.tv_sec;
    });
    return sec;
}
static long DMBridgeProcStartSec(int pid) {
    if (pid <= 0) return 0;
    static NSMutableDictionary<NSNumber *, NSNumber *> *cache;
    if (!cache) cache = [NSMutableDictionary dictionary];
    NSNumber *hit = cache[@(pid)];
    if (hit) return hit.longValue;
    struct kinfo_proc kp; size_t len = sizeof kp; int mib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_PID, pid };
    if (sysctl(mib, 4, &kp, &len, NULL, 0) != 0 || len == 0) return 0;
    long sec = (long)kp.kp_proc.p_starttime.tv_sec;
    if (sec > 0) {
        if (cache.count > 256) [cache removeAllObjects];
        cache[@(pid)] = @(sec);
    }
    return sec;
}

// ---- BEGIN PRE-UPDATE PROCESS COMPAT ----
// Apps already running when an update installs still have the pre-update dylib in memory until they exit. Only a process whose kernel start time
// predates the installed dylib's ctime AND whose BSAction probe returned without MSBD_AB_MAGIC is served here; post-install processes and any
// process that answers MSBD_AB_MAGIC never enter this block.
static NSMutableSet<NSNumber *> *gDMBridgeModernPids;
static NSMutableSet<NSNumber *> *gDMBridgePreUpdatePids;
static NSMutableDictionary<NSString *, NSArray *> *gDMBridgePreMenusTokens;
static NSMutableDictionary<NSString *, void (^)(NSArray<NSNumber *> *, NSData *)> *gDMBridgePreMenusAnswers;

static void DMBridgePreUpdateRetireBundle(NSString *bundleID) {
    if (!bundleID.length) return;
    NSArray *entry = gDMBridgePreMenusTokens[bundleID];
    if (entry.count >= 2) notify_cancel([entry[1] intValue]);
    [gDMBridgePreMenusTokens removeObjectForKey:bundleID];
    [gDMBridgePreMenusAnswers removeObjectForKey:bundleID];
    NSString *dir = DMFDContainer(bundleID).path;
    if (dir.length) unlink([[[dir stringByAppendingPathComponent:@"tmp"] stringByAppendingPathComponent:@"msb-menus.plist"] fileSystemRepresentation]);
}
static void DMBridgePreUpdateSend(NSString *bundleID, int pid, long procSec, long installSec, bool routeAnswered,
                                  unsigned long channel, uint64_t word, NSData *data, dispatch_queue_t queue,
                                  void (^answer)(NSArray<NSNumber *> *reports, NSData *answerData)) {
    if (!bundleID.length || !MSBDABProcPredatesInstall(pid, procSec, installSec, routeAnswered)) return;
    uint32_t h = DMAMHash(bundleID);
    if (channel == MSBDABChanEditAsk) {
        static os_unfair_lock editLock = OS_UNFAIR_LOCK_INIT;
        static NSMutableDictionary<NSString *, NSNumber *> *askTokens, *stateTokens;
        int askTok = NOTIFY_TOKEN_INVALID, stateTok = NOTIFY_TOKEN_INVALID;
        os_unfair_lock_lock(&editLock);
        if (!askTokens) { askTokens = [NSMutableDictionary dictionary]; stateTokens = [NSMutableDictionary dictionary]; }
        if (askTokens[bundleID]) askTok = askTokens[bundleID].intValue;
        else {
            char n[96]; snprintf(n, sizeof n, "com.besiktasliseba.appbridge.editask.%08x", h);
            if (notify_register_check(n, &askTok) == NOTIFY_STATUS_OK) askTokens[bundleID] = @(askTok); else askTok = NOTIFY_TOKEN_INVALID;
        }
        if (stateTokens[bundleID]) stateTok = stateTokens[bundleID].intValue;
        else {
            char n[96]; snprintf(n, sizeof n, "com.besiktasliseba.appbridge.editstate.%08x", h);
            if (notify_register_check(n, &stateTok) == NOTIFY_STATUS_OK) stateTokens[bundleID] = @(stateTok); else stateTok = NOTIFY_TOKEN_INVALID;
        }
        os_unfair_lock_unlock(&editLock);
        NSString *b = [bundleID copy];
        void (^ensureReady)(void) = ^{
            static NSMutableDictionary<NSString *, NSArray *> *readyTokens;
            if (!readyTokens) readyTokens = [NSMutableDictionary dictionary];
            NSArray *cur = readyTokens[b];
            if (cur && [cur[0] intValue] == pid) return;
            if (cur.count >= 2) notify_cancel([cur[1] intValue]);
            char rn[96]; snprintf(rn, sizeof rn, "com.besiktasliseba.appbridge.editready.%08x", h);
            int rt = NOTIFY_TOKEN_INVALID;
            if (notify_register_dispatch(rn, &rt, dispatch_get_main_queue(), ^(int t) {
                (void)t;
                int livePid = DMSceneClientPid(DMBridgeScene(b), b);
                if (livePid > 0 && livePid != pid) return;
                uint64_t w = 0;
                if (stateTok != NOTIFY_TOKEN_INVALID && notify_get_state(stateTok, &w) == NOTIFY_STATUS_OK && w)
                    DMEditLiveAnswer(b, gDMEditLiveSeq, w);
            }) == NOTIFY_STATUS_OK) readyTokens[b] = @[@(pid), @(rt)];
        };
        if ([NSThread isMainThread]) ensureReady(); else dispatch_async(dispatch_get_main_queue(), ensureReady);
        uint64_t matchedWord = 0;
        if (askTok != NOTIFY_TOKEN_INVALID && stateTok != NOTIFY_TOKEN_INVALID) {
            notify_set_state(askTok, word);
            char askName[96]; snprintf(askName, sizeof askName, "com.besiktasliseba.appbridge.editask.%08x", h);
            notify_post(askName);
            uint32_t seq = MSBDEditAskSeq(word), dummy = 0;
            for (int i = 0; i < 6; i++) {
                usleep(400);
                uint64_t w = 0;
                if (notify_get_state(stateTok, &w) == NOTIFY_STATUS_OK && MSBDEditStateMatches(w, seq, pid, &dummy)) { matchedWord = w; break; }
            }
        }
        if (answer) {
            NSArray<NSNumber *> *rep = matchedWord ? @[@(matchedWord)] : @[];
            if (queue) dispatch_async(queue, ^{ answer(rep, nil); });
            else answer(rep, nil);
        }
        return;
    }
    if (![NSThread isMainThread]) return;
    if (channel == MSBDABChanMenusAsk) {
        if (!gDMBridgePreMenusTokens) { gDMBridgePreMenusTokens = [NSMutableDictionary dictionary]; gDMBridgePreMenusAnswers = [NSMutableDictionary dictionary]; }
        if (answer) gDMBridgePreMenusAnswers[bundleID] = [answer copy];
        NSArray *cur = gDMBridgePreMenusTokens[bundleID];
        if (!cur || [cur[0] intValue] != pid) {
            if (cur.count >= 2) notify_cancel([cur[1] intValue]);
            char ready[96]; snprintf(ready, sizeof ready, "com.besiktasliseba.appbridge.menusready.%08x", h);
            int tok = 0; NSString *b = [bundleID copy];
            if (notify_register_dispatch(ready, &tok, dispatch_get_main_queue(), ^(int t) {
                (void)t;
                int livePid = DMSceneClientPid(DMBridgeScene(b), b);
                if (livePid > 0 && livePid != pid) { DMBridgePreUpdateRetireBundle(b); return; }
                NSString *dir = DMFDContainer(b).path;
                NSString *path = dir.length ? [[dir stringByAppendingPathComponent:@"tmp"] stringByAppendingPathComponent:@"msb-menus.plist"] : nil;
                struct stat st;
                if (!path.length || stat(path.fileSystemRepresentation, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size <= 0 || st.st_size > MSBD_AB_MAX_DATA) return;
                NSDictionary *raw = [NSDictionary dictionaryWithContentsOfFile:path];
                if (![raw isKindOfClass:[NSDictionary class]] || ![raw[@"p"] isKindOfClass:[NSNumber class]] || [raw[@"p"] intValue] != pid) return;
                NSData *snap = [NSPropertyListSerialization dataWithPropertyList:raw format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
                void (^cb)(NSArray<NSNumber *> *, NSData *) = gDMBridgePreMenusAnswers[b];
                if (cb && snap.length) cb(@[], snap);
            }) == NOTIFY_STATUS_OK) gDMBridgePreMenusTokens[bundleID] = @[@(pid), @(tok)];
        }
        char name[96]; snprintf(name, sizeof name, "com.besiktasliseba.appbridge.menus.%08x", h);
        notify_post(name);
        return;
    }
    if (channel == MSBDABChanMenuAct) {
        static NSMutableDictionary<NSString *, NSNumber *> *tokens;
        if (!tokens) tokens = [NSMutableDictionary dictionary];
        char name[96]; snprintf(name, sizeof name, "com.besiktasliseba.appbridge.menuact.%08x", h);
        int tok = tokens[bundleID] ? tokens[bundleID].intValue : 0;
        if (!tokens[bundleID]) { if (notify_register_check(name, &tok) != NOTIFY_STATUS_OK) return; tokens[bundleID] = @(tok); }
        notify_set_state(tok, word);
        notify_post(name);
        return;
    }
    if (channel == MSBDABChanPaste) {
        if (data.length > 0 && data.length <= MSBD_AB_MAX_DATA) {
            NSString *s = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
            NSString *dir = DMFDContainer(bundleID).path;
            if (s.length > 0 && dir.length) {
                NSString *tmpDir = [dir stringByAppendingPathComponent:@"tmp"];
                mkdir(tmpDir.fileSystemRepresentation, 0700);
                NSString *p = [tmpDir stringByAppendingPathComponent:@"msb-paste.plist"];
                NSData *plist = [NSPropertyListSerialization dataWithPropertyList:@{@"s": s, @"t": @([[NSDate date] timeIntervalSince1970])} format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
                if ([plist writeToFile:p options:NSDataWritingAtomic | NSDataWritingFileProtectionCompleteUnlessOpen error:nil]) {
                    chmod(p.fileSystemRepresentation, 0600);
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), DMEditPasteQueue(), ^{ unlink(p.fileSystemRepresentation); });
                }
            }
        }
        char name[96]; snprintf(name, sizeof name, "com.besiktasliseba.appbridge.paste.%08x", h);
        notify_post(name);
        return;
    }
    if (channel == MSBDABChanFinderDrop) {
        static int repTok = 0; static uint32_t repHash = 0;
        static void (^repAnswer)(NSArray<NSNumber *> *, NSData *);
        int kind = MSBDABDropKind(word);
        NSString *dir = DMFDContainer(bundleID).path;
        NSString *tmpDir = dir.length ? [dir stringByAppendingPathComponent:@"tmp"] : nil;
        NSString *plistPath = tmpDir.length ? [tmpDir stringByAppendingPathComponent:@"msb-drop.plist"] : nil;
        if (kind == MSBDABDropLeft) {
            if (repTok) { notify_cancel(repTok); repTok = 0; }
            repAnswer = nil; repHash = 0;
            if (plistPath.length) unlink(plistPath.fileSystemRepresentation);
        } else if (kind == MSBDABDropOver || kind == MSBDABDrop) {
            if (data.length > 0 && data.length <= MSBD_AB_MAX_DATA && plistPath.length) {
                mkdir(tmpDir.fileSystemRepresentation, 0700);
                if ([data writeToFile:plistPath options:NSDataWritingAtomic error:nil]) chmod(plistPath.fileSystemRepresentation, 0600);
            }
            repHash = h; repAnswer = [answer copy];
            if (!repTok) {
                NSString *pp = [plistPath copy];
                notify_register_dispatch("com.besiktasliseba.appbridge.report", &repTok, dispatch_get_main_queue(), ^(int t) {
                    uint64_t st = 0; notify_get_state(t, &st);
                    uint32_t rh = (uint32_t)(st >> 32), rk = (uint32_t)((st >> 24) & 0xFF), rv = (uint32_t)(st & 0xFFFFFF);
                    if (rh != repHash || !repAnswer) return;
                    void (^cb)(NSArray<NSNumber *> *, NSData *) = repAnswer;
                    cb(@[@(MSBDABReportWord(rk, rv))], nil);
                    if (rk == MSBDABRepDropped && repTok) {
                        notify_cancel(repTok); repTok = 0; repAnswer = nil; repHash = 0;
                        if (pp.length) unlink(pp.fileSystemRepresentation);
                    }
                });
            }
            if (kind == MSBDABDrop) {
                NSString *pp = [plistPath copy];
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(6.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    if (repHash == h) {
                        if (repTok) { notify_cancel(repTok); repTok = 0; }
                        repAnswer = nil; repHash = 0;
                        if (pp.length) unlink(pp.fileSystemRepresentation);
                    }
                });
            }
        }
        char name[96]; snprintf(name, sizeof name, "com.besiktasliseba.appbridge.tvtap.%08x", h);
        int t = 0; if (notify_register_check(name, &t) != NOTIFY_STATUS_OK) return;
        static uint8_t seq; seq = (uint8_t)(seq % 255 + 1);
        notify_set_state(t, (word & 0xFFFFFFFFFFFFFFULL) | ((uint64_t)seq << 56));
        notify_post(name); notify_cancel(t);
        return;
    }
    const char *verb = MSBDABPreUpdateVerb(channel);
    if (verb) {
        char name[96]; snprintf(name, sizeof name, "com.besiktasliseba.appbridge.%s.%08x", verb, h);
        notify_post(name);
    }
}
// ---- END PRE-UPDATE PROCESS COMPAT ----

__attribute__((noinline)) static BOOL DMBridgeSendTo(id scene, NSString *bundleID, unsigned long channel, uint64_t word, NSData *data, dispatch_queue_t queue, void (^answer)(NSArray<NSNumber *> *reports, NSData *answerData)) {
    if (!scene || !DMBridgeSceneOK(scene, bundleID)) {
        static CFTimeInterval saidAt; CFTimeInterval now = CACurrentMediaTime();
        if (now - saidAt > 2.0) { saidAt = now; DMLog([NSString stringWithFormat:@"[appbridge] channel %lu to %@: not sent (no valid, active scene of it)", channel, bundleID]); }
        return NO;
    }
    int pid = DMSceneClientPid(scene, bundleID);
    if (!gDMBridgeModernPids) { gDMBridgeModernPids = [NSMutableSet set]; gDMBridgePreUpdatePids = [NSMutableSet set]; }
    BOOL modern = pid > 0 && [gDMBridgeModernPids containsObject:@(pid)];
    BOOL knownPre = !modern && pid > 0 && [gDMBridgePreUpdatePids containsObject:@(pid)];
    long procSec = (!modern && !knownPre) ? DMBridgeProcStartSec(pid) : 0;
    long instSec = (!modern && !knownPre && procSec > 0) ? DMBridgeInstallSec() : 0;
    BOOL mayPredate = !modern && !knownPre && MSBDABProcPredatesInstall(pid, procSec, instSec, false);
    if (!knownPre && !mayPredate) {
        if (gDMBridgePreMenusTokens[bundleID]) DMBridgePreUpdateRetireBundle(bundleID);
        BOOL sent = MSBDABSend(scene, channel, word, data, nil, nil, queue, answer);
        if (sent && channel != MSBDABChanFinderDrop && channel != MSBDABChanEditAsk && channel != MSBDABChanMenusAsk)
            DMLog([NSString stringWithFormat:@"[appbridge] channel %lu asked of %@", channel, bundleID]);
        return sent;
    }
    if (knownPre) {
        DMBridgePreUpdateSend(bundleID, pid, DMBridgeProcStartSec(pid), DMBridgeInstallSec(), modern, channel, word, data, queue, answer);
        return YES;
    }
    NSString *b = [bundleID copy];
    NSData *dcopy = [data copy];
    BOOL bgQueue = queue != nil && queue != dispatch_get_main_queue();
    double probeWait = channel == MSBDABChanEditAsk ? 0.08 : 0.25;
    dispatch_queue_t probeQueue = bgQueue ? queue : dispatch_get_main_queue();
    return MSBDABSendEx(scene, channel, word, data, nil, nil, YES, probeWait, probeQueue, ^(BOOL ours, NSArray<NSNumber *> *r, NSData *ad) {
        if (ours) {
            void (^mark)(void) = ^{ [gDMBridgeModernPids addObject:@(pid)]; [gDMBridgePreUpdatePids removeObject:@(pid)]; if (gDMBridgePreMenusTokens[b]) DMBridgePreUpdateRetireBundle(b); };
            if ([NSThread isMainThread]) mark(); else dispatch_async(dispatch_get_main_queue(), mark);
            if (answer) {
                if (queue && !bgQueue) dispatch_async(queue, ^{ answer(r, ad); });
                else answer(r, ad);
            }
            return;
        }
        if (bgQueue) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (![gDMBridgeModernPids containsObject:@(pid)]) {
                    [gDMBridgePreUpdatePids addObject:@(pid)];
                    DMLog([NSString stringWithFormat:@"[appbridge] pre-update process %@ (pid %d): legacy channel active", b, pid]);
                }
            });
            DMBridgePreUpdateSend(b, pid, procSec, instSec, false, channel, word, dcopy, queue, answer);
        } else {
            int curPid = DMSceneClientPid(DMBridgeScene(b), b);
            if (curPid > 0 && curPid != pid) return;
            [gDMBridgePreUpdatePids addObject:@(pid)];
            DMLog([NSString stringWithFormat:@"[appbridge] pre-update process %@ (pid %d): legacy channel active", b, pid]);
            DMBridgePreUpdateSend(b, pid, procSec, instSec, false, channel, word, dcopy, queue, answer);
        }
    });
}
__attribute__((noinline)) static BOOL DMBridgeSend(NSString *bundleID, unsigned long channel, uint64_t word, NSData *data, dispatch_queue_t queue, void (^answer)(NSArray<NSNumber *> *reports, NSData *answerData)) {
    return DMBridgeSendTo(DMBridgeScene(bundleID), bundleID, channel, word, data, queue, answer);
}

// Off-main-thread paste staging for Edit > Paste without a hardware keyboard (or from SpringBoard's own windows): never reads pb.string on
// SpringBoard's main thread (a hung item provider in another app blocked SpringBoard's main thread for 60 s), caps staging wait at 120 ms,
// and skips rich-text pasteboards from other apps so formatting stays intact. The UTF-8 bytes travel inside the paste scene action.
static dispatch_queue_t DMEditPasteQueue(void) {
    static dispatch_queue_t q; static dispatch_once_t once;
    dispatch_once(&once, ^{ q = dispatch_queue_create("com.besiktasliseba.edit.paste", DISPATCH_QUEUE_SERIAL); });
    return q;
}
static void DMEditDispatchAppAction(NSString *bundle, NSString *barKey, unsigned long channel, NSData *text) {
    if (!bundle.length) return;
    void (^send)(void) = ^{ DMBridgeSend(bundle, channel, 0, text, nil, nil); };
    if (barKey.length) DMBarFrontWhenActive(barKey, YES, send); else send();
}
static void DMEditDispatchAppPaste(NSString *bundle, NSString *barKey) {
    if (!bundle.length) return;
    BOOL hwkb = DMHardwareKeyboardAttached();
    NSInteger cc = -2;
    BOOL hasStrings = NO, hasRich = NO;
    @try {
        UIPasteboard *pb = [UIPasteboard generalPasteboard];
        cc = pb.changeCount;
        hasStrings = pb.hasStrings;
        hasRich = [pb containsPasteboardTypes:@[@"public.rtf", @"com.apple.flat-rtfd", @"com.apple.notes.richtext", @"public.html"]];
    } @catch (id e) {}
    BOOL ours = (cc >= 0 && cc == gDMOurPasteChangeCount);
    if (hwkb && !ours) {
        if (barKey.length) DMBarFrontWhenActive(barKey, YES, ^{ DMSendShortcut(HID_KEY_V, NO); });
        else DMSendShortcut(HID_KEY_V, NO);
        return;
    }
    if (!MSBDEditShouldStagePaste(hwkb, ours, hasStrings, hasRich)) {
        DMEditDispatchAppAction(bundle, barKey, MSBDABChanPaste, nil);
        return;
    }
    NSString *b = [bundle copy], *bk = [barKey copy];
    dispatch_async(DMEditPasteQueue(), ^{
        __block NSString *text = nil;
        dispatch_semaphore_t sem = dispatch_semaphore_create(0);
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            @try { text = [[UIPasteboard generalPasteboard].string copy]; } @catch (id e) { text = nil; }
            dispatch_semaphore_signal(sem);
        });
        long timedOut = dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(120 * NSEC_PER_MSEC)));
        NSData *staged = nil;
        if (timedOut == 0 && text.length > 0 && [text lengthOfBytesUsingEncoding:NSUTF8StringEncoding] <= 256 * 1024) staged = [text dataUsingEncoding:NSUTF8StringEncoding];
        dispatch_async(dispatch_get_main_queue(), ^{
            DMEditDispatchAppAction(b, bk, MSBDABChanPaste, staged);
        });
    });
}

// On-demand Edit menu query state (main thread only): asks ONLY when DMOpenEditMenu runs (scene action MSBDABChanEditAsk), waits up to 3.2 ms for
// its response for Frame-1 accuracy, and live-updates the open menu's rows if a busy app answers after 3.2 ms.
static uint32_t gDMEditAskSeq = 0;
static NSString *gDMEditLiveBundle = nil;
static uint32_t gDMEditLiveSeq = 0;
static int gDMEditLivePid = 0;
static BOOL gDMEditLiveHasClip = NO, gDMEditLiveStuck = NO;
static __weak UIView *gDMEditLiveOverlay = nil;
static NSPointerArray *gDMEditLiveRows = nil;
// The app's last answer (1.8.9.8, 167): the rows of the next Edit menu's first frame when the app is slow to answer (MSBDEditFirstFrame).
static NSString *gDMEditLastBundle = nil;
static int gDMEditLastPid = 0;
static uint32_t gDMEditLastMask = 0;
static void DMEditRemember(NSString *bundle, int pid, uint32_t mask) {
    if (!bundle.length || pid <= 0) return;
    if (![gDMEditLastBundle isEqualToString:bundle]) gDMEditLastBundle = [bundle copy];
    gDMEditLastPid = pid; gDMEditLastMask = mask;
}
static BOOL DMEditLastFor(NSString *bundle, int pid, uint32_t *mask) {
    if (!bundle.length || pid <= 0 || pid != gDMEditLastPid || ![gDMEditLastBundle isEqualToString:bundle]) return NO;
    *mask = gDMEditLastMask;
    return YES;
}

static void DMEditApplyMaskToRows(NSArray<DMRow *> *rows, uint32_t eff) {
    static const uint32_t kBits[7] = {
        kMSBDEditUndo, kMSBDEditRedo, kMSBDEditCut, kMSBDEditCopy, kMSBDEditPaste, kMSBDEditSelectAll, kMSBDEditFind
    };
    for (NSUInteger i = 0; i < 7 && i < rows.count; i++) {
        DMRow *r = rows[i];
        if ([r isKindOfClass:[DMRow class]]) r.enabled = (eff & kBits[i]) != 0;
    }
}

static void DMEditLiveAnswer(NSString *b, uint32_t seq, uint64_t w) {
    if (!gOverlay || gOverlay != gDMEditLiveOverlay || ![gDMEditLiveBundle isEqualToString:b] || seq != gDMEditLiveSeq) return;
    uint32_t liveMask = 0;
    if (!MSBDEditStateMatches(w, gDMEditLiveSeq, gDMEditLivePid, &liveMask)) return;
    DMEditRemember(b, gDMEditLivePid, liveMask);
    NSMutableArray<DMRow *> *liveRows = [NSMutableArray arrayWithCapacity:7];
    for (NSUInteger i = 0; i < gDMEditLiveRows.count; i++) {
        id obj = (__bridge id)[gDMEditLiveRows pointerAtIndex:i];
        if ([obj isKindOfClass:[DMRow class]]) [liveRows addObject:obj];
    }
    if (liveRows.count == 7) {
        uint32_t eff = MSBDEditEffectiveMask(true, liveMask, gDMEditLiveHasClip, gDMEditLiveStuck, true);
        DMEditApplyMaskToRows(liveRows, eff);
    }
}
static BOOL DMEditQueryAppOnDemand(NSString *bundle, int pid, uint32_t *seqOut, uint32_t *maskOut) {
    if (seqOut) *seqOut = 0;
    if (maskOut) *maskOut = 0;
    if (!bundle.length || pid <= 0) return NO;
    static dispatch_queue_t answers; static dispatch_once_t once;
    dispatch_once(&once, ^{ answers = dispatch_queue_create("com.besiktasliseba.edit.answer", DISPATCH_QUEUE_SERIAL); });
    uint32_t seq = ++gDMEditAskSeq;
    if (!(seq & 0xffffffu)) seq = ++gDMEditAskSeq;
    if (seqOut) *seqOut = seq;
    dispatch_semaphore_t got = dispatch_semaphore_create(0);
    __block uint64_t answerWord = 0;
    NSString *b = [bundle copy];
    BOOL sent = DMBridgeSend(bundle, MSBDABChanEditAsk, MSBDEditAskWord(seq), nil, answers, ^(NSArray<NSNumber *> *reports, NSData *d) {
        (void)d;
        uint64_t w = reports.count ? reports[0].unsignedLongLongValue : 0;
        answerWord = w;
        dispatch_semaphore_signal(got);
        if (w) dispatch_async(dispatch_get_main_queue(), ^{ DMEditLiveAnswer(b, seq, w); });
    });
    if (!sent) return NO;
    if (dispatch_semaphore_wait(got, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3200 * NSEC_PER_USEC))) != 0) return NO;
    if (!MSBDEditStateMatches(answerWord, seq, pid, maskOut)) return NO;
    DMEditRemember(bundle, pid, maskOut ? *maskOut : 0);
    return YES;
}

MSBD_MENU_BAR_SHARED void DMOpenEditMenu(UIButton *btn) {
    (void)DMShortcutRow;
    if (DMTitleTapWithMenuOpen(btn)) return;
    BOOL onTV = DMExternalScreenOf(btn) != nil;   // (B69: our own windows are the iPad's; another display's bar is about its own app)
#if MSBD_EXT15
    BOOL tv15 = DM_EXT15 && MSBExt15IsTVView(btn);
    if (tv15) onTV = YES;
#endif
    UIPasteboard *pb = [UIPasteboard generalPasteboard];
    BOOL hasClip = pb.numberOfItems > 0;
    {
        DMNativeWindow *nw = onTV ? nil : DMNativeActiveApp();
#if MSBD_EXT15
        if (DM_DISPDESK && MSBDDeskIsView(btn)) nw = MSBDDisplayWinActiveNow();   // (a display's own bar: the window of ours in use there, as its Window menu has it)
#endif
        if ([nw isKindOfClass:[DMFinderWindow class]]) { DMOpenFinderEditMenu(btn, (DMFinderWindow *)nw); return; }
        if (nw) { DMOpenNativeEditMenu(btn, nw, hasClip); return; }
    }
    NSString *barKey = nil; BOOL otherBar = NO;
    SBApplication *barApp = onTV || DMBarFrontTV() ? DMBarFrontOfTitle(btn, &barKey, &otherBar) : nil;
    SBApplication *targetApp = otherBar ? barApp : DMActiveApp();
    NSString *activeBundle = otherBar ? [barApp bundleIdentifier] : [DMActiveApp() bundleIdentifier];
#if MSBD_EXT15
    if (tv15) { targetApp = barApp; activeBundle = [barApp bundleIdentifier]; }
#endif
    // (a display's bar that names no app -- our desktop is what is in use there --: its rows are nobody's, never those of the app in front on the iPad.
    //  Select All and Cut chosen on the TV's bar over our TextEdit there emptied the note open on the iPad, iPadOS 16 to 18; 660)
    if (onTV && !barApp) { targetApp = nil; activeBundle = nil; }
    gDMRowsBarKey = otherBar && barKey.length ? barKey : nil; gDMRowsBarStuck = otherBar && !barKey.length;
    NSString *actBarKey = [gDMRowsBarKey copy];
    BOOL barStuck = gDMRowsBarStuck;
    int pid = DMAMPid(targetApp);
    uint32_t seq = 0, appMask = 0;
    BOOL answered = !barStuck && activeBundle.length && pid > 0 && DMEditQueryAppOnDemand(activeBundle, pid, &seq, &appMask);
    {   // (a busy app's answer comes after the menu is up: its last one until then, not every row enabled -- MSBDEditFirstFrame)
        uint32_t last = 0;
        BOOL known = !answered && !barStuck && DMEditLastFor(activeBundle, pid, &last);
        answered = MSBDEditFirstFrame(answered, appMask, known, last, &appMask);
    }
    uint32_t eff = MSBDEditEffectiveMask(answered, appMask, hasClip, barStuck, activeBundle.length > 0);

    NSString *b = [activeBundle copy];
    DMRow *undoRow = [[DMRow alloc] initWithTitle:@"Undo" enabled:(eff & kMSBDEditUndo) != 0 handler:DMCloseThen(^{ DMEditDispatchAppAction(b, actBarKey, MSBDABChanUndo, nil); })];
    undoRow.hint = @"⌘Z";
    DMRow *redoRow = [[DMRow alloc] initWithTitle:@"Redo" enabled:(eff & kMSBDEditRedo) != 0 handler:DMCloseThen(^{ DMEditDispatchAppAction(b, actBarKey, MSBDABChanRedo, nil); })];
    redoRow.hint = @"⇧⌘Z";
    DMRow *cutRow = [[DMRow alloc] initWithTitle:@"Cut" enabled:(eff & kMSBDEditCut) != 0 handler:DMCloseThen(^{ DMEditDispatchAppAction(b, actBarKey, MSBDABChanCut, nil); })];
    cutRow.hint = @"⌘X";
    DMRow *copyRow = [[DMRow alloc] initWithTitle:@"Copy" enabled:(eff & kMSBDEditCopy) != 0 handler:DMCloseThen(^{ DMEditDispatchAppAction(b, actBarKey, MSBDABChanCopy, nil); })];
    copyRow.hint = @"⌘C";
    DMRow *pasteRow = [[DMRow alloc] initWithTitle:@"Paste" enabled:(eff & kMSBDEditPaste) != 0 handler:DMCloseThen(^{ DMEditDispatchAppPaste(b, actBarKey); })];
    pasteRow.hint = @"⌘V";
    DMRow *selAllRow = [[DMRow alloc] initWithTitle:@"Select All" enabled:(eff & kMSBDEditSelectAll) != 0 handler:DMCloseThen(^{ DMEditDispatchAppAction(b, actBarKey, MSBDABChanSelectAll, nil); })];
    selAllRow.hint = @"⌘A";
    DMRow *findRow = [[DMRow alloc] initWithTitle:@"Find…" enabled:(eff & kMSBDEditFind) != 0 handler:DMCloseThen(^{ DMEditDispatchAppAction(b, actBarKey, MSBDABChanFind, nil); })];
    findRow.hint = @"⌘F";

    NSArray *items = @[
        undoRow, redoRow,
        [NSNull null],
        cutRow, copyRow, pasteRow, selAllRow,
        [NSNull null],
        findRow,
        [NSNull null],
        [[DMRow alloc] initWithTitle:DMClipboardSummary() enabled:NO handler:nil],
        [[DMRow alloc] initWithTitle:@"Clear Clipboard" enabled:hasClip handler:DMCloseThen(^{
            [UIPasteboard generalPasteboard].items = @[];
            DMLog(@"[edit] clipboard cleared");
        })],
    ];
    {   // (the app's own Edit commands that ours doesn't have -- Find Next, Paste and Match Style... --: under Find, as a Mac app's Edit menu has them; AppMenus.h)
        NSArray *extras = DMAMEditExtras(activeBundle);
        NSUInteger at = [items indexOfObjectPassingTest:^BOOL(id o, NSUInteger i, BOOL *stop) { return o == findRow; }];
        if (extras.count && at != NSNotFound) {
            NSMutableArray *m = [items mutableCopy];
            [m insertObject:[NSNull null] atIndex:at + 1];
            [m insertObjects:extras atIndexes:[NSIndexSet indexSetWithIndexesInRange:NSMakeRange(at + 2, extras.count)]];
            items = m;
        }
        if (activeBundle.length) DMAMAsk(activeBundle, NO);
    }
    gDMRowsBarKey = nil; gDMRowsBarStuck = NO;
    DMPresentMenu(btn, kEditLabelKey, kEditPillKey, items);
    gDMEditLiveOverlay = gOverlay;
    gDMEditLiveBundle = [activeBundle copy];
    gDMEditLiveSeq = seq;
    gDMEditLivePid = pid;
    gDMEditLiveHasClip = hasClip;
    gDMEditLiveStuck = barStuck;
    gDMEditLiveRows = [NSPointerArray weakObjectsPointerArray];
    for (DMRow *r in @[undoRow, redoRow, cutRow, copyRow, pasteRow, selAllRow, findRow]) [gDMEditLiveRows addPointer:(__bridge void *)r];
    DMLog([NSString stringWithFormat:@"[edit] menu opened for %@ (answered=%d mask=0x%02x eff=0x%02x)", activeBundle ?: @"none", answered, appMask, eff]);
}


// The apps the Go menu should list, in order: Settings > Status Bar > Go Menu > Apps stores them as an array in the menu's order (MSBGoAppsController,
// which can reorder them). Missing apps are dropped later, when the menu is built (Reynard is offered with GET instead). Before the list could be
// reordered the menu showed its built-in choices first, then the rest by name: the first time (no goAppsOrdered yet) that order is written into the
// array, so an update keeps its menu order (Settings does the same when its list is opened first). New installs start with Calendar, Terminal, Maps
// and Reynard (kDMGoAppsSeed, already in order); an update keeps its list (sshtoggled --freeze-defaults).
// "@terminal" stands for the first installed terminal app (kDMTerminalApps; none: not shown), so it follows installs and removals.
#define kDMTerminalToken @"@terminal"
#define kDMTerminalApps (@[@"dev.diffterm.app", @"ws.hbang.Terminal", @"com.officialscheduler.mterminal", @"com.googlecode.mobileterminal.Terminal"])   // (same list in MSBGoAppsController.m)
#define kDMGoAppsSeed (@[@"com.apple.mobilecal", kDMTerminalToken, @"com.apple.Maps", @"com.minh-ton.Reynard"])
#define kDMReynardBundle @"com.minh-ton.Reynard"
#define kDMReynardPage @"https://github.com/minh-ton/reynard-browser"   // (Reynard's own repository, by its developer)
static NSArray<NSString *> *DMGoAppBundleIDs(void) {
    CFPreferencesAppSynchronize(MSB_DOMAIN);
    CFPropertyListRef raw = CFPreferencesCopyValue(CFSTR("goApps"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    id stored = raw ? CFBridgingRelease(raw) : nil;
    NSMutableArray *list = [NSMutableArray array];
    if ([stored isKindOfClass:[NSArray class]]) { for (id bid in stored) if ([bid isKindOfClass:[NSString class]] && ![list containsObject:bid]) [list addObject:bid]; }
    else if ([stored isKindOfClass:[NSDictionary class]]) { for (NSString *bid in stored) if ([stored[bid] boolValue]) [list addObject:bid]; }
    else if (!stored) return kDMGoAppsSeed;   // (already in the menu's order)
    CFPropertyListRef orderedRef = CFPreferencesCopyValue(CFSTR("goAppsOrdered"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (orderedRef) { CFRelease(orderedRef); return list; }

    NSArray *original = @[@"com.apple.mobilecal", @"com.minh-ton.Reynard"];   // (legacy lists only: Calendar and Reynard first, then by name)
    NSMutableArray *ordered = [NSMutableArray array];
    for (NSString *bid in original) if ([list containsObject:bid]) [ordered addObject:bid];
    NSMutableArray *others = [NSMutableArray array];
    for (NSString *bid in list) if (![original containsObject:bid]) [others addObject:bid];
    [others sortUsingComparator:^NSComparisonResult(NSString *x, NSString *y) {
        return [(DMCall(DMProxyForBundle(x), @"localizedName") ?: x) localizedCaseInsensitiveCompare:(DMCall(DMProxyForBundle(y), @"localizedName") ?: y)];
    }];
    [ordered addObjectsFromArray:others];
    if (stored) {   // (written down once: from now on the array is the order)
        CFPreferencesSetValue(CFSTR("goApps"), (__bridge CFPropertyListRef)ordered, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSetValue(CFSTR("goAppsOrdered"), kCFBooleanTrue, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        DMLog([NSString stringWithFormat:@"[go] the menu's order written into goApps: %@", [ordered componentsJoinedByString:@", "]]);
    }
    return ordered;
}

// Settings on our Status Bar page (target 0), its Go Menu > Apps picker (1), the Window Engine picker (2, on the Windows & Multitasking page) or the
// Windows & Multitasking page itself (3: Enable Windowing, for the notices that send there); the welcome alert's "Take Me There" is target 0. Settings
// opens the way Open Apps as Windows says, like every other launch, on every iPadOS version and engine (common/SettingsRoot.h, MSBDPageOpenFor): a
// window when it is on, full screen when it is off. 15-17: the time of the request and the target go to Settings in a notify state
// (StatusBarSettingsRow.x), which Settings reads when it becomes active.
static void DMOpenStatusBarSettings(uint32_t target) {
    MSBDPageOpen way = MSBDPageOpenFor(MSBDSettingsRootSwiftUI(), DMWindowedLaunchOn(), DMSMEngine());
    DMLog([NSString stringWithFormat:@"[settingsopen] place %u: %@", target, @[@"Settings' link, as a window", @"Settings' link, full screen", @"the page request, as a window",
                                                                              @"the page request, full screen", @"full screen in its stage, then the page request"][way]]);
    // (Settings' root list SwiftUI -- iPadOS 18, common/SettingsRoot.h -- has no row of ours for Settings to pick: Settings' own link to the page, in
    //  General, with the place on it (MSBRootListController -handleURL:withCompletion:). A link is followed again once Settings is in front, and
    //  lands in the same place.)
    if (way == MSBDPageOpenLinkAsWindow || way == MSBDPageOpenLinkFullScreen) { DMOpenSettingsLinkAs(MSBDPageLink(target), MSBDPageOpenIsWindow(way), 0); return; }
    static int token = 0;
    if (!token) notify_register_check("com.besiktasliseba.macstatusbaranddock.openstatusbarpage", &token);
    void (^ask)(void) = ^{
        notify_set_state(token, ((uint64_t)target << 32) | (uint64_t)(uint32_t)time(NULL));
        notify_post("com.besiktasliseba.macstatusbaranddock.openstatusbarpage");
    };
    if (way == MSBDPageOpenAskAsWindow) {
        // (Open Apps as Windows on: Settings opened as every app is -- a new window, its window brought forward, or left as it is when it is in
        //  front already; DMOpenApp also sends an active Finder window back. Settings reads the request as it becomes active, or at once when it
        //  is active already.)
        DM_FEATURE_MARK("settings-page-as-window");
        ask();
        DMOpenApp(@"com.apple.Preferences");
    } else if (way == MSBDPageOpenFullScreenThenAsk) {
        // (Stage Manager: the request once Settings is full screen, so it opens the page in its full-screen layout -- sidebar row picked, the page's
        //  back button named -- as with the other engines, where Settings is full screen before it is active; asked at once, it laid the page out
        //  at its window tile first)
        DMOpenAppFullScreenThen(@"com.apple.Preferences", ask);
    } else {
        ask();
        DMOpenAppFullScreen(@"com.apple.Preferences");
    }
}
MSBD_INTERNAL void MSBDOpenStatusBarSettings(uint32_t target) { DMOpenStatusBarSettings(target); }
// "Go": Settings pages, then the apps chosen in Settings (installed ones; Reynard not installed: GET), then "Edit Go Menu…".
MSBD_MENU_BAR_SHARED void DMOpenGoMenu(UIButton *btn) {
    if (DMTitleTapWithMenuOpen(btn)) return;
    NSMutableArray *places = [NSMutableArray array];   // (Finder's places, as on a Mac's Go menu: each opens in the front Finder window)
    for (NSDictionary *sec in gFinderOn ? DMFinderSidebar() : @[]) for (NSDictionary *r in sec[@"rows"]) {   // (Finder switched off: none)
        if ([r[@"id"] isEqual:kMSBDPlaceTrash] || [r[@"id"] isEqual:kMSBDPlaceJailbreak]) continue;
        NSString *p = r[@"p"];
        DMRow *row = [[DMRow alloc] initWithTitle:r[@"t"] enabled:YES handler:DMCloseThen(^{ DMFinderOpen(p, NO); })];
        if ([r[@"desktop"] boolValue]) row.hint = @"⇧⌘D";   // (Go > Desktop, as on a Mac)
        else if (DMFinderFrontForBar(btn)) row.hint = @{@"Home": @"⇧⌘H", @"Documents": @"⇧⌘O", @"iCloud Drive": @"⇧⌘I", @"Applications": @"⇧⌘A", @"iPad": @"⇧⌘C", @"Downloads": @"⌥⌘L"}[r[@"t"]];   // (a Finder window's keys, FinderEdit.h)
        [places addObject:row];
    }
    NSMutableArray *items = [NSMutableArray array];
#if MSBD_EXT15
    if (DM_EXT15 && MSBExt15IsTVView(btn)) {} else   // (the iPadOS 15 TV desktop's bar: its app's, never the iPad's Finder window's rows)
#endif
    if (DMFinderNamedInBar() && !DMExternalScreenOf(btn)) {   // (Finder's own rows: not for TextEdit, Activity Monitor or Display Settings -- audit M7 of 1.8.7.2; the iPad's bar's only, B69)
        DMFinderWindow *f = DMFinderMenuWindow();
        [items addObject:DMFinderRow(@"Back", @"⌘[", f, YES, ^(DMFinderWindow *w) { [w goBack]; })];
        [items addObject:DMFinderRow(@"Forward", @"⌘]", f, YES, ^(DMFinderWindow *w) { [w goForward]; })];
        [items addObject:DMFinderRow(@"Enclosing Folder", @"⌘↑", f, YES, ^(DMFinderWindow *w) { [w goUp]; })];
        [items addObject:[NSNull null]];
        [items addObject:DMFinderRow(@"Go to Folder…", @"⇧⌘G", f, YES, ^(DMFinderWindow *w) { [w dm_goToFolder]; })];
        [items addObject:[NSNull null]];
    }
    [items addObjectsFromArray:places];
    if (places.count) [items addObject:[NSNull null]];
    [items addObjectsFromArray:@[
        [[DMRow alloc] initWithTitle:@"Battery" enabled:YES
                             handler:DMCloseThen(^{ DMOpenURL(@"prefs:root=BATTERY_USAGE", @"go: battery"); })],
        [[DMRow alloc] initWithTitle:@"iPad Storage" enabled:YES
                             handler:DMCloseThen(^{ DMOpenURL(@"prefs:root=General&path=STORAGE_MGMT", @"go: storage"); })],
        [[DMRow alloc] initWithTitle:@"Activity Monitor" enabled:YES handler:DMCloseThen(^{ MSBDActivityMonitorOpen(); })]]];
    NSMutableArray *apps = [NSMutableArray array];
    NSArray<NSString *> *list = DMGoAppBundleIDs();
    NSSet *hidden = MSBDSystemHiddenApps();   // (D54: an app hidden with Face ID keeps its place in the list and has no row)
    for (NSString *entry in list) {
        NSString *bid = entry;
        if ([hidden containsObject:bid]) continue;
        if ([entry isEqualToString:kDMTerminalToken]) {   // the first installed terminal; none, or listed on its own too: skipped here
            bid = nil;
            for (NSString *t in kDMTerminalApps) if (DMAppInstalled(t) && ![hidden containsObject:t]) { bid = t; break; }
            if (!bid || [list containsObject:bid]) continue;
            [apps addObject:[[DMRow alloc] initWithTitle:@"Terminal" enabled:YES handler:DMCloseThen(^{ DMOpenApp(bid); })]];
            continue;
        }
        if (!DMAppInstalled(bid)) {
            if (![bid isEqualToString:kDMReynardBundle]) continue;
            DMRow *get = [[DMRow alloc] initWithTitle:@"Reynard" enabled:YES handler:DMCloseThen(^{ DMOpenURL(kDMReynardPage, @"go: get Reynard"); })];
            get.getBadge = YES; get.hint = @"GET";
            [apps addObject:get];
            continue;
        }
        NSString *title = [kDMTerminalApps containsObject:bid] ? @"Terminal" : DMCall(DMProxyForBundle(bid), @"localizedName");
        [apps addObject:[[DMRow alloc] initWithTitle:title enabled:YES handler:DMCloseThen(^{ DMOpenApp(bid); })]];
    }
    if (apps.count) { [items addObject:[NSNull null]]; [items addObjectsFromArray:apps]; }
    [items addObject:[NSNull null]];
    [items addObject:[[DMRow alloc] initWithTitle:@"Edit Go Menu…" enabled:YES handler:DMCloseThen(^{ DMOpenStatusBarSettings(1); })]];
    DMPresentMenu(btn, kGoLabelKey, kGoPillKey, items);
    DMLog([NSString stringWithFormat:@"[go] menu opened with %lu app entries", (unsigned long)apps.count]);
}

// The SSH icon in the status bar opens a small menu, like the Wi-Fi menu on a Mac: it shows whether OpenSSH is on and turns it on or off (the root helper
// of Mac Settings does the work; this only posts the request).
static const void *kSSHMenuLabelKey = &kSSHMenuLabelKey, *kSSHMenuPillKey = &kSSHMenuPillKey;
MSBD_MENU_BAR_SHARED BOOL DMSSHSessionActive(void);
MSBD_MENU_BAR_SHARED void DMOpenSSHMenu(UIButton *btn) {
    if (DMTitleTapWithMenuOpen(btn)) return;
    BOOL connected = DMSSHSessionActive();
    DMRow *state = [[DMRow alloc] initWithTitle:@"SSH: On" enabled:NO handler:nil];
    DMRow *detail = [[DMRow alloc] initWithTitle:connected ? @"Someone is connected" : @"Nobody is connected" enabled:NO handler:nil];
    DMRow *off = [[DMRow alloc] initWithTitle:@"Turn SSH Off" enabled:YES handler:DMCloseThen(^{
        // (hardening: the root helper takes what to do from the wish put into its place, as Settings does; the notification only says "look".
        // common/SSHSwitch.h, as every switch)
        MSBDSSHAsk(0);
        gSSHActive = NO;   // the icon goes at once; the helper's own answer (the state file) follows a moment later. It comes back when SSH is switched on in Settings.
        for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout];
        DMLog(@"[ssh] switched off from the status bar");
    })];
    DMPresentMenu(btn, kSSHMenuLabelKey, kSSHMenuPillKey, @[state, detail, [NSNull null], off]);
}

// The VPN icon: like the Wi-Fi menu on a Mac, but for a VPN — it only shows while a tunnel is actually connected (Control Center still has its own icon
// for turning one on or off; this is only about knowing one is on, and reaching the app behind it).
static const void *kVPNMenuLabelKey = &kVPNMenuLabelKey, *kVPNMenuPillKey = &kVPNMenuPillKey;
// The icon is iOS's own VPN badge (28 Sep: the native VPN sign), from UIKit's status bar artwork ("Black_VPN", the template the stock
// VPN item draws, tinted like the other icons). If a later iPadOS renames it: the same badge drawn -- a rounded box with "VPN" in it.
MSBD_MENU_BAR_SHARED UIImage *DMVPNGlyph(CGFloat textSize) {
    static UIImage *glyph = nil;
    static BOOL tried = NO;
    if (tried) return glyph;
    tried = YES;
    NSBundle *artwork = [NSBundle bundleWithPath:@"/System/Library/PrivateFrameworks/UIKitCore.framework/Artwork.bundle"];
    SEL kit = NSSelectorFromString(@"kitImageNamed:");
    for (NSString *name in @[@"Black_VPN", @"VPN"]) {
        if ([UIImage respondsToSelector:kit]) glyph = ((UIImage *(*)(id, SEL, NSString *))objc_msgSend)([UIImage class], kit, name);
        if (!glyph && artwork) glyph = [UIImage imageNamed:name inBundle:artwork compatibleWithTraitCollection:nil];
        if (glyph) { DMLog([NSString stringWithFormat:@"[vpn] icon: iOS's %@ (%.1f x %.1f)", name, glyph.size.width, glyph.size.height]); break; }
    }
    if (!glyph) {
        UIFont *font = [UIFont systemFontOfSize:MAX(8.0, textSize - 4.0) weight:UIFontWeightBold];
        NSDictionary *attrs = @{NSFontAttributeName: font, NSForegroundColorAttributeName: UIColor.blackColor};
        CGSize ts = [@"VPN" sizeWithAttributes:attrs];
        CGSize size = CGSizeMake(ceil(ts.width) + 6.0, ceil(font.capHeight) + 6.0);
        glyph = [[[UIGraphicsImageRenderer alloc] initWithSize:size] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
            UIBezierPath *box = [UIBezierPath bezierPathWithRoundedRect:CGRectInset((CGRect){CGPointZero, size}, 0.75, 0.75) cornerRadius:2.5];
            box.lineWidth = 1.5;
            [UIColor.blackColor setStroke]; [box stroke];
            [@"VPN" drawAtPoint:CGPointMake((size.width - ts.width) / 2.0, (size.height - ts.height) / 2.0) withAttributes:attrs];
        }];
        DMLog(@"[vpn] icon: iOS's VPN artwork not found, drawn badge");
    }
    glyph = [glyph imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    return glyph;
}
MSBD_MENU_BAR_SHARED void DMOpenVPNMenu(UIButton *btn) {
    if (DMTitleTapWithMenuOpen(btn)) return;
    NSString *name = gVPNAppName.length ? gVPNAppName : @"a VPN";
    DMRow *state = [[DMRow alloc] initWithTitle:@"VPN: Connected" enabled:NO handler:nil];
    // (the second line: just the connected VPN's name, as Settings > VPN lists it)
    DMRow *detail = [[DMRow alloc] initWithTitle:gVPNConfigName.length ? gVPNConfigName : name enabled:NO handler:nil];
    NSMutableArray *items = [NSMutableArray arrayWithObjects:state, detail, [NSNull null], nil];
    id manager = gVPNManager;
#if DEBUG
    if (gVPNFakeProvider) manager = [NSNull null];   // (tests: the row is shown; tapping it only logs)
#endif
    if (manager) {   // Disconnect, the same as the switch in Settings > VPN (no Connect here: the icon shows only while connected)
        [items addObject:[[DMRow alloc] initWithTitle:@"Disconnect" enabled:YES handler:DMCloseThen(^{
            if (![manager isKindOfClass:[NEVPNManager class]]) { DMLog(@"[vpn] disconnect asked from the status bar -- test, nothing stopped"); return; }
            DMVPNDisconnect(manager);
        })]];
        [items addObject:[NSNull null]];
    }
    if (gVPNAppBundleID.length) {   // (the app itself, not its tunnel extension: DMVPNAppForProvider)
        NSString *app = gVPNAppBundleID;
        [items addObject:[[DMRow alloc] initWithTitle:[NSString stringWithFormat:@"Open %@", name] enabled:YES handler:DMCloseThen(^{
            DMOpenApp(app);
            DMLog([NSString stringWithFormat:@"[vpn] opened %@ from the status bar", app]);
        })]];
    }
    [items addObject:[[DMRow alloc] initWithTitle:@"VPN & Device Management…" enabled:YES handler:DMCloseThen(^{   // (always, like macOS's "Open VPN Settings…")
        DMOpenURL(@"prefs:root=General&path=ManagedConfigurationList", @"vpn settings");   // (path=VPN only reaches General on 15: checked on the M1)
    })]];
    DMPresentMenu(btn, kVPNMenuLabelKey, kVPNMenuPillKey, items);
}

// ---- Keyboard Button in Status Bar (iPadOS 16-18): live stock menu & dictation action dispatch ----
static const void *kPill16MenuLabelKey = &kPill16MenuLabelKey, *kPill16MenuPillKey = &kPill16MenuPillKey;

@interface DMPill16Row : DMRow
@property (nonatomic, strong) UIImageView *rightIconView;
@end
@implementation DMPill16Row
- (void)setRightGlyph:(UIImage *)img {
    if (!img) {
        self.rightIconView.hidden = YES;
        return;
    }
    if (!self.rightIconView) {
        self.rightIconView = [[UIImageView alloc] initWithFrame:CGRectZero];
        self.rightIconView.contentMode = UIViewContentModeScaleAspectFit;
        self.rightIconView.userInteractionEnabled = NO;
        [self addSubview:self.rightIconView];
    }
    self.rightIconView.image = [img imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    self.rightIconView.hidden = NO;
    [self setNeedsLayout];
    [self refresh];
}
- (void)refresh {
    [super refresh];
    if (self.rightIconView) {
        BOOL lit = !self.highlightView.hidden;
        self.rightIconView.tintColor = !self.enabled ? [UIColor tertiaryLabelColor]
                                     : (lit ? [UIColor whiteColor] : [UIColor labelColor]);
    }
}
- (void)layoutSubviews {
    [super layoutSubviews];
    if (self.rightIconView && !self.rightIconView.hidden && self.rightIconView.image) {
        CGSize sz = self.rightIconView.image.size;
        CGFloat maxH = MSBDMenuTextScaled(DMMenuSize(), 16.0);
        CGFloat maxW = MSBDMenuTextScaled(DMMenuSize(), 26.0);
        CGFloat scale = 1.0;
        if (sz.height > maxH && sz.height > 0.1) scale = MIN(scale, maxH / sz.height);
        if (sz.width > maxW && sz.width > 0.1) scale = MIN(scale, maxW / sz.width);
        CGFloat w = ceil(sz.width * scale), h = ceil(sz.height * scale);
        self.rightIconView.frame = CGRectMake(self.bounds.size.width - 14.0 - w, round((self.bounds.size.height - h) / 2.0), w, h);
        CGRect lf = self.label.frame;
        CGFloat maxLabelRight = CGRectGetMinX(self.rightIconView.frame) - 8.0;
        if (CGRectGetMaxX(lf) > maxLabelRight) {
            lf.size.width = MAX(20.0, maxLabelRight - lf.origin.x);
            self.label.frame = lf;
        }
    }
}
@end

static id DMPill16SceneForPid(int pid, uint32_t sceneHash, NSString **outBundle) {
    if (outBundle) *outBundle = nil;
    if (pid <= 0) return nil;
    __block id exactScene = nil, fallbackScene = nil;
    __block NSString *exactBundle = nil, *fallbackBundle = nil;
    Class mgrCls = objc_getClass("FBSceneManager");
    id mgr = [mgrCls respondsToSelector:@selector(sharedInstance)] ? ((id (*)(id, SEL))objc_msgSend)(mgrCls, @selector(sharedInstance)) : nil;
    SEL enumSel = NSSelectorFromString(@"enumerateScenesWithBlock:");
    Method enumM = mgr ? class_getInstanceMethod(object_getClass(mgr), enumSel) : NULL;
    const char *enc = enumM ? method_getTypeEncoding(enumM) : NULL;
    if (enc && strstr(enc, "@?")) {
        ((void (*)(id, SEL, void (^)(id, BOOL *)))objc_msgSend)(mgr, enumSel, ^(id sc, BOOL *stop) {
            NSString *b = DMSceneClientBundle(sc);
            if (!b.length || !DMBridgeSceneOK(sc, b)) return;
            if (DMSceneClientPid(sc, b) != pid) return;
            NSString *sid = nil;
            @try { if ([sc respondsToSelector:@selector(identifier)]) sid = [sc valueForKey:@"identifier"]; } @catch (id e) {}
            if (sceneHash != 0 && [sid isKindOfClass:[NSString class]] && sid.length && MSBDKeyboardPill16SceneHash(sid.UTF8String) == sceneHash) {
                exactScene = sc; exactBundle = b;
                if (stop) *stop = YES;
                return;
            }
            if (!fallbackScene) { fallbackScene = sc; fallbackBundle = b; }
        });
    }
    if (exactScene) { if (outBundle) *outBundle = exactBundle; return exactScene; }
    if (fallbackScene) { if (outBundle) *outBundle = fallbackBundle; return fallbackScene; }
    for (NSString *cand in @[[DMActiveApp() bundleIdentifier] ?: @"", @"com.apple.Spotlight"]) {
        if (!cand.length) continue;
        id sc = DMBridgeScene(cand);
        if (sc && DMSceneClientPid(sc, cand) == pid) {
            if (outBundle) *outBundle = cand;
            return sc;
        }
    }
    return nil;
}

MSBD_MENU_BAR_SHARED void DMPill16TapMicFromButton(UIButton *btn) {
    (void)btn;
    if (!gPill16Active || gPill16Pid <= 0) return;
    NSString *bundle = nil;
    id scene = DMPill16SceneForPid(gPill16Pid, gPill16SceneHash, &bundle);
    if (!scene || !bundle.length) return;
    DMBridgeSendTo(scene, bundle, MSBDABChanKeyboardPill, MSBDKeyboardPillActWord(MSBDKeyboardPillActTapMic, 0), nil, nil, nil);
}

MSBD_MENU_BAR_SHARED void DMPill16OpenMenuFromButton(UIButton *btn) {
    if (!btn || DMTitleTapWithMenuOpen(btn)) return;
    if (!gPill16Active || gPill16Pid <= 0) return;
    NSString *bundle = nil;
    int targetPid = gPill16Pid;
    uint32_t targetHash = gPill16SceneHash;
    id scene = DMPill16SceneForPid(targetPid, targetHash, &bundle);
    if (!scene || !bundle.length) return;
    __weak UIButton *weakBtn = btn;
    NSString *bCopy = [bundle copy];
    DMBridgeSendTo(scene, bCopy, MSBDABChanKeyboardPill, MSBDKeyboardPillActWord(MSBDKeyboardPillActAskMenu, 0), nil, dispatch_get_main_queue(), ^(NSArray<NSNumber *> *reports, NSData *answerData) {
        (void)reports;
        UIButton *b = weakBtn;
        if (!b || !b.window || b.hidden || !answerData.length || answerData.length > MSBD_AB_MAX_DATA) return;
        id plist = [NSPropertyListSerialization propertyListWithData:answerData options:NSPropertyListImmutable format:NULL error:nil];
        if (![plist isKindOfClass:[NSDictionary class]]) return;
        NSArray *rawRows = plist[@"r"];
        if (![rawRows isKindOfClass:[NSArray class]] || !rawRows.count) return;
        NSMutableArray *items = [NSMutableArray array];
        for (NSDictionary *r in rawRows) {
            if (![r isKindOfClass:[NSDictionary class]]) continue;
            if ([r[@"s"] isKindOfClass:[NSNumber class]] && [r[@"s"] boolValue]) {
                if (items.count && items.lastObject != [NSNull null]) [items addObject:[NSNull null]];
                continue;
            }
            NSString *title = [r[@"t"] isKindOfClass:[NSString class]] ? r[@"t"] : nil;
            NSNumber *idxNum = [r[@"x"] isKindOfClass:[NSNumber class]] ? r[@"x"] : nil;
            if (!title.length || !idxNum) continue;
            BOOL enabled = ![r[@"e"] isKindOfClass:[NSNumber class]] || [r[@"e"] boolValue];
            BOOL checked = [r[@"k"] isKindOfClass:[NSNumber class]] && [r[@"k"] boolValue];
            uint32_t leafIdx = idxNum.unsignedIntValue;
            DMPill16Row *row = [[DMPill16Row alloc] initWithTitle:title enabled:enabled handler:enabled ? DMCloseThen(^{
                NSString *actBundle = nil;
                id actScene = DMPill16SceneForPid(targetPid, targetHash, &actBundle);
                if (actScene && actBundle.length) {
                    DMBridgeSendTo(actScene, actBundle, MSBDABChanKeyboardPill, MSBDKeyboardPillActWord(MSBDKeyboardPillActPerformLeaf, leafIdx), nil, nil, nil);
                }
            }) : nil];
            row.checked = checked;
            NSData *imgData = [r[@"i"] isKindOfClass:[NSData class]] ? r[@"i"] : nil;
            NSNumber *imgScale = [r[@"is"] isKindOfClass:[NSNumber class]] ? r[@"is"] : nil;
            if (imgData.length) {
                CGFloat sc = (imgScale && imgScale.doubleValue >= 1.0) ? imgScale.doubleValue : 2.0;
                UIImage *glyph = [UIImage imageWithData:imgData scale:sc];
                if (glyph) [row setRightGlyph:glyph];
            }
            [items addObject:row];
        }
        while (items.lastObject == [NSNull null]) [items removeLastObject];
        if (!items.count) return;
        DMPresentMenu(b, kPill16MenuLabelKey, kPill16MenuPillKey, items);
    });
}
// Disconnect from the VPN menu. A VPN with Connect On Demand (a VPN app's auto-connect) comes straight back when only its connection is stopped
// (0.4 s on the M1), and the public NEVPNManager cannot save another app's configuration ("configuration type is wrong"). Settings' own
// configuration store (NEConfigurationManager, private; SpringBoard can load it -- checked on the iPad 2) is used to turn On Demand off first, as
// the switch in the VPN's own app does; if that is refused, the VPN's app is opened to switch it off there (the only way that keeps it off).
static void DMVPNDisconnect(NEVPNManager *m) {
    NSString *name = gVPNConfigName ?: @"the VPN";
    if (!m.isOnDemandEnabled) { [m.connection stopVPNTunnel]; DMLog([NSString stringWithFormat:@"[vpn] disconnected from the status bar (%@)", name]); return; }
    void (^fallback)(NSString *) = ^(NSString *why) {
        DMLog([NSString stringWithFormat:@"[vpn] %@: auto-connect could not be turned off (%@) -- opening its app", name, why]);
        [m.connection stopVPNTunnel];
        if (gVPNAppBundleID.length) DMOpenApp(gVPNAppBundleID); else DMOpenURL(MSBD_VPN_SETTINGS_URL, @"vpn settings (disconnect)");
    };
    id cfg = nil;
    @try { cfg = [m valueForKey:@"configuration"]; } @catch (id e) { cfg = nil; }   // (the manager's own NEConfiguration)
    Class cm = objc_getClass("NEConfigurationManager");
    id store = [cm respondsToSelector:@selector(sharedManager)] ? ((id (*)(id, SEL))objc_msgSend)(cm, @selector(sharedManager)) : nil;
    SEL load = NSSelectorFromString(@"loadConfigurationsWithCompletionQueue:handler:"), save = NSSelectorFromString(@"saveConfiguration:withCompletionQueue:handler:");
    NSUUID *want = [DMCall(cfg, @"identifier") isKindOfClass:[NSUUID class]] ? DMCall(cfg, @"identifier") : nil;
    if (!want || ![store respondsToSelector:load] || ![store respondsToSelector:save]) { fallback(@"no configuration store"); return; }
    ((void (*)(id, SEL, id, id))objc_msgSend)(store, load, dispatch_get_main_queue(), ^(NSArray *configs, NSError *error) {
        id mine = nil;
        for (id c in configs) if ([DMCall(c, @"identifier") isEqual:want]) { mine = c; break; }
        id vpn = DMCall(mine, @"VPN") ?: DMCall(mine, @"appVPN");
        SEL setOD = NSSelectorFromString(@"setOnDemandEnabled:");
        if (![vpn respondsToSelector:setOD]) { fallback(error ? error.localizedDescription : @"not found"); return; }
        ((void (*)(id, SEL, BOOL))objc_msgSend)(vpn, setOD, NO);
        ((void (*)(id, SEL, id, id, id))objc_msgSend)(store, save, mine, dispatch_get_main_queue(), ^(NSError *e) {
            if (e) { fallback(e.localizedDescription); return; }
            [m.connection stopVPNTunnel];
            DMLog([NSString stringWithFormat:@"[vpn] disconnected from the status bar (%@): auto-connect turned off first", name]);
        });
    });
}
// Minimize the app you are working in: a window in front minimizes its window; anything else (a full-screen app, even when other windows
// exist behind it) goes home, exactly like the orange status bar button.
static void DMMinimizeActiveApp(void) {
    // Stage Manager as the engine: its windows are never "in front" for the checks below (they are no MilkyWay / Aerial views), so this went Home --
    // with Home = Show Desktop (1.3.5) every window went aside, and with the windows staying at Home (sm-free) nothing would happen. The front
    // window minimizes, a full-screen one too (as its yellow light does); with no window in front, Home as before.
    if (DMSMEngine()) {
        NSString *front = DMSMFrontWindowKey();   // (that very window: the app's other windows stay, M-2)
        DMLog([NSString stringWithFormat:@"[action] minimize active app (Stage Manager): front window %@", front.length ? DMSMKeyText(front) : @"none"]);
        if (front.length && DMSMWindowAction(front, @"removeFromSet")) { DM_FEATURE_MARK("sm-minimize-front-window"); return; }
        DMMinimize();
        return;
    }
    BOOL windowsInFront = DMWindowsInFront();
    // The window that minimizes is the active one, the window of the app the menu bar names, by DMActiveApp's own rule: with Keep Covered Windows in
    // Front, the window that came forward while only the windows it kept are above it, not the top one (1.8.7.3, audit M10 of 1.8.7.2: the App menu
    // named Notes and minimized the small Calculator window kept above Notes' big one).
    UIView *topStage = DMTopStage(), *activeStage = DMKeepCoveredActive(topStage);
    DMLog([NSString stringWithFormat:@"[action] minimize active app: windows in front %d, front app %@, top stage %@, active window %@", windowsInFront, [DMFrontApp() bundleIdentifier], topStage ? DMStageBundle(topStage) : @"none", activeStage ? DMStageBundle(activeStage) : @"none"]);
    if (!windowsInFront) { DMMinimize(); return; }
    if ((DMActiveEngine() == DMEngineAerial || DMActiveEngine() == DMEngineZetsu) && activeStage) { DMMinimizeStage(activeStage); return; }
    UIView *top = DMKeepCoveredActive(DMTopWindow());   // (MilkyWay4, as above)
    if (top) DMMinimizeWindow(top); else DMMinimize();
}
MSBD_MENU_BAR_SHARED void DMOpenAppMenu(UIButton *btn) {
    UIView *fg = btn.superview;
    UIView *host = DMHostFor(fg);
    if (!host) return;
    if (DMTitleTapWithMenuOpen(btn)) return;
    NSString *barKey = nil; BOOL otherBar = NO;
    SBApplication *app = DMBarFrontOfTitle(btn, &barKey, &otherBar);   // (B69: the app of this bar's own display; the iPad alone: DMNativeActiveApp() ? nil : DMActiveApp(), as before)
    if (!app) { DMOpenFinderMenu(btn); return; }   // no app open (or our Finder window in front): this title is "Finder"
    NSString *name = [app displayName] ?: [app bundleIdentifier];

    NSMutableArray *items = [NSMutableArray arrayWithObjects:
        [[DMRow alloc] initWithTitle:[NSString stringWithFormat:@"About %@", name] enabled:YES
                             handler:^{ DMShowAppAbout(host, app); }],
        nil];
    // "Check for Updates…": whether this can do anything depends on where the app came from. A stock app updates with iPadOS itself, a sideloaded or
    // TestFlight app has no update mechanism Apple exposes here, and neither does a tweak (Sileo's own list is what the Apple menu's "App Store…" row is
    // for). Only an app that was actually downloaded from the App Store (it has an item ID) can really be checked for an update, so only that one is enabled.
    {
        unsigned long long itemID = [DMCall(DMProxyForBundle([app bundleIdentifier]), @"itemID") unsignedLongLongValue];
        [items addObject:[[DMRow alloc] initWithTitle:@"Check for Updates…" enabled:(itemID != 0) handler:DMCloseThen(^{ DMAppStoreUpdates(); })]];
    }
    [items addObject:[NSNull null]];
    // "Settings…" like macOS, except in Settings itself, where it would only open the app you are in.
    if (![[app bundleIdentifier] isEqualToString:@"com.apple.Preferences"]) {
        [items addObject:[[DMRow alloc] initWithTitle:@"Settings…" enabled:YES handler:DMCloseThen(^{ if (!MSBDWebAppOpenSettings([app bundleIdentifier])) DMOpenAppSettings(app); })]];   // (a web app: its own page, 1.9.0 WA5)
        // (An "App Permissions…" row used to follow here. iOS has no URL for one app's privacy permissions -- Privacy is organised by
        // category (Camera, Photos, ...), not by app -- so it could only open the same page as "Settings…"; the owner asked for it to go.)
        [items addObject:[NSNull null]];
    }
    {   // (another display's bar: its own window, by its key -- the Stage Manager engine; the other engines can't reach a TV's app: greyed)
        NSString *own = otherBar ? barKey : nil;
#if MSBD_EXT15
        // (the iPadOS 15 TV desktop's bar: Minimize is about the TV's active window. A row's action runs 0.15 s after the click, DMCloseThen, when DMActiveApp
        //  no longer answers with the TV's app -- so DMMinimizeActiveApp minimized the iPad's front app from the TV's menu)
        if (DM_EXT15 && MSBExt15IsTVView(btn)) [items addObject:[[DMRow alloc] initWithTitle:@"Minimize" enabled:(!otherBar || own.length) handler:DMCloseThen(^{ MSBExt15TVWindowAction(@"min"); })]];
        else
#endif
        if (DMBarFrontTVFills(DMExternalScreenOf(btn))) {   // (any engine but Stage Manager: the app that fills that display, by its yellow light's way)
            UIScreen *tv = DMExternalScreenOf(btn);
            [items addObject:[[DMRow alloc] initWithTitle:@"Minimize" enabled:YES handler:DMCloseThen(^{ DMBarFrontTVLight(tv, 1); })]];
        } else if (DMBarFrontTVForeign(DMExternalScreenOf(btn)))   // (several of iPadOS's windows there: none of ours to put away, 698)
            [items addObject:[[DMRow alloc] initWithTitle:@"Minimize" enabled:NO handler:nil]];
        else
        [items addObject:[[DMRow alloc] initWithTitle:@"Minimize" enabled:(!otherBar || own.length) handler:DMCloseThen(^{ if (own.length) DMBarFrontMinimize(own); else DMMinimizeActiveApp(); })]];
#if MSBD_EXT15
        DMRow *pinRow = (DM_EXT15 && MSBExt15IsTVView(btn)) ? nil : DMWindowPinMenuRow(barKey, otherBar);
#else
        DMRow *pinRow = DMWindowPinMenuRow(barKey, otherBar);
#endif
        if (pinRow) [items addObject:pinRow];
    }
    [items addObject:[NSNull null]];
    // "Print…" and "Share…", like macOS's own App menu: found in the app's own UI (a Share button is close to universal; a dedicated Print button is
    // rarer, so that one falls back to Share, where Print is usually one of the choices) and activated the same way VoiceOver would, so no hardware
    // keyboard is needed the way the Edit menu's shortcuts do. Whether the app actually has one is only known once the app itself looks (a cross-process
    // question, not something worth a round trip just to grey out a row), so both stay enabled; nothing happens if the app has neither.
    [items addObject:[[DMRow alloc] initWithTitle:@"Print…" enabled:YES handler:DMCloseThen(^{ DMBridgeSend([app bundleIdentifier], MSBDABChanPrint, 0, nil, nil, nil); })]];
    [items addObject:[[DMRow alloc] initWithTitle:@"Share…" enabled:YES handler:DMCloseThen(^{ DMBridgeSend([app bundleIdentifier], MSBDABChanShare, 0, nil, nil, nil); })]];
    [items addObject:[NSNull null]];
    {   // (another display's bar: its app quits there, the display in use stays as it is -- B81, as Minimize)
        NSString *own = otherBar ? barKey : nil;
        // (the iPad's own bar, Split View without a window engine: the app with the keyboard, the one Command-Q quits -- the bar's title is SpringBoard's
        //  front app, always the first half)
        BOOL padBar = !otherBar && !DMExternalScreenOf(btn);
#if MSBD_EXT15
        if (DM_EXT15 && MSBExt15IsTVView(btn)) padBar = NO;   // (the iPadOS 15 TV desktop's bar: its own app, never one on the iPad)
#endif
        SBApplication *quitApp = padBar ? MSBDQuitAppInUse(app) ?: app : app;
        DMRow *quitRow = [[DMRow alloc] initWithTitle:[NSString stringWithFormat:@"Quit %@", quitApp == app ? name : [quitApp displayName] ?: [quitApp bundleIdentifier]] enabled:YES
                                              handler:DMCloseThen(^{ if (own.length) DMBarFrontInUseBarAction(own); DMForceQuit(quitApp); })];
        quitRow.hint = @"⌘Q";
        [items addObject:quitRow];
        [items addObject:[[DMRow alloc] initWithTitle:[NSString stringWithFormat:@"Force Quit %@", name] enabled:YES
                                              handler:DMCloseThen(^{ if (own.length) DMBarFrontInUseBarAction(own); DMForceQuit(app); })]];
    }

    DMPresentMenu(btn, kAppLabelKey, kAppPillKey, items);
    DMLog([NSString stringWithFormat:@"[appmenu] opened for %@", [app bundleIdentifier]]);
}


// ===== end menu bar module sections =====
// (the scene-action sender lives here with the Edit menu; every other module reaches it through MSBDCoreInternal.h)
MSBD_INTERNAL BOOL MSBDCoreBridgeSceneOK(id scene, NSString *bundleID) { return DMBridgeSceneOK(scene, bundleID); }
MSBD_INTERNAL id MSBDCoreBridgeScene(NSString *bundleID) { return DMBridgeScene(bundleID); }
MSBD_INTERNAL BOOL MSBDCoreBridgeSendTo(id scene, NSString *bundleID, unsigned long channel, uint64_t word, NSData *data, dispatch_queue_t queue, void (^answer)(NSArray<NSNumber *> *reports, NSData *answerData)) {
    return DMBridgeSendTo(scene, bundleID, channel, word, data, queue, answer);
}
MSBD_INTERNAL BOOL MSBDCoreBridgeSend(NSString *bundleID, unsigned long channel, uint64_t word, NSData *data, dispatch_queue_t queue, void (^answer)(NSArray<NSNumber *> *reports, NSData *answerData)) {
    return DMBridgeSend(bundleID, channel, word, data, queue, answer);
}
MSBD_INTERNAL void MSBDMenu_DMAMApplyPref(BOOL on) { DMAMApplyPref(on); }
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMAMAsk(NSString *bundle, BOOL force) { DMAMAsk(bundle, force); }
#endif
#if DEBUG
MSBD_INTERNAL NSArray *MSBDMenu_DMAMRows(NSString *bundle, NSString *menu) { return DMAMRows(bundle, menu); }
#endif
MSBD_INTERNAL BOOL MSBDMenu_DMAppInstalled(NSString *bundleID) { return DMAppInstalled(bundleID); }
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMDumpViewTree(UIView *v, int depth) { DMDumpViewTree(v, depth); }
#endif
MSBD_INTERNAL void MSBDMenu_DMEditMenuRoomInit(void) { DMEditMenuRoomInit(); }
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMFindByClass(UIView *v, NSString *keyword, int depth, UIWindow *w) { DMFindByClass(v, keyword, depth, w); }
#endif
#if DEBUG
MSBD_INTERNAL UIView *MSBDMenu_DMFindIconView(UIView *v, NSString *bundleID) { return DMFindIconView(v, bundleID); }
#endif
MSBD_INTERNAL id MSBDMenu_DMFindJailbreakFolderIcon(NSString **nameOut) { return DMFindJailbreakFolderIcon(nameOut); }
MSBD_INTERNAL BOOL MSBDMenu_DMHasHomeIcon(NSString *bundleID) { return DMHasHomeIcon(bundleID); }
MSBD_INTERNAL void MSBDMenu_DMLaunchIntoTile(NSString *bundleID, CGRect frame) { DMLaunchIntoTile(bundleID, frame); }
MSBD_INTERNAL void MSBDMenu_DMMinimizeActiveApp(void) { DMMinimizeActiveApp(); }
MSBD_INTERNAL void MSBDMenu_DMNativeMenuBarChanged(void) { DMNativeMenuBarChanged(); }
MSBD_INTERNAL void MSBDMenu_DMOpenApp(NSString *bundleID) { DMOpenApp(bundleID); }
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMOpenAppMenu(UIButton *btn) { DMOpenAppMenu(btn); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMOpenAppOwnMenu(UIButton *btn) { DMOpenAppOwnMenu(btn); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMOpenEditMenu(UIButton *btn) { DMOpenEditMenu(btn); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMOpenGoMenu(UIButton *btn) { DMOpenGoMenu(btn); }
#endif
MSBD_INTERNAL void MSBDMenu_DMOpenHomeFolder(id icon, NSString *what) { DMOpenHomeFolder(icon, what); }
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMOpenJailbreakFolder(void) { DMOpenJailbreakFolder(); }
#endif
MSBD_INTERNAL void MSBDMenu_DMOpenNativeWindowMenu(UIButton *btn) { DMOpenNativeWindowMenu(btn); }
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMOpenSSHMenu(UIButton *btn) { DMOpenSSHMenu(btn); }
#endif
MSBD_INTERNAL void MSBDMenu_DMOpenStatusBarSettings(uint32_t target) { DMOpenStatusBarSettings(target); }
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMOpenVPNMenu(UIButton *btn) { DMOpenVPNMenu(btn); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMPointHunt(UIView *v, UIWindow *w, CGPoint pt, NSString *chain) { DMPointHunt(v, w, pt, chain); }
#endif
MSBD_INTERNAL void MSBDMenu_DMPresentMenu(UIButton *btn, const void *labelKey, const void *pillKey, NSArray *items) { DMPresentMenu(btn, labelKey, pillKey, items); }
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMWatchFrameGaps(double seconds) { DMWatchFrameGaps(seconds); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMWhiteHuntAll(NSString *tag) { DMWhiteHuntAll(tag); }
#endif
MSBD_INTERNAL BOOL MSBDMenu_DMWindowedLaunch(NSString *bundleID) { return DMWindowedLaunch(bundleID); }
MSBD_INTERNAL BOOL MSBDMenu_DMWindowedLaunchEligible(NSString *bundleID) { return DMWindowedLaunchEligible(bundleID); }
#if DEBUG
MSBD_INTERNAL __typeof__(gAMSnap) *MSBDMenu_gAMSnap_ref(void) { return &gAMSnap; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gCCRecorder) *MSBDMenu_gCCRecorder_ref(void) { return &gCCRecorder; }
#endif
MSBD_INTERNAL __typeof__(gWindowLaunchUntil) *MSBDMenu_gWindowLaunchUntil_ref(void) { return &gWindowLaunchUntil; }
#if DEBUG
MSBD_INTERNAL __typeof__(kAMShownKey) *MSBDMenu_kAMShownKey_ref(void) { return &kAMShownKey; }
#endif
