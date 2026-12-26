// MSBDWindowState.x -- the window core module (M07), one of its unit files: the window state: scenes and their frames, stages, the tick's snapshot,
// snapping, window sizes, remembered places, the screen's turns, the restore after a respring. Moved out of MSBDWindowCore.x unchanged after 1.8.9.8
// (behaviour as in 1.8.9.8); what the module's files share is in MSBDWindowCoreInternal.h.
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
static inline void MSBAnimate(NSTimeInterval duration, NSTimeInterval delay, CGFloat damping, UIViewAnimationOptions options, void (^animations)(void), void (^completion)(BOOL)) __attribute__((noinline));   // (common/ReduceMotion.h; alone here in DMWindowLayout)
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
#import "MSBDDisplayRegistry.h"
#import "MSBDInputRouter.h"
#import "MSBDTilePlace.h"
#include "../common/StateWriter.h"
#import "../common/VersionGate.h"
#import "../common/WelcomeRule.h"
#import "../common/CrashGuard.h"
#import "../common/RestoreReveal.h"
#import "../common/RestoreGuard.h"
#import "../common/CrashReports.h"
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
#import "MSBDGenie.h"
// (forward declarations StatusBar.x had for the code below)
static CGRect DMDockSideKept(CGRect window, unsigned how);
MSBD_WINDOW_CORE_SHARED NSString *DMActiveBundleForLights(void);
MSBD_WINDOW_CORE_SHARED NSArray<UIWindow *> *DMAllWindows(void);
static void DMSnapInvalidate(void);
MSBD_WINDOW_CORE_SHARED void DMSnapBegin(void);
MSBD_WINDOW_CORE_SHARED void DMSnapEnd(void);
MSBD_WINDOW_CORE_SHARED BOOL DMSnapOff(void);
MSBD_WINDOW_CORE_SHARED CGRect DMSnapEngineWindow(UIView *st, CGRect window, unsigned how);
static void DMSnapMoveEnded(UIView *st);
MSBD_WINDOW_CORE_SHARED void DMBehindDockMoveEnded(UIView *st);   // (a window the user left behind the Dock, Aerial / Zetsu / MilkyWay4: 1.8.7.5, with snapping)
MSBD_WINDOW_CORE_SHARED BOOL DMScreenOnAndUnlocked(void);   // (StatusBar.x: a hold ends with the screen off or locked)
static void DMSaveWindowState(void);
MSBD_WINDOW_CORE_SHARED UIView *DMStageForBundle(NSString *bundleID);
MSBD_WINDOW_CORE_SHARED BOOL DMMSWBundleAway(NSString *b);   // (its window is on another Mac Switcher desktop: defined with the scene sync)
MSBD_WINDOW_CORE_SHARED NSArray<UIView *> *DMAerialStagesAll(void);
MSBD_WINDOW_CORE_SHARED NSString *DMStageBundle(UIView *stage);
MSBD_WINDOW_CORE_SHARED void DMOpenFullScreen(NSString *bundleID);
MSBD_WINDOW_CORE_SHARED NSArray<UIView *> *DMAerialStages(void);
MSBD_WINDOW_CORE_SHARED NSArray<UIView *> *DMAerialStages(void);
MSBD_WINDOW_CORE_SHARED NSString *DMStageBundle(UIView *stage);
MSBD_WINDOW_CORE_SHARED BOOL DMStageMinimized(UIView *stage);
MSBD_WINDOW_CORE_SHARED UIView *DMStageForBundle(NSString *bundleID);
MSBD_WINDOW_CORE_SHARED void DMRememberStageFrame(UIView *stage);
static void DMEnforceStageFrame(UIView *stage, NSString *why);
MSBD_WINDOW_CORE_SHARED void DMOpenFullScreen(NSString *bundleID);
MSBD_WINDOW_CORE_SHARED NSArray<UIView *> *DMAerialStagesAll(void);
MSBD_WINDOW_CORE_SHARED BOOL DMStageMinimized(UIView *stage);
static void DMWatchOrientation(void);
static void DMCloseMenuIfOrientationStale(void);
static void DMWatchFitClosures(void);
static void DMKeepKeyboardFocusOnWindowAfterTurn(void);
static void DMKeyboardFocusFollowsFrontWindow(void);
MSBD_WINDOW_CORE_SHARED void DMKeyboardFocusBehindWindows(void);
MSBD_WINDOW_CORE_SHARED BOOL DMWindowWorkNeeded(void);
MSBD_WINDOW_CORE_SHARED BOOL DMScreenOnAndUnlocked(void);   // (below, with the lock watcher)
static CGRect DMFitInto(CGRect f, CGRect usable);
MSBD_WINDOW_CORE_SHARED CGRect DMNewWindowFrame(void);   // (where a new window opens, at Window Size's size: defined with the layouts)
static CGRect DMOpeningWindowFrameFor(NSString *bundle);   // (... or at Fill with New Windows Open at Fill, or at the app's own size, App Window Sizes: defined with it)
MSBD_WINDOW_CORE_SHARED void DMBehindDockSet(NSString *bundle, BOOL behind, NSString *why);   // (a window the user left behind the Dock, 1.8.7.5: defined with it, gBehindDock)
MSBD_WINDOW_CORE_SHARED void DMSendToWindow(NSString *bundleID);
MSBD_WINDOW_CORE_SHARED UIView *DMTopStage(void);
MSBD_WINDOW_CORE_SHARED NSString *DMStageBundle(UIView *stage);
static const void *kStageIntentSizeKey;   // (defined below) the screen size that place is for
MSBD_WINDOW_CORE_SHARED void DMFitGroupForget(NSString *bundleID);
MSBD_WINDOW_CORE_SHARED id DMSceneForBundle(NSString *bundleID);
static const void *kStageGestureKey;
MSBD_WINDOW_CORE_SHARED void DMRememberStageFrame(UIView *stage);
static void DMSaveWindowState(void);
long DMWantedSceneOrientationForBundle(NSString *bundleID, long current);
MSBD_WINDOW_CORE_SHARED id DMKeyboardHostOwningScene(UIView *host);
static BOOL DMLayoutNotesHeld(void);   // (below, with the turn)
static void DMDockPositionMoved(NSDictionary<NSString *, NSString *> *layouts);   // (below)
MSBD_WINDOW_CORE_SHARED void DMLayoutNoteHold(CFTimeInterval seconds);   // (below, with the turn)
MSBD_WINDOW_CORE_SHARED void DMDockSideThicknessChanged(double was, double now, int side);
static void DMSetStageIntent(UIView *stage, CGRect frame);
static void DMStageSetLayoutNote(UIView *st, id saved);   // (below, with the turn's notes)
static CGRect DMFitInto(CGRect f, CGRect usable);
static void DMSetStageIntent(UIView *stage, CGRect frame);
MSBD_WINDOW_CORE_SHARED id DMKeyboardHostOwningScene(UIView *host);
BOOL gRestoringWindowsFlag(void);
static id DMKeyboardFocusController(void);
static BOOL DMKBUserFocusRequest(id kfc, id scene, NSString *why);
static id DMKBSceneForApp(NSString *app);
static BOOL DMFrontWindowTakesKeys(NSString *active, NSSet<NSString *> *behind, NSString *why);   // (below, with the front-window follow: FrontWindowKeys.h)
// ---- which of a windowed app's scenes its window shows (2026-09-25) ----
// Apps that support several scenes (WhatsApp, Notes, Safari) can bring up SEVERAL scenes at once when they start straight into a window (WhatsApp:
// seven, old saved sessions reconnected). The keep-in-the-foreground veto below used to keep every scene whose identifier holds the bundle id, so
// WhatsApp drew into a hidden full-screen scene and its window stayed black; and a scene SpringBoard was tearing down (the app crashing or quitting)
// was pulled back into the foreground, a fight that ended in FrontBoard's assert in -[FBSceneMonitor dealloc] (iPad 2 Safe Mode, 01:30). Now only
// the scene the window actually shows is kept, and never one that is no longer valid or whose process is not running.
MSBD_WINDOW_CORE_SHARED BOOL DMSceneAlive(id scene) {   // still valid, and its app's process is running
    if (!scene) return NO;
    @try {
        SEL valid = NSSelectorFromString(@"isValid");
        if ([scene respondsToSelector:valid] && !((BOOL (*)(id, SEL))objc_msgSend)(scene, valid)) return NO;
        id proc = [scene respondsToSelector:NSSelectorFromString(@"clientProcess")] ? [scene valueForKey:@"clientProcess"] : nil;
        SEL running = NSSelectorFromString(@"isRunning");
        if (proc && [proc respondsToSelector:running] && !((BOOL (*)(id, SEL))objc_msgSend)(proc, running)) return NO;
    } @catch (id e) {}
    return YES;
}
static const void *kStageSceneKey = &kStageSceneKey;
static BOOL DMObjBoolIvar(id obj, const char *name) {
    if (!obj || !name) return NO;
    Ivar iv = class_getInstanceVariable(object_getClass(obj), name);
    const char *ty = iv ? ivar_getTypeEncoding(iv) : NULL;
    return ty && (ty[0] == 'B' || ty[0] == 'c') && *((uint8_t *)(__bridge void *)obj + ivar_getOffset(iv)) != 0;
}
MSBD_WINDOW_CORE_SHARED BOOL DMStageIsLiveWindow(UIView *stage) {
    if (!stage) return NO;
    BOOL closingMark = [objc_getAssociatedObject(stage, kStageClosingKey) boolValue];
    return MSBDStageIsLiveWindow(1, closingMark, DMObjBoolIvar(stage, "_isClosing"), DMObjBoolIvar(stage, "_isRemovingStage")) != 0;
}
static int DMSceneManagerCurrentState(id scene, NSString *sid) {
    if (!scene || ![sid isKindOfClass:[NSString class]] || !sid.length) return -1;
    Class mgrCls = objc_getClass("FBSceneManager");
    SEL sharedSel = NSSelectorFromString(@"sharedInstance"), byID = NSSelectorFromString(@"sceneWithIdentifier:");
    if (!mgrCls || ![mgrCls respondsToSelector:sharedSel]) return -1;
    id mgr = ((id (*)(id, SEL))objc_msgSend)((id)mgrCls, sharedSel);
    if (!mgr || ![mgr respondsToSelector:byID]) return -1;
    id fb = nil;
    @try { fb = ((id (*)(id, SEL, id))objc_msgSend)(mgr, byID, sid); } @catch (id e) { fb = nil; }
    if (!fb) return -1;
    return fb == scene ? 1 : 0;
}
static BOOL DMIsSceneOfBundle(id s, NSString *bundle) {
    if (!s || !bundle.length || ![s respondsToSelector:NSSelectorFromString(@"identifier")] || ![s respondsToSelector:NSSelectorFromString(@"settings")]) return NO;
    NSString *sid = nil; @try { sid = [s valueForKey:@"identifier"]; } @catch (id e) {}
    return [sid isKindOfClass:[NSString class]] && [sid containsString:bundle];
}
static BOOL DMHostedViewSceneUsable(UIView *view, id sc, NSString *bundle) {
    if (!DMIsSceneOfBundle(sc, bundle)) return NO;
#if MSBD_WINDOW_SCENE_VETO_SHIPPED
    BOOL alive = DMSceneAlive(sc);
    BOOL viewInv = view ? DMObjBoolIvar(view, "_invalidated") : NO;
    BOOL presInv = NO;
    SEL presSel = NSSelectorFromString(@"presenter"), invSel = NSSelectorFromString(@"isInvalidated");
    if (view && [view respondsToSelector:presSel]) {
        id pres = nil; @try { pres = ((id (*)(id, SEL))objc_msgSend)(view, presSel); } @catch (id e) { pres = nil; }
        if (pres && [pres respondsToSelector:invSel]) presInv = ((BOOL (*)(id, SEL))objc_msgSend)(pres, invSel);
    }
    return MSBDHostedViewSceneUsable(1, alive, viewInv, presInv) != 0;
#else
    (void)view;
    return MSBDHostedViewSceneUsable(1, 1, 0, 0) != 0;
#endif
}
// The scene a window (stage) shows: the engine's own property where it has one (Aerial, MilkyWay4), otherwise the scene presentation view inside the
// window (any engine). Remembered on the stage (weakly) while it stays the same live scene. nil = not known.
static id DMStageScene(UIView *stage, NSString *bundle) {
    if (!stage || !bundle.length) return nil;
    DMWeakScene *box = objc_getAssociatedObject(stage, kStageSceneKey);
#if !MSBD_WINDOW_SCENE_VETO_SHIPPED
    if (box.scene && DMIsSceneOfBundle(box.scene, bundle)) return box.scene;
#endif
    id found = nil;
    for (NSString *k in @[@"scene", @"_scene"]) { id sc = nil; @try { sc = [stage valueForKey:k]; } @catch (id e) {} if (DMHostedViewSceneUsable(nil, sc, bundle)) { found = sc; break; } }
    if (!found) {
        NSMutableArray *queue = [NSMutableArray arrayWithObject:stage]; int seen = 0;
        while (queue.count && seen < 400 && !found) {
            UIView *v = queue.firstObject; [queue removeObjectAtIndex:0]; seen++;
            NSString *cn = NSStringFromClass([v class]);
            if ([cn containsString:@"ScenePresentationView"] || [cn containsString:@"SceneHostView"] || [cn containsString:@"SceneLayerHost"]) {   // (Aerial 5.0: _UISceneLayerHostContainerView)
                for (NSString *k in @[@"scene", @"_scene"]) { id sc = nil; @try { sc = [v valueForKey:k]; } @catch (id e) {} if (DMHostedViewSceneUsable(v, sc, bundle)) { found = sc; break; } }
            }
            [queue addObjectsFromArray:v.subviews];
        }
    }
    if (found) {
        if (box.scene != found) { DMWeakScene *b = [DMWeakScene new]; b.scene = found; objc_setAssociatedObject(stage, kStageSceneKey, b, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        return found;
    }
#if MSBD_WINDOW_SCENE_VETO_SHIPPED
    if (box.scene && DMHostedViewSceneUsable(nil, box.scene, bundle)) {
        NSString *bid = nil; @try { bid = [box.scene valueForKey:@"identifier"]; } @catch (id e) {}
        if (DMSceneManagerCurrentState(box.scene, bid) != 0) return box.scene;
    }
    if (box) objc_setAssociatedObject(stage, kStageSceneKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
#endif
    return nil;
}
MSBD_WINDOW_CORE_SHARED UIView *DMStageForBundle(NSString *bundleID);
// YES: this scene is the one the app's window shows -- or which one it is cannot be told (the window has not shown a scene yet, or the engine's
// window gives no way to find it): then every non-superseded scene of the app counts, as before. Only a scene that is KNOWN not to be the window's
// (another scene identifier, or a superseded FBScene object replaced by FrontBoard's current scene) is let go.
// (A guess by the scene's size is not safe: Zetsu's and MilkyWay4's window scenes are full-screen sized -- iPad 2, 02:12: such a guess kept a
// Zetsu window's only scene in the background, the window was closed as empty and the fight that followed tripped FrontBoard's assert.)
MSBD_WINDOW_CORE_SHARED BOOL DMSceneIsStageScene(id scene, NSString *bundle) {
#if MSBD_WINDOW_SCENE_VETO_SHIPPED
    DM_FEATURE_MARK("window-scene-veto-live");
#endif
    UIView *stage = DMStageForBundle(bundle);
    if (!stage) return YES;
    id stageScene = DMStageScene(stage, bundle);
#if MSBD_WINDOW_SCENE_VETO_SHIPPED
    NSString *sid = nil, *wid = nil;
    @try { sid = [scene valueForKey:@"identifier"]; } @catch (id e) {}
    if (stageScene) { @try { wid = [stageScene valueForKey:@"identifier"]; } @catch (id e) {} }
    int scCur = DMSceneManagerCurrentState(scene, sid);
    int winCur = stageScene ? (stageScene == scene ? scCur : DMSceneManagerCurrentState(stageScene, wid)) : -1;
    return MSBDIsWindowsScene(stageScene != nil, stageScene == scene, scCur, winCur,
                              [sid isKindOfClass:[NSString class]] ? sid.UTF8String : NULL,
                              [wid isKindOfClass:[NSString class]] ? wid.UTF8String : NULL) != 0;
#else
    return MSBDIsWindowsScene(stageScene != nil, stageScene == scene, -1, -1, NULL, NULL) != 0;
#endif
}
MSBD_WINDOW_CORE_SHARED NSString *DMShortSceneID(id scene) {
    NSString *sid = nil; @try { sid = [scene valueForKey:@"identifier"]; } @catch (id e) {}
    if (![sid isKindOfClass:[NSString class]]) return @"?";
    NSRange dash = [sid rangeOfString:@"-" options:NSBackwardsSearch];
    return dash.location != NSNotFound ? [sid substringFromIndex:dash.location + 1] : sid;
}
// 1.8.9.9 (190-F8): a window open while the iPad was locked missed a Light / Dark switch made then. At the lock SpringBoard sends the window's
// scene to the background, and a style change reaches only the scenes it shows; at the unlock it sends that app an update made from the scene's
// own settings (the old appearance) with foreground NO, which our veto turns into a foreground one (below, and after the unlock
// DMSetSceneForeground): the app came back with the appearance it had at the lock until the next live switch (seen with Zetsu, 18.5). The kept
// foreground update now also carries the appearance SpringBoard gives the scenes it shows (its main display scene manager's, else the screen's),
// set only when it differs. Nothing is sent from here: only the update passing through is completed. Stage Manager's and full-screen apps' scenes
// are SpringBoard's own (not here).
static BOOL DMKFTypeIs(id obj, SEL s, const char *want) {   // (the method's types without the offsets: "q@:" / "v@:q")
    Method m = obj ? class_getInstanceMethod(object_getClass(obj), s) : NULL;
    const char *t = m ? method_getTypeEncoding(m) : NULL;
    if (!t) return NO;
    char k[32]; size_t n = 0;
    for (; *t && n + 1 < sizeof k; t++) if (*t < '0' || *t > '9') k[n++] = *t;
    k[n] = 0;
    return !strcmp(k, want);
}
static long DMKeptFgStyleNow(const char **from) {
    id sm = DMCall(objc_getClass("SBSceneManagerCoordinator"), @"mainDisplaySceneManager");
    SEL st = NSSelectorFromString(@"userInterfaceStyle");
    if (sm && [sm respondsToSelector:st] && DMKFTypeIs(sm, st, "q@:")) {
        long v = (long)((long long (*)(id, SEL))objc_msgSend)(sm, st);
        if (v == UIUserInterfaceStyleLight || v == UIUserInterfaceStyleDark) { if (from) *from = "scene manager"; return v; }
    }
    if (from) *from = "screen";
    return (long)DMSystemInterfaceStyle();
}
MSBD_WINDOW_CORE_SHARED void DMKeptForegroundStyle(id copy, id scene, NSString *app) {
    if (!MSBD_KEPT_FG_STYLE || !copy) return;
    SEL get = NSSelectorFromString(@"userInterfaceStyle"), set = NSSelectorFromString(@"setUserInterfaceStyle:");
    if (![copy respondsToSelector:get] || ![copy respondsToSelector:set] || !DMKFTypeIs(copy, get, "q@:") || !DMKFTypeIs(copy, set, "v@:q")) {
        static BOOL said; if (!said) { said = YES; DMLog(@"[scene] the scene settings have no appearance to set here: a kept window keeps the one it has"); }
        return;
    }
    long have = (long)((long long (*)(id, SEL))objc_msgSend)(copy, get);
    const char *from = "";
    long want = DMKeptFgStyleNow(&from);
    if (have == want || (want != UIUserInterfaceStyleLight && want != UIUserInterfaceStyleDark)) return;
#if DEBUG
    if (DMTestFlag("/tmp/msb-keptstyle-probe")) {   // (step 0, Rule B: read only, nothing set)
        DMLog([NSString stringWithFormat:@"[scene] probe %@ (scene %@): kept in the foreground with appearance %ld, SpringBoard's (%s) is %ld: not set (probe)", app ?: @"?", DMShortSceneID(scene), have, from, want]);
        return;
    }
#endif
    ((void (*)(id, SEL, long long))objc_msgSend)(copy, set, (long long)want);
    DMLog([NSString stringWithFormat:@"[scene] %@: kept in the foreground with the current appearance (%@ -> %@, %s; scene %@)", app ?: @"?",
           have == UIUserInterfaceStyleDark ? @"dark" : @"light", want == UIUserInterfaceStyleDark ? @"dark" : @"light", from, DMShortSceneID(scene)]);
}
// The live scene of an app: the one its window shows when that is known; otherwise, of the scenes seen for the bundle, the one that received an
// update most recently and is still alive.
MSBD_WINDOW_CORE_SHARED id DMSceneForBundle(NSString *bundleID) {
    if (!bundleID.length) return nil;
    { UIView *stage = DMStageForBundle(bundleID); id sc = stage ? DMStageScene(stage, bundleID) : nil; if (sc) return sc; }
    id best = nil; double bestTime = -1.0;
    for (NSString *sid in [gSceneByID allKeys]) {
        if (![sid containsString:bundleID]) continue;
        id scene = gSceneByID[sid].scene;
        if (!scene) { [gSceneByID removeObjectForKey:sid]; continue; }   // gone with its app
        double when = gSceneUpdateTime[sid].doubleValue;
        if (when > bestTime) { best = scene; bestTime = when; }
    }
    return best;
}
// FrontBoard's own list, for an app whose scene our settings hook has not seen yet (iPad 2 / iOS 16: a full-screen app that is starting gets no
// settings update, so the watch below found no scene and waited its whole timeout -- 15 s behind the still picture). The foreground one first.
MSBD_WINDOW_CORE_SHARED id DMFrontBoardSceneForBundle(NSString *bundleID) {
    id mgr = DMCall(objc_getClass("FBSceneManager"), @"sharedInstance");
    SEL q = NSSelectorFromString(@"scenesPassingTest:");
    if (!bundleID.length || ![mgr respondsToSelector:q]) return nil;
    NSString *key = [bundleID stringByAppendingString:@"-"];   // ("sceneID:<bundle>-<UUID>" / "-default")
    id list = nil;
    @try { list = ((id (*)(id, SEL, id))objc_msgSend)(mgr, q, ^BOOL(id sc) { NSString *i = nil; @try { i = [sc valueForKey:@"identifier"]; } @catch (id e) {} return [i isKindOfClass:[NSString class]] && [i containsString:key]; }); } @catch (id e) {}
    if (![list respondsToSelector:@selector(countByEnumeratingWithState:objects:count:)]) return nil;   // (an NSSet on iOS 16)
    id any = nil;
    for (id sc in (id<NSFastEnumeration>)list) { BOOL fg = NO; @try { fg = [[[sc valueForKey:@"settings"] valueForKey:@"foreground"] boolValue]; } @catch (id e) {} if (fg) return sc; any = sc; }
    return any;
}
// "The app has drawn its first frame": FrontBoard's own content state of the app's scene (-[FBScene contentState]; 2 = ready, i.e. the app
// has committed its first frame to the scene's layers). Checked on every display frame (CADisplayLink) from the moment it is asked, so the
// answer comes within one frame of FrontBoard knowing it -- no fixed delay. done(YES) when ready (and the app in front, if asked), done(NO) at
// the timeout. Used by the full-screen-first window launches (WhatsApp) on every engine.
@interface DMDrawnWatch : NSObject
@property (nonatomic, copy) NSString *bundleID;
@property (nonatomic, copy) void (^done)(BOOL ready);
@property (nonatomic, strong) CADisplayLink *link;
@property (nonatomic) CFTimeInterval began, deadline;
@property (nonatomic) long long lastState;
@property (nonatomic) BOOL needFront;
@end
static NSMutableSet<DMDrawnWatch *> *gDrawnWatches;
@implementation DMDrawnWatch
- (void)tick:(CADisplayLink *)l {
    CFTimeInterval now = CACurrentMediaTime();
    // The window's own scene when the app has a window; else FrontBoard's live (foreground first) scene of the app -- not our list's newest, which
    // after a force quit is still the dead process's old scene for up to a second (iPad 2); our list only as the last resort.
    UIView *stage = DMStageForBundle(self.bundleID);
    id scene = stage ? DMStageScene(stage, self.bundleID) : nil;
    BOOL fromFB = NO;
    if (!scene) { scene = DMFrontBoardSceneForBundle(self.bundleID); fromFB = scene != nil; }
    if (!scene) scene = DMSceneForBundle(self.bundleID);
    long long st = -1;
    if (scene && [scene respondsToSelector:@selector(contentState)]) st = ((long long (*)(id, SEL))objc_msgSend)(scene, @selector(contentState));
    if (st != self.lastState) { self.lastState = st; DMLog([NSString stringWithFormat:@"[drawn] %@: scene content state %lld at +%.2f s (%@ %@%@)", self.bundleID, st, now - self.began, scene ? NSStringFromClass([scene class]) : @"no scene", scene ? DMShortSceneID(scene) : @"", fromFB ? @", FrontBoard's list" : @""]); }
    BOOL front = !self.needFront || [[DMFrontApp() bundleIdentifier] isEqualToString:self.bundleID];
    BOOL ready = st >= 2 && front;
    if (!ready && now < self.deadline) return;
    [l invalidate]; self.link = nil;
    void (^done)(BOOL) = self.done; self.done = nil;
    [gDrawnWatches removeObject:self];
    if (done) done(ready);
}
@end
void DMWhenAppDrawn(NSString *bundleID, BOOL needFront, double timeout, void (^done)(BOOL ready)) {
    if (!gDrawnWatches) gDrawnWatches = [NSMutableSet set];
    DMDrawnWatch *w = [DMDrawnWatch new];
    w.bundleID = bundleID; w.done = done; w.needFront = needFront; w.lastState = -2;
    w.began = CACurrentMediaTime(); w.deadline = w.began + timeout;
    [gDrawnWatches addObject:w];
    w.link = [CADisplayLink displayLinkWithTarget:w selector:@selector(tick:)];
    [w.link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
}
// Turning a full-screen app into a window: Aerial sends the app to the Home Screen first and shows the window about half a second later.
// A picture of the app ("cover") is held over the screen from the moment of the tap, hiding the Home Screen hop; when the window appears,
// the picture shrinks into the window's spot while the window (which holds the same picture until its app has settled) fades in.
static UIColor *gVeilColor = nil;            // fallback colour under the picture
static CFTimeInterval gVeilColorTime = 0;    // when the cover was made
static UIView *gStageCover = nil, *gCoverSnap = nil, *gVeilSnap = nil;
static void DMStageCoverRemove(void) {
    [gStageCover.layer removeAllAnimations];
    [gStageCover removeFromSuperview];
    gStageCover = nil; gCoverSnap = nil;
}
// forEntrance NO: an app is being launched as a window from the Home Screen (or a menu). The cover only hides SpringBoard's own launch
// animation (a white splash zooming up); the new window fades in over it, then it goes.
// A still picture of the whole screen as it is now (every app's content too), turned to the interface orientation: the cover's picture. A
// -[UIScreen snapshotViewAfterScreenUpdates:] replica is drawn by the render server in the display's own orientation and turns with it: while
// SpringBoard brought an app full screen out of an Aerial window (green), the cover was drawn sideways and squeezed for 0.3 s (iPad 2 in landscape,
// frame by frame, 24 Oct 2026). nil when no capture can be made for this window (then the replica, as before).
static UIView *DMScreenStillView(CGRect bounds) {
    // (the render server's own picture of the display, as the debug burst_ takes it: about 30 ms here, where UIKit's _UICreateScreenUIImage took
    //  180 ms on the main thread and held the transition up)
    id disp = DMCall(objc_getClass("CADisplay"), @"mainDisplay");
    NSString *name = DMCall(disp, @"name");
    id mode = DMCall(disp, @"currentMode");
    long w = mode ? ((long (*)(id, SEL))objc_msgSend)(mode, NSSelectorFromString(@"width")) : 0, h = mode ? ((long (*)(id, SEL))objc_msgSend)(mode, NSSelectorFromString(@"height")) : 0;
    void (*render)(mach_port_t, CFStringRef, void *, int, int) = dlsym(RTLD_DEFAULT, "CARenderServerRenderDisplay");
    void *(*create)(CFDictionaryRef) = dlsym(RTLD_DEFAULT, "IOSurfaceCreate");
    int (*lock)(void *, uint32_t, uint32_t *) = dlsym(RTLD_DEFAULT, "IOSurfaceLock");
    int (*unlock)(void *, uint32_t, uint32_t *) = dlsym(RTLD_DEFAULT, "IOSurfaceUnlock");
    void *(*baseOf)(void *) = dlsym(RTLD_DEFAULT, "IOSurfaceGetBaseAddress");
    size_t (*rowOf)(void *) = dlsym(RTLD_DEFAULT, "IOSurfaceGetBytesPerRow");
    if (![name isKindOfClass:[NSString class]] || w <= 0 || h <= 0 || w > 8000 || h > 8000 || !render || !create || !lock || !unlock || !baseOf || !rowOf) return nil;
    CGFloat scale = [UIScreen mainScreen].scale;
    CGSize native = CGSizeMake(w / scale, h / scale);   // (points, the display's own orientation)
    long o = DMRealInterfaceOrientation();
    // The turn the picture needs: the interface's own turn from portrait, less the display's. The render server draws the display as its panel lies:
    // portrait up on the iPad 2 (16.7.7), but landscape -- interface orientation 3 up -- on the M1 (15.6.1), where the still was refused for its
    // shape and every cover was a replica (1.7.7; DisplayTurn.h, Mac-tested against iOS's fixed coordinate space)
    CGFloat angle = (CGFloat)MSBDStillAngle(o, native.width, native.height);
    BOOL quarter = MSBDStillQuarter(angle);   // (a quarter turn: the picture's sides swap)
    CGSize shown = quarter ? CGSizeMake(native.height, native.width) : native;
    if (fabs(shown.width - bounds.size.width) > 2.0 || fabs(shown.height - bounds.size.height) > 2.0) return nil;   // (not this window's screen shape)
    int bpr = (int)(w * 4); bpr = (bpr + 63) & ~63;
    NSDictionary *props = @{ @"IOSurfaceWidth": @(w), @"IOSurfaceHeight": @(h), @"IOSurfaceBytesPerElement": @4, @"IOSurfaceBytesPerRow": @(bpr),
                             @"IOSurfaceAllocSize": @(bpr * h), @"IOSurfacePixelFormat": @((unsigned)'BGRA'), @"IOSurfaceIsGlobal": @YES };
    void *surf = create((__bridge CFDictionaryRef)props);
    if (!surf) return nil;
    render(0, (__bridge CFStringRef)name, surf, 0, 0);
    lock(surf, 1, NULL);
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef src = CGBitmapContextCreate(baseOf(surf), (size_t)w, (size_t)h, 8, rowOf(surf), cs, kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
    CGImageRef full = src ? CGBitmapContextCreateImage(src) : NULL;
    unlock(surf, 1, NULL);
    if (src) CGContextRelease(src);
    CGColorSpaceRelease(cs);
    CFRelease(surf);
    if (!full) return nil;
    UIImage *img = [UIImage imageWithCGImage:full scale:scale orientation:UIImageOrientationUp];
    CGImageRelease(full);
    UIImageView *iv = [[UIImageView alloc] initWithImage:img];
    iv.bounds = CGRectMake(0, 0, native.width, native.height);
    iv.center = CGPointMake(bounds.size.width / 2.0, bounds.size.height / 2.0);
    iv.transform = CGAffineTransformMakeRotation(angle);
    UIView *box = [[UIView alloc] initWithFrame:CGRectMake(0, 0, bounds.size.width, bounds.size.height)];
    box.clipsToBounds = YES; box.userInteractionEnabled = NO;
    [box addSubview:iv];
    DM_FEATURE_MARK("cover-still-picture");
    return box;
}
// A second view of a cover's picture: the same still, turned the same way (green's zoom, DMAerialToFullScreen), or another replica of the screen
// when the cover is one (taken at the same moment, before anything on the screen has changed).
static UIView *DMScreenStillCopy(UIView *still, CGRect bounds) {
    UIImageView *iv = [still.subviews.firstObject isKindOfClass:[UIImageView class]] ? still.subviews.firstObject : nil;
    if (!iv.image) return [[UIScreen mainScreen] snapshotViewAfterScreenUpdates:NO];
    UIImageView *c = [[UIImageView alloc] initWithImage:iv.image];
    c.bounds = iv.bounds; c.center = iv.center; c.transform = iv.transform;
    UIView *box = [[UIView alloc] initWithFrame:CGRectMake(0, 0, bounds.size.width, bounds.size.height)];
    box.clipsToBounds = YES; box.userInteractionEnabled = NO;
    [box addSubview:c];
    return box;
}
static void DMStageCoverPrepare(BOOL forEntrance) {
    DMStageCoverRemove();
    UIWindow *host = DMStatusBarWindow();
    CFTimeInterval stillT0 = CACurrentMediaTime();
    UIView *still = host ? DMScreenStillView(host.bounds) : nil;
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[aerial] cover picture: %@ in %.1f ms", still ? @"still capture" : @"replica (no still)", (CACurrentMediaTime() - stillT0) * 1000.0]);
    UIView *a = host ? (still ?: [[UIScreen mainScreen] snapshotViewAfterScreenUpdates:NO]) : nil;
    UIView *b = forEntrance && host ? [[UIScreen mainScreen] snapshotViewAfterScreenUpdates:NO] : nil;
    gVeilColor = nil; gVeilSnap = nil;
    if (!a || (forEntrance && !b)) return;
    UIView *cover = [[UIView alloc] initWithFrame:host.bounds];
    cover.clipsToBounds = YES;
    cover.userInteractionEnabled = NO;
    a.layer.anchorPoint = CGPointZero;
    a.frame = CGRectMake(0, 0, host.bounds.size.width, host.bounds.size.height);
    [cover addSubview:a];
    [host insertSubview:cover atIndex:0];   // above the app and the Home Screen, under the status bar itself
    gStageCover = cover; gCoverSnap = a;
    if (forEntrance) {
        gVeilSnap = b;
        gVeilColor = DMSystemInterfaceStyle() == UIUserInterfaceStyleDark ? [UIColor blackColor] : [UIColor whiteColor];
        gVeilColorTime = CACurrentMediaTime();
    }
    UIView *mine = cover;   // whatever goes wrong, never leave a frozen screen behind
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(4.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (gStageCover == mine) DMStageCoverRemove(); });
    DMLog(forEntrance ? @"[aerial] cover placed over the screen for the window transition" : @"[aerial] cover placed over the screen for a window launch");
}
// After a window is closed, Aerial keeps pushing the window's old size at the app's scene for a moment (the app then comes up full screen
// but laid out for the window). For a short while every update for that app is turned into a full-screen one.
MSBD_WINDOW_CORE_SHARED CFTimeInterval gLockingUntil;
MSBD_WINDOW_CORE_SHARED NSString *DMStageBundle(UIView *stage);
MSBD_WINDOW_CORE_SHARED NSArray<UIView *> *DMAerialStages(void);
MSBD_WINDOW_CORE_SHARED BOOL DMScreenOnAndUnlocked(void) {
    if (CACurrentMediaTime() < gLockingUntil) return NO;
    // (iPadOS 17+: not while SpringBoard is starting or off the main thread -- the lock screen manager may not be asked then; issue #1, 18.2.1)
    if (DMNewOS() && (![NSThread isMainThread] || DMStarting())) return NO;
    id lock = DMSBManager("SBLockScreenManager");
    if (DMLockUp(lock)) return NO;   // (respondsToSelector-guarded)
    id backlight = DMSBManager("SBBacklightController");
    SEL on = NSSelectorFromString(@"screenIsOn");
    if ([backlight respondsToSelector:on] && !((BOOL (*)(id, SEL))objc_msgSend)(backlight, on)) return NO;
    return YES;
}
MSBD_WINDOW_CORE_SHARED BOOL DMSettingsForeground(id settings) {
    SEL sel = NSSelectorFromString(@"isForeground");
    return [settings respondsToSelector:sel] && ((BOOL (*)(id, SEL))objc_msgSend)(settings, sel);
}
MSBD_WINDOW_CORE_SHARED UIView *DMStageForBundle(NSString *bundleID);
static BOOL DMKeepWindowedApp(id app, NSString *what) {   // is this app a window that must stay in the foreground? (app: a bundle id or an application)
    NSString *bundle = [app isKindOfClass:[NSString class]] ? app : ([app respondsToSelector:@selector(bundleIdentifier)] ? [app bundleIdentifier] : nil);
    UIView *stage = bundle.length ? DMStageForBundle(bundle) : nil;
    if (!stage || [objc_getAssociatedObject(stage, kStageClosingKey) boolValue] || !DMScreenOnAndUnlocked()) return NO;
    if (DMStageMinimized(stage)) return NO;   // (minimized: its app may go to the background, see DMSyncMinimizedScenes)
    if ([bundle isEqualToString:gFullFrameGuardBundle] && CACurrentMediaTime() < gFullFrameGuardUntil) return NO;
    if (DMTestFlag("/tmp/macstatusbar-debug")) {
        NSMutableString *trace = [NSMutableString string]; NSArray *st = [NSThread callStackSymbols];
        for (NSUInteger i = 1; i < st.count && i < 9; i++) [trace appendFormat:@"\n      %@", st[i]];
        DMLog([NSString stringWithFormat:@"[keepfg] %@ of %@ refused (window):%@", what, bundle, trace]);
    }
    return YES;
}
// A window's scene is kept in the foreground when SpringBoard sends it to the background (see below). During some turns of a full-screen
// app (M1, iOS 15: landscape -> upside down with Safari full screen and windows open) SpringBoard does not accept that answer and asks again
// ~125 times a second for 6-9 s; the turn waits for it and the screen stayed landscape. So when one scene is asked more than 10 times within a
// second, the request is let through (the app goes to the background for a moment, the turn completes) and once SpringBoard has been quiet
// for a second the window's app is brought back to the foreground by us. Kill switch for the veto itself: /tmp/msb-nokeepfg.
static NSMutableDictionary<NSString *, NSMutableArray *> *gKeepFgFlood;   // scene id -> [count, window start, last request, yielding]
MSBD_WINDOW_CORE_SHARED BOOL DMKeepFgShouldYield(id scene, NSString *sid, NSString *bundle) {
    if (DMTestFlag("/tmp/msb-nokeepfg")) return YES;
    if (!sid.length) return NO;
    if (!gKeepFgFlood) gKeepFgFlood = [NSMutableDictionary dictionary];
    CFTimeInterval now = CACurrentMediaTime();
    NSMutableArray *e = gKeepFgFlood[sid];
    if (!e) { e = [NSMutableArray arrayWithObjects:@0, @(now), @(now), @NO, nil]; gKeepFgFlood[sid] = e; }
    BOOL yielding = [e[3] boolValue];
    if (yielding && now - [e[2] doubleValue] > 1.0) yielding = NO;   // (a new episode after a quiet second)
    if (now - [e[1] doubleValue] > 1.0) { e[0] = @0; e[1] = @(now); }
    e[0] = @([e[0] intValue] + 1); e[2] = @(now);
    if (!yielding && [e[0] intValue] > 10) {
        yielding = YES;
        DMLog([NSString stringWithFormat:@"[scene] %@: SpringBoard insists on the background (%d requests within a second): let through, the window comes back once it is quiet", bundle, [e[0] intValue]]);
    }
    e[3] = @(yielding);
    if (yielding) {
        __weak id weakScene = scene; NSString *sidCopy = [sid copy], *bundleCopy = [bundle copy];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            NSMutableArray *e2 = gKeepFgFlood[sidCopy];
            if (!e2 || ![e2[3] boolValue] || CACurrentMediaTime() - [e2[2] doubleValue] < 1.0) return;   // (still busy: a later block does it)
            e2[3] = @NO; e2[0] = @0;
            id sc = weakScene;
            if (!sc || !DMStageForBundle(bundleCopy) || !DMScreenOnAndUnlocked()) return;
            BOOL ok = DMSetSceneForeground(sc);
            DMLog([NSString stringWithFormat:@"[scene] %@: quiet again, window brought back to the foreground (%d)", bundleCopy, ok]);
        });
    }
    return yielding;
}
// A settings update that would send a window's app to the background becomes one that keeps it in the foreground (see the notes at the other hook).
MSBD_WINDOW_CORE_SHARED id DMKeepWindowedSettings(id scene, id settings, id context, NSString *path) {
    if (![settings respondsToSelector:NSSelectorFromString(@"isForeground")] || DMSettingsForeground(settings) || !DMScreenOnAndUnlocked()) return settings;
    NSString *sid = nil; @try { sid = [scene valueForKey:@"identifier"]; } @catch (id e) {}
    if (![sid hasPrefix:@"sceneID:"]) return settings;
    NSString *windowed = nil;
    for (UIView *st in DMAerialStages()) { NSString *b = DMStageBundle(st); if (b.length && [sid containsString:b]) { windowed = b; break; } }
    if (!windowed) return settings;
    BOOL guard = [windowed isEqualToString:gFullFrameGuardBundle] && CACurrentMediaTime() < gFullFrameGuardUntil;
    if (guard) return settings;
    id current = nil; @try { current = [scene valueForKey:@"settings"]; } @catch (id e) {}
    BOOL currentFg = current ? DMSettingsForeground(current) : YES;
    if (!context && !currentFg && !MSBDShouldVetoWindowBackground(0, 0, 0, 1, 0, 1, 0, 1, 1)) return settings;
    UIView *stage = DMStageForBundle(windowed);
    BOOL stageLive = !stage || DMStageIsLiveWindow(stage);
    BOOL stageMin = stage && DMStageMinimized(stage);   // (a minimized window's app goes to the background like any app: its notifications show as banners)
    if (!stageLive || stageMin) return settings;
    BOOL alive = DMSceneAlive(scene);
    if (!alive) { DMLog([NSString stringWithFormat:@"[scene] %@: scene %@ is ending (invalid or its app is not running): not kept", windowed, DMShortSceneID(scene)]); return settings; }
    BOOL isWin = DMSceneIsStageScene(scene, windowed);
    if (!isWin) { DMLog([NSString stringWithFormat:@"[scene] %@: scene %@ is not the window's scene, may go to the background", windowed, DMShortSceneID(scene)]); return settings; }
    if (!MSBDShouldVetoWindowBackground(context != nil, currentFg, 0, 1, 0, stageLive, stageMin, alive, isWin)) return settings;
    if (DMKeepFgShouldYield(scene, sid, windowed)) return settings;
    id copy = [settings mutableCopy];
    if (![copy respondsToSelector:NSSelectorFromString(@"setForeground:")]) return settings;
    ((void (*)(id, SEL, BOOL))objc_msgSend)(copy, NSSelectorFromString(@"setForeground:"), YES);
    DMKeptForegroundStyle(copy, scene, windowed);   // (1.8.9.9, 190-F8: and today's Light / Dark)
    NSMutableString *trace = [NSMutableString string];
    if (DMTestFlag("/tmp/macstatusbar-debug")) { NSArray *st = [NSThread callStackSymbols]; for (NSUInteger i = 1; i < st.count && i < 10; i++) [trace appendFormat:@"\n      %@", st[i]]; }
    DMLog([NSString stringWithFormat:@"[scene] %@ is a window: kept in the foreground (%@, scene %@)%@", windowed, path, DMShortSceneID(scene), trace]);
    return copy;
}
// The on-screen keyboard is drawn by the app for ITS interface orientation, so a window's app scene must agree with what the keyboard host is set up for.
//  - iPadOS 16: a window's scene is "portrait" (orientation 1, the frame in landscape dimensions) when Aerial opens it fresh; the keyboard picture is then upright
//    and laid out for a portrait screen, which the keyboard fix knows how to place. An app that was full screen in landscape before it became a window keeps
//    the landscape orientation (3 or 4, frame dimensions swapped): its keyboard picture is laid out for the landscape screen and turned inside its canvas, and
//    it came up sideways or not at all. So on iPadOS 16 a window's scene is always kept at orientation 1.
//  - iPadOS 15: Aerial turns the keyboard host by the scene's orientation (portrait canvas, turned for landscape). That is right while the scene and the
//    screen agree, but a window's scene keeps the orientation it was opened in when the iPad is turned, so its keyboard picture no longer fits (it zoomed
//    out of bounds or disappeared). So on iPadOS 15 a window's scene is put back in line with the screen (portrait or landscape) whenever they differ.
//  - iPadOS 15, a half turn (landscape 3 <-> 4): the screen keeps its shape, so the scene used to keep its old side -- the app then drew for the
//    other landscape and Aerial turned its keyboard host the wrong way round, and the render server's pictures of such a window took seconds
//    (F5, M1 7 Oct: 1-3.5 s per window after 4 -> 3). Its scene follows the screen to the exact side now (DMLandscapeSide: SpringBoard's active
//    interface orientation first -- statusBarOrientation follows the front scene, which may be this very window). Portrait half turns unchanged.
static long DMWantedSceneOrientation(long current) {
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 16) return 1;
    CGSize screen = [UIScreen mainScreen].bounds.size;
    BOOL screenLandscape = screen.width > screen.height, sceneLandscape = current == 3 || current == 4;
    if (current != 1 && current != 2 && !sceneLandscape) return current;   // (an unknown value is left alone; 2 is upright too, held upside down: taken for unknown, a window stayed upright and small in landscape, 678)
    if (screenLandscape && sceneLandscape && !DMTestFlag("/tmp/msw-nohalfturn")) { long side = DMLandscapeSide(); return side == 3 || side == 4 ? side : current; }   // (the half turn; the flag: the old way, a debug comparison)
    if (screenLandscape == sceneLandscape) return current;
    if (!screenLandscape) return 1;
    long o = ((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"statusBarOrientation"));
    if (o != 3 && o != 4) { long l = DMLandscapeSide(); o = l ? l : gLastConfidentLandscapeOrientation; }   // (see DMLandscapeSide)
    return o;
}
// The half turn and what the app supports (1.4 logic test I-7): the side above was given without asking the app. Windowed iPad apps support all
// four orientations (iPad multitasking requires it), but an app that sets UIRequiresFullScreen can be a window too (DMAppNeedsFullScreen keeps only
// fixed-axis games full screen) and may support one landscape side only. Its scene's client settings say what it supports right now (the mask
// its root view controller reports, as SpringBoard reads it for a full-screen app): a side it does not support is not forced on it -- it keeps
// its own, as iPadOS keeps a full-screen app in an orientation it supports. 90-degree turns are unchanged (the scene's shape follows the screen).
static NSString *DMBundleOfSceneID(id scene);   // (defined with the scene identifiers further down)
// The orientations an app declares in its Info.plist (UISupportedInterfaceOrientations~ipad, else the plain key), as a UIInterfaceOrientationMask
// (bit 1 << orientation); 0 = none declared or not readable (not cached then). Cached per app.
static unsigned long DMAppDeclaredOrientations(NSString *bundleID) {
    if (!bundleID.length) return 0;
    static NSMutableDictionary<NSString *, NSNumber *> *cache; static unsigned gen;
    if (!cache || gen != MSBDAppsGen()) { gen = MSBDAppsGen(); cache = [NSMutableDictionary dictionary]; }
    NSNumber *known = cache[bundleID];
    if (known) return known.unsignedLongValue;
    NSURL *url = nil; @try { url = [DMProxyForBundle(bundleID) valueForKey:@"bundleURL"]; } @catch (id e) {}
    NSDictionary *info = [url isKindOfClass:[NSURL class]] ? [NSDictionary dictionaryWithContentsOfURL:[url URLByAppendingPathComponent:@"Info.plist"]] : nil;
    id o = info[@"UISupportedInterfaceOrientations~ipad"] ?: info[@"UISupportedInterfaceOrientations"];
    unsigned long mask = 0;
    if ([o isKindOfClass:[NSArray class]]) for (id x in o) {
        if (![x isKindOfClass:[NSString class]]) continue;
        if ([x isEqualToString:@"UIInterfaceOrientationPortrait"]) mask |= 1UL << 1;
        else if ([x isEqualToString:@"UIInterfaceOrientationPortraitUpsideDown"]) mask |= 1UL << 2;
        else if ([x isEqualToString:@"UIInterfaceOrientationLandscapeRight"]) mask |= 1UL << 3;
        else if ([x isEqualToString:@"UIInterfaceOrientationLandscapeLeft"]) mask |= 1UL << 4;
    }
    if (mask) cache[bundleID] = @(mask);
    return mask;
}
static unsigned long DMSceneSupportedOrientations(id scene) {   // (UIInterfaceOrientationMask: bit 1 << orientation; 0 = not known)
    if (!scene) return 0;
    id cl = nil;
    @try { if ([scene respondsToSelector:NSSelectorFromString(@"clientSettings")]) cl = ((id (*)(id, SEL))objc_msgSend)(scene, NSSelectorFromString(@"clientSettings")); } @catch (id e) { cl = nil; }
    SEL sup = NSSelectorFromString(@"supportedInterfaceOrientations");
    unsigned long mask = [cl respondsToSelector:sup] ? ((unsigned long (*)(id, SEL))objc_msgSend)(cl, sup) : 0;
    // (iPadOS 15.6.1 leaves that mask at 0 in every window's scene -- read on the M1, 9 Oct (sceneorient: Clock, Settings, Stocks, Tips) -- so the
    //  app's own declaration is asked then: the orientations it lists in its Info.plist, which iPadOS keeps a full-screen app within)
    if (!(mask & 0x1E)) mask = DMAppDeclaredOrientations(DMBundleOfSceneID(scene));
#if DEBUG
    {   // (test: /tmp/msb-fakemask holding "<bundle id> <mask>" -- that app's scene reports that mask; e.g. 10 = portrait + landscape 3 only)
        NSArray *f = [[[NSString stringWithContentsOfFile:@"/tmp/msb-fakemask" encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] componentsSeparatedByString:@" "];
        NSString *sid = nil; @try { sid = [scene valueForKey:@"identifier"]; } @catch (id e) {}
        if (f.count == 2 && [sid isKindOfClass:[NSString class]] && [sid containsString:f[0]]) mask = (unsigned long)[f[1] longLongValue];
    }
#endif
    return mask & 0x1E;   // (the four orientations only)
}
static long DMWantedSceneOrientationOf(id scene, long current) {
    long want = DMWantedSceneOrientation(current);
    if (want == current || !(current == 3 || current == 4) || !(want == 3 || want == 4)) return want;   // (only the half turn is asked about)
    unsigned long mask = DMSceneSupportedOrientations(scene);
    if (mask && !(mask & (1UL << want))) {
        static NSMutableDictionary<NSString *, NSNumber *> *told; if (!told) told = [NSMutableDictionary dictionary];
        NSString *sid = nil; @try { sid = [scene valueForKey:@"identifier"]; } @catch (id e) {}
        NSString *key = [NSString stringWithFormat:@"%@|%ld", sid, want];
        if (CACurrentMediaTime() - told[key].doubleValue > 30.0) { told[key] = @(CACurrentMediaTime()); DMLog([NSString stringWithFormat:@"[scene] %@: the screen is at %ld, which its app does not support (orientations mask %lu): the scene keeps %ld", DMBundleOfSceneID(scene) ?: DMShortSceneID(scene), want, mask, current]); }
        return current;
    }
    return want;
}
long DMWantedSceneOrientationForBundle(NSString *bundleID, long current) { return DMWantedSceneOrientationOf(bundleID.length ? DMSceneForBundle(bundleID) : nil, current); }   // (Zetsu's record of the app's orientation, DMZetsuSyncAppOrientation above: as its scene gets it)
#if MSBD_EXT15
// (the iPadOS 15 TV desktop) A scene whose settings put it on another display than the iPad's is not an iPad window: our iPad window rules (landscape
// orientation, minimized -> background, the keyboard's focus) leave it alone. Asked while the TV desktop is armed (DM_EXT15); Zetsu's frame rule
// (DMZetsuFlexSettings) asks with any second display, on every iPadOS.
BOOL MSBExt15SettingsOnOtherDisplay(id settings) {
    id cfg = [settings respondsToSelector:NSSelectorFromString(@"displayConfiguration")] ? DMCall(settings, @"displayConfiguration") : nil;
    id mainCfg = [[UIScreen mainScreen] respondsToSelector:NSSelectorFromString(@"displayConfiguration")] ? DMCall([UIScreen mainScreen], @"displayConfiguration") : nil;
    id ident = DMCall(cfg, @"identity"), mainIdent = DMCall(mainCfg, @"identity");
    return ident && mainIdent && ![ident isEqual:mainIdent];
}
#endif
MSBD_WINDOW_CORE_SHARED id DMPortraitWindowSettings(id scene, id settings) {
    SEL orientationSel = NSSelectorFromString(@"interfaceOrientation"), setOrientation = NSSelectorFromString(@"setInterfaceOrientation:"), frameSel = NSSelectorFromString(@"frame"), setFrame = NSSelectorFromString(@"setFrame:");
    if (![settings respondsToSelector:orientationSel] || ![settings respondsToSelector:frameSel]) return settings;
#if MSBD_EXT15
    if (DM_EXT15 && MSBExt15SettingsOnOtherDisplay(settings)) return settings;   // (a TV scene follows the TV, not the iPad's landscape)
#endif
    long so = ((long (*)(id, SEL))objc_msgSend)(settings, orientationSel);
    long want = DMWantedSceneOrientationOf(scene, so);   // (I-7: a half turn only to a side the app supports)
    if (want == so) return settings;
    NSString *sid = nil; @try { sid = [scene valueForKey:@"identifier"]; } @catch (id e) {}
    if (![sid hasPrefix:@"sceneID:"]) return settings;
    NSString *windowed = nil;
    UIView *stage = nil;   // (every window, also one away on another Mac Switcher desktop: it comes back at the screen's side, F5)
    for (UIView *st in DMAerialStagesAll()) { NSString *b = DMStageBundle(st); if (b.length && [sid containsString:b]) { windowed = b; stage = st; break; } }
    if (!windowed || ([windowed isEqualToString:gFullFrameGuardBundle] && CACurrentMediaTime() < gFullFrameGuardUntil)) return settings;
    if (!stage || [objc_getAssociatedObject(stage, kStageClosingKey) boolValue]) return settings;
    id copy = [settings mutableCopy];
    if (![copy respondsToSelector:setOrientation] || ![copy respondsToSelector:setFrame]) return settings;
    CGRect f = ((CGRect (*)(id, SEL))objc_msgSend)(settings, frameSel);
    {   // (a frame that is the whole canvas belongs to a full-screen app or to a reset, not to the window: not touched)
        CGSize sc = [UIScreen mainScreen].bounds.size; CGFloat lo = MIN(sc.width, sc.height), hi = MAX(sc.width, sc.height);
        BOOL canvas = fabs(f.origin.x) < 0.5 && fabs(f.origin.y) < 0.5 && ((fabs(f.size.width - lo) < 0.5 && fabs(f.size.height - hi) < 0.5) || (fabs(f.size.width - hi) < 0.5 && fabs(f.size.height - lo) < 0.5));
        if (canvas) return settings;
    }
    BOOL wasLandscape = so == 3 || so == 4, willLandscape = want == 3 || want == 4;
    ((void (*)(id, SEL, long))objc_msgSend)(copy, setOrientation, want);
    if (wasLandscape != willLandscape) ((void (*)(id, SEL, CGRect))objc_msgSend)(copy, setFrame, CGRectMake(f.origin.x, f.origin.y, f.size.height, f.size.width));   // (landscape scenes hold their frame with width and height swapped)
    DMLog([NSString stringWithFormat:@"[scene] %@ is a window: orientation %ld -> %ld, frame %@ -> %@", windowed, so, want, NSStringFromCGRect(f), NSStringFromCGRect(((CGRect (*)(id, SEL))objc_msgSend)(copy, frameSel))]);
    return copy;
}
// Safety net (iPad 2, iOS 16, 2026-09-24): when an Aerial 5.0 window collapsed to nothing (its transform became all zeros), Aerial sized the app's scene
// to the collapsed window; SpringBoard's next restart then reconnected to the still-running app, tried to snapshot a scene of size ~0 and hit an
// assertion (-[XBApplicationSnapshot setReferenceSize:]) -- a crash loop into Safe Mode until the apps were killed. So an app scene never gets a
// frame smaller than 50 pt either way: the last sane frame it had is kept instead.
MSBD_WINDOW_CORE_SHARED int gSceneStackLogs = 0;
static int gSceneCreateLogs = 0;   // debug: log who creates the next n FrontBoard scenes (scenecreate_<n>)   // debug: log the caller of the next n scene updates
#if DEBUG
static int gSwitcherStackLogs = 0;   // debug: log the caller of the next n switcher transition events (swstack_<n>)
#endif
static NSMutableDictionary<NSString *, NSValue *> *gSaneSceneFrames;
MSBD_WINDOW_CORE_SHARED id DMSaneSceneSettings(id scene, id settings) {
    SEL frameSel = NSSelectorFromString(@"frame"), setFrameSel = NSSelectorFromString(@"setFrame:");
    if (![settings respondsToSelector:frameSel]) return settings;
    NSString *sid = nil; @try { sid = [scene valueForKey:@"identifier"]; } @catch (id e) {}
    if (![sid hasPrefix:@"sceneID:"]) return settings;
    CGRect f = ((CGRect (*)(id, SEL))objc_msgSend)(settings, frameSel);
    if (!gSaneSceneFrames) gSaneSceneFrames = [NSMutableDictionary dictionary];
    if (f.size.width >= 50.0 && f.size.height >= 50.0 && isfinite(f.size.width) && isfinite(f.size.height)) { gSaneSceneFrames[sid] = [NSValue valueWithCGRect:f]; return settings; }
    NSValue *good = gSaneSceneFrames[sid];
    if (!good) return settings;
    // iPadOS 17+ (untested versions; a tester on 18.7.2 crashed with Split View & Slide Over or Stage Manager on): there iPadOS itself sends tiny or
    // empty frames on purpose, so only the scenes of apps in one of OUR windows are corrected (15/16: as before).
    if (DMNewOS()) {
        BOOL ours = NO;   // (matched like the other helpers: a second window's scene ends in a UUID, not "-default")
        for (UIView *st in DMAerialStages()) { NSString *b = DMStageBundle(st); if (b.length && [sid containsString:b]) { ours = YES; break; } }
        if (!ours) return settings;
    }
    id copy = [settings respondsToSelector:@selector(mutableCopy)] ? [settings mutableCopy] : nil;
    if (![copy respondsToSelector:setFrameSel]) return settings;
    ((void (*)(id, SEL, CGRect))objc_msgSend)(copy, setFrameSel, good.CGRectValue);
    DMLog([NSString stringWithFormat:@"[scene] %@: a frame of %@ (window collapsed?) replaced by its last sane frame %@", [sid substringFromIndex:8], NSStringFromCGRect(f), NSStringFromCGRect(good.CGRectValue)]);
    return copy;
}
// Zetsu shows every app as its full-screen picture scaled into the window (per axis: a tiled, narrow window squashed the app to half its width).
// "Flex": the app is laid out at the window's own content size instead, like Aerial does, and shown 1:1. Zetsu keeps sending the app a full-screen
// frame; while a window is flexed those updates carry the window's content frame instead (gZetsuFlexFrames, bundle -> on-screen content rect).
static void DMZetsuFixBeforeCommit(NSString *bundle);
MSBD_WINDOW_CORE_SHARED id DMZetsuFlexSettings(id scene, id settings) {
    if (!gZetsuFlexFrames.count || ![settings respondsToSelector:NSSelectorFromString(@"frame")]) return settings;
    NSString *sid = nil; @try { sid = [scene valueForKey:@"identifier"]; } @catch (id e) {}
    if (![sid hasPrefix:@"sceneID:"]) return settings;
    NSValue *want = nil;
    for (NSString *b in gZetsuFlexFrames) if ([sid containsString:b]) { want = gZetsuFlexFrames[b]; break; }
    if (!want) return settings;
#if MSBD_EXT15
    if (DM_EXT15 && MSBExt15Updating()) return settings;   // (the iPadOS 15 desktop's own update: the size for its display first, while the app is still on the iPad's -- given the window's size again, both changed in one step and Tips lost its list)
    if ([UIScreen screens].count > 1 && MSBExt15SettingsOnOtherDisplay(settings)) return settings;   // (the app is on its way to an external display, or has a scene there: that display's size, not the iPad window's)
#endif
    CGRect f = ((CGRect (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"frame")), w = want.CGRectValue;
    // iPadOS 15 (M1, Phase 2b): a scene in a landscape orientation (3/4) holds its frame with width and height swapped (see DMPortraitWindowSettings);
    // the window's content rect handed over unswapped made the app lay itself out 643 x 932 in a 932 x 643 landscape window -- a narrow portrait
    // layout with Zetsu's khaki background filling the rest. (iPadOS 16 keeps windowed scenes at orientation 1, so nothing changes there.)
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 16 && [settings respondsToSelector:NSSelectorFromString(@"interfaceOrientation")]) {
        long so = ((long (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"interfaceOrientation"));
        if (so == 3 || so == 4) w.size = CGSizeMake(w.size.height, w.size.width);
    }
    if (CGRectEqualToRect(f, w)) return settings;
    id copy = [settings mutableCopy];
    if (![copy respondsToSelector:NSSelectorFromString(@"setFrame:")]) return settings;
    ((void (*)(id, SEL, CGRect))objc_msgSend)(copy, NSSelectorFromString(@"setFrame:"), w);
    {   // a full-screen frame (either way round) is Zetsu re-laying the window out: its content view is re-scaled right after (see DMZetsuFixBeforeCommit)
        CGSize sc = [UIScreen mainScreen].bounds.size; CGFloat lo = MIN(sc.width, sc.height), hi = MAX(sc.width, sc.height);
        BOOL canvas = fabs(f.origin.x) < 0.5 && fabs(f.origin.y) < 0.5 && ((fabs(f.size.width - lo) < 0.5 && fabs(f.size.height - hi) < 0.5) || (fabs(f.size.width - hi) < 0.5 && fabs(f.size.height - lo) < 0.5));
        if (canvas) for (NSString *b in gZetsuFlexFrames) if ([sid containsString:b]) { DMZetsuFixBeforeCommit(b); break; }
    }
    if ([copy respondsToSelector:NSSelectorFromString(@"setInterfaceOrientationMode:")]) ((void (*)(id, SEL, long long))objc_msgSend)(copy, NSSelectorFromString(@"setInterfaceOrientationMode:"), 2);
    static int told = 0; if (told++ < 40) DMLog([NSString stringWithFormat:@"[zflex] %@: frame %@ -> the window's content %@", [sid substringFromIndex:8], NSStringFromCGRect(f), NSStringFromCGRect(w)]);
    return copy;
}
// iPad 2 (2026-09-26): in a Zetsu window, Settings kept shrinking with black bars at the sides while scrolling up near the top of a page
// (portrait-size and wide windows alike, "Resize Apps to Fit Windows" on or off). Every touch-down in the window makes Zetsu call
// -[SpringBoard launchApplicationWithIdentifier:suspended:] and then, from a main-queue block, send the app its full-screen frame and put its
// content view back to its own "full-screen picture scaled into the window" layout (bounds 768 x 1024, transform host/screen per axis). The frame
// is corrected in the update itself (above), but the content view's scale landed on the screen until the watcher's next pass put it back (up to a
// few tenths of a second): the app, laid out at the window's size, drawn at half its width (measured: ~20 display frames per scroll). The main
// fix is DMZetsuContentView below (the picture's view does not take Zetsu's scale at all); this is the backstop for everything else in the window
// (its layer hosts, a picture view of another class): when such a full-screen frame is corrected, the window is put right again at the commit
// of that transaction and just before Core Animation commits (a run-loop observer ordered in front of the commit) for the next 0.25 s.
// Kill switch: /tmp/msb-zetsu-noprecommit. Verbose log: /tmp/msb-zflexlog.
static NSMutableSet<NSString *> *gZetsuPreCommitBundles;
static CFTimeInterval gZetsuPreCommitUntil;
static void DMZetsuPreCommitPass(NSString *via) {
    if (!gZetsuPreCommitBundles.count) return;
    BOOL diag = DMTestFlag("/tmp/msb-zflexlog");
    for (NSString *b in [gZetsuPreCommitBundles allObjects]) {
        UIWindow *w = DMZetsuWindowFor(b);
        if (!w || w.hidden || DMStageMinimized(w) || [objc_getAssociatedObject(w, kStageClosingKey) boolValue] || !gZetsuFlexFrames[b]) { [gZetsuPreCommitBundles removeObject:b]; continue; }
        UIView *host = nil; @try { host = [DMZetsuController(w) valueForKey:@"hosts"]; } @catch (id e) {}
        UIView *content = [host isKindOfClass:[UIView class]] ? host.subviews.firstObject : nil;
        if (!content) continue;
        CGSize hs = host.bounds.size, cs = content.bounds.size;
        BOOL scaled = !CGAffineTransformIsIdentity(content.transform) || fabs(cs.width - hs.width) > 0.5 || fabs(cs.height - hs.height) > 0.5;
        if (!scaled) continue;
        NSArray *anims = content.layer.animationKeys;
        [UIView performWithoutAnimation:^{ DMZetsuFixScale(w); }];
        if (anims.count) { [content.layer removeAllAnimations]; }
        static CFTimeInterval lastLog = 0; static int burst = 0;
        if (CACurrentMediaTime() - lastLog > 5.0) burst = 0;
        if (burst++ < 2 || diag) { lastLog = CACurrentMediaTime(); DMLog([NSString stringWithFormat:@"[zflex] %@: Zetsu scaled the window's content again (size %@, animations %lu): put back before it was drawn (%@)", b, NSStringFromCGSize(cs), (unsigned long)anims.count, via]); }
    }
}
static void DMZetsuFixBeforeCommit(NSString *bundle) {
    if (!bundle.length || DMTestFlag("/tmp/msb-zetsu-noprecommit")) return;
    if (!gZetsuPreCommitBundles) gZetsuPreCommitBundles = [NSMutableSet set];
    [gZetsuPreCommitBundles addObject:bundle];
    gZetsuPreCommitUntil = CACurrentMediaTime() + 0.25;
    {   // the transaction this update is part of: Zetsu re-scales the content view right after sending the update, in the same transaction
        static CFTimeInterval handlerAdded = 0;
        if (CACurrentMediaTime() - handlerAdded > 0.002 && [CATransaction respondsToSelector:NSSelectorFromString(@"addCommitHandler:forPhase:")]) {
            handlerAdded = CACurrentMediaTime();
            void (^handler)(void) = ^{ @try { DMZetsuPreCommitPass(@"at the commit"); } @catch (NSException *e) {} };
            @try { ((void (*)(id, SEL, id, int))objc_msgSend)([CATransaction class], NSSelectorFromString(@"addCommitHandler:forPhase:"), handler, 1); }   // 1 = kCATransactionPhasePreCommit
            @catch (NSException *e) {}
        }
    }
    static CFRunLoopObserverRef obs = NULL;
    if (obs) return;
    obs = CFRunLoopObserverCreateWithHandler(kCFAllocatorDefault, kCFRunLoopBeforeWaiting | kCFRunLoopExit, true, 1999000, ^(CFRunLoopObserverRef o, CFRunLoopActivity a) {
        @try { DMZetsuPreCommitPass(@"before the run loop waits"); } @catch (NSException *e) { static int told = 0; if (told++ < 3) DMLog([NSString stringWithFormat:@"[zflex] pre-commit pass: exception %@", e.reason]); }
        if (CACurrentMediaTime() > gZetsuPreCommitUntil || !gZetsuPreCommitBundles.count) {
            [gZetsuPreCommitBundles removeAllObjects];
            CFRunLoopObserverInvalidate(o); CFRelease(obs); obs = NULL;
        }
    });
    if (obs) CFRunLoopAddObserver(CFRunLoopGetMain(), obs, kCFRunLoopCommonModes);
}
// iPad 2 crash (2026-09-24 21:12, Safe Mode; the same signature as the earlier Zetsu + Reminders one): EXC_BREAKPOINT in -[FBSceneMonitor dealloc]
// from an autorelease-pool pop, right at an unlock. While locked, SpringBoard sent a Zetsu window's app (Clock) to the background (with a transition
// context) and something brought it straight back to the foreground (no context: Zetsu keeping its windows alive -- none of our own paths, which all
// wait for an unlock or pass a context), about 5 times a second for as long as the Lock Screen was up; a scene monitor torn down in the middle of
// that fight at the unlock tripped FrontBoard's assert. While the screen is locked or off, such a context-less "back to the foreground" for a Zetsu
// window is turned into "stay in the background" -- SpringBoard's own decision stands, nothing fights -- and after the unlock our wake-up (with a
// context) brings every window back as before.
MSBD_WINDOW_CORE_SHARED id DMZetsuHoldBackWhileLocked(id scene, id settings, id context) {
    if (context || DMActiveEngine() != DMEngineZetsu || DMScreenOnAndUnlocked()) return settings;
    if (![settings respondsToSelector:NSSelectorFromString(@"isForeground")] || !DMSettingsForeground(settings)) return settings;
    id current = nil; @try { current = [scene valueForKey:@"settings"]; } @catch (id e) {}
    if (!current || DMSettingsForeground(current)) return settings;   // (only a scene SpringBoard has already put in the background)
    NSString *sid = nil; @try { sid = [scene valueForKey:@"identifier"]; } @catch (id e) {}
    if (![sid hasPrefix:@"sceneID:"]) return settings;
    BOOL windowed = NO;   // (every desktop's windows: one on another desktop is held back too -- Mac Switcher, kMSWAwayKey)
    for (UIView *st in DMAerialStagesAll()) { NSString *b = DMStageBundle(st); if (b.length && [sid containsString:b]) { windowed = YES; break; } }
    if (!windowed) return settings;
    id copy = [settings mutableCopy];
    if (![copy respondsToSelector:NSSelectorFromString(@"setForeground:")]) return settings;
    ((void (*)(id, SEL, BOOL))objc_msgSend)(copy, NSSelectorFromString(@"setForeground:"), NO);
    static CFTimeInterval lastLog = 0;
    if (CACurrentMediaTime() - lastLog > 5.0) { lastLog = CACurrentMediaTime(); DMLog([NSString stringWithFormat:@"[zetsu] %@: kept in the background while locked (something asked for the foreground)", [sid substringFromIndex:8]]); }
    return copy;
}
// Once SpringBoard has sent a windowed app's scene to the background, a context-less "back to the foreground" (something other than SpringBoard's own
// layout, e.g. an engine keeping its windows alive) must not undo it for a scene that is ending or is not the one the window shows -- that fight is
// what tripped FrontBoard's assert in -[FBSceneMonitor dealloc] (iPad 2, WhatsApp in a Zetsu window, 2026-09-25 01:30). The window's own live scene
// may come back as before. (The locked-screen case above holds every Zetsu window back; this is the unlocked, general rule.)
MSBD_WINDOW_CORE_SHARED id DMHoldBackUnwantedForeground(id scene, id settings, id context) {
    if (context || ![settings respondsToSelector:NSSelectorFromString(@"isForeground")] || !DMSettingsForeground(settings)) return settings;
    id current = nil; @try { current = [scene valueForKey:@"settings"]; } @catch (id e) {}
    if (!current || DMSettingsForeground(current)) return settings;   // (only a scene SpringBoard has already put in the background)
    NSString *sid = nil; @try { sid = [scene valueForKey:@"identifier"]; } @catch (id e) {}
    if (![sid hasPrefix:@"sceneID:"]) return settings;
    NSString *windowed = nil;   // (every desktop's windows: an ending scene of a window on another desktop must not come back either)
    for (UIView *st in DMAerialStagesAll()) { NSString *b = DMStageBundle(st); if (b.length && [sid containsString:b]) { windowed = b; break; } }
    if (!windowed) return settings;
    BOOL alive = DMSceneAlive(scene);
    BOOL isWin = alive ? DMSceneIsStageScene(scene, windowed) : NO;
    if (!MSBDShouldHoldBackWindowForeground(0, 0, 1, 1, alive, isWin)) return settings;
    id copy = [settings mutableCopy];
    if (![copy respondsToSelector:NSSelectorFromString(@"setForeground:")]) return settings;
    ((void (*)(id, SEL, BOOL))objc_msgSend)(copy, NSSelectorFromString(@"setForeground:"), NO);
    static CFTimeInterval lastLog = 0;
    if (CACurrentMediaTime() - lastLog > 2.0) { lastLog = CACurrentMediaTime(); DMLog([NSString stringWithFormat:@"[scene] %@: scene %@ stays in the background (%@; something asked for the foreground)", windowed, DMShortSceneID(scene), alive ? @"not the window's scene" : @"ending"]); }
    return copy;
}
// When the veto below keeps a window's scene in the foreground, SpringBoard's update (and the few that follow it) carry the FULL-SCREEN frame of an
// app that is not in its layout. Only "foreground" was changed, so that frame reached the app: a cold-launching app laid itself out for the whole
// screen and a moment later for its window. For a narrow (tiled) window that is a jump from the regular to the compact width, and Music's split view
// threw in the middle of it (M1, Aerial 5.0, 2026-09-26: SIGABRT in -[UINavigationController _setViewControllers:...] 5/5 as a second window).
// So when the veto keeps a window foreground, the window's own frame and orientation are kept too, for that update and for full-screen frames arriving
// for the same scene within the next second. Aerial windows only (Zetsu's and MilkyWay4's scenes are full-screen sized by design); never while the
// window is closing, minimized or going full screen (the full-frame guard); no updates are sent from here, only the one passing through is edited.
// Kill switch: /tmp/msb-novetoframe.
MSBD_WINDOW_CORE_SHARED NSMutableDictionary<NSString *, NSDictionary *> *gVetoFrameHolds;   // scene id -> {frame, orientation, until, bundle}
static BOOL DMSceneFrameIsCanvas(CGRect f) {   // the whole screen, either way round (a full-screen app's frame, not a window's)
    CGSize sc = [UIScreen mainScreen].bounds.size; CGFloat lo = MIN(sc.width, sc.height), hi = MAX(sc.width, sc.height);
    return fabs(f.origin.x) < 0.5 && fabs(f.origin.y) < 0.5 && ((fabs(f.size.width - lo) < 0.5 && fabs(f.size.height - hi) < 0.5) || (fabs(f.size.width - hi) < 0.5 && fabs(f.size.height - lo) < 0.5));
}
// ---- a window's scene frame as its app reads it: in the display's own space (iPadOS 15, Aerial) ----
// iOS gives an app its scene's frame in the display's own (portrait) space, its size turned to the scene's orientation, and the app works out where
// its window is on the screen from it: a full-screen landscape app {{0, 0}, {834, 1194}}; 18.5's own right half in landscape (3) has the window's
// x as the frame's y (MenuBarSize.h). Aerial 5 on iPadOS 15 -- and our code, in its terms -- give a window's scene the window's place on the SCREEN
// with the turned size ({{0, 422}, {339.8, 1194}} for a Bottom Half window on the M1), and the app read that place the iOS way: Settings at Bottom
// Half had its window at x 422, reaching 422 pt past the screen's right edge, and kept its scroll indicators inside what it took for the screen --
// in the middle of the window; 54 pt in from its right edge after Fill Screen (KT, 1 Nov). So a window's frame goes to its app turned into the
// display's space, as the last step before it is sent, exactly once: in the updateSettings hook with a completion -- FrontBoard's other one goes
// through it, and turning it in both turned it twice -- and in DMSetSceneFrame only for its sends past our hooks (its two-argument send reaches that
// hook too: turned there as well, the pass-on's frame reached the app turned twice, the 1.7.7 code review's S1). One already sent is not turned
// again: an update carrying the frame the scene has (SpringBoard's own) goes through as it is. Our code keeps the screen's terms: a frame read back
// from the scene is turned back first (DMWindowFrameOnScreen), or compared turned (DMSceneHasWindowFrame).
static BOOL DMWindowFrameTurns(id scene, CGRect f, long o) {
    if ((o != 3 && o != 4) || DMActiveEngine() != DMEngineAerial || [NSProcessInfo processInfo].operatingSystemVersion.majorVersion != 15) return NO;
    if (!(f.size.width >= 50.0) || !(f.size.height >= 50.0) || DMSceneFrameIsCanvas(f)) return NO;   // (a window's frame only)
    NSString *bundle = DMBundleOfSceneID(scene);
    UIView *stage = bundle.length ? DMStageForBundle(bundle) : nil;
    return stage && ![objc_getAssociatedObject(stage, kStageClosingKey) boolValue];
}
static CGRect DMWindowFrameForApp(CGRect f, long o) {   // the screen's terms -> the display's (landscape 3 and 4: DisplayTurn.h)
    CGSize sc = [UIScreen mainScreen].bounds.size;
    return MSBDFrameForApp(f, o, MIN(sc.width, sc.height), MAX(sc.width, sc.height));
}
static CGRect DMWindowFrameOnScreen(CGRect f, long o) {   // the display's terms -> the screen's (DMWindowFrameForApp turned back)
    CGSize sc = [UIScreen mainScreen].bounds.size;
    return MSBDFrameOnScreen(f, o, MIN(sc.width, sc.height), MAX(sc.width, sc.height));
}
MSBD_WINDOW_CORE_SHARED id DMWindowSettingsForApp(id scene, id settings) {
    SEL fs = NSSelectorFromString(@"frame"), os = NSSelectorFromString(@"interfaceOrientation"), setF = NSSelectorFromString(@"setFrame:");
    if (![settings respondsToSelector:fs] || ![settings respondsToSelector:os]) return settings;
    CGRect f = ((CGRect (*)(id, SEL))objc_msgSend)(settings, fs);
    long o = ((long (*)(id, SEL))objc_msgSend)(settings, os);
    if (!DMWindowFrameTurns(scene, f, o)) return settings;
    CGRect cur = CGRectNull; @try { cur = ((CGRect (*)(id, SEL))objc_msgSend)([scene valueForKey:@"settings"], fs); } @catch (id e) {}
    if (CGRectEqualToRect(cur, f)) return settings;   // (the frame the scene has: sent already, in the display's terms)
    CGRect d = DMWindowFrameForApp(f, o);
    id copy = [settings respondsToSelector:@selector(mutableCopy)] ? [settings mutableCopy] : nil;
    if (CGRectEqualToRect(d, f) || ![copy respondsToSelector:setF]) return settings;
    ((void (*)(id, SEL, CGRect))objc_msgSend)(copy, setF, d);
    DM_FEATURE_MARK("window-scene-frame-display-space");
#if DEBUG
    static CFTimeInterval lastLog = 0;
    if (DMTestFlag("/tmp/macstatusbar-debug") && CACurrentMediaTime() - lastLog > 0.3) { lastLog = CACurrentMediaTime(); DMLog([NSString stringWithFormat:@"[sceneframe] %@: window frame %@ on the screen sent as %@ in the display's space (orientation %ld)", DMBundleOfSceneID(scene), NSStringFromCGRect(f), NSStringFromCGRect(d), o]); }
#endif
    return copy;
}
// The window engine's own terms (1.8.9.4; DisplayTurn.h has the rule and where it comes from). Aerial works a window's frame out against
// SpringBoard's key window. With a full-screen app in front that is the App Switcher's window, in the display's space, and the frame comes with
// its place in the display's terms and its size not turned: a 643 x 931 interface for a 931 x 643 window until Aerial's next layout pass, in
// which Photos and Music aborted (iPadOS 15.6.1, Aerial 5.1, a window opened over a full-screen app, every time). Such a frame is put in the
// screen's terms where the engine's updates come in, the two-argument hook, before anything reads it: so it is kept as the last sane frame,
// passed on to the scene its window shows and turned for its app like every other frame of the window, once, at the end. Not a frame the scene
// already has (SpringBoard's own resend), and never our own sends: they go past that hook, in the screen's terms by construction.
// Kill switch (debug builds): /tmp/msb-noengineterms.
MSBD_WINDOW_CORE_SHARED id DMWindowSettingsInScreenTerms(id scene, id settings) {
    SEL fs = NSSelectorFromString(@"frame"), os = NSSelectorFromString(@"interfaceOrientation"), setF = NSSelectorFromString(@"setFrame:");
    if (![settings respondsToSelector:fs] || ![settings respondsToSelector:os]) return settings;
    CGRect f = ((CGRect (*)(id, SEL))objc_msgSend)(settings, fs);
    long o = ((long (*)(id, SEL))objc_msgSend)(settings, os);
    if (!DMWindowFrameTurns(scene, f, o) || DMTestFlag("/tmp/msb-noengineterms")) return settings;   // (iPadOS 15, Aerial, a landscape scene, a live window's frame)
    NSString *bundle = DMBundleOfSceneID(scene);
    UIView *stage = bundle.length ? DMStageForBundle(bundle) : nil;
    if (!stage || !MSBDWindowFrameInDisplayTerms(f, o, stage.bounds.size)) return settings;
    CGRect cur = CGRectNull; @try { cur = ((CGRect (*)(id, SEL))objc_msgSend)([scene valueForKey:@"settings"], fs); } @catch (id e) {}
    if (CGRectEqualToRect(cur, f)) return settings;   // (the frame the scene has: nothing new for its app)
    id copy = [settings respondsToSelector:@selector(mutableCopy)] ? [settings mutableCopy] : nil;
    if (![copy respondsToSelector:setF]) return settings;
    CGSize sc = [UIScreen mainScreen].bounds.size;
    CGRect s = MSBDWindowFrameFromDisplayTerms(f, o, MIN(sc.width, sc.height), MAX(sc.width, sc.height));
    ((void (*)(id, SEL, CGRect))objc_msgSend)(copy, setF, s);
    DM_FEATURE_MARK("window-scene-frame-engine-terms");
    DMLog([NSString stringWithFormat:@"[sceneframe] %@: the engine's frame %@ is in the display's terms (window %@ on the screen, orientation %ld): %@ in the screen's", bundle, NSStringFromCGRect(f), NSStringFromCGSize(stage.bounds.size), o, NSStringFromCGRect(s)]);
    return copy;
}
// A scene has the window frame f (the screen's terms) as it was sent: as it is, or turned into the display's space where a window's frame turns
// (DMWindowSettingsForApp) -- the frame read back from the scene is the one its app got.
static BOOL DMSceneHasWindowFrame(id scene, CGRect has, CGRect f, long o) {
    return CGRectEqualToRect(has, f) || (DMWindowFrameTurns(scene, f, o) && CGRectEqualToRect(has, DMWindowFrameForApp(f, o)));
}
static BOOL DMVetoFrameHoldAllowed(NSString *bundle) {
    if (!bundle.length || DMActiveEngine() != DMEngineAerial || DMTestFlag("/tmp/msb-novetoframe")) return NO;
    if ([bundle isEqualToString:gFullFrameGuardBundle] && CACurrentMediaTime() < gFullFrameGuardUntil) return NO;
    UIView *stage = DMStageForBundle(bundle);
    if (!stage || [objc_getAssociatedObject(stage, kStageClosingKey) boolValue] || DMStageMinimized(stage)) return NO;
    return YES;
}
// Called by the veto: works out the window's frame for the scene and starts the one-second hold.
MSBD_WINDOW_CORE_SHARED void DMVetoFrameHoldStart(id scene, NSString *sid, NSString *bundle, id current, id incoming) {
    SEL frameSel = NSSelectorFromString(@"frame"), oriSel = NSSelectorFromString(@"interfaceOrientation");
    if (!sid.length || !DMVetoFrameHoldAllowed(bundle) || ![incoming respondsToSelector:frameSel] || ![incoming respondsToSelector:oriSel]) {
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[vetoframe] %@: no hold (engine %d, stage %d, allowed %d)", bundle, (int)DMActiveEngine(), DMStageForBundle(bundle) != nil, DMVetoFrameHoldAllowed(bundle)]);
        return;
    }
    CGRect f = CGRectNull; long o = 0; NSString *source = nil;
    if ([current respondsToSelector:frameSel] && [current respondsToSelector:oriSel]) {   // what the app has now, if that is the window's frame
        CGRect cf = ((CGRect (*)(id, SEL))objc_msgSend)(current, frameSel);
        if (!DMSceneFrameIsCanvas(cf) && cf.size.width >= 50.0 && cf.size.height >= 50.0 && isfinite(cf.size.width) && isfinite(cf.size.height)) {
            f = cf; o = ((long (*)(id, SEL))objc_msgSend)(current, oriSel); source = @"the scene's current frame";
            if (DMWindowFrameTurns(scene, f, o)) f = DMWindowFrameOnScreen(f, o);   // (as it was sent: in the display's space -- back in the screen's terms)
        }
    }
    if (!source) {   // else the window's content area on the screen, in the scene's terms (iPadOS 15 landscape scenes hold width and height swapped)
        UIView *st = DMStageForBundle(bundle), *in = DMStageInnerView(st);
        CGRect r = CGRectNull;
        // Where we placed the window, when we have: a window still zooming open from its Dock icon is on the screen at the icon's corner
        // (2026-09-26, M1: Twitter's scene was held at {1110, 806}, the window opened in the bottom-right corner and distorted)
        NSValue *intent = st ? objc_getAssociatedObject(st, kStageIntentKey) : nil;
        if (intent && st.window && st.superview) {
            CGRect sf = [st.superview convertRect:intent.CGRectValue toView:nil];
            r = gAerialFlavor == 5 ? CGRectMake(sf.origin.x + 6.0, sf.origin.y + 24.0, MAX(0, sf.size.width - 12.0), MAX(0, sf.size.height - 25.0))
                                   : CGRectMake(sf.origin.x, sf.origin.y + 24.0, sf.size.width, MAX(0, sf.size.height - 24.0));
        }
        else if (in.window) r = [in convertRect:in.bounds toView:nil];
        else if (st.window) {   // (a cold launch has no layer host yet: the app area worked out from the window; 5.0 puts it 6 pt in from the sides and 24 pt below the top, 1 pt above the bottom, as its own scene frames show)
            CGRect sf = [st convertRect:st.bounds toView:nil];
            r = gAerialFlavor == 5 ? CGRectMake(sf.origin.x + 6.0, sf.origin.y + 24.0, MAX(0, sf.size.width - 12.0), MAX(0, sf.size.height - 25.0))
                                   : CGRectMake(sf.origin.x, sf.origin.y + 24.0, sf.size.width, MAX(0, sf.size.height - 24.0));   // (24 = kStageBarHeight, defined further down)
        }
        if (CGRectIsNull(r) || r.size.width < 50.0 || r.size.height < 50.0 || !isfinite(r.size.width) || !isfinite(r.size.height)) {
            DMLog([NSString stringWithFormat:@"[vetoframe] %@: no window frame to keep (content view %d, on screen %@)", bundle, in != nil, NSStringFromCGRect(r)]);
            return;
        }
        o = ((long (*)(id, SEL))objc_msgSend)(incoming, oriSel);
        if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 16) o = 1;   // (iPadOS 16 keeps window scenes at 1, frame as on the screen: see DMPortraitWindowSettings)
        else if (o == 3 || o == 4) r.size = CGSizeMake(r.size.height, r.size.width);
        f = r; source = intent ? @"where the window was placed" : @"the window on the screen";
    }
    if (!gVetoFrameHolds) gVetoFrameHolds = [NSMutableDictionary dictionary];
    gVetoFrameHolds[sid] = @{ @"frame": [NSValue valueWithCGRect:f], @"orientation": @(o), @"until": @(CACurrentMediaTime() + 1.0), @"bundle": [bundle copy] };
    DMLog([NSString stringWithFormat:@"[vetoframe] %@: kept in the foreground, so its window frame %@ (orientation %ld, from %@) is kept for 1 s", bundle, NSStringFromCGRect(f), o, source]);
}
// For every update: a full-screen frame for a scene under a hold becomes the window's frame.
MSBD_WINDOW_CORE_SHARED id DMVetoFrameHoldApply(id scene, id settings, NSString *sid) {
    if (!gVetoFrameHolds.count || !sid.length) return settings;
    NSDictionary *hold = gVetoFrameHolds[sid];
    if (!hold) return settings;
    if (CACurrentMediaTime() > [hold[@"until"] doubleValue] || !DMVetoFrameHoldAllowed(hold[@"bundle"])) { [gVetoFrameHolds removeObjectForKey:sid]; return settings; }
    SEL frameSel = NSSelectorFromString(@"frame"), setFrame = NSSelectorFromString(@"setFrame:"), setOri = NSSelectorFromString(@"setInterfaceOrientation:");
    if (![settings respondsToSelector:frameSel]) return settings;
    CGRect f = ((CGRect (*)(id, SEL))objc_msgSend)(settings, frameSel);
    if (!DMSceneFrameIsCanvas(f)) return settings;   // (a window-sized frame -- Aerial's own -- goes through as it is)
    id copy = [settings respondsToSelector:@selector(mutableCopy)] ? [settings mutableCopy] : nil;
    if (![copy respondsToSelector:setFrame] || ![copy respondsToSelector:setOri]) return settings;
    CGRect want = [hold[@"frame"] CGRectValue];
    ((void (*)(id, SEL, CGRect))objc_msgSend)(copy, setFrame, want);
    ((void (*)(id, SEL, long))objc_msgSend)(copy, setOri, [hold[@"orientation"] longValue]);
    copy = DMPortraitWindowSettings(scene, copy);   // (iPadOS 15: in line with the screen again if a turn changed it meanwhile)
    static CFTimeInterval lastLog = 0; static int burst = 0;
    if (CACurrentMediaTime() - lastLog > 1.0) burst = 0;
    if (burst++ < 3) DMLog([NSString stringWithFormat:@"[vetoframe] %@: full-screen frame %@ replaced by the window's %@", hold[@"bundle"], NSStringFromCGRect(f), NSStringFromCGRect(want)]);
    lastLog = CACurrentMediaTime();
    return copy;
}
#if DEBUG
// Debug: names the Objective-C method a code address is in (nearest method start in its image; read-only). Used by symbolize_<hex> and the scene
// update storm catcher.
static void DMSymbolize(unsigned long long a) {
    NSString *hex = [NSString stringWithFormat:@"%llx", a];
    Dl_info info; if (!a || !dladdr((void *)a, &info) || !info.dli_fname) { DMLog([NSString stringWithFormat:@"[symbolize] %@: no image", hex]); return; }
    unsigned int n = 0; const char **names = objc_copyClassNamesForImage(info.dli_fname, &n);
    uintptr_t best = 0; NSString *bestName = nil;
    for (unsigned int i = 0; i < n; i++) {
        Class c = objc_getClass(names[i]); if (!c) continue;
        for (int meta = 0; meta < 2; meta++) {
            Class k = meta ? object_getClass((id)c) : c;
            unsigned int mc = 0; Method *ms = class_copyMethodList(k, &mc);
            for (unsigned int j = 0; j < mc; j++) {
                uintptr_t imp = (uintptr_t)method_getImplementation(ms[j]);
                imp &= 0x0000000FFFFFFFFFULL;   // (strip pointer authentication bits)
                if (imp <= (a & 0x0000000FFFFFFFFFULL) && imp > best) { best = imp; bestName = [NSString stringWithFormat:@"%c[%s %s]", meta ? '+' : '-', names[i], sel_getName(method_getName(ms[j]))]; }
            }
            free(ms);
        }
    }
    free(names);
    DMLog([NSString stringWithFormat:@"[symbolize] %@ (%s) = %@ + %lu", hex, strrchr(info.dli_fname, '/') ? strrchr(info.dli_fname, '/') + 1 : info.dli_fname, bestName ?: @"?", (unsigned long)((a & 0x0000000FFFFFFFFFULL) - best)]);
}
#endif
// Scene update storm brake (iPad 2, iOS 16, Aerial 5.0, 27 Sep): a windowed YouTube got ~130 scene updates a second -- every one the same settings,
// with no transition, from SpringBoard's suspend transaction (-[SBSuspendedWorkspaceTransaction _childTransactionDidComplete:]) retrying against
// the window's kept foreground -- until the next respring. The app relaid itself out for each one: video and touches stuttered and the iPad drew
// about twice its normal power (1.7-2.5 A; 70% -> 52% in 12 min). An update without a transition that carries exactly the settings the scene
// already got changes nothing for the app, so past 10 of those within a second the rest are dropped; any real change, or any update with a
// transition, always goes through. iOS 15/16 only (17+ untested). Kill switch: /tmp/msb-nostormbrake.
static NSMutableDictionary<NSString *, id> *gStormLastSettings;
static NSMutableDictionary<NSString *, NSMutableArray<NSNumber *> *> *gStormSameTimes;
static NSMutableDictionary<NSString *, NSNumber *> *gStormDropped;
MSBD_WINDOW_CORE_SHARED BOOL DMStormBrakeDrops(id scene, id settings, id context) {
    if (DMNewOS() || !settings || DMTestFlag("/tmp/msb-nostormbrake")) return NO;
    NSString *sid = nil; @try { sid = [scene valueForKey:@"identifier"]; } @catch (id e) {}
    if (![sid hasPrefix:@"sceneID:"]) return NO;
    if (!gStormLastSettings) { gStormLastSettings = [NSMutableDictionary dictionary]; gStormSameTimes = [NSMutableDictionary dictionary]; gStormDropped = [NSMutableDictionary dictionary]; }
    id last = gStormLastSettings[sid];
    // (the scene's own current settings too: an update may reach it by another way than this hook -- the completion variant, or an engine's own
    // updater -- so "the same as the last one seen here" alone could drop a real change back to an earlier state)
    id current = nil; @try { current = [scene valueForKey:@"settings"]; } @catch (id e) {}
    BOOL same = !context && last && current && current != settings && [last isEqual:settings] && [current isEqual:settings];
    CFTimeInterval now = CACurrentMediaTime();
    if (!same) {
        id copy = nil; @try { copy = [settings copy]; } @catch (id e) {}
        if (copy) gStormLastSettings[sid] = copy; else [gStormLastSettings removeObjectForKey:sid];
        [gStormSameTimes removeObjectForKey:sid];
        NSInteger dropped = gStormDropped[sid].integerValue;
        if (dropped) { DMLog([NSString stringWithFormat:@"[storm] %@: brake released after %ld identical updates dropped", [sid substringFromIndex:8], (long)dropped]); [gStormDropped removeObjectForKey:sid]; }
        return NO;
    }
    NSMutableArray<NSNumber *> *times = gStormSameTimes[sid]; if (!times) { times = [NSMutableArray array]; gStormSameTimes[sid] = times; }
    [times addObject:@(now)];
    while (times.count && now - times[0].doubleValue > 1.0) [times removeObjectAtIndex:0];
    if (times.count <= 10) return NO;
    NSInteger dropped = gStormDropped[sid].integerValue + 1;
    gStormDropped[sid] = @(dropped);
    if (dropped == 1 || dropped % 1000 == 0) DMLog([NSString stringWithFormat:@"[storm] %@: over 10 identical updates within a second: dropping them (%ld so far)", [sid substringFromIndex:8], (long)dropped]);
    return YES;
}
#if DEBUG
// Debug (iPad 2, 27 Sep: a windowed YouTube got ~130 identical scene updates a second until the next respring, and lagged): when one scene gets more
// than 40 updates within a second, the caller of one of them is named, and the next 3 are traced with what they change (at most once every 10 s).
static NSMutableDictionary<NSString *, NSMutableArray<NSNumber *> *> *gSceneUpdateBursts;
static CFTimeInterval gSceneStormLogged = -100;
MSBD_WINDOW_CORE_SHARED void DMWatchSceneStorm(NSString *sid) {
    if (!sid.length) return;
    if (!gSceneUpdateBursts) gSceneUpdateBursts = [NSMutableDictionary dictionary];
    NSMutableArray<NSNumber *> *times = gSceneUpdateBursts[sid]; if (!times) { times = [NSMutableArray array]; gSceneUpdateBursts[sid] = times; }
    CFTimeInterval now = CACurrentMediaTime();
    [times addObject:@(now)];
    while (times.count && now - times[0].doubleValue > 1.0) [times removeObjectAtIndex:0];
    if (times.count <= 40 || now - gSceneStormLogged < 10.0) return;
    gSceneStormLogged = now;
    DMLog([NSString stringWithFormat:@"[storm] %@: %lu scene updates in the last second; callers:", sid, (unsigned long)times.count]);
    NSArray<NSNumber *> *ret = [NSThread callStackReturnAddresses];
    dispatch_async(dispatch_get_main_queue(), ^{ for (NSUInteger i = 1; i < ret.count && i < 9; i++) DMSymbolize(ret[i].unsignedLongLongValue); });
    if (gSceneStackLogs < 3) gSceneStackLogs = 3;
}
#endif
// iPadOS 17+ (untested versions): an iPad 7 on 18.2.1 crashed three times at every respring with the Mac status bar (issue #1): our scene hook below
// asked +[SBLockScreenManager sharedInstance] (DMScreenOnAndUnlocked) while SpringBoard was still starting up, or off the main thread where iOS 18
// may deliver scene updates. There, the hook stands aside in both cases and iOS updates the scene on its own (15/16: as before).
MSBD_WINDOW_CORE_SHARED BOOL DMSceneHookStandsAside(void) {
    return DMNewOS() && (![NSThread isMainThread] || DMStarting());
}
// Green: Aerial's own close of the window sends the app's scene to the background (an update without a transition context, about half a second after
// the close) while SpringBoard is already showing that app full screen. The app then drew nothing until our "window went away" step brought it back:
// the full-screen app showed its old window layout beside black for 0.6 s (frame by frame, iPad 2, Aerial 5.0 / 5.1, 24 Oct 2026). After green such
// a request for that app keeps it in the foreground until 1 s after its window has gone (at most 6 s) -- a fixed 2 s was over before Aerial's request
// came on a loaded iPad (2.1 s after the close): the full-screen Settings went to the background and showed black. SpringBoard's own requests (with
// a transition context, a Home press) pass as they are.
MSBD_WINDOW_CORE_SHARED id DMKeepGoingFullForeground(id scene, id settings, id context) {
    if (!gGoingFullBundle.length || CACurrentMediaTime() > gGoingFullUntil || context || !settings || DMSettingsForeground(settings)) return settings;
    if (![settings respondsToSelector:NSSelectorFromString(@"isForeground")]) return settings;
    NSString *sid = nil; @try { sid = [scene valueForKey:@"identifier"]; } @catch (id e) {}
    if (![sid containsString:gGoingFullBundle] || !DMScreenOnAndUnlocked()) return settings;
    id copy = [settings mutableCopy];
    if (![copy respondsToSelector:NSSelectorFromString(@"setForeground:")]) return settings;
    ((void (*)(id, SEL, BOOL))objc_msgSend)(copy, NSSelectorFromString(@"setForeground:"), YES);
    DM_FEATURE_MARK("aerial-green-app-stays-foreground");
    DMLog([NSString stringWithFormat:@"[aerial] %@ is going full screen: a background request without a transition context (its window's close) kept it in the foreground", gGoingFullBundle]);
    return copy;
}
// The way the other way, into a window (259c): a full-screen app made a window (green, or a corner drag: DMWindowLayout's Aerial branch) first goes
// Home through SpringBoard's own transaction, which ends after the window is up; at its end SpringBoard sends the app it took away to the background,
// an update without a transition context, although the app is in its window by then. The window's body then showed black for 30-90 ms until Aerial's
// next launch call brought the app back (iPadOS 18.5, Aerial: SBAppToAppWorkspaceTransaction's last phase, "foreground 0" without a context
// about 50 ms later, back about 25 ms after that; frame by frame in 259c's bursts and the verbose log). The veto in the scene hook
// does not take it: it needs a transition context, and on SpringBoard's path the scene's own settings already read background. For 3 s after the
// window is asked for, such a request for that app's live window (not minimized, not closing, the window's own scene) keeps it in the foreground;
// a Home press or a close (a transition context, the window closing or minimized) passes as before.
static NSString *gGoingWindowBundle = nil;
static CFTimeInterval gGoingWindowUntil = 0;
MSBD_WINDOW_CORE_SHARED void DMGoingWindowStart(NSString *bundleID) {
    gGoingWindowBundle = [bundleID copy];
    gGoingWindowUntil = CACurrentMediaTime() + 3.0;
}
MSBD_WINDOW_CORE_SHARED id DMKeepGoingWindowForeground(id scene, id settings, id context) {
    if (!gGoingWindowBundle.length || CACurrentMediaTime() > gGoingWindowUntil || context || !settings || DMSettingsForeground(settings)) return settings;
    if (![settings respondsToSelector:NSSelectorFromString(@"isForeground")] || DMTestFlag("/tmp/msb-gowin-off")) return settings;   // (debug A/B; 0 in a release build)
    NSString *sid = nil; @try { sid = [scene valueForKey:@"identifier"]; } @catch (id e) {}
    if (![sid hasPrefix:@"sceneID:"] || ![sid containsString:gGoingWindowBundle] || !DMScreenOnAndUnlocked()) return settings;
    UIView *stage = DMStageForBundle(gGoingWindowBundle);
    if (!stage || !DMStageIsLiveWindow(stage) || DMStageMinimized(stage) || [objc_getAssociatedObject(stage, kStageClosingKey) boolValue]) return settings;
    if (!DMSceneAlive(scene) || !DMSceneIsStageScene(scene, gGoingWindowBundle)) return settings;
    id copy = [settings mutableCopy];
    if (![copy respondsToSelector:NSSelectorFromString(@"setForeground:")]) return settings;
    ((void (*)(id, SEL, BOOL))objc_msgSend)(copy, NSSelectorFromString(@"setForeground:"), YES);
    DM_FEATURE_MARK("aerial-window-app-stays-foreground");
    DMLog([NSString stringWithFormat:@"[aerial] %@ is going into its window: a background request without a transition context (the Home transaction's end) kept it in the foreground", gGoingWindowBundle]);
    return copy;
}
// Aerial 5.x gives a window's frame to a scene of its app that it looks up by the app's bundle ID. An app with several scenes -- Maps has three
// after a respring, the extra ones started by Maps itself -- can get its window's new frame on a scene the window does not show: the window's own
// scene kept its old size and the window showed black below and beside the app (Maps' "black third" after a turn, iPad 2, Aerial 5.0 and 5.1,
// 24 Oct 2026: the portrait tile's 353 x 443 went to scene 253ED59B while the window showed B86633D9EBA7). The frame goes on to the scene the
// window shows (the app's other scenes keep what they were sent).
MSBD_WINDOW_CORE_SHARED void DMPassWindowFrameToShownScene(id scene, id settings) {
    if (DMActiveEngine() != DMEngineAerial || ![settings respondsToSelector:NSSelectorFromString(@"frame")]) return;
    NSString *bundle = DMBundleOfSceneID(scene);
    UIView *stage = bundle.length ? DMStageForBundle(bundle) : nil;
    if (!stage || [objc_getAssociatedObject(stage, kStageClosingKey) boolValue]) return;
    id shown = DMStageScene(stage, bundle);
    if (!shown || shown == scene || !DMSceneAlive(shown)) return;
    CGRect f = ((CGRect (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"frame"));
    if (f.size.width < 100.0 || f.size.height < 100.0 || DMSceneFrameIsCanvas(f)) return;   // (a window's frame only)
    CGRect cur = CGRectNull; @try { cur = ((CGRect (*)(id, SEL))objc_msgSend)([shown valueForKey:@"settings"], NSSelectorFromString(@"frame")); } @catch (id e) {}
    long fo = [settings respondsToSelector:NSSelectorFromString(@"interfaceOrientation")] ? ((long (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"interfaceOrientation")) : 0;
    if (DMSceneHasWindowFrame(shown, cur, f, fo)) return;   // (it has it, as sent)
    if (DMTestFlag("/tmp/msb-nopasson")) return;   // (kill switch)
    {   // (never a loop: at most once a half second per app, and after 8 within 10 s the app's frames are left alone for 30 s)
        static NSMutableDictionary<NSString *, NSMutableArray<NSNumber *> *> *times; static NSMutableDictionary<NSString *, NSNumber *> *pausedUntil;
        if (!times) { times = [NSMutableDictionary dictionary]; pausedUntil = [NSMutableDictionary dictionary]; }
        CFTimeInterval now = CACurrentMediaTime();
        if (now < pausedUntil[bundle].doubleValue) return;
        NSMutableArray<NSNumber *> *t = times[bundle]; if (!t) { t = [NSMutableArray array]; times[bundle] = t; }
        while (t.count && now - t[0].doubleValue > 10.0) [t removeObjectAtIndex:0];
        if (t.count && now - t.lastObject.doubleValue < 0.5) return;
        if (t.count >= 8) { pausedUntil[bundle] = @(now + 30.0); [t removeAllObjects]; DMLog([NSString stringWithFormat:@"[scene] %@: frames passed on 8 times within 10 s -- left alone for 30 s", bundle]); return; }
        [t addObject:@(now)];
    }
    DM_FEATURE_MARK("aerial-frame-to-shown-scene");
    static CFTimeInterval lastLog = 0;
    if (CACurrentMediaTime() - lastLog > 1.0) {
        lastLog = CACurrentMediaTime();
        DMLog([NSString stringWithFormat:@"[scene] %@: window frame %@ sent to scene %@, which its window does not show: passed on to scene %@ (was %@)", bundle, NSStringFromCGRect(f), DMShortSceneID(scene), DMShortSceneID(shown), NSStringFromCGRect(cur)]);
    }
    __weak id ws = shown;
    dispatch_async(dispatch_get_main_queue(), ^{   // (not from inside the other scene's update)
        id sc = ws; if (!sc || !DMSceneAlive(sc)) return;
        CGRect now = CGRectNull; @try { now = ((CGRect (*)(id, SEL))objc_msgSend)([sc valueForKey:@"settings"], NSSelectorFromString(@"frame")); } @catch (id e) {}
        if (!DMSceneHasWindowFrame(sc, now, f, fo)) DMSetSceneFrame(sc, f);   // (read back in the display's space where the frame turns: as the check above)
    });
}
// ---- after an unlock: wake every window's app ----
static NSSet<NSString *> *gMinimizedOnlyApps = nil;   // apps whose windows are all minimized and that are not full screen (read off the main thread)
static NSObject *gMinimizedOnlyLock = nil;
MSBD_WINDOW_CORE_SHARED BOOL DMWindowWorkNeeded(void);
MSBD_WINDOW_CORE_SHARED BOOL DMMSWBundleAway(NSString *b) {   // (its window is on another desktop, Mac Switcher: for the log's wording)
    if (!gMSWAwayCount) return NO;
    for (UIView *st in DMAerialStagesAll()) if ([objc_getAssociatedObject(st, kMSWAwayKey) boolValue] && [DMStageBundle(st) isEqualToString:b]) return YES;
    return NO;
}
// A window (a stage of Aerial, Zetsu or MilkyWay4) that is not on screen: minimized, or hidden -- on another Mac Switcher desktop, or hidden by us
// (a hidden window is not on screen either). Not a new Zetsu window that Zetsu keeps hidden while its app starts: that is not a minimize -- it sent
// every starting app to the background and back ~0.5 s later, 2026-09-25. Only in its first 6 s, not collapsed and not hidden by us; the
// 6 s rescue in DMWatchZetsu takes over after that. (A closing window is the caller's to skip.)
static BOOL DMStageOffScreen(UIView *st) {
    NSNumber *adoptedAt = DMIsZetsuWindow(st) ? objc_getAssociatedObject(st, kZetsuAdoptTimeKey) : nil;
    BOOL starting = st.hidden && !DMStageMinimized(st) && ![objc_getAssociatedObject(st, kStageHiddenKey) boolValue]
                    && ![objc_getAssociatedObject(st, kMSWAwayKey) boolValue]   /* (one of another Mac Switcher desktop: hidden by us) */
                    && (!adoptedAt || CACurrentMediaTime() - adoptedAt.doubleValue < 6.0) && DMIsZetsuWindow(st) && !gWindowsHiddenForLibrary;
    return !starting && (DMStageMinimized(st) || st.hidden);
}
// 1.9.0 Web Apps (289c; common/WebAppUnload.h kMSBDWAWindows*): where an app's windows are, for the background unloading (MSBDWebAppUnload.m).
// 0: no window of Aerial, Zetsu or MilkyWay4 (no engine of ours, none open, or the Stage Manager engine, which keeps a minimized window in a hidden
// stage of its own that iPadOS itself sends to the background): SpringBoard's process state decides. 1: a window of it on screen, or the app in
// front full screen. 2: it has windows and none is on screen -- every one minimized or on another desktop -- whatever its process state says
// (Aerial keeps a minimized window's app in the foreground; engine parity: a minimized window is not on screen on any engine). The same reading
// as the scene sync below (DMStageOffScreen, every desktop's windows, closing ones left out). Main thread only (0 elsewhere).
MSBD_INTERNAL int MSBDWindowAppPlacement(NSString *bundle) {
    if (!bundle.length || ![NSThread isMainThread] || DMActiveEngine() == DMEngineNone) return 0;
    BOOL any = NO, shown = NO;
    for (UIView *st in DMAerialStagesAll()) {
        if ([objc_getAssociatedObject(st, kStageClosingKey) boolValue] || ![DMStageBundle(st) isEqualToString:bundle]) continue;
        any = YES;
        if (!DMStageOffScreen(st)) { shown = YES; break; }
    }
    if (!any) return 0;
    return shown || [[DMFrontApp() bundleIdentifier] isEqualToString:bundle] ? 1 : 2;   // (the same app full screen too: on screen)
}
static void DMSyncMinimizedScenes(void) {
    if (!DMWindowWorkNeeded()) return;
    if (gMSWSwitching) return;   // (Mac Switcher: the slide shows the left desktop's picture; its apps keep their contents until it is over)   // (no window: the snapshot below is already empty and nothing is backgrounded)
    {   // the snapshot for the notification routing (UNSApplicationLauncher hook)
        if (!gMinimizedOnlyLock) gMinimizedOnlyLock = [NSObject new];
        NSMutableDictionary<NSString *, NSNumber *> *allMin = [NSMutableDictionary dictionary];
        for (UIView *st in DMAerialStagesAll())   /* (windows on other desktops too: hidden, so their apps go to the background) */ {
            NSString *b = DMStageBundle(st); if (!b.length) continue;
            BOOL m = DMStageMinimized(st) || st.hidden;
#if MSBD_EXT15
            if (DM_EXT15 && m && MSBExt15InSightOnTV(b)) m = NO;   // (its window is in sight on the iPadOS 15 desktop's display: the app is asked about its own notifications, as with a window on the iPad)
#endif
            allMin[b] = @((allMin[b] ? allMin[b].boolValue : YES) && m);
        }
        NSString *front = [DMFrontApp() bundleIdentifier];
        NSMutableSet *set = [NSMutableSet set];
        for (NSString *b in allMin) if (allMin[b].boolValue && ![b isEqualToString:front ?: @""]) [set addObject:b];
        @synchronized (gMinimizedOnlyLock) { gMinimizedOnlyApps = [set copy]; }
    }
    static NSMutableSet<NSString *> *backgrounded;
    if (!backgrounded) backgrounded = [NSMutableSet set];
    if (!DMScreenOnAndUnlocked()) return;
    // per app, not per window: an app counts as minimized only when EVERY one of its windows is (an app with one window minimized and another
    // open stays in the foreground -- decided per window, the two flipped it back and forth every tick: seen with MilkyWay4)
    NSMutableDictionary<NSString *, NSNumber *> *allMin = [NSMutableDictionary dictionary];
    for (UIView *st in DMAerialStagesAll())   /* (windows on other desktops too: hidden, so their apps go to the background) */ {
        NSString *b = DMStageBundle(st);
        if (!b.length || [objc_getAssociatedObject(st, kStageClosingKey) boolValue]) continue;
        allMin[b] = @((allMin[b] ? allMin[b].boolValue : YES) && DMStageOffScreen(st));
    }
    NSString *front = [DMFrontApp() bundleIdentifier];
    for (NSString *b in allMin) {
        BOOL minimized = allMin[b].boolValue && ![b isEqualToString:front ?: @""];   // (the same app full screen too: it stays)
        if (minimized && ![backgrounded containsObject:b]) {
            [backgrounded addObject:b];
            id scene = DMSceneForBundle(b);
            if (scene && DMSetAppForeground(b, scene, NO)) DMLog([NSString stringWithFormat:@"[scene] %@: window %@, its app goes to the background (banners show)", b, DMMSWBundleAway(b) ? @"on another desktop" : @"minimized"]);
        } else if (!minimized && [backgrounded containsObject:b]) {
            [backgrounded removeObject:b];
            id scene = DMSceneForBundle(b);
            if (scene && DMSetAppForeground(b, scene, YES)) DMLog([NSString stringWithFormat:@"[scene] %@: window back, its app in the foreground again", b]);
        }
    }
    [backgrounded intersectSet:[NSSet setWithArray:allMin.allKeys]];   // (closed windows are forgotten)
}
static void DMWakeAllStages(NSString *why) {
    for (UIView *s in DMAerialStages()) {
        NSString *bundleID = DMStageBundle(s);
        if (!bundleID.length || s.hidden || DMStageMinimized(s)) continue;
        id scene = DMSceneForBundle(bundleID);
        BOOL fg = scene ? DMSetSceneForeground(scene) : NO;
        if (objc_getClass("AerialCore") && DMActiveEngine() == DMEngineAerial) ((void (*)(id, SEL, id))objc_msgSend)((id)objc_getClass("AerialCore"), DMAerialSel(@"rehost:"), bundleID);
        SEL ensure = DMAerialSel(@"ensureSceneVisible");
        if ([s respondsToSelector:ensure]) ((void (*)(id, SEL))objc_msgSend)(s, ensure);
        DMLog([NSString stringWithFormat:@"[wake] %@ (%@): scene %@, foreground sent %d, re-hosted", bundleID, why, scene ? @"found" : @"MISSING", fg]);
    }
}
// (forward declarations StatusBar.x had for the code below)
static void DMWakeAllStages(NSString *why);
// ---- one snapshot of the windows and stages per tick (watcher plan step 5) ----
// Inside a tick scope (DMSnapBegin/End around the 0.2 s watcher and DMTick) SpringBoard's window list and our stage list are built once and shared.
// Only WHICH windows/stages exist and their order are cached; every property is still read live. Outside a scope everything behaves as before.
// The stage list checks itself on every use: the subview arrays of the stages' parents must be exactly as when it was built (a stage raised,
// added or removed -- by us or an engine -- rebuilds it); the window list is dropped by DMSnapInvalidate where our own code makes a window.
static int gDMSnapDepth = 0;
static NSArray<UIWindow *> *gDMSnapWindows = nil;
static NSArray<UIView *> *gDMSnapStages = nil;
static NSArray<NSArray *> *gDMSnapStageParents = nil;   // [parent, its subviews then]
static BOOL gDMSnapSMShownKnown = NO; static id gDMSnapSMShown = nil;   // (the stage on the iPad's screen, once per tick scope: DMSMShownMainStage)
static void DMSnapInvalidate(void) { gDMSnapWindows = nil; gDMSnapStages = nil; gDMSnapStageParents = nil; DMSnapForgetSMFront(); }
MSBD_WINDOW_CORE_SHARED void DMSnapBegin(void) { gDMSnapDepth++; }
MSBD_WINDOW_CORE_SHARED void DMSnapEnd(void) { if (--gDMSnapDepth <= 0) { gDMSnapDepth = 0; DMSnapInvalidate(); } }
MSBD_WINDOW_CORE_SHARED NSArray<UIWindow *> *DMAllWindows(void) {
    if (gDMSnapDepth && gDMSnapWindows) { gDMSnapWinHits++; return gDMSnapWindows; }
    gDMSnapWinMisses++;
    NSArray *w = [UIWindow allWindowsIncludingInternalWindows:YES onlyVisibleWindows:NO];
    if (gDMSnapDepth) gDMSnapWindows = w;
    return w;
}
static NSArray<UIView *> *DMSnapStagesIfValid(void) {
    if (!gDMSnapDepth || !gDMSnapStages) return nil;
    for (NSArray *pair in gDMSnapStageParents) {
        UIView *parent = pair[0];
        if (![parent.subviews isEqualToArray:pair[1]]) { gDMSnapStages = nil; gDMSnapStageParents = nil; return nil; }
    }
    return gDMSnapStages;
}
static void DMSnapStoreStages(NSArray<UIView *> *stages) {
    if (!gDMSnapDepth) return;
    NSMutableArray *parents = [NSMutableArray array]; NSMutableSet *seen = [NSMutableSet set];
    for (UIView *st in stages) {
        UIView *p = st.superview; if (!p) continue;
        NSValue *k = [NSValue valueWithNonretainedObject:p];
        if ([seen containsObject:k]) continue;
        [seen addObject:k]; [parents addObject:@[p, [p.subviews copy]]];
    }
    gDMSnapStages = [stages copy]; gDMSnapStageParents = parents;
}
MSBD_WINDOW_CORE_SHARED NSArray<UIView *> *DMAerialStages(void) {   // the current desktop's windows (see kMSWAwayKey)
    NSArray<UIView *> *all = DMAerialStagesAll();
    if (!gMSWAwayCount) return all;
    NSMutableArray *here = [NSMutableArray arrayWithCapacity:all.count];
    for (UIView *s in all) if (![objc_getAssociatedObject(s, kMSWAwayKey) boolValue]) [here addObject:s];
    return here;
}
MSBD_WINDOW_CORE_SHARED NSArray<UIView *> *DMAerialStagesAll(void) {
    NSMutableArray *stages = [NSMutableArray array];
    if (DMActiveEngine() == DMEngineZetsu) return DMZetsuOrdered();   // Zetsu: every ZetsuWindow (each is a UIWindow of its own), back to front
    if (DMActiveEngine() == DMEngineNone) return stages;   // no engine of ours (e.g. an unsupported Aerial build): its windows are left entirely alone
    NSArray *cached = DMSnapStagesIfValid();
    if (cached) { gDMSnapHits++; return cached; }
    gDMSnapMisses++;
    if (DMActiveEngine() == DMEngineMilkyWay) {   // MilkyWay: its windows (back to front)
        Class windowClass = objc_getClass("AXWindowView");
        UIView *layer = DMMilkyWayLayer();
        for (UIView *v in layer.subviews) if (windowClass && [v isKindOfClass:windowClass]) [stages addObject:v];
        if (gDMSnapDepth && layer) { gDMSnapStages = [stages copy]; gDMSnapStageParents = @[@[layer, [layer.subviews copy]]]; }   // (validated by the layer's own list, also when empty)
        return stages;
    }
    UIWindow *w = DMAerialWindow();
    if (w) DMCollectStages(w, 0, stages);
    if (stages.count) { DMSnapStoreStages(stages); if (!gAerialSeenWindow) DMAerialMarkWorking(); }   // (an empty list is not cached; any window at all proves Aerial works)
    return stages;
}
// ---- no windows, no window work (2026-09-25) ----
// While no window exists -- windowing off, no engine of ours, or simply none open -- the watchers' window-only steps are skipped, so full-screen apps
// do not pay for them. YES while a window (any engine, minimized ones too) exists, and for 3 s after the last one went, so every step still sees the
// last window go (saved state, published sizes, focus listeners, background scenes). A new window is seen by the very next watcher tick, the same
// tick that would have handled it before. Asked once per 50 ms (both watchers share the answer).
MSBD_WINDOW_CORE_SHARED BOOL DMWindowWorkNeeded(void) {
    static CFTimeInterval checkedAt = -1, lastWindowAt = -100; static BOOL answer = YES;
    CFTimeInterval now = CACurrentMediaTime();
    if (now - checkedAt < 0.05) return answer;
    checkedAt = now;
    if (DMActiveEngine() != DMEngineNone && DMAerialStages().count) lastWindowAt = now;
    answer = now - lastWindowAt < 3.0 || DMTestFlag("/tmp/msb-nowindowgate");   // (debug: the flag runs every step as before)
    return answer;
}
// The window state's save (DMSaveWindowState) counts the windows of EVERY desktop: DMWindowWorkNeeded() counts the desktop on screen only
// (DMAerialStages(): with Mac Switcher desktops an empty desktop on screen is "no window"), so after 3 s on an empty desktop no save ran at all, and a
// window force-quit or closed on another desktop meanwhile stayed in windows.plist and came back after the next respring (1.4 logic test, High:
// Zetsu and Aerial). The same 3 s tail, so the last window going anywhere is saved too; the other window steps keep the desktop-on-screen gate.
static BOOL DMWindowSaveNeeded(void) {
    static CFTimeInterval checkedAt = -1, lastWindowAt = -100; static BOOL answer = YES;
    CFTimeInterval now = CACurrentMediaTime();
    if (now - checkedAt < 0.05) return answer;
    checkedAt = now;
    if (DMActiveEngine() != DMEngineNone && DMAerialStagesAll().count) lastWindowAt = now;
    answer = now - lastWindowAt < 3.0 || DMTestFlag("/tmp/msb-nowindowgate");
    return answer;
}
MSBD_WINDOW_CORE_SHARED id DMStageValue(UIView *stage, NSArray<NSString *> *keys) {
    for (NSString *k in keys) { @try { id v = [stage valueForKey:k]; if (v) return v; } @catch (id e) {} }
    return nil;
}
MSBD_WINDOW_CORE_SHARED NSString *DMStageBundle(UIView *stage) {
    Class windowClass = objc_getClass("AXWindowView");
    if (windowClass && [stage isKindOfClass:windowClass]) return [(AXWindowView *)stage bundleIdentifier];
    Class zetsuClass = objc_getClass("ZetsuWindow");
    if (zetsuClass && [stage isKindOfClass:zetsuClass]) return DMZetsuWindowBundle((UIWindow *)stage);
    // (perf step 6: a stage's app never changes, so the answer is kept on the stage; an empty answer is not kept, so a stage that is not
    // ready yet is asked again)
    static const void *kStageBundleCacheKey = &kStageBundleCacheKey;
    NSString *c = objc_getAssociatedObject(stage, kStageBundleCacheKey);
    if (c) return c;
    id v = DMStageValue(stage, @[@"bundleID", @"_bundleID", @"bundleIdentifier"]);
    NSString *b = [v isKindOfClass:[NSString class]] ? v : nil;
    if (b.length) objc_setAssociatedObject(stage, kStageBundleCacheKey, b, OBJC_ASSOCIATION_COPY_NONATOMIC);
    return b;
}
// A BOOL instance variable read directly (perf step 6: no KVC, no exception path), with the Ivar looked up once per class; NO if the class
// has no such BOOL ivar (then *found is NO and the caller falls back to KVC).
static BOOL DMBoolIvar(id obj, const char *name, BOOL *found) {
    static struct { Class cls; const char *name; Ivar iv; } memo[8]; static int used = 0;   // (name = a string literal: compared by pointer)
    if (found) *found = NO;
    if (!obj) return NO;
    Class cls = object_getClass(obj);
    Ivar iv = NULL; int i = 0;
    for (; i < used; i++) if (memo[i].cls == cls && memo[i].name == name) { iv = memo[i].iv; break; }
    if (i == used) {
        iv = class_getInstanceVariable(cls, name);
        const char *type = iv ? ivar_getTypeEncoding(iv) : NULL;
        if (!(type && (type[0] == 'c' || type[0] == 'B'))) iv = NULL;
        if (used < 8) { memo[used].cls = cls; memo[used].name = name; memo[used].iv = iv; used++; }
    }
    if (!iv) return NO;
    if (found) *found = YES;
    return *(BOOL *)((uint8_t *)(__bridge void *)obj + ivar_getOffset(iv)) != 0;
}

MSBD_WINDOW_CORE_SHARED BOOL DMStageMinimized(UIView *stage) {
    Class windowClass = objc_getClass("AXWindowView");
    if (windowClass && [stage isKindOfClass:windowClass]) return DMWindowMinimized(stage);
    Class zetsuClass = objc_getClass("ZetsuWindow");
    if (zetsuClass && [stage isKindOfClass:zetsuClass]) {   // ours (hidden like an Aerial stage), or Zetsu's own title-bar pill (_isReduction)
        BOOL found = NO, reduced = DMBoolIvar(stage, "_isReduction", &found);
        if (!found) @try { reduced = [[stage valueForKey:@"_isReduction"] boolValue]; } @catch (id e) {}
        return [objc_getAssociatedObject(stage, kStageHiddenKey) boolValue] || reduced;
    }
    if ([objc_getAssociatedObject(stage, kStageHiddenKey) boolValue]) return YES;
    BOOL found = NO, minimized = DMBoolIvar(stage, "_isMinimized", &found);
    return found ? minimized : [DMStageValue(stage, @[@"_isMinimized"]) boolValue];
}   // Aerial shows a minimized stage as an app-icon chip
MSBD_WINDOW_CORE_SHARED UIScreen *DMSnapScreenOf(UIView *v);   // (below, with snapping)
MSBD_WINDOW_CORE_SHARED UIView *DMTopStageOn(UIScreen *screen) {   // the frontmost Aerial stage that is showing (not one that is on its way out to full screen), on that screen (nil: any)
    UIView *top = nil;
    for (UIView *s in DMAerialStages()) if (!s.hidden && s.alpha > 0.05 && !DMStageMinimized(s) && DMStageBundle(s).length && ![objc_getAssociatedObject(s, kStageClosingKey) boolValue] && (!screen || DMSnapScreenOf(s) == screen)) top = s;
    return top;
}
MSBD_WINDOW_CORE_SHARED UIView *DMTopStage(void) { return DMTopStageOn(nil); }
MSBD_WINDOW_CORE_SHARED UIView *DMStageForBundle(NSString *bundleID) {
#if MSBD_WINDOW_SCENE_VETO_SHIPPED
    UIView *fallback = nil, *live = nil;
    for (UIView *s in DMAerialStages()) {
        if (![DMStageBundle(s) isEqualToString:bundleID]) continue;
        if (!fallback) fallback = s;
        if (DMStageIsLiveWindow(s)) live = s;
    }
    return live ?: fallback;
#else
    for (UIView *s in DMAerialStages()) if ([DMStageBundle(s) isEqualToString:bundleID]) return s;
    return nil;
#endif
}
MSBD_INTERNAL UIView *MSBDStageForBundle(NSString *bundleID) { return DMStageForBundle(bundleID); }
// Whether a window counts for Fit to Window: it is there and showing -- not minimized, hidden or on its way out.
// "No Fit" in the side question (the owner, 27 Sep): that window opens untiled in the middle and stays free -- Fit to Window leaves it out (later apps
// tile around the tiled ones and ask again), until it closes or Fit to Window is switched off and on.
static NSMutableSet<NSString *> *gFreeWindows;
static BOOL DMStageTakesPartInFit(UIView *s) {
    if (gFreeWindows.count) { NSString *b = s ? DMStageBundle(s) : nil; if (b.length && [gFreeWindows containsObject:b]) return NO; }
    return s && !s.hidden && !DMStageMinimized(s) && ![objc_getAssociatedObject(s, kStageClosingKey) boolValue];
}
// Whether a window of Fit's arrangement keeps its tile (1.8.8 H2, KT's decision A, 19 Nov: minimized tiled windows keep their tiles on every
// engine, as our Stage Manager engine keeps them): it takes part, or it is minimized -- its yellow light, Home with Home Minimizes Windows, Aerial's
// chip, Zetsu's pill -- on this desktop, not on its way out and not No Fit. FitPlan.h's rule of a turn (MSBDFitTileStaysAtTurn), now also where a
// window opens (DMCascadeStage), comes back from full screen (DMFitRejoinAfterFullScreen) or closes with no window on screen (DMWatchFitClosures,
// DMFitFullScreenTileGoes). A window that has gone, is closing or on its way to full screen, is on another desktop (no stage here) or is hidden for
// any other reason does not keep it.
static BOOL DMFitKeepsTile(UIView *s) {
    NSString *b = s ? DMStageBundle(s) : nil;
    return MSBDFitTileStaysAtTurn(s != nil, s && [objc_getAssociatedObject(s, kStageClosingKey) boolValue], b.length && [gFreeWindows containsObject:b], s && !s.hidden && !DMStageMinimized(s), s && DMStageMinimized(s));
}
// The windows of the arrangement that close the tiles up when one of it goes for good (it closed, quit while full screen, came back free, went to
// another desktop), of candidates (the ones that stay, in the arrangement's order): the windows on screen, and the minimized ones with their tiles
// unless exactly one window is left on screen (FitPlan.h MSBDFitMinimizedStayAtCloseUp: O1, it fills the space alone). The closure watcher, G2's
// close-up (DMFitFullScreenTileGoes) and the Mac Switcher's move (MacSwitcher.h DMMSWFitMove). H2 kept the minimized ones only with no window on
// screen; with two or more on screen their tiles went (four tiles, Clock minimized, Notes quits: Clock came back over Safari's half), where our Stage
// Manager engine keeps them (DMSMFitLeftAfterClose) -- the H2-H5 review, finding 2.
static NSMutableArray<NSString *> *DMFitLeftAtCloseUp(NSArray<NSString *> *candidates) {
    NSUInteger shown = 0;
    for (NSString *b in candidates) if (DMStageTakesPartInFit(DMStageForBundle(b))) shown++;
    BOOL keep = MSBDFitMinimizedStayAtCloseUp(shown);
    NSMutableArray<NSString *> *left = [NSMutableArray array];
    for (NSString *b in candidates) { UIView *s = DMStageForBundle(b); if (keep ? DMFitKeepsTile(s) : DMStageTakesPartInFit(s)) [left addObject:b]; }
    return left;
}
// A window that opened on its own while every window of the arrangement was minimized (1.8.8 H2: DMCascadeStage): it joins the tiles when one of
// them is shown again (DMFitShownAgain), as a window that opened alone joins at a minimized window's return on our Stage Manager engine's desktop.
// Placed by the user meanwhile it is a regular window, which stays where it is (DMFitGroupForget takes the mark).
static const void *kStageFitAloneKey = &kStageFitAloneKey;
// Moves an Aerial stage smoothly. Aerial itself re-lays the app out for the stage's new inner size as the layout changes.
BOOL gMoveKeepsOrderFlag(void);
MSBD_WINDOW_CORE_SHARED BOOL gMoveKeepsOrder = NO;   // moving windows around (a turn of the screen) must not reshuffle which one is in front
static BOOL gMoveInstant = NO;   // (1.8.9.8: the restore places its windows while they are invisible -- moved at once, no animation: DMRestoreStep, DMRestoreReveal)
// Aerial 5.0 remembers one frame per screen shape for every window (its ivars _landscapeFrame/_hasLandscapeState and _portraitFrame/_hasPortraitState)
// and, after a turn, keeps snapping the window back to it from a block it queues whenever the frame changes (live on iPad 2, iOS 16: after a turn to
// landscape the windows came back stacked in the middle, 335 x 620 at x 344 = Aerial's remembered frame, and every move of ours was undone ~25 ms later;
// with the remembered frame written first the same move stayed). So wherever we place a window, Aerial's memory for the current shape is set to the
// same frame. Plain ivar writes found by name with their type checked -- nothing of Aerial's is hooked or called.
static void DMAerial5SyncState(UIView *stage, CGRect frame) {
    if (gAerialFlavor != 5 || !stage || frame.size.width < 150.0 || frame.size.height < 150.0) return;
    CGSize sc = [UIScreen mainScreen].bounds.size;
    BOOL land = sc.width > sc.height;
    Class c = [stage class];
    Ivar fr = class_getInstanceVariable(c, land ? "_landscapeFrame" : "_portraitFrame");
    Ivar tr = class_getInstanceVariable(c, land ? "_landscapeTransform" : "_portraitTransform");
    Ivar has = class_getInstanceVariable(c, land ? "_hasLandscapeState" : "_hasPortraitState");
    if (!fr || !tr || !has) return;
    const char *tf = ivar_getTypeEncoding(fr), *tt = ivar_getTypeEncoding(tr), *th = ivar_getTypeEncoding(has);
    if (!tf || strncmp(tf, "{CGRect=", 8) || !tt || strncmp(tt, "{CGAffineTransform=", 19) || !th || (th[0] != 'B' && th[0] != 'c')) return;
    uint8_t *base = (uint8_t *)(__bridge void *)stage;
    CGRect *slot = (CGRect *)(base + ivar_getOffset(fr));
    CGAffineTransform *tslot = (CGAffineTransform *)(base + ivar_getOffset(tr));
    // The remembered state is a frame AND a transform, applied together (transform = identity, frame, then the transform). Setting only the
    // frame + "has state" left the never-saved transform at all zeros, and Aerial then shrank the window to nothing on the next turn (iPad 2 log:
    // transform a=b=c=d=0 set from Aerial right after the turn). So the transform is written too: identity, how our windows always stand.
    if (CGRectEqualToRect(*slot, frame) && CGAffineTransformIsIdentity(*tslot) && base[ivar_getOffset(has)]) return;
    *slot = frame;
    *tslot = CGAffineTransformIdentity;
    base[ivar_getOffset(has)] = 1;
}
// A stage whose transform has collapsed (a, b, c, d all ~0: drawn as nothing, and Aerial then sizes the app's scene to nothing) gets an identity
// transform back. Never seen after the fix above, kept as a guard; logged when it acts.
static void DMRepairCollapsedStage(UIView *stage) {
    CGAffineTransform t = stage.transform;
    if (fabs(t.a) > 0.001 || fabs(t.b) > 0.001 || fabs(t.c) > 0.001 || fabs(t.d) > 0.001) return;
    if (stage.hidden || [objc_getAssociatedObject(stage, kStageHiddenKey) boolValue]) return;
    for (NSString *busy in @[@"_isMinimized", @"_isClosing", @"_isRemovingStage"]) {   // Aerial's own minimize / close animations: not ours to touch
        Ivar iv = class_getInstanceVariable([stage class], busy.UTF8String);
        const char *t = iv ? ivar_getTypeEncoding(iv) : NULL;
        if (t && (t[0] == 'B' || t[0] == 'c') && *((uint8_t *)(__bridge void *)stage + ivar_getOffset(iv))) return;
    }
    stage.transform = CGAffineTransformIdentity;
    DMLog([NSString stringWithFormat:@"[aerial5] %@: its transform had collapsed to zero -- set back to identity (frame now %@)", DMStageBundle(stage), NSStringFromCGRect(stage.frame)]);
}
// Puts a window at a frame whatever transform it has right now. Setting .frame on a view with a transform makes its size frame / scale: Aerial 5.0
// opens a window from a Dock icon at ~0.3x and zooms it up, and a frame set then gave it a ~3.3x size (2026-09-26, M1: Twitter came up tiny
// and distorted, told a 3139 x 2207 size). Size and centre do not depend on the transform.
// Only while that opening zoom runs, though (a window first seen under 2 s ago and still zooming): a window that keeps a scale once settled gets the
// frame's size on screen, its bounds divided by the scale (iPad 2, 27 Sep: YouTube's window was left at 0.85 and every Fill / Fit / tile then came
// out at 85% of its place, and was remembered that way).
static void DMSetStageFrameSafe(UIView *stage, CGRect f) {
    CGAffineTransform t = stage.transform;
    if (CGAffineTransformIsIdentity(t)) { stage.frame = f; return; }
    CGFloat sx = hypot(t.a, t.b), sy = hypot(t.c, t.d);
    NSNumber *born = objc_getAssociatedObject(stage, kA5BornKey);
    BOOL opening = born && CACurrentMediaTime() - born.doubleValue < 2.0 && DMStageStillZooming(stage);
    CGSize size = f.size;
    if (!opening && sx > 0.01 && sy > 0.01) size = CGSizeMake(f.size.width / sx, f.size.height / sy);
    stage.bounds = CGRectMake(stage.bounds.origin.x, stage.bounds.origin.y, size.width, size.height);
    stage.center = CGPointMake(CGRectGetMidX(f), CGRectGetMidY(f));
}
// Aerial 5.0 kept no window bigger than the screen inset by 20 pt: it put back its remembered frame for the orientation fitted into that (shrunk to
// scale, centred) after a change of a window's frame and in its pass ~0.15 s after a window appears (M1 15.6.1 and iPad 2 16.7.7, 1.4.1 L-3), so our
// frames were kept inside it -- every layout 26 pt from the sides with Aerial 5.x, and since L-3 option A on every engine. Aerial 5.1 keeps a window
// that reaches the screen's edges once placed (31 Oct, A12Z 18.5: Fill, Fit to Window's tiles, a window flown in from full screen, the Mac Switcher
// opened and closed, other windows brought forward, a turn and back, a lock -- the stage stays at {-6, ...}, its invisible 6 pt side margins off the
// screen; iPad 2 16.7.7: its fit pass still shrinks a window flown in from full screen and one restored after a lock, once, and our holds put it back
// before it is drawn -- DMA5HoldEntranceFrame, the restore put-back -- and then it stays). Every layout now reaches the edges on every engine (KT,
// 31 Oct): nothing is capped to Aerial 5.0's limit any more. Aerial's fit-to-screen pass is answered where it runs: on 3.0 from its hook
// (DMEnforceStageFrame), on 5.x -- not hookable -- before the commit that would draw it (DMA5AnswerFitPass): on the M1 (15.6.1, Aerial 5.1) the pass
// still runs when another window opens and when the Mac Switcher opens, and shrank Fill, Top and Bottom (final regression of 1.7.2, 31 Oct).
// `v`: the speed (points per second, in the window's superview) of the drag that ended with this move -- a window let go goes on into its
// snapped place at that speed (1.8.9.7, MotionFeel.h); zero for every other move of ours.
static void DMAerialMoveStageV(UIView *stage, CGRect target, CGPoint v, void (^done)(void)) {
    // A window opened in the last 2 s that we place (the cascade's default place, its Fit to Window tile, the tile it rejoins): Aerial 5.0 applies
    // its own remembered frame for the app ~0.1 s after the window appears (seen: Notes put back to {0, 23, 391, 926.6}, its size from an earlier
    // session, right after it was tiled), which the cascade's check only undid ~2 s later with a visible second move. Held like the entrance: put
    // back before it is drawn. Any other move of ours ends a hold.
    NSNumber *born = objc_getAssociatedObject(stage, kA5BornKey);
    CFTimeInterval now = CACurrentMediaTime();
    if (gAerialFlavor == 5 && born && now - born.doubleValue < 2.0 && !DMTestFlag("/tmp/msb-a5-nohold")) DMA5HoldStageAt(stage, target, MAX(born.doubleValue + 2.0, now + 0.6));
    else if (objc_getAssociatedObject(stage, kA5EntranceTargetKey)) {
        DMLog([NSString stringWithFormat:@"[aerial5] %@: placement hold ends (a move of ours to %@)", DMStageBundle(stage), NSStringFromCGRect(target)]);
        objc_setAssociatedObject(stage, kA5EntranceTargetKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    DMAerial5SyncState(stage, target);   // before moving: Aerial would otherwise pull it back to its own remembered frame
    Class zetsuClass = objc_getClass("ZetsuWindow");
    if (zetsuClass && [stage isKindOfClass:zetsuClass]) { DMZetsuMove((UIWindow *)stage, target, !gMoveInstant, done); return; }
    if (gMoveInstant) {   // (the restore's placement of a window still invisible: there, at once -- the same move without its animation)
        SEL front = DMAerialSel(@"_bringStageToFrontIfNeeded"), scale = DMAerialSel(@"adjustContentScaleToHost");
        BOOL mw = DMActiveEngine() == DMEngineMilkyWay;
        if (!gMoveKeepsOrder) { if (mw) [stage.superview bringSubviewToFront:stage]; else if ([stage respondsToSelector:front]) ((void (*)(id, SEL))objc_msgSend)(stage, front); }
        if (mw) DMShowMilkyWayVeil(stage);
        [UIView performWithoutAnimation:^{
            DMSetStageFrameSafe(stage, target);
            [stage layoutIfNeeded];
            if (!mw && [stage respondsToSelector:scale]) ((void (*)(id, SEL))objc_msgSend)(stage, scale);
        }];
        DMRememberStageFrame(stage);
        if (done) done();
        return;
    }
    CGRect was = stage.frame;   // (where the let-go left it: the speed along the way from there; `now` is the time above)
    CGFloat v0 = (CGFloat)MSBDSpringVelocityAlong(v.x, v.y, CGRectGetMidX(target) - CGRectGetMidX(was), CGRectGetMidY(target) - CGRectGetMidY(was));
    double time = gMSBDTileLanding ? MSBDSpringSettle(kMSBDSpringPlace) : 0.36, ratio = gMSBDTileLanding ? MSBDSpringRatio(kMSBDSpringPlace) : 1.0;   // (572: let go at the screen's edge, into its tile with a small swing)
    if (DMActiveEngine() == DMEngineMilkyWay) {   // a MilkyWay window: its frame is animated, MilkyWay lays the app out for the new size
        if (!gMoveKeepsOrder) [stage.superview bringSubviewToFront:stage];
        DMShowMilkyWayVeil(stage);   // the content re-layout that follows lags the frame change — hide the gap instead of showing it as a grey bar
        MSBAnimateWithVelocity(time, 0, ratio, v0, UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, ^{
            DMSetStageFrameSafe(stage, target);
            [stage layoutIfNeeded];
        }, ^(BOOL finished) { DMRememberStageFrame(stage); if (done) done(); });
        return;
    }
    SEL front = DMAerialSel(@"_bringStageToFrontIfNeeded"), scale = DMAerialSel(@"adjustContentScaleToHost");
    if (!gMoveKeepsOrder && [stage respondsToSelector:front]) ((void (*)(id, SEL))objc_msgSend)(stage, front);
    MSBAnimateWithVelocity(time, 0, ratio, v0, UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, ^{
        DMSetStageFrameSafe(stage, target);
        [stage layoutIfNeeded];
        if ([stage respondsToSelector:scale]) ((void (*)(id, SEL))objc_msgSend)(stage, scale);
    }, ^(BOOL finished) { DMRememberStageFrame(stage); if (done) done(); });
}
MSBD_WINDOW_CORE_SHARED void DMAerialMoveStage(UIView *stage, CGRect target, void (^done)(void)) { DMAerialMoveStageV(stage, target, CGPointZero, done); }
BOOL gMoveKeepsOrderFlag(void) { return gMoveKeepsOrder; }
void DMSetMoveKeepsOrder(BOOL keep) { gMoveKeepsOrder = keep; }
// ===== Window snapping (1.7.3 item 3, KT 31 Oct) ====================================================================================================
// Where a move or a resize by hand ends, on every engine, a side near the desktop's edge (the screen's sides, the menu bar's line, the Dock line) or
// near another window's side lines up with it exactly, as Stage Manager does on 17 and 18 (its numbers, measured: WindowSnap.h). The geometry is
// WindowSnap.h's (Mac-tested); here: the engine windows' frames as drawn (title bar and app) in the screen's points, the windows around on this
// desktop, and the move to the snapped place. The ends: Aerial's drag (DMAerialGestureAfter) and its corner step (DMA5CornerMinimum), Zetsu's title
// bar and grips (DMZetsuBarPan, DMZetsuGripBox), MilkyWay4's title bar and handle (DMMWResizeCatchUp), our Stage Manager title bar (DMSMTitleBar) and
// 16's resize step (SMResizeAnchor.h). Debug: /tmp/msb-nosnap (none), the snapinfo trigger.
// Settings > Windows & Multitasking > Snap Windows to Edges (snapWindowsToEdges, 1.8.6, KT 10 Nov: on unless switched off): off, a window moved or
// resized by hand stays where it is let go -- no side lines up with the screen, the menu bar, the Dock line or another window (every engine, every
// screen: each end above asks this). The side Dock still keeps windows out of its place (DMDockSideKeepsOut).
static BOOL gSnapWindows = YES;   // (DMLoadPrefs)
MSBD_WINDOW_CORE_SHARED BOOL DMSnapOff(void) { return !gSnapWindows || DMTestFlag("/tmp/msb-nosnap"); }
MSBD_WINDOW_CORE_SHARED UIScreen *DMSnapScreenOf(UIView *v) { return v.window.screen ?: ([v isKindOfClass:[UIWindow class]] ? ((UIWindow *)v).screen : nil) ?: [UIScreen mainScreen]; }
// An engine window's frame as drawn -- title bar and app -- in the screen's points (Aerial 5.x: its stage is the window grown by margins).
static CGRect DMSnapWindowOfFrame(UIView *st, CGRect f) {   // (... for a frame of its engine's: where a window not shown comes back, DMDockPositionMoved)
    if (!st) return CGRectNull;
    if (![st isKindOfClass:[UIWindow class]]) {   // (Zetsu's windows are UIWindows: their frame is in the screen's space already)
        if (!st.superview) return CGRectNull;
        f = [st.superview convertRect:f toCoordinateSpace:DMSnapScreenOf(st).coordinateSpace];
    }
    return DMActiveEngine() == DMEngineAerial ? DMA5WindowFromStage(f) : f;
}
static CGRect DMSnapWindowOf(UIView *st) { return st ? DMSnapWindowOfFrame(st, st.frame) : CGRectNull; }
// The engine's own frame (in its superview) for a window frame on the screen: the reverse of DMSnapWindowOf.
static CGRect DMSnapEngineFrameFor(UIView *st, CGRect window) {
    CGRect f = DMActiveEngine() == DMEngineAerial ? DMA5StageFromWindow(window) : window;
    if (![st isKindOfClass:[UIWindow class]] && st.superview) f = [st.superview convertRect:f fromCoordinateSpace:DMSnapScreenOf(st).coordinateSpace];
    return f;
}
// The other windows on screen on this desktop (not minimized, not closing, not hidden): their frames as drawn, at most max.
static int DMSnapOthers(UIView *except, CGRect *out, int max) {
    int n = 0;
    for (UIView *st in DMAerialStages()) {   // (this desktop's windows of the engine in use: Aerial's stages, Zetsu's windows, MilkyWay4's)
        if (st == except || n >= max) continue;
        if (st.hidden || st.alpha < 0.05 || DMStageMinimized(st) || [objc_getAssociatedObject(st, kStageClosingKey) boolValue]) continue;
        CGRect f = DMSnapWindowOf(st);
        if (!CGRectIsNull(f) && !CGRectIsEmpty(f)) out[n++] = f;
    }
    return n;
}
// The window frame a move or a resize by hand that ends at window (as drawn, on the screen) snaps to; logged when it changes.
static CGRect DMSnapFrameFor(NSString *who, CGRect window, unsigned how, const CGRect *others, int n, CGRect area) {
    if (DMSnapOff() || CGRectIsNull(window)) return window;
    BOOL move = (how & MSBDSnapMove) == MSBDSnapMove;
    MSBDSnapWhy why;
    CGRect s = MSBDSnapFrame(window, how, others, n, area, kMSBDSnapGap, move ? kMSBDSnapMoveDistance : kMSBDSnapResizeDistance, MSBDWindowMinSize(), &why);
    if (!CGRectEqualToRect(s, window)) {
        DM_FEATURE_MARK("window-snap");
        DMLog([NSString stringWithFormat:@"[snap] %@ %@ let go at %@ -> %@ (x: %s, y: %s; %d window(s) around)", who ?: @"a window", move ? @"moved" : @"resized",
               NSStringFromCGRect(window), NSStringFromCGRect(s), MSBDSnapWhyText(why.x), MSBDSnapWhyText(why.y), n]);
    }
    return s;
}
#if MSBD_EXT15
// (Ext15Desktop.m: a window of the iPadOS 15 TV desktop moved or resized by hand and let go -- the same places, distances and switch as on the iPad; TV points)
CGRect MSBExt15SnapFrame(NSString *who, CGRect window, unsigned how, const CGRect *others, int n, CGRect area) { return DMSnapFrameFor(who, window, how, others, n, area); }
#endif
// Settings > Dock > Position, on Aerial, Zetsu and MilkyWay4: a window let go under the Dock at a screen side comes out of it, as Stage Manager's own area does
// (DMSMAttrsFitScreen): a move keeps its size, a resize its other sides (common/DockSide.h). On the bottom nothing changes: a window may lie behind the Dock.
static BOOL DMDockSideKeepsOut(void) { return DMDockSideNow([UIScreen mainScreen].bounds.size) != MSBDDockBottom; }
static CGRect DMDockSideKept(CGRect window, unsigned how) {
    if (!DMDockSideKeepsOut() || CGRectIsNull(window)) return window;
    unsigned sides = (how & MSBDSnapMove) == MSBDSnapMove ? MSBDDockKeepMove : (how & MSBDSnapLeft ? MSBDDockKeepLeft : 0) | (how & MSBDSnapRight ? MSBDDockKeepRight : 0) | (how & MSBDSnapBottom ? MSBDDockKeepBottom : 0);
    CGRect s = MSBDDockSideKeepOut(window, DMUsableArea(), sides);
    if (!CGRectEqualToRect(s, window)) { DM_FEATURE_MARK("dock-side-keep-out"); DMLog([NSString stringWithFormat:@"[dockside] a window let go at %@ under the Dock: %@", NSStringFromCGRect(window), NSStringFromCGRect(s)]); }
    return s;
}
MSBD_WINDOW_CORE_SHARED CGRect DMSnapEngineWindow(UIView *st, CGRect window, unsigned how) {
    CGRect others[32];
    int n = DMSnapOthers(st, others, 32);
    return DMDockSideKept(DMSnapFrameFor(DMStageBundle(st), window, how, others, n, DMUsableArea()), how);
}
// A window the user left behind the Dock, on Aerial (3.0 and 5.x), Zetsu and MilkyWay4 (1.8.7.5, engine parity with Stage Manager's gSMBehindDock).
// With the Dock at the bottom a window may be moved partly behind it (DMDockSideKept keeps one out of a side Dock only). A turn fitted every window into
// the desktop above the Dock, so such a window came back lifted above it after a turn and back, where the Stage Manager engine keeps it (DMSMWatchTurn).
// Recorded at the end of each move by hand (DMBehindDockMoveEnded: let go -- DMSnapMoveEnded -- or cut short), from where the window ends -- after its
// snap: a window let go up to 45 pt under the Dock's line snaps up onto it and is not behind the Dock (1.8.7.5 round 1) --, as Stage Manager's title
// bar records it at its drop: its bottom more than 4 pt under the desktop's (DMUsableArea: 2 pt above the Dock's top, the line Stage Manager's drop
// measures) is behind the Dock; any other drop, or a Dock at a side, takes the mark. Taken by a placement of ours, as on Stage
// Manager (DMBehindDockPlacedByUs: every one passes DMTitleRecordEngineTo -- a layout, Fill, Zoom, Centre, Fit's tiles and spread, a swap, Return to
// Previous Size --, a window the Dock's move or room takes out from under it, a turn putting it into a layout); kept by the places that are the user's:
// the turn's own, the green light's way back to where the window was, and the title bar's Back, which gives back the mark its record kept
// (WindowKeys.h). A turn keeps a marked window inside the screen down to its bottom edge (DMBehindDockTurnArea). By app, as these engines keep their
// windows (gLastWindowFrames): it stays while the app is full screen and goes when the app exits.
// (App Window Sizes, 1.8.8, review R1 of its port: its forget takes the app's place while the app runs (DMAppSizeForgetPlace) and leaves the mark, which
//  a window still open keeps; a window of the app that then opens with no place of its own kept takes it -- MilkyWay4's DMEnlargeNewWindow, Zetsu's
//  DMZetsuAdopt, Aerial's DMCascadeStage --, and so does the green light's way back of an open window with no place kept (WindowKeys.h))
static NSMutableSet<NSString *> *gBehindDock;
MSBD_WINDOW_CORE_SHARED BOOL DMBehindDockHas(NSString *bundle) { return bundle.length && [gBehindDock containsObject:bundle]; }
MSBD_WINDOW_CORE_SHARED void DMBehindDockSet(NSString *bundle, BOOL behind, NSString *why) {
    if (!bundle.length || behind == DMBehindDockHas(bundle)) return;
    if (behind) { if (!gBehindDock) gBehindDock = [NSMutableSet set]; [gBehindDock addObject:bundle]; }
    else [gBehindDock removeObject:bundle];
    DMLog([NSString stringWithFormat:@"[behind] %@ %@ (%@)", bundle, behind ? @"is behind the Dock as the user left it: a turn keeps it there" : @"is no longer behind the Dock", why]);
}
// A move by hand of an engine's window has ended at w (the window as drawn, where it ends: snapped, or where a move cut short left it): behind the
// Dock there, or not.
static void DMBehindDockMoveEndedAt(UIView *st, CGRect w) {
    NSString *b = st ? DMStageBundle(st) : nil;
    if (!b.length || CGRectIsNull(w) || CGRectIsEmpty(w)) return;
    CGFloat line = CGRectGetMaxY(DMUsableArea());
    BOOL behind = !DMDockSideKeepsOut() && CGRectGetMaxY(w) > line + 4.0;
    if (behind != DMBehindDockHas(b)) DMBehindDockSet(b, behind, [NSString stringWithFormat:@"left at %@, the desktop ends at %.1f", NSStringFromCGRect(w), line]);
}
MSBD_WINDOW_CORE_SHARED void DMBehindDockMoveEnded(UIView *st) { DMBehindDockMoveEndedAt(st, DMSnapWindowOf(st)); }   // (a move cut short: where it is)
MSBD_WINDOW_CORE_SHARED void DMBehindDockPlacedByUs(UIView *v, NSString *why) { if (gBehindDock.count && v) DMBehindDockSet(DMStageBundle(v), NO, why); }
// The area a turn keeps a window inside, in the engine's frames (usable: DMLayoutFrame(@"fill"), the desktop above the Dock -- Aerial 5.x: its stage):
// for a window the user left behind the Dock, the same desktop down to the screen's bottom edge, as Stage Manager's turn keeps one (DMSMWatchTurn).
static CGRect DMBehindDockTurnArea(NSString *bundle, CGRect usable) {
    if (!DMBehindDockHas(bundle) || CGRectIsNull(usable) || CGRectIsEmpty(usable)) return usable;
    CGRect u = DMA5WindowFromStage(usable);
    CGFloat bottom = [UIScreen mainScreen].bounds.size.height;
    if (bottom <= CGRectGetMaxY(u) + 0.5) return usable;   // (no Dock at the bottom to lie behind: it hides itself, or stands at a side)
    u.size.height = bottom - CGRectGetMinY(u);
    return DMA5StageFromWindow(u);
}
// A move by hand of an Aerial, Zetsu or MilkyWay4 window has ended: it goes to its snapped place, as our own moves go (DMAerialMoveStage: animated,
// the app's place updated, then remembered), and the windows' state is saved again.
static void DMSnapMoveEngineTo(UIView *st, CGRect s);
// The speed of the drag DMSnapMoveEndedV ends (points per second, in the window's superview), for that call only: its snap goes on from it
// (1.8.9.7, MotionFeel.h). Zero for every other snap and move (from rest).
static CGPoint gDMSnapLetGoV;
static void DMSnapMoveEnded(UIView *st) {
    DMTitleRecordMovedView(st);   // (a move by hand: the title bar's frame from before is older, P4-1)
    DMKeepCoveredByHand(st);   // (a window Keep Covered Windows in Front kept above another: an ordinary one again, review 1.8.4.1 M1)
    CGRect w = st ? DMSnapWindowOf(st) : CGRectNull;
    BOOL snaps = st && !(DMSnapOff() && !DMDockSideKeepsOut()) && !CGRectIsNull(w) && !CGRectIsEmpty(w);
    CGRect s = snaps ? DMSnapEngineWindow(st, w, MSBDSnapMove) : w;
    DMBehindDockMoveEndedAt(st, s);   // (behind the Dock where it ends, after its snap, or not -- 1.8.7.5; a snap up onto the Dock's line is not behind it)
    if (!snaps || CGRectEqualToRect(s, w)) { DMTitleRecordSnapSettledView(st, st ? st.frame : CGRectNull); return; }
    DMTitleRecordSnapSettledView(st, DMSnapEngineFrameFor(st, s));
    DMSnapMoveEngineTo(st, s);
}
MSBD_WINDOW_CORE_SHARED void DMSnapMoveEndedV(UIView *st, CGPoint v) { gDMSnapLetGoV = v; DMSnapMoveEnded(st); gDMSnapLetGoV = CGPointZero; }
static void DMSnapMoveEngineTo(UIView *st, CGRect s) {   // (a window, as drawn on the screen, to that place on its engine)
    CGRect target = DMSnapEngineFrameFor(st, s);
    CGPoint v = gDMSnapLetGoV;
    if (DMActiveEngine() == DMEngineMilkyWay) {   // (only its place changes: no veil over the app, which DMAerialMoveStage puts up for a size change)
        CGRect now = st.frame;
        CGFloat v0 = (CGFloat)MSBDSpringVelocityAlong(v.x, v.y, CGRectGetMidX(target) - CGRectGetMidX(now), CGRectGetMidY(target) - CGRectGetMidY(now));
        MSBAnimateWithVelocity(0.36, 0, 1.0, v0, UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, ^{ DMSetStageFrameSafe(st, target); [st layoutIfNeeded]; },
                   ^(BOOL finished) { DMRememberStageFrame(st); DMSaveWindowState(); });
        return;
    }
    DMSetMoveKeepsOrder(YES);   // (it is in front already: the drag brought it)
    DMAerialMoveStageV(st, target, v, ^{ DMSaveWindowState(); });
    DMSetMoveKeepsOrder(NO);
}
// ===== A window dragged to the screen's edge, to a corner or into the menu bar (FB05 part B, 572) ===================================================
// Settings > Windows & Multitasking > Drag Windows to Screen Edges to Tile, off unless switched on: let go at a side of the screen, in a corner or in the
// menu bar, the window takes that half, that quarter or the whole of the desktop, as from the Window menu (MSBDTilePlace.h, common/TileZoneRule.h).
// This is the way of Aerial, Zetsu, MilkyWay4 and our own windows, asked at every state of their drags after the Recent Windows Strip (whose side of
// the screen stays its own); Stage Manager's title bar has the same in MSBDStageDragResize.x. A tiled window dragged away and let go in the open gets the
// size back that it had before the tile, under the finger -- at the let-go, as every move of ours by hand changes a window only then (KT, 31 Oct).
static char kTileDragKey;   // (on the window while it is dragged: its frame from before, the point its drag was first seen at, a finger or not: at the end no button is down any more)
// To a frame of the engine's own, on the spring of a thing put in its place; the engine's own fit pass is held off as for a Window menu layout.
static void DMTileMoveTo(UIView *win, CGRect to) {
    if ([win isKindOfClass:[DMNativeWindow class]]) {
        MSBAnimateSpring(kMSBDSpringPlace, 0, UIViewAnimationOptionBeginFromCurrentState, ^{ win.frame = to; }, nil);
        return;
    }
    objc_setAssociatedObject(win, &kStageTurnPlacedKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (placed now, as a layout)
    DMFitGroupForget(DMStageBundle(win));   // (placed by the user: no longer one of Fit to Window's tiles)
    gMSBDTileLanding = YES;
    DMAerialMoveStage(win, to, ^{ DMSaveWindowState(); });
    gMSBDTileLanding = NO;
    if (DMActiveEngine() == DMEngineAerial && gAerialFlavor == 5 && !DMTestFlag("/tmp/msb-a5-nohold")) DMA5HoldStageAt(win, to, CACurrentMediaTime() + 1.5);
}
static NSString *DMTileWho(UIView *win) { return [win isKindOfClass:[DMNativeWindow class]] ? (((DMNativeWindow *)win).title ?: @"our window") : DMStageBundle(win); }
static BOOL DMTileTake(UIView *win, NSString *name, CGRect before) {   // (NO: a window the Window menu would not size either, or one that closed under the finger)
    BOOL ours = [win isKindOfClass:[DMNativeWindow class]];
    if (win.hidden || !(win.superview || [win isKindOfClass:[UIWindow class]]) || (ours ? !((DMNativeWindow *)win).resizable : DMAppNeedsFullScreen(DMStageBundle(win)))) return NO;
    CGRect to = ours ? DMLayoutFrameInArea(name, DMNativeDesktop(), [UIScreen mainScreen].bounds.size) : DMLayoutFrame(name);
    if (CGRectIsNull(to) || CGRectIsEmpty(to)) return NO;
    DMTileNote(win, before, to);
    if (ours) { DMNativeWindow *w = (DMNativeWindow *)win; w.restoreFrame = CGRectNull; w.layoutName = name; }   // (kept for a turn, as the Window menu's)
    DMLog([NSString stringWithFormat:@"[tile] %@ let go at the edge: %@, %@ -> %@ (before the drag %@)", DMTileWho(win), name, NSStringFromCGRect(win.frame), NSStringFromCGRect(to), NSStringFromCGRect(before)]);
    DMTileMoveTo(win, to);
    return YES;
}
// Let go in the open, out of a tile: the size from before the tile, the grip at its share of the title bar; then snapped as any move. NO: it was in no
// tile, or nothing is known of the time before: a move like any other.
static BOOL DMTileGivesBack(UIView *win, CGRect before, CGPoint p) {
    CGRect was = DMTileWasBefore(win, before);
    if (CGRectIsNull(was)) return NO;
    BOOL ours = [win isKindOfClass:[DMNativeWindow class]];
    CGRect now = win.frame;
    if (ours) {
        double x = now.origin.x;
        MSBDTileAway(now.origin.x, now.size.width, [win.superview convertPoint:p fromCoordinateSpace:[UIScreen mainScreen].coordinateSpace].x, was.size.width, &x);
        DMNativeWindow *w = (DMNativeWindow *)win;
        w.restoreFrame = CGRectNull; w.layoutName = nil; DMTitleRecordMovedView(w);
        CGRect f = MSBDNativeClamp(CGRectMake(round(x), round(now.origin.y), was.size.width, was.size.height), w.minSize), kept = DMDockSideKept(f, MSBDSnapMove);
        DMLog([NSString stringWithFormat:@"[tile] %@ dragged out of its tile: its size from before, %@", DMTileWho(win), NSStringFromCGRect(kept)]);
        DMTileMoveTo(win, kept);
        return YES;
    }
    CGRect wNow = DMSnapWindowOf(win), wWas = DMSnapWindowOfFrame(win, was);
    if (CGRectIsNull(wNow) || CGRectIsNull(wWas) || CGRectIsEmpty(wWas)) return NO;
    double x = wNow.origin.x;
    MSBDTileAway(wNow.origin.x, wNow.size.width, p.x, wWas.size.width, &x);
    CGRect s = DMSnapEngineWindow(win, CGRectMake(x, wNow.origin.y, wWas.size.width, wWas.size.height), MSBDSnapMove);
    DMTitleRecordMovedView(win); DMKeepCoveredByHand(win);
    DMBehindDockMoveEndedAt(win, s);
    DMLog([NSString stringWithFormat:@"[tile] %@ dragged out of its tile: its size from before, %@", DMTileWho(win), NSStringFromCGRect(s)]);
    DMTileMoveTo(win, DMSnapEngineFrameFor(win, s));
    return YES;
}
static __weak UIView *gTileDoneWin; static CFTimeInterval gTileDoneAt;   // (the window that took its place last, and when)
BOOL MSBDTileDrag(UIView *win, UIGestureRecognizer *g, UIGestureRecognizerState state, CGPoint p, CGRect before) {
    if (!win || !g) return NO;
    NSArray *began = objc_getAssociatedObject(win, &kTileDragKey);
    if (!began && !MSBDTileOn()) return NO;   // (off: one test per move; switched off in the middle of a drag: that one ends as it began)
    BOOL starts = !began || state == UIGestureRecognizerStateBegan, end = state != UIGestureRecognizerStateBegan && state != UIGestureRecognizerStateChanged;
    if (starts && end) return state == UIGestureRecognizerStateEnded && win == gTileDoneWin && CACurrentMediaTime() - gTileDoneAt < 0.5;   // (the same drop's second end, as the strip knows it: its place stays)
    if (!starts && !end) return NO;   // (on its way: nothing until it is let go)
    UIScreen *scr = DMSnapScreenOf(win);
    if (scr != [UIScreen mainScreen]) return NO;   // (another display's windows: its own desktop's way)
    if (!isfinite(p.x) || !isfinite(p.y)) {
        UIView *v = g.view;
        if (!v || !(v.window || [v isKindOfClass:[UIWindow class]])) return NO;
        p = [v convertPoint:[g locationInView:v] toCoordinateSpace:scr.coordinateSpace];
    }
    if (starts) {
        began = @[[NSValue valueWithCGRect:CGRectIsNull(before) ? DMRStripPlaceNow(win) : before], [NSValue valueWithCGPoint:p], @(g.buttonMask == 0)];
        objc_setAssociatedObject(win, &kTileDragKey, began, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return NO;
    }
    objc_setAssociatedObject(win, &kTileDragKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (state != UIGestureRecognizerStateEnded || !MSBDTileOn()) return NO;   // (cut short, or switched off meanwhile: an ordinary end)
    CGRect from = [began[0] CGRectValue]; CGPoint first = [began[1] CGPointValue];
    if (hypot(p.x - first.x, p.y - first.y) <= kMSBDTileAwayBy) return NO;   // (a nudge beside an edge is no drag to it, nor out of a tile)
    CGSize sc = scr.bounds.size; CGRect u = DMUsableArea();
    int strip = DMRStripSide();
    NSString *name = MSBDTileNameAt(p, (MSBDTileDesk){ .width = sc.width, .height = sc.height, .top = CGRectGetMinY(u), .bottom = CGRectGetMaxY(u), .bar = DMTopLimit(), .finger = [began[2] boolValue], .noLeft = strip == 1, .noRight = strip == 2 });
    if (!((name && DMTileTake(win, name, from)) || DMTileGivesBack(win, from, p))) return NO;
    gTileDoneWin = win; gTileDoneAt = CACurrentMediaTime();
    return YES;
}
// A tap or click anywhere on a window brings it to the front (so it becomes the active app); MilkyWay does not always reorder.
@interface DMWindowFocus : NSObject <UIGestureRecognizerDelegate>
+ (instancetype)shared;
- (void)touched:(UILongPressGestureRecognizer *)g;
@end
@implementation DMWindowFocus
+ (instancetype)shared { static DMWindowFocus *f; static dispatch_once_t once; dispatch_once(&once, ^{ f = [DMWindowFocus new]; }); return f; }
- (void)touched:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan) return;
    UIView *window = g.view;
    if (window.superview.subviews.lastObject != window) {
        [window.superview bringSubviewToFront:window];
        DMLog([NSString stringWithFormat:@"[window] %@ brought to the front", [(AXWindowView *)window bundleIdentifier]]);
    }
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)a shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)b { return YES; }
@end
static const void *kFocusGestureKey = &kFocusGestureKey;
static void DMAttachWindowFocus(UIView *window) {
    if (objc_getAssociatedObject(window, kFocusGestureKey)) return;
    UILongPressGestureRecognizer *g = [[UILongPressGestureRecognizer alloc] initWithTarget:[DMWindowFocus shared] action:@selector(touched:)];
    g.minimumPressDuration = 0.0;
    g.allowableMovement = CGFLOAT_MAX;
    g.cancelsTouchesInView = NO;
    g.delaysTouchesBegan = NO;
    g.delaysTouchesEnded = NO;
    g.delegate = [DMWindowFocus shared];
    [window addGestureRecognizer:g];
    objc_setAssociatedObject(window, kFocusGestureKey, g, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

// ---- Window Size (Settings > Windows & Multitasking, 1.8.0 item 4, KT 2 Nov): the size a new window opens at, on every engine ----
// Where a window opens that has no place of its own -- an app's first window, its next one once the app has quit (AppExitForget forgets the
// place), a full-screen app sent to a window it never had --: Aerial (DMWindowedLaunch, and DMCascadeStage for the windows Aerial opens itself),
// Zetsu (DMZetsuAdopt), MilkyWay4 (DMEnlargeNewWindow), the green light's way back from full screen (DMWindowLayout), Fit to Window's No Fit
// (DMNoFitFrame); our Stage Manager engine the same through DMSMNewWindowFrameIn (DMSMJoinAttributes). Default (never written): the middle place as
// before; Small and Large: common/WindowSize.h. A window back where it last was keeps that place (1.7.5 item 13): it is never asked for here.
static int gWindowSizeChoice = MSBDWindowSizeDefault;   // (the stored windowSize: DMLoadPrefs)
// New Windows Open at Fill (Settings > Windows & Multitasking, 1.8.3 item 2; KeyPilot's author's design, off unless switched on): a window that
// opens without a place of its own opens at the Fill layout instead of Window Size's size, applied where it joins or is adopted (the windowed launch,
// Aerial's cascade, Zetsu's and MilkyWay4's new window, the Stage Manager join), never on a layout pass; Fit to Window leaves it out (no side
// question). common/WindowSize.h MSBDNewWindowAtFill.
static BOOL gNewWindowsFill = NO;   // (the stored newWindowsFill: DMLoadPrefs)
// App Window Sizes (Settings > Windows & Multitasking > Window Size > App Window Sizes, 1.8.8, KT 12 Nov): a launch size of its own per app --
// Small, Medium (the middle place, as Window Size's Default), Large, Fill or iPhone -- which wins over Window Size and New Windows Open at Fill for
// exactly the windows they size (a window that opens with no place of its own), applied where it opens, never on a layout pass; the window stays
// freely resizable. common/AppWindowSize.h (the rule, Mac-tested), design-1.8.8-app-sizes.md. Stored in this domain as one dictionary,
// appWindowSizes (bundle id -> "small" / "medium" / "large" / "fill" / "iphone"), read live with the other preferences (DMAppSizesLoad).
// A piece of the crash guard (tools/crashmap-rules.txt, appWindowSizes): skipped, no app has a size of its own and every window opens as in 1.8.7.
static NSDictionary *gAppSizes = nil;   // (the table, bundle id -> its choice: MSBDAppSizesRead's, through the read rule; from the first read on never nil, an absent key an empty table)
static BOOL gAppSizesRead = NO;   // (the first read since the start has set gAppSizes: only a later read compares, so a respring forgets no place)
static NSMutableSet<NSString *> *gAppSizeForgotten;   // (the apps whose places a change forgot since the start: DMRestoreLastFrames does not bring theirs back)
// The app's own size (MSBDAppSize...), or none (MSBDAppSizeNone): no entry, no bundle, or the crash guard's piece off. Asked only where a window opens.
static int DMAppSizeOf(NSString *bundle) {
    if (![bundle isKindOfClass:[NSString class]] || !bundle.length || !gAppSizes.count || DMAppSizesSkipped()) return MSBDAppSizeNone;
    return MSBDAppSizeIn((__bridge CFDictionaryRef)gAppSizes, (__bridge CFStringRef)bundle);
}
MSBD_WINDOW_CORE_SHARED BOOL gKeepCoveredInFront = NO;   // (the stored keepCoveredInFront, Keep Covered Windows in Front, 1.8.4.1 item 7: DMLoadPrefs; KeepCovered.h)
// Window Tiling Keys (Settings > Keyboard, 1.8.3 item 3, off unless switched on): WindowKeys.h, at the end.
static BOOL gWindowKeysOn = NO;   // (the stored windowTilingKeys, never set on: DMLoadPrefs)
// Double-Tap a Title Bar to (Settings > Windows & Multitasking, 1.8.3 item 8): TitleBarRule.h / TitleBarTap.h. Never set: Zoom, as macOS.
MSBD_WINDOW_CORE_SHARED int gTitleDoubleTap = kMSBDTitleNeverSet;   // (the stored titleBarDoubleTap: DMLoadPrefs; never set: nothing on app windows, Zoom on ours, TitleBarRule.h)
// The whole window, our title bar on top, on the iPad's screen, for what opens (choice: Window Size's Default, Small or Large -- an app at Medium
// opens Default --, or App Window Sizes' iPhone; MSBDOpeningSize's answer but Fill, which is the Fill layout). Default is the middle place, the
// center layout; Small and Large Window Size's own windows (1.8.7's exactly); iPhone the phone held upright under our 24 pt bar, never under the
// engines' minimum (common/AppWindowSize.h MSBDWindowPhoneIn), in the same desktop under the menu bar.
static CGRect DMNewWindowFrameWindowAt(int choice) {
    if (choice == MSBDWindowSizeDefault) return DMLayoutFrameWindow(@"center");
    DM_FEATURE_MARK("window-size-open");
    CGSize scr = [UIScreen mainScreen].bounds.size;
    // (in the desktop under the menu bar also while the auto-hiding bar is hidden -- DMUsableArea's top is 0 then --, as Stage Manager's new window
    //  is (DMSMNewWindowDesk): the same window on every engine)
    CGRect u = DMUsableArea(); CGFloat bar = DMMenuBarHeight();
    if (CGRectGetMinY(u) < bar) u = CGRectMake(u.origin.x, bar, u.size.width, MAX(100.0, CGRectGetMaxY(u) - bar));
    if (choice == kMSBDOpenIPhone) { DM_FEATURE_MARK("app-window-size-iphone"); return MSBDWindowPhoneIn(u, kMSBDWindowBarHeight, MSBDWindowMinSize()); }
    return MSBDWindowSizeFrameIn(choice, u, scr, DMCenterTopFor(scr), MSBDWindowMinSize());
}
MSBD_WINDOW_CORE_SHARED CGRect DMNewWindowFrame(void) { return DMA5StageFromWindow(DMNewWindowFrameWindowAt(gWindowSizeChoice)); }   // (Window Size's window, the engine's frame: Aerial 5.x's stage, else the window)
// Where a window that opens with no place of its own goes (the engine's frame), for the app it is of: the app's own size (App Window Sizes, 1.8.8),
// else the Fill layout with New Windows Open at Fill, else Window Size's window -- common/AppWindowSize.h MSBDOpeningSize; with no entry (or no
// bundle) 1.8.7's frame on every input. The windowed launch, the green light's way back for a window that never had a place (or whose place a size
// change forgot), Aerial's cascade, Aerial 5.x's warm start, Zetsu's and MilkyWay4's new window; Stage Manager's join: DMSMJoinAttributes. Window
// Size's other uses (No Fit's window, a window put back at the standard place, the side question's launches) stay Window Size's (DMNewWindowFrame).
static CGRect DMOpeningWindowFrameFor(NSString *bundle) {
    int app = DMAppSizeOf(bundle), s = MSBDOpeningSize(app, gWindowSizeChoice, gNewWindowsFill);
    if (MSBDAppSizeValid(app)) DM_FEATURE_MARK("app-window-size-open");
    if (s == kMSBDOpenFill) {
        DM_FEATURE_MARK("new-windows-fill");
        return DMLayoutFrame(@"fill");
    }
    return DMA5StageFromWindow(DMNewWindowFrameWindowAt(s));
}
#if MSBD_EXT15
// (Ext15Desktop.m: where a window with no place of its own opens on the iPadOS 15 TV desktop -- DMOpeningWindowFrameFor's choice, App Window Sizes over
//  New Windows Open at Fill over Window Size, cut from the TV's desktop; the caller moves it on off the other windows. TV points.
//  CGRectNull: nothing chosen, the TV's own default size and cascade)
CGRect MSBExt15OpeningFrame(NSString *bundle, CGRect area, CGSize screen) {
    int app = DMAppSizeOf(bundle);
    if (!MSBDAppSizeValid(app) && !gNewWindowsFill && gWindowSizeChoice == MSBDWindowSizeDefault) return CGRectNull;
    int s = MSBDOpeningSize(app, gWindowSizeChoice, gNewWindowsFill);
    if (s == kMSBDOpenFill) return area;
    return s == kMSBDOpenIPhone ? MSBDWindowPhoneIn(area, kMSBDWindowBarHeight, MSBDWindowMinSize()) : MSBDWindowSizeFrameIn(s, area, screen, DMCenterTopFor(screen), MSBDWindowMinSize());
}
#endif
// Puts the active app's window at a layout, smoothly. A window slides and resizes there; a full-screen app is first turned into
// a window (the usual green-button transition) that opens straight at that place and size.
MSBD_WINDOW_CORE_SHARED NSMutableArray<NSString *> *gFitGroup = nil;   // apps whose windows Fit to Window tiles, newest first (at most four)
MSBD_WINDOW_CORE_SHARED NSMutableDictionary<NSString *, NSString *> *gFitSlots = nil;   // bundle id -> the slot (layout name) of its tile
MSBD_WINDOW_CORE_SHARED void DMFitGroupForget(NSString *bundleID) {
    if (!bundleID.length) return;
    [gFitGroup removeObject:bundleID]; [gFitSlots removeObjectForKey:bundleID];
    UIView *s = DMStageForBundle(bundleID);   // (placed by the user: a regular window, no longer one that opened on its own -- 1.8.8 H2)
    if (s) objc_setAssociatedObject(s, kStageFitAloneKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
// The same with the Stage Manager engine, for a window placed by the user (a Window menu layout, the window keys, the window API, a title bar's
// double tap): its tile goes and it is a regular window over the tiles, as the other engines leave it (gSMFitLoose: Fit keeps it where it was put
// at a turn or a minimize, and it joins the tiles again with the next window that opens with room -- SMFitPlan.h DMSMFitTakingPart, the other
// engines' DMCascadeStage rule: every open window takes part, also one given a layout by hand). The other tiles keep theirs. Before, Fit put it
// back into its old tile at its next look: Clock tiled left with Globe-Control-Left was in its Fit half on the right again after a turn (iPad 2,
// 16.7.7, 7 Nov); and then (review 1.8.3 P2-1) it was made a No Fit window for good, which the next window left out. A No Fit window stays one.
// A key of the app's (its front window not known): the app's newest window, the one the layout moved -- not every window of the app.
MSBD_WINDOW_CORE_SHARED NSString *DMSMWindowKeyOf(NSString *key) {
    if (!DMSMKeyIsApp(key)) return key;
    id it = DMSMItemFor(DMSMStageOf(key), key, nil);
    NSString *k = it ? DMSMItemKey(it) : nil;
    return k.length ? k : key;
}
MSBD_WINDOW_CORE_SHARED void DMSMFitLetGo(NSString *key) {
    if (!key.length || !DMFitEnabled()) return;
    key = DMSMWindowKeyOf(key);
    if (DMSMKeySetHas(gSMFreeWindows, key)) return;   // (No Fit's: it stays out)
    BOOL tiled = NO;
    for (NSString *k in [gSMFitSlots allKeys]) if ([k isEqualToString:key] || DMSMKeyCovers(k, key)) { [gSMFitSlots removeObjectForKey:k]; tiled = YES; }
    if (DMSMKeySetHas(gSMFitLoose, key)) return;
    if (!gSMFitLoose) gSMFitLoose = [NSMutableSet set];
    [gSMFitLoose addObject:key];
    DMLog([NSString stringWithFormat:@"[sm] Fit to Window: %@ placed by the user -- %@a regular window over the tiles, it joins them again with the next window that opens", DMSMKeyText(key), tiled ? @"out of its tile, " : @""]);
}
// The default slots for n windows, newest first: two are the halves, three are a left half with the right half split, four are the quarters.
static NSArray<NSString *> *DMDefaultSlotNames(NSUInteger n) { return MSBDFitDefaultTiles(n); }   // (FitPlan.h: one list with the rule)
// The group tiled afresh in the default tiles, newest first, no tile kept: Fit to Window switched on with windows open (DMTileOpenWindows), a
// desktop that comes back with Fit switched on while it was away (MacSwitcher.h).
static void DMAssignDefaultSlots(void) { gFitSlots = [MSBDFitPlanKeepingPlaces(gFitGroup, nil) mutableCopy]; }
// The group's tiles once it changed -- a window closed or left, or one joined (fresh: that window, which takes the first tile) --: every window
// that stays keeps its place, as on every engine (FitPlan.h MSBDFitPlanKeepingPlaces: one window fills, the others grow into the space that
// opened). Before 1.8.0 the group took the default tiles in the order its windows had joined it, which moved windows across: the "Right" side's top
// window closed and the other two swapped sides; a fourth window joined and the left half's window went to the bottom-right corner (M1, 3 Nov).
static void DMAssignTilesKeepingPlaces(NSString *fresh) {
    NSMutableDictionary<NSString *, NSString *> *was = [gFitSlots mutableCopy] ?: [NSMutableDictionary dictionary];
    if (fresh.length) [was removeObjectForKey:fresh];
    gFitSlots = [MSBDFitPlanKeepingPlaces(gFitGroup, was) mutableCopy];
}
static NSString *DMTilesText(NSArray<NSString *> *order, NSDictionary<NSString *, NSString *> *slots) {   // (the log's "com.apple.Maps left, ...")
    NSMutableArray<NSString *> *a = [NSMutableArray array];
    for (NSString *b in order) if (slots[b]) [a addObject:[NSString stringWithFormat:@"%@ %@", b, slots[b]]];
    return a.count ? [a componentsJoinedByString:@", "] : @"none";
}
static CGRect DMSlotFrame(NSString *bundleID) {
    NSString *slot = gFitSlots[bundleID];
    return slot ? DMLayoutFrame(slot) : CGRectNull;
}
// Which slot a window is in (by its frame), or nil when it is not in one.
MSBD_WINDOW_CORE_SHARED NSString *DMSlotNameForFrame(CGRect f) {
    for (NSString *name in @[@"left", @"right", @"top", @"bottom", @"topleft", @"topright", @"bottomleft", @"bottomright"]) {
        CGRect t = DMLayoutFrame(name);
        if (CGRectIsNull(t)) continue;
        if (fabs(t.origin.x - f.origin.x) < 16.0 && fabs(t.origin.y - f.origin.y) < 16.0 && fabs(t.size.width - f.size.width) < 16.0 && fabs(t.size.height - f.size.height) < 16.0) return name;
    }
    return nil;
}
MSBD_WINDOW_CORE_SHARED NSString *DMMirrorSlot(NSString *slot, BOOL horizontal) {
    static NSDictionary *h, *v;
    if (!h) {
        h = @{@"left": @"right", @"right": @"left", @"topleft": @"topright", @"topright": @"topleft", @"bottomleft": @"bottomright", @"bottomright": @"bottomleft"};
        v = @{@"top": @"bottom", @"bottom": @"top", @"topleft": @"bottomleft", @"bottomleft": @"topleft", @"topright": @"bottomright", @"bottomright": @"topright"};
    }
    return (horizontal ? h : v)[slot] ?: slot;
}
static BOOL gPreferRememberedFrame = NO;                                       // the status bar's green light: back to where the window was
// Aerial 5.0, a full-screen app turned into a window from the Window menu (or the green light): the frame asked for. The fly-in entrance lands
// there and holds it while Aerial's own fit-to-screen pass (a dispatched block ~0.15 s after the window appears) shrinks any window reaching past
// the screen's edges -- Fill Screen does on purpose, by its invisible 6 pt side margins (DMAerial5BeginEntrance, DMA5HoldEntranceFrame).
static NSString *gA5EntranceBundle = nil;
static CGRect gA5EntranceFrame = {{0, 0}, {0, 0}};
static CFTimeInterval gA5EntranceAt = 0;
// The window Aerial was asked to open at a place (DMWindowLayout: the green light's way back to where it was, a Window menu layout), while that ask
// holds (4 s, as the entrance reads it): YES with its frame, taken once. The cover's entrance takes it otherwise (DMAerial5BeginEntrance); without
// a cover the cascade does (DMCascadeStage: it is placed there, as Zetsu's and MilkyWay4's adoption places theirs -- the H2-H5 review, finding 5).
static BOOL DMAerialAskedPlaceTake(NSString *bundle, CGRect *frame) {
    if (!bundle.length || ![gA5EntranceBundle isEqualToString:bundle] || CACurrentMediaTime() - gA5EntranceAt >= 4.0 || CGRectIsEmpty(gA5EntranceFrame)) return NO;
    if (frame) *frame = gA5EntranceFrame;
    gA5EntranceBundle = nil;
    return YES;
}
// Aerial, the green light's way back for a window with no place of its own (no last place, gLastWindowFrames): its window opens as any new window
// does -- Fit to Window tiles it, or it is kept off the other windows (DMCascadeStage) -- and then flies in out of the full-screen app to that
// place, as Zetsu's and MilkyWay4's windows open then (DMWindowLayout asks them for no frame). Before 1.8.0 Aerial's flew to the default place and
// stayed there, over another window and out of Fit's tiles (M1 15.6.1, Aerial 5.1, 1.8.0 Window Size pass). Taken once by the window's entrance:
// Aerial 5.x DMAerial5AdoptNewStage, 3.0 DMStyleStage.
static NSString *gAerialGreenNewBundle = nil;
static CFTimeInterval gAerialGreenNewAt = 0;
static BOOL DMAerialGreenOpensNew(NSString *bundle) {
    BOOL mine = bundle.length && [gAerialGreenNewBundle isEqualToString:bundle] && CACurrentMediaTime() - gAerialGreenNewAt < 4.0;
    if (mine) gAerialGreenNewBundle = nil;
    return mine;
}
MSBD_WINDOW_CORE_SHARED char kStageTurnPlacedKey;   // (on a window of Aerial / Zetsu / MilkyWay4: the frame a turn put it back at in no layout -- TurnPlace.h MSBDTurnNoteIndex, 1.7.5 item 14)
// SpringBoard's own transition (an app's launch, a switch between apps) is over: its workspace has no transaction running.
static BOOL DMWorkspaceIdle(void) {
    id ws = DMCall(objc_getClass("SBMainWorkspace"), @"sharedInstance");
    SEL s = NSSelectorFromString(@"currentTransaction");
    return !ws || ![ws respondsToSelector:s] || !((id (*)(id, SEL))objc_msgSend)(ws, s);
}
// A frame asked for instead of a layout's (the engine's own frame, as DMLayoutFrame gives): the corner drag's let-go (CornerGrab.h, 225), set only
// around its one call of DMWindowLayout.
static BOOL gWindowLayoutFrameAsked = NO;
static CGRect gWindowLayoutAskedFrame = {{0, 0}, {0, 0}};
MSBD_WINDOW_CORE_SHARED void DMWindowLayout(NSString *name) {
    CGRect target = gWindowLayoutFrameAsked ? gWindowLayoutAskedFrame : DMLayoutFrame(name);
    SBApplication *app = gWindowLayoutFrameAsked ? DMFrontApp() : DMActiveApp();
    NSString *bundleID = [app bundleIdentifier];
    if (CGRectIsNull(target) || !bundleID.length) return;
    {   // (a layout picked from the Window menu is a layout, also where a turn had put the window back: 1.7.5 item 14)
        UIView *st = DMSMEngine() ? nil : DMStageForBundle(bundleID);
        if (st) objc_setAssociatedObject(st, &kStageTurnPlacedKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (DMSMEngine()) for (NSString *k in [gSMTurnPlaced allKeys]) if ([DMSMKeyBundle(k) isEqualToString:bundleID]) [gSMTurnPlaced removeObjectForKey:k];
    }
    if (DMAppNeedsFullScreen(bundleID) && [[DMFrontApp() bundleIdentifier] isEqualToString:bundleID]) {   // (it stays full screen: no hop home and back)
        DMLog([NSString stringWithFormat:@"[fullscreenonly] %@ cannot live in a window: layout %@ ignored, it stays full screen", bundleID, name]);
        return;
    }
    // (Return to Previous Size, the window keys' Globe-Control-R: a window tiled from no tile keeps its frame from before -- WindowAPI.h; not the
    //  green light's way back)
    if (!gPreferRememberedFrame && MSBDWinIsTileName(name.UTF8String)) {
        NSString *k = DMSMEngine() ? DMSMFrontWindowKey() : nil;
        DMWinPrevNoteActive(bundleID, k && [DMSMKeyBundle(k) isEqualToString:bundleID] ? k : bundleID);
    }
    if (DMSMEngine()) {   // Stage Manager: the window's place in the stage (the frame is the whole window; the card is below our title bar)
        NSString *smKey = DMSMFrontWindowKey();   // (the active app's front window: that window, M-2)
        if (![DMSMKeyBundle(smKey) isEqualToString:bundleID]) smKey = bundleID;
        CGSize scr = CGSizeZero;
        CGRect w = DMSMLayoutFrameIn(name, DMSMUsableAreaForStage(DMSMStageOf(smKey), &scr), scr);   // (on the screen its stage is on: the iPad or the TV)
        if (CGRectIsNull(w) || scr.width < 1.0 || scr.height < 1.0) return;
        CGRect c = CGRectMake(w.origin.x, w.origin.y + kSMBarH, w.size.width, w.size.height - kSMBarH);
        DMTitleRecordSMTo(smKey, DMSMStageOf(smKey), w);   // (a placement of ours: the title bar's frame from before follows it, P4-1)
        BOOL ok = DMSMSetWindowGeometry(smKey, CGPointMake(CGRectGetMidX(c) / scr.width, CGRectGetMidY(c) / scr.height), CGSizeMake(c.size.width / scr.width, c.size.height / scr.height));
        // (placed: the window is no longer behind the Dock, as every other place of ours takes it, DMSMApplyPlacesMarkedIn: kept, the turn put a window
        //  centred from the Window menu back behind the Dock in the other shape, and its stage area reached the screen's bottom meanwhile -- 1.8.7.5. A
        //  layout not placed, "not in the stage", leaves the window where it is and keeps the mark: round 1)
        if (ok) DMSMKeySetRemove(gSMBehindDock, DMSMWindowKeyOf(smKey));
        if (ok) DMSMFitLetGo(smKey);   // (placed by a layout of its own: no longer part of the tiling, as below)
        DMLog([NSString stringWithFormat:@"[sm] layout %@ for %@ -> window %@ (%@)", name, bundleID, NSStringFromCGRect(w), ok ? @"done" : @"not in the stage"]);
        return;
    }
    DMFitGroupForget(bundleID);   // placed by a layout of its own: no longer part of the tiling
    // A layout picked from the Window menu is where the user wants it: an app in full screen does not take back the tile it had before (Fill Screen
    // on a full-screen Reddit came out as a big window and was put back into its half 0.1 s later, M1 27 Sep). Only the green light's "back to the
    // window" (gPreferRememberedFrame) returns it to its tile.
    if (!gPreferRememberedFrame) DMFitForgetFullScreenTile(bundleID, @"placed from the Window menu");
    // (the green light's way back with no place of its own kept -- App Window Sizes' forget took the place and the way into the tile, 1.8.8 -- opens
    //  a new window: the record of the tiles it left for full screen ends here, on every engine. MilkyWay4 calls DMFitRejoinAfterFullScreen only for
    //  a frame asked for, so its record stayed, and a later quit of that window closed the tiles up; Aerial's and Zetsu's way back ended it)
    // (... and when that new window opens free -- at Fill (the app's own Fill, or Fill with New Windows Open at Fill): Fit to Window leaves it out
    //  (DMCascadeStage, a window with no place of its own kept, this line's condition, and not asked for; 381d: an own size other than Fill is tiled)
    //  -- it does not take its tile back: the windows left close the tile up now, as at its
    //  quit while full screen, and that quit changes nothing more later (KT's decision c, 19 Nov; our Stage Manager engine the same, DMSMFitBackFree).
    //  The record just ended, and the other window kept its half next to the empty one for good)
    if (gPreferRememberedFrame && !gLastWindowFrames[bundleID] && DMFitEnabled() && MSBDOpensFree(DMAppSizeOf(bundleID), gNewWindowsFill, NO, NO)) DMFitFullScreenBackFree(bundleID);
    if (gPreferRememberedFrame && !gLastWindowFrames[bundleID]) DMFitForgetFullScreenTile(bundleID, @"comes back from full screen with no place of its own kept");
    // (a layout is a place of ours: the window is no longer behind the Dock -- taken by DMTitleRecordEngineTo below, after the title bar's record has
    //  kept the mark for Back, and when it opens from full screen into the layout; a layout that moves nothing keeps it. The green light's way back
    //  to where it was is the user's place, the mark stays. 1.8.7.5, as Stage Manager's branch above; round 1: taken before the record, Back lost it)
    // (the green light: where the window last was, else where a new window opens -- the app's own size (App Window Sizes, 1.8.8: on MilkyWay4 it is
    //  also the window's size, gPendingWindowFrame below), else Window Size (the middle place at Default) or Fill: DMOpeningWindowFrameFor)
    if (gPreferRememberedFrame) target = gLastWindowFrames[bundleID] ? gLastWindowFrames[bundleID].CGRectValue : DMOpeningWindowFrameFor(bundleID);
    if (DMActiveEngine() == DMEngineZetsu) {   // a Zetsu window slides there; a full-screen app is turned into a window that opens there
        UIWindow *zw = DMZetsuWindowFor(bundleID);
        DMLog([NSString stringWithFormat:@"[window] Zetsu layout %@ for %@ -> %@ (%@)", name, bundleID, NSStringFromCGRect(target), zw ? @"moving its window" : @"opening a window"]);
        if (zw && !DMStageMinimized(zw)) {
            if (DMFrontApp()) { gWindowsPinnedForward = YES; DMApplyWindowLevel(); }
            DMTitleRecordEngineTo(zw, target);   // (as above)
            DMZetsuMove(zw, target, YES, ^{ DMLog([NSString stringWithFormat:@"[window] Zetsu layout done, window %@", NSStringFromCGRect(zw.frame)]); });
        } else if ([[DMFrontApp() bundleIdentifier] isEqualToString:bundleID]) {
            // (asked for -- kept there, left out of the cascade and of Fit to Window's tiles -- only at a place that is the user's: a layout picked
            //  from the Window menu, or the green light's way back to where the window was. An app that never had a window has no such place: the
            //  green light's middle frame is only a default, so its window opens as any new one does, cascaded or, with Fit to Window on, tiled.
            //  Asked at the middle, it was kept there and left out of the tiles -- 17.5, 1.6.0 parity re-check: Stocks opened full screen, green)
            if (!gPreferRememberedFrame || gLastWindowFrames[bundleID]) DMZetsuAskFrame(bundleID, target);
            if (!gPreferRememberedFrame) DMBehindDockSet(bundleID, NO, @"placed by a layout of the Window menu");   // (its window opens there)
            DMSendToWindow(bundleID);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMFitRejoinAfterFullScreen(bundleID); });
        }
        return;
    }
    if (DMActiveEngine() == DMEngineAerial) {
        UIView *stage = DMStageForBundle(bundleID);
        DMLog([NSString stringWithFormat:@"[window] Aerial layout %@ for %@ -> %@ (%@)", name, bundleID, NSStringFromCGRect(target), stage ? @"moving its stage" : @"opening a stage"]);
        if (stage) {
            DMTitleRecordEngineTo(stage, target);   // (as above)
            DMAerialMoveStage(stage, target, ^{ DMLog([NSString stringWithFormat:@"[window] Aerial layout done, stage %@", NSStringFromCGRect(stage.frame)]); });
            // (held like the fly-in: Aerial's own late re-placement of a window reaching past the screen's edges is undone before it is drawn)
            if (gAerialFlavor == 5 && !DMTestFlag("/tmp/msb-a5-nohold")) DMA5HoldStageAt(stage, target, CACurrentMediaTime() + 1.5);
        }
        else if ([[DMFrontApp() bundleIdentifier] isEqualToString:bundleID]) {
            if (!gWindowLayoutFrameAsked) DMStageCoverPrepare(YES);
            if (!gPreferRememberedFrame) DMBehindDockSet(bundleID, NO, @"placed by a layout of the Window menu");   // (its window opens there)
            // (asked for -- the window flies there and stays, out of the cascade and of Fit to Window's tiles -- only at a place that is the user's: a
            //  layout picked from the Window menu, or the green light's way back to where the window was. A window that has no such place opens as any
            //  new window does, tiled or kept off the others, and flies there: DMAerialGreenOpensNew, as on Zetsu and MilkyWay4 below)
            BOOL asked = !gPreferRememberedFrame || gLastWindowFrames[bundleID] != nil;
            // Aerial sends the app home itself and then waits a fixed half second. The Home Screen hop is hidden behind the cover, so do
            // it here and hand over the moment the app is gone (Aerial then opens the window at once).
            void (^open)(void) = ^{
                if (asked) { gA5EntranceBundle = [bundleID copy]; gA5EntranceFrame = target; gA5EntranceAt = CACurrentMediaTime(); gAerialGreenNewBundle = nil; }
                else { gA5EntranceBundle = nil; gAerialGreenNewBundle = [bundleID copy]; gAerialGreenNewAt = CACurrentMediaTime(); }
                DMGoingWindowStart(bundleID);   // (259c: the Home transaction's end must not send it to the background once it is in its window)
                DMAerialTrigger(bundleID, target);
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    UIView *settled = DMStageForBundle(bundleID);
                    DMLog([NSString stringWithFormat:@"[window] full-screen->window: settled stage frame %@ (requested %@), current layout name %@",
                           settled ? NSStringFromCGRect(settled.frame) : @"(no stage)", NSStringFromCGRect(target), DMCurrentLayoutName()]);
                    DMFitRejoinAfterFullScreen(bundleID);
                });
            };
            SEL goHome = NSSelectorFromString(@"_returnToHomeScreenWithCompletion:");
            UIApplication *ui = [UIApplication sharedApplication];
            // (Home without SpringBoard's animation where that can be asked for -- iPadOS 15, Mac Switcher's way: its 0.5 s zoom into the Dock's icon
            //  held the frozen screen before the window could come, and showed at its end, the Dock's icon growing beside the window: M1, 1.7.6)
            CFTimeInterval began = CACurrentMediaTime();
            BOOL canHome = [ui respondsToSelector:goHome];
            __block BOOL quiet = NO;
            DMOwnHome(^{   // (our own Home on the way into the window, not the user's: regression 1.8.4 F3)
                quiet = DMMSWQuietTransition(nil, @"green: the full-screen app back into its window");
                if (!quiet && canHome) ((void (*)(id, SEL, id))objc_msgSend)(ui, goHome, ^{});
            });
            if (quiet || canHome) {
                __block void (^poll)(void) = nil;
                poll = ^{
                    CFTimeInterval waited = CACurrentMediaTime() - began;
                    BOOL gone = ![[DMFrontApp() bundleIdentifier] isEqualToString:bundleID];
                    // (Home without animation: as soon as SpringBoard's transition is over; the animated one: once it has run for a while)
                    BOOL ready = gone && (quiet ? DMWorkspaceIdle() : waited >= 0.28);
                    if (ready || waited > 1.2) { DMLog([NSString stringWithFormat:@"[window] app left after %.2f s, opening the window", waited]); open(); poll = nil; return; }
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.02 * NSEC_PER_SEC)), dispatch_get_main_queue(), poll);
                };
                poll();
            } else open();
        }
        return;
    }
    UIView *window = DMFindMilkyWayWindow(bundleID);
    DMLog([NSString stringWithFormat:@"[window] layout %@ for %@ -> %@ (%@)", name, bundleID, NSStringFromCGRect(target), window ? @"already a window" : @"full screen"]);
#if DEBUG
    if (DMTestFlag("/tmp/macstatusbar-debug")) {   // (1.4.2 MW4 Fill: which windows of the app are in MilkyWay's layer)
        Class layerClass = objc_getClass("AXPassthroughWindow"), viewClass = objc_getClass("AXWindowView");
        UIWindow *layer = [layerClass respondsToSelector:@selector(sharedInstance)] ? ((id (*)(id, SEL))objc_msgSend)((id)layerClass, @selector(sharedInstance)) : nil;
        NSMutableString *s = [NSMutableString string];
        for (UIView *v in layer.subviews) if (viewClass && [v isKindOfClass:viewClass] && [[(AXWindowView *)v bundleIdentifier] isEqualToString:bundleID])
            [s appendFormat:@" %p%@ %@ h%d a%.2f t%d;", v, v == window ? @"(picked)" : @"", NSStringFromCGRect(v.frame), v.hidden, v.alpha, !CGAffineTransformIsIdentity(v.transform)];
        DMLog([NSString stringWithFormat:@"[window]   %@'s MilkyWay windows (back to front):%@", bundleID, s]);
    }
#endif
    if (window && !DMWindowMinimized(window)) {
        DMTitleRecordEngineTo(window, target);   // (as above)
        [window.superview bringSubviewToFront:window];
        if (DMFrontApp()) { gWindowsPinnedForward = YES; DMApplyWindowLevel(); }
        DMShowMilkyWayVeil(window);   // Window menu layouts (Fill/Center/halves/...) are exactly the "grey bars" case: cover the content while it catches up
        MSBAnimate(0.36, 0, 1.0, UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, ^{
            window.frame = target;
            [window layoutIfNeeded];
        }, ^(BOOL finished) {
            DMLog([NSString stringWithFormat:@"[window] layout done, frame %@", NSStringFromCGRect(window.frame)]);
            DMRememberStageFrame(window);   // (where it was put is where it comes back, as Aerial's and Zetsu's moves keep it: green, full screen and back)
        });
    } else if ([[DMFrontApp() bundleIdentifier] isEqualToString:bundleID]) {
        gPendingWindowFrame = target;
        // (asked for -- kept there, out of the cascade, its tile from before full screen given back (DMFitRejoinAfterFullScreen) -- only at a place
        //  that is the user's, as on Zetsu: a layout picked from the Window menu, or the green light's way back to where the window was. An app that
        //  never had a window has no such place: it opens as any new window does, cascaded or, with Fit to Window on, tiled)
        if (!gPreferRememberedFrame || gLastWindowFrames[bundleID]) DMMilkyWayAskFrame(bundleID, target);
        if (!gPreferRememberedFrame) DMBehindDockSet(bundleID, NO, @"placed by a layout of the Window menu");   // (its window opens there)
        DMSendToWindow(bundleID);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(4.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ gPendingWindowFrame = CGRectNull; });
    }
}

MSBD_WINDOW_CORE_SHARED void DMSendToWindow(NSString *bundleID) {
    if (!bundleID.length) return;
    if (DMAppNeedsFullScreen(bundleID)) { DMLog([NSString stringWithFormat:@"[fullscreenonly] %@ cannot live in a window: it stays full screen", bundleID]); return; }
    DMMSWKeptMadeFullScreen(bundleID, NO);   // (back in a window: off the Mac Switcher's record of full-screen moves while it is off, 1.6.0 R3)
    // (the corner drag's let-go, CornerGrab.h: its picture of the app already covers the screen at the window's frame and holds it until the window is
    //  there; a cover of ours on top of it would be a picture of that picture, shrunk again into the window)
    BOOL ownCover = !gWindowLayoutFrameAsked;
    if (DMActiveEngine() == DMEngineZetsu) {   // same transition as MilkyWay's: cover, the app goes home, the Zetsu window opens, the cover shrinks into it
        if (ownCover) DMCoverShow();
        DMMinimize();   // (the window opens where DMZetsuAdopt puts it: a frame asked for with DMZetsuAskFrame, else where it last was, else the middle)
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            // Zetsu may have opened the window itself in the meantime (a launch it was still repeating, taken up as the app went home): asking again
            // made Zetsu put it back at its own default spot, which then counted as a move by hand (iPad 2, Safari, first-frame start after 0.13 s).
            UIWindow *already = DMZetsuWindowFor(bundleID);
            if (already) { DMLog([NSString stringWithFormat:@"[zetsu] %@: Zetsu already opened its window, not asked again", bundleID]); if (DMStageMinimized(already)) DMZetsuSurface(already); }
            else DMZetsuLaunch(bundleID);
            CFTimeInterval launched = CACurrentMediaTime();
            DMWaitFor(^BOOL{ UIWindow *w = DMZetsuWindowFor(bundleID); return w && [objc_getAssociatedObject(w, kZetsuAdoptedKey) boolValue]; }, 40, ^(BOOL ok) {
                UIWindow *found = ok ? DMZetsuWindowFor(bundleID) : nil;
                DMLog([NSString stringWithFormat:@"[zetsu] window for %@ %@ after %.2f s, frame %@", bundleID, ok ? @"found" : @"NOT found", CACurrentMediaTime() - launched, found ? NSStringFromCGRect(found.frame) : @"-"]);
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMShrinkCoverInto(found); });
            });
        });
        return;
    }
    if (ownCover) DMCoverShow();
    DMMinimize();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        DMLaunchAsWindow(bundleID);
        CFTimeInterval launched = CACurrentMediaTime();
        DMWaitFor(^BOOL{ return DMFindMilkyWayWindow(bundleID) != nil; }, 40, ^(BOOL ok) {
            UIView *found = ok ? DMFindMilkyWayWindow(bundleID) : nil;
            id orientation = nil; @try { orientation = [found valueForKey:@"contentViewOrientation"]; } @catch (id e) {}
            DMLog([NSString stringWithFormat:@"[lights] window for %@ %@ after %.2f s, frame %@, contentViewOrientation %@", bundleID, ok ? @"found" : @"NOT found", CACurrentMediaTime() - launched, found ? NSStringFromCGRect(found.frame) : @"-", orientation]);
            BOOL resized = DMEnlargeNewWindow(found);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((resized ? 0.30 : 0.10) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMShrinkCoverInto(found); });
        });
    });
}


__attribute__((visibility("hidden"))) BOOL MSBDWebAppEngineBlocksOpen(NSString *bundleID);         // (372: MSBDWebAppDock.m)
__attribute__((visibility("hidden"))) BOOL MSBDWebAppEngineBlocksOpenSilent(NSString *bundleID);   // (372: MSBDWebAppDock.m, restores)
MSBD_WINDOW_CORE_SHARED void DMOpenFullScreen(NSString *bundleID) {
    if (bundleID.length && MSBDWebAppEngineBlocksOpen(bundleID)) return;
    SpringBoard *sb = (SpringBoard *)[UIApplication sharedApplication];
    gForceFullScreenLaunch = YES;
    BOOL ok = [sb respondsToSelector:@selector(launchApplicationWithIdentifier:suspended:)] && [sb launchApplicationWithIdentifier:bundleID suspended:NO];
    gForceFullScreenLaunch = NO;
    DMLog([NSString stringWithFormat:@"[lights] open %@ full screen -> %d", bundleID, ok]);
}

// (a native window that is active is the active window: every app window's lights go grey -- two windows showed colored lights, iPad 2 30 Sep)
// (Stage Manager engine: the front WINDOW -- its title bar's lights are keyed by window, so another window of the active app shows grey ones, as on
//  a Mac: two windows of one app both had colored lights, M-2)
MSBD_WINDOW_CORE_SHARED NSString *DMActiveBundleForLights(void) {
#if MSBD_EXT15
    if (DM_DISPDESK && MSBDSceneDeskBarOurs(nil)) return @"@desktop";   // (our desktop or a window of ours on a display with Stage Manager: no app's window is the active one)
#endif
    return DMNativeLightsToken() ?: (DMSMEngine() ? DMSMFrontWindowKey() : nil) ?: [DMActiveApp() bundleIdentifier];
}
static void DMLightAction(NSInteger which) {
    if (DMGARefuses(@"traffic light")) return;
#if MSBD_EXT15
    if (DM_EXT15 && MSBExt15LightAction(which)) return;   // (the TV bar's lights act on the TV's full-screen app)
#endif
    SBApplication *app = DMActiveApp() ?: DMFrontApp();
    NSString *bundleID = [app bundleIdentifier];
    DMLog([NSString stringWithFormat:@"[lights] tap %ld, front app %@", (long)which, bundleID]);
    if (!bundleID.length) return;
    // Stage Manager as the engine: red quits the app as on every engine, or closes only that window while another of the app is on screen
    // (DMSMRedLight); yellow and green are the window's own actions (its "..." menu): Minimize, Enter Full Screen
    NSString *smKey = DMSMEngine() ? DMSMFrontWindowKey() : nil;   // (the front window when it is the active app's: that window, M-2)
    if (![DMSMKeyBundle(smKey) isEqualToString:bundleID]) smKey = bundleID;
    if (DMSMEngine() && (which == 2 ? DMSMToggleZoom(smKey) : (which == 0 ? DMSMRedLight(smKey) : DMSMWindowAction(smKey, @"removeFromSet")))) return;
    if (which == 0) DMForceQuit(app);
    else if (which == 1) DMMinimize();
    else if (DMAppNeedsFullScreen(bundleID)) DMLog([NSString stringWithFormat:@"[fullscreenonly] green on %@: it cannot live in a window (the button is greyed out)", bundleID]);
    // (every engine the same way, MilkyWay4 too since 1.4.2: the app's window where it last was, else in the middle -- a window that is there moves
    //  there, a full-screen app opens its window there. MilkyWay took the full-screen path whatever was in front, and with the app's window there
    //  it made a second window of the app: DMLaunchAsWindow)
    else if (DMActiveEngine() == DMEngineAerial || DMActiveEngine() == DMEngineZetsu || DMActiveEngine() == DMEngineMilkyWay) { gPreferRememberedFrame = YES; DMWindowLayout(@"center"); gPreferRememberedFrame = NO; }
    else DMSendToWindow(bundleID);
}

// On a MilkyWay window's own title bar the green button should mean "full screen": close the window (the app keeps
// running) and open the app natively. MilkyWay's stock green only maximizes the window inside MilkyWay. The hook is
// installed at runtime, once MilkyWay's class exists (it loads after this tweak).
// Restyles MilkyWay's red / yellow / green window buttons to look like the status bar lights: the button itself becomes
// transparent, a 12 pt dot with its symbol is drawn inside it. The buttons are only moved when they still sit where
// MilkyWay's default theme puts them (x 4 / 28 / 52, 16 pt wide), so states where MilkyWay moves them are left alone.
MSBD_WINDOW_CORE_SHARED const void *kMWDotKey = &kMWDotKey, *kMWRedKey = &kMWRedKey;

// ---- remembered window positions ------------------------------------------------------------------------------------------
// Every window remembers where its owner (a layout from the Window menu, or a drag / resize by hand) last put it. Aerial's own "fit to
// screen" logic can move windows around when the screen briefly changes (the Cover Sheet coming down, rotation); whenever that happens the
// window goes straight back, and a window that comes back from being minimized always returns to its remembered place.
MSBD_WINDOW_CORE_SHARED CFTimeInterval gLockingUntil = 0;   // the screen is being locked until then: Aerial's minimize-all is ignored
static const void *kStageGestureKey = &kStageGestureKey;   // a drag / resize by hand is in progress
static const void *kStageIntentSizeKey = &kStageIntentSizeKey;    // the screen size the remembered frame belongs to
static const void *kStageByOrientKey = &kStageByOrientKey;        // {"L": frame, "P": frame}: where the window is in each orientation
static const void *kStageLayoutNameKey = &kStageLayoutNameKey;    // the layout it is in (TurnPlace.h), noted while the screen is still (DMNoteWindowLayouts)
// The layout noted for a window comes back with it after a respring (1.8.2.1, plans/v1821-f1.md). A window that is not shown keeps the layout it had when it
// was last on screen (only the shown ones are noted) and only its view held it: after a respring a Fill window of another desktop was in no layout, so a
// Position change only kept it out of the Dock, and back at the bottom it stayed 1142 wide (M1, regression 1.8.2 F1). Saved with its place
// (DMSaveWindowState), put back where the restore places it (DMRestoreStep); a name that is no layout here is neither saved nor put back.
static NSString *DMStageLayoutNote(UIView *st) {
    NSString *n = objc_getAssociatedObject(st, kStageLayoutNameKey);
    return [n isKindOfClass:[NSString class]] && MSBDTurnLayoutNamed(n.UTF8String) >= 0 ? n : nil;
}
static void DMStageSetLayoutNote(UIView *st, id saved) {
    NSString *n = [saved isKindOfClass:[NSString class]] && MSBDTurnLayoutNamed([(NSString *)saved UTF8String]) >= 0 ? [(NSString *)saved copy] : nil;
    objc_setAssociatedObject(st, kStageLayoutNameKey, n, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static NSString *DMOrientKey(void) { CGSize s = [UIScreen mainScreen].bounds.size; return s.width > s.height ? @"L" : @"P"; }
static void DMKeepStagePlace(UIView *stage, CGRect frame);
static void DMSetStageIntent(UIView *stage, CGRect frame) {
    // (a window opened in the last 2 s: the place we give it is held against Aerial's own late re-placements, see DMAerialMoveStage)
    NSNumber *born = objc_getAssociatedObject(stage, kA5BornKey);
    CFTimeInterval now = CACurrentMediaTime();
    if (gAerialFlavor == 5 && born && now - born.doubleValue < 2.0 && !DMTestFlag("/tmp/msb-a5-nohold")) DMA5HoldStageAt(stage, frame, MAX(born.doubleValue + 2.0, now + 0.6));
    DMKeepStagePlace(stage, frame);
}
// The place kept for a window: where it comes back when shown again (DMEnforceStageFrame, Aerial's fit-to-screen pass answered), and Aerial's own
// remembered frame with it. DMSetStageIntent's, with no hold: also for a window brought back minimized by the restore (DMRestoreStep).
static void DMKeepStagePlace(UIView *stage, CGRect frame) {
    DMAerial5SyncState(stage, frame);
    objc_setAssociatedObject(stage, kStageIntentKey, [NSValue valueWithCGRect:frame], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(stage, kStageIntentSizeKey, [NSValue valueWithCGSize:[UIScreen mainScreen].bounds.size], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSMutableDictionary *by = objc_getAssociatedObject(stage, kStageByOrientKey);
    if (!by) { by = [NSMutableDictionary dictionary]; objc_setAssociatedObject(stage, kStageByOrientKey, by, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    by[DMOrientKey()] = [NSValue valueWithCGRect:frame];
}
// The Dock moved in Settings: a window in a layout has followed (above, and Fit's tiles) or follows here; any other that lies under the Dock now comes out of it.
// Every desktop's windows, on every engine (code review 1.8.2, 6: Stage Manager fitted its stages not on screen, while Aerial's, Zetsu's and MilkyWay4's
// windows of another Mac Switcher desktop and minimized ones came back under the Dock): a window that is not shown is placed now, without a move, as a turn
// places one (DMRelayoutForOrientation) -- into its layout of the new desktop, else kept inside it; Stage Manager's stages the same, in the model, each window
// into the layout it was in when last on screen (a Fill window of another desktop is Fill beside the Dock there, as on the other engines).
static void DMDockPositionMoved(NSDictionary<NSString *, NSString *> *layouts) {
    DM_FEATURE_MARK("dock-position-moved");
    // (no thickness taken since the Position changed -- the Dock away over a full-screen app --: the windows are placed against SpringBoard's figure, so the strip
    //  keeps it, and the Dock's first measured thickness is a change from it, followed as any other. Before, the desktop moved to the real strip and no window
    //  followed: a Fill window ended short of the Dock or under it, code review 1.8.2.2, second pass 4)
    if (DMDockSideNow([UIScreen mainScreen].bounds.size) && gDMDockStrip.settled <= 0) gDMDockStrip.placed = gDMDockSideStripUsed;
    DMLog([NSString stringWithFormat:@"[dockside] the Dock moved or changed its thickness: the desktop is now %@", NSStringFromCGRect(DMUsableArea())]);
    DMNativeLayoutForDesktop(NO);   // (Finder's windows, on every engine)
    DMDesktopAreaChanged();         // (and any desktop file under the Dock comes out of it: Desktop.h -dm_placesArea:)
    if (DMSMEngine()) {
        gSMIPadDesktopScope++;   // (the iPad's desktop: its own stage's windows, never the TV's -- 1.8.7, see gSMIPadDesktopScope)
        NSDictionary<NSString *, NSValue *> *frames = DMSMOpenWindowFrames();
        CGRect area = DMSMUsableAreaForIdentity(nil, NULL); CGSize scr = [UIScreen mainScreen].bounds.size;
        // (the windows under the Dock now come out of it in one request for the whole stage, as layouts are placed. Asked for one by one, each became the stage's
        //  frontmost -- DMSMRequestWindow marks the window it names -- and a window behind came in front of the one in use: A12Z 18.5, 9 Nov, Left picked in Settings.
        //  A window in a layout is named with its layout again: the request for the layouts just made may not be in the model yet, and this one would undo it)
        NSMutableDictionary<NSString *, id> *places = [NSMutableDictionary dictionary];
        for (NSString *b in frames) {
            CGRect f = frames[b].CGRectValue;
            if (layouts[b] || CGRectEqualToRect(CGRectIntegral(f), CGRectIntegral(CGRectMake(0, -kSMBarH, scr.width, scr.height + kSMBarH))) || CGRectContainsRect(CGRectInset(area, -1.0, -1.0), f)) continue;
            CGRect kept = MSBDDockSideKeepOut(f, area, MSBDDockKeepMove);
            DMTitleRecordFollowDesktopSM(b, f, kept);
            places[b] = [NSValue valueWithCGRect:kept];
        }
        if (places.count) {
            for (NSString *b in layouts) if (frames[b]) places[b] = layouts[b];
            DMSMApplyPlacesIn(places, DMSMWorkingStage());
        }
        // (the stages not on screen: the layouts their windows had when last on screen, DMSMTurnNote; the ones read before the change for the stage on screen)
        NSMutableDictionary<NSString *, NSString *> *noted = [DMSMTurnLayouts() mutableCopy];   // (also from before a respring, 1.8.2.1)
        if (layouts) [noted addEntriesFromDictionary:layouts];
        DMSMFitHiddenStages(frames.count ? DMSMWorkingStage() : nil, noted, nil);   // (the other desktops too, as a turn does)
        gSMIPadDesktopScope--;
        DMMSWDockMovedRecords();
        return;
    }
    CGSize scr = [UIScreen mainScreen].bounds.size;
    unsigned placed = 0;
    for (UIView *st in DMAerialStagesAll()) {
        BOOL away = [objc_getAssociatedObject(st, kMSWAwayKey) boolValue];
        if ([objc_getAssociatedObject(st, kStageClosingKey) boolValue] || (!away && DMFitEnabled() && [gFitGroup containsObject:DMStageBundle(st) ?: @""])) continue;   // (leaving; this desktop's tiles: Fit's own)
        NSString *name = objc_getAssociatedObject(st, kStageLayoutNameKey);
        if (!away && !st.hidden && !DMStageMinimized(st)) {   // (on screen: moved there)
            CGRect w = DMSnapWindowOf(st);
            if (CGRectIsNull(w) || CGRectIsEmpty(w)) continue;
            CGRect t = name ? DMLayoutFrameWindow(name) : MSBDDockSideKeepOut(w, DMUsableArea(), MSBDDockKeepMove);   // (kept inside the new desktop, as a turn keeps windows inside: back at the bottom, above the Dock)
            if (!CGRectIsNull(t) && !CGRectEqualToRect(t, w)) DMTitleRecordFollowDesktopView(st, st.frame, DMSnapEngineFrameFor(st, t));
            if (!CGRectIsNull(t) && !CGRectEqualToRect(t, w)) { DMBehindDockPlacedByUs(st, @"the Dock moved or its room changed: out from under it"); DMSnapMoveEngineTo(st, t); }   // (as Stage Manager's, which takes the mark there: 1.8.7.5)
            continue;
        }
        if (!st.hidden) continue;   // (the engine's own minimized form, Aerial's round icon or Zetsu's pill, or on its way into the Dock: the engine brings it back)
        // (another desktop's, or minimized into the Dock: from where it comes back -- its kept place, for this shape -- to where it now goes)
        NSValue *was = objc_getAssociatedObject(st, kStageIntentKey), *forSize = objc_getAssociatedObject(st, kStageIntentSizeKey);
        CGRect from = was && (!forSize || CGSizeEqualToSize(forSize.CGSizeValue, scr)) ? was.CGRectValue : st.frame;
        CGRect w = DMSnapWindowOfFrame(st, from);
        if (CGRectIsNull(w) || CGRectIsEmpty(w)) continue;
        CGRect t = name ? DMLayoutFrameWindow(name) : MSBDDockSideKeepOut(w, DMUsableArea(), MSBDDockKeepMove);
        if (CGRectIsNull(t) || CGRectIsEmpty(t) || CGRectEqualToRect(t, w)) continue;
        CGRect f = DMSnapEngineFrameFor(st, t);
        DMTitleRecordFollowDesktopView(st, from, f);
        gStageFrameBypass = YES; DMSetStageFrameSafe(st, f); gStageFrameBypass = NO;
        DMSetStageIntent(st, f);
        placed++;
    }
    if (placed) { DM_FEATURE_MARK("dock-position-moved-hidden"); DMLog([NSString stringWithFormat:@"[dockside] %u window(s) not on screen (another desktop's, minimized) placed for the new desktop", placed]); }
    DMMSWDockMovedRecords();
}
// The Dock at its side changed its thickness (DMDockSideStripNow: its recents, Apple's App Library icon, a Handoff tile, a Dock setting of ours -- Icon Size,
// the apps it shows; taken once settled): the desktop follows it, and every window with it on every engine, as a Position change places them -- a window in a
// layout goes into the same layout of the new desktop (a Fill window wider or narrower), any other one is kept out of the Dock; the other desktops' and minimized
// ones too. The layouts are read against the Dock as it was. Both ways: thinner (17.5 F3: the desktop had kept 17.6 pt of the old Dock), thicker (A12Z F5: a
// Fill window 1.2 pt under it). 1.8.2.2.
MSBD_WINDOW_CORE_SHARED void DMDockSideThicknessChanged(double was, double now, int side) {
    if (DMDockSideNow([UIScreen mainScreen].bounds.size) != side) return;   // (turned or moved meanwhile: that change's own)
    gDMDockSideStripHeld = was;   // (the layouts as they were: read against the Dock before the change)
    gSMIPadDesktopScope++;   // (the iPad's Dock: its own stage's windows, 1.8.7)
    NSDictionary *layouts = DMSMEngine() ? DMSMLayoutsNow() : nil;
    gDMDockSideStripHeld = -1.0;
    NSDictionary<NSString *, NSValue *> *wasSMFrames = (DMSMEngine() && layouts.count && DMTitleRecordSMAny()) ? DMSMOpenWindowFrames() : nil;
    DMLayoutNoteHold(2.4);   // (the other engines' noted layouts stay the old desktop's until the windows are placed)
    DM_FEATURE_MARK("dock-side-thickness-follow");
    DMLog([NSString stringWithFormat:@"[dockside] the Dock's thickness changed: %.1f -> %.1f pt; the desktop follows it (%@), windows in a layout follow it %@", was, now, NSStringFromCGRect(DMUsableArea()), layouts]);
    if (DMSMEngine() && layouts.count) DMTitleRecordFollowDesktopSMLayouts(layouts, wasSMFrames, DMSMWorkingStage());
    if (DMSMEngine()) { if (layouts.count) DMSMApplyLayouts(layouts); }
    else if (DMFitEnabled()) DMApplyGroupSlots(nil);
    DMDockPositionMoved(layouts);
    gSMIPadDesktopScope--;
}
MSBD_WINDOW_CORE_SHARED void DMRememberStageFrame(UIView *stage) {
    if (!stage || [objc_getAssociatedObject(stage, kStageEnteringKey) boolValue] || DMStageMinimized(stage)) return;
    // (a window being closed has no place to keep: a move or layout finishing after the close began -- its app's exit forgets the place,
    //  AppExitForget -- would bring the frame back, as would a window growing to full screen; 1.4.2)
    if ([objc_getAssociatedObject(stage, kStageClosingKey) boolValue]) return;
    if (stage.frame.size.width < 150.0 || stage.frame.size.height < 150.0) return;
    CGRect own = stage.frame; own.origin.y -= DMAutoHideShiftOf(stage);   // (a window the auto-hiding status bar has moved down for a moment: its own place)
    NSValue *hold = objc_getAssociatedObject(stage, kA5EntranceTargetKey);
    if (hold) own = hold.CGRectValue;   // (just flown in from full screen: where it landed, not a fit-to-screen frame Aerial set in between)
    DMSetStageIntent(stage, own);
    NSString *bundleID = DMStageBundle(stage);
    if (bundleID.length) { if (!gLastWindowFrames) gLastWindowFrames = [NSMutableDictionary dictionary]; gLastWindowFrames[bundleID] = [NSValue valueWithCGRect:own]; }
}
// A window put back at its frame before the commit that would draw Aerial's change of it: no animation, laid out, and on Aerial 5 our corner mask
// set from the app holder in the same transaction (1.8.7.9). The mask was set only by the frame watcher, and its pass before a commit runs before
// the put-backs: with the watcher idle, the mask kept the size Aerial's fit-to-screen pass gave the holder while the window was put back, and the
// commit drew the app cut 52 x 32 pt along the right and bottom edges for one frame (KT's M1 recording, 18 Nov: a Finder open or close over a
// Fill window; KT's report of a window behind that briefly shrinks). Used by every put-back of Aerial's moves: DMEnforceStageFrame and the entrance
// hold (DMA5HoldEntranceFrame). Aerial 3.0, Zetsu, MilkyWay4 and Stage Manager have no such mask (DMA5MacGeometry NO).
static BOOL DMA5MaskOld(void) {   // (debug: /tmp/msb-a5-maskold, 1.8.7.8's order -- the mask only from the frame watcher -- for before/after rows)
#if DEBUG
    return DMTestFlag("/tmp/msb-a5-maskold");
#else
    return NO;
#endif
}
static void DMStagePutBack(UIView *stage, CGRect frame) {
    [UIView performWithoutAnimation:^{ stage.frame = frame; [stage layoutIfNeeded]; }];
    if (DMA5MacGeometry() && !DMA5MaskOld()) DMA5SyncHostMaskBy(stage, "the put-back");
}
static void DMEnforceStageFrame(UIView *stage, NSString *why) {
    NSValue *intent = objc_getAssociatedObject(stage, kStageIntentKey);
    if (!intent || [objc_getAssociatedObject(stage, kStageEnteringKey) boolValue] || [objc_getAssociatedObject(stage, kStageGestureKey) boolValue]) return;
    NSValue *forSize = objc_getAssociatedObject(stage, kStageIntentSizeKey);
    if (forSize && !CGSizeEqualToSize(forSize.CGSizeValue, [UIScreen mainScreen].bounds.size)) return;   // the screen has turned: this frame is for the other shape
    if ([objc_getAssociatedObject(stage, kStageClosingKey) boolValue] || DMStageMinimized(stage)) return;   // leaving (full screen) or hidden: nothing to keep
    CGRect want = intent.CGRectValue;
    CGFloat shift = DMAutoHideShiftOf(stage);   // (moved down by the auto-hiding status bar: compared and put back at its own place, the move kept)
    CGRect cur = stage.frame; cur.origin.y -= shift;
    if (fabs(cur.origin.x - want.origin.x) < 0.01 && fabs(cur.origin.y - want.origin.y) < 0.01 && fabs(cur.size.width - want.size.width) < 0.01 && fabs(cur.size.height - want.size.height) < 0.01) return;   // (float rounding only)
    DMLog([NSString stringWithFormat:@"[aerial] %@ moved %@ -> %@ by %@: put back", DMStageBundle(stage), NSStringFromCGRect(want), NSStringFromCGRect(cur), why]);
    CGRect vis = want; vis.origin.y += shift;
    gStageFrameBypass = YES;
    DMStagePutBack(stage, vis);
    gStageFrameBypass = NO;
    if (shift) DMAutoHideNoteFrame(stage);
}
// ---- the screen turns (portrait <-> landscape) ----
// Windows are laid out for one screen shape. When it changes: Fit to Window windows are tiled again for the new shape; every other window
// goes to where it was the last time the screen had that shape, or else to the same relative place and size; frames that no longer fit
// are pulled back inside the screen. Nothing changes which window is in front.
static CGSize gLaidOutScreen = {0, 0};
// A window's frame fitted into the usable area (an engine's frame and DMLayoutFrame(@"fill")): no bigger than it and inside it -- and since 1.7.0
// no smaller than a window may be (WindowMinSize.h, as Stage Manager's; it grows from its top-left corner, as NativeWindow.h's DMNativeClamp keeps
// our native windows' minSize): the frames this decides are a window brought back after a respring, a turn's scaled or remembered frame, the
// place a new window had last (Aerial 5.x, MilkyWay4), a window left shrunk. A frame saved smaller by an older build, or scaled below it by a turn
// (a 320 pt landscape window is 240 pt in portrait), comes back at the minimum.
static CGRect DMFitInto(CGRect f, CGRect usable) {
    CGSize m = DMEngineWindowMin();
    CGRect g = MSBDWindowMinFit(f, usable, m);
    if ((f.size.width < m.width - 0.5 || f.size.height < m.height - 0.5) && (g.size.width > f.size.width + 0.5 || g.size.height > f.size.height + 0.5)) {
        DM_FEATURE_MARK("window-min-size-fit");
        DMLog([NSString stringWithFormat:@"[minsize] a window's frame %@, smaller than a window may be, fitted into the desktop as %@", NSStringFromCGRect(f), NSStringFromCGRect(g)]);
    }
    return g;
}
static CGRect DMScaleFrame(CGRect f, CGSize from, CGSize to) {
    CGFloat sx = to.width / from.width, sy = to.height / from.height;
    CGRect w = DMA5WindowFromStage(f);   // (Aerial 5.0: the drawn window is what keeps its proportions, not the bigger stage)
    return DMA5StageFromWindow(CGRectMake(w.origin.x * sx, w.origin.y * sy, w.size.width * sx, w.size.height * sy));
}
// 1.7.4 item 5 (TurnPlace.h, the rule Stage Manager's windows have, DMSMWatchTurn): which layout each window of the desktop on screen is in -- Fill, a
// half, a quarter --, noted about once a second while the screen keeps its shape, so a turn puts it into the same layout of the new shape. Before,
// a turn scaled it (DMScaleFrame) or took its frame from the last time in that shape: a left half came back off its half by the menu bar's and the
// Dock's points, a window given another half meanwhile went back to the old one. The window as placed: its own place (the auto-hiding bar's shift
// left out), not while a hand moves it, while it flies in or out, or while it is not shown (minimized, on another desktop: it keeps what it had).
// Held for a moment after every shape change (gLayoutNoteHold): the records are the old shape's until the turn has placed the windows.
static CFTimeInterval gLayoutNoteHold = 0;
MSBD_WINDOW_CORE_SHARED void DMLayoutNoteHold(CFTimeInterval seconds) { gLayoutNoteHold = MAX(gLayoutNoteHold, CACurrentMediaTime() + seconds); }
static BOOL DMLayoutNotesHeld(void) { return CACurrentMediaTime() < gLayoutNoteHold; }
static void DMNoteWindowLayouts(void) {
    if (DMLayoutNotesHeld() || gMSWSwitching || DMSwitcherVisible()) return;
    NSArray<UIView *> *stages = DMAerialStages();
    if (!stages.count) return;
    CGRect u = DMUsableArea(); CGSize scr = [UIScreen mainScreen].bounds.size;   // (one measurement for the nine: DMLayoutFrame measures again each time)
    // (asked again after that measurement: it may itself have seen a side Dock change its thickness, and then the notes are held -- DMDockSideStripNow. Noted
    //  against u, the new desktop, before the windows were placed, a Fill window was in no layout and did not follow, 17.5 F3 again; code review 1.8.2.2, 1)
    if (DMLayoutNotesHeld()) return;
    CGRect t[kMSBDTurnLayoutCount];
    for (int i = 0; i < kMSBDTurnLayoutCount; i++) t[i] = DMA5StageFromWindow(DMWindowSlotInArea(@(kMSBDTurnLayouts[i]), u, scr));   // (= DMLayoutFrame)
    for (UIView *st in stages) {
        if (st.hidden || DMStageMinimized(st) || [objc_getAssociatedObject(st, kStageGestureKey) boolValue] || [objc_getAssociatedObject(st, kStageEnteringKey) boolValue]
            || [objc_getAssociatedObject(st, kStageClosingKey) boolValue] || !DMStageBundle(st).length) continue;
        CGRect f = st.frame; f.origin.y -= DMAutoHideShiftOf(st);
        int i = MSBDTurnLayoutIndex(f, t, kMSBDTurnLayoutCount, kMSBDTurnLayoutTolerance);
        NSValue *tp = objc_getAssociatedObject(st, &kStageTurnPlacedKey);   // (put back by a turn where it was in this shape: in no layout while it stays there, 1.7.5 item 14)
        if (tp) { bool keep = false; i = MSBDTurnNoteIndex(f, i, tp.CGRectValue, kMSBDTurnPlacedTolerance, &keep); if (!keep) objc_setAssociatedObject(st, &kStageTurnPlacedKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        objc_setAssociatedObject(st, kStageLayoutNameKey, i >= 0 ? @(kMSBDTurnLayouts[i]) : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}
// Requirement: when a window of a Fit to Window tiling is closed, the others should grow into the space, like the layout was made for them alone. Watched
// from the 0.2 s tick against the group as it was on the previous tick (the app's exit no longer takes it out of the group, see _didExitWithContext:),
// and a window taken out by being dragged or given a layout by hand still has its
// stage, so it is not mistaken for a close. Minimizing is not a close: a minimized window keeps its place and the others don't move.
// Two or more left: they are tiled again for their number (halves, a half and two quarters), each keeping its place -- it grows into the space
// that opened, the window next to it as on a Mac (FitPlan.h, the one rule of every engine). One left: it fills the usable area.
// Keyboard Phase (iPad 2, Aerial 5.0): the tiling can end up with slots that overlap -- seen: 4 windows with Settings = "left" (a half) and Safari =
// "topleft" (a quarter) after Settings came back from full screen with the green light while Safari opened, and the state was saved and restored
// like that after a respring (Safari hidden under Settings; fitcheck said ok because each window was exactly in its own slot). When two slots of the
// group overlap for 2 ticks, the group gets the standard slots for its size again, in the windows' order on the screen (left first, then top).
static void DMFitRepairOverlappingSlots(void) {
    static int badTicks = 0;
    if (gFitGroup.count < 2 || gFitSlots.count != gFitGroup.count || !DMFitEnabled()) { badTicks = 0; return; }   // (the cheap checks first)
    BOOL bad = NO;
    NSArray *g = [gFitGroup copy];
    // (perf: the answer depends only on the slot names and the usable area, so it is worked out again only when the slots or the screen change,
    // and at least once a second; the "2 bad ticks in a row" rule below is unchanged)
    static NSDictionary *lastSlots = nil; static CGSize lastScreen; static CFTimeInterval lastAt = 0; static BOOL lastBad = NO, lastNull = NO;
    CFTimeInterval now = CACurrentMediaTime(); CGSize screen = [UIScreen mainScreen].bounds.size;
    if ([lastSlots isEqualToDictionary:gFitSlots] && CGSizeEqualToSize(screen, lastScreen) && now - lastAt < 1.0) {
        if (lastNull) { badTicks = 0; return; }
        bad = lastBad;
    } else {
        BOOL null = NO;
        NSMutableArray<NSValue *> *frames = [NSMutableArray arrayWithCapacity:g.count];   // (each slot frame once, not once per pair)
        // (the slots as cut, not as the tiles are given: a tile too small for a window grows over its neighbour on purpose -- DMWindowSlotInArea,
        //  a shorter desktop than our iPads', a big Dock -- and taken for a wrong slot here, the same slots were laid out again every 0.4 s)
        CGRect u = DMUsableArea();
        for (NSString *b in g) { CGRect f = gFitSlots[b] ? DMLayoutFrameInArea(gFitSlots[b], u, screen) : CGRectNull; if (CGRectIsNull(f)) { null = YES; break; } [frames addObject:[NSValue valueWithCGRect:f]]; }
        for (NSUInteger i = 0; !null && i < g.count && !bad; i++) for (NSUInteger j = i + 1; j < g.count && !bad; j++) {
            CGRect a = frames[i].CGRectValue, b = frames[j].CGRectValue;
            CGRect x = CGRectIntersection(a, b);
            if (!CGRectIsNull(x) && x.size.width * x.size.height > 0.1 * MIN(a.size.width * a.size.height, b.size.width * b.size.height)) bad = YES;
        }
        lastSlots = [gFitSlots copy]; lastScreen = screen; lastAt = now; lastBad = bad; lastNull = null;
        if (null) { badTicks = 0; return; }
    }
    if (!bad) { badTicks = 0; return; }
    if (++badTicks < 2) return;
    badTicks = 0;
    BOOL (^before)(CGRect, CGRect) = ^BOOL(CGRect a, CGRect b) { return fabs(a.origin.x - b.origin.x) > 16.0 ? a.origin.x < b.origin.x : a.origin.y < b.origin.y; };
    NSArray *members = [g sortedArrayUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
        CGRect fa = DMStageForBundle(a).frame, fb = DMStageForBundle(b).frame;
        return before(fa, fb) ? NSOrderedAscending : (before(fb, fa) ? NSOrderedDescending : NSOrderedSame);
    }];
    NSArray *names = DMDefaultSlotNames(g.count);
    NSArray *slots = [[names subarrayWithRange:NSMakeRange(0, MIN(names.count, g.count))] sortedArrayUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
        CGRect fa = DMLayoutFrame(a), fb = DMLayoutFrame(b);
        return before(fa, fb) ? NSOrderedAscending : (before(fb, fa) ? NSOrderedDescending : NSOrderedSame);
    }];
    NSDictionary *old = [gFitSlots copy];
    gFitSlots = [NSMutableDictionary dictionary];
    for (NSUInteger i = 0; i < members.count && i < slots.count; i++) gFitSlots[members[i]] = slots[i];
    DMLog([NSString stringWithFormat:@"[fit] overlapping tiles %@ repaired: %@", old, gFitSlots]);
    gMoveKeepsOrder = YES;
    DMApplyGroupSlots(nil);
    gMoveKeepsOrder = NO;
}
BOOL gFitClosureCheckDue = NO;   // set where a window is marked as closing (and when an app exits): the next tick checks for closed tiles
static NSArray<NSString *> *gFitWatchPrevious = nil;   // (the group as the closure check last saw it)
// The group has just been changed on purpose, not by a window closing (Mac Switcher: a window dragged onto another desktop -- its tiles closed up
// already): the closure check takes the group as it is now, so it does not count the window that left as closed and tile the rest again.
static void DMFitWatchSync(void) { gFitWatchPrevious = gFitGroup ? [gFitGroup copy] : @[]; }
void DMFitWatchSyncExtern(void) { DMFitWatchSync(); }
static void DMWatchFitClosures(void) {
    DM_PERF("fitrepair", DMFitRepairOverlappingSlots());
    for (NSString *b in [gFreeWindows allObjects]) if (!DMStageForBundle(b)) { [gFreeWindows removeObject:b]; DMLog([NSString stringWithFormat:@"[fit] %@ (No Fit) closed: tiled again next time", b]); }
    NSArray<NSString *> *now = gFitGroup ? [gFitGroup copy] : @[];
    NSArray<NSString *> *before = gFitWatchPrevious;
    gFitWatchPrevious = now;
    if (!before.count || !DMFitEnabled()) return;
    // (perf: the per-tile check runs when something happened -- the stage list changed (a window came or went, by us or the engine), the group
    // changed, a window was marked as closing or an app exited, or a tile was held for SofaScore's relaunch last time -- and at least once a
    // second as a safety net; otherwise nothing can have closed. Before, it ran on every 0.2 s tick.)
    static NSArray *lastStages = nil; static CFTimeInterval lastFull = 0; static BOOL heldForSofa = NO;
    NSArray *stagesNow = DMAerialStages();
    CFTimeInterval t = CACurrentMediaTime();
    BOOL due = gFitClosureCheckDue || heldForSofa || t - lastFull >= 1.0 || ![before isEqualToArray:now] || !lastStages || ![lastStages isEqualToArray:stagesNow];
    lastStages = [stagesNow copy];
    if (!due) return;
    gFitClosureCheckDue = NO; lastFull = t; heldForSofa = NO;
    {   // A window going full screen (green) has not closed: it leaves the group and the others keep their tiles, as with the Stage Manager engine; it
        // takes its tile back when it returns (DMRememberFitForFullScreen / DMFitRejoinAfterFullScreen). Taken for a close, the window left was
        // tiled again to fill the screen -- behind the app going full screen, and over it until the window layer went behind the apps, a flash of
        // the wrong app (frame by frame, iPad 2, Aerial 5.0 / 5.1, 24 Oct 2026).
        // (1.8.7.5, audit L28 of 1.8.7.2: Zetsu's and MilkyWay4's green close the window itself, so no stage is left to carry that mark: the tile was
        //  taken for a closed one, and the window left slid to Fill -- mostly under the green's cover -- and back when the app returned. One rule for
        //  every engine: the app the green named (DMRememberFitForFullScreen, every engine's green on a tiled window) whose window is gone or closing has
        //  gone full screen too -- once per green, so a later real close of its window still closes its tile up. The record goes when the app is
        //  back as a window, is placed from the Window menu, or quits while full screen (which closes its tile up then: DMFitFullScreenAppGone).)
        BOOL leftForFull = NO;
        for (NSString *b in before) {
            UIView *st = DMStageForBundle(b);
            BOOL named = !gFSFitLeft && [b isEqualToString:gFSFitBundle];
            BOOL going = st && [objc_getAssociatedObject(st, kStageGoingFullKey) boolValue];
            if (!going && named && (!st || [objc_getAssociatedObject(st, kStageClosingKey) boolValue])) going = YES;
            if (going && [gFitGroup containsObject:b]) {
                if (named) gFSFitLeft = YES;
                DMFitGroupForget(b); leftForFull = YES;
                DM_FEATURE_MARK("fit-full-screen-keeps-tiles");
                DMLog([NSString stringWithFormat:@"[fit] %@ goes full screen: the other %lu window(s) keep their tiles", b, (unsigned long)gFitGroup.count]);
            }
        }
        if (leftForFull) { gFitWatchPrevious = gFitGroup ? [gFitGroup copy] : @[]; return; }
    }
    NSMutableArray<NSString *> *closed = [NSMutableArray array];
    extern BOOL DMSofaRelaunchKeepsFrame(NSString *bundleID);
    for (NSString *b in before) {
        UIView *st = DMStageForBundle(b);
        if (DMSofaRelaunchKeepsFrame(b)) { heldForSofa = YES; continue; }   // SofaScore's quick relaunch is not a close: it keeps its tile and the others stay put
        extern BOOL DMA5ReopenKeepsFrame(NSString *bundleID);
        if (DMA5ReopenKeepsFrame(b)) { heldForSofa = YES; continue; }   // (an empty window opened again in place: not a close either, DMA5WatchSceneHost)
        if (!st || [objc_getAssociatedObject(st, kStageClosingKey) boolValue]) [closed addObject:b];
    }
    if (!closed.count) return;
    for (NSString *b in closed) DMFitGroupForget(b);
    NSMutableArray<NSString *> *stay = [NSMutableArray array];
    for (NSString *b in before) if (![closed containsObject:b] && [gFitGroup containsObject:b]) [stay addObject:b];
    // (the windows on screen close the tile up, and the minimized ones keep theirs in the plan for their return, as our Stage Manager engine's close-up
    //  keeps them, DMSMFitForgetClosed -- with no window on screen among themselves (1.8.8 H2, KT's decision A, 19 Nov; before, they kept the old
    //  tiles, the closed one's empty), with two or more on screen too (the H2-H5 review, finding 2: four tiles, Clock minimized, Notes quits, and
    //  Clock's tile went). With one on screen it fills alone (O1): DMFitLeftAtCloseUp)
    NSMutableArray<NSString *> *left = DMFitLeftAtCloseUp(stay);
    if (!left.count) { gFitWatchPrevious = gFitGroup ? [gFitGroup copy] : @[]; return; }
    gFitGroup = left;
    DMAssignTilesKeepingPlaces(nil);
    DMLog([NSString stringWithFormat:@"[fit] %@ closed: %lu window(s) left, re-tiled to fill the space, each keeping its place: %@", [closed componentsJoinedByString:@", "], (unsigned long)left.count, DMTilesText(gFitGroup, gFitSlots)]);
    gMoveKeepsOrder = YES;
    DMApplyGroupSlots(nil);
    gMoveKeepsOrder = NO;
    gFitWatchPrevious = [gFitGroup copy];
}
// A window still flying in from full screen (kStageEnteringKey) when the screen turns is left to land, then placed for the new shape (layering audit
// F6: the turn's move interrupted the fly-in, which showed as a jump). Its landing frame belongs to the old shape, so it is scaled from there (or
// its Fit tile is used); the frame it remembered on landing is corrected by the move itself (DMAerialMoveStage remembers the new one).
static void DMRelayoutStageWhenLanded(UIView *stage, CGSize oldSize, CGSize newSize, int attempt) {
    if (!stage || !stage.window || !CGSizeEqualToSize([UIScreen mainScreen].bounds.size, newSize)) return;   // (gone, or turned again: that turn handles it)
    if ([objc_getAssociatedObject(stage, kStageEnteringKey) boolValue] && attempt < 20) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMRelayoutStageWhenLanded(stage, oldSize, newSize, attempt + 1); });
        return;
    }
    if (stage.hidden || DMStageMinimized(stage) || [objc_getAssociatedObject(stage, kStageClosingKey) boolValue]) return;
    NSString *b = DMStageBundle(stage);
    CGRect usable = DMLayoutFrame(@"fill");
    if (!b.length || CGRectIsNull(usable)) return;
    CGRect f;
    if ([gFitGroup containsObject:b]) f = DMSlotFrame(b);
    else {   // (layering audit #8: the frame it had in this orientation before, as the normal turn uses; else the landing frame scaled with ONE factor
             //  around its centre -- scaling each axis on its own stretched a landscape frame to 455 x 1093 in portrait on the M1)
        usable = DMBehindDockTurnArea(b, usable);   // (a window the user left behind the Dock: down to the screen's bottom, as the turn keeps it -- 1.8.7.5)
        NSValue *saved = [objc_getAssociatedObject(stage, kStageByOrientKey) objectForKey:DMOrientKey()];
        if (saved) f = DMFitInto(saved.CGRectValue, usable);
        else {
            CGRect from = DMA5WindowFromStage(stage.frame);   // (Aerial 5.0: the drawn window keeps its proportions, as in DMScaleFrame)
            CGFloat sx = oldSize.width > 0 ? newSize.width / oldSize.width : 1.0, sy = oldSize.height > 0 ? newSize.height / oldSize.height : 1.0, k = MIN(sx, sy);
            CGSize size = CGSizeMake(from.size.width * k, from.size.height * k);
            CGPoint centre = CGPointMake(CGRectGetMidX(from) * sx, CGRectGetMidY(from) * sy);
            f = DMFitInto(DMA5StageFromWindow(CGRectMake(centre.x - size.width / 2.0, centre.y - size.height / 2.0, size.width, size.height)), usable);
        }
    }
    if (CGRectIsNull(f)) return;
    DMLog([NSString stringWithFormat:@"[orient] %@ landed after the turn: placed for the new shape at %@", b, NSStringFromCGRect(f)]);
    gMoveKeepsOrder = YES; DMAerialMoveStage(stage, f, nil); gMoveKeepsOrder = NO;
}
static void DMRelayoutForOrientation(CGSize oldSize, CGSize newSize) {
    if (!CGSizeEqualToSize([UIScreen mainScreen].bounds.size, newSize)) return;   // it turned again meanwhile: the next change handles it
    DMLayoutNoteHold(2.0);   // (the layouts noted are the old shape's until the windows below have landed and the Dock has settled)
    NSString *newKey = DMOrientKey();
    CGRect usable = DMLayoutFrame(@"fill");
    if (CGRectIsNull(usable)) return;
    DMLog([NSString stringWithFormat:@"[orient] screen %@ -> %@ (%@): arranging %lu windows", NSStringFromCGSize(oldSize), NSStringFromCGSize(newSize), newKey, (unsigned long)DMAerialStages().count]);
    for (UIView *s in [DMAerialStages() copy]) MSBDGenieCut(s);   // (on its way in or out as the iPad turned: there at once -- it is bent toward a Dock that has moved)
    gDMTouchWatchArm = 2; gDMTouchWatchWhy = @"a turn";   // (debug touchwatch: two corner "touches" were seen right after turns)
    NSMutableSet<NSString *> *done = [NSMutableSet set];
    NSMutableDictionary<NSString *, NSValue *> *targets = [NSMutableDictionary dictionary];   // where each shown window was put (checked again below)
    gMoveKeepsOrder = YES;
    // Fit to Window: tiled again for the new shape. A minimized window keeps its tile (FitPlan.h MSBDFitTileStaysAtTurn, the rule of every engine:
    // minimizing is not closing) -- it is placed in it for the new shape while hidden, below, and comes back there. Before 1.8.0 the turn took it out
    // of the tiles, the others closed up and it came back as a regular window over them; our Stage Manager engine kept its tile.
    BOOL asBuilt = DMTestFlag("/tmp/msb-turnmin-asbuilt");   // (debug: as before 1.8.0, a minimized window leaves the tiles at a turn)
    for (NSString *b in [gFitGroup copy]) {
        UIView *s = DMStageForBundle(b);
        if (asBuilt ? !DMStageTakesPartInFit(s) : !MSBDFitTileStaysAtTurn(s != nil, s && [objc_getAssociatedObject(s, kStageClosingKey) boolValue], [gFreeWindows containsObject:b], s && !s.hidden && !DMStageMinimized(s), s && DMStageMinimized(s)))
            [gFitGroup removeObject:b];
    }
    BOOL tiled = gFitGroup.count >= 2;
    if (tiled && gFitSlots.count != gFitGroup.count) {
        // A window left the group (minimized or closed) since the last tiling: the others are tiled again, each keeping its place (left stays left,
        // top stays top: FitPlan.h, the rule of every engine's close-up). Before, the default "newest first" order was used, which swapped Notes and
        // Settings after Clock was minimized and the iPad turned (iPad 2, raw captures); then their order on the screen, with the default tiles only.
        DMAssignTilesKeepingPlaces(nil);
        DMLog([NSString stringWithFormat:@"[orient] Fit to Window: %lu windows tiled again, each keeping its place: %@", (unsigned long)gFitGroup.count, DMTilesText(gFitGroup, gFitSlots)]);
    }
    if (tiled) for (NSUInteger i = 0; i < gFitGroup.count; i++) {
        UIView *s = DMStageForBundle(gFitGroup[i]);
        if (!s) continue;
        [done addObject:gFitGroup[i]];
        if ([objc_getAssociatedObject(s, kStageEnteringKey) boolValue]) { DMRelayoutStageWhenLanded(s, oldSize, newSize, 0); continue; }   // (flying in: placed once landed)
        CGRect f = DMSlotFrame(gFitGroup[i]);
        if (CGRectIsNull(f)) continue;
        if (s.hidden || DMStageMinimized(s)) { gStageFrameBypass = YES; s.frame = f; gStageFrameBypass = NO; DMSetStageIntent(s, f); }
        else { DMAerialMoveStage(s, f, nil); targets[gFitGroup[i]] = [NSValue valueWithCGRect:f]; }
    }
    // The Dock is still settling into the new shape while this runs, so the tiles' bottom edge (measured from the Dock's top) can be off by a few
    // points (iPad 2, Zetsu: 903.9 instead of 898.9 tall after turning back to portrait). Once it has settled the tiles are checked again.
    if (tiled) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (!CGSizeEqualToSize([UIScreen mainScreen].bounds.size, newSize)) return;
        gMoveKeepsOrder = YES;
        for (NSString *b in [gFitGroup copy]) {
            UIView *st = DMStageForBundle(b); CGRect f = DMSlotFrame(b), cur = st.frame;
            if (!st || CGRectIsNull(f) || st.hidden || DMStageMinimized(st) || [objc_getAssociatedObject(st, kStageGestureKey) boolValue]) continue;
            if (fabs(f.origin.x - cur.origin.x) <= 1.0 && fabs(f.origin.y - cur.origin.y) <= 1.0 && fabs(f.size.width - cur.size.width) <= 1.0 && fabs(f.size.height - cur.size.height) <= 1.0) continue;
            DMLog([NSString stringWithFormat:@"[orient] %@: its tile after the Dock settled is %@ (was %@): moved", b, NSStringFromCGRect(f), NSStringFromCGRect(cur)]);
            DMAerialMoveStage(st, f, nil);
        }
        gMoveKeepsOrder = NO;
    });
    // every other window
    NSMutableArray<NSString *> *laidOut = [NSMutableArray array], *behind = [NSMutableArray array];
    for (UIView *s in DMAerialStages()) {
        NSString *b = DMStageBundle(s);
        if (!b.length || [done containsObject:b]) continue;
        if ([objc_getAssociatedObject(s, kStageClosingKey) boolValue]) continue;   // (going full screen or closing: it is leaving, a move now only jumps it)
        if ([objc_getAssociatedObject(s, kStageEnteringKey) boolValue]) { DMRelayoutStageWhenLanded(s, oldSize, newSize, 0); continue; }   // (flying in: placed once landed)
        NSValue *saved = [objc_getAssociatedObject(s, kStageByOrientKey) objectForKey:newKey];
        NSValue *was = objc_getAssociatedObject(s, kStageIntentKey);
        CGRect from = was ? was.CGRectValue : s.frame;
        NSValue *fromSize = objc_getAssociatedObject(s, kStageIntentSizeKey);
        CGSize fromScreen = fromSize ? fromSize.CGSizeValue : oldSize;
        // (1.7.4 item 5, TurnPlace.h: its layout of the new shape first -- Fill, a half, a quarter, as noted before the turn --, then where it was in
        //  this shape, then in proportion; a layout's frame is the desktop's already, the others are fitted into it)
        NSString *lay = objc_getAssociatedObject(s, kStageLayoutNameKey);
        int why = MSBDTurnNone;
        CGRect f = MSBDTurnPlaceFor(lay.length ? DMLayoutFrame(lay) : CGRectNull, saved ? saved.CGRectValue : CGRectNull, DMScaleFrame(from, fromScreen, newSize), &why);
        // (a window the user left behind the Dock -- gBehindDock, recorded at the drag's end -- is kept inside the screen down to its bottom edge, any other
        //  above the Dock, as Stage Manager's turn keeps them: kept above it, a window put back where it was in this shape came back lifted out from under
        //  the Dock, 1.8.7.5 engine parity. Put back into a layout, it is no longer behind the Dock: a layout is above it)
        if (why != MSBDTurnLayout) { BOOL marked = DMBehindDockHas(b); f = DMFitInto(f, DMBehindDockTurnArea(b, usable)); if (marked) [behind addObject:[NSString stringWithFormat:@"%@ %@", b, NSStringFromCGRect(f)]]; }
        else { [laidOut addObject:[NSString stringWithFormat:@"%@ %@", b, lay]]; DM_FEATURE_MARK("turn-layout-again"); DMBehindDockSet(b, NO, @"a turn put it back into its layout"); }
        if (s.hidden || DMStageMinimized(s)) { gStageFrameBypass = YES; s.frame = f; gStageFrameBypass = NO; DMSetStageIntent(s, f); }
        else { DMAerialMoveStage(s, f, nil); targets[b] = [NSValue valueWithCGRect:f]; }
        objc_setAssociatedObject(s, &kStageTurnPlacedKey, why == MSBDTurnRemembered ? [NSValue valueWithCGRect:f] : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (1.7.5 item 14)
    }
    gMoveKeepsOrder = NO;
    if (laidOut.count) DMLog([NSString stringWithFormat:@"[orient] back in their layouts for the new shape: %@", [laidOut componentsJoinedByString:@", "]]);
    if (behind.count) { DM_FEATURE_MARK("turn-behind-dock-kept"); DMLog([NSString stringWithFormat:@"[orient] behind the Dock as the user left them (down to the screen's bottom): %@", [behind componentsJoinedByString:@", "]]); }
    // Aerial 3.0 (M1, iOS 15, full-screen app in front) keeps a frame per orientation of its own: right after our arrangement its layout pass put every
    // window back to that remembered frame -- once squeezed (its _adjustStageToFitScreenIfNeeded shrinks a portrait-tall window to fit a landscape
    // screen, keeping the shape: 293 x 794, centred, all windows on top of each other), squeezed again in that orientation until it learns our frame
    // (it does after one correction). Checked 0.2 s and 0.7 s later: a window that is not where we put it is put there again (no back-and-forth).
    if (targets.count && DMActiveEngine() == DMEngineAerial) for (NSNumber *delay in @[@0.2, @0.7]) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (!CGSizeEqualToSize([UIScreen mainScreen].bounds.size, newSize)) return;
        for (NSString *b in targets) {
            UIView *s = DMStageForBundle(b);
            CGRect want = targets[b].CGRectValue, now = s.frame;
            if (!s || s.hidden || DMStageMinimized(s)) continue;
            if (fabs(now.origin.x - want.origin.x) < 4 && fabs(now.origin.y - want.origin.y) < 4 && fabs(now.size.width - want.size.width) < 4 && fabs(now.size.height - want.size.height) < 4) continue;
            DMLog([NSString stringWithFormat:@"[orient] %@ was moved to %@ after our arrangement (Aerial's remembered frame for this orientation): put back to %@", b, NSStringFromCGRect(now), NSStringFromCGRect(want)]);
            gMoveKeepsOrder = YES; DMAerialMoveStage(s, want, nil); gMoveKeepsOrder = NO;
        }
    });
    for (NSString *b in [gLastWindowFrames allKeys]) {   // the places remembered for the green button (one left behind the Dock: down to the screen's bottom, 1.8.7.5)
        CGRect f = gLastWindowFrames[b].CGRectValue;
        gLastWindowFrames[b] = [NSValue valueWithCGRect:DMFitInto(DMScaleFrame(f, oldSize, newSize), DMBehindDockTurnArea(b, usable))];
    }
    // the saved window state follows the turn (it kept the old shape's frames: after a respring in the other shape the tiles came back scaled)
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSaveWindowState(); });
}
// Is a hardware keyboard (Magic Keyboard, Smart Keyboard, Bluetooth or wired) attached right now? This is the same flag UIKit itself uses to decide
// between the on-screen keyboard and the shortcut bar / pill. Without one, nothing in this tweak may touch the keyboard or its pill.
static BOOL gPretendNoHardwareKeyboard = NO;   // debug (trigger hwkb_0 / hwkb_1): SpringBoard behaves as if the hardware keyboard were gone
MSBD_WINDOW_CORE_SHARED BOOL DMHardwareKeyboardAttached(void) {
    if (gPretendNoHardwareKeyboard) return NO;
    static BOOL (*attached)(void) = NULL; static dispatch_once_t once;
    dispatch_once(&once, ^{
        void *gs = dlopen("/System/Library/PrivateFrameworks/GraphicsServices.framework/GraphicsServices", RTLD_LAZY);
        if (gs) attached = (BOOL (*)(void))dlsym(gs, "GSEventIsHardwareKeyboardAttached");
    });
    return attached ? attached() : YES;   // if the flag cannot be read, behave as before
}
// ---- windows survive a respring -------------------------------------------------------------------------------------------------------------
// The state of the windows (which apps, where, in which order, minimized or not, and the Fit to Window tiles) is written to a file whenever it changes.
// After a respring the apps are opened as windows again, back to front, each at the place it was at. Nothing is saved until that has finished (an
// empty screen at start would overwrite the state that is about to be restored).
static BOOL gRestoringWindows = NO, gWindowSaveOn = NO;
BOOL gRestoringWindowsFlag(void) { return gRestoringWindows; }
BOOL gWindowSaveOnFlag(void) { return gWindowSaveOn; }
static NSDictionary *gLastWindowState = nil;
static NSString *DMWindowStatePath(void) { return [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Preferences/com.besiktasliseba.macstatusbar.windows.plist"]; }
// (perf step 7: the file is written off the main thread, in order; each dictionary written is immutable. One writer for DMSaveWindowState and App
//  Window Sizes' forget, DMForgetSavedLastFrame, so their writes stay in order)
static dispatch_queue_t DMWindowStateWriter(void) {
    static dispatch_queue_t writer; static dispatch_once_t once;
    dispatch_once(&once, ^{ writer = dispatch_queue_create("MSBWindowStateWriter", DISPATCH_QUEUE_SERIAL); });
    return writer;
}
static void DMSaveWindowState(void) {
    if (!gWindowSaveOn || gRestoringWindows || DMActiveEngine() == DMEngineNone || !DMWindowSaveNeeded()) return;   // (every desktop's windows: DMWindowSaveNeeded)
    // Nothing is saved while the iPad is locked or its screen is off: Aerial 5.0 turns every window into its round 56 pt icon for the lock (we
    // count that as minimized), so a respring during a lock brought all windows back minimized (iPad 2 cross-test). The state from before the
    // lock stays in the file.
    if (!DMScreenOnAndUnlocked()) return;
    // (perf step 7: a cheap signature of what is saved -- stages, frames, minimized flags, the layouts noted, the Fit group and slots, the screen -- and
    // the full pass only when it changed, or at least every 2 s)
    {
        static NSUInteger lastSig = 0; static CFTimeInterval lastFull = 0;
        CFTimeInterval now = CACurrentMediaTime();
        CGSize sc = [UIScreen mainScreen].bounds.size;
        NSUInteger h = gFitGroup.count * 31 + gFitSlots.count * 7 + (NSUInteger)(sc.width * 3 + sc.height);
        for (NSString *b in gFitGroup) h = h * 131 + b.hash + [gFitSlots[b] hash];
        for (UIView *st in DMAerialStagesAll())   /* (windows on other desktops too) */ {
            CGRect f = st.frame;
            h = h * 131 + (NSUInteger)(f.origin.x * 7 + f.origin.y * 13 + f.size.width * 17 + f.size.height * 19) + (DMStageMinimized(st) ? 1 : 0) + (NSUInteger)(__bridge void *)st
                + (NSUInteger)(DMAutoHideShiftOf(st) * 5) + [objc_getAssociatedObject(st, kStageIntentKey) hash] + [objc_getAssociatedObject(st, kStageLayoutNameKey) hash];
        }
        if (h == lastSig && now - lastFull < 2.0) return;
        lastSig = h; lastFull = now;
    }
    NSMutableArray *wins = [NSMutableArray array];
    for (UIView *st in DMAerialStagesAll())   /* (windows on other desktops too) */ {   // back to front
        NSString *b = DMStageBundle(st);
        if (!b.length) continue;
        BOOL minimized = DMStageMinimized(st);
        NSValue *intent = objc_getAssociatedObject(st, kStageIntentKey);
        CGRect f = (minimized && intent) ? intent.CGRectValue : st.frame;
        if (!(minimized && intent)) f.origin.y -= DMAutoHideShiftOf(st);   // (a window the status bar has moved down for a moment is saved at its own place)
        if (intent && (f.size.width < 150.0 || f.size.height < 150.0)) f = intent.CGRectValue;   // never save a chip-sized frame (Aerial 5.0's round icon)
        if (f.size.width < 150.0 || f.size.height < 150.0) {   // still chip-sized (no remembered frame): keep the frame saved last time, if any
            CGRect old = CGRectNull;
            for (NSDictionary *w in gLastWindowState[@"windows"]) if ([w[@"bundle"] isEqual:b]) old = CGRectFromString(w[@"frame"]);
            if (CGRectIsNull(old) || old.size.width < 150.0 || old.size.height < 150.0) return;   // nothing good to save: leave the file as it is
            f = old;
        }
        NSString *lay = DMStageLayoutNote(st);   // (the layout it is in, 1.8.2.1: back with it after a respring, one on another desktop or minimized too)
        NSDictionary *one = lay ? @{@"bundle": b, @"frame": NSStringFromCGRect(f), @"minimized": @(minimized), @"layout": lay} : @{@"bundle": b, @"frame": NSStringFromCGRect(f), @"minimized": @(minimized)};
        NSDictionary *strip = minimized ? DMRStripSavedEntry(st) : nil;   // (the Recent Windows Strip's order, kept across a respring: stripAt, stripWhy)
        if (strip.count) { NSMutableDictionary *m = [one mutableCopy]; [m addEntriesFromDictionary:strip]; one = [m copy]; }
        [wins addObject:one];
    }
    NSMutableDictionary *saving = [@{@"windows": wins, @"screen": NSStringFromCGSize([UIScreen mainScreen].bounds.size),
                                     @"fitGroup": gFitGroup ? [gFitGroup copy] : @[], @"fitSlots": gFitSlots ? [gFitSlots copy] : @{}} mutableCopy];
    if (DMMenuBarKnownHeight() > 0) saving[@"bar"] = @(DMMenuBarKnownHeight());   // (the bar they were placed under: a restore under a bar of another size re-fits them, Menu Bar Size 1.7.3)
    { int room = DMDockRoomSaved(); if (room >= 0) saving[@"dockAutoHide"] = @(room); }   // (the Dock's room they are placed for: a start with another answer places them for it, F2)
    // (which kind of frame they are, 1.7.4 item 14 -- TurnPlace.h: Aerial 5.x's stages with its margins, or the windows themselves; another engine's
    //  restore turns them into its own, DMSavedFrameForThisEngine)
    if (DMA5MacGeometry()) { saving[@"frameKind"] = @"a5stage"; saving[@"a5margins"] = NSStringFromUIEdgeInsets(gA5Insets); }
    else saving[@"frameKind"] = @"window";
    {   // (1.7.4 item 11: where the window was of each app that is not in a window now -- full screen: its green brings the window back there,
        //  gLastWindowFrames -- kept across a respring with the windows, DMRestoreLastFrames; it came back in the middle after one)
        NSMutableSet<NSString *> *inWindow = [NSMutableSet set];
        for (NSDictionary *w in wins) [inWindow addObject:w[@"bundle"]];
        NSMutableDictionary *places = [NSMutableDictionary dictionary];
        for (NSString *b in gLastWindowFrames) if (![inWindow containsObject:b]) places[b] = NSStringFromCGRect(gLastWindowFrames[b].CGRectValue);
        if (places.count) saving[@"lastFrames"] = places;
    }
    NSDictionary *state = [saving copy];
    if ([state isEqualToDictionary:gLastWindowState]) return;
    gLastWindowState = state;
    MSBDStateWrite(DMWindowStateWriter(), state, DMWindowStatePath(), ^BOOL{ return gLastWindowState == state; });
}
// App Window Sizes' code that runs from DMLoadPrefs (the read and the forget on change, both engines' stores), each with a range of its own in the
// release crash map, under the piece's sym rule (noinline). Inlined into DMLoadPrefs, a crash in it was taken for the section DMLoadPrefs sits in
// (the Today View's, clockOpensToday, in this tree's release map), and the crash guard would have turned Clock Opens Today View off instead.
__attribute__((noinline)) static void DMForgetSavedLastFrame(NSString *bundle);
__attribute__((noinline)) static void DMAppSizeForgetPlace(NSString *bundle);
__attribute__((noinline)) static void DMAppSizesLoad(void);
// App Window Sizes (1.8.8, design 1.6): an app whose size was added, changed or removed loses the place its green kept in the saved state too
// (lastFrames: where the window was of an app full screen at the save), so a respring does not bring it back. DMSaveWindowState writes lastFrames
// only from gLastWindowFrames, which the change emptied for the app, but skips its pass when nothing it signs changed, with no window open, or with
// the screen off: the very case of an app full screen at the change. So the forget writes the state itself: the last one saved (gLastWindowState)
// without that app's entry, kept as the last saved state and written on DMSaveWindowState's own writer, so the writes stay in order; before the
// first save since the start, the file as DMRestoreWindows reads it, read and written on that writer. Nothing but lastFrames is touched, nothing
// written when the app has no entry there.
static NSDictionary *DMForgetSavedLastFrameIn(NSDictionary *state, NSString *bundle) {   // (the state without the app's lastFrames entry; nil: it had none)
    NSDictionary *places = [state isKindOfClass:[NSDictionary class]] && [state[@"lastFrames"] isKindOfClass:[NSDictionary class]] ? state[@"lastFrames"] : nil;
    if (!places[bundle]) return nil;
    NSMutableDictionary *left = [places mutableCopy], *out = [state mutableCopy];
    [left removeObjectForKey:bundle];
    if (left.count) out[@"lastFrames"] = [left copy]; else [out removeObjectForKey:@"lastFrames"];   // (as DMSaveWindowState writes it: no empty lastFrames)
    return [out copy];
}
static void DMForgetSavedLastFrame(NSString *bundle) {
    if (!bundle.length) return;
    NSString *path = DMWindowStatePath(), *b = [bundle copy];
    if (gLastWindowState) {
        NSDictionary *state = DMForgetSavedLastFrameIn(gLastWindowState, b);
        if (!state) return;
        gLastWindowState = state;
        MSBDStateWrite(DMWindowStateWriter(), state, path, ^BOOL{ return gLastWindowState == state; });
        DMLog([NSString stringWithFormat:@"[appsize] %@: its place in the saved window state forgotten", b]);
        return;
    }
    dispatch_async(DMWindowStateWriter(), ^{
        NSDictionary *state = DMForgetSavedLastFrameIn([NSDictionary dictionaryWithContentsOfFile:path], b);
        if (!state) return;
        [state writeToFile:path atomically:YES];
        dispatch_async(dispatch_get_main_queue(), ^{ DMLog([NSString stringWithFormat:@"[appsize] %@: its place in the saved window state forgotten (the file, before the first save)", b]); });
    });
}
static void DMRestoreStep(NSArray *wins, NSUInteger i, NSDictionary *state, int waited);
static NSMutableDictionary<NSString *, NSArray<NSValue *> *> *gA5ProvisionalLast;   // (1.7.5 item 11: the green's places turned into stages the same way)
static BOOL gRestoreRefitTop = NO;   // (1.7.2 item 9: this restore re-fits windows saved with the 24 pt bar's top, once -- DMRefitTopWanted)
static BOOL gRestoreRefitSize = NO;  // (Menu Bar Size, 1.7.3: this restore re-fits windows saved under a bar of another height -- the state's "bar")
static NSMutableSet<NSString *> *gRestoreHidden;   // apps whose window the restore brings back minimized: invisible from its first frame
BOOL DMRestoreWantsHidden(NSString *bundleID) { return bundleID.length && [gRestoreHidden containsObject:bundleID]; }
// Apps the user opened since SpringBoard started, before the saved windows were brought back: the restore leaves them as the user opened them
// (iPad 2, 27 Sep: Settings opened ~3 s after a respring came up, then the restore minimized it again, as it had been saved, and a second tap was needed).
static NSMutableSet<NSString *> *gOpenedBeforeRestore;
// ---- 1.8.9.8 (163): the windows come back at once, where they were -------------------------------------------------------------------------
// Measured frame by frame on 1.8.9.7 after a respring (9 Dec): the saved windows came one after another, 1.2-1.9 s apart -- each app asked for once
// the one before had its scene (DMRestoreStep's stagger, below), each placed 0.9 s after its window appeared, with the 0.36 s move: Zetsu's (iPadOS
// 18.5) first at Zetsu's own small default size in the middle, then grown to its place; MilkyWay4's (15.6.1) a small card first; Aerial 5.1's (15.6.1) at
// their places but faded in one by one, the last 2.5 s after the first. Now the place is known before the launch (gRestorePlan): the engine puts the
// new window there in the transaction that adds it (DMZetsuAdopt, the MilkyWay4 window's init and DMEnlargeNewWindow, Aerial asked at it as before
// -- DMRestorePlannedFrame), invisible (DMRestoreVeil); the next app is asked for as soon as the window is there, and when every one's app has drawn
// (DMRestoreWindowReady) they are all shown together, in their order, in one frame and with no animation (DMRestoreReveal). One whose app has not
// drawn 4 s after the last window appeared is shown on its own once it has, in place (at most 20 s: never kept black nor invisible for long, the
// 24 Oct rule). Windows the user opens meanwhile are never veiled (and one tapped while it is being brought back is shown at once); a window that
// comes back minimized stays invisible its own way, as before (gRestoreHidden). Kill switch: /tmp/msb-restore-noveil (each shown as it comes).
static NSMutableDictionary<NSString *, NSValue *> *gRestorePlan;   // (bundle -> the frame its window is brought back at, in this engine's kind)
static NSHashTable<UIView *> *gRestoreVeiled;   // (the restored windows kept invisible until the reveal)
static NSMapTable<UIView *, NSValue *> *gRestorePlaced;   // (each window brought back shown -> the drawn window it is to have, CGRectNull: its frame as placed)
static int gRestorePending = 0;   // (windows that come back minimized still being put away: the reveal waits for them)
static CFTimeInterval gRestoreAskedFirst = 0, gRestoreLastAppeared = 0;
static const void *kRestoreVeilAtKey = &kRestoreVeilAtKey;   // (when the window was veiled)
static CFRunLoopObserverRef gRestoreVeilObserver;
MSBD_INTERNAL BOOL DMRestoreWindowReady(UIView *stage);   // (MSBDLegacyEngines.x: its app has drawn, and the engine shows its picture)
static void DMRestoreVeilObserve(BOOL on);
// Before every Core Animation commit: a veiled window stays at 0 whatever set it meanwhile (an engine's own fade-in, Zetsu surfacing its window,
// Aerial 5's wait for its picture), its fades taken away -- the first frame it is drawn in is the reveal's.
static void DMRestoreVeilHold(void) {
    NSArray<UIView *> *veiled = gRestoreVeiled.allObjects;
    if (!veiled.count) { DMRestoreVeilObserve(NO); return; }
    for (UIView *v in veiled) {
        if (v.alpha != 0.0) [UIView performWithoutAnimation:^{ v.alpha = 0.0; }];
        if ([v.layer animationForKey:@"opacity"]) [v.layer removeAnimationForKey:@"opacity"];
    }
}
static void DMRestoreVeilObserve(BOOL on) {
    if (on && !gRestoreVeilObserver) {   // (after the other pre-commit passes, 1990000-1999000, right before Core Animation's commit at 2000000)
        gRestoreVeilObserver = CFRunLoopObserverCreateWithHandler(kCFAllocatorDefault, kCFRunLoopBeforeWaiting | kCFRunLoopExit, true, 1999900, ^(CFRunLoopObserverRef o, CFRunLoopActivity a) { DMRestoreVeilHold(); });
        if (gRestoreVeilObserver) CFRunLoopAddObserver(CFRunLoopGetMain(), gRestoreVeilObserver, kCFRunLoopCommonModes);
    } else if (!on && gRestoreVeilObserver) {
        CFRunLoopObserverInvalidate(gRestoreVeilObserver); CFRelease(gRestoreVeilObserver); gRestoreVeilObserver = NULL;
    }
}
MSBD_INTERNAL BOOL DMRestorePlannedFrame(NSString *bundleID, CGRect *frame) {
    NSValue *v = gRestoringWindows && bundleID.length ? gRestorePlan[bundleID] : nil;
    if (!v) return NO;
    if (frame) *frame = v.CGRectValue;
    return YES;
}
MSBD_INTERNAL void DMRestoreVeil(UIView *stage, NSString *bundleID) {
    if (!stage || !gRestoringWindows || !bundleID.length || !gRestorePlan[bundleID] || DMTestFlag("/tmp/msb-restore-noveil")) return;
    if ([gOpenedBeforeRestore containsObject:bundleID] || DMRestoreWantsHidden(bundleID)) return;   // (the user's own window; a minimized one: invisible its own way)
    if (!gRestoreVeiled) gRestoreVeiled = [NSHashTable weakObjectsHashTable];
    if ([gRestoreVeiled containsObject:stage]) return;
    [gRestoreVeiled addObject:stage];
    objc_setAssociatedObject(stage, kRestoreVeilAtKey, @(CACurrentMediaTime()), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [UIView performWithoutAnimation:^{ stage.alpha = 0.0; }];
    [stage.layer removeAnimationForKey:@"opacity"];
    DMRestoreVeilObserve(YES);
}
// Shown, in place, at once (several together inside the caller's transaction). A minimized one is hidden as minimized: its alpha back to 1 as well,
// as the restore's minimized windows get it after 1.8 s.
static void DMRestoreUnveil(UIView *v) {
    if (!v || ![gRestoreVeiled containsObject:v]) return;
    [gRestoreVeiled removeObject:v];
    objc_setAssociatedObject(v, kRestoreVeilAtKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [UIView performWithoutAnimation:^{ v.alpha = 1.0; }];
    for (NSString *k in @[@"opacity", @"transform", @"position", @"bounds"]) [v.layer removeAnimationForKey:k];   // (an engine's own entrance: at its end)
}
static void DMRestoreUnveilAll(NSString *why) {
    NSArray<UIView *> *veiled = gRestoreVeiled.allObjects;
    if (!veiled.count) return;
    [CATransaction begin]; [CATransaction setDisableActions:YES];
    for (UIView *v in veiled) DMRestoreUnveil(v);
    [CATransaction commit];
    DMLog([NSString stringWithFormat:@"[restore] %lu window(s) shown: %@", (unsigned long)veiled.count, why]);
}
MSBD_INTERNAL void MSBDWindowStateFlush(void);
MSBD_INTERNAL void MSBDWindowStateFlush(void) { DMSaveWindowState(); dispatch_sync(DMWindowStateWriter(), ^{}); }   // (before a respring)
MSBD_INTERNAL void MSBDRestoreShow(NSString *bundleID);   // (Command-Tab, the Mac Switcher, Spotlight, and an icon in the restore's first seconds: that window is seen, 705)
void DMNoteOpenedBeforeRestore(NSString *bundleID) {
    MSBDRestoreShow(bundleID);
    extern BOOL gWindowSaveOnFlag(void);
    // (its window first, also once the restore is over: one that draws slowly waits unseen for up to 20 s more, and a tap on its icon brought the unseen window
    //  forward, 692)
    if (!bundleID.length || gWindowSaveOnFlag()) return;   // (the restore is over)
    if (!gOpenedBeforeRestore) gOpenedBeforeRestore = [NSMutableSet set];
    [gOpenedBeforeRestore addObject:bundleID];
    [gRestoreHidden removeObject:bundleID];   // (tapped while it was being brought back: its window is not kept invisible)
}
MSBD_INTERNAL void MSBDRestoreShow(NSString *bundleID) {
    if (bundleID.length) for (UIView *v in gRestoreVeiled.allObjects) if ([DMStageBundle(v) isEqualToString:bundleID]) {   // (nor waits for the others)
        DMRestoreUnveil(v);
        DMLog([NSString stringWithFormat:@"[restore] %@ opened by the user while it was brought back: shown now", bundleID]);
    }
}
static void DMFinishRestore(NSDictionary *state) {
    NSMutableArray *group = [NSMutableArray array];
    for (NSString *b in state[@"fitGroup"]) if (DMStageForBundle(b)) [group addObject:b];
    if (group.count >= 2 && DMFitEnabled()) {
        gFitGroup = group;
        gFitSlots = [NSMutableDictionary dictionary];
        for (NSString *b in group) { NSString *slot = state[@"fitSlots"][b]; if (slot) gFitSlots[b] = slot; }
        if (gFitSlots.count != group.count) DMAssignTilesKeepingPlaces(nil);   // (a window with no saved tile: it takes the first, the others keep theirs)
    }
    // Repair a saved layout where windows overlap the tiles (the Aerial 3.0 report: a fifth window had taken the top-left tile, and the overlap
    // came back after every respring). A window outside the group that sits exactly in a free tile joins the group there; any other window
    // outside the group that covers a tile is moved to the standard place, a regular window over the four (what a fifth window should be).
    NSMutableArray<UIView *> *raiseAfter = [NSMutableArray array];   // (moved over the tiles: raised after the stacking order below)
    if (DMFitEnabled() && gFitGroup.count >= 2) {
        NSMutableSet *usedSlots = [NSMutableSet setWithArray:gFitSlots.allValues ?: @[]];
        for (UIView *st in DMAerialStages()) {
            NSString *b = DMStageBundle(st), *slot = DMSlotNameForFrame(st.frame);
            if (!b.length || [gFitGroup containsObject:b] || !DMStageTakesPartInFit(st) || gFitGroup.count >= 4) continue;
            if (slot && ![usedSlots containsObject:slot] && ([slot hasPrefix:@"top"] || [slot hasPrefix:@"bottom"]) && slot.length > 6) {   // a free quarter
                [gFitGroup addObject:b]; gFitSlots[b] = slot; [usedSlots addObject:slot];
                DMLog([NSString stringWithFormat:@"[restore] %@ sits in the free %@ tile: joins the tiles", b, slot]);
            }
        }
        for (UIView *st in DMAerialStages()) {
            NSString *b = DMStageBundle(st);
            if (!b.length || [gFitGroup containsObject:b] || !DMStageTakesPartInFit(st)) continue;
            if (!DMSlotNameForFrame(st.frame)) continue;   // (a regular window floating over the tiles is what it should be: only one that sits in a tile or half is moved)
            BOOL covers = NO;
            for (NSString *g in gFitGroup) { UIView *gs = DMStageForBundle(g); if (gs && MSBDWindowOverlap(st.frame, gs.frame) > kMSBDCascadeCovers) covers = YES; }
            if (!covers) continue;
            CGRect c = DMNewWindowFrame();   // (the standard place: where a new window opens, Window Size)
            if (CGRectIsNull(c)) continue;
            for (int k = 0; k < 8; k++) {   // (cascaded, like new windows: never exactly on top of another window already there)
                BOOL taken = NO;
                for (UIView *o in DMAerialStages()) if (o != st && DMStageTakesPartInFit(o) && fabs(o.frame.origin.x - c.origin.x) < 34.0 && fabs(o.frame.origin.y - c.origin.y) < 34.0) taken = YES;
                if (!taken) break;
                c = CGRectOffset(c, 50.0, 44.0);
            }
            DMLog([NSString stringWithFormat:@"[restore] %@ covered a tile (%@): moved to the standard place, a regular window over the tiles", b, NSStringFromCGRect(st.frame)]);
            DMAerialMoveStage(st, c, nil);
            [raiseAfter addObject:st];
        }
    }
    // stacking order: back to front, as it was (opening the apps one after the other raised each one in turn)
    SEL front = DMAerialSel(@"_bringStageToFrontIfNeeded");
    for (NSDictionary *w in state[@"windows"]) {
        UIView *st = DMStageForBundle(w[@"bundle"]);
        if (st && ![w[@"minimized"] boolValue] && DMIsZetsuWindow(st)) DMZetsuRaise((UIWindow *)st);
        else if (st && ![w[@"minimized"] boolValue] && [st respondsToSelector:front]) ((void (*)(id, SEL))objc_msgSend)(st, front);
    }
    for (UIView *st in raiseAfter) { if (DMIsZetsuWindow(st)) DMZetsuRaise((UIWindow *)st); else if ([st respondsToSelector:front]) ((void (*)(id, SEL))objc_msgSend)(st, front); }
    gRestoringWindows = NO; gWindowSaveOn = YES;
    gRestoreHidden = nil;   // (nothing is kept invisible after the restore)
    if (DMDockRoomChangedSinceSave()) {   // (F2: the rest follows the Dock's room as a change in Settings has it -- our own windows, the desktop's files, any window
                                         //  in no layout kept out of the Dock; the ones in a layout are in it already, DMRestoreStep)
        DM_FEATURE_MARK("dock-room-changed-at-start");
        DMDockPositionMoved(nil);
    }
    if (MSBDRoomAtStart(gDMWindowsRoomPending, DMDockRoomNow()) != MSBDRoomUnknown) gDMWindowsRoomPending = -1;   // (placed for the answer taken now: saved
                                                                                                                  //  with them from here on; not known yet: kept, M1)
    if (gRestoreRefitTop) { gRestoreRefitTop = NO; DMRefitTopDone(1); }   // (every saved window has been through the re-fit: 1.7.2 item 9, once)
    gRestoreRefitSize = NO;   // (Menu Bar Size: the windows are saved again with this bar's height from now on, the state's "bar")
    unlink(MSBD_RESTORE_MARK);
    DMLog([NSString stringWithFormat:@"[restore] done: %lu windows, fit group %lu", (unsigned long)DMAerialStages().count, (unsigned long)group.count]);
    if (gFitGroup.count >= 2 && DMFitEnabled()) {   // the tiles exactly in their slots for the screen as it is now (saved frames can be from another shape)
        gMoveKeepsOrder = YES;
        for (NSString *b in [gFitGroup copy]) {
            UIView *st = DMStageForBundle(b); CGRect f = DMSlotFrame(b), cur = st.frame;
            if (!st || CGRectIsNull(f) || st.hidden || DMStageMinimized(st)) continue;
            if (fabs(f.origin.x - cur.origin.x) <= 1.0 && fabs(f.origin.y - cur.origin.y) <= 1.0 && fabs(f.size.width - cur.size.width) <= 1.0 && fabs(f.size.height - cur.size.height) <= 1.0) continue;
            DMLog([NSString stringWithFormat:@"[restore] %@ put in its tile %@ (was brought back at %@)", b, NSStringFromCGRect(f), NSStringFromCGRect(cur)]);
            DMAerialMoveStage(st, f, nil);
        }
        gMoveKeepsOrder = NO;
    }
    // Every window brought back counts as placed: an app that attaches only after the restore has finished (Aerial 3.0 on the iPad 2: Reminders,
    // 1.2 s later) used to be taken for a NEW window by DMCascadeStage's later call and was tiled into the group, re-arranging all the tiles.
    for (UIView *st in DMAerialStages()) {
        NSString *b = DMStageBundle(st);
        if (!b.length || DMStageMinimized(st)) continue;
        CGRect f = [gFitGroup containsObject:b] && DMFitEnabled() ? DMSlotFrame(b) : st.frame;
        objc_setAssociatedObject(st, kStageCascadedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (!CGRectIsNull(f)) DMSetStageIntent(st, f);
    }
}
// (Before 1.8.9.8 the next app was asked for once this one's scene existed, at most 3 s: one app starting at a time. Measured on iPadOS 16 (A9X),
// 24 Oct 2026 -- the scene's delay after its window: no restore, opened by hand 1.1 s; one window 2.8 s; three 0.5, 1.0, 2.8 s; six the first four
// 0.3-3 s, the fifth and sixth 5-17 s, the CPU rather than the pace: Maps alone used 60-130 % of a core for ~35 s. As the windows are now shown
// together once all have drawn, what counts is when the last one is ready: the next app is asked for as soon as the window before is there, one
// launch at a time as before for the engines' own bookkeeping, without waiting for its scene. A scene later than Aerial waits for, ~15 s, is still
// handled by DMA5WatchSceneHost.)
// The reveal (common/RestoreReveal.h): when every window brought back is ready (its app has drawn, no minimized one still being put away) -- looked at
// every 50 ms, then 0.1 s more for the drawn picture to be in the render server's frames -- or 4 s after the last window appeared.
static void DMRestoreReveal(NSDictionary *state, BOOL waitedOut);
static void DMRestoreShowTogether(BOOL waitedOut);
static void DMRestoreRevealWhenReady(NSDictionary *state, CFTimeInterval readySince) {
    if (!gRestoringWindows) return;   // (given up meanwhile: shown by that)
    CFTimeInterval now = CACurrentMediaTime();
    BOOL ready = YES;
    for (UIView *v in gRestoreVeiled.allObjects) if (!DMRestoreWindowReady(v)) { ready = NO; break; }
    if (!ready || gRestorePending > 0) readySince = 0;
    else if (!readySince) readySince = now;
    int act = MSBDRestoreRevealNow(readySince ? now - readySince : -1.0, gRestoreLastAppeared ? now - gRestoreLastAppeared : 1e9, gRestorePending);
    if (act != MSBDRevealWait) { DMRestoreReveal(state, act == MSBDRevealReady); return; }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMRestoreRevealWhenReady(state, readySince); });
}
// A window whose app had not drawn at the reveal: shown on its own, in place, once it has -- or after 20 s whatever it shows.
static void DMRestoreUnveilWhenDrawn(UIView *v) {
    __weak UIView *wv = v;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIView *s = wv;
        if (!s || ![gRestoreVeiled containsObject:s]) return;
        NSNumber *at = objc_getAssociatedObject(s, kRestoreVeilAtKey);
        BOOL ready = DMRestoreWindowReady(s), late = !ready && (!at || MSBDRestoreShowAlone(NO, CACurrentMediaTime() - at.doubleValue));
        if (!ready && !late) { DMRestoreUnveilWhenDrawn(s); return; }
        [CATransaction begin]; [CATransaction setDisableActions:YES];
        DMRestoreUnveil(s);
        [CATransaction commit];
        DMLog([NSString stringWithFormat:@"[restore] %@: shown on its own, %@", DMStageBundle(s), late ? @"20 s without its app's picture" : @"its app has drawn now"]);
    });
}
static void DMRestoreReveal(NSDictionary *state, BOOL waitedOut) {
    // (each one once more at its place, with Aerial 5's margins known now -- learnt from these very windows since they opened, 1.7.5 item 11 -- at once:
    //  they are still invisible)
    gMoveKeepsOrder = YES; gMoveInstant = YES;
    for (UIView *st in [[gRestorePlaced keyEnumerator] allObjects]) {
        NSValue *dw = [gRestorePlaced objectForKey:st];
        if (!dw || CGRectIsNull(dw.CGRectValue) || DMStageMinimized(st) || !st.superview) continue;
        CGRect place = DMA5StageFromWindow(dw.CGRectValue);
        if (CGRectEqualToRect(CGRectIntegral(place), CGRectIntegral(st.frame))) continue;
        DMLog([NSString stringWithFormat:@"[restore] %@: Aerial's margins are known now: its stage %@ (was %@)", DMStageBundle(st), NSStringFromCGRect(place), NSStringFromCGRect(st.frame)]);
        DMAerialMoveStage(st, place, nil);
        DMA5NoteProvisionalPlace(st, place);
    }
    gMoveKeepsOrder = NO;
    DMFinishRestore(state);   // (the order, Fit to Window's tiles, every window's place kept: moved at once, still invisible)
    gMoveInstant = NO;
    gRestorePlaced = nil; [gRestorePlan removeAllObjects];
    // (shown 0.1 s later, still invisible meanwhile: the order just set reaches the screen a frame after the windows' own transaction -- Zetsu's
    //  windows are UIWindows of their own, their levels -- and the first frame shown had the windows in the order they were made, the next one
    //  in the saved order: iPadOS 18.5, 4 of 5 resprings, 9 Dec)
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMRestoreShowTogether(waitedOut); });
}
static void DMRestoreShowTogether(BOOL waitedOut) {
    NSMutableArray<NSString *> *shown = [NSMutableArray array];
    NSMutableArray<UIView *> *later = [NSMutableArray array];
    [CATransaction begin]; [CATransaction setDisableActions:YES];
    for (UIView *v in gRestoreVeiled.allObjects) {
        if (DMRestoreWindowReady(v)) { DMRestoreUnveil(v); [shown addObject:DMStageBundle(v) ?: @"?"]; }
        else [later addObject:v];
    }
    [CATransaction commit];
    if (shown.count) DM_FEATURE_MARK("restore-shown-together");
    DMLog([NSString stringWithFormat:@"[restore] %lu window(s) shown together, %.1f s after the first app was asked for%@ (%@)", (unsigned long)shown.count,
           gRestoreAskedFirst ? CACurrentMediaTime() - gRestoreAskedFirst : 0.0,
           later.count ? [NSString stringWithFormat:@"; %lu wait%@ for %@ app's first picture", (unsigned long)later.count, later.count == 1 ? @"s" : @"", later.count == 1 ? @"its" : @"their"] : (waitedOut ? @" (waited out)" : @""),
           [shown componentsJoinedByString:@", "]]);
    for (UIView *v in later) DMRestoreUnveilWhenDrawn(v);
}
// A saved window's frame for the engine running now (1.7.4 item 14, TurnPlace.h): saved as Aerial 5.x's stage (frameKind "a5stage", its margins then)
// and brought back by an engine whose frame is the window itself (Zetsu, MilkyWay4, Aerial 3.0), or the other way: turned into this engine's kind.
// After Aerial -> Zetsu the Zetsu windows came back with Aerial's stage frames, 12 pt wider and 9 pt taller, overlapping by 6. The same kind, or a
// state saved before 1.7.4 (no kind): as it was saved, as before.
static CGRect DMSavedFrameForThisEngine(CGRect f, NSDictionary *state, NSString *bundle, BOOL logIt) {
    NSString *kind = [state[@"frameKind"] isKindOfClass:[NSString class]] ? state[@"frameKind"] : nil;
    if (!kind || CGRectIsNull(f)) return f;
    BOOL savedStage = [kind isEqualToString:@"a5stage"], nowStage = DMA5MacGeometry();
    UIEdgeInsets si = [state[@"a5margins"] isKindOfClass:[NSString class]] ? UIEdgeInsetsFromString(state[@"a5margins"]) : gA5Insets;
    if (savedStage && (si.left < 0 || si.right < 0 || si.top < 0 || si.bottom < 0 || si.left > 60 || si.right > 60 || si.top > 60 || si.bottom > 60)) si = gA5Insets;   // (not a margin: the standard)
    MSBDStageMargins sm = { si.top, si.left, si.bottom, si.right }, nm = { gA5Insets.top, gA5Insets.left, gA5Insets.bottom, gA5Insets.right };
    bool converted = false;
    CGRect g = MSBDSavedFrameForEngine(f, savedStage, sm, nowStage, nm, &converted);
    if (converted) {
        DM_FEATURE_MARK("restore-frame-other-engine");
        if (logIt) DMLog([NSString stringWithFormat:@"[restore] %@: saved as %@ (%@), this engine's frame is %@: %@", bundle, savedStage ? @"Aerial 5's stage" : @"the window",
                          NSStringFromCGRect(f), nowStage ? @"Aerial 5's stage" : @"the window", NSStringFromCGRect(g)]);
    }
    return g;
}
static void DMRestoreStep(NSArray *wins, NSUInteger i, NSDictionary *state, int waited) {
    if (i >= wins.count) { DMRestoreRevealWhenReady(state, 0); return; }   // (every app asked for: shown together once ready, 1.8.9.8)
    NSDictionary *w = wins[i];
    NSString *bundle = w[@"bundle"];
    if (bundle.length && [gOpenedBeforeRestore containsObject:bundle]) {   // (opened by the user meanwhile: left as it is)
        DMLog([NSString stringWithFormat:@"[restore] %@ skipped: opened by the user before the restore", bundle]);
        [gRestoreHidden removeObject:bundle];   // (the user's window: never kept invisible)
        UIView *mine = DMStageForBundle(bundle);
        if (mine && mine.alpha < 0.01 && !DMStageMinimized(mine)) mine.alpha = 1.0;
        DMRestoreStep(wins, i + 1, state, 0); return;
    }
    CGSize saved = CGSizeFromString(state[@"screen"]), now = [UIScreen mainScreen].bounds.size;
    CGRect f = DMSavedFrameForThisEngine(CGRectFromString(w[@"frame"]), state, bundle, waited == 0);
    BOOL fromWindowFrame = DMA5MacGeometry() && [state[@"frameKind"] isEqual:@"window"];   // (turned into a stage with the margins known now: 1.7.5 item 11)
    CGRect usable = DMLayoutFrame(@"fill");
    if (gRestoreRefitTop) {   // (1.7.2 item 9: saved with the 24 pt bar's top -- 23 -- on this Home-button iPad: under its bar now; the bottom kept when it
                              //  reached the desktop's, in the same screen shape. 23 as such: MSBDMenuBarTopLimit is the bar's height itself since 1.7.2)
        double y = f.origin.y, h = f.size.height;
        BOOL sameShape = CGSizeEqualToSize(saved, now) || !(saved.width > 100.0);
        if (MSBDMenuBarRefitTop(&y, &h, kMSBDMenuBarDefault - 1.0, MSBDMenuBarTopLimit(DMMenuBarHeight()), sameShape && !CGRectIsNull(usable) ? CGRectGetMaxY(usable) : NAN)) {
            if (waited == 0) DMLog([NSString stringWithFormat:@"[menubar] %@: saved with the 24 pt bar's top -- brought back under the %.0f pt bar at %.1f (%.0f pt tall)", bundle, DMMenuBarHeight(), y, h]);
            f.origin.y = y; f.size.height = h;
        }
    }
    if (gRestoreRefitSize) {   // (Menu Bar Size, 1.7.3: saved under a bar of another height -- the state's "bar"; not known: saved before 1.7.3, under the
                               //  Small bar -- a window the taller bar would cover goes under it keeping its bottom, one at a shorter bar's old top goes up)
        double y = f.origin.y, h = f.size.height;
        BOOL sameShape = CGSizeEqualToSize(saved, now) || !(saved.width > 100.0);
        NSNumber *placed = [state[@"bar"] isKindOfClass:[NSNumber class]] ? state[@"bar"] : nil;
        if (MSBDMenuBarRefitSize(&y, &h, placed ? MSBDMenuBarTopLimit(placed.doubleValue) : NAN, MSBDMenuBarTopLimit(DMMenuBarHeight()),
                                 sameShape && !CGRectIsNull(usable) ? CGRectGetMaxY(usable) : NAN, DMEngineWindowMin().height)) {
            if (waited == 0) DMLog([NSString stringWithFormat:@"[barsize] %@: saved under the %@ bar at %.1f (%.0f pt tall) -- now under the %.0f pt bar at %.1f (%.0f pt tall)", bundle,
                                    placed ? [NSString stringWithFormat:@"%.0f pt", placed.doubleValue] : @"Small", f.origin.y, f.size.height, DMMenuBarHeight(), y, h]);
            f.origin.y = y; f.size.height = h;
        }
    }
    if (!CGSizeEqualToSize(saved, now) && saved.width > 100.0) f = DMScaleFrame(f, saved, now);
    BOOL wasChip = f.size.width < 150.0 || f.size.height < 150.0;   // (then its "minimized" was the lock icon too: it is not minimized again)
    if (wasChip) {   // a chip-sized frame saved by an older build (Aerial 5.0's lock icon): the standard place instead (where a new window opens)
        CGRect c = DMNewWindowFrame();
        if (!CGRectIsNull(c)) { if (waited == 0) DMLog([NSString stringWithFormat:@"[restore] %@ was saved chip-sized (%@): brought back at the standard place", bundle, NSStringFromCGRect(f)]); f = c; }
    }
    if (!CGRectIsNull(usable)) f = DMFitInto(f, usable);
    if (DMDockRoomChangedSinceSave()) {   // (placed for the other room of the Dock, F2: a window in a layout comes back in that layout of the desktop as it is)
        NSString *lay = [w[@"layout"] isKindOfClass:[NSString class]] && MSBDTurnLayoutNamed([(NSString *)w[@"layout"] UTF8String]) >= 0 ? w[@"layout"] : nil;
        CGRect lf = lay ? DMLayoutFrame(lay) : CGRectNull;
        if (!CGRectIsNull(lf)) { if (waited == 0) DMLog([NSString stringWithFormat:@"[restore] %@: its %@ for the Dock's room as it is, %@ (saved %@)", bundle, lay, NSStringFromCGRect(lf), NSStringFromCGRect(f)]); f = lf; }
    }
    if (DMAppNeedsFullScreen(bundle)) {   // (see DMAppNeedsFullScreen: never brought back as a window)
        DMLog([NSString stringWithFormat:@"[restore] %@ skipped: it cannot live in a window", bundle]);
        DMRestoreStep(wins, i + 1, state, 0); return;
    }
    if (DMActiveEngine() == DMEngineZetsu && DMZetsuCannotHost(bundle)) {   // (see DMZetsuCannotHost: not brought back as a window at all)
        DMLog([NSString stringWithFormat:@"[restore] %@ skipped: Zetsu cannot host it", bundle]);
        DMRestoreStep(wins, i + 1, state, 0); return;
    }
    if (bundle.length && MSBDWebAppEngineBlocksOpenSilent(bundle)) {   // (372: silent skip -- no unsolicited alert and no 12 s wait loop)
        DMLog([NSString stringWithFormat:@"[restore] %@ skipped: its profile was last used with a newer web engine", bundle]);
        DMRestoreStep(wins, i + 1, state, 0); return;
    }
    // (every window, also one on another Mac Switcher desktop: the Mac Switcher hides it from its first frame (DMMSWNewStage), and looked up among
    //  the current desktop's windows only it was never found -- 12 s of waiting for each, never placed, and a minimized one came back unminimized
    //  on its desktop, M1 7 Oct)
    UIView *stage = nil;
    for (UIView *s in DMAerialStagesAll()) if ([DMStageBundle(s) isEqualToString:bundle]) { stage = s; break; }
    if (!stage && waited == 0 && [w[@"minimized"] boolValue] && !wasChip) {   // (kept invisible from its very first frame: it flashed for ~0.25 s before)
        if (!gRestoreHidden) gRestoreHidden = [NSMutableSet set];
        [gRestoreHidden addObject:bundle];
    }
    if (waited == 0) {   // (its engine puts the new window here from its first frame, invisible until the reveal: DMRestorePlannedFrame, DMRestoreVeil)
        if (!gRestorePlan) gRestorePlan = [NSMutableDictionary dictionary];
        gRestorePlan[bundle] = [NSValue valueWithCGRect:f];
    }
    if (!stage && waited == 0) {
        if (!gRestoreAskedFirst) gRestoreAskedFirst = CACurrentMediaTime();
        DMLog([NSString stringWithFormat:@"[restore] opening %@ at %@", bundle, NSStringFromCGRect(f)]);
        if (DMActiveEngine() == DMEngineMilkyWay) DMLaunchAsWindow(bundle);
        else if (DMActiveEngine() == DMEngineZetsu) DMZetsuLaunch(bundle);
        else DMAerialTrigger(bundle, f);
    }
    if (!stage && waited < 120) {   // wait for its window to appear (up to 12 s; looked for every 0.1 s -- 0.3 s before 1.8.9.8)
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMRestoreStep(wins, i, state, waited + 1); });
        return;
    }
#if DEBUG
    if (stage && waited > 0 && DMTestFlag("/tmp/msb-restorewatch")) {   // (debug: when the window's app picture is really in it -- a scene host view in the window)
        __weak UIView *ws = stage; CFTimeInterval t0 = CACurrentMediaTime(); NSString *b = [bundle copy];
        DMBlockLink *rec = [DMBlockLink new];
        rec.block = ^BOOL{
            UIView *st = ws; if (!st) return NO;
            NSMutableArray *q = [NSMutableArray arrayWithObject:st]; BOOL found = NO; int n = 0;
            while (q.count && n < 300 && !found) { UIView *v = q.firstObject; [q removeObjectAtIndex:0]; n++; if ([NSStringFromClass([v class]) containsString:@"SceneLayerHost"]) found = YES; [q addObjectsFromArray:v.subviews]; }
            CFTimeInterval dt = CACurrentMediaTime() - t0;
            if (found) { DMLog([NSString stringWithFormat:@"[restorewatch] %@: scene host in its window %.2f s after the window appeared", b, dt]); return NO; }
            if (dt > 20.0) { DMLog([NSString stringWithFormat:@"[restorewatch] %@: NO scene host in its window 20 s after it appeared", b]); return NO; }
            return YES;
        };
        [rec start];
    }
#endif
    // (1.7.5 item 11: the window to draw -- saved as a window, by Zetsu or MilkyWay4 --; its stage is worked out when it is placed, with the margins
    //  known then: the margins Aerial learns from this very window 1.2 s after it opened came between this step and the placement 0.9 s later, and
    //  the placement put back the stage made with the old ones, over the layouts' own re-placement for the new ones -- the M1's Clock 8 pt too tall)
    CGRect drawnWanted = fromWindowFrame ? DMA5WindowFromStage(f) : CGRectNull;
    if (!stage) { [gRestoreHidden removeObject:bundle]; [gRestorePlan removeObjectForKey:bundle]; DMRestoreStep(wins, i + 1, state, 0); return; }   // it never appeared: on to the next
    gRestoreLastAppeared = CACurrentMediaTime();
    if ([w[@"minimized"] boolValue] && !wasChip) {
        // A window that was minimized is kept invisible while it is brought back and minimized again (it flashed up for a second after a respring,
        // iPadOS 16, 27 Sep); it is made visible again in any case after 1.8 s -- by then it is hidden as minimized. Put away 0.9 s after it appeared, as
        // before; meanwhile the next app is asked for, and the reveal waits for it (gRestorePending).
        stage.alpha = 0.0;
        __weak UIView *weakStage = stage;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ UIView *st = weakStage; if (st && st.alpha < 0.01) st.alpha = 1.0; });
        gRestorePending++;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.9 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{   // let it settle, then put it exactly at its place
            gRestorePending--;
            if ([gOpenedBeforeRestore containsObject:bundle]) {   // (its icon was tapped while it was being brought back: the user's window stays)
                stage.alpha = 1.0;
                DMLog([NSString stringWithFormat:@"[restore] %@ opened by the user while it was brought back: not minimized again", bundle]);
                [gRestoreHidden removeObject:bundle];
                return;
            }
            CGRect place = CGRectIsNull(drawnWanted) ? f : DMA5StageFromWindow(drawnWanted);   // (the margins known now, 1.7.5 item 11)
            gMoveKeepsOrder = YES;
            [UIView performWithoutAnimation:^{ DMSetStageFrameSafe(stage, place); [stage layoutIfNeeded]; }];
            // (a window minimized again keeps this place as where it comes back -- and Aerial's remembered frame with it --, as a shown one does from
            //  DMFinishRestore: Aerial's fit-to-screen pass had shrunk the new window, and opened later it came back at that frame, out of its layout,
            //  so the Dock's next change did not fill it -- regression 1.8.4 N1, iPad 2 Aerial 5.1. No hold: it is being minimized)
            DMKeepStagePlace(stage, place);
            gMoveKeepsOrder = NO;
            // (MilkyWay4's own minimized state is DMMinimizeWindow's: DMMinimizeStage's mark left the window hidden yet "not minimized" for
            //  DMStageMinimized, so the next save wrote it as an open window and the respring after that brought it back shown, M1 7 Oct)
            DMRStripRestoreEntry(stage, w);   // (the Recent Windows Strip: its time and why as saved, taken by the minimize below)
            { Class mwc = objc_getClass("AXWindowView"); if (mwc && [stage isKindOfClass:mwc]) DMMinimizeWindow(stage); else DMMinimizeStage(stage); }
            DMStageSetLayoutNote(stage, w[@"layout"]);   // (the layout it was in, 1.8.2.1: one away or minimized is not noted again until it is shown)
            [gRestoreHidden removeObject:bundle];
        });
        DMRestoreStep(wins, i + 1, state, 0);
        return;
    }
    // Shown: at its place now, invisible until the reveal (its engine veiled and placed it already when it made it; a window adopted another way here).
    // (1.7.5 item 11: the stage of a window saved as a window -- by Zetsu or MilkyWay4 -- is worked out again at the reveal, with the margins Aerial
    //  learns from this very window ~1.2 s after it opened: DMRestoreReveal)
    DMRestoreVeil(stage, bundle);
    CGRect place = CGRectIsNull(drawnWanted) ? f : DMA5StageFromWindow(drawnWanted);
    gMoveKeepsOrder = YES; gMoveInstant = YES;
    DMAerialMoveStage(stage, place, nil);
    gMoveInstant = NO; gMoveKeepsOrder = NO;
    if (fromWindowFrame) DMA5NoteProvisionalPlace(stage, place);
    DMStageSetLayoutNote(stage, w[@"layout"]);   // (the layout it was in, 1.8.2.1)
    [gRestoreHidden removeObject:bundle];
    if (!gRestorePlaced) gRestorePlaced = [NSMapTable weakToStrongObjectsMapTable];
    [gRestorePlaced setObject:[NSValue valueWithCGRect:drawnWanted] forKey:stage];
    DMLog([NSString stringWithFormat:@"[restore] %@: its window is here, %.1f s after the first app was asked for -- at %@, %@", bundle, CACurrentMediaTime() - gRestoreAskedFirst,
           NSStringFromCGRect(place), [gRestoreVeiled containsObject:stage] ? @"invisible until the others are ready" : @"shown as it comes"]);
    DMRestoreStep(wins, i + 1, state, 0);   // (the next app at once)
}
// 1.7.4 item 11: the places kept for the green button of the apps that were not in a window at the save (full screen), back in gLastWindowFrames --
// in this engine's kind of frame (DMSavedFrameForThisEngine), in proportion when the screen has another shape now, inside the desktop. One the app
// has already (it opened a window since the start) is left.
static void DMRestoreLastFrames(NSDictionary *state) {
    NSDictionary *places = [state isKindOfClass:[NSDictionary class]] && [state[@"lastFrames"] isKindOfClass:[NSDictionary class]] ? state[@"lastFrames"] : nil;
    if (!places.count) return;
    CGSize saved = [state[@"screen"] isKindOfClass:[NSString class]] ? CGSizeFromString(state[@"screen"]) : CGSizeZero, now = [UIScreen mainScreen].bounds.size;
    CGRect usable = DMLayoutFrame(@"fill");
    if (!gLastWindowFrames) gLastWindowFrames = [NSMutableDictionary dictionary];
    NSMutableArray *got = [NSMutableArray array];
    for (NSString *b in places) {
        if (![b isKindOfClass:[NSString class]] || ![places[b] isKindOfClass:[NSString class]] || gLastWindowFrames[b]) continue;
        if ([gAppSizeForgotten containsObject:b]) continue;   // (App Window Sizes, 1.8.8: its size changed since the start, so its place was forgotten -- a change in the seconds before this restore ran)
        CGRect f = DMSavedFrameForThisEngine(CGRectFromString(places[b]), state, b, NO);
        if (CGRectIsNull(f) || f.size.width < 150.0 || f.size.height < 150.0) continue;
        if (!CGSizeEqualToSize(saved, now) && saved.width > 100.0) f = DMScaleFrame(f, saved, now);
        if (!CGRectIsNull(usable)) f = DMFitInto(f, usable);
        gLastWindowFrames[b] = [NSValue valueWithCGRect:f];
        if (DMA5MacGeometry() && [state[@"frameKind"] isEqual:@"window"]) {   // (turned with the margins known now: again once Aerial's are learned, 1.7.5 item 11)
            if (!gA5ProvisionalLast) gA5ProvisionalLast = [NSMutableDictionary dictionary];
            gA5ProvisionalLast[b] = @[[NSValue valueWithCGRect:f], [NSValue valueWithCGRect:DMA5WindowFromStage(f)]];
        }
        [got addObject:[NSString stringWithFormat:@"%@ %@", b, NSStringFromCGRect(f)]];
    }
    if (got.count) { DM_FEATURE_MARK("restore-green-places"); DMLog([NSString stringWithFormat:@"[restore] where the windows of apps not in a window were (their green brings them back there): %@", [got componentsJoinedByString:@", "]]); }
}
// App Window Sizes, the forget on change (1.8.8, design 1.6; no section header of its own: the window state's, above, stays the restore's):
// when an app's entry is added, changed or removed after SpringBoard's first read of the settings, every place of that app we remember is forgotten,
// so its next new window opens at the new size (removed: at Window Size's) on every engine: an open window is not moved. Aerial, Zetsu, MilkyWay4:
// where its window last was (gLastWindowFrames), the way back into the Fit tile it left for our full screen (DMFitForgetFullScreenWayBack: a quit
// while full screen still closes the tiles up, as on Stage Manager), and the same place in the saved window state
// (DMForgetSavedLastFrame); the start's restore then skips it too (gAppSizeForgotten). Our Stage Manager engine: its windows' places before full
// screen, in memory and in its state file, and the tile one left for full screen (DMSMAppSizeForgetPlace). Both, whichever engine runs, so a switch
// of engine keeps nothing stale (closing amendment 6). Not forgotten (each is a window still there): a window's own stage, minimized marks, the Mac
// Switcher's records of windows on other desktops, turn notes, Fit's arrangement of open windows and the No Fit marks.
// (1.8.7.5's behind-the-Dock mark, review R1: Aerial's, Zetsu's and MilkyWay4's stays here -- a window still open behind the Dock keeps it -- and goes
//  when a window of the app opens with no place of its own kept, gBehindDock; Stage Manager's goes with each place before full screen forgotten,
//  DMSMAppSizeForgetPlace)
static void DMAppSizeForgetPlace(NSString *bundle) {
    if (!bundle.length) return;
    NSValue *was = gLastWindowFrames[bundle];
    [gLastWindowFrames removeObjectForKey:bundle];
    DMFitForgetFullScreenWayBack(bundle, @"has a new size (App Window Sizes)");
    DMForgetSavedLastFrame(bundle);
    DMSMAppSizeForgetPlace(bundle);
    if (!gAppSizeForgotten) gAppSizeForgotten = [NSMutableSet set];
    [gAppSizeForgotten addObject:bundle];
    DMLog([NSString stringWithFormat:@"[appsize] %@: its size changed (now %s): its remembered places forgotten (where its window last was: %@); an open window stays as it is",
           bundle, MSBDAppSizeName(DMAppSizeOf(bundle)) ?: "Window Size", was ? NSStringFromCGRect(was.CGRectValue) : @"none"]);
}
// The settings' appWindowSizes, read with the other preferences (DMLoadPrefs: at the start and at every prefsChanged, so a change in Settings
// applies to the next window that opens, no respring) through the read rule (common/AppWindowSize.h MSBDAppSizesRead: a bad entry counts as none,
// a stored value that is not a dictionary as no app, at most 200; each logged once). The first read since the start only sets the table
// (MSBDAppSizesToForget with the baseline not set answers no app: a respring forgets no place); every later one forgets the places of the apps
// whose entry changed, and only those. The crash guard's piece off: nothing read, nothing forgotten, no app has a size of its own.
static void DMAppSizesLoad(void) {
    if (DMAppSizesSkipped()) return;
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(kMSBDAppWindowSizesKey), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    int bad = 0, over = 0;
    CFTypeID wrong = 0;
    NSDictionary *now = CFBridgingRelease(MSBDAppSizesRead(v, &bad, &over, &wrong));
    if (v) CFRelease(v);
    NSArray<NSString *> *forget = CFBridgingRelease(MSBDAppSizesToForget(gAppSizesRead, (__bridge CFDictionaryRef)gAppSizes, (__bridge CFDictionaryRef)now));
    BOOL first = !gAppSizesRead, changed = first ? now.count > 0 : ![now isEqualToDictionary:gAppSizes];
    gAppSizes = now ?: @{}; gAppSizesRead = YES;
    static int loggedBad = 0, loggedOver = 0;
    static CFTypeID loggedWrong = 0;   // (1.8.8 F3: a stored value of another type, logged once as the bad entries are -- it was read as none unlogged)
    if (wrong && wrong != loggedWrong)
        DMLog([NSString stringWithFormat:@"[appsize] the stored list is a %@, not a dictionary of apps: read as none, no app has a size of its own", CFBridgingRelease(CFCopyTypeIDDescription(wrong))]);
    loggedWrong = wrong;
    if ((bad || over) && (bad != loggedBad || over != loggedOver))
        DMLog([NSString stringWithFormat:@"[appsize] the stored list: %d entr%@ read as none (not a bundle id of 1-255 characters, or not one of the five sizes), %d past the %d read", bad, bad == 1 ? @"y" : @"ies", over, kMSBDAppWindowSizesMax]);
    loggedBad = bad; loggedOver = over;
    if (changed) DMLog([NSString stringWithFormat:@"[appsize] %lu app%@ with a size of their own%@", (unsigned long)gAppSizes.count, gAppSizes.count == 1 ? @"" : @"s", first ? @" (the first read: the baseline, nothing forgotten)" : @""]);
    for (NSString *b in forget) DMAppSizeForgetPlace(b);
}
MSBD_INTERNAL BOOL DMEngineHooksIn(void);   // (MSBDLegacyEngines.x: the running engine's hooks are installed)
static BOOL DMRestoreStartReady(void) {
    if (DMActiveEngine() == DMEngineNone || !DMEngineHooksIn()) return NO;
    for (UIWindow *w in DMAllWindows()) if ([NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) return YES;
    return NO;
}
// A crash of the SpringBoard whose restore the mark stands for, begun at `at`: whoever is blamed (DMSpringBoardCrashedSince leaves out the crashes of other
// tweaks: one inside the window engine would then come back with its windows at every start).
static BOOL DMRestoreCrashedAt(double at) {
    return access("/var/mobile/.eksafemode", F_OK) == 0 || MSBDGuardFakeReport() >= 0
        || MSBDCrashReportsBetween(MSBD_GUARD_REPORTS, "SpringBoard", at, at + kMSBDRestoreEndsIn) > 0;
}
static void DMRestoreWindows(int attempt) {
    if (gWindowSaveOn || gRestoringWindows) return;
    // (a start whose engine only stands in for a picked Stage Manager -- DMSMStandInRun: the saved state is that engine's last real session's, maybe
    //  days old; it was opened as windows that the respring asked for then dropped again, and this start's windows were saved over it -- 1.4 logic
    //  test L-6. Neither restored nor saved in such a start: gWindowSaveOn stays off)
    if (DMSMStandInRun()) { DMLog(@"[restore] not restored or saved in this start: a third-party engine only stands in for Stage Manager until the respring"); return; }
    // (1.8.9.8: asked for from 3.5 s after the start -- 9 s before -- as soon as the engine's hooks are in, so its new windows are placed and kept
    //  invisible from their first frame, and SpringBoard's Dock is there, as the desktop's room is measured from it; at 9 s whatever they say, as before)
    if (DMProcessAge() < 9.0 && !DMRestoreStartReady()) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMRestoreWindows(attempt); });
        return;
    }
    if (DMActiveEngine() == DMEngineNone || (DMActiveEngine() == DMEngineAerial && !objc_getClass("AerialCore")) || (DMActiveEngine() == DMEngineMilkyWay && !DMMilkyWayLayer()) || (DMActiveEngine() == DMEngineZetsu && !DMZetsuInstalled())) {
        if (attempt < 30) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMRestoreWindows(attempt + 1); });
        else gWindowSaveOn = YES;
        return;
    }
    if (access(DMWindowStatePath().fileSystemRepresentation, F_OK) != 0) { DMMSWRecordsBeforeRestore(nil); gWindowSaveOn = YES; return; }   // (nothing saved: nothing to wait for)
    id lockMgr = DMSBManager("SBLockScreenManager");
    BOOL locked = [lockMgr respondsToSelector:NSSelectorFromString(@"isUILocked")] && ((BOOL (*)(id, SEL))objc_msgSend)(lockMgr, NSSelectorFromString(@"isUILocked"));
    // (dark, or behind the Lock Screen of an iPad without a passcode, which SpringBoard does not call locked: every saved app was started there, 677. As
    //  Stage Manager's restore asks it)
    BOOL asleep = !locked && (gDMScreenOff || DMCoverSheetShown());
    if (asleep) locked = YES;
    if (locked || gOverlay) {   // wait for the unlock (the state file is read only after it)
        // (performance audit P7: no file read while waiting, no polling with the screen off -- the lock-state and screen notifications wake it,
        // plus a 2 s look while the screen is on, for 20 min from the last of them. Then the looks rest, not the restore: gWindowSaveOn stays off,
        // so the saved windows are not written over while they wait -- RestoreGuard.h, 1)
        static CFTimeInterval waitStart = 0; static int generation = 0, tokLock = 0, tokBlank = 0;
        CFTimeInterval now = CACurrentMediaTime();
        if (!waitStart) waitStart = now;
        int mine = ++generation;
        void (^again)(void) = ^{ if (generation == mine && !gWindowSaveOn && !gRestoringWindows) { generation++; DMRestoreWindows(attempt + 1); } };
        if (!tokLock) {
            notify_register_dispatch("com.apple.springboard.lockstate", &tokLock, dispatch_get_main_queue(), ^(int t) { if (waitStart && !gWindowSaveOn && !gRestoringWindows) { waitStart = CACurrentMediaTime(); generation++; DMRestoreWindows(0); } });
            notify_register_dispatch("com.apple.springboard.hasBlankedScreen", &tokBlank, dispatch_get_main_queue(), ^(int t) { if (waitStart && !gWindowSaveOn && !gRestoringWindows) { waitStart = CACurrentMediaTime(); generation++; DMRestoreWindows(0); } });
        }
        // (asleep, not locked: two more looks right after a note, which can come a moment before the screen counts as on)
        if (MSBDRestoreLooksAgain(locked, gDMScreenOff, now - waitStart) || (asleep && now - waitStart < 5.0)) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((asleep && !gDMScreenOff && now - waitStart < 5.0 ? 0.25 : 2.0) * NSEC_PER_SEC)), dispatch_get_main_queue(), again);   // (unlocked, and only the Lock Screen still slides away: no note tells of its end, and 2 s of an empty desktop came after every respring, WIN-1)
        else if (!gDMScreenOff) DMLog(@"[restore] still locked after 20 min: looked at again when the iPad wakes or is unlocked");
        return;
    }
    // (the last start ended in the middle of a restore: a crash, or only a respring -- RestoreGuard.h, 2; asked before anything of the saved state is used)
    double markAt = 0;
    int ends = MSBDRestoreMarkRead(MSBD_RESTORE_MARK, &markAt), says = MSBDRestoreMarkSays(ends, ends >= 0 && DMRestoreCrashedAt(markAt), DMProcessAge());
    if (says == MSBDRestoreWait) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMRestoreWindows(attempt); });
        return;
    }
    NSDictionary *state = [NSDictionary dictionaryWithContentsOfFile:DMWindowStatePath()];
    DMRestoreLastFrames(state);   // (1.7.4 item 11: the green's places of the apps that were full screen)
    NSArray *wins = [state[@"windows"] isKindOfClass:[NSArray class]] ? state[@"windows"] : nil;
    {
        NSMutableArray<NSString *> *savedApps = [NSMutableArray array];
        for (NSDictionary *w in wins) if ([w isKindOfClass:[NSDictionary class]] && [w[@"bundle"] isKindOfClass:[NSString class]]) [savedApps addObject:w[@"bundle"]];
        DMMSWRecordsBeforeRestore(savedApps);   // (before their windows are made: one of another desktop is away from its first frame, DMMSWNewStage)
    }
    if (!wins.count) { gWindowSaveOn = YES; return; }
    // a start that crashed during the last restore skips it once (a crash loop must not repeat itself)
    if (says == MSBDRestoreSkip) {
        DMLog(@"[restore] skipped: the previous start crashed during a restore, or ended in one twice in a row");
        unlink(MSBD_RESTORE_MARK); gWindowSaveOn = YES; return;
    }
    if (ends >= 0) DMLog(@"[restore] the previous start ended during a restore, but without a crash (a respring): the windows are brought back again");
    MSBDRestoreMarkWrite(MSBD_RESTORE_MARK, ends + 1);
    gRestoringWindows = YES;
    gRestorePlan = [NSMutableDictionary dictionary]; gRestorePlaced = nil; gRestorePending = 0; gRestoreAskedFirst = 0; gRestoreLastAppeared = 0;
    gRestoreRefitTop = DMRefitTopWanted(1);   // (1.7.2 item 9)
    {   // (Menu Bar Size, 1.7.3: saved under a bar of another height -- not while the bar hides itself: the windows are at the top edge then, and auto-hide
        //  moves them with the bar)
        NSNumber *placed = [state[@"bar"] isKindOfClass:[NSNumber class]] ? state[@"bar"] : nil;
        gRestoreRefitSize = !DMAutoHideLayout() && MSBDMenuBarRefitWanted(placed ? placed.doubleValue : NAN, DMMenuBarHeight(), gDMBarSize);
        if (gRestoreRefitSize) DMLog([NSString stringWithFormat:@"[barsize] the saved windows were placed under the %@ bar, the bar is %.0f pt now: re-fitted under it",
                                      placed ? [NSString stringWithFormat:@"%.0f pt", placed.doubleValue] : @"Small", DMMenuBarHeight()]);
    }
    DMLog([NSString stringWithFormat:@"[restore] %lu windows to bring back", (unsigned long)wins.count]);
    {   // (the Dock's room they were placed for, F2: another answer of Automatically Hide and Show the Dock now -- switched while SpringBoard was not running,
        //  the crash guard's step at a start -- and each window saved in a layout comes back in that layout of the desktop as it is, DMRestoreStep)
        id room = state[@"dockAutoHide"];
        gDMWindowsRoomPending = [room isKindOfClass:[NSNumber class]] ? ([room boolValue] ? 1 : 0) : -1;
        if (DMDockRoomChangedSinceSave()) DMLog([NSString stringWithFormat:@"[restore] the windows were placed with the Dock %@, it %@ now: each one in a layout comes back in that layout of the desktop as it is",
                                                 gDMWindowsRoomPending ? @"hiding itself" : @"shown", gDMWindowsRoomPending ? @"shows" : @"hides itself"]);
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(120.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (gRestoringWindows) { gRestoringWindows = NO; gWindowSaveOn = YES; gDMWindowsRoomPending = -1; unlink(MSBD_RESTORE_MARK); DMLog(@"[restore] gave up after 120 s"); DMRestoreUnveilAll(@"the restore gave up"); } });
    DMRestoreStep(wins, 0, state, 0);
}
// LIVE-REPORTED BUG (2026-09-23): a menu left open across a real device rotation can keep showing the PREVIOUS orientation's turn until it is
// dismissed and reopened, rather than following the rotation as it happens. Root cause: DMMenuHost() (the function that computes gMenuRotator's
// pivot/transform for the current orientation, a few hundred lines below) is only ever called at the moment a menu is OPENED -- from DMHostFor(),
// itself only called from DMOpenMenu/DMPresentMenu et al. Nothing calls it again while a menu is already showing, so gMenuRotator's transform is a
// one-time snapshot of whatever orientation was current at open time, never revisited. This is a different bug from the two fixed earlier tonight
// (the pivot math and the ambiguous-accelerometer fallback in DMRealInterfaceOrientation): those govern what DMMenuHost() computes WHEN IT RUNS;
// this one is about it never running again while a menu is already up. DMRealInterfaceOrientation() itself was checked and is not at fault here --
// it always re-reads live state and only falls back to its own remembered value when the live reading is genuinely ambiguous, so it is not silently
// masking a fresh confident reading; the gap is architectural, not a caching bug in that function.
// The fix here does not try to reposition an already-open menu's panel for the new orientation live (the panel's on-screen position was computed
// from where its button was at open time, in the OLD orientation's coordinate space; recomputing that correctly for every menu/dialog type this
// file can show -- Edit/Go/Window/Audio/App menus, About, Force Quit, confirm dialogs -- would be a much larger, riskier change for comparatively
// little benefit). Instead, exactly like a real rotation-driven layout change dismisses an open menu in other systems, this closes the menu the
// moment the orientation it was built for stops matching the live one, rather than ever showing it turned wrong. Cheap and safe to run on every
// 0.2 s tick (DMSyncWindowsForLibraryBody, below): DMRealInterfaceOrientation() and the "turned" check are pure reads, and DMCloseOverlay() is the
// same normal, animated close already used for every other way a menu closes.
// Bug (0.27.7-32: "the issue persists"): this check used to bail out unless the menu window was in the "turned" state AND the open menu had
// been built in gMenuRotator. Live log on iPad 2 showed a menu opened, the device turned twice, and no close: whenever the menu was opened while the
// window was NOT turned, DMMenuHost() set gMenuRotatorBuiltForOrientation to 0, and once the device turned the window's state flipped under the open
// menu anyway -- so the common case never reached the comparison. DMMenuHost() now records the orientation AND the screen size for every menu it
// hosts, turned or not, and any change in either while the menu is open closes it. The orientation reading must disagree on two ticks in a row
// (0.4 s) before closing, so a single momentary reading can't close a menu the user is still using; a change in the screen's own shape is
// unambiguous and closes at once.
static void DMCloseMenuIfOrientationStale(void) {
    static int mismatchTicks = 0;
    if (!gOverlay || !gMenuWindow || gMenuRotatorBuiltForOrientation == 0) { mismatchTicks = 0; return; }
    CGSize screen = [UIScreen mainScreen].bounds.size;
    BOOL screenChanged = gMenuBuiltForScreen.width > 1.0 && (fabs(screen.width - gMenuBuiltForScreen.width) > 1.0 || fabs(screen.height - gMenuBuiltForScreen.height) > 1.0);
    // iPadOS 15: the menu window turns with the screen itself, so a landscape left <-> right turn keeps every menu upright and in place; a turn to
    // the other shape moved the titles on the right away from their open menu (layering audit F3), so only the change of shape closes it here.
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 16 && !screenChanged) { mismatchTicks = 0; return; }
    long orientation = DMRealInterfaceOrientation();
    if (orientation == gMenuRotatorBuiltForOrientation && !screenChanged) { mismatchTicks = 0; return; }
    if (!screenChanged && ++mismatchTicks < 2) return;
    DMLog([NSString stringWithFormat:@"[menuhost] orientation changed from %ld to %ld (screen %@ -> %@) while a menu was open -- closing it instead of leaving it showing the old turn",
           gMenuRotatorBuiltForOrientation, orientation, NSStringFromCGSize(gMenuBuiltForScreen), NSStringFromCGSize(screen)]);
    mismatchTicks = 0;
    gMenuRotatorBuiltForOrientation = 0;
    DMCloseOverlay();
}
// Aerial 5.0 on iOS 15 (M1): its window layer (AerialWindow) answers -autorotates NO and, with "Use New Rotation Method" off (the only value
// that draws correctly on iOS 15), Aerial's own rotation code never turns it on this iOS. After a turn the layer kept the old orientation, so
// every window was drawn sideways in portrait (requested: "the windows stay in landscape"), and upside down after a landscape-left <-> right turn.
// Measured live (rawshot): UIKit's own window rotation call _setRotatableViewOrientation:updateStatusBar:duration:force: (a UIWindow method,
// nothing of Aerial's is hooked or called) turns the layer to SpringBoard's interface orientation and the windows are drawn upright again.
// Checked every 0.2 s tick, before the relayout, so it also covers turns that keep the screen size (landscape left <-> right).
static BOOL DMAerial5SyncLayerOrientation(void) {
    // (also Aerial 3.0 on iOS 15, 2026-09-24 Phase 2: the same thing was measured there -- after a turn to landscape its window layer kept portrait bounds,
    // Aerial's own _adjustStageToFitScreenIfNeeded then squeezed every window into the same 293 x 794 frame, drawn sideways; debug off switch for 3.0:
    // /tmp/msb-a3-norotate)
    if ((gAerialFlavor != 5 && gAerialFlavor != 3) || DMActiveEngine() != DMEngineAerial) return NO;
    if (gAerialFlavor == 3 && DMTestFlag("/tmp/msb-a3-norotate")) return NO;
    static int ios16 = -1;
    if (ios16 < 0) ios16 = [[NSProcessInfo processInfo] isOperatingSystemAtLeastVersion:(NSOperatingSystemVersion){16, 0, 0}] ? 1 : 0;
    if (ios16 || DMTestFlag("/tmp/msb-a5-norotate")) return NO;
    id app = [UIApplication sharedApplication];
    SEL activeSel = NSSelectorFromString(@"activeInterfaceOrientation"), haveSel = NSSelectorFromString(@"_windowInterfaceOrientation");
    SEL rotSel = NSSelectorFromString(@"_setRotatableViewOrientation:updateStatusBar:duration:force:"), busySel = NSSelectorFromString(@"isRotating");
    if (![app respondsToSelector:activeSel]) return NO;
    long want = ((long (*)(id, SEL))objc_msgSend)(app, activeSel);
    if (want < 1 || want > 4) return NO;
    BOOL turned = NO;
    // the window layer, and Aerial's keyboard window (same story: it kept the orientation SpringBoard started in, so the on-screen keyboard in a window
    // was drawn sideways after a turn -- our keyboard-host fix, DMFixKeyboardHostIOS15, expects that window to be turned with the screen)
    for (UIWindow *w in DMAllWindows()) {
        NSString *cls = NSStringFromClass([w class]);
        if (![cls isEqualToString:@"AerialWindow"] && ![cls isEqualToString:@"AerialKeyboardWindow"]) continue;
        // hardware keyboard attached: its keyboard window (the input bar / pill) is left exactly as before -- only the on-screen keyboard was tested here
        if ([cls isEqualToString:@"AerialKeyboardWindow"] && DMHardwareKeyboardAttached()) continue;
        if (![w respondsToSelector:haveSel] || ![w respondsToSelector:rotSel]) continue;
        long have = ((long (*)(id, SEL))objc_msgSend)(w, haveSel);
        if (want == have) continue;
        if ([w respondsToSelector:busySel] && ((BOOL (*)(id, SEL))objc_msgSend)(w, busySel)) continue;
        ((void (*)(id, SEL, long, BOOL, double, BOOL))objc_msgSend)(w, rotSel, want, NO, 0.3, YES);
        DMLog([NSString stringWithFormat:@"[aerial5] %@ turned from orientation %ld to %ld (frame now %@)", [cls isEqualToString:@"AerialWindow"] ? @"window layer" : @"keyboard window", have, want, NSStringFromCGRect(w.frame)]);
        turned = YES;
    }
    return turned;
}
// The on-screen keyboard is ONE shared scene (com.apple.UIKit.remote-keyboard); its picture (a _UIScenePresentationView) sits inside whichever
// _UIKeyboardLayerHostView is "paired" with it: SpringBoard's own host for the full-screen app (in SBMainSwitcherWindow, level 5) or the one Aerial
// makes in AerialKeyboardWindow (level 1052) for an app in a window. Returns the host holding the picture now (nil: no keyboard picture anywhere).
static UIView *DMKeyboardPresentingHost(void) {
    for (UIWindow *w in DMAllWindows()) {
        NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
        while (stack.count) {
            UIView *v = stack.lastObject; [stack removeLastObject];
            if ([NSStringFromClass([v class]) isEqualToString:@"_UIScenePresentationView"]) {
                id scene = nil; @try { scene = [v valueForKey:@"scene"]; } @catch (id e) {}
                NSString *ident = [scene respondsToSelector:NSSelectorFromString(@"identifier")] ? [scene valueForKey:@"identifier"] : nil;
                if ([ident containsString:@"keyboard"])
                    for (UIView *up = v.superview; up && up != w; up = up.superview)
                        if ([NSStringFromClass([up class]) isEqualToString:@"_UIKeyboardLayerHostView"]) return up;
                continue;   // (nothing of interest inside another scene's picture)
            }
            [stack addObjectsFromArray:v.subviews];
        }
    }
    return nil;
}
MSBD_WINDOW_CORE_SHARED id DMKeyboardHostOwningScene(UIView *host) {   // the app scene a keyboard host view was made for (read-only ivar)
    Ivar iv = host ? class_getInstanceVariable([host class], "_owningScene") : NULL;
    return iv ? object_getIvar(host, iv) : nil;
}
static id DMKeyboardFocusController(void) {
    id ws = DMCall(objc_getClass("SBMainWorkspace"), @"sharedInstance");
    return [ws respondsToSelector:NSSelectorFromString(@"keyboardFocusController")] ? DMCall(ws, @"keyboardFocusController") : nil;
}
// Reported bug (2026-09-24, M1, iOS 15, Aerial 5.0): Notes typing in a window over full-screen Safari, the iPad is turned -> the keyboard ends up BEHIND
// the Notes window until the text field is tapped again. Measured (kbfocus trigger): on every turn SpringBoard's keyboard focus controller re-picks the
// full-screen app (Safari) as the keyboard focus target -- it knows nothing about Aerial's windows. The on-screen keyboard still belongs to Notes, but the
// next time the keyboard scene re-evaluates its host (a relayout, sometimes a second or two later, sometimes never), it pairs with the focused scene's
// host: SpringBoard's own one in SBMainSwitcherWindow (level 5), under the windows (seen in the log of the owner's session: the picture moved there after
// each turn; twice Aerial took it back 1.4-2.4 s later, the third time never). A tap in the field fixed it because a tap requests focus for Notes.
// So after a turn, when the focus moved from a window's app to the full-screen app behind the windows and nobody has tapped that app, focus is requested
// back for the window's scene, exactly as a tap would (-[SBWorkspaceKeyboardFocusController userFocusRequestForScene:reason:]). Nothing of Aerial's is
// touched. It does not depend on the keyboard being up: SpringBoard's own keyboard measurement (gSoftKeyboardH) reads 3 pt for seconds after such a
// turn although Notes' keyboard is still showing, and the window that had the focus before a turn should keep it anyway (a hardware keyboard too).
static NSString *DMBundleOfSceneID(id scene) {   // "sceneID:com.apple.reminders-<UUID>" / "...-default" -> the bundle id
    NSString *ident = nil; @try { ident = scene ? [scene valueForKey:@"identifier"] : nil; } @catch (id e) {}   // (KVC on a private class: guarded)
    if (![ident isKindOfClass:[NSString class]] || ![ident hasPrefix:@"sceneID:"]) return nil;
    NSString *rest = [ident substringFromIndex:8];
    if ([rest hasSuffix:@"-default"]) return [rest substringToIndex:rest.length - 8];
    if (rest.length > 37 && [rest characterAtIndex:rest.length - 37] == '-') return [rest substringToIndex:rest.length - 37];
    return nil;
}
// Keyboard Phase (iPad 2, iOS 16, hardware keyboard): a window brought to the front WITHOUT a tap in it (Cmd-Tab, a Spotlight result, a Dock icon,
// our menus) did not get SpringBoard's keyboard focus: the keys went on to the window that had it before (seen: Return after Cmd-Tab to Safari
// reached Clock behind it and opened its "Edit Alarm" sheet). A tap gives focus by itself; for the other ways, when the front window's app changes
// and within 1.5 s the keyboard focus still sits on another app, focus is asked for the front window's scene once -- what a tap in it would do.
// Only while a hardware keyboard is attached (the on-screen keyboard's behaviour without one is left exactly as it was).
static void DMKeyboardFocusFollowsFrontWindow(void) {
    static NSString *lastFront = nil; static CFTimeInterval changedAt = 0; static BOOL asked = NO;
    if (DMTestFlag("/tmp/msb-nokbfollow")) return;
    NSString *front = [DMActiveApp() bundleIdentifier] ?: @"";
    CFTimeInterval now = CACurrentMediaTime();
    if (![front isEqualToString:lastFront ?: @""]) { lastFront = front; changedAt = now; asked = NO; }
    if (asked || now - changedAt > 1.5 || now - changedAt < 0.25 || !front.length || !DMHasWindowFor(front)) return;
    if (!DMHardwareKeyboardAttached() || DMSpotlightShown()) return;
    UIView *st = DMStageForBundle(front);
    if (DMActiveEngine() != DMEngineZetsu && (!st || st.hidden || DMStageMinimized(st))) return;
    id kfc = DMKeyboardFocusController();
    id focused = [kfc respondsToSelector:NSSelectorFromString(@"externalSceneWithFocus")] ? DMCall(kfc, @"externalSceneWithFocus") : nil;
    NSString *fb = DMBundleOfSceneID(focused);
    if ([fb isEqualToString:front]) { asked = YES; return; }
#if MSBD_EXT15
    if (DM_EXT15 && [focused respondsToSelector:NSSelectorFromString(@"settings")] && MSBExt15SettingsOnOtherDisplay(DMCall(focused, @"settings"))) { asked = YES; return; }   // (the keyboard is with a window on the iPadOS 15 TV desktop: the iPad's front window must not take it away)
#endif
    // (focus on SpringBoard itself -- nothing: the window in front asks for it unless something of SpringBoard's has the keys (Spotlight, a menu,
    //  the desktop...), FrontWindowKeys.h, 385: the gate's ask when the app came to the front (DMKeyboardFocusBehindWindows) was taken back by
    //  SpringBoard's own late pass. A banner's scene or another non-app scene: left alone, as before)
    if (!fb.length) { if (!focused && [kfc respondsToSelector:NSSelectorFromString(@"externalSceneWithFocus")] && DMFrontWindowTakesKeys(front, nil, @"the front window takes the keyboard back from SpringBoard")) asked = YES; return; }
    id scene = DMSceneForBundle(front);
    if (!scene) return;
    SEL req3 = NSSelectorFromString(@"userFocusRequestForScene:reason:completion:"), req2 = NSSelectorFromString(@"userFocusRequestForScene:reason:");
    asked = YES;
    if ([kfc respondsToSelector:req3]) ((void (*)(id, SEL, id, id, id))objc_msgSend)(kfc, req3, scene, @"MacStatusBar: the front window takes the keyboard", nil);
    else if ([kfc respondsToSelector:req2]) ((void (*)(id, SEL, id, id))objc_msgSend)(kfc, req2, scene, @"MacStatusBar: the front window takes the keyboard");
    else return;
    DMLog([NSString stringWithFormat:@"[kbfocus] %@ came to the front without a tap (keyboard focus was on %@): focus given to its window", front, fb]);
}
// The window in front asks for SpringBoard's keyboard focus, as a click in it would, when the keys went where they must not stay: to an app the gate
// keeps behind (behind: its list) or to SpringBoard itself while nothing of SpringBoard's own wants them -- the rule: FrontWindowKeys.h, Mac-tested
// (385). Only with a hardware keyboard, with the window shown (not for the Stage Manager engine: its windows are SpringBoard's own). YES when asked.
#include "FrontWindowKeys.h"
MSBD_INTERNAL BOOL MSBDCoreDesktopHasKeysNow(void);   // (StatusBar.x: the desktop was clicked last, or a name or a note is typed on it)
MSBD_INTERNAL BOOL MSBDCoreDeskSBTextInputTypingBut(UIWindow *skip, UIResponder *except);   // (StatusBar.x: a text field of SpringBoard's has the typing)
static BOOL DMSpringBoardKeepsKeys(void) {   // (something of SpringBoard's own has the hardware keys now: left with it)
    static BOOL (*downloads)(void); static BOOL looked = NO;   // (the Dock's Downloads panel holds them while it is open: dock/Downloads.m, found with dlsym)
    if (!looked) { looked = YES; downloads = (BOOL (*)(void))dlsym(RTLD_DEFAULT, "MSBDDownloadsPanelShown"); }
    return !DMScreenOnAndUnlocked() || DMSwitcherVisible() || DMCoverSheetShown() || gMSWOpen || DMControlCenterActive() || DMSpotlightShown()
        || DMLibraryVisible() || gOverlay || (gMenuWindow && !gMenuWindow.hidden) || gDockMenuOpen || DMDesktopTypingNow() || MSBDCoreDesktopHasKeysNow()
        || (downloads && downloads())
        || DMNativeActiveApp() || MSBDCoreDeskSBTextInputTypingBut(nil, nil);   // (a banner's reply, a folder's name: the desktop gave its keys back for the click there, and the window in front took them, 696)
}
static BOOL DMFrontWindowTakesKeys(NSString *active, NSSet<NSString *> *behind, NSString *why) {
    if (!active.length || DMSMEngine() || !DMHardwareKeyboardAttached()) return NO;
    id kfc = DMKeyboardFocusController();
    SEL s = NSSelectorFromString(@"externalSceneWithFocus");
    BOOL readable = kfc && MSBDFocusHas(kfc, s, @"@@:");
    id focused = readable ? ((id (*)(id, SEL))objc_msgSend)(kfc, s) : nil;
    NSString *holder = DMBundleOfSceneID(focused);
    if (focused && !holder.length) return NO;   // (a scene that is not an app's: left alone, as the follow above does)
    if (!MSBDFrontWindowAsksKeys(active, readable, holder, behind, YES, !holder.length && DMSpringBoardKeepsKeys())) return NO;
    UIView *st = DMStageForBundle(active);
    if (DMActiveEngine() != DMEngineZetsu && (!st || st.hidden || DMStageMinimized(st))) return NO;   // (its window shown, as the follow above)
    if (!DMKBUserFocusRequest(kfc, DMKBSceneForApp(active), @"MacStatusBar: the window in front takes the keyboard")) return NO;
    DMLog([NSString stringWithFormat:@"[kbfocus] %@: the keys were with %@, not the window in front: focus asked for its window (%@)", active, holder.length ? holder : @"SpringBoard", why]);
    return YES;
}
// The windows behind the active one cannot take the hardware keyboard (1.7.1 item 9; the rule: KeyboardBehind.h, Mac-tested). KT (M1, 15.6.1, Aerial,
// Magic Keyboard): Amazon's window typing, Settings opened as a window from the Dock, a click in Settings' search field -- the typing stayed with
// Amazon. Measured (kbtrace / kbfocus, 30 Oct): Settings' field asked the keyboard arbiter for the keys, Amazon asked again 60-200 ms later and
// SpringBoard gave them back to it, each time (its search screen puts its field back whenever it goes -- Esc put it away, it was back at once); our
// focus request for the window that came to the front (above) was taken back the same way. Settings and Maps let go when another window takes the keys;
// Amazon does not. SpringBoard's own focus policy is told instead: the scene of every window whose app is not the active one gets a "prevent focus"
// assertion (-[SBWorkspaceKeyboardFocusController preventFocusForSceneWithIdentityToken:reason:], one each, kept in the controller's own compound
// assertion), given back when the window comes to the front or goes, when the hardware keyboard goes, or when the engine stops. A window behind is
// clicked to the front first (its first touch only raises it: DMFocusCatcher), then it types -- like an app that is not active on a Mac. iPadOS
// 15-18 (every call type-checked; 1.7.4 item 2: 16-18 too, see DMKeyboardFocusBehindWindows); not the Stage Manager engine (SpringBoard's own windows).
// Debug /tmp/msb-nokbbehind = before (no assertions).
#include "KeyboardBehind.h"
static NSMutableDictionary<NSString *, id> *gKBBehind;   // scene identifier -> its prevent-focus assertion
static NSString *gKBBehindLastActive;          // (the active app at the last pass: a change is when the app at the front is looked at)
// The keyboard arbiter works on its own serial queue, not the main thread (com.apple.UIKit.keyboard-arbiter: SpringBoard's crash reports, M1 7 Oct
// and iPad 2 4 Oct): the gate's hooks below run there, while the list they read is made on the main thread. So what both sides share is kept
// under one lock, and the arbiter's clients are read on its own queue only (DMKBClientWantsKeys) -- never from the main thread, where the arbiter
// can change its client list under the reader.
#include <os/lock.h>
static os_unfair_lock gKBGateLock = OS_UNFAIR_LOCK_INIT;
static NSSet<NSString *> *gKBBehindBundles;   // (lock) the apps of those windows (the keyboard arbiter's gate below)
static NSString *gKBActiveBundle;              // (lock) the active app when the list was made (the gate's other half: its requests take the keys)
static NSMutableSet<NSString *> *gKBHeldBack;  // (lock) apps whose keyboard request or on-screen keyboard the gate held back: given the keys when they come to the front
static __weak id gKBArbiter;                   // (SpringBoard's keyboard arbiter, as the gate saw it: its clients' state, DMKeyboardFocusBehindWindows)
static void DMKBSetGateList(NSSet<NSString *> *behind, NSString *active) {   // (main thread)
    os_unfair_lock_lock(&gKBGateLock);
    gKBBehindBundles = behind; gKBActiveBundle = active;
    os_unfair_lock_unlock(&gKBGateLock);
}
static void DMKBGateList(NSSet<NSString *> * __strong *behind, NSString * __strong *active) {   // (either side: the list as it is now)
    os_unfair_lock_lock(&gKBGateLock);
    *behind = gKBBehindBundles; *active = gKBActiveBundle;
    os_unfair_lock_unlock(&gKBGateLock);
}
static void DMKBHoldBack(NSString *b) {   // (the arbiter's queue: the gate held this app's keyboard back)
    os_unfair_lock_lock(&gKBGateLock);
    if (!gKBHeldBack) gKBHeldBack = [[NSMutableSet alloc] init];
    [gKBHeldBack addObject:b];
    os_unfair_lock_unlock(&gKBGateLock);
}
static BOOL DMKBTakeHeldBack(NSString *b) {   // (main thread: whether the gate held this app back; it is off the set after)
    os_unfair_lock_lock(&gKBGateLock);
    BOOL had = b && [gKBHeldBack containsObject:b];
    if (had) [gKBHeldBack removeObject:b];
    os_unfair_lock_unlock(&gKBGateLock);
    return had;
}
static void DMKBClearHeldBack(void) {   // (main thread)
    os_unfair_lock_lock(&gKBGateLock);
    [gKBHeldBack removeAllObjects];
    os_unfair_lock_unlock(&gKBGateLock);
}
static BOOL DMKBGateHolds(void) {   // (main thread: the gate still has a list of apps behind, or apps it held back)
    os_unfair_lock_lock(&gKBGateLock);
    BOOL holds = gKBBehindBundles.count || gKBHeldBack.count;
    os_unfair_lock_unlock(&gKBGateLock);
    return holds;
}
static dispatch_queue_t DMKBArbiterQueue(id arb) {   // the arbiter's own queue (its _queue, an object set once when it starts), or nil
    Ivar iv = arb ? class_getInstanceVariable(object_getClass(arb), "_queue") : NULL;
    const char *enc = iv ? ivar_getTypeEncoding(iv) : NULL;
    id q = enc && enc[0] == '@' ? object_getIvar(arb, iv) : nil;
    Class qc = objc_getClass("OS_dispatch_queue");
    return q && qc && [q isKindOfClass:qc] ? (dispatch_queue_t)q : nil;
}
static BOOL DMKBClientWantsKeys(id arb, NSString *bundle) {   // (on the arbiter's queue only) that app's keyboard client wants the keys and is not the active one
    SEL hb = NSSelectorFromString(@"handlerForBundleID:"), ws = NSSelectorFromString(@"wantedState");
    id h = MSBDFocusHas(arb, hb, @"@@:@") ? ((id (*)(id, SEL, id))objc_msgSend)(arb, hb, bundle) : nil;
    if (!h || !MSBDFocusHas(h, @selector(active), @"B@:") || !MSBDFocusHas(h, ws, @"Q@:")) return NO;
    return !((BOOL (*)(id, SEL))objc_msgSend)(h, @selector(active)) && ((unsigned long long (*)(id, SEL))objc_msgSend)(h, ws) != 0;
}
// The keyboard arbiter's gate (device finding, M1 30 Oct, with the assertions alone): Amazon asks for the keyboard again at every touch in another
// window (60-200 ms after it, or just before the touched app asks), and while SpringBoard's policy now kept the focus off Amazon, its request,
// passed on, still took the touched app's field out of typing -- Settings' search field showed no cursor and got no keys (focus on Settings,
// keys nowhere). So a request from an app whose windows are all behind the active one is not passed on to the arbiter at all
// (-[_UIKeyboardArbiter handlerRequestedFocus:shouldStealKeyboard:], SpringBoard's half of the apps' keyboard requests; type-checked). Clicked to
// the front, the app asks again (or the front window's focus request above gives it the keys).
static void (*o_KBArbiterRequest)(id, SEL, id, BOOL);
// And the other half (device finding, M1 30 Oct, with the request gate): the active window's field asked politely (steal 0) while the app behind
// still had its keyboard up -- Amazon's search field never lets go --, so the arbiter left the keyboard with Amazon and told Settings so, and Settings'
// field gave up its typing at once (-[_UIRemoteKeyboards didHandleKeyboardChange:...] -> -resignFirstResponder, 0.1 s after it began; traced). A
// request of the active app while the keyboard is shown for an app behind it takes the keyboard (steal 1: what SpringBoard's own focus request for
// a tapped app asks), as a click in the active window does on a Mac. Only then: the arbiter's own presenter is asked (type-checked).
static NSString *DMKBPresentingBundle(id arbiter) {   // (on the arbiter's queue: from its request hook)
    SEL pp = NSSelectorFromString(@"presentingKeyboardProcessIdentifier"), hp = NSSelectorFromString(@"handlerForPID:");
    if (!MSBDFocusHas(arbiter, pp, @"i@:") || !MSBDFocusHas(arbiter, hp, @"@@:i")) return nil;
    int pid = ((int (*)(id, SEL))objc_msgSend)(arbiter, pp);
    id h = pid > 0 ? ((id (*)(id, SEL, int))objc_msgSend)(arbiter, hp, pid) : nil;
    NSString *b = [h respondsToSelector:NSSelectorFromString(@"bundleIdentifier")] ? DMCall(h, @"bundleIdentifier") : nil;
    return [b isKindOfClass:[NSString class]] ? b : nil;
}
static void DMKBArbiterRequest(id self, SEL _cmd, id handler, BOOL steal) {   // (on the arbiter's queue)
    gKBArbiter = self;
#if DEBUG
    static dispatch_once_t where; dispatch_once(&where, ^{ DMLog([NSString stringWithFormat:@"[kbbehind] the arbiter's requests come on %s (main thread %d)", dispatch_queue_get_label(DISPATCH_CURRENT_QUEUE_LABEL), pthread_main_np()]); });
#endif
    NSSet<NSString *> *behind = nil; NSString *active = nil;
    DMKBGateList(&behind, &active);
    if (behind.count) {
        NSString *b = [handler respondsToSelector:NSSelectorFromString(@"bundleIdentifier")] ? DMCall(handler, @"bundleIdentifier") : nil;
        if ([b isKindOfClass:[NSString class]] && [behind containsObject:b]) {
            static CFTimeInterval windowAt = 0; static int told = 0;
            if (CACurrentMediaTime() - windowAt > 60.0) { windowAt = CACurrentMediaTime(); told = 0; }
            if (told++ < 12) DMLog([NSString stringWithFormat:@"[kbbehind] %@ asked for the keyboard from behind (steal %d): not passed on", b, steal]);
            DMKBHoldBack(b);
            return;
        }
        if (!steal && [b isKindOfClass:[NSString class]] && [b isEqualToString:active]) {
            NSString *presenting = DMKBPresentingBundle(self);
            if (presenting && [behind containsObject:presenting]) {
                steal = YES;
                DMLog([NSString stringWithFormat:@"[kbbehind] %@ (the active app) asked for the keyboard while %@ behind it had it: it takes it", b, presenting]);
            }
        }
    }
    o_KBArbiterRequest(self, _cmd, handler, steal);
}
// And the keyboard an app behind puts on screen itself (device finding, M1 30 Oct, traced in Amazon: its search field refuses
// -resignFirstResponder -- NO to UIKit's own resign when another app took the keyboard, and to ours --, so its keyboard never goes; its
// keyboard reported itself on screen again within 0.2 s of Settings taking the keys, the arbiter made Amazon the presenting app again and told
// Settings, whose field then gave up its typing). A status from an app whose windows are all behind that says its keyboard is on screen is not
// passed on (-[_UIKeyboardArbiter updateKeyboardStatus:fromHandler:], one-way, type-checked); a keyboard that goes off screen is. The app keeps
// its typing (as an inactive app does on a Mac); brought to the front, its next status passes and the front window's focus request gives it
// the keys back.
static void (*o_KBArbiterStatus)(id, SEL, id, id);
static void DMKBArbiterStatus(id self, SEL _cmd, id status, id handler) {   // (on the arbiter's queue)
#if DEBUG
    static dispatch_once_t where; dispatch_once(&where, ^{ DMLog([NSString stringWithFormat:@"[kbbehind] the arbiter's keyboard statuses come on %s (main thread %d)", dispatch_queue_get_label(DISPATCH_CURRENT_QUEUE_LABEL), pthread_main_np()]); });
#endif
    NSSet<NSString *> *behind = nil; NSString *active = nil;
    DMKBGateList(&behind, &active);
    if (behind.count) {
        NSString *b = [handler respondsToSelector:NSSelectorFromString(@"bundleIdentifier")] ? DMCall(handler, @"bundleIdentifier") : nil;
        SEL on = NSSelectorFromString(@"keyboardOnScreen");
        if ([b isKindOfClass:[NSString class]] && [behind containsObject:b] && MSBDFocusHas(status, on, @"B@:") && ((BOOL (*)(id, SEL))objc_msgSend)(status, on)) {
            static CFTimeInterval windowAt = 0; static int told = 0;
            if (CACurrentMediaTime() - windowAt > 60.0) { windowAt = CACurrentMediaTime(); told = 0; }
            if (told++ < 12) DMLog([NSString stringWithFormat:@"[kbbehind] %@ put its keyboard on screen from behind: not passed on", b]);
            DMKBHoldBack(b);
            return;
        }
    }
    o_KBArbiterStatus(self, _cmd, status, handler);
}
static void DMKBArbiterGateInit(void) {
    static BOOL done; if (done) return; done = YES;
    Class arb = objc_getClass("_UIKeyboardArbiter");
    SEL s = NSSelectorFromString(@"handlerRequestedFocus:shouldStealKeyboard:");
    Method m = arb ? class_getInstanceMethod(arb, s) : NULL;
    if (!m || strcmp(method_getTypeEncoding(m), "v28@0:8@16B24") != 0 || !MSBDFocusHas(DMKeyboardFocusController(), NSSelectorFromString(@"preventFocusForSceneWithIdentityToken:reason:"), @"@@:@@")) {
        DMLog([NSString stringWithFormat:@"[kbbehind] the keyboard arbiter's requests: %s (no gate)", m ? method_getTypeEncoding(m) : "not there"]); return;
    }
    o_KBArbiterRequest = (void (*)(id, SEL, id, BOOL))method_getImplementation(m);   // (set before the hook goes in: the arbiter's queue may call it meanwhile)
    MSHookMessageEx(arb, s, (IMP)DMKBArbiterRequest, (IMP *)&o_KBArbiterRequest);
    SEL st = NSSelectorFromString(@"updateKeyboardStatus:fromHandler:");
    Method sm = class_getInstanceMethod(arb, st);
    if (sm && !strcmp(method_getTypeEncoding(sm), "v32@0:8@16@24")) {
        o_KBArbiterStatus = (void (*)(id, SEL, id, id))method_getImplementation(sm);
        MSHookMessageEx(arb, st, (IMP)DMKBArbiterStatus, (IMP *)&o_KBArbiterStatus);
    }
    DMLog([NSString stringWithFormat:@"[kbbehind] the keyboard arbiter's requests are gated: a window behind the active one cannot ask for the keys (its keyboard's on-screen status: %@)", sm ? @"gated too" : @"not there"]);
}
// SpringBoard's own focus request for a scene, what a tap in it makes: -userFocusRequestForScene:reason: on iPadOS 15, the variant with a completion
// on 16-18 (the 2-argument call is gone there: the give-back below did nothing on 16). Type-checked; NO when neither fits. (18.5 takes the string
// reason only for its log -- disassembled, release-1.6.0-18.md.)
static BOOL DMKBUserFocusRequest(id kfc, id scene, NSString *why) {
    SEL req2 = NSSelectorFromString(@"userFocusRequestForScene:reason:"), req3 = NSSelectorFromString(@"userFocusRequestForScene:reason:completion:");
    if (!scene) return NO;
    if (MSBDFocusHas(kfc, req2, @"v@:@@")) { ((void (*)(id, SEL, id, id))objc_msgSend)(kfc, req2, scene, why); return YES; }
    if (MSBDFocusHas(kfc, req3, @"v@:@@@?")) { ((void (*)(id, SEL, id, id, id))objc_msgSend)(kfc, req3, scene, why, nil); return YES; }
    return NO;
}
// The scene of an app's window in front: the window's scene as we know it, else FrontBoard's for the app (an app whose scene our settings hook has
// not seen yet: Clock opened after a respring had none, iPad 2, 1.7.4).
static id DMKBSceneForApp(NSString *app) {
    return app.length ? (DMSceneForBundle(app) ?: DMFrontBoardSceneForBundle(app)) : nil;
}
static void DMKBGiveBack(NSString *app) {   // (main thread) the app in front gets back the keys its field kept: SpringBoard's own focus request for its scene, as a tap
    // (only with a hardware keyboard, the one the gate is for. Without one, the request put the app's on-screen keyboard up when it came to the
    //  front without a tap in its field, which an iPad does not do: after a keyboard had been attached and removed, an app whose field keeps the
    //  keyboard (Amazon's search), or one the gate held back while the keyboard was there -- 1.8.7.4, audit L52 of 1.8.7.2. Asked when the
    //  request is made: the arbiter's answer comes a moment after the pass)
    if (!DMHardwareKeyboardAttached()) return;
    if (!DMKBUserFocusRequest(DMKeyboardFocusController(), DMKBSceneForApp(app), @"MacStatusBar: the window in front gets back the keyboard it had")) return;
    DMLog([NSString stringWithFormat:@"[kbbehind] %@ is in front again: the keyboard it had is given back", app]);
}
MSBD_WINDOW_CORE_SHARED void DMKeyboardFocusBehindWindows(void) {
    id kfc = DMKeyboardFocusController();
    SEL prevent = NSSelectorFromString(@"preventFocusForSceneWithIdentityToken:reason:");
    // (iPadOS 15-18, 1.7.4 item 2: every call below is there with the same types on 16.7.7 and 18.5 -- SpringBoard's controller / 18's coordinator
    //  and KeyboardArbiter's arbiter, read on the iPads; 16's give-back is the request with a completion, DMKBUserFocusRequest. Before 1.7.4 only 15:
    //  16's give-back did nothing and 17/18 were thought to have no prevent call. Not the Stage Manager engine: its windows are SpringBoard's own,
    //  and there the window clicked takes the keys from a field behind that refuses to let go (18.5, test fixture) -- nothing to gate.)
    static long osMajor = -1; if (osMajor < 0) osMajor = [NSProcessInfo processInfo].operatingSystemVersion.majorVersion;
    BOOL can = osMajor >= 15 && osMajor <= 18 && kfc && MSBDFocusHas(kfc, prevent, @"@@:@@") && !DMSMEngine() && DMActiveEngine() != DMEngineNone && !gStockBar;
#if DEBUG
    if (DMTestFlag("/tmp/msb-nokbbehind")) can = NO;
#endif
    // (nothing to undo -- no assertion, no gate list, no app held back -- and nothing to do. The gate's list can be there with no assertion: one is
    //  taken only for a scene with an identifier and an identity token whose prevent call gave one; the pass below empties it, or the arbiter went
    //  on dropping those apps' keyboard requests after the engine changed, until a respring -- code review, 30 Oct)
    if (!can && !gKBBehind.count && !DMKBGateHolds()) return;
    // (no hardware keyboard: no window is kept from the keys (MSBDKeyboardBehind), so with nothing to undo there is nothing to do either. The
    //  windows are not walked -- the tick did it 5 times a second for nothing, ~0.34 ms each on the M1; 1.8.7.4, audit O3 of 1.8.7.2 --; only the
    //  active app is noted, as the pass below does (a keyboard attached later compares with it: an app in front all along did not come to the
    //  front), and the gate keeps its empty list)
    BOOL keyboard = DMHardwareKeyboardAttached();
    if (!keyboard && !gKBBehind.count && !DMKBGateHolds()) {
        NSString *active = (DMNativeActiveApp() || DMDesktopTypingNow()) ? nil : [DMActiveApp() bundleIdentifier];
        DMKBSetGateList(nil, [active copy]);
        gKBBehindLastActive = [active copy];
        return;
    }
    NSMutableArray<NSString *> *bundles = [NSMutableArray array];
    NSMutableDictionary<NSString *, NSMutableArray *> *scenesOf = [NSMutableDictionary dictionary];
    if (can) for (UIView *st in DMAerialStagesAll()) {   // (every desktop's windows: one on another desktop types no more than one behind)
        NSString *b = DMStageBundle(st);
#if MSBD_EXT15
        // (the iPadOS 15 TV desktop: an app living on the TV keeps its iPad window hidden, and a hidden window is "behind" here -- a window moved with
        //  Move to Display never got the keys, one opened from the TV's Dock did. On the TV it is its own display's window: not behind the iPad's)
        if (DM_EXT15 && MSBExt15BundleOnTV(b)) continue;
#endif
        id scene = b.length ? DMStageScene(st, b) : nil;
        if (!scene) continue;
        [bundles addObject:b];
        if (!scenesOf[b]) scenesOf[b] = [NSMutableArray array];
        [scenesOf[b] addObject:scene];
    }
    // (a window of ours in front -- Finder: none of the apps types; nor while the desktop types, a name or a sticky note in its own window over them,
    //  1.8.8.1: an app that keeps asking for the keys could pull them out of the note -- sticky-notes.md typing section 3)
    NSString *active = (DMNativeActiveApp() || DMDesktopTypingNow()) ? nil : [DMActiveApp() bundleIdentifier];
    NSSet<NSString *> *behind = MSBDKeyboardBehind(bundles, active, keyboard, can);
    {   // (the gate's list first: our own focus request below for an app coming to the front must not meet the list of before -- device check,
        //  M1 30 Oct: Settings made full screen over Maps had its keyboard request of ours dropped as "from behind" once)
        NSMutableSet *gate = [NSMutableSet set];
        if (can) for (NSString *b in behind) if (scenesOf[b].count) [gate addObject:b];
        if (gate.count) DMKBArbiterGateInit();
        DMKBSetGateList(gate.count ? [gate copy] : nil, [active copy]);
    }
    NSMutableDictionary<NSString *, id> *want = [NSMutableDictionary dictionary];   // scene identifier -> scene
    for (NSString *b in behind) for (id scene in scenesOf[b]) { NSString *sid = nil; @try { sid = [scene valueForKey:@"identifier"]; } @catch (id e) {} if ([sid isKindOfClass:[NSString class]]) want[sid] = scene; }
    if (!gKBBehind) gKBBehind = [NSMutableDictionary dictionary];
    for (NSString *sid in [gKBBehind.allKeys copy]) if (!want[sid]) {
        id a = gKBBehind[sid]; [gKBBehind removeObjectForKey:sid];
        if ([a respondsToSelector:@selector(invalidate)]) ((void (*)(id, SEL))objc_msgSend)(a, @selector(invalidate));
        DMLog([NSString stringWithFormat:@"[kbbehind] %@ may take the keyboard again (active %@)", sid, active ?: @"none"]);
    }
    // (an app at the front again whose field is still typing behind -- the gate held its keyboard back, or its keyboard client still wants the keys
    //  without being the arbiter's active one --: it gets the keys back the way a tap in it would give them, SpringBoard's own focus request for
    //  its scene; its keyboard comes back on screen. Device check, M1 30 Oct: Amazon brought back stayed "wants YES, active NO" without it.
    //  Only with a hardware keyboard (DMKBGiveBack), and with none the apps held back while one was attached are let go: 1.8.7.4, audit L52)
    BOOL inFront = active.length && ![behind containsObject:active], cameToFront = inFront && ![gKBBehindLastActive isEqualToString:active];
    gKBBehindLastActive = [active copy];
    if (inFront && DMKBTakeHeldBack(active)) DMKBGiveBack(active);
    else if (cameToFront) {   // (its keyboard client still wants the keys and is not the arbiter's active one: a field that kept typing behind, held
                              //  back or quiet -- asked on the arbiter's own queue, acted on here)
        id arb = gKBArbiter; dispatch_queue_t q = DMKBArbiterQueue(arb); NSString *app = [active copy];
        if (q) dispatch_async(q, ^{
            if (!DMKBClientWantsKeys(arb, app)) return;
            dispatch_async(dispatch_get_main_queue(), ^{
                NSSet<NSString *> *nowBehind = nil; NSString *nowActive = nil;
                DMKBGateList(&nowBehind, &nowActive);
                if ([gKBBehindLastActive isEqualToString:app] && ![nowBehind containsObject:app]) DMKBGiveBack(app);   // (still the app in front)
            });
        });
    }
    if (!can || !keyboard) DMKBClearHeldBack();
    for (NSString *sid in want) if (!gKBBehind[sid]) {
        id scene = want[sid], token = [scene respondsToSelector:NSSelectorFromString(@"identityToken")] ? DMCall(scene, @"identityToken") : nil, a = nil;
        if (!token) continue;
        @try { a = ((id (*)(id, SEL, id, id))objc_msgSend)(kfc, prevent, token, @"MacStatusBar: a window behind the active one"); } @catch (NSException *e) { a = nil; }
        if (!a) continue;
        gKBBehind[sid] = a;
        DMLog([NSString stringWithFormat:@"[kbbehind] %@ kept from the keyboard: a window behind the active app (%@)", sid, active ?: @"none"]);
    }
    // (385, FrontWindowKeys.h: an app come to the front whose window did not get the keys -- the app that had them is kept behind now and they
    //  went to SpringBoard, the click's own focus request having met this app's assertion of a moment before; an app with no text field never
    //  asks the arbiter, our Calculator -- asks for them, as a click in it would)
    if (cameToFront && can && keyboard) DMFrontWindowTakesKeys(active, behind, @"it came to the front");
}
// (the desktop gave its keys back -- a click in a window, or anywhere else off its icons: SpringBoard's focus lock it held for them is gone and
//  the keys must not stay with SpringBoard while a window is in front, 385; MSBDDesktopNotes.m DMDesktopKeysFocus)
static BOOL DMFrontWindowTakesKeysNow(NSString *why) {
    if (DMNativeActiveApp() || DMDesktopTypingNow()) return NO;   // (a window of ours active, or the desktop typing: the gate's "no app active")
    NSSet<NSString *> *behind = nil; NSString *gateActive = nil;
    DMKBGateList(&behind, &gateActive);
    return DMFrontWindowTakesKeys([DMActiveApp() bundleIdentifier], behind, why);
}
static void DMKeepKeyboardFocusOnWindowAfterTurn(void) {
    static int ios16 = -1;
    if (ios16 < 0) ios16 = [[NSProcessInfo processInfo] isOperatingSystemAtLeastVersion:(NSOperatingSystemVersion){16, 0, 0}] ? 1 : 0;
    if (DMActiveEngine() != DMEngineAerial || DMTestFlag("/tmp/msb-nokbfocusfix")) return;
    if (ios16) {
        // iPadOS 16 (iPad 2 cross-test): the same turn gives SpringBoard's keyboard focus to the full-screen app behind the windows, but here the
        // keyboard does not slip under the windows -- it goes away (the window's text field stays active, the keyboard is gone until tapped). So:
        // when a window's app had the keyboard up right before the turn, and within 4 s after it the focus sits on the full-screen front app and no
        // keyboard is showing, the focus is asked back for the window's scene, the way a tap in its field would (once per turn).
        static long last16 = 0; static CFTimeInterval turned16 = 0; static CGFloat kbSeen = 0, kbAtTurn = 0; static __weak id typer16 = nil; static BOOL asked16 = NO;
        long o16 = ((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"activeInterfaceOrientation"));
        CFTimeInterval t = CACurrentMediaTime();
        id kfc16 = DMKeyboardFocusController();
        id focused16 = [kfc16 respondsToSelector:NSSelectorFromString(@"externalSceneWithFocus")] ? DMCall(kfc16, @"externalSceneWithFocus") : nil;
        if (o16 != last16) { if (last16) { turned16 = t; kbAtTurn = kbSeen; asked16 = NO; } last16 = o16; }
        if (t - turned16 > 4.5) {   // (outside a turn: remember who types and whether the keyboard is up)
            kbSeen = gSoftKeyboardH;
            NSString *fb = DMBundleOfSceneID(focused16);   // (by bundle: Reminders has two scenes, the focused one is not always the one we track)
            UIView *fst = fb.length ? DMStageForBundle(fb) : nil;
            typer16 = (fst && !fst.hidden && !DMStageMinimized(fst)) ? focused16 : nil;
        }
        if (t - turned16 < 4.0 && DMTestFlag("/tmp/macstatusbar-debug")) {
            static NSString *lastWhy16 = nil;
            NSString *why = [NSString stringWithFormat:@"[kbfocus] iOS 16 after turn: asked %d typer %@ kbAtTurn %.0f kb %.0f focused %@ fsActivated %@", asked16, [typer16 valueForKey:@"identifier"], kbAtTurn, gSoftKeyboardH, [focused16 valueForKey:@"identifier"], gFullScreenActivatedBundle];
            if (![why isEqualToString:lastWhy16]) { lastWhy16 = why; DMLog(why); }
        }
        if (asked16 || !typer16 || kbAtTurn < 100.0 || t - turned16 > 4.0 || t - turned16 < 0.3 || gSoftKeyboardH > 50.0) return;
        if (gFullScreenActivatedBundle.length) return;   // (a tap on the full-screen app: it is meant to type; DMFullScreenAppTyping is not asked -- it reads the very focus that moved)
        // (the focus went to an app with no window -- the full-screen one behind the windows; our own "front app" is the front window by then)
        NSString *fsBundle = DMBundleOfSceneID(focused16);
        if (!fsBundle.length || DMHasWindowFor(fsBundle)) { static int n16 = 0; if (n16++ < 5) DMLog([NSString stringWithFormat:@"[kbfocus] iOS 16: focus on %@ (window %d): left alone", fsBundle, fsBundle.length ? DMHasWindowFor(fsBundle) : -1]); return; }
        NSString *tb = DMBundleOfSceneID(typer16); UIView *tst = tb.length ? DMStageForBundle(tb) : nil;
        BOOL shown16 = tst && !tst.hidden && !DMStageMinimized(tst);
        SEL req16 = NSSelectorFromString(@"userFocusRequestForScene:reason:completion:"), req15 = NSSelectorFromString(@"userFocusRequestForScene:reason:");   // (iOS 16 has only the one with a completion)
        BOOL has3 = [kfc16 respondsToSelector:req16], has2 = [kfc16 respondsToSelector:req15];
        if (!shown16 || (!has3 && !has2)) { DMLog([NSString stringWithFormat:@"[kbfocus] iOS 16: typer %@ shown %d, no focus request method", tb, shown16]); asked16 = YES; return; }
        asked16 = YES;
        if (has3) ((void (*)(id, SEL, id, id, id))objc_msgSend)(kfc16, req16, typer16, @"MacStatusBar: the window typing before the turn keeps the keyboard", nil);
        else ((void (*)(id, SEL, id, id))objc_msgSend)(kfc16, req15, typer16, @"MacStatusBar: the window typing before the turn keeps the keyboard");
        DMLog([NSString stringWithFormat:@"[kbfocus] iOS 16: the turn gave keyboard focus to %@ and the keyboard went away; focus given back to the window %@", [focused16 valueForKey:@"identifier"], [typer16 valueForKey:@"identifier"]]);
        return;
    }
    static __weak id typerScene = nil;   // the window's app scene that had keyboard focus before the turn
    static long lastOrientation = 0;
    static CFTimeInterval turnedAt = 0;
    static int requests = 0;
    id app = [UIApplication sharedApplication];
    SEL activeSel = NSSelectorFromString(@"activeInterfaceOrientation");
    long o = [app respondsToSelector:activeSel] ? ((long (*)(id, SEL))objc_msgSend)(app, activeSel) : 0;
    CFTimeInterval now = CACurrentMediaTime();
    if (o != lastOrientation) { if (lastOrientation) { turnedAt = now; requests = 0; } lastOrientation = o; }
    id kfc = DMKeyboardFocusController();
    if (![kfc respondsToSelector:NSSelectorFromString(@"externalSceneWithFocus")]) return;
    id focused = DMCall(kfc, @"externalSceneWithFocus");
    id stageScene = nil;
    for (UIView *stage in DMAerialStages()) {
        if (stage.hidden || DMStageMinimized(stage)) continue;
        id sc = DMSceneForBundle(DMStageBundle(stage));
        if (sc && sc == focused) { stageScene = sc; break; }
    }
    static CFTimeInterval focusAwaySince = 0;
    if (stageScene) { typerScene = stageScene; focusAwaySince = 0; return; }   // a window's app has the keyboard focus: remember it
    if (!focusAwaySince) focusAwaySince = now;
    // (the typer is not forgotten when the focus merely moved away: on the M1 it moved to the full-screen app on one turn and the picture followed only on a
    // later one. A deliberate move -- a tap on the full-screen app -- is caught by gFullScreenActivatedBundle below, a window that went away by stillShown.)
    if (now - turnedAt < 3.0 && DMTestFlag("/tmp/macstatusbar-debug")) {   // debug: why a turn is (not) acted on, once per state
        static NSString *lastWhy = nil;
        NSString *why = [NSString stringWithFormat:@"[kbfocus] after turn: focused %@ typer %@ requests %d fsActivated %@ fsTyping %d front %@", [focused valueForKey:@"identifier"], [typerScene valueForKey:@"identifier"], requests, gFullScreenActivatedBundle, DMFullScreenAppTyping(), [DMFrontApp() bundleIdentifier]];
        if (![why isEqualToString:lastWhy]) { lastWhy = why; DMLog(why); }
    }
    if (!typerScene || now - turnedAt > 6.0 || requests >= 2) return;
    if (gFullScreenActivatedBundle.length || DMFullScreenAppTyping()) return;   // the full-screen app was tapped: it is meant to type
    NSString *frontBundle = [DMFrontApp() bundleIdentifier];   // only a focus that went to the full-screen app behind the windows is taken back (never Spotlight, a banner...)
    if (!frontBundle.length || !focused || DMSceneForBundle(frontBundle) != focused) return;
    BOOL stillShown = NO;
    for (UIView *stage in DMAerialStages()) if (!stage.hidden && !DMStageMinimized(stage) && DMSceneForBundle(DMStageBundle(stage)) == typerScene) stillShown = YES;
    if (!stillShown) { typerScene = nil; return; }
    // Only when the keyboard picture really went under the windows (the symptom): the picture is shown by a host outside Aerial's keyboard window. The
    // focus alone moves on many turns without any visible harm, and a focus request made then took the keyboard away altogether on some turns (seen on
    // the M1, 2026-09-24 04:05: host unpaired, no keyboard until the field was tapped again) -- so nothing is done unless the picture itself moved.
    UIView *shownBy = DMKeyboardPresentingHost();
    if (!shownBy || [NSStringFromClass([shownBy.window class]) isEqualToString:@"AerialKeyboardWindow"]) return;
    SEL req = NSSelectorFromString(@"userFocusRequestForScene:reason:");
    if (![kfc respondsToSelector:req]) return;
    requests++;
    ((void (*)(id, SEL, id, id))objc_msgSend)(kfc, req, typerScene, @"MacStatusBar: the window typing before the turn keeps the keyboard");
    DMLog([NSString stringWithFormat:@"[kbfocus] the turn gave keyboard focus to %@ and the keyboard went to %@ (under the windows); focus given back to the window %@ (request %d)", [focused valueForKey:@"identifier"], NSStringFromClass([shownBy.window class]), [typerScene valueForKey:@"identifier"], requests]);
}
static void DMWatchOrientation(void) {
    DMAerial5SyncLayerOrientation();
    CGSize now = [UIScreen mainScreen].bounds.size;
    if (now.width < 200.0 || now.height < 200.0) return;
    // A turn to the OTHER landscape (3 <-> 4) or portrait <-> upside down keeps the screen size, but Aerial 5.0 still resets every stage to its own centred
    // default frame (seen on iPad 2, iOS 16: both windows stacked at x 344, 335 x 728 after 3 -> 4), so a flip is re-arranged too. The new orientation must
    // hold for two ticks (0.4 s) so one odd reading (statusBarOrientation can lie while a window is up) never moves anything.
    static long laidOutOrientation = 0; static int flipTicks = 0;
    long orientation = DMRealInterfaceOrientation();
    if (gLaidOutScreen.width < 1.0) { gLaidOutScreen = now; laidOutOrientation = orientation; return; }
    if (CGSizeEqualToSize(now, gLaidOutScreen)) {
        if (orientation == laidOutOrientation || laidOutOrientation == 0) {
            flipTicks = 0; laidOutOrientation = orientation;
            static CFTimeInterval lastNote = 0; CFTimeInterval t = CACurrentMediaTime();
            if (t - lastNote >= 1.0 && DMActiveEngine() != DMEngineNone) { lastNote = t; DMNoteWindowLayouts(); }   // (1.7.4 item 5: the layouts a turn puts back)
            return;
        }
        DMLayoutNoteHold(2.0);   // (turning to the other side: the layouts noted stay the ones before)
        if (++flipTicks < 2) return;
        flipTicks = 0;
        DMLog([NSString stringWithFormat:@"[orient] flipped %ld -> %ld at the same screen size %@: arranging the windows again", laidOutOrientation, orientation, NSStringFromCGSize(now)]);
        laidOutOrientation = orientation;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMRelayoutForOrientation(now, now); });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ for (UIView *fg in gCopies.allObjects) if (fg.window && !fg.window.hidden) [fg setNeedsLayout]; });
        return;
    }
    flipTicks = 0; laidOutOrientation = orientation;
    CGSize old = gLaidOutScreen;
    gLaidOutScreen = now;
    DMLayoutNoteHold(2.4);   // (the layouts noted are the old shape's until DMRelayoutForOrientation has placed the windows for the new one)
    // let Aerial finish its own adjustment for the new shape first, then arrange the windows
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMRelayoutForOrientation(old, now); });
    // Bug (reported): the SSH icon (and the row of Control Center status icons it hugs) can end up mid-bar right after a turn. dm_layoutLogo reads their
    // CURRENT frames every time it runs (via layoutSubviews), so a stale position is a one-off snapshot taken while the stock icons were still mid-way
    // through their own post-rotation layout, not a wrong formula -- the next real layoutSubviews call already gets it right, which is why it "fixes
    // itself after a while". Forcing one more layout pass on every visible copy once the turn has had a moment to settle (same 0.4 s the window
    // relayout above already waits) catches that stale snapshot without waiting for something else to happen to ask for a layout pass first.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ for (UIView *fg in gCopies.allObjects) if (fg.window && !fg.window.hidden) [fg setNeedsLayout]; });
}
static void DMStageTrace(NSString *what, UIView *stage) {
    if (!DMTestFlag("/tmp/macstatusbar-debug")) return;
    NSArray *stack = [NSThread callStackSymbols];
    NSMutableString *s = [NSMutableString string];
    for (NSUInteger i = 2; i < stack.count && i < 6; i++) [s appendFormat:@" | %@", [stack[i] substringFromIndex:MIN((NSUInteger)4, [stack[i] length])]];
    DMLog([NSString stringWithFormat:@"[trace] %@ %@ frame %@ window %@%@", what, DMStageBundle(stage), NSStringFromCGRect(stage.frame), NSStringFromCGRect(stage.window.bounds), s]);
}

// The Aerial hooks whose selectors are renamed by obfuscated builds (5.0): their bodies live here as plain functions, used both by the %hook
// versions (3.0, real names) and by the runtime hooks that DMHookAerialObfuscated installs on the resolved names.
static void DMAerialMinimizeBody(UIView *stage) {   // replaces Aerial's minimize completely (the original is never called)
    if (CACurrentMediaTime() < gLockingUntil) { DMLog(@"[aerial] locking the screen: window left as it is"); return; }   // Aerial minimizes every window on lock; they stay as they are
    DMMinimizeStage(stage);
}
// A drag by hand. NO: the drag was cancelled here and the original must not run.
// (audit M5 of 1.8.7.2) The mark on Aerial's recogniser, written at each start: this drag or resize was taken, so its end is a move or a resize by
// hand. A drag refused at its start (one inside the window: a page scrolled) is cancelled, and that Cancelled call comes to the hook as well; with no
// mark it moved nothing, and the window keeps its tile, its place and the title bar's way back.
static const void *kAerialHandStartKey = &kAerialHandStartKey;
static void DMAerialHandStart(UIView *stage, UIGestureRecognizer *g) {
    objc_setAssociatedObject(stage, kStageGestureKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(g, kAerialHandStartKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static void DMAerialLockedNote(UIView *stage) {   // (a title-bar drag on a window in Aerial's Lock: the line the device rows read, and the marker)
    DM_FEATURE_MARK("aerial-lock-stays");
    static int logged = 0;
    if (logged++ < 20) DMLog([NSString stringWithFormat:@"[aerial] %@ is in Aerial's Lock: the drag moves nothing, no snap, its place kept", DMStageBundle(stage)]);
}
static BOOL DMAerialPanBefore(UIView *stage, UIPanGestureRecognizer *g) {
    UIGestureRecognizerState s = g.state;
    // A window is moved by its title bar only. Aerial's window drag recogniser also starts from a finger dragging inside the app (scrolling a page moved the
    // whole window first): a drag that did not start in the title bar is cancelled before it reaches the drag code.
    if (s == UIGestureRecognizerStateBegan) {
        objc_setAssociatedObject(g, kAerialHandStartKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (a new drag: not an earlier one's mark; cleared before the cancel below)
        if ([g respondsToSelector:@selector(setAllowedScrollTypesMask:)]) g.allowedScrollTypesMask = 0;   // (two-finger scrolling on a trackpad must not drag a window)
        CGPoint here = [g locationInView:stage], moved = [g translationInView:stage];
        BOOL byScroll = g.numberOfTouches == 0;   // a trackpad scroll: no touch, the pointer stays where it is
        CGPoint start = byScroll ? here : CGPointMake(here.x - moved.x, here.y - moved.y);   // where the finger / pointer went down (the recogniser only begins after some movement)
        // (the title bar reaches lower while the auto-hiding status bar has slid it down; a few points of slack for the recogniser's own start
        // point, which lags the finger by its threshold -- injected and quick drags from y 20 read as 30)
        if (byScroll || start.y > kStageBarHeight + 12.0 + DMAutoHideTitleShiftOf(stage)) {
            g.enabled = NO; g.enabled = YES;   // cancels this drag
            static int logged = 0; if (logged++ < 6) DMLog([NSString stringWithFormat:@"[aerial] a drag that started inside the window (y %.0f, scroll %d) does not move it", start.y, byScroll]);
            return NO;
        }
        // (a window in Aerial's own Lock: Aerial's step moves nothing, so this drag is no move by hand: no follow, no snap at its end, its tile,
        //  its place and the title bar's way back kept, as for a drag refused above -- DMAerialGestureAfter finds no mark. 1.8.8.4)
        if (DMAerialStageLocked(stage)) { DMAerialLockedNote(stage); return YES; }
        DMAerialHandStart(stage, g);
    }
    return YES;
}
// After a drag (pan) or a resize by hand: remember the place it ends up in. Only the end of one taken at its start (DMAerialHandStart).
static void DMAerialGestureAfter(UIView *stage, UIGestureRecognizer *g, BOOL wasPan) {
    UIGestureRecognizerState s = g.state;
    // (the Recent Windows Strip, 1.8.8.4: a drag taken at its start, over its cards it steps aside at once, at its edge it opens a slot; let go there,
    //  the window goes in -- its snap, Behind the Dock, the title bar's record and its place left alone: it comes back where it was before the drag)
    BOOL toStrip = wasPan && [objc_getAssociatedObject(g, kAerialHandStartKey) boolValue] && (DMRStripWindowDrag(stage, g, s) || MSBDTileDrag(stage, g, s, MSBD_TILE_NOWHERE, CGRectNull));   // (572: or into the place shown at the edge)
    if (s == UIGestureRecognizerStateEnded || s == UIGestureRecognizerStateCancelled || s == UIGestureRecognizerStateFailed) {
        if (![objc_getAssociatedObject(g, kAerialHandStartKey) boolValue]) return;   // (a drag refused at its start: not moved by hand, M5)
        objc_setAssociatedObject(stage, kStageGestureKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (toStrip) return;
        DMTitleRecordHandEnded(stage, s);   // (a move or a resize by hand: the title bar's frame from before is older, P4-1; also one cut short, L2)
        if (wasPan && s == UIGestureRecognizerStateCancelled) DMBehindDockMoveEnded(stage);   // (a move cut short: left behind the Dock or not, as one let go -- 1.8.7.5)
        if (wasPan && s == UIGestureRecognizerStateEnded) {   // (1.7.3 item 3: let go, it lines up with what is near -- the desktop's edges, the windows around)
            if (DMA5MacGeometry() && stage.frame.origin.y < DMTopLimit()) { CGRect f = stage.frame; f.origin.y = DMTopLimit(); stage.frame = f; }   // (under the bar first, as -dragTrace: keeps it)
            DMSnapMoveEndedV(stage, [g isKindOfClass:[UIPanGestureRecognizer class]] ? [(UIPanGestureRecognizer *)g velocityInView:stage.superview] : CGPointZero);   // (at the drag's speed, 1.8.9.7)
        }
        DMRememberStageFrame(stage);
        DMFitGroupForget(DMStageBundle(stage));   // placed by hand: no longer tiled
        if (wasPan) DMSaveWindowState();
    }
}
// (1.8.8.3, GitHub #19: a title-bar drag goes past the screen's edges as on every engine; with DMA5DragFollow, defined with Aerial 5's drag)
// ==== SECTION: CornerGrab.h ====
// Drag a Corner into a Window (225 / 225e, the r/jailbreak request; rules and measured Stage Manager curve numbers in common/CornerGrab.h).
// With the switch on (Aerial, Zetsu and MilkyWay4; never attached on the Stage Manager engine, where Apple's resize handle and corner swipes stay
// 100% stock), a full-screen app's bottom-left and bottom-right corner zones belong completely to our corner drag: dragging inward from either corner
// begins at once after kMSBDCornerGrabStart (so a plain tap still reaches the app), tracks 1:1 with a live _UIPortalView of the app's scene over the
// desktop wallpaper (and any open windows and Dock behind it), morphs continuous corners (display radius -> 10 pt) and shadow smoothly, and releases
// via a 120 Hz velocity-aware UIViewPropertyAnimator spring (measured from iPadOS 18.5 Stage Manager) into the window frame with seamless title-bar
// hand-off (or springs back cleanly to full screen).
// System gesture priority (225e): registered with iPadOS's system gestures manager (_UISystemGestureManager) for the built-in screen, and every
// direct-touch SpringBoard system gesture on that UISystemGestureView (Screenshot, Quick Note, Home indicator) requires our recognizer to fail first.
// Inside a full-screen app's corner zones our recognizer begins at kMSBDCornerGrabStart, failing those system gestures and cancelling the app's touch;
// outside the zones (such as the Home bar's middle) or when ineligible, our recognizer fails immediately on touchesBegan: so everything runs as stock.
// Nothing at rest: no timer, no display link, no tick; never attached when switched off or on Stage Manager. Off for testing: /tmp/msb-nocornergrab.
#include "../common/CornerGrab.h"

MSBD_INTERNAL BOOL MSBDStage_DMSMEnginePicked(void);

static BOOL gCornerGrabOn = NO;                  // Settings > Windows & Multitasking > Drag a Corner into a Window (DMLoadPrefs: DMCornerGrabApply)
static BOOL gCornerGrabEngineSettled = NO;       // 12 s after first read: third-party engines have finished loading (matches DMDotsApply)
static UIGestureRecognizer *gCornerGrabRec = nil;
static __weak UIView *gCornerGrabHost = nil;     // the view the manager put it on (UISystemGestureView, in the iPad's system gestures window)
static unsigned gCornerGrabTries = 0;            // (looked for at the start, a few times: the window comes a moment after SpringBoard's own start)
static MSBDCornerGrab gCG;
static NSString *gCGBundle = nil;                // the full-screen app being dragged
static UIView *gCGHint = nil, *gCGOverlay = nil, *gCGBox = nil, *gCGClip = nil, *gCGPicture = nil;
static UIView *gCGStillView = nil, *gCGLivePortal = nil, *gCGTitleBar = nil, *gCGRim = nil;
static BOOL gCGStillIsBitmap = NO;               // the still is a real bitmap of the scene (259c), not a replica that follows the live scene
static NSMutableArray<UIView *> *gCGPortals = nil;
static UIViewPropertyAnimator *gCGAnimator = nil;
static CGFloat gCGDisplayRadius = 0.0;
static CGFloat gCGFsTopInset = 0.0;
static BOOL gCGShowTitleBar = NO;
static BOOL gCornerGrabActive = NO;              // cached DMCornerGrabWantNow() while registered (237 N4)
static NSSet *gCornerGrabInternalSet = nil;      // cached __UISystemGestureManager._internalGestures snapshot (237 N4)
static MSBDGrabRect gCGLive;
static NSString *gCGWaitBundle = nil;            // bundle whose FBScene resize completion is awaited before cross-fade (259)
static CGSize gCGWaitWindowSize = {0.0, 0.0};
static uint64_t gCGWaitSceneGen = 0;
static BOOL gCGSceneResizeSent = NO;
static BOOL gCGSceneFirstFrameCommitted = NO;
static CFTimeInterval gCGHostAttachedAt = 0.0;
static void (^gCGHandOffCheck)(void) = nil;
// The engine's windows held just under the card's window from the re-host until the hand-off has faded (259c; CornerGrab.h
// MSBDCornerGrabHoldWindowsUnderCard has the why): the card's window level while held, read by MSBDLegacyEngines.x DMDesiredWindowLevel.
static BOOL gCGHoldOn = NO;
static CGFloat gCGHoldCardLevel = 0.0;
static uint64_t gCGHoldGen = 0;
MSBD_INTERNAL CGFloat MSBDCornerGrabWindowsHeldUnder(void) { return gCGHoldOn ? gCGHoldCardLevel : (CGFloat)NAN; }
static void DMCGHoldWindows(UIWindow *cardWindow, NSString *why) {
    if (!cardWindow) return;
    gCGHoldGen++;
    gCGHoldCardLevel = cardWindow.windowLevel;
    gCGHoldOn = YES;
    DMApplyWindowLevel();
    DMLog([NSString stringWithFormat:@"[cornergrab] the windows held under the card (window level %.1f): %@", gCGHoldCardLevel, why]);
}
static void DMCGReleaseWindows(NSString *why) {
    if (!gCGHoldOn) return;
    gCGHoldOn = NO;
    DMApplyWindowLevel();
    DMLog([NSString stringWithFormat:@"[cornergrab] the windows back at their level (%.1f): %@", DMDesiredWindowLevel(), why]);
}
static void DMCGOverlayEnd(NSTimeInterval fade);
static BOOL DMCGIsHostView(UIView *v);
static BOOL DMCGMustFailBefore(UIGestureRecognizer *ours, UIGestureRecognizer *other);
static BOOL DMCornerGrabWantNow(void);

static BOOL DMCGWindowIsSystemGestures(UIWindow *w) { return w && [NSStringFromClass([w class]) isEqualToString:@"_UISystemGestureWindow"]; }
static CGPoint DMCGScreenPoint(UITouch *t, UIView *host) {
    // (the touch's own window -- for a full-screen app's touch the system gestures window, the touch has no view --, else the host view's window)
    UIWindow *w = t.window ?: host.window;
    UIScreen *s = w.screen ?: [UIScreen mainScreen];
    return w ? [w convertPoint:[t locationInView:w] toCoordinateSpace:s.coordinateSpace] : CGPointMake(-1, -1);
}
static CGFloat DMCGScreenCornerRadius(void) {
    UIScreen *s = [UIScreen mainScreen];
    SEL dcr = NSSelectorFromString(@"_displayCornerRadius");
    CGFloat r = [s respondsToSelector:dcr] ? ((CGFloat (*)(id, SEL))objc_msgSend)(s, dcr) : 0.0;
    return (isfinite(r) && r > 0.0 && r <= 64.0) ? r : 0.0;
}

static NSString *DMCGSceneViewBundle(UIView *v) {
    id app = DMCall(DMCall(v, @"sceneHandle"), @"application");
    id b = DMCall(app, @"bundleIdentifier");
    return [b isKindOfClass:[NSString class]] ? b : nil;
}
// Split View / Slide Over / Center Window check (237 S2): the front app's scene view must cover the full screen, and no other visible partial-screen
// app scene (such as a Slide Over card) may cover this corner zone.
static BOOL DMCGSceneEligible(NSString *bundle, int corner, CGSize scr, NSString **whyNot) {
    Class sc = objc_getClass("SBDeviceApplicationSceneView");
    if (!sc) return YES;
    UIView *fsv = bundle.length ? DMMSWFullScreenView(bundle, NO) : nil;
    if (!fsv || ![fsv window]) { if (whyNot) *whyNot = @"no full-screen scene view"; return NO; }
    id<UICoordinateSpace> sp = [UIScreen mainScreen].coordinateSpace;
    CGRect fr = [fsv convertRect:fsv.bounds toCoordinateSpace:sp];
    if (!MSBDCornerGrabSceneCoversScreen(fr.origin.x, fr.origin.y, fr.size.width, fr.size.height, scr.width, scr.height)) {
        if (whyNot) *whyNot = @"the app scene does not cover the screen (Split View or Slide Over)";
        return NO;
    }
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || w.alpha < 0.01 || (w.screen && w.screen != [UIScreen mainScreen])) continue;
        NSString *wc = NSStringFromClass([w class]);
        if (w == gNativeLayer || w == gNativePinnedLayer || w == gMenuWindow || [wc hasPrefix:@"Aerial"] || [wc containsString:@"MilkyWay"] || [wc isEqualToString:@"AXPassthroughWindow"] || DMIsZetsuWindow(w)) continue;
        NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:w];
        for (int depth = 0; depth < 40 && todo.count; depth++) {
            NSMutableArray<UIView *> *next = [NSMutableArray array];
            for (UIView *v in todo) {
                if (v.hidden || v.alpha < 0.01) continue;
                if (v != fsv && [v isKindOfClass:sc]) {
                    NSString *vb = DMCGSceneViewBundle(v);
                    if (!vb.length || ![vb isEqualToString:bundle]) {
                        CGRect vr = [v convertRect:v.bounds toCoordinateSpace:sp];
                        if (MSBDCornerGrabCornerCoveredByOtherScene(corner, scr.width, scr.height, vr.origin.x, vr.origin.y, vr.size.width, vr.size.height)) {
                            if (whyNot) *whyNot = @"another app scene covers this corner (Slide Over)";
                            return NO;
                        }
                    }
                    continue;
                }
                [next addObjectsFromArray:v.subviews];
            }
            todo = next;
        }
    }
    return YES;
}
static BOOL DMCGPointEligible(int corner, CGPoint sp, UIScreen *touchScreen, NSString **bundleOut, NSString **whyNot) {
    #define DMCG_NO(w) do { if (whyNot) *whyNot = (w); return NO; } while (0)
    if (!gCornerGrabOn || DMTestFlag("/tmp/msb-nocornergrab")) DMCG_NO(@"switched off");
    if (touchScreen && touchScreen != [UIScreen mainScreen]) DMCG_NO(@"another display");
    DMEngine e = DMActiveEngine();
    if (DMSMEngine() || (e != DMEngineAerial && e != DMEngineZetsu && e != DMEngineMilkyWay)) DMCG_NO(@"no engine of ours that needs it");
    if (MSBDCornerGrabBlockedByOverlay(DMScreenOnAndUnlocked(), DMSwitcherVisible(), DMCoverSheetShown(), gMSWOpen,
        DMControlCenterActive(), DMSpotlightShown(), DMLibraryVisible(), gMenuWindow && !gMenuWindow.hidden, gDockMenuOpen))
        DMCG_NO(@"an overlay or menu is up");
    if (DMGARefuses(@"corner drag")) DMCG_NO(@"Guided Access");
    if (DMOnScreenKeyboardHeight() >= 100.0) DMCG_NO(@"the on-screen keyboard is up");   // (its corner keys: 123, the keyboard's own hide key; 225-R7: read live when 0 windows are open)
    if (!DMFullScreenAppInFront()) DMCG_NO(@"no full-screen app in front");
    NSString *bundle = [DMFrontApp() bundleIdentifier];
    if (!bundle.length || DMAppNeedsFullScreen(bundle)) DMCG_NO(@"the app cannot be a window");
    if (MSBDCornerGrabWindowLayerInFront(DMDesiredWindowLevel())) {   // (engine windows in front of the app: a finger on one of them is that window's)
        CGRect others[32];
        int n = DMSnapOthers(nil, others, 32);
        for (int i = 0; i < n; i++) if (CGRectContainsPoint(others[i], sp)) DMCG_NO(@"a window in front is there");
    }
    for (DMNativeWindow *nw in gNativeWindows) {
        if (!nw.hidden && nw.alpha > 0.05 && nw.window && !nw.window.hidden && MSBDCornerGrabWindowLayerInFront(nw.window.windowLevel)
            && (nw.window == gNativePinnedLayer || !gNativeAway)) {
            CGRect nf = [nw.window convertRect:[nw convertRect:nw.bounds toView:nw.window] toCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
            if (CGRectContainsPoint(nf, sp)) DMCG_NO(@"a native window is there");
        }
    }
    CGSize scr = [UIScreen mainScreen].bounds.size;
    if (!DMCGSceneEligible(bundle, corner, scr, whyNot)) return NO;
    if (bundleOut) *bundleOut = bundle;
    return YES;
    #undef DMCG_NO
}
// Is a finger coming down here a corner drag's? (Everything here is a plain read: a "no" leaves the touch to iPadOS and the app as before.)
static BOOL DMCGEligible(UITouch *t, int corner, CGPoint sp, NSString **bundleOut, NSString **whyNot) {
    if (t.type != UITouchTypeDirect) { if (whyNot) *whyNot = @"not a finger"; return NO; }
    if (t.window && !DMCGWindowIsSystemGestures(t.window)) { if (whyNot) *whyNot = @"SpringBoard's own window has the touch"; return NO; }   // (the Dock, the menu bar, a menu, a banner)
    return DMCGPointEligible(corner, sp, t.window ? t.window.screen : nil, bundleOut, whyNot);
}

// Corner grabber arc and live portals
static CGPathRef DMCGArcPath(int corner, CGFloat box) {   // (Stage Manager's corner grabber: a thick short arc along a rounded corner, 7 pt in)
    CGFloat r = 14.0, in = 7.0;
    BOOL right = corner == kMSBDCornerBottomRight;
    CGPoint c = CGPointMake(right ? box - in - r : in + r, box - in - r);
    UIBezierPath *p = [UIBezierPath bezierPathWithArcCenter:c radius:r startAngle:right ? 0.0 : M_PI_2 endAngle:right ? M_PI_2 : M_PI clockwise:YES];
    return p.CGPath;
}
static void DMCGHintPlace(CGRect r) {   // (at the grabbed corner of r, the host's space)
    if (!gCGHint) return;
    CGFloat b = gCGHint.bounds.size.width;
    gCGHint.center = CGPointMake(gCG.corner == kMSBDCornerBottomRight ? CGRectGetMaxX(r) - b / 2.0 : CGRectGetMinX(r) + b / 2.0, CGRectGetMaxY(r) - b / 2.0);
}
static void DMCGHintShow(UIWindow *host) {
    [gCGHint removeFromSuperview];
    CGFloat b = 40.0;
    UIView *v = [[UIView alloc] initWithFrame:CGRectMake(0, 0, b, b)];
    v.userInteractionEnabled = NO;
    CAShapeLayer *arc = [CAShapeLayer layer];
    arc.frame = v.bounds; arc.path = DMCGArcPath(gCG.corner, b);
    arc.fillColor = nil; arc.strokeColor = [UIColor colorWithWhite:1.0 alpha:0.92].CGColor; arc.lineWidth = 5.0; arc.lineCap = kCALineCapRound;
    arc.shadowColor = [UIColor blackColor].CGColor; arc.shadowOpacity = 0.35; arc.shadowRadius = 3.0; arc.shadowOffset = CGSizeZero;
    [v.layer addSublayer:arc];
    gCGHint = v;
    [host addSubview:v];   // (above everything we put in the host: the picture is inserted under it)
    DMCGHintPlace([host convertRect:[UIScreen mainScreen].bounds fromCoordinateSpace:[UIScreen mainScreen].coordinateSpace]);
    v.alpha = 0.0; v.transform = CGAffineTransformMakeScale(0.85, 0.85);
    MSBAnimate(0.24, 0, 0.82, UIViewAnimationOptionBeginFromCurrentState, ^{ v.alpha = 1.0; v.transform = CGAffineTransformIdentity; }, nil);
}
static void DMCGHintHide(void) {
    UIView *v = gCGHint;
    gCGHint = nil;
    if (!v) return;
    [UIView animateWithDuration:0.14 delay:0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{ v.alpha = 0.0; } completion:^(BOOL done) { (void)done; [v removeFromSuperview]; }];
}

static void DMCGPortalSetBool(id p, NSString *sel, BOOL v) {
    SEL s = NSSelectorFromString(sel);
    if (p && DMMSWHasMethod(object_getClass(p), sel, @"v@:B")) ((void (*)(id, SEL, BOOL))objc_msgSend)(p, s, v);
}
static UIView *DMCGMakePortal(UIView *source) {
    Class pc = objc_getClass("_UIPortalView");
    if (!source || !pc || ![pc isSubclassOfClass:[UIView class]] || !DMMSWHasMethod(pc, @"initWithSourceView:", @"@@:@")) return nil;
    UIView *p = nil;
    @try {
        p = ((id (*)(id, SEL, id))objc_msgSend)([pc alloc], @selector(initWithSourceView:), source);
        DMCGPortalSetBool(p, @"setMatchesPosition:", NO);
        DMCGPortalSetBool(p, @"setMatchesTransform:", NO);
        DMCGPortalSetBool(p, @"setMatchesAlpha:", NO);
        DMCGPortalSetBool(p, @"setHidesSourceView:", NO);
        DMCGPortalSetBool(p, @"setAllowsHitTesting:", NO);
        DMCGPortalSetBool(p, @"setAllowsBackdropGroups:", YES);
    } @catch (NSException *e) { p = nil; }
    if (!p) return nil;
    p.userInteractionEnabled = NO;
    if (!gCGPortals) gCGPortals = [NSMutableArray array];
    [gCGPortals addObject:p];
    return p;
}
static void DMCGReleasePortal(UIView *p) {
    if (!p) return;
    @try { if (DMMSWHasMethod(object_getClass(p), @"setSourceView:", @"v@:@")) ((void (*)(id, SEL, id))objc_msgSend)(p, @selector(setSourceView:), nil); } @catch (id e) {}
    [p removeFromSuperview];
    [gCGPortals removeObjectIdenticalTo:p];
}
static void DMCGReleaseAllPortals(void) {
    gCGLivePortal = nil;
    NSArray<UIView *> *all = [gCGPortals copy];
    [gCGPortals removeAllObjects];
    for (UIView *p in all) {
        @try { if (DMMSWHasMethod(object_getClass(p), @"setSourceView:", @"v@:@")) ((void (*)(id, SEL, id))objc_msgSend)(p, @selector(setSourceView:), nil); } @catch (id e) {}
        [p removeFromSuperview];
    }
}
static UIView *DMCGPortalInHost(UIView *src, UIWindow *host, UIView *into) {
    if (!src || !host || !into || !src.window) return nil;
    CGRect b = src.bounds;
    if (b.size.width < 2.0 || b.size.height < 2.0) return nil;
    CGPoint o = [src convertPoint:b.origin toView:host];
    CGPoint x = [src convertPoint:CGPointMake(b.origin.x + 100.0, b.origin.y) toView:host];
    CGPoint c = [src convertPoint:CGPointMake(CGRectGetMidX(b), CGRectGetMidY(b)) toView:host];
    CGFloat k = hypot(x.x - o.x, x.y - o.y) / 100.0, angle = atan2(x.y - o.y, x.x - o.x);
    if (k < 0.01) return nil;
    UIView *p = DMCGMakePortal(src);
    if (!p) return nil;
    p.bounds = b;
    p.center = c;
    p.transform = CGAffineTransformScale(CGAffineTransformMakeRotation(angle), k, k);
    [into addSubview:p];
    return p;
}
static BOOL DMCGReplicantHasContent(UIView *rep) {   // (237 S4: fall back if a remote scene host replicant carries no slot / bitmap contents)
    if (!rep) return NO;
    NSMutableArray<CALayer *> *q = [NSMutableArray arrayWithObject:rep.layer];
    for (int n = 0; q.count && n < 24; n++) {
        CALayer *l = q.firstObject; [q removeObjectAtIndex:0];
        if (l.contents != nil) return YES;
        if (l.sublayers.count) [q addObjectsFromArray:l.sublayers];
    }
    return NO;
}
static UIView *DMCGSceneReplicantInHost(UIView *src, UIWindow *host, UIView *into) {
    if (!src || !host || !into || !src.window) return nil;
    CGRect b = src.bounds;
    if (b.size.width < 2.0 || b.size.height < 2.0) return nil;
    CGPoint o = [src convertPoint:b.origin toView:host];
    CGPoint x = [src convertPoint:CGPointMake(b.origin.x + 100.0, b.origin.y) toView:host];
    CGPoint c = [src convertPoint:CGPointMake(CGRectGetMidX(b), CGRectGetMidY(b)) toView:host];
    CGFloat k = hypot(x.x - o.x, x.y - o.y) / 100.0, angle = atan2(x.y - o.y, x.x - o.x);
    if (k < 0.01) return nil;
    UIView *rep = nil;
    @try { rep = [src snapshotViewAfterScreenUpdates:NO]; } @catch (id e) { rep = nil; }
    if (!DMCGReplicantHasContent(rep)) return nil;
    rep.userInteractionEnabled = NO;
    rep.bounds = b;
    rep.center = c;
    rep.transform = CGAffineTransformScale(CGAffineTransformMakeRotation(angle), k, k);
    [into insertSubview:rep atIndex:0];
    return rep;
}
static UIView *DMCGSceneStillView(NSString *bundle, CGRect bounds);

// The frozen still as a real bitmap (259c; CornerGrab.h MSBDCornerGrabStillGeometry has the why). FrontBoard's own capture of the scene
// (-[FBScene createSnapshotWithContext:] + -[FBSceneSnapshot capture], the way SpringBoard pictures an app leaving the screen; MSBDMacSwitcher.m
// takes windows' card pictures the same way), as a layer's contents: its CGImage, else its IOSurface (no copy, any pixel format the render server
// draws). nil: no picture.
static id DMCGSnapshotContents(id shot, double *wOut, double *hOut, NSString **kindOut) {
    SEL ci = NSSelectorFromString(@"CGImage"), io = NSSelectorFromString(@"IOSurface");
    if ([shot respondsToSelector:ci]) {
        CGImageRef cg = ((CGImageRef (*)(id, SEL))objc_msgSend)(shot, ci);
        if (cg && CGImageGetWidth(cg) > 0 && CGImageGetHeight(cg) > 0) {
            *wOut = (double)CGImageGetWidth(cg); *hOut = (double)CGImageGetHeight(cg); *kindOut = @"CGImage";
            return (__bridge id)cg;
        }
    }
    size_t (*widthOf)(void *) = dlsym(RTLD_DEFAULT, "IOSurfaceGetWidth");
    size_t (*heightOf)(void *) = dlsym(RTLD_DEFAULT, "IOSurfaceGetHeight");
    if ([shot respondsToSelector:io] && widthOf && heightOf) {
        void *s = ((void *(*)(id, SEL))objc_msgSend)(shot, io);
        if (s && widthOf(s) > 0 && heightOf(s) > 0) {
            *wOut = (double)widthOf(s); *hOut = (double)heightOf(s); *kindOut = @"IOSurface";
            return (__bridge id)s;
        }
    }
    return nil;
}
// The largest live layer host (CALayerHost, contextId != 0) inside the full-screen scene view, and the view whose layer is it or holds it.
static CALayer *DMCGSceneLayerHost(UIView *fsv, UIView **viewOut) {
    SEL ctxSel = NSSelectorFromString(@"contextId");
    CALayer *best = nil; UIView *bestView = nil; CGFloat bestArea = 0.0;
    NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:fsv];
    for (int n = 0; q.count && n < 400; n++) {
        UIView *v = q.firstObject; [q removeObjectAtIndex:0];
        if (v.hidden || v.alpha <= 0.05) continue;
        NSMutableArray<CALayer *> *cands = [NSMutableArray arrayWithObject:v.layer];
        if (v.layer.sublayers.count) [cands addObjectsFromArray:v.layer.sublayers];
        for (CALayer *l in cands) {
            if (l.hidden || l.opacity <= 0.05 || ![NSStringFromClass([l class]) containsString:@"LayerHost"] || ![l respondsToSelector:ctxSel]) continue;
            if (((unsigned int (*)(id, SEL))objc_msgSend)(l, ctxSel) == 0) continue;
            CGFloat area = l.bounds.size.width * l.bounds.size.height;
            if (area > bestArea) { bestArea = area; best = l; bestView = v; }
        }
        if (v.subviews.count) [q addObjectsFromArray:v.subviews];
    }
    if (viewOut) *viewOut = bestView;
    return best;
}
static UIView *DMCGSceneBitmapInHost(NSString *bundle, UIView *fsv, UIWindow *host, UIView *into, NSString **how) {
    #define DMCG_NO_BITMAP(w) do { if (how) *how = (w); return nil; } while (0)
    if (!bundle.length || !fsv || !fsv.window || !host || !into) DMCG_NO_BITMAP(@"no full-screen scene view");
    id scene = DMFrontBoardSceneForBundle(bundle);
    SEL ctxSel = NSSelectorFromString(@"snapshotContext"), make = NSSelectorFromString(@"createSnapshotWithContext:"), cap = NSSelectorFromString(@"capture");
    if (!scene || ![scene respondsToSelector:ctxSel] || ![scene respondsToSelector:make]) DMCG_NO_BITMAP(@"FrontBoard's scene capture is not there");
    CFTimeInterval t0 = CACurrentMediaTime();
    id contents = nil; double iw = 0.0, ih = 0.0; NSString *kind = nil;
    @try {
        id ctx = ((id (*)(id, SEL))objc_msgSend)(scene, ctxSel);
        id shot = ctx ? ((id (*)(id, SEL, id))objc_msgSend)(scene, make, ctx) : nil;
        if (shot && [shot respondsToSelector:cap] && ((BOOL (*)(id, SEL))objc_msgSend)(shot, cap)) contents = DMCGSnapshotContents(shot, &iw, &ih, &kind);
    } @catch (id e) { contents = nil; }
    double ms = (CACurrentMediaTime() - t0) * 1000.0;
    if (!contents) DMCG_NO_BITMAP(([NSString stringWithFormat:@"the scene's capture gave no picture (%.1f ms)", ms]));
    UIView *lhView = nil;
    CALayer *lh = DMCGSceneLayerHost(fsv, &lhView);
    CGSize hb = lh ? lh.bounds.size : CGSizeZero, vb = fsv.bounds.size;
    int geo = MSBDCornerGrabStillGeometry(iw, ih, hb.width, hb.height, vb.width, vb.height);
    if (geo == kMSBDCornerGrabStillNone)
        DMCG_NO_BITMAP(([NSString stringWithFormat:@"a %@ of %.0fx%.0f px fits neither the scene's layer host %@ nor its view %@", kind, iw, ih, NSStringFromCGSize(hb), NSStringFromCGSize(vb)]));
    CALayer *src = geo == kMSBDCornerGrabStillHost ? lh : fsv.layer;
    UIView *srcView = geo == kMSBDCornerGrabStillHost ? lhView : fsv;
    CGRect b = src.bounds;
    CGPoint (^toHost)(CGPoint) = ^CGPoint(CGPoint p) { return [srcView convertPoint:[src convertPoint:p toLayer:srcView.layer] toView:host]; };
    CGPoint o = toHost(b.origin), x = toHost(CGPointMake(b.origin.x + 100.0, b.origin.y)), y = toHost(CGPointMake(b.origin.x, b.origin.y + 100.0));
    CGPoint c = toHost(CGPointMake(CGRectGetMidX(b), CGRectGetMidY(b)));
    CGFloat k = hypot(x.x - o.x, x.y - o.y) / 100.0, angle = atan2(x.y - o.y, x.x - o.x);
    CGFloat turn = (x.x - o.x) * (y.y - o.y) - (x.y - o.y) * (y.x - o.x);   // (> 0: turned and scaled only, never mirrored)
    if (!(k > 0.01) || !(turn > 0.0) || !isfinite(c.x) || !isfinite(c.y)) DMCG_NO_BITMAP(@"the scene's host lies in a way a picture cannot follow");
    UIView *still = [[UIView alloc] initWithFrame:CGRectZero];
    still.userInteractionEnabled = NO;
    still.layer.contents = contents;
    still.layer.contentsGravity = kCAGravityResize;
    still.layer.minificationFilter = kCAFilterTrilinear;
    still.layer.magnificationFilter = kCAFilterLinear;
    still.bounds = CGRectMake(0, 0, b.size.width, b.size.height);
    still.center = c;
    still.transform = CGAffineTransformScale(CGAffineTransformMakeRotation(angle), k, k);
    [into insertSubview:still atIndex:0];
    DM_FEATURE_MARK("corner-drag-bitmap-still");
    if (how) *how = [NSString stringWithFormat:@"a bitmap of the scene (%@ %.0fx%.0f px, laid as its %@ %@, turn %.0f deg, %.1f ms)", kind, iw, ih,
                     geo == kMSBDCornerGrabStillHost ? @"layer host" : @"full-screen view", NSStringFromCGSize(b.size), angle * 180.0 / M_PI, ms];
    return still;
    #undef DMCG_NO_BITMAP
}
// At the freeze (after the release spring, just before DMWindowLayout re-hosts the scene): the live portal gives way to a real bitmap of the scene
// taken now (259c). The replica (and the older still) stays only for a scene FrontBoard cannot picture, as before 259c.
static void DMCGFreezeLivePortal(void) {
    if (gCGPicture && !gCGStillIsBitmap) {
        UIWindow *host = DMStatusBarWindow();
        UIView *fsv = gCGBundle.length ? DMMSWFullScreenView(gCGBundle, NO) : nil;
        NSString *how = nil;
        UIView *bitmap = nil;
        if (DMTestFlag("/tmp/msb-cg-replica")) how = @"debug: the replica asked for (/tmp/msb-cg-replica)";   // (debug A/B in one build; 0 in a release build)
        else bitmap = (fsv && host) ? DMCGSceneBitmapInHost(gCGBundle, fsv, host, gCGPicture, &how) : nil;
        if (bitmap) {
            if (gCGStillView && gCGStillView != bitmap) [gCGStillView removeFromSuperview];
            gCGStillView = bitmap; gCGStillIsBitmap = YES;
        } else if (!gCGStillView) {
            UIView *still = (fsv && host) ? DMCGSceneReplicantInHost(fsv, host, gCGPicture) : nil;
            if (!still && host) {
                still = DMCGSceneStillView(gCGBundle, host.bounds);
                if (still) { still.frame = gCGPicture.bounds; [gCGPicture insertSubview:still atIndex:0]; }
            }
            gCGStillView = still;
        }
        DMLog([NSString stringWithFormat:@"[cornergrab] %@: the still before the re-host: %@", gCGBundle ?: @"-",
               bitmap ? how : [NSString stringWithFormat:@"no bitmap (%@), %@", how ?: @"no host", gCGStillView ? @"the replica / older still" : @"nothing"]]);
    }
    if (gCGStillView) gCGStillView.hidden = NO;
    if (gCGLivePortal) { UIView *p = gCGLivePortal; gCGLivePortal = nil; DMCGReleasePortal(p); }
}

// Wallpaper and desktop reveal behind the shrinking full-screen app: checks our Mac Desktop Picture first (MSBDWallpaperDesktopPictureView: DMWPPlane),
// then iPadOS 15's _SBWallpaperWindow / SBFWallpaperView, iPadOS 16's PBUI*WallpaperView, and iPadOS 17-18's PBUISnapshotReplicaView (preserving
// contentsTransform for landscape PosterBoard wallpapers), plus live portals of open floating windows and the Dock.
static UIView *DMCGFindSystemWallpaperImageView(UIView **wallOut) {
    Class wvc = objc_getClass("SBWWallpaperViewController"), wv = objc_getClass("SBFWallpaperView");
    UIView *wall = nil;
    for (UIWindow *w in DMAllWindows()) {
        if (w.screen && w.screen != [UIScreen mainScreen]) continue;
        NSString *wc = NSStringFromClass([w class]);
        if (wvc && wv && [wc isEqualToString:@"_SBWallpaperWindow"] && [w.rootViewController isKindOfClass:wvc]) {
            UIView *v = DMMSWHasMethod(wvc, @"homescreenWallpaperView", @"@@:") ? DMCall(w.rootViewController, @"homescreenWallpaperView") : nil;
            if (![v isKindOfClass:wv] && DMMSWHasMethod(wvc, @"sharedWallpaperView", @"@@:")) v = DMCall(w.rootViewController, @"sharedWallpaperView");
            if ([v isKindOfClass:wv]) { wall = v; break; }
        }
        if (![wc hasPrefix:@"_SBWallpaper"]) continue;
        UIView *replica = nil;
        NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:w];
        for (int depth = 0; depth < 8 && todo.count && !wall; depth++) {
            NSMutableArray<UIView *> *next = [NSMutableArray array];
            for (UIView *x in todo) {
                NSString *c = NSStringFromClass([x class]);
                if (!x.hidden && depth < 6 && [c hasPrefix:@"PBUI"] && [c hasSuffix:@"WallpaperView"]) { wall = x; break; }
                if (!replica && !x.hidden && x.alpha > 0.01 && [c isEqualToString:@"PBUISnapshotReplicaView"]) replica = x;
                [next addObjectsFromArray:x.subviews];
            }
            todo = next;
        }
        if (wall) break;
        if (replica) { wall = replica; break; }
    }
    if (wallOut) *wallOut = wall;
    if (!wall) return nil;
    NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:wall];
    for (int depth = 0; depth < 5 && todo.count; depth++) {
        NSMutableArray<UIView *> *next = [NSMutableArray array];
        for (UIView *v in todo) {
            if (v != wall && v.layer.contents && !v.hidden) return v;
            [next addObjectsFromArray:v.subviews];
        }
        todo = next;
    }
    return nil;
}
static void DMCGPopulateBackdrop(UIView *back, UIWindow *host) {
    CGRect b = back.bounds;
    UIImageView *ours = MSBDWallpaperDesktopPictureView();
    if (ours && ours.image.CGImage) {
        UIView *wv = [[UIView alloc] initWithFrame:b];
        wv.userInteractionEnabled = NO;
        wv.layer.contents = (__bridge id)ours.image.CGImage;
        wv.layer.contentsScale = [UIScreen mainScreen].scale;
        wv.layer.minificationFilter = kCAFilterTrilinear;
        wv.layer.contentsGravity = kCAGravityResizeAspectFill;
        wv.clipsToBounds = YES;
        [back addSubview:wv];
    } else {
        UIView *wall = nil, *iv = DMCGFindSystemWallpaperImageView(&wall);
        BOOL placed = NO;
        if (iv && iv.layer.contents && iv.window) {
            CGRect ib = iv.bounds;
            CGPoint o = [iv convertPoint:ib.origin toView:host], x = [iv convertPoint:CGPointMake(ib.origin.x + 100.0, ib.origin.y) toView:host];
            CGPoint c = [iv convertPoint:CGPointMake(CGRectGetMidX(ib), CGRectGetMidY(ib)) toView:host];
            CGFloat k = hypot(x.x - o.x, x.y - o.y) / 100.0, angle = atan2(x.y - o.y, x.x - o.x);
            CGRect r = CGRectMake(c.x - ib.size.width * k / 2.0, c.y - ib.size.height * k / 2.0, ib.size.width * k, ib.size.height * k);
            if (k > 0.01 && fabs(angle) < 0.05 && CGRectContainsRect(CGRectInset(r, -2.0, -2.0), b)) {
                UIView *wv = [[UIView alloc] initWithFrame:CGRectZero];
                wv.userInteractionEnabled = NO;
                wv.layer.contents = iv.layer.contents;
                wv.layer.contentsRect = iv.layer.contentsRect;
                wv.layer.contentsGravity = iv.layer.contentsGravity ?: kCAGravityResize;
                @try {
                    id ct = [iv.layer valueForKey:@"contentsTransform"];
                    if ([ct isKindOfClass:[NSValue class]] && !CGAffineTransformIsIdentity([ct CGAffineTransformValue]))
                        [wv.layer setValue:ct forKey:@"contentsTransform"];
                } @catch (id e) {}
                wv.bounds = ib; wv.center = c; wv.transform = CGAffineTransformMakeScale(k, k);
                [back addSubview:wv];
                placed = YES;
            }
        }
        if (!placed && wall) {
            UIImage *img = nil;
            @try {
                for (NSString *sel in @[@"wallpaperImage", @"_displayedImage"])
                    if (!img && DMMSWHasMethod(object_getClass(wall), sel, @"@@:")) {
                        id i = DMCall(wall, sel);
                        if ([i isKindOfClass:[UIImage class]]) img = i;
                    }
            } @catch (id e) { img = nil; }
            if (img.CGImage && img.size.width >= 1.0 && img.size.height >= 1.0) {
                UIView *wv = [[UIView alloc] initWithFrame:b];
                wv.userInteractionEnabled = NO;
                wv.layer.contents = (__bridge id)img.CGImage;
                wv.layer.contentsScale = [UIScreen mainScreen].scale;
                wv.layer.minificationFilter = kCAFilterTrilinear;
                wv.layer.contentsGravity = kCAGravityResizeAspectFill;
                wv.clipsToBounds = YES;
                [back addSubview:wv];
            }
        }
    }
    // Reveal open floating windows (not this app's) and the Dock over the wallpaper, matching Stage Manager's desktop reveal
    for (UIView *st in DMAerialStages()) {
        if (st.hidden || st.alpha < 0.05 || DMStageMinimized(st)) continue;
        NSString *sb = DMStageBundle(st);
        if (sb.length && [sb isEqualToString:gCGBundle]) continue;
        DMCGPortalInHost(st, host, back);
    }
    if (!gNativeAway) {
        for (DMNativeWindow *nw in gNativeWindows) {
            if (!nw.hidden && nw.alpha > 0.05 && nw.window && !nw.window.hidden) DMCGPortalInHost(nw, host, back);
        }
    }
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || w.alpha < 0.05 || (w.screen && w.screen != [UIScreen mainScreen])) continue;
        NSString *wc = NSStringFromClass([w class]);
        if ([wc isEqualToString:@"SBFloatingDockWindow"] || [wc isEqualToString:@"DMDockWindow"]) {
            DMCGPortalInHost(w, host, back);
        }
    }
}

// Crisp 2x Retina app scene still (pure scene layers without status bar or corner hint; used only after commit when DMWindowLayout transitions the app)
static UIView *DMCGSceneStillView(NSString *bundle, CGRect bounds) {
    id scene = bundle.length ? DMFrontBoardSceneForBundle(bundle) : nil;
    id ctx = scene ? DMCall(scene, @"snapshotContext") : nil;
    if (ctx && [scene respondsToSelector:NSSelectorFromString(@"createSnapshotWithContext:")]) {
        @try {
            id shot = ((id (*)(id, SEL, id))objc_msgSend)(scene, NSSelectorFromString(@"createSnapshotWithContext:"), ctx);
            BOOL ok = shot && [shot respondsToSelector:NSSelectorFromString(@"capture")]
                      && ((BOOL (*)(id, SEL))objc_msgSend)(shot, NSSelectorFromString(@"capture"));
            CGImageRef cg = (ok && [shot respondsToSelector:NSSelectorFromString(@"CGImage")])
                      ? ((CGImageRef (*)(id, SEL))objc_msgSend)(shot, NSSelectorFromString(@"CGImage")) : NULL;
            if (cg) {
                CGFloat scale = [UIScreen mainScreen].scale;
                CGSize native = CGSizeMake(CGImageGetWidth(cg) / scale, CGImageGetHeight(cg) / scale);
                CGFloat angle = 0.0;
                if (fabs(native.width - bounds.size.width) <= 2.0 && fabs(native.height - bounds.size.height) <= 2.0) {
                    angle = 0.0;
                } else {
                    angle = (CGFloat)MSBDStillAngle(DMRealInterfaceOrientation(), native.width, native.height);
                }
                BOOL quarter = MSBDStillQuarter(angle);
                CGSize shown = quarter ? CGSizeMake(native.height, native.width) : native;
                if (fabs(shown.width - bounds.size.width) <= 2.0 && fabs(shown.height - bounds.size.height) <= 2.0) {
                    UIImage *img = [UIImage imageWithCGImage:cg scale:scale orientation:UIImageOrientationUp];
                    UIImageView *iv = [[UIImageView alloc] initWithImage:img];
                    iv.layer.minificationFilter = kCAFilterTrilinear;
                    iv.layer.magnificationFilter = kCAFilterLinear;
                    iv.bounds = CGRectMake(0, 0, native.width, native.height);
                    iv.center = CGPointMake(bounds.size.width / 2.0, bounds.size.height / 2.0);
                    iv.transform = CGAffineTransformMakeRotation(angle);
                    UIView *box = [[UIView alloc] initWithFrame:CGRectMake(0, 0, bounds.size.width, bounds.size.height)];
                    box.clipsToBounds = YES; box.userInteractionEnabled = NO;
                    [box addSubview:iv];
                    return box;
                }
            }
        } @catch (id e) {}
    }
    BOOL wasHintHidden = gCGHint.hidden;
    gCGHint.hidden = YES;
    UIView *still = DMScreenStillView(bounds);
    gCGHint.hidden = wasHintHidden;
    return still ?: [[UIScreen mainScreen] snapshotViewAfterScreenUpdates:NO];
}

static UIView *DMCGMakeTitleBarPreview(CGFloat width) {
    BOOL dark = DMSystemInterfaceStyle() == UIUserInterfaceStyleDark;
    UIVisualEffectView *bar = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:dark ? UIBlurEffectStyleSystemChromeMaterialDark : UIBlurEffectStyleSystemChromeMaterialLight]];
    bar.frame = CGRectMake(0, 0, width, kStageBarHeight);
    bar.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleBottomMargin;
    bar.userInteractionEnabled = NO;
    bar.alpha = 0.0;
    for (NSInteger i = 0; i < 3; i++) {
        UIView *dot = MSBDCoreMakeLightDot(i, NO, NULL);
        if (dot) {
            dot.center = CGPointMake(4.0 + i * kLightCell + kLightCell / 2.0, kStageBarHeight / 2.0);
            [bar.contentView addSubview:dot];
        }
    }
    UIView *sep = [[UIView alloc] initWithFrame:CGRectMake(0, kStageBarHeight - 0.5, width, 0.5)];
    sep.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;
    sep.backgroundColor = [UIColor colorWithWhite:dark ? 1.0 : 0.0 alpha:dark ? 0.14 : 0.10];
    [bar.contentView addSubview:sep];
    return bar;
}

static UIColor *DMCGAppCanvasColor(NSString *bundle, BOOL fallbackDark) {
    UIUserInterfaceStyle style = fallbackDark ? UIUserInterfaceStyleDark : UIUserInterfaceStyleLight;
    id scene = bundle.length ? DMFrontBoardSceneForBundle(bundle) : nil;
    SEL uis = NSSelectorFromString(@"userInterfaceStyle");
    if (scene) {
        for (NSString *key in @[@"clientSettings", @"settings"]) {
            id obj = nil; @try { obj = [scene valueForKey:key]; } @catch (id e) { obj = nil; }
            if (obj && [obj respondsToSelector:uis]) {
                long long s = ((long long (*)(id, SEL))objc_msgSend)(obj, uis);
                if (s == UIUserInterfaceStyleDark || s == UIUserInterfaceStyleLight) { style = (UIUserInterfaceStyle)s; break; }
            }
        }
    }
    if (style == UIUserInterfaceStyleDark) return [UIColor blackColor];
    return [[UIColor systemBackgroundColor] resolvedColorWithTraitCollection:[UITraitCollection traitCollectionWithUserInterfaceStyle:style]];
}

static void DMCGClearSceneWait(void) {
    gCGWaitBundle = nil;
    gCGWaitWindowSize = CGSizeZero;
    gCGWaitSceneGen++;
    gCGSceneResizeSent = NO;
    gCGSceneFirstFrameCommitted = NO;
    gCGHostAttachedAt = 0.0;
    gCGHandOffCheck = nil;
}

MSBD_INTERNAL id MSBDCornerGrabSceneCompletion(id scene, id settings, id completion) {
    if (!gCGWaitBundle.length || !scene || !settings) return completion;
    if (![settings respondsToSelector:NSSelectorFromString(@"frame")]) return completion;
    NSString *sb = DMBundleOfSceneID(scene);
    if (!sb.length || ![sb isEqualToString:gCGWaitBundle] || !DMSceneIsStageScene(scene, gCGWaitBundle)) return completion;
    CGRect f = ((CGRect (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"frame"));
    if (!MSBDCornerGrabSizeFitsWindow(f.size.width, f.size.height, gCGWaitWindowSize.width, gCGWaitWindowSize.height)) return completion;
    CGRect cur = CGRectNull;
    @try { cur = ((CGRect (*)(id, SEL))objc_msgSend)([scene valueForKey:@"settings"], NSSelectorFromString(@"frame")); } @catch (id e) {}
    if (gCGSceneResizeSent && !CGRectIsNull(cur) && fabs(f.size.width - cur.size.width) < 0.5 && fabs(f.size.height - cur.size.height) < 0.5) {
        return completion;
    }
    uint64_t gen = ++gCGWaitSceneGen;
    gCGSceneResizeSent = YES;
    gCGSceneFirstFrameCommitted = NO;
    CFTimeInterval sentAt = CACurrentMediaTime();
    NSString *watched = [gCGWaitBundle copy];
    void (^theirs)(long) = (void (^)(long))completion;
    return [^(long arg) {
        if (theirs) theirs(arg);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (gCGWaitSceneGen != gen || ![gCGWaitBundle isEqualToString:watched]) return;
            DMLog([NSString stringWithFormat:@"[cornergrab] %@ laid out for %@ (%.0f ms after resize)", watched, NSStringFromCGSize(f.size), (CACurrentMediaTime() - sentAt) * 1000.0]);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.034 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                if (gCGWaitSceneGen != gen || ![gCGWaitBundle isEqualToString:watched]) return;
                gCGSceneFirstFrameCommitted = YES;
                if (gCGHandOffCheck) gCGHandOffCheck();
            });
        });
    } copy];
}

static BOOL DMCGViewHasLiveContextLayerHost(UIView *v) {
    if (!v || v.hidden || v.alpha <= 0.05) return NO;
    CALayer *vl = v.layer;
    if (!vl || vl.hidden || vl.opacity <= 0.05 || v.bounds.size.width < 40.0 || v.bounds.size.height < 40.0) return NO;
    SEL ctxSel = NSSelectorFromString(@"contextId");
    if ([NSStringFromClass([vl class]) containsString:@"LayerHost"] && [vl respondsToSelector:ctxSel]) {
        return ((unsigned int (*)(id, SEL))objc_msgSend)(vl, ctxSel) != 0;
    }
    for (CALayer *sub in vl.sublayers) {
        if (!sub.hidden && sub.opacity > 0.05 && sub.bounds.size.width >= 40.0 && sub.bounds.size.height >= 40.0
            && [NSStringFromClass([sub class]) containsString:@"LayerHost"] && [sub respondsToSelector:ctxSel]
            && ((unsigned int (*)(id, SEL))objc_msgSend)(sub, ctxSel) != 0) {
            return YES;
        }
    }
    return NO;
}

// (259c) The opacity a view has on screen now: its presentation layer's while an animation runs on it, else its own; 0 when hidden.
static double DMCGShownOpacity(UIView *v) {
    if (!v || v.hidden) return 0.0;
    CALayer *l = v.layer, *pl = l.presentationLayer;
    return (double)(pl ? pl.opacity : l.opacity);
}
static uint64_t gCGScreenWaitLoggedGen = 0;
static void DMCGInspectStageReadiness(UIView *st, NSString *bundle, BOOL *outHostAttached, BOOL *outVeilClear,
                                      BOOL *outSceneContentReady, BOOL *outNeedsResize, BOOL *outResizeCommitted) {
    BOOL veilClear = YES, foundHost = NO;
    double veilShown = 0.0;   // (259c: the most opaque of our veils on screen; a fading veil's alpha already reads 0)
    DMEngine eng = DMActiveEngine();
    BOOL mwFlex = (eng == DMEngineMilkyWay && gFlexResize);
    UIView *mwContent = nil;
    if (mwFlex && st) {
        @try { mwContent = [st valueForKey:@"contentView"]; } @catch (id e) { mwContent = nil; }
        if (![mwContent isKindOfClass:[UIView class]]) mwContent = nil;
    }
    BOOL mwAtSize = YES;
    int mwHosts = 0;
    if (st) {
        NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:st];
        for (int n = 0; q.count && n < 400; n++) {
            UIView *v = q.firstObject; [q removeObjectAtIndex:0];
            NSString *aid = v.accessibilityIdentifier;
            if (aid.length && [aid hasPrefix:@"MSBVeil-"]) veilShown = MAX(veilShown, DMCGShownOpacity(v));
            if (!v.hidden && v.alpha > 0.05) {
                if (DMCGViewHasLiveContextLayerHost(v)) {
                    foundHost = YES;
                    if (mwContent && [v isDescendantOfView:mwContent]) {
                        mwHosts++;
                        CGRect r = [v convertRect:v.bounds toView:mwContent], want = mwContent.bounds;
                        if (fabs(CGRectGetMinX(r) - CGRectGetMinX(want)) > 4.0 || fabs(CGRectGetMinY(r) - CGRectGetMinY(want)) > 4.0
                            || fabs(r.size.width - want.size.width) > 4.0 || fabs(r.size.height - want.size.height) > 4.0) mwAtSize = NO;
                    }
                }
                if (v.subviews.count) [q addObjectsFromArray:v.subviews];
            }
        }
    }
    if (mwContent && (mwHosts == 0 || !mwAtSize)) foundHost = NO;
    if (st) {   // (259c: the window's whole chain up to its window, on screen against the model: Aerial 5 fades a new window in by itself)
        double shown = 1.0, model = 1.0;
        for (UIView *u = st; u; u = u.superview) { shown *= DMCGShownOpacity(u); model *= u.hidden ? 0.0 : (double)u.layer.opacity; }
        veilClear = MSBDCornerGrabOnScreenClear(veilShown, shown, model) != 0;
        if (!veilClear && veilShown <= 0.01 && gCGScreenWaitLoggedGen != gCGWaitSceneGen) {
            gCGScreenWaitLoggedGen = gCGWaitSceneGen;
            DMLog([NSString stringWithFormat:@"[cornergrab] %@: the window is not fully on screen yet (opacity on screen %.2f, model %.2f): the card waits", bundle, shown, model]);
        }
    } else veilClear = veilShown <= 0.01;
    id sc = bundle.length ? DMFrontBoardSceneForBundle(bundle) : nil;
    BOOL contentReady = NO;
    if (sc && DMSceneAlive(sc)) {
        long long cs = [sc respondsToSelector:NSSelectorFromString(@"contentState")]
                     ? ((long long (*)(id, SEL))objc_msgSend)(sc, NSSelectorFromString(@"contentState")) : 2;
        contentReady = (cs == 2);
    }
    CFTimeInterval now = CACurrentMediaTime();
    if (foundHost && veilClear && contentReady) {
        if (gCGHostAttachedAt <= 0.0) {
            gCGHostAttachedAt = now;
            uint64_t gen = gCGWaitSceneGen;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.036 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                if (gCGWaitSceneGen == gen && gCGHandOffCheck) gCGHandOffCheck();
            });
        }
    } else {
        gCGHostAttachedAt = 0.0;
    }
    BOOL hostLatched = foundHost && gCGHostAttachedAt > 0.0 && (now - gCGHostAttachedAt) >= 0.034;
    BOOL needsResize = (eng == DMEngineAerial) || ((eng == DMEngineMilkyWay || eng == DMEngineZetsu) && gFlexResize);
    BOOL resizeCommitted = gCGSceneFirstFrameCommitted;
    if (!resizeCommitted && needsResize && !gCGSceneResizeSent && gCGHostAttachedAt > 0.0 && (now - gCGHostAttachedAt) >= 0.09 && sc) {
        CGRect cur = CGRectNull;
        @try { cur = ((CGRect (*)(id, SEL))objc_msgSend)([sc valueForKey:@"settings"], NSSelectorFromString(@"frame")); } @catch (id e) {}
        if (!CGRectIsNull(cur) && MSBDCornerGrabSizeFitsWindow(cur.size.width, cur.size.height, gCGWaitWindowSize.width, gCGWaitWindowSize.height)) {
            resizeCommitted = YES;
        }
    }
    if (outHostAttached) *outHostAttached = hostLatched;
    if (outVeilClear) *outVeilClear = veilClear;
    if (outSceneContentReady) *outSceneContentReady = contentReady;
    if (outNeedsResize) *outNeedsResize = needsResize;
    if (outResizeCommitted) *outResizeCommitted = resizeCommitted;
}

// The picture inside the box (259): scaled uniformly to fit and centred in the card's content area below the smoothly ramping 24 pt title bar.
static void DMCGLayoutPicture(void) {
    if (!gCGClip || !gCGPicture) return;
    MSBDGrabPlacement pl = MSBDCornerGrabPicturePlacement(gCGLive, gCG.screenW, gCG.screenH, kStageBarHeight, gCGFsTopInset, gCGShowTitleBar ? 1 : 0);
    gCGPicture.transform = CGAffineTransformMakeScale((CGFloat)pl.scale, (CGFloat)pl.scale);
    gCGPicture.layer.position = CGPointMake((CGFloat)pl.centerX, (CGFloat)pl.centerY);
    if (gCGTitleBar) gCGTitleBar.alpha = (CGFloat)pl.barAlpha;
}
static void DMCGSetBox(CGRect r, UIWindow *host, BOOL updateShadowPath) {
    (void)host;
    if (!gCGBox) return;
    gCGBox.frame = r; gCGClip.frame = gCGBox.bounds;
    if (gCGRim) gCGRim.frame = gCGClip.bounds;
    if (gCGTitleBar) gCGTitleBar.frame = CGRectMake(0, 0, gCGClip.bounds.size.width, kStageBarHeight);
    CGFloat k = MSBDCornerGrabChromeRamp(gCG.screenW, gCG.screenH, r.size.width, r.size.height);
    CGFloat cr = MSBDCornerGrabCornerRadius(gCGDisplayRadius, k);
    gCGClip.layer.cornerRadius = cr;
    if (gCGRim) { gCGRim.layer.cornerRadius = cr; gCGRim.alpha = k; }
    if (updateShadowPath) {
        gCGBox.layer.shadowOpacity = (float)(kMSBDCornerGrabShadowOpacity * k);
        gCGBox.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:gCGBox.bounds cornerRadius:cr].CGPath;
    }
    DMCGLayoutPicture();
    DMCGHintPlace(r);
}
static CGRect DMCGLiveRect(UIWindow *host) {
    UIScreen *s = [UIScreen mainScreen];
    return [host convertRect:CGRectMake(gCGLive.x, gCGLive.y, gCGLive.w, gCGLive.h) fromCoordinateSpace:s.coordinateSpace];
}
static void DMCGStopAnimator(void) {
    if (!gCGAnimator) return;
    UIViewPropertyAnimator *a = gCGAnimator;
    gCGAnimator = nil;
    if (a.state == UIViewAnimatingStateActive) [a stopAnimation:YES];
}
static void DMCGAnimateBoxTo(CGRect target, UIWindow *host, BOOL showTitleBar, double response, double dampingRatio, CGVector initVel, void (^doneBlock)(void)) {
    if (!gCGBox || !host) { if (doneBlock) doneBlock(); return; }
    DMCGStopAnimator();
    CALayer *bpl = gCGBox.layer.presentationLayer ?: gCGBox.layer;
    CALayer *cpl = gCGClip.layer.presentationLayer ?: gCGClip.layer;
    CGRect oldBounds = bpl.bounds;
    CGFloat oldCR = cpl.cornerRadius;
    float oldOp = bpl.shadowOpacity;
    CGFloat newK = MSBDCornerGrabChromeRamp(gCG.screenW, gCG.screenH, target.size.width, target.size.height);
    CGFloat newCR = MSBDCornerGrabCornerRadius(gCGDisplayRadius, newK);
    float newOp = (float)(kMSBDCornerGrabShadowOpacity * newK);
    CGPathRef fromPath = CGPathRetain([UIBezierPath bezierPathWithRoundedRect:oldBounds cornerRadius:oldCR].CGPath);
    CGPathRef toPath = CGPathRetain([UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, target.size.width, target.size.height) cornerRadius:newCR].CGPath);
    if (MSBReduceMotion()) {
        CABasicAnimation *rmPath = [CABasicAnimation animationWithKeyPath:@"shadowPath"];
        rmPath.fromValue = (__bridge id)fromPath; rmPath.toValue = (__bridge id)toPath;
        rmPath.duration = kMSBRMDuration; rmPath.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
        gCGBox.layer.shadowPath = toPath;
        [gCGBox.layer addAnimation:rmPath forKey:@"shadowPath"];
        CABasicAnimation *rmOp = [CABasicAnimation animationWithKeyPath:@"shadowOpacity"];
        rmOp.fromValue = @(oldOp); rmOp.toValue = @(newOp);
        rmOp.duration = kMSBRMDuration; rmOp.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
        gCGBox.layer.shadowOpacity = newOp;
        [gCGBox.layer addAnimation:rmOp forKey:@"shadowOpacity"];
        CGPathRelease(fromPath); CGPathRelease(toPath);
        [UIView animateWithDuration:kMSBRMDuration delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionCurveEaseInOut animations:^{
            gCGShowTitleBar = showTitleBar;
            DMCGSetBox(target, host, NO);
            if (gCGTitleBar) gCGTitleBar.alpha = showTitleBar ? 1.0 : 0.0;
        } completion:^(BOOL finished) { (void)finished; if (doneBlock) doneBlock(); }];
        return;
    }
    CGFloat stiff = (CGFloat)MSBDCornerGrabSpringStiffness(response);
    CGFloat damp = (CGFloat)MSBDCornerGrabSpringDamping(response, dampingRatio);
    CGVector vClean = CGVectorMake(isfinite(initVel.dx) ? initVel.dx : 0.0, isfinite(initVel.dy) ? initVel.dy : 0.0);

    UISpringTimingParameters *tp = [[UISpringTimingParameters alloc] initWithMass:1.0 stiffness:stiff damping:damp initialVelocity:vClean];
    UIViewPropertyAnimator *anim = [[UIViewPropertyAnimator alloc] initWithDuration:0.0 timingParameters:tp];
    gCGAnimator = anim;
    [anim addAnimations:^{
        gCGShowTitleBar = showTitleBar;
        DMCGSetBox(target, host, NO);
        if (gCGTitleBar) gCGTitleBar.alpha = showTitleBar ? 1.0 : 0.0;
    }];
    [anim addCompletion:^(UIViewAnimatingPosition pos) {
        (void)pos;
        if (gCGAnimator == anim) gCGAnimator = nil;
        if (gCGBox) gCGBox.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:gCGBox.bounds cornerRadius:gCGClip.layer.cornerRadius].CGPath;
        if (doneBlock) doneBlock();
    }];
    [anim startAnimation];

    // (237 S5 / N2 / N3: never replace UIViewPropertyAnimator's own layer animations; drive shadowPath and shadowOpacity with explicit 120 Hz CA springs
    //  using the dominant-axis velocity so opposite-signed bottom-left dx/dy never cancel out)
    CGFloat domVel = fabs(vClean.dx) >= fabs(vClean.dy) ? vClean.dx : vClean.dy;
    CASpringAnimation *spAnim = [CASpringAnimation animationWithKeyPath:@"shadowPath"];
    spAnim.mass = 1.0; spAnim.stiffness = stiff; spAnim.damping = damp;
    spAnim.initialVelocity = domVel;
    spAnim.fromValue = (__bridge id)fromPath;
    spAnim.toValue = (__bridge id)toPath;
    spAnim.duration = anim.duration > 0.05 ? anim.duration : spAnim.settlingDuration;
    if (@available(iOS 15.0, *)) spAnim.preferredFrameRateRange = CAFrameRateRangeMake(80, 120, 120);
    gCGBox.layer.shadowPath = toPath;
    [gCGBox.layer addAnimation:spAnim forKey:@"shadowPath"];

    CASpringAnimation *opAnim = [CASpringAnimation animationWithKeyPath:@"shadowOpacity"];
    opAnim.mass = 1.0; opAnim.stiffness = stiff; opAnim.damping = damp;
    opAnim.initialVelocity = domVel;
    opAnim.fromValue = @(oldOp);
    opAnim.toValue = @(newOp);
    opAnim.duration = spAnim.duration;
    if (@available(iOS 15.0, *)) opAnim.preferredFrameRateRange = CAFrameRateRangeMake(80, 120, 120);
    gCGBox.layer.shadowOpacity = newOp;
    [gCGBox.layer addAnimation:opAnim forKey:@"shadowOpacity"];

    CGPathRelease(fromPath);
    CGPathRelease(toPath);
}

static BOOL DMCGOverlayBegin(void) {
    UIWindow *host = DMStatusBarWindow();   // (the real, upright status bar window, as the green light's cover: above the app, our menu bar over it)
    if (!MSBDCornerGrabHostReady(host != nil, host.hidden, host.alpha)) return NO;
    // (237 B1: synchronously remove any live or fading overlay from an interrupted spring-back before stopping its animator, so an old overlay is never orphaned)
    if (gCGOverlay) DMCGOverlayEnd(0.0);
    for (UIView *sv in [host.subviews copy]) {
        if ([sv.accessibilityIdentifier isEqualToString:@"MSBDCornerGrabOverlay"]) [sv removeFromSuperview];
    }
    CGRect b = host.bounds;
    DMCGStopAnimator();
    DMCGReleaseAllPortals();
    gCGDisplayRadius = DMCGScreenCornerRadius();
    gCGFsTopInset = MAX(0.0, DMMenuBarHeight());
    gCGShowTitleBar = NO;
    DMCGClearSceneWait();
    BOOL dark = DMSystemInterfaceStyle() == UIUserInterfaceStyleDark;

    UIView *pic = [[UIView alloc] initWithFrame:CGRectMake(0, 0, b.size.width, b.size.height)];
    pic.userInteractionEnabled = NO;
    pic.layer.anchorPoint = CGPointMake(0.5, 0.5);
    pic.bounds = CGRectMake(0, 0, b.size.width, b.size.height);

    UIView *fsv = gCGBundle.length ? DMMSWFullScreenView(gCGBundle, NO) : nil;
    UIView *livePortal = fsv ? DMCGPortalInHost(fsv, host, pic) : nil;
    UIView *still = nil;
    if (livePortal) {
        livePortal.accessibilityIdentifier = @"MSBDCornerGrabLivePortal";
    } else {
        still = (fsv ? DMCGSceneReplicantInHost(fsv, host, pic) : nil);
        if (!still) {
            still = DMCGSceneStillView(gCGBundle, b);
            if (still) { still.frame = pic.bounds; [pic addSubview:still]; }
        }
        if (!still) return NO;
    }

    UIView *ov = [[UIView alloc] initWithFrame:b];
    ov.userInteractionEnabled = NO;
    ov.accessibilityIdentifier = @"MSBDCornerGrabOverlay";
    UIView *back = [[UIView alloc] initWithFrame:b];
    back.backgroundColor = dark ? [UIColor colorWithWhite:0.06 alpha:1.0] : [UIColor colorWithWhite:0.92 alpha:1.0];
    back.clipsToBounds = YES;
    DMCGPopulateBackdrop(back, host);
    [ov addSubview:back];

    UIView *box = [[UIView alloc] initWithFrame:b];
    box.accessibilityIdentifier = @"MSBDCornerGrabBox";
    box.layer.shadowColor = [UIColor blackColor].CGColor;
    box.layer.shadowRadius = kMSBDCornerGrabShadowRadius;
    box.layer.shadowOffset = CGSizeMake(0, kMSBDCornerGrabShadowOffsetY);
    box.layer.shadowOpacity = 0.0;

    UIView *clip = [[UIView alloc] initWithFrame:box.bounds];
    clip.accessibilityIdentifier = @"MSBDCornerGrabClip";
    clip.backgroundColor = DMCGAppCanvasColor(gCGBundle, dark);
    clip.clipsToBounds = YES;
    clip.layer.cornerCurve = kCACornerCurveContinuous;
    [clip addSubview:pic];

    UIView *titleBar = DMCGMakeTitleBarPreview(b.size.width);
    [clip addSubview:titleBar];

    UIView *rim = [[UIView alloc] initWithFrame:clip.bounds];
    rim.userInteractionEnabled = NO;
    rim.layer.cornerCurve = kCACornerCurveContinuous;
    rim.layer.borderWidth = 0.5;
    rim.layer.borderColor = [UIColor colorWithWhite:dark ? 1.0 : 0.0 alpha:dark ? 0.18 : 0.10].CGColor;
    rim.alpha = 0.0;
    [clip addSubview:rim];

    [box addSubview:clip];
    [ov addSubview:box];
    [host insertSubview:ov atIndex:0];   // (under the status bar's own content: the menu bar stays on top, as over the desktop)
    if (gCGHint) [host bringSubviewToFront:gCGHint];
    gCGOverlay = ov; gCGBox = box; gCGClip = clip; gCGPicture = pic;
    gCGStillView = still; gCGLivePortal = livePortal; gCGTitleBar = titleBar; gCGRim = rim;
    gCGStillIsBitmap = NO;   // (259c: a still made here is the replica / older still; the freeze makes the bitmap)
    gCGLive = (MSBDGrabRect){0, 0, gCG.screenW, gCG.screenH};
    DMCGSetBox(DMCGLiveRect(host), host, YES);
    UIView *mine = ov;   // (237 B1: remove mine by superview whether or not gCGOverlay moved on, so no view can ever stay over the screen)
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(30.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (!mine.superview) return;
        DMLog(@"[cornergrab] overlay still up after 30 s: removed");
        if (gCGOverlay == mine) {
            DMCGOverlayEnd(0.0);
            if (gCG.state == kMSBDGrabCommitting) gCG.state = kMSBDGrabIdle;
        } else {
            [mine removeFromSuperview];
        }
    });
    return YES;
}
static void DMCGOverlayEnd(NSTimeInterval fade) {
    DMCGStopAnimator();
    DMCGClearSceneWait();
    UIView *ov = gCGOverlay;
    gCGOverlay = nil; gCGBox = nil; gCGClip = nil; gCGPicture = nil;
    gCGStillView = nil; gCGTitleBar = nil; gCGRim = nil; gCGShowTitleBar = NO; gCGStillIsBitmap = NO;
    DMCGHintHide();
    if (!ov) { DMCGReleaseAllPortals(); DMCGReleaseWindows(@"no card"); return; }
    if (fade <= 0.0) { DMCGReleaseAllPortals(); [ov removeFromSuperview]; DMCGReleaseWindows(@"the card is gone"); return; }
    uint64_t holdGen = gCGHoldGen;   // (259c: the windows come back over the card's window once it has faded, not before: under it they fade in with it)
    [UIView animateWithDuration:fade delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionCurveEaseInOut animations:^{ ov.alpha = 0.0; } completion:^(BOOL done) {
        (void)done;
        if (!gCGOverlay) DMCGReleaseAllPortals();
        [ov removeFromSuperview];
        if (gCGHoldGen == holdGen) DMCGReleaseWindows(@"the card has faded");
    }];
}

// Finger-tracking move, cancel spring-back, and velocity-aware release commit
static void DMCGMove(CGPoint sp) {
    UIWindow *host = DMStatusBarWindow();
    CGSize m = MSBDWindowMinSize();
    gCGLive = MSBDCornerGrabLiveRect(gCG.corner, gCG.screenW, gCG.screenH, gCG.downX, gCG.downY, sp.x, sp.y, m.width, m.height);
    [CATransaction begin]; [CATransaction setDisableActions:YES];
    if (host) DMCGSetBox(DMCGLiveRect(host), host, YES);
    [CATransaction commit];
}
static void DMCGSpringBack(NSString *why) {
    DMLog([NSString stringWithFormat:@"[cornergrab] %@: back to full screen (%@)", gCGBundle ?: @"-", why]);
    UIWindow *host = DMStatusBarWindow();
    UIView *box = gCGBox;
    gCGBundle = nil;
    if (!box || !host) { DMCGOverlayEnd(0.0); return; }
    MSBDGrabRect from = gCGLive;
    gCGLive = (MSBDGrabRect){0, 0, gCG.screenW, gCG.screenH};
    CGRect full = DMCGLiveRect(host);
    double remX = gCG.corner == kMSBDCornerBottomRight ? (gCG.screenW - (from.x + from.w)) : (0.0 - from.x);
    double remY = gCG.screenH - (from.y + from.h);
    CGVector v0 = CGVectorMake((CGFloat)MSBDSpringVelocity(gCG.vx, remX), (CGFloat)MSBDSpringVelocity(gCG.vy, remY));
    DMCGHintHide();
    DMCGAnimateBoxTo(full, host, NO, kMSBDCornerGrabCancelResponse, kMSBDCornerGrabCancelDamping, v0, ^{
        if (gCGBox == box) DMCGOverlayEnd(0.08);
    });
}
static void DMCGCommit(void) {
    NSString *bundle = gCGBundle;
    UIWindow *host = DMStatusBarWindow();
    if (!MSBDCornerGrabCanCommit(bundle.length > 0, host != nil, [[DMFrontApp() bundleIdentifier] isEqualToString:bundle], DMFullScreenAppInFront())) {
        gCG.state = kMSBDGrabIdle; DMCGSpringBack(@"the app is no longer full screen in front"); return;
    }
    CGRect u = DMUsableArea();
    CGSize m = MSBDWindowMinSize();
    MSBDGrabRect cur = gCGLive;
    double projX = gCG.lastX, projY = gCG.lastY;
    MSBDCornerGrabThrowPoint(gCG.lastX, gCG.lastY, gCG.vx, gCG.vy, &projX, &projY);
    MSBDGrabRect thrown = MSBDCornerGrabLiveRect(gCG.corner, gCG.screenW, gCG.screenH, gCG.downX, gCG.downY, projX, projY, m.width, m.height);
    MSBDGrabRect f = MSBDCornerGrabFinalRect(thrown, (MSBDGrabRect){u.origin.x, u.origin.y, u.size.width, u.size.height}, m.width, m.height);
    CGRect window = CGRectMake(f.x, f.y, f.w, f.h);
    UIScreen *s = [UIScreen mainScreen];
    CGRect inHost = [host convertRect:window fromCoordinateSpace:s.coordinateSpace];
    UIView *box = gCGBox;
    double remX = gCG.corner == kMSBDCornerBottomRight ? ((f.x + f.w) - (cur.x + cur.w)) : (f.x - cur.x);
    double remY = (f.y + f.h) - (cur.y + cur.h);
    CGVector v0 = CGVectorMake((CGFloat)MSBDSpringVelocity(gCG.vx, remX), (CGFloat)MSBDSpringVelocity(gCG.vy, remY));

    // (237 S8: keep the live portal active throughout the 120 Hz release spring so finger-lift begins the spring with zero main-thread snapshot or
    //  scene-resize work; freeze the portal and run DMWindowLayout once the spring has settled at the destination window frame)
    gCGLive = f;
    DMCGHintHide();
    DMCGAnimateBoxTo(inHost, host, YES, kMSBDCornerGrabReleaseResponse, kMSBDCornerGrabReleaseDamping, v0, nil);
    DM_FEATURE_MARK("corner-drag-window");
    DMLog([NSString stringWithFormat:@"[cornergrab] %@ let go from the %s corner (v=%.0f,%.0f pt/s): a window at %@", bundle, MSBDCornerGrabCornerName(gCG.corner), gCG.vx, gCG.vy, NSStringFromCGRect(window)]);
    CGRect askedStage = DMA5StageFromWindow(window);
    NSString *commitBundle = [bundle copy];
    __block BOOL layoutPlaced = NO;
    __block CFTimeInterval layoutPlacedAt = 0.0;
    __block BOOL handOffDone = NO;
    __block int heldAgain = 0;
    CFTimeInterval t0 = CACurrentMediaTime();
    BOOL rm = UIAccessibilityIsReduceMotionEnabled();
    NSTimeInterval minSettle = rm ? 0.20 : 0.42;
    NSTimeInterval layoutDelay = rm ? 0.18 : 0.34;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(layoutDelay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        // (237 S3: re-verify front app, switch, unlock and orientation on the deferred turn before placing the window)
        CGSize scrNow = [UIScreen mainScreen].bounds.size;
        if (gCGBox != box || !gCornerGrabActive || !DMScreenOnAndUnlocked() || MSBDCornerGrabScreenRotated(&gCG, scrNow.width, scrNow.height)
            || !MSBDCornerGrabCanCommit(commitBundle.length > 0, DMStatusBarWindow() != nil, [[DMFrontApp() bundleIdentifier] isEqualToString:commitBundle], DMFullScreenAppInFront())) {
            MSBDCornerGrabStep(&gCG, kMSBDGrabEvWindowReady, 0, 0, CACurrentMediaTime(), 1);
            if (gCGBox == box) { gCGBundle = nil; DMCGOverlayEnd(0.12); }
            return;
        }
        [CATransaction begin]; [CATransaction setDisableActions:YES];
        DMCGFreezeLivePortal();
        [CATransaction commit];
        gCGWaitBundle = commitBundle;
        gCGWaitWindowSize = window.size;
        gCGWaitSceneGen++;
        gCGSceneResizeSent = NO;
        gCGSceneFirstFrameCommitted = NO;
        gCGHostAttachedAt = 0.0;
        // (259c: the windows under the card's window before the engine makes the new one, so it comes up under the card, not over it)
        BOOL layerInFront = MSBDCornerGrabWindowLayerInFront(DMDesiredWindowLevel()) != 0;
        NSUInteger shown = layerInFront ? DMVisibleWindowCount() : 0;
        if (DMTestFlag("/tmp/msb-cg-nohold")) DMLog(@"[cornergrab] debug: the windows not held under the card (/tmp/msb-cg-nohold)");   // (debug A/B; 0 in a release build)
        else if (MSBDCornerGrabHoldWindowsUnderCard(layerInFront ? 1 : 0, (int)MIN(shown, (NSUInteger)INT_MAX))) DMCGHoldWindows(box.window, @"the re-host");
        else DMLog([NSString stringWithFormat:@"[cornergrab] %@: %lu windows already in front of the app: not held under the card", commitBundle, (unsigned long)shown]);
        // (the green light's way into a window, with this frame asked for instead of a layout's: every engine's own transition runs under the picture)
        gWindowLayoutAskedFrame = askedStage; gWindowLayoutFrameAsked = YES;
        @try { DMWindowLayout(@"corner drag"); } @finally { gWindowLayoutFrameAsked = NO; layoutPlacedAt = CACurrentMediaTime(); layoutPlaced = YES; }
    });
    BOOL (^isReadyNow)(void) = ^BOOL{
        if (gCGBox != box) return YES;
        CGSize scrNow = [UIScreen mainScreen].bounds.size;
        if (MSBDCornerGrabScreenRotated(&gCG, scrNow.width, scrNow.height)) return YES;   // (237 N6: end overlay at once if rotated while committing)
        if (!layoutPlaced) return NO;
        CFTimeInterval now = CACurrentMediaTime();
        double elapsed = now - t0;
        double sincePlace = layoutPlacedAt > 0.0 ? (now - layoutPlacedAt) : 0.0;
        UIView *st = DMStageForBundle(bundle);
        BOOL isWin = [st isKindOfClass:[UIWindow class]];
        if (gCGHoldOn && st) {   // (259c: an engine that sets its new window's level itself is put back under the card on the next look)
            UIWindow *sw = isWin ? (UIWindow *)st : st.window;
            if (sw && sw.windowLevel > gCGHoldCardLevel - 0.25) {
                if (heldAgain++ < 3) DMLog([NSString stringWithFormat:@"[cornergrab] %@: its window came up at level %.1f, over the card: held under it again", bundle, sw.windowLevel]);
                DMApplyWindowLevel();
            }
        }
        BOOL hostAttached = NO, veilClear = NO, contentReady = NO, needsResize = YES, resizeCommitted = NO;
        DMCGInspectStageReadiness(st, bundle, &hostAttached, &veilClear, &contentReady, &needsResize, &resizeCommitted);
        return MSBDCornerGrabHandOffReady(elapsed, minSettle, layoutPlaced ? 1 : 0, sincePlace, kMSBDCornerGrabMaxSceneWait,
                                          st != nil, st ? st.hidden : 1, st ? st.alpha : 0.0, st ? DMStageMinimized(st) : 0,
                                          isWin, isWin && [objc_getAssociatedObject(st, kZetsuAdoptedKey) boolValue], st.window != nil,
                                          hostAttached, veilClear, contentReady, needsResize, resizeCommitted) != 0;
    };
    void (^finishHandOff)(BOOL) = ^(BOOL ok) {
        if (handOffDone) return;
        handOffDone = YES;
        CGSize scrNow = [UIScreen mainScreen].bounds.size;
        BOOL rotated = MSBDCornerGrabScreenRotated(&gCG, scrNow.width, scrNow.height);
        DMLog([NSString stringWithFormat:@"[cornergrab] %@: the window %@ after %.2f s (resizeSent=%d committed=%d)",
               bundle, (ok && !rotated) ? @"is there" : (rotated ? @"ended on rotation" : @"was not seen"),
               CACurrentMediaTime() - t0, gCGSceneResizeSent, gCGSceneFirstFrameCommitted]);
        MSBDCornerGrabStep(&gCG, kMSBDGrabEvWindowReady, 0, 0, CACurrentMediaTime(), 1);   // (the next finger may grab again)
        if (gCGBox == box) {
            gCGBundle = nil;
            DMCGOverlayEnd(rotated ? 0.0 : (MSBReduceMotion() ? kMSBRMDuration : kMSBDCornerGrabHandOffFade));
        } else {
            DMCGClearSceneWait();
        }
    };
    gCGHandOffCheck = ^{
        if (!handOffDone && isReadyNow()) finishHandOff(YES);
    };
    DMWaitFor(^BOOL{
        return handOffDone || isReadyNow();
    }, 68, ^(BOOL ok) {
        finishHandOff(ok);
    });
}

static BOOL DMCGStillEligible(void) {
    if (!gCornerGrabOn || DMTestFlag("/tmp/msb-nocornergrab")) return NO;
    DMEngine e = DMActiveEngine();
    if (DMSMEngine() || (e != DMEngineAerial && e != DMEngineZetsu && e != DMEngineMilkyWay)) return NO;
    CGSize scr = [UIScreen mainScreen].bounds.size;
    if (MSBDCornerGrabScreenRotated(&gCG, scr.width, scr.height)) return NO;
    if (MSBDCornerGrabBlockedByOverlay(DMScreenOnAndUnlocked(), DMSwitcherVisible(), DMCoverSheetShown(), gMSWOpen,
        DMControlCenterActive(), DMSpotlightShown(), DMLibraryVisible(), gMenuWindow && !gMenuWindow.hidden, gDockMenuOpen)) return NO;
    if (DMGARefuses(@"corner drag") || DMOnScreenKeyboardHeight() >= 100.0 || !DMFullScreenAppInFront()) return NO;
    if (!gCGBundle.length || ![[DMFrontApp() bundleIdentifier] isEqualToString:gCGBundle] || DMAppNeedsFullScreen(gCGBundle)) return NO;
    return DMCGSceneEligible(gCGBundle, gCG.corner, scr, NULL);
}

// The recognizer (one of iPadOS's system gestures of the built-in screen, never attached on Stage Manager)
@interface DMCGGestureDelegate : NSObject <UIGestureRecognizerDelegate>
@end
@implementation DMCGGestureDelegate
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldBeRequiredToFailByGestureRecognizer:(UIGestureRecognizer *)other {
    return DMCGMustFailBefore(g, other);
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)other {
    (void)g; (void)other;
    return NO;
}
@end
static DMCGGestureDelegate *DMCGSharedDelegate(void) {
    static DMCGGestureDelegate *d = nil;
    if (!d) d = [DMCGGestureDelegate new];
    return d;
}

@interface DMCornerGrabRecognizer : UIGestureRecognizer
@end
@implementation DMCornerGrabRecognizer {
    __weak UITouch *_finger;
}
- (BOOL)shouldBeRequiredToFailByGestureRecognizer:(UIGestureRecognizer *)other {
    return DMCGMustFailBefore(self, other);
}
- (BOOL)canPreventGestureRecognizer:(UIGestureRecognizer *)other {
    return DMCGMustFailBefore(self, other) ? YES : [super canPreventGestureRecognizer:other];
}
- (BOOL)canBePreventedByGestureRecognizer:(UIGestureRecognizer *)other {
    if ((gCG.state == kMSBDGrabPressed || gCG.state == kMSBDGrabGrabbed) && DMCGMustFailBefore(self, other)) return NO;
    return [super canBePreventedByGestureRecognizer:other];
}
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    (void)event;
    for (UITouch *t in touches) {
        if (_finger || gCG.state != kMSBDGrabIdle) {   // (237 S6: while grabbed, keep extra touches so cancelsTouchesInView blocks them from reaching the hidden app)
            if (_finger && gCG.state == kMSBDGrabGrabbed) { continue; }
            if (gCG.state == kMSBDGrabPressed) { gCG.state = kMSBDGrabIdle; DMCGHintHide(); gCGBundle = nil; }
            self.state = UIGestureRecognizerStateFailed;
            return;
        }
        CGPoint sp = DMCGScreenPoint(t, self.view);
        CGSize scr = [UIScreen mainScreen].bounds.size;
        gCG.screenW = scr.width; gCG.screenH = scr.height;
        // (the zone first: a finger anywhere else costs one comparison, fails at once, and lets Home / other gestures run untouched)
        NSString *bundle = nil, *why = nil;
        int corner = MSBDCornerGrabZoneAt(sp.x, sp.y, scr.width, scr.height);
        BOOL inZone = corner != kMSBDCornerNone;
        BOOL ok = inZone && DMCGEligible(t, corner, sp, &bundle, &why);
        if (inZone && !ok && DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[cornergrab] a finger in the corner at %@: not ours (%@)", NSStringFromCGPoint(sp), why]);
        if (MSBDCornerGrabStep(&gCG, kMSBDGrabEvDown, sp.x, sp.y, CACurrentMediaTime(), ok) == kMSBDGrabActFail) { self.state = UIGestureRecognizerStateFailed; return; }
        _finger = t; gCGBundle = [bundle copy];   // (237 N1: no corner arc on touch-down; taps never flash it)
    }
}
- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    UITouch *f = _finger;
    if (!f || ![touches containsObject:f]) return;
    CGSize scr = [UIScreen mainScreen].bounds.size;
    if (MSBDCornerGrabScreenRotated(&gCG, scr.width, scr.height)) {
        BOOL grabbed = gCG.state == kMSBDGrabGrabbed;
        MSBDCornerGrabReset(&gCG); _finger = nil;
        if (grabbed) DMCGSpringBack(@"screen rotated"); else { DMCGHintHide(); gCGBundle = nil; }
        self.state = grabbed ? UIGestureRecognizerStateCancelled : UIGestureRecognizerStateFailed;
        return;
    }
    NSArray<UITouch *> *samples = [event coalescedTouchesForTouch:f];
    if (!samples.count) samples = @[f];
    CFTimeInterval baseNow = CACurrentMediaTime(), fStamp = f.timestamp;
    int lastAct = kMSBDGrabActNone;
    CGPoint sp = DMCGScreenPoint(f, self.view);
    for (UITouch *s in samples) {
        sp = DMCGScreenPoint(s, self.view);
        CFTimeInterval st = baseNow + (s.timestamp - fStamp);
        int a = MSBDCornerGrabStep(&gCG, kMSBDGrabEvMove, sp.x, sp.y, st, 1);
        if (a == kMSBDGrabActFail) {   // (237 S1: outward or downward move >= 6 pt fails immediately, leaving scrolls and virtual sticks to the app)
            _finger = nil; DMCGHintHide(); gCGBundle = nil;
            self.state = UIGestureRecognizerStateFailed;
            return;
        }
        if (a == kMSBDGrabActBegin) {
            if (!DMCGStillEligible()) { MSBDCornerGrabReset(&gCG); _finger = nil; DMCGHintHide(); gCGBundle = nil; self.state = UIGestureRecognizerStateFailed; return; }
            if (!DMCGOverlayBegin()) { MSBDCornerGrabReset(&gCG); _finger = nil; DMCGHintHide(); gCGBundle = nil; self.state = UIGestureRecognizerStateFailed; return; }
            UIWindow *host = DMStatusBarWindow();
            if (host) DMCGHintShow(host);   // (237 N1: show the corner arc when the inward drag begins)
            DMLog([NSString stringWithFormat:@"[cornergrab] %@ grabbed by its %s corner (live portal %d, display r=%.1f)", gCGBundle, MSBDCornerGrabCornerName(gCG.corner), gCGLivePortal != nil, gCGDisplayRadius]);
            DMCGMove(sp);
            self.state = UIGestureRecognizerStateBegan;   // (fails iPadOS's waiting corner / Home gestures for this finger and cancels the app's touch)
            if (gCGHint) MSBAnimate(0.26, 0, 0.68, UIViewAnimationOptionBeginFromCurrentState, ^{ gCGHint.transform = CGAffineTransformMakeScale(1.16, 1.16); }, ^(BOOL done) {
                (void)done;
                if (gCGHint) MSBAnimate(0.22, 0, 0.84, UIViewAnimationOptionBeginFromCurrentState, ^{ gCGHint.transform = CGAffineTransformIdentity; }, nil);
            });
            lastAct = kMSBDGrabActNone;
        } else if (a == kMSBDGrabActMove) {
            lastAct = kMSBDGrabActMove;
        }
    }
    if (lastAct == kMSBDGrabActMove) {
        // (237 N7: if the app quit or crashed mid-drag, end cleanly instead of dragging a blank portal)
        Class sc = objc_getClass("SBDeviceApplicationSceneView");
        UIView *fsv = (sc && gCGBundle.length) ? DMMSWFullScreenView(gCGBundle, NO) : nil;
        if ((sc && ![fsv window]) || !DMFullScreenAppInFront()) {
            MSBDCornerGrabReset(&gCG); _finger = nil; gCGBundle = nil;
            DMCGOverlayEnd(0.10);
            self.state = UIGestureRecognizerStateCancelled;
            return;
        }
        DMCGMove(sp);
        self.state = UIGestureRecognizerStateChanged;
    }
}
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    (void)event;
    UITouch *f = _finger;
    if (!f || ![touches containsObject:f]) return;
    CGSize scr = [UIScreen mainScreen].bounds.size;
    if (MSBDCornerGrabScreenRotated(&gCG, scr.width, scr.height)) {
        BOOL grabbed = gCG.state == kMSBDGrabGrabbed;
        MSBDCornerGrabReset(&gCG); _finger = nil;
        if (grabbed) DMCGSpringBack(@"screen rotated"); else { DMCGHintHide(); gCGBundle = nil; }
        self.state = grabbed ? UIGestureRecognizerStateCancelled : UIGestureRecognizerStateFailed;
        return;
    }
    CGPoint sp = DMCGScreenPoint(f, self.view);
    int a = MSBDCornerGrabStep(&gCG, kMSBDGrabEvUp, sp.x, sp.y, CACurrentMediaTime(), 1);
    _finger = nil;
    if (a == kMSBDGrabActFail) { DMCGHintHide(); gCGBundle = nil; self.state = UIGestureRecognizerStateFailed; return; }   // (a tap: the app's)
    if (a == kMSBDGrabActCommit) { DMCGMove(sp); DMCGCommit(); self.state = UIGestureRecognizerStateEnded; return; }
    if (a == kMSBDGrabActSpringBack) { DMCGSpringBack(@"let go near the corner"); self.state = UIGestureRecognizerStateEnded; return; }
    self.state = self.state == UIGestureRecognizerStatePossible ? UIGestureRecognizerStateFailed : UIGestureRecognizerStateEnded;
}
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    (void)event;
    UITouch *f = _finger;
    if (!f || ![touches containsObject:f]) return;
    int a = MSBDCornerGrabStep(&gCG, kMSBDGrabEvCancel, 0, 0, CACurrentMediaTime(), 1);
    _finger = nil;
    if (a == kMSBDGrabActSpringBack) { DMCGSpringBack(@"the touch was cancelled"); self.state = UIGestureRecognizerStateCancelled; return; }
    DMCGHintHide();
    self.state = self.state == UIGestureRecognizerStatePossible ? UIGestureRecognizerStateFailed : UIGestureRecognizerStateCancelled;
}
- (void)reset {
    [super reset];
    _finger = nil;
    if (gCG.state == kMSBDGrabPressed || gCG.state == kMSBDGrabGrabbed) {   // (prevented by another gesture, or the window went: whatever showed goes)
        BOOL grabbed = gCG.state == kMSBDGrabGrabbed;
        gCG.state = kMSBDGrabIdle;
        if (grabbed) DMCGSpringBack(@"the gesture ended elsewhere"); else { DMCGHintHide(); gCGBundle = nil; }
    }
}
@end

// Registration with UIKit's _UISystemGestureManager (never attached on Stage Manager: ADD 3)
static id DMCGGestureManager(UIWindow *w, id *displayOut, id *displayMgrOut) {
    Class c = objc_getClass("_UISystemGestureManager");
    if (!c || ![c respondsToSelector:@selector(sharedInstance)]) return nil;
    id m = ((id (*)(id, SEL))objc_msgSend)(c, @selector(sharedInstance));
    SEL win = @selector(windowForSystemGesturesForDisplayWithIdentity:);
    if (!m || ![m respondsToSelector:@selector(addGestureRecognizer:toDisplayWithIdentity:)] || ![m respondsToSelector:@selector(removeGestureRecognizer:fromDisplayWithIdentity:)]
        || ![m respondsToSelector:win]) return nil;
    Ivar iv = class_getInstanceVariable(object_getClass(m), "_displayIdentityToManagerMap");
    id map = iv ? object_getIvar(m, iv) : nil;
    if (![map isKindOfClass:[NSDictionary class]]) return nil;
    for (id display in [(NSDictionary *)map allKeys])
        if (((id (*)(id, SEL, id))objc_msgSend)(m, win, display) == w) {
            if (displayOut) *displayOut = display;
            if (displayMgrOut) *displayMgrOut = [(NSDictionary *)map objectForKey:display];
            return m;
        }
    return nil;
}
static id gCornerGrabMgr = nil, gCornerGrabDisplay = nil, gCornerGrabDisplayMgr = nil;   // the manager, display identity and per-display manager
static BOOL DMCornerGrabWantNow(void) {
    DMEngine e = DMActiveEngine();
    BOOL thirdParty = (e == DMEngineAerial || e == DMEngineZetsu || e == DMEngineMilkyWay);
    return MSBDCornerGrabShouldAttach(gCornerGrabOn, MSBD_CORNER_GRAB_SHIPPED, MSBDWin_DMWindowingEnabled(),
                                      DMSMEngine(), MSBDStage_DMSMEnginePicked(), thirdParty, gCornerGrabEngineSettled) != 0;
}
static BOOL DMCGIsInternalManagerGesture(UIGestureRecognizer *other) {
    if (!other) return NO;
    id dm = gCornerGrabDisplayMgr;
    if (dm && (id)other.delegate == dm) return YES;
    if (gCornerGrabInternalSet && [gCornerGrabInternalSet containsObject:other]) return YES;
    return [NSStringFromClass([(id)other.delegate class]) isEqualToString:@"__UISystemGestureManager"];
}
static BOOL DMCGMustFailBefore(UIGestureRecognizer *ours, UIGestureRecognizer *other) {
    if (!gCornerGrabActive || !ours || !other) return NO;
    UIView *v = ours.view;
    BOOL sameHost = v != nil && other.view == v && DMCGIsHostView(v);
    BOOL isHover = [other isKindOfClass:[UIHoverGestureRecognizer class]];
    NSArray<NSNumber *> *tt = other.allowedTouchTypes;
    BOOL takesDirect = !tt || !tt.count || [tt containsObject:@(UITouchTypeDirect)];
    BOOL res = MSBDCornerGrabMustFailBefore(gCornerGrabActive, other == ours, sameHost,
                                            isHover, takesDirect, DMCGIsInternalManagerGesture(other)) != 0;
#if DEBUG
    if (DMTestFlag("/tmp/msb-cgfailwatch")) {
        DMLog([NSString stringWithFormat:@"[cgfailwatch] other=%@ view=%@ delegate=%@ -> %d",
               NSStringFromClass([other class]), other.view ? NSStringFromClass([other.view class]) : @"nil",
               other.delegate ? NSStringFromClass([(id)other.delegate class]) : @"nil", res]);
    }
#endif
    return res;
}
// Direct refusal of SpringBoard's finger corner swipes (Screenshot & Quick Note: SBCornerFingerPanGestureRecognizer, 237 B2) when our corner drag owns
// a full-screen app's bottom corners. __UISystemGestureManager routes edge swipes through _externalEdgeSwipeGestures without consulting UIKit failure
// requirements on normal recognizers; refusing -_shouldBegin here guarantees Screenshot and Quick Note never fire from those corners while ours is ON,
// while leaving Stage Manager, switch-OFF, Home Screen, Split View / Slide Over, and Apple Pencil 100% stock.
static BOOL DMCGShouldBlockSystemCornerSwipe(UIGestureRecognizer *rec) {
    if (!gCornerGrabActive || !rec) return NO;
    BOOL cornerEligible = NO;
    if (gCG.state == kMSBDGrabIdle && (!gCornerGrabRec || gCornerGrabRec.state != UIGestureRecognizerStateFailed)) {
        UIView *rv = rec.view ?: gCornerGrabHost;
        UIWindow *rw = rv ? [rv window] : nil;
        UIScreen *sc = (rw && rw.screen) ? rw.screen : [UIScreen mainScreen];
        CGPoint sp = rw ? [rw convertPoint:[rec locationInView:rw] toCoordinateSpace:sc.coordinateSpace] : CGPointMake(-1, -1);
        CGSize scr = sc.bounds.size;
        int c = MSBDCornerGrabZoneAt(sp.x, sp.y, scr.width, scr.height);
        cornerEligible = (c != kMSBDCornerNone) && DMCGPointEligible(c, sp, sc, NULL, NULL);
    }
    BOOL block = MSBDCornerGrabShouldBlockCornerSwipe(gCornerGrabActive, gCG.state, cornerEligible) != 0;
#if DEBUG
    if (block && (DMTestFlag("/tmp/msb-forcecorner") || DMTestFlag("/tmp/macstatusbar-debug"))) {
        DMLog([NSString stringWithFormat:@"[cornergrab] blocked system corner swipe %@ %p (state=%d eligible=%d)",
               NSStringFromClass([rec class]), rec, gCG.state, cornerEligible]);
    }
#endif
    return block;
}
%group MSBDCornerGrabHooks
%hook SBCornerFingerPanGestureRecognizer
- (BOOL)_shouldBegin {
    if (DMCGShouldBlockSystemCornerSwipe((UIGestureRecognizer *)self)) return NO;
    return %orig;
}
%end
%end
static void DMCGUnregister(void) {
    gCornerGrabActive = NO;
    gCornerGrabInternalSet = nil;
    UIGestureRecognizer *rec = gCornerGrabRec;
    if (rec && gCornerGrabMgr && gCornerGrabDisplay)
        ((void (*)(id, SEL, id, id))objc_msgSend)(gCornerGrabMgr, @selector(removeGestureRecognizer:fromDisplayWithIdentity:), rec, gCornerGrabDisplay);
    UIView *v = rec.view;
    if (v) [v removeGestureRecognizer:rec];   // (anything the manager left)
    gCornerGrabRec = nil; gCornerGrabHost = nil; gCornerGrabMgr = nil; gCornerGrabDisplay = nil; gCornerGrabDisplayMgr = nil;
    MSBDCornerGrabReset(&gCG); gCGBundle = nil; [gCGHint removeFromSuperview]; gCGHint = nil; DMCGOverlayEnd(0.0);
}
static BOOL DMCGIsHostView(UIView *v) {   // (UISystemGestureView or a class made from it: CornerGrab.h MSBDCornerGrabIsHostClass)
    for (Class k = v ? object_getClass(v) : Nil; k; k = class_getSuperclass(k)) if (MSBDCornerGrabIsHostClass(class_getName(k))) return YES;
    return NO;
}
// On (or off) with the system gestures of the iPad's screen; never attached on Stage Manager (ADD 3).
static void DMCornerGrabAttach(void) {
    static BOOL settleQueued = NO;
    if (!settleQueued && gCornerGrabOn && !gCornerGrabEngineSettled) {   // (237 N5: never queue a timer when the switch is OFF)
        settleQueued = YES;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(12.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            gCornerGrabEngineSettled = YES;
            DMCornerGrabAttach();
        });
    }
    BOOL want = DMCornerGrabWantNow();
    if (!want) {
        BOOL had = gCornerGrabRec != nil;
        DMCGUnregister(); gCornerGrabTries = 0;
        if (had) DMLog(@"[cornergrab] off: the recognizer left iPadOS's system gestures");
        return;
    }
    static BOOL cornerSwipeHooked = NO;
    if (!cornerSwipeHooked && objc_getClass("SBCornerFingerPanGestureRecognizer")) {
        cornerSwipeHooked = YES;
        %init(MSBDCornerGrabHooks);
    }
    if (gCornerGrabRec && gCornerGrabMgr) { gCornerGrabActive = YES; return; }
    UIWindow *found = nil;
    id mgr = nil, display = nil, dispMgr = nil;
    for (UIWindow *w in DMAllWindows()) if ((w.screen ?: [UIScreen mainScreen]) == [UIScreen mainScreen] && DMCGWindowIsSystemGestures(w)) { found = w; mgr = DMCGGestureManager(w, &display, &dispMgr); break; }
    if (!mgr || !display) {
        if (++gCornerGrabTries <= 20) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMCornerGrabAttach(); });
        else DMLog(found ? @"[cornergrab] iPadOS's system gestures manager of the iPad's screen was not found: the corner drag cannot be watched"
                         : @"[cornergrab] no system gestures window on the iPad's screen: the corner drag cannot be watched");
        return;
    }
    gCornerGrabTries = 0;
    DMCGUnregister();
    gCornerGrabMgr = mgr; gCornerGrabDisplay = display; gCornerGrabDisplayMgr = dispMgr;
    if (dispMgr) {
        Ivar iv = class_getInstanceVariable(object_getClass(dispMgr), "_internalGestures");
        id set = iv ? object_getIvar(dispMgr, iv) : nil;
        if ([set isKindOfClass:[NSSet class]]) gCornerGrabInternalSet = [(NSSet *)set copy];
    }
    DMCornerGrabRecognizer *g = [[DMCornerGrabRecognizer alloc] initWithTarget:nil action:NULL];
    g.delegate = DMCGSharedDelegate();
    g.allowedTouchTypes = @[@(UITouchTypeDirect)];
    g.cancelsTouchesInView = YES;   // (as iPadOS's own system gestures: once ours has begun, the finger is no longer the app's)
    g.delaysTouchesBegan = NO; g.delaysTouchesEnded = NO;
    gCornerGrabRec = g;
    gCornerGrabActive = YES;
    ((void (*)(id, SEL, id, id))objc_msgSend)(mgr, @selector(addGestureRecognizer:toDisplayWithIdentity:), g, display);
    UIView *hv = g.view;
    gCornerGrabHost = hv;
    DMLog([NSString stringWithFormat:@"[cornergrab] on: watching the bottom corners of full-screen apps (dragged inward, replacing iPadOS's corner swipes), registered with %@; on %@%@ in %@",
        NSStringFromClass([mgr class]), hv ? NSStringFromClass([hv class]) : @"no view", DMCGIsHostView(hv) ? @"" : @" (not UISystemGestureView: unexpected)",
        hv.window ? NSStringFromClass([hv.window class]) : @"no window"]);
}
MSBD_WINDOW_CORE_SHARED void DMCornerGrabSync(void) {
    dispatch_async(dispatch_get_main_queue(), ^{ DMCornerGrabAttach(); });
}
static void DMCornerGrabApply(BOOL on) {
    gCornerGrabOn = on;
    dispatch_async(dispatch_get_main_queue(), ^{ DMCornerGrabAttach(); });
}
// ==== END SECTION: CornerGrab.h ====
// ==== the trampolines the rest of MacStatusBarCore calls (MSBDWindowCore.h) ============================================================
MSBD_INTERNAL BOOL MSBDWin_DMA5MaskOld(void) { return DMA5MaskOld(); }
MSBD_INTERNAL NSString *MSBDWin_DMActiveBundleForLights(void) { return DMActiveBundleForLights(); }
MSBD_INTERNAL void MSBDWin_DMAerial5SyncState(UIView *stage, CGRect frame) { DMAerial5SyncState(stage, frame); }
MSBD_INTERNAL BOOL MSBDWin_DMAerialAskedPlaceTake(NSString *bundle, CGRect *frame) { return DMAerialAskedPlaceTake(bundle, frame); }
MSBD_INTERNAL void MSBDWin_DMAerialGestureAfter(UIView *stage, UIGestureRecognizer *g, BOOL wasPan) { DMAerialGestureAfter(stage, g, wasPan); }
MSBD_INTERNAL BOOL MSBDWin_DMAerialGreenOpensNew(NSString *bundle) { return DMAerialGreenOpensNew(bundle); }
MSBD_INTERNAL void MSBDWin_DMAerialHandStart(UIView *stage, UIGestureRecognizer *g) { DMAerialHandStart(stage, g); }
MSBD_INTERNAL void MSBDWin_DMAerialLockedNote(UIView *stage) { DMAerialLockedNote(stage); }
MSBD_INTERNAL void MSBDWin_DMAerialMinimizeBody(UIView *stage) { DMAerialMinimizeBody(stage); }
MSBD_INTERNAL void MSBDWin_DMAerialMoveStage(UIView *stage, CGRect target, void (^done)(void)) { DMAerialMoveStage(stage, target, done); }
MSBD_INTERNAL BOOL MSBDWin_DMAerialPanBefore(UIView *stage, UIPanGestureRecognizer *g) { return DMAerialPanBefore(stage, g); }
MSBD_INTERNAL NSArray<UIView *> *MSBDWin_DMAerialStages(void) { return DMAerialStages(); }
MSBD_INTERNAL NSArray<UIView *> *MSBDWin_DMAerialStagesAll(void) { return DMAerialStagesAll(); }
MSBD_INTERNAL NSArray<UIWindow *> *MSBDWin_DMAllWindows(void) { return DMAllWindows(); }
MSBD_INTERNAL int MSBDWin_DMAppSizeOf(NSString *bundle) { return DMAppSizeOf(bundle); }
MSBD_INTERNAL void MSBDWin_DMAppSizesLoad(void) { DMAppSizesLoad(); }
MSBD_INTERNAL void MSBDWin_DMAssignDefaultSlots(void) { DMAssignDefaultSlots(); }
MSBD_INTERNAL void MSBDWin_DMAssignTilesKeepingPlaces(NSString *fresh) { DMAssignTilesKeepingPlaces(fresh); }
MSBD_INTERNAL void MSBDWin_DMAttachWindowFocus(UIView *window) { DMAttachWindowFocus(window); }
MSBD_INTERNAL BOOL MSBDWin_DMBehindDockHas(NSString *bundle) { return DMBehindDockHas(bundle); }
MSBD_INTERNAL void MSBDWin_DMBehindDockMoveEnded(UIView *st) { DMBehindDockMoveEnded(st); }
MSBD_INTERNAL void MSBDWin_DMBehindDockPlacedByUs(UIView *v, NSString *why) { DMBehindDockPlacedByUs(v, why); }
MSBD_INTERNAL void MSBDWin_DMBehindDockSet(NSString *bundle, BOOL behind, NSString *why) { DMBehindDockSet(bundle, behind, why); }
MSBD_INTERNAL CGRect MSBDWin_DMBehindDockTurnArea(NSString *bundle, CGRect usable) { return DMBehindDockTurnArea(bundle, usable); }
MSBD_INTERNAL BOOL MSBDWin_DMBoolIvar(id obj, const char *name, BOOL *found) { return DMBoolIvar(obj, name, found); }
MSBD_INTERNAL NSString *MSBDWin_DMBundleOfSceneID(id scene) { return DMBundleOfSceneID(scene); }
MSBD_INTERNAL void MSBDWin_DMCloseMenuIfOrientationStale(void) { DMCloseMenuIfOrientationStale(); }
MSBD_INTERNAL NSArray<NSString *> *MSBDWin_DMDefaultSlotNames(NSUInteger n) { return DMDefaultSlotNames(n); }
MSBD_INTERNAL void MSBDWin_DMDockPositionMoved(NSDictionary<NSString *, NSString *> *layouts) { DMDockPositionMoved(layouts); }
MSBD_INTERNAL CGRect MSBDWin_DMDockSideKept(CGRect window, unsigned how) { return DMDockSideKept(window, how); }
MSBD_INTERNAL void MSBDWin_DMEnforceStageFrame(UIView *stage, NSString *why) { DMEnforceStageFrame(stage, why); }
MSBD_INTERNAL void MSBDWin_DMFitGroupForget(NSString *bundleID) { DMFitGroupForget(bundleID); }
MSBD_INTERNAL CGRect MSBDWin_DMFitInto(CGRect f, CGRect usable) { return DMFitInto(f, usable); }
MSBD_INTERNAL BOOL MSBDWin_DMFitKeepsTile(UIView *s) { return DMFitKeepsTile(s); }
MSBD_INTERNAL NSMutableArray<NSString *> *MSBDWin_DMFitLeftAtCloseUp(NSArray<NSString *> *candidates) { return DMFitLeftAtCloseUp(candidates); }
MSBD_INTERNAL void MSBDWin_DMFitWatchSync(void) { DMFitWatchSync(); }
MSBD_INTERNAL id MSBDWin_DMFrontBoardSceneForBundle(NSString *bundleID) { return DMFrontBoardSceneForBundle(bundleID); }
MSBD_INTERNAL BOOL MSBDWin_DMFrontWindowTakesKeysNow(NSString *why) { return DMFrontWindowTakesKeysNow(why); }
MSBD_INTERNAL BOOL MSBDWin_DMHardwareKeyboardAttached(void) { return DMHardwareKeyboardAttached(); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDWin_DMIsSceneOfBundle(id s, NSString *bundle) { return DMIsSceneOfBundle(s, bundle); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMKBGateList(NSSet<NSString *> * __strong *behind, NSString * __strong *active) { DMKBGateList(behind, active); }
#endif
MSBD_INTERNAL id MSBDWin_DMKBSceneForApp(NSString *app) { return DMKBSceneForApp(app); }
MSBD_INTERNAL BOOL MSBDWin_DMKBUserFocusRequest(id kfc, id scene, NSString *why) { return DMKBUserFocusRequest(kfc, scene, why); }
MSBD_INTERNAL void MSBDWin_DMKeepKeyboardFocusOnWindowAfterTurn(void) { DMKeepKeyboardFocusOnWindowAfterTurn(); }
MSBD_INTERNAL BOOL MSBDWin_DMKeepWindowedApp(id app, NSString *what) { return DMKeepWindowedApp(app, what); }
MSBD_INTERNAL void MSBDWin_DMKeyboardFocusBehindWindows(void) { DMKeyboardFocusBehindWindows(); }
MSBD_INTERNAL id MSBDWin_DMKeyboardFocusController(void) { return DMKeyboardFocusController(); }
MSBD_INTERNAL void MSBDWin_DMKeyboardFocusFollowsFrontWindow(void) { DMKeyboardFocusFollowsFrontWindow(); }
MSBD_INTERNAL id MSBDWin_DMKeyboardHostOwningScene(UIView *host) { return DMKeyboardHostOwningScene(host); }
MSBD_INTERNAL UIView *MSBDWin_DMKeyboardPresentingHost(void) { return DMKeyboardPresentingHost(); }
MSBD_INTERNAL void MSBDWin_DMLayoutNoteHold(CFTimeInterval seconds) { DMLayoutNoteHold(seconds); }
MSBD_INTERNAL BOOL MSBDWin_DMLayoutNotesHeld(void) { return DMLayoutNotesHeld(); }
MSBD_INTERNAL void MSBDWin_DMLightAction(NSInteger which) { DMLightAction(which); }
MSBD_INTERNAL CGRect MSBDWin_DMNewWindowFrame(void) { return DMNewWindowFrame(); }
MSBD_INTERNAL void MSBDWin_DMOpenFullScreen(NSString *bundleID) { DMOpenFullScreen(bundleID); }
MSBD_INTERNAL CGRect MSBDWin_DMOpeningWindowFrameFor(NSString *bundle) { return DMOpeningWindowFrameFor(bundle); }
MSBD_INTERNAL NSString *MSBDWin_DMOrientKey(void) { return DMOrientKey(); }
MSBD_INTERNAL id MSBDWin_DMPortraitWindowSettings(id scene, id settings) { return DMPortraitWindowSettings(scene, settings); }
MSBD_INTERNAL void MSBDWin_DMRelayoutForOrientation(CGSize oldSize, CGSize newSize) { DMRelayoutForOrientation(oldSize, newSize); }
MSBD_INTERNAL void MSBDWin_DMRememberStageFrame(UIView *stage) { DMRememberStageFrame(stage); }
MSBD_INTERNAL void MSBDWin_DMRepairCollapsedStage(UIView *stage) { DMRepairCollapsedStage(stage); }
MSBD_INTERNAL void MSBDWin_DMRestoreWindows(int attempt) { DMRestoreWindows(attempt); }
MSBD_INTERNAL void MSBDWin_DMSMFitLetGo(NSString *key) { DMSMFitLetGo(key); }
MSBD_INTERNAL NSString *MSBDWin_DMSMWindowKeyOf(NSString *key) { return DMSMWindowKeyOf(key); }
MSBD_INTERNAL void MSBDWin_DMSaveWindowState(void) { DMSaveWindowState(); }
MSBD_INTERNAL CGRect MSBDWin_DMScaleFrame(CGRect f, CGSize from, CGSize to) { return DMScaleFrame(f, from, to); }
MSBD_INTERNAL BOOL MSBDWin_DMSceneAlive(id scene) { return DMSceneAlive(scene); }
MSBD_INTERNAL id MSBDWin_DMSceneForBundle(NSString *bundleID) { return DMSceneForBundle(bundleID); }
MSBD_INTERNAL BOOL MSBDWin_DMSceneFrameIsCanvas(CGRect f) { return DMSceneFrameIsCanvas(f); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDWin_DMSceneHasWindowFrame(id scene, CGRect has, CGRect f, long o) { return DMSceneHasWindowFrame(scene, has, f, o); }
#endif
MSBD_INTERNAL BOOL MSBDWin_DMSceneIsStageScene(id scene, NSString *bundle) { return DMSceneIsStageScene(scene, bundle); }
#if DEBUG
MSBD_INTERNAL unsigned long MSBDWin_DMSceneSupportedOrientations(id scene) { return DMSceneSupportedOrientations(scene); }
#endif
MSBD_INTERNAL BOOL MSBDWin_DMScreenOnAndUnlocked(void) { return DMScreenOnAndUnlocked(); }
MSBD_INTERNAL UIView *MSBDWin_DMScreenStillCopy(UIView *still, CGRect bounds) { return DMScreenStillCopy(still, bounds); }
MSBD_INTERNAL void MSBDWin_DMSetStageFrameSafe(UIView *stage, CGRect f) { DMSetStageFrameSafe(stage, f); }
MSBD_INTERNAL void MSBDWin_DMSetStageIntent(UIView *stage, CGRect frame) { DMSetStageIntent(stage, frame); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDWin_DMSettingsForeground(id settings) { return DMSettingsForeground(settings); }
#endif
#if DEBUG
MSBD_INTERNAL NSString *MSBDWin_DMShortSceneID(id scene) { return DMShortSceneID(scene); }
#endif
MSBD_INTERNAL CGRect MSBDWin_DMSlotFrame(NSString *bundleID) { return DMSlotFrame(bundleID); }
MSBD_INTERNAL NSString *MSBDWin_DMSlotNameForFrame(CGRect f) { return DMSlotNameForFrame(f); }
MSBD_INTERNAL void MSBDWin_DMSnapBegin(void) { DMSnapBegin(); }
MSBD_INTERNAL void MSBDWin_DMSnapEnd(void) { DMSnapEnd(); }
MSBD_INTERNAL CGRect MSBDWin_DMSnapEngineFrameFor(UIView *st, CGRect window) { return DMSnapEngineFrameFor(st, window); }
MSBD_INTERNAL CGRect MSBDWin_DMSnapEngineWindow(UIView *st, CGRect window, unsigned how) { return DMSnapEngineWindow(st, window, how); }
MSBD_INTERNAL CGRect MSBDWin_DMSnapFrameFor(NSString *who, CGRect window, unsigned how, const CGRect *others, int n, CGRect area) { return DMSnapFrameFor(who, window, how, others, n, area); }
MSBD_INTERNAL void MSBDWin_DMSnapInvalidate(void) { DMSnapInvalidate(); }
MSBD_INTERNAL void MSBDWin_DMSnapMoveEnded(UIView *st) { DMSnapMoveEnded(st); }
MSBD_INTERNAL BOOL MSBDWin_DMSnapOff(void) { return DMSnapOff(); }
MSBD_INTERNAL UIScreen *MSBDWin_DMSnapScreenOf(UIView *v) { return DMSnapScreenOf(v); }
MSBD_INTERNAL CGRect MSBDWin_DMSnapWindowOf(UIView *st) { return DMSnapWindowOf(st); }
MSBD_INTERNAL CGRect MSBDWin_DMSnapWindowOfFrame(UIView *st, CGRect f) { return DMSnapWindowOfFrame(st, f); }
MSBD_INTERNAL NSString *MSBDWin_DMStageBundle(UIView *stage) { return DMStageBundle(stage); }
MSBD_INTERNAL void MSBDWin_DMStageCoverPrepare(BOOL forEntrance) { DMStageCoverPrepare(forEntrance); }
MSBD_INTERNAL void MSBDWin_DMStageCoverRemove(void) { DMStageCoverRemove(); }
MSBD_INTERNAL UIView *MSBDWin_DMStageForBundle(NSString *bundleID) { return DMStageForBundle(bundleID); }
MSBD_INTERNAL BOOL MSBDWin_DMStageMinimized(UIView *stage) { return DMStageMinimized(stage); }
MSBD_INTERNAL void MSBDWin_DMStagePutBack(UIView *stage, CGRect frame) { DMStagePutBack(stage, frame); }
MSBD_INTERNAL id MSBDWin_DMStageScene(UIView *stage, NSString *bundle) { return DMStageScene(stage, bundle); }
MSBD_INTERNAL void MSBDWin_DMStageSetLayoutNote(UIView *st, id saved) { DMStageSetLayoutNote(st, saved); }
MSBD_INTERNAL BOOL MSBDWin_DMStageTakesPartInFit(UIView *s) { return DMStageTakesPartInFit(s); }
MSBD_INTERNAL void MSBDWin_DMStageTrace(NSString *what, UIView *stage) { DMStageTrace(what, stage); }
MSBD_INTERNAL id MSBDWin_DMStageValue(UIView *stage, NSArray<NSString *> *keys) { return DMStageValue(stage, keys); }
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMSymbolize(unsigned long long a) { DMSymbolize(a); }
#endif
MSBD_INTERNAL void MSBDWin_DMSyncMinimizedScenes(void) { DMSyncMinimizedScenes(); }
#if DEBUG
MSBD_INTERNAL NSString *MSBDWin_DMTilesText(NSArray<NSString *> *order, NSDictionary<NSString *, NSString *> *slots) { return DMTilesText(order, slots); }
#endif
MSBD_INTERNAL UIView *MSBDWin_DMTopStage(void) { return DMTopStage(); }
MSBD_INTERNAL void MSBDWin_DMWakeAllStages(NSString *why) { DMWakeAllStages(why); }
MSBD_INTERNAL long MSBDWin_DMWantedSceneOrientationOf(id scene, long current) { return DMWantedSceneOrientationOf(scene, current); }
MSBD_INTERNAL void MSBDWin_DMWatchFitClosures(void) { DMWatchFitClosures(); }
MSBD_INTERNAL void MSBDWin_DMWatchOrientation(void) { DMWatchOrientation(); }
#if DEBUG
MSBD_INTERNAL CGRect MSBDWin_DMWindowFrameForApp(CGRect f, long o) { return DMWindowFrameForApp(f, o); }
#endif
#if DEBUG
MSBD_INTERNAL CGRect MSBDWin_DMWindowFrameOnScreen(CGRect f, long o) { return DMWindowFrameOnScreen(f, o); }
#endif
#if DEBUG
MSBD_INTERNAL BOOL MSBDWin_DMWindowFrameTurns(id scene, CGRect f, long o) { return DMWindowFrameTurns(scene, f, o); }
#endif
MSBD_INTERNAL void MSBDWin_DMWindowLayout(NSString *name) { DMWindowLayout(name); }
MSBD_INTERNAL NSString *MSBDWin_DMWindowStatePath(void) { return DMWindowStatePath(); }
MSBD_INTERNAL BOOL MSBDWin_DMWindowWorkNeeded(void) { return DMWindowWorkNeeded(); }
MSBD_INTERNAL BOOL MSBDWin_DMWorkspaceIdle(void) { return DMWorkspaceIdle(); }
MSBD_INTERNAL __typeof__(gA5EntranceAt) *MSBDWin_gA5EntranceAt_ref(void) { return &gA5EntranceAt; }
MSBD_INTERNAL __typeof__(gA5EntranceBundle) *MSBDWin_gA5EntranceBundle_ref(void) { return &gA5EntranceBundle; }
MSBD_INTERNAL __typeof__(gA5EntranceFrame) *MSBDWin_gA5EntranceFrame_ref(void) { return &gA5EntranceFrame; }
MSBD_INTERNAL __typeof__(gA5ProvisionalLast) *MSBDWin_gA5ProvisionalLast_ref(void) { return &gA5ProvisionalLast; }
#if DEBUG
MSBD_INTERNAL __typeof__(gAppSizeForgotten) *MSBDWin_gAppSizeForgotten_ref(void) { return &gAppSizeForgotten; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gAppSizes) *MSBDWin_gAppSizes_ref(void) { return &gAppSizes; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gAppSizesRead) *MSBDWin_gAppSizesRead_ref(void) { return &gAppSizesRead; }
#endif
MSBD_INTERNAL __typeof__(gCoverSnap) *MSBDWin_gCoverSnap_ref(void) { return &gCoverSnap; }
MSBD_INTERNAL __typeof__(gDMSnapDepth) *MSBDWin_gDMSnapDepth_ref(void) { return &gDMSnapDepth; }
MSBD_INTERNAL __typeof__(gDMSnapSMShown) *MSBDWin_gDMSnapSMShown_ref(void) { return &gDMSnapSMShown; }
MSBD_INTERNAL __typeof__(gDMSnapSMShownKnown) *MSBDWin_gDMSnapSMShownKnown_ref(void) { return &gDMSnapSMShownKnown; }
#if DEBUG
MSBD_INTERNAL __typeof__(gDrawnWatches) *MSBDWin_gDrawnWatches_ref(void) { return &gDrawnWatches; }
#endif
MSBD_INTERNAL __typeof__(gFitGroup) *MSBDWin_gFitGroup_ref(void) { return &gFitGroup; }
MSBD_INTERNAL __typeof__(gFitSlots) *MSBDWin_gFitSlots_ref(void) { return &gFitSlots; }
MSBD_INTERNAL __typeof__(gFreeWindows) *MSBDWin_gFreeWindows_ref(void) { return &gFreeWindows; }
#if DEBUG
MSBD_INTERNAL __typeof__(gKBArbiter) *MSBDWin_gKBArbiter_ref(void) { return &gKBArbiter; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gKBBehind) *MSBDWin_gKBBehind_ref(void) { return &gKBBehind; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gKBGateLock) *MSBDWin_gKBGateLock_ref(void) { return &gKBGateLock; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gKBHeldBack) *MSBDWin_gKBHeldBack_ref(void) { return &gKBHeldBack; }
#endif
MSBD_INTERNAL __typeof__(gKeepCoveredInFront) *MSBDWin_gKeepCoveredInFront_ref(void) { return &gKeepCoveredInFront; }
MSBD_INTERNAL __typeof__(gKeepFgFlood) *MSBDWin_gKeepFgFlood_ref(void) { return &gKeepFgFlood; }
#if DEBUG
MSBD_INTERNAL __typeof__(gLastWindowState) *MSBDWin_gLastWindowState_ref(void) { return &gLastWindowState; }
#endif
MSBD_INTERNAL __typeof__(gLockingUntil) *MSBDWin_gLockingUntil_ref(void) { return &gLockingUntil; }
MSBD_INTERNAL __typeof__(gMinimizedOnlyApps) *MSBDWin_gMinimizedOnlyApps_ref(void) { return &gMinimizedOnlyApps; }
MSBD_INTERNAL __typeof__(gMinimizedOnlyLock) *MSBDWin_gMinimizedOnlyLock_ref(void) { return &gMinimizedOnlyLock; }
MSBD_INTERNAL __typeof__(gMoveKeepsOrder) *MSBDWin_gMoveKeepsOrder_ref(void) { return &gMoveKeepsOrder; }
MSBD_INTERNAL __typeof__(gNewWindowsFill) *MSBDWin_gNewWindowsFill_ref(void) { return &gNewWindowsFill; }
MSBD_INTERNAL __typeof__(gPreferRememberedFrame) *MSBDWin_gPreferRememberedFrame_ref(void) { return &gPreferRememberedFrame; }
#if DEBUG
MSBD_INTERNAL __typeof__(gPretendNoHardwareKeyboard) *MSBDWin_gPretendNoHardwareKeyboard_ref(void) { return &gPretendNoHardwareKeyboard; }
#endif
MSBD_INTERNAL __typeof__(gRestoringWindows) *MSBDWin_gRestoringWindows_ref(void) { return &gRestoringWindows; }
MSBD_INTERNAL __typeof__(gSaneSceneFrames) *MSBDWin_gSaneSceneFrames_ref(void) { return &gSaneSceneFrames; }
#if DEBUG
MSBD_INTERNAL __typeof__(gSceneCreateLogs) *MSBDWin_gSceneCreateLogs_ref(void) { return &gSceneCreateLogs; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gSceneStackLogs) *MSBDWin_gSceneStackLogs_ref(void) { return &gSceneStackLogs; }
#endif
MSBD_INTERNAL __typeof__(gSnapWindows) *MSBDWin_gSnapWindows_ref(void) { return &gSnapWindows; }
MSBD_INTERNAL __typeof__(gStageCover) *MSBDWin_gStageCover_ref(void) { return &gStageCover; }
#if DEBUG
MSBD_INTERNAL __typeof__(gSwitcherStackLogs) *MSBDWin_gSwitcherStackLogs_ref(void) { return &gSwitcherStackLogs; }
#endif
MSBD_INTERNAL __typeof__(gTitleDoubleTap) *MSBDWin_gTitleDoubleTap_ref(void) { return &gTitleDoubleTap; }
MSBD_INTERNAL __typeof__(gVeilColor) *MSBDWin_gVeilColor_ref(void) { return &gVeilColor; }
MSBD_INTERNAL __typeof__(gVeilColorTime) *MSBDWin_gVeilColorTime_ref(void) { return &gVeilColorTime; }
MSBD_INTERNAL __typeof__(gVeilSnap) *MSBDWin_gVeilSnap_ref(void) { return &gVeilSnap; }
MSBD_INTERNAL __typeof__(gWindowKeysOn) *MSBDWin_gWindowKeysOn_ref(void) { return &gWindowKeysOn; }
MSBD_INTERNAL __typeof__(gWindowSaveOn) *MSBDWin_gWindowSaveOn_ref(void) { return &gWindowSaveOn; }
MSBD_INTERNAL __typeof__(gWindowSizeChoice) *MSBDWin_gWindowSizeChoice_ref(void) { return &gWindowSizeChoice; }
MSBD_INTERNAL __typeof__(kAerialHandStartKey) *MSBDWin_kAerialHandStartKey_ref(void) { return &kAerialHandStartKey; }
MSBD_INTERNAL __typeof__(kStageByOrientKey) *MSBDWin_kStageByOrientKey_ref(void) { return &kStageByOrientKey; }
MSBD_INTERNAL __typeof__(kStageFitAloneKey) *MSBDWin_kStageFitAloneKey_ref(void) { return &kStageFitAloneKey; }
MSBD_INTERNAL __typeof__(kStageGestureKey) *MSBDWin_kStageGestureKey_ref(void) { return &kStageGestureKey; }
MSBD_INTERNAL __typeof__(kStageIntentSizeKey) *MSBDWin_kStageIntentSizeKey_ref(void) { return &kStageIntentSizeKey; }
#if DEBUG
MSBD_INTERNAL __typeof__(kStageLayoutNameKey) *MSBDWin_kStageLayoutNameKey_ref(void) { return &kStageLayoutNameKey; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(kStageSceneKey) *MSBDWin_kStageSceneKey_ref(void) { return &kStageSceneKey; }
#endif
MSBD_INTERNAL __typeof__(kStageTurnPlacedKey) *MSBDWin_kStageTurnPlacedKey_ref(void) { return &kStageTurnPlacedKey; }
MSBD_INTERNAL void MSBDWin_DMCornerGrabApply(BOOL on) { DMCornerGrabApply(on); }
