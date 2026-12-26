// MSBDStageDesktops.x -- the Stage Manager module (M08), one of its unit files: desktops and Home: the Home Screen behind the windows, one desktop
// for SpringBoard's transitions, the window limit and role repair, the Home rule and the desktop back after a respring, the bottom-edge swipe, after
// a Home, the App Switcher's cards. Moved out of MSBDStageManager.x unchanged after 1.8.9.9 (behaviour as in 1.8.9.9); what the module's files share
// is in MSBDStageManagerInternal.h.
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
static inline BOOL MSBDGuidedAccessActive(void) __attribute__((noinline));   // (common/GuidedAccess.h; alone here in DMSMHomeKeepsDesktop)
#import "../common/VersionGate.h"
#import "../common/WelcomeRule.h"
#import "../common/CrashGuard.h"
#import "../common/EngineBuilds.h"
#import "../common/MacPointerActive.h"
#include "../common/MacResizeCursor.h"
#import "../common/StageManagerAvailable.h"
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
#include "../common/RestoreGuard.h"
#include "../common/BarAutoHide.h"
#include "../common/HookList.h"
#include "../common/Diag.h"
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
#define DMSM_ROLES_OWNER 1   // (this file owns SMRoles.h: its functions and state are defined here, once for the module's files)
#import "MSBDStageManagerInternal.h"
// (the state header this file owns: its functions and state are defined here once for the Stage Manager module's files;
//  its include lines moved here from MSBDStageManager.x, where the other files had them)
#include "SMRoles.h"       // (the window roles a stage has, so how many windows a desktop holds: SpringBoard's own role space, sm-nolimit 4 Oct; Mac test tools/test-smroles.sh)
// (moved here from MSBDStageManager.x's SECTION: SMEngineAPI.h)
#include "SMRoles.h"   // (the window roles a stage has: DMSMPlanValid reads the highest, sm-nolimit)
// (forward declarations StatusBar.x had for the code below)
MSBD_STAGE_MODULE_SHARED void DMSMLimitTick(void);   // (SMLimit.h)
MSBD_STAGE_MODULE_SHARED void DMSMDeskWatchEngine(void);   // (SMDesktop.h: the switcher's style updated when the engine changes without a respring)
MSBD_STAGE_MODULE_SHARED void DMSMRestoreDesktopTick(void);   // (SMHome.h: once after a respring, the desktop comes back by itself on the Home Screen)
MSBD_STAGE_MODULE_SHARED void DMSMNoteRemoving(NSString *key, id stage);   // (SMLimit.h: the window our Minimize takes out)
MSBD_STAGE_MODULE_SHARED void DMSMGoHomeForReal(NSString *why);   // (SMHome.h: a Home of ours that puts the windows away -- the desktop's last window)
static BOOL DMSMRequestDisplayHome(id identity, NSString *why, BOOL emptyEntity);
MSBD_STAGE_MODULE_SHARED void DMSMAfterOurHome(NSString *what, id item, dispatch_block_t block);   // (SMAfterHome.h: the last window's removal once that Home is over)
MSBD_STAGE_MODULE_SHARED BOOL DMSMAfterHomeEnded(void);   // (SMAfterHome.h: inside that removal -- it runs because the Home transition was seen to end)
static BOOL DMSMAfterTVEmptyHolds(NSString *bundle, dispatch_block_t block);   // (SMAfterHome.h: an app's switcher clean-up waits for the TV's empty desktop)
MSBD_STAGE_MODULE_SHARED void DMSMHomeKeepsDesktop(id ctx);      // (SMHome.h: SpringBoard's Home keeps the desktop's windows on screen)
__attribute__((noinline)) MSBD_STAGE_MODULE_SHARED void DMSMHomeNoteResult(id ctx);        // (SMHome.h: the App Switcher's bookkeeping, from where SpringBoard went)
MSBD_STAGE_MODULE_SHARED id DMSMHomePrevState(id ctx);           // (SMHome.h: the layout state a transition starts from)
MSBD_STAGE_MODULE_SHARED BOOL DMSMHomeStateOf(id state, long long *env, id *stage);   // (SMHome.h: a layout state's environment and stage)
MSBD_STAGE_MODULE_SHARED id DMSMHomeCurrentState(void);           // (SMHome.h: the iPad switcher's layout state now)
#if DEBUG
static BOOL DMSMCardsTrigger(NSString *cmd);   // (SMCards.h: the App Switcher's cards with the Stage Manager engine)
#endif
static void DMSMDeskOutsideTouch(void);   // (Stage Manager engine, SMDesktop.h)
#if DEBUG
static void DMSMDeskDebugFloor(void);     // (debug trigger smfloor, SMDesktop.h)
#endif
#if DEBUG
static void DMSMLimitDebug(void);         // (debug trigger smlimit, SMLimit.h)
#endif
#if DEBUG
static void DMSMHomeDebug(void);          // (debug trigger smhome, SMHome.h)
#endif
static void DMSMCardsSwitcherEnv(long long mode);       // (SMCards.h: a new App Switcher scrolls to its newest card once)
static void DMSMSwipeHookInstall(void);   // (SMGestureHook.h: a swipe along the bottom edge to an app that has a window stays where it is)
MSBD_STAGE_MODULE_SHARED void DMSMDeskSyncFade(void);   // (Stage Manager engine: its windows over the Home Screen, SMDesktop.h)
MSBD_STAGE_MODULE_SHARED BOOL DMSMDeskIsFaded(void);
MSBD_STAGE_MODULE_SHARED void DMSMAfterTVEmpty(NSString *what, id identity, id item, void (^block)(BOOL ended));
MSBD_STAGE_MODULE_SHARED BOOL DMSMTVStageStillShown(id identity, id item);   // (SMAfterHome.h: that window's stage still on screen, the TV's or the iPad's)
__attribute__((noinline)) MSBD_STAGE_MODULE_SHARED void DMSMJoinStageAsked(id ctx, NSArray<NSArray *> *asked);   // (SMDesktop.h: SpringBoard's own transitions with roles set)
MSBD_STAGE_MODULE_SHARED void DMSMRepairRoles(id ctx);   // (SMLimit.h: one window, one role -- a window never in two roles of one layout state)
static BOOL DMSMMoveInSight(NSMutableArray<NSArray *> *wins, NSSet<NSString *> *may);   // (SMDisplayMove.h, below)

// ==== SECTION: SMDesktop.h ====
// SMDesktop.h -- the Stage Manager engine on the Home Screen, like our other engines (4 Oct 2026, branch sm-desktop). Included by StatusBar.x after
// DMSMHookConstrain16 (every DMSM helper it uses is defined above that point; the few StatusBar.x calls into it are declared before their use).
//  A. The Home Screen behind the windows. With a stage on screen Stage Manager's floor modifier -[SBFullScreenContinuousExposeSwitcherModifier]
//     answers (16.7.7, disassembled): isHomeScreenContentRequired NO, homeScreenAlpha 0, homeScreenDimmingAlpha (from the stage area),
//     homeScreenBackdropBlurType 3, switcherHitTestsAsOpaque YES. -[SBFluidSwitcherViewController _updateStyleWithCompletion:] applies them: the
//     switcher's Home Screen content reason ends, and once the to-app transaction's own reason has ended too SBUIController tears the Home Screen's
//     icon lists down (-tearDownIconListAndBar: our desktop icons and the widgets go with them) -- only the wallpaper the switcher requires is left;
//     the switcher's content view stops passing touches through (-_updateContentViewPassesTouchesThrough), so every touch outside the windows
//     is swallowed. The Home Screen's own floor (_SBHomeScreenFloorSwitcherModifier) answers alpha 1, dimming 0, blur type 1. Our engine, like
//     Aerial / Zetsu / MilkyWay4 (windows over the visible Home Screen): while it runs and the floor's stage is on the iPad's display without a
//     full-screen window, the floor answers as the Home Screen's does -- content required (the switcher's own reason, restored with its own
//     options: no teardown), alpha 1, no dimming, blur type 1, and touches outside the windows go through to the Home Screen and the Dock. A stage
//     with a full-screen window keeps Apple's answers (the Home Screen is covered: torn down as Apple does). Optional rows (kSMDeskRows): a row
//     missing or of another signature leaves the feature off (logged once) and the engine runs as before; nothing else depends on them.
//     With the Home Screen there, the rest is Aerial's: a touch outside the windows makes the windowed apps give up their typing; the App Library
//     and a Home Screen icon menu (both drawn in the Home Screen's window, under the windows) fade the windows away until they close.
//  B. One desktop for SpringBoard's own transitions (SMDeskJoin.h has the rule, Mac test tools/test-smdeskjoin.sh).
#include "SMDeskJoin.h"
#include "SMDisplayMove.h"   // (a window that moves between two displays: which windows such a request may name -- Mac test tools/test-smdisplaymove.sh)
#include "SMLaunchAlone.h"   // (an icon launch from the Home Screen that SpringBoard builds as the app's whole last stage opens alone -- Mac test tools/test-smlaunchalone.sh)

// ---- A. the Home Screen behind the windows: the optional rows ------------------------------------------------------------------------------------
// One row per method the feature replaces: the signature our replacement is written for (a method of another signature is never replaced).
typedef struct { const char *cls; const char *sel; NSString *(*sig)(void); } DMSMDeskRow;
static const DMSMDeskRow kSMDeskRows[] = {
    {"SBFullScreenContinuousExposeSwitcherModifier", "isHomeScreenContentRequired", DMSMSigBool},
    {"SBFullScreenContinuousExposeSwitcherModifier", "homeScreenAlpha", DMSMSigDouble},
    {"SBFullScreenContinuousExposeSwitcherModifier", "homeScreenDimmingAlpha", DMSMSigDouble},
    {"SBFullScreenContinuousExposeSwitcherModifier", "homeScreenBackdropBlurType", DMSMSigTime},
    {"SBFullScreenContinuousExposeSwitcherModifier", "switcherHitTestsAsOpaque", DMSMSigBool},
};
static NSString *gSMDeskOff;   // (nil: the Home Screen shows behind the windows; else why not -- the log and the diagnostics say it)
static BOOL gSMDeskHooked = NO;
static Ivar gSMDeskStageIvar;  // (-[SBFullScreenContinuousExposeSwitcherModifier _fullScreenAppLayout]: the floor's stage, an object)
// The floor's stage shows the Home Screen behind its windows: our engine runs, the stage is on the iPad's own display, it has windows, none of
// them full screen. debug /tmp/msb-sm-nohome: Apple's answers (to compare).
static BOOL DMSMDeskHomeBehind(id floor) {
    static int depth = 0;   // (nothing below asks the switcher again; kept as a guard)
    if (depth || !gSMDeskHooked || gSMDeskOff || !DMSMFree() || !gSMDeskStageIvar) return NO;
#if DEBUG
    if (DMTestFlag("/tmp/msb-sm-nohome")) return NO;
#endif
    depth++;
    BOOL yes = NO;
    @try {
        id stage = object_getIvar(floor, gSMDeskStageIvar);
        NSDictionary *m = DMSMIsStage(stage) && DMSMIsMainIdentity(DMSMStageDisplayIdentity(stage)) ? DMSMStageItemsMap(stage) : nil;
        if (m.count) {
            yes = YES;
            for (id it in m) if (DMSMAttrsFullScreen(m[it])) { yes = NO; break; }   // (a full-screen window covers the Home Screen)
        }
    } @catch (NSException *e) { yes = NO; }
    depth--;
    return yes;
}
static BOOL (*o_SMDeskContent)(id, SEL), (*o_SMDeskOpaque)(id, SEL);
static double (*o_SMDeskAlpha)(id, SEL), (*o_SMDeskDim)(id, SEL);
static long long (*o_SMDeskBlur)(id, SEL);
static BOOL gSMDeskLastLogged = NO, gSMDeskLastValid = NO;
static void DMSMDeskNote(BOOL behind) {   // (one log line per change, not per query)
    if (gSMDeskLastValid && gSMDeskLastLogged == behind) return;
    gSMDeskLastValid = YES; gSMDeskLastLogged = behind;
    if (behind) DM_FEATURE_MARK("sm-home-behind-windows");
    DMLog([NSString stringWithFormat:@"[smdesk] stage on screen: %@", behind ? @"the Home Screen shows behind its windows (content kept, touches outside the windows go to the Home Screen)" : @"Apple's own floor (no stage of windows on the iPad, or a full-screen window covers it)"]);
}
// The Home Screen's and the wallpaper's scale: the stage floor does not answer these itself, so its chain gave the in-app values (iPad 2: Home
// Screen 0.9, wallpaper 1.1 -- the Home Screen pushed back as behind a full-screen app, even with Reduce Motion): behind the windows it showed
// shrunk toward the middle, its top icon rows under the windows. With the Home Screen behind the windows: 1.0 / 1.0, as on the Home Screen
// itself; otherwise the chain's own answer (the floor's superclass: SpringBoard's query forwarding, as Apple's own modifiers call super). Given to
// the floor class as its own methods before it is first used (or, where it has them already, its own replaced).
static Class gSMDeskSuper;
static double (*o_SMDeskScale)(id, SEL), (*o_SMDeskWallScale)(id, SEL);
static double DMSMDeskChainDouble(id self, SEL _cmd, double (*orig)(id, SEL)) {
    if (orig) return orig(self, _cmd);
    struct objc_super s = { self, gSMDeskSuper };
    return ((double (*)(struct objc_super *, SEL))objc_msgSendSuper)(&s, _cmd);
}
static double DMSMDeskScale(id self, SEL _cmd) { return DMSMDeskHomeBehind(self) ? 1.0 : DMSMDeskChainDouble(self, _cmd, o_SMDeskScale); }
static double DMSMDeskWallScale(id self, SEL _cmd) { return DMSMDeskHomeBehind(self) ? 1.0 : DMSMDeskChainDouble(self, _cmd, o_SMDeskWallScale); }
static BOOL DMSMDeskContent(id self, SEL _cmd) { BOOL b = DMSMDeskHomeBehind(self); DMSMDeskNote(b); return b ? YES : o_SMDeskContent(self, _cmd); }
static double DMSMDeskAlpha(id self, SEL _cmd) { return DMSMDeskHomeBehind(self) ? 1.0 : o_SMDeskAlpha(self, _cmd); }
static double DMSMDeskDim(id self, SEL _cmd) { return DMSMDeskHomeBehind(self) ? 0.0 : o_SMDeskDim(self, _cmd); }
static long long DMSMDeskBlur(id self, SEL _cmd) { return DMSMDeskHomeBehind(self) ? 1 : o_SMDeskBlur(self, _cmd); }   // (1: the Home Screen's own)
static BOOL DMSMDeskOpaque(id self, SEL _cmd) { return DMSMDeskHomeBehind(self) ? NO : o_SMDeskOpaque(self, _cmd); }
// Checks the rows and the ivar, then replaces the five answers (all or none). Called once from the start-up self-check, after the engine's hooks.
MSBD_STAGE_MODULE_SHARED void DMSMDeskInstall(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class c = objc_getClass("SBFullScreenContinuousExposeSwitcherModifier");
    NSMutableArray<NSString *> *bad = [NSMutableArray array];
    for (size_t i = 0; i < sizeof(kSMDeskRows) / sizeof(kSMDeskRows[0]); i++) {
        Class rc = objc_getClass(kSMDeskRows[i].cls);
        Method m = rc ? class_getInstanceMethod(rc, sel_registerName(kSMDeskRows[i].sel)) : NULL;
        NSString *have = m ? DMSMSigOfMethod(m) : nil, *want = kSMDeskRows[i].sig();
        if (!m) [bad addObject:[NSString stringWithFormat:@"-[%s %s] missing", kSMDeskRows[i].cls, kSMDeskRows[i].sel]];
        else if (![have isEqualToString:want]) [bad addObject:[NSString stringWithFormat:@"-[%s %s] is %@, we use %@", kSMDeskRows[i].cls, kSMDeskRows[i].sel, have, want]];
    }
    Ivar iv = c ? class_getInstanceVariable(c, "_fullScreenAppLayout") : NULL;
    const char *t = iv ? ivar_getTypeEncoding(iv) : NULL;
    if (!t || t[0] != '@') [bad addObject:@"ivar SBFullScreenContinuousExposeSwitcherModifier._fullScreenAppLayout missing or not an object"];
    // (the two scale queries: their signature as the Home Screen's own floor implements them; the stage floor gets them as its own methods)
    for (NSString *q in @[@"homeScreenScale", @"wallpaperScale"]) {
        Method hm = class_getInstanceMethod(objc_getClass("_SBHomeScreenFloorSwitcherModifier"), NSSelectorFromString(q));
        if (!hm || ![DMSMSigOfMethod(hm) isEqualToString:DMSMSigDouble()]) [bad addObject:[NSString stringWithFormat:@"-[_SBHomeScreenFloorSwitcherModifier %@] missing or another signature", q]];
    }
    if (c && !class_getSuperclass(c)) [bad addObject:@"SBFullScreenContinuousExposeSwitcherModifier has no superclass"];
#if DEBUG
    if (DMTestFlag("/tmp/msb-sm-simulate-deskrow")) [bad addObject:@"-[SBFullScreenContinuousExposeSwitcherModifier homeScreenAlpha] missing (simulated, debug)"];
#endif
    if (bad.count) {
        gSMDeskOff = [NSString stringWithFormat:@"not on this iPadOS (%@)", [bad componentsJoinedByString:@"; "]];
        // (an optional feature: logged, not a refusal of the engine's -- the verdict's lists are for the rows the engine itself needs)
        DMLog([NSString stringWithFormat:@"[smdesk] the Home Screen stays hidden behind Stage Manager's windows here (Apple's way): %@", gSMDeskOff]);
        return;
    }
    gSMDeskStageIvar = iv;
    MSHookMessageEx(c, sel_registerName("isHomeScreenContentRequired"), (IMP)DMSMDeskContent, (IMP *)&o_SMDeskContent);
    MSHookMessageEx(c, sel_registerName("homeScreenAlpha"), (IMP)DMSMDeskAlpha, (IMP *)&o_SMDeskAlpha);
    MSHookMessageEx(c, sel_registerName("homeScreenDimmingAlpha"), (IMP)DMSMDeskDim, (IMP *)&o_SMDeskDim);
    MSHookMessageEx(c, sel_registerName("homeScreenBackdropBlurType"), (IMP)DMSMDeskBlur, (IMP *)&o_SMDeskBlur);
    MSHookMessageEx(c, sel_registerName("switcherHitTestsAsOpaque"), (IMP)DMSMDeskOpaque, (IMP *)&o_SMDeskOpaque);
    gSMDeskSuper = class_getSuperclass(c);
    BOOL scalesOK = YES;
    for (int i = 0; i < 2; i++) {
        SEL q = sel_registerName(i == 0 ? "homeScreenScale" : "wallpaperScale");
        IMP mine = i == 0 ? (IMP)DMSMDeskScale : (IMP)DMSMDeskWallScale;
        double (**orig)(id, SEL) = i == 0 ? &o_SMDeskScale : &o_SMDeskWallScale;
        BOOL own = NO;   // (the class's own method -- not one it inherits)
        unsigned int n = 0; Method *list = class_copyMethodList(c, &n);
        for (unsigned int k = 0; k < n; k++) if (method_getName(list[k]) == q) own = YES;
        free(list);
        if (own) MSHookMessageEx(c, q, mine, (IMP *)orig);
        else if (!class_addMethod(c, q, mine, "d16@0:8")) scalesOK = NO;
        Method now = class_getInstanceMethod(c, q);
        if (!now || method_getImplementation(now) != mine) scalesOK = NO;
    }
    if (!scalesOK) { gSMDeskOff = @"the scale answers could not be given to the stage floor"; DMLog(@"[smdesk] the Home Screen behind the windows is off: the stage floor's scale answers could not be set"); return; }
    // (all five replaced -- or none counts: a half-replaced floor would show the Home Screen without its touches, or the other way round; until
    //  gSMDeskHooked every replacement answers Apple's own)
    BOOL all = o_SMDeskContent && o_SMDeskAlpha && o_SMDeskDim && o_SMDeskBlur && o_SMDeskOpaque;
    IMP mine[] = {(IMP)DMSMDeskContent, (IMP)DMSMDeskAlpha, (IMP)DMSMDeskDim, (IMP)DMSMDeskBlur, (IMP)DMSMDeskOpaque};
    for (size_t i = 0; all && i < sizeof(kSMDeskRows) / sizeof(kSMDeskRows[0]); i++) {
        Method now = class_getInstanceMethod(c, sel_registerName(kSMDeskRows[i].sel));
        if (!now || method_getImplementation(now) != mine[i]) all = NO;
    }
    if (!all) { gSMDeskOff = @"the hooks did not all go in"; DMLog(@"[smdesk] the Home Screen behind the windows is off: not every answer could be replaced"); return; }
    gSMDeskHooked = YES;
    DMLog(@"[smdesk] the Home Screen shows behind Stage Manager's windows (7 floor answers: 5 replaced, 2 given; iPad's display only)");
}

static UIWindow *DMSMDeskSwitcherWindow(void);
// The engine switched on or off without a respring (Settings > Window Engine and back, Windowing off and on): the floor's answers above change at
// once, but SpringBoard asks for them again only at its next style update (-[SBFluidSwitcherViewController _updateStyleWithCompletion:], run with
// a window's activation). Switched away and back within a few seconds, the Home Screen stayed torn down behind the windows until a window was next
// brought forward (1.3.5 round 2 R3-L2). The watcher notices the change (DMSMDeskWatchEngine) and asks the iPad's switcher for that update once.
static void DMSMDeskRestyle(NSString *why) {
    @try {
        id coord = DMSMCoordinator();
        id scene = MSBDMainWindowScene();
        SEL forScene = NSSelectorFromString(@"switcherControllerForWindowScene:");
        id sc = scene && [coord respondsToSelector:forScene] && DMSMSigOK(coord, forScene, DMSMSigObjObj(), "switcherControllerForWindowScene:") ? ((id (*)(id, SEL, id))objc_msgSend)(coord, forScene, scene) : nil;
        id content = DMCall(sc, @"contentViewController");
        SEL up = NSSelectorFromString(@"_updateStyleWithCompletion:");
        Class fluid = objc_getClass("SBFluidSwitcherViewController");
        if (!content || !fluid || ![content isKindOfClass:fluid] || ![content respondsToSelector:up] || !DMSMSigOK(content, up, DMSMSigVoidObj(), "_updateStyleWithCompletion:")) {
            DMLog([NSString stringWithFormat:@"[smdesk] %@: the switcher's style is left for its next update (its switcher was not found as expected)", why]);
            return;
        }
        ((void (*)(id, SEL, id))objc_msgSend)(content, up, nil);
        DM_FEATURE_MARK("sm-desk-restyle");
        DMLog([NSString stringWithFormat:@"[smdesk] %@: the switcher's style updated now (the Home Screen %@ behind the windows)", why, DMSMFree() ? @"shown" : @"Apple's way"]);
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[smdesk] updating the switcher's style failed: %@", e.reason]); }
}
MSBD_STAGE_MODULE_SHARED void DMSMDeskWatchEngine(void) {   // (every watcher tick: cheap -- one comparison unless the engine changed)
    static int last = -1;
    int now = DMSMFree() ? 1 : 0;
    if (now == last) return;
    BOOL first = last < 0;
    last = now;
    if (first || !gSMDeskHooked || gSMDeskOff) return;   // (at start the switcher asks for itself; without the feature nothing of ours changed)
    dispatch_async(dispatch_get_main_queue(), ^{ DMSMDeskRestyle(now ? @"the Stage Manager engine is back" : @"the Stage Manager engine stopped"); });
}
#if DEBUG
// debug trigger smfloor: what the iPad's switcher answers and does right now -- its root modifier's Home Screen answers (the ones the floor gives
// with a stage on screen), SBUIController's Home Screen content reasons and whether its icon lists are torn down, the content view's pass-through,
// the switcher window's alpha. Read-only; ivars read only where they exist with the expected type.
static id DMSMDeskIvarObj(id o, const char *name) {
    Ivar iv = o ? class_getInstanceVariable(object_getClass(o), name) : NULL;
    const char *t = iv ? ivar_getTypeEncoding(iv) : NULL;
    return (t && t[0] == '@') ? object_getIvar(o, iv) : nil;
}
static void DMSMDeskDebugFloor(void) {
    @try {
        id coord = DMSMCoordinator();
        id scene = MSBDMainWindowScene();
        SEL forScene = NSSelectorFromString(@"switcherControllerForWindowScene:");
        id sc = scene && [coord respondsToSelector:forScene] ? ((id (*)(id, SEL, id))objc_msgSend)(coord, forScene, scene) : DMCall(coord, @"_activeDisplaySwitcherController");
        id content = DMCall(sc, @"contentViewController");
        id root = [content respondsToSelector:NSSelectorFromString(@"rootModifier")] ? DMCall(content, @"rootModifier") : nil;
        NSMutableString *o = [NSMutableString stringWithFormat:@"[smfloor] switcher %@ root %@", NSStringFromClass([content class]), NSStringFromClass([root class])];
        if (root) {
            BOOL req = ((BOOL (*)(id, SEL))objc_msgSend)(root, NSSelectorFromString(@"isHomeScreenContentRequired"));
            double alpha = ((double (*)(id, SEL))objc_msgSend)(root, NSSelectorFromString(@"homeScreenAlpha"));
            double dim = ((double (*)(id, SEL))objc_msgSend)(root, NSSelectorFromString(@"homeScreenDimmingAlpha"));
            long long blur = ((long long (*)(id, SEL))objc_msgSend)(root, NSSelectorFromString(@"homeScreenBackdropBlurType"));
            BOOL opaque = ((BOOL (*)(id, SEL))objc_msgSend)(root, NSSelectorFromString(@"switcherHitTestsAsOpaque"));
            BOOL wall = ((BOOL (*)(id, SEL))objc_msgSend)(root, NSSelectorFromString(@"isWallpaperRequiredForSwitcher"));
            double hsScale = ((double (*)(id, SEL))objc_msgSend)(root, NSSelectorFromString(@"homeScreenScale"));
            double wpScale = ((double (*)(id, SEL))objc_msgSend)(root, NSSelectorFromString(@"wallpaperScale"));
            [o appendFormat:@"; answers: content required %d, alpha %.2f, scale %.3f, wallpaper scale %.3f, dimming %.2f, blur type %lld, hit-tests opaque %d, wallpaper required %d", req, alpha, hsScale, wpScale, dim, blur, opaque, wall];
        }
        id cv = DMSMDeskIvarObj(content, "_contentView");
        if ([cv respondsToSelector:NSSelectorFromString(@"passesTouchesThrough")]) [o appendFormat:@"; content view passes touches %d", ((BOOL (*)(id, SEL))objc_msgSend)(cv, NSSelectorFromString(@"passesTouchesThrough"))];
        id ui = DMCall(objc_getClass("SBUIController"), @"sharedInstance");
        id reasons = DMSMDeskIvarObj(ui, "_contentRequiringReasons");
        BOOL torn = [ui respondsToSelector:NSSelectorFromString(@"isIconListViewTornDown")] && ((BOOL (*)(id, SEL))objc_msgSend)(ui, NSSelectorFromString(@"isIconListViewTornDown"));
        [o appendFormat:@"; SBUIController content reasons %@ (icon lists torn down %d)", [reasons isKindOfClass:[NSSet class]] ? [[(NSSet *)reasons allObjects] componentsJoinedByString:@","] : @"?", torn];
        UIWindow *w = DMSMDeskSwitcherWindow();
        // (the front app as SpringBoard reports it: what Fit to Window's "a stage is shown" test reads -- 1.3.3's DMSMFitTick guard)
        [o appendFormat:@"; switcher window alpha %.2f hidden %d; front app %@; windows on screen %lu; feature %@", w.alpha, w.hidden, [DMFrontApp() bundleIdentifier] ?: @"none (Home Screen)",
            (unsigned long)DMSMWindowBundles().count, gSMDeskHooked && !gSMDeskOff ? @"on" : (gSMDeskOff ?: @"not installed")];
        DMLog(o);
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[smfloor] failed: %@", e.reason]); }
}
#endif
// ---- A. Aerial's behaviour on the Home Screen behind the windows ---------------------------------------------------------------------------------
// The switcher window on the iPad's screen (where the window cards are).
static UIWindow *DMSMDeskSwitcherWindow(void) {
    for (UIWindow *w in DMAllWindows()) if ((w.screen ?: [UIScreen mainScreen]) == [UIScreen mainScreen] && [NSStringFromClass([w class]) isEqualToString:@"SBMainSwitcherWindow"]) return w;
    return nil;
}
// A touch outside the windows (on the Home Screen or the Dock): the windowed apps give up their typing, as with Aerial (DMOutsideTouch) -- like
// clicking a Mac's desktop. The keyboard is the app's: it is told to resign through MacAppBridge (one notification per app, by bundle id hash).
static void DMSMDeskOutsideTouch(void) {
    NSArray<NSString *> *bundles = DMSMWindowBundles();
    if (!bundles.count) return;
    for (NSString *b in bundles) DMBridgeSend(b, MSBDABChanResign, 0, nil, nil, nil);   // (scene action on the client scene: AppBridgeRoute.h)
    DMLog([NSString stringWithFormat:@"[smdesk] a touch outside the windows: %lu windowed app(s) told to put their keyboard away (hardware keyboard %d)", (unsigned long)bundles.count, DMHardwareKeyboardAttached()]);
}
// The App Library or a Home Screen icon menu: both live in the Home Screen's window, under the windows -- the windows fade away while one shows
// and come back when it closes (Aerial's DMSyncWindowFade; folders open under the windows on every engine). Only the alpha of the switcher window
// is ours (SpringBoard shows and hides that window with -setHidden:, never its alpha); given back to exactly what it was. That window also draws
// the App Switcher: never faded while it shows, and given back the moment it appears (the switcher's appearance calls DMZetsuSwitcherCheck).
static BOOL gSMDeskFaded = NO;
MSBD_STAGE_MODULE_SHARED BOOL DMSMDeskIsFaded(void) { return gSMDeskFaded; }   // (StatusBar.x routes to DMSMDeskSyncFade while this is on, so a fade never outlives the engine)
static __weak UIWindow *gSMDeskFadedWindow;
static CGFloat gSMDeskAlphaWas = 1.0;
MSBD_STAGE_MODULE_SHARED void DMSMDeskSyncFade(void) {
    BOOL folder = DMHomeFolderShowing();   // (a Home Screen folder the user is looking at: 1.7.9, as in DMSyncWindowFade)
    BOOL want = gSMDeskHooked && !gSMDeskOff && DMSMEngine() && (DMLibraryVisible() || gHomeMenuOpen || folder) && !DMSwitcherVisible() && DMSMWindowBundles().count > 0;
    if (want == gSMDeskFaded) return;
    UIWindow *w = want ? DMSMDeskSwitcherWindow() : gSMDeskFadedWindow;
    gSMDeskFaded = want;
    if (!w) return;
    if (want) { gSMDeskFadedWindow = w; gSMDeskAlphaWas = w.alpha > 0.01 ? w.alpha : 1.0; }
    CGFloat to = want ? 0.0 : gSMDeskAlphaWas;
    BOOL forSwitcher = !want && DMSwitcherVisible();   // (the App Switcher needs its window now: at once, no fade)
    static NSString *fadedFor = @"App Library";   // (for the log: a closing icon menu was called "App Library" -- the menu flag is already down by then)
    if (want) fadedFor = gHomeMenuOpen ? @"Home Screen icon menu" : (folder ? @"Home Screen folder" : @"App Library");
    DMLog([NSString stringWithFormat:@"[smdesk] %@ %@: windows %@", forSwitcher ? @"App Switcher" : fadedFor,
        want ? @"is showing" : (forSwitcher ? @"is coming" : @"is gone"), want ? @"fade away" : @"come back"]);
    if (forSwitcher) { [w.layer removeAnimationForKey:@"opacity"]; w.alpha = to; }   // (only our own fade's animation)
    else {   // (with the App Library's own transition: about its length, StatusBar.x DMLibraryTransitionFade)
        double len = want ? (gLibraryFadeOut > 0 ? gLibraryFadeOut : 0.16) : (gLibraryFadeIn > 0 ? gLibraryFadeIn : 0.22);
        [UIView animateWithDuration:len delay:0 options:(gLibraryFadeIn > 0 ? UIViewAnimationOptionCurveEaseOut : UIViewAnimationOptionCurveEaseInOut) | UIViewAnimationOptionBeginFromCurrentState
                         animations:^{ w.alpha = to; } completion:nil];
    }
    if (!want) gSMDeskFadedWindow = nil;
}

// ---- B. one desktop for the transitions SpringBoard builds itself -----------------------------------------------------------------------------------
// (our own plans mark the context they are written into, and our requests carry an "MSBD..." label: DMSMCtxIsOurs, SMEngineAPI.h -- the join
//  in DMSMJoinDesktop leaves those alone before it gets here)
// Whether that window lives on another desktop than the one on screen: MacSwitcherSM.h's records answer it, per window (SMWindowKey.h: two windows
// of one app can be on two desktops) -- a window recorded on another desktop means SpringBoard's stage request IS that desktop's switch, which the
// Mac Switcher follows; it must not be folded into the desktop on screen. (One desktop, or the Mac Switcher off: never.)
static BOOL DMSMDeskOnOtherDesktop(NSString *key) { return DMMSWForMain() && DMMSWSMElsewhere(key); }   // (the iPad's desktops, 1.8.7: MacSwitcher.h DMMSWForMain)   // (MacSwitcherSM.h: recorded on another desktop)
// A BOOL answer of a workspace entity (-isEmptyWorkspaceEntity, -isHomeScreenEntity...), typed and checked: never through DMCall, which takes the
// result for an object -- YES (0x1) was retained as one and crashed SpringBoard in its start-up transition to the Home Screen, whose roles hold
// empty entities (iPad 2, 4 Oct, 1.3.2-11+debug: EXC_BAD_ACCESS at 0x1 in objc_retain from DMCall, DMSMJoinStageAsked).
static BOOL DMSMEntityFlag(id e, NSString *name) {
    SEL s = NSSelectorFromString(name);
    return e && [e respondsToSelector:s] && DMSMSigOK(e, s, DMSMSigBool(), name.UTF8String) && ((BOOL (*)(id, SEL))objc_msgSend)(e, s);
}
static long long DMSMCtxLong(id ctx, NSString *name, long long dflt) {
    SEL s = NSSelectorFromString(name);
    if (![ctx respondsToSelector:s] || !DMSMSigOK(ctx, s, DMSMSigTime(), name.UTF8String)) return dflt;
    return ((long long (*)(id, SEL))objc_msgSend)(ctx, s);
}
static void DMSMDeskJoinDone(NSArray<NSString *> *fresh, NSArray<NSString *> *leftOut, NSArray<NSDictionary *> *deskW, id desk, BOOL windowed, NSSet<NSString *> *asWindow, BOOL tv, NSString *how);
// asked: @[role, entity] of every role the context has set (roles 1 up to the highest window role -- 1-9 on 16.7.7, SMRoles.h -- read by
// DMSMJoinDesktop). Stage Manager is about to show another stage than
// the desktop (DMSMDeskJoinPlan decides): instead the desktop's windows and the new ones, the new ones in front -- as a launch joins it. The plan
// is built and checked first; then SpringBoard's roles are unset (the context becomes a plain activation, whose unset roles Stage Manager keeps "as
// they were" -- emptying them instead drops a window the plan moves to another role, 1.4 finding) and the plan is written. A write that fails
// puts SpringBoard's own roles back.
// The App Switcher's card of one window of a desktop, tapped (1.7.1 item 6: with the engine every window has a card of its own, SMCards.h):
// SpringBoard asks for that window alone, which took the desktop's other windows off the screen (iPad 2, sm02). A desktop is asked for instead,
// every window in its place and that one in front -- as a click on it (SMDeskJoin.h DMSMDeskCardPlan): the desktop on screen when the window is
// one of its windows (DMSMJoinWindowCard), its own desktop when it is on another Mac Switcher desktop and Go to the App's Desktop is on
// (DMSMJoinWindowCardGo; with the switch off it comes here, MacSwitcherSM.h DMMSWSMAskedBringHere). Only for the tap SMCards.h noted (its window,
// the card's label, nothing else in the context). YES: written (SpringBoard's roles unset, the plan written, every other role emptied).
static NSString *DMSMCardsTappedKey(void);
static void DMSMCardsTapDone(void);
static NSString *DMSMCardTapOf(NSArray<NSDictionary *> *askedW, id label) {   // (the window of a tapped card this transition is, else nil)
    NSString *tapped = DMSMCardsTappedKey();
    if (!tapped || askedW.count != 1 || ![askedW.firstObject[@"w"] isEqual:tapped] || !DMSMIsCardDismissLabel(label)) return nil;   // (SMDeskJoin.h: 18's has the display after it)
    return tapped;
}
// wins: the desktop's windows, @[stage, item, attributes, key] each (DMMSWSMDeskWindows' shape); what: which desktop, for the log.
static BOOL DMSMCardWriteDesk(id ctx, NSArray<NSArray *> *asked, NSArray<NSDictionary *> *askedW, NSArray<NSArray *> *wins, id identity, NSString *tapped, NSString *what) {
    // (a stage a switcher gesture still holds: writing the desktop here makes a new stage sharing its windows, and SpringBoard drops the held one while it is looked
    //  up -- GitHub #12. Left to the desktop's join rule, which leaves SpringBoard's switch as built and joins right after the gesture)
    if (DMSMGestureCtx(ctx)) { DMLog([NSString stringWithFormat:@"[smcards] %@'s card: a switcher gesture still holds its stage -- left to the desktop's join rule", DMSMKeyText(tapped)]); return NO; }
    NSMutableArray<NSDictionary *> *deskW = [NSMutableArray array];
    NSMutableDictionary<NSString *, NSArray *> *deskItem = [NSMutableDictionary dictionary];
    long long newest = 0;
    for (NSArray *w in wins) {
        NSString *b = DMSMItemBundle(w[1]), *k = w[3];
        long long r = 0, t = 0;
        if (!b.length || !k.length || !DMSMStageRoleOfItem(w[0], w[1], &r) || !DMSMAttrLastInteractionTime(w[2], &t)) return NO;   // (unreadable: as built)
        [deskW addObject:@{@"w": k, @"b": b, @"r": @(r), @"t": @(t)}];
        if (!deskItem[k]) deskItem[k] = w;
        if (!deskItem[b] || t > DMSMAttrTimeOr(deskItem[b][2], 0)) deskItem[b] = w;   // (by app: the app's newest)
        newest = MAX(newest, t);
    }
    NSString *why = nil;
    NSArray<NSArray *> *decision = DMSMDeskCardPlan(deskW, askedW, 0, &why);
    if (!decision) { DMLog([NSString stringWithFormat:@"[smcards] %@'s card: %@ left to the desktop's join rule -- %@", DMSMKeyText(tapped), what, why]); return NO; }
    NSMutableArray<NSArray *> *plan = [NSMutableArray array];
    id frontEntity = nil;
    for (NSArray *d in decision) {
        NSArray *w = deskItem[d[0]];
        id e = w ? DMSMEntityForStageItem(w[0], w[1]) : nil, a = w[2];
        if ([d[2] boolValue]) { a = DMSMAttrWithLastInteractionTime(a, newest + 1); frontEntity = e; }   // (the newest interaction time: in front)
        if (!e || !a) { DMLog([NSString stringWithFormat:@"[smcards] %@'s card: %@ could not be planned, left as SpringBoard built it", DMSMKeyText(tapped), DMSMKeyText(d[0])]); return NO; }
        [plan addObject:@[e, d[1], a]];
    }
    NSArray<NSArray *> *toWrite = DMSMPlanFitted(identity, plan);
    NSString *bad = nil;
    if (!DMSMPlanValid(toWrite, nil, &bad)) { DMSMAPIFail(@"a window's App Switcher card (its desktop with it in front)", [NSString stringWithFormat:@"plan refused, left as SpringBoard built it (%@)", bad]); return NO; }
    if (!DMSMCtxCanWrite(ctx)) return NO;
    SEL setE = NSSelectorFromString(@"setEntity:forLayoutRole:");
    void (^putBack)(void) = ^{ for (NSArray *a in asked) @try { ((void (*)(id, SEL, id, long long))objc_msgSend)(ctx, setE, a[1], [a[0] longLongValue]); } @catch (id y) {} };
    @try { for (NSArray *a in asked) ((void (*)(id, SEL, id, long long))objc_msgSend)(ctx, setE, nil, [a[0] longLongValue]); }
    @catch (NSException *x) { putBack(); DMSMAPIFail(@"a window's App Switcher card: unsetting SpringBoard's roles", [NSString stringWithFormat:@"%@: its roles put back", x.reason ?: @"exception"]); return NO; }
    if (!DMSMWritePlan(ctx, toWrite, frontEntity)) { putBack(); DMLog([NSString stringWithFormat:@"[smcards] %@'s card: writing %@ failed, SpringBoard's roles put back", DMSMKeyText(tapped), what]); return NO; }
    DMSMCtxClearOtherRoles(ctx, toWrite);   // (that desktop's whole stage: nothing else comes with it)
    DMSMCardsTapDone();
    DM_FEATURE_MARK("sm-switcher-card-window-front");
    DMLog([NSString stringWithFormat:@"[smcards] %@'s card: %@ instead of that window alone -- %@", DMSMKeyText(tapped), what, why]);
    return YES;
}
// -[SpringBoard launchApplicationWithIdentifier:suspended:] -- the call other tweaks' launchers make (GitHub #10: InstaLauncher 2) -- asks for the
// app alone: an entity of it in role 1, nothing else in the context, no activating window (16.3.1 read; 17.5.1 the same). For an app whose window is
// on the desktop that is the window's activation, and SpringBoard left it where it was in the order: behind a window covering it (17.5.1). It comes
// to the front, as a launch with an activating window does (StatusBar.x DMSMJoinBringsForward): the desktop's whole stage, every window in its place
// and this one in front (SMDeskJoin.h DMSMDeskCardPlan, as a card's tap), frontmost and activating. Only a plain one: one window of the desktop asked
// for, no flags, not a switcher gesture's or the App Switcher's; a window in front already is left as SpringBoard built it.
static BOOL DMSMJoinActivatesWindow(id ctx, NSArray<NSArray *> *asked, NSArray<NSDictionary *> *askedW, NSArray<NSArray *> *wins, int flags, id label, id identity) {
    if (flags || asked.count != 1 || askedW.count != 1 || DMSMGestureCtx(ctx) || DMTestFlag("/tmp/msb-sm-launch-asbuilt")) return NO;
    if ([label isKindOfClass:[NSString class]] && ([label hasSuffix:@"FluidSwitcherGestureAction"] || DMSMIsCardDismissLabel(label))) return NO;
    SEL actS = NSSelectorFromString(@"activatingEntity");
    if ([ctx respondsToSelector:actS] && DMSMSigOK(ctx, actS, DMSMSigObj(), "activatingEntity") && ((id (*)(id, SEL))objc_msgSend)(ctx, actS)) return NO;   // (SpringBoard's own launch shape: the launch join's)
    NSString *k = askedW.firstObject[@"w"];
    id askedE = asked.firstObject[1];
    NSMutableArray<NSDictionary *> *deskW = [NSMutableArray array];
    NSMutableDictionary<NSString *, NSArray *> *deskItem = [NSMutableDictionary dictionary];
    long long times[64]; int n = 0, at = -1;
    for (NSArray *w in wins) {
        NSString *b = DMSMItemBundle(w[1]), *wk = w[3];
        long long r = 0, t = 0;
        if (!b.length || !wk.length || !DMSMStageRoleOfItem(w[0], w[1], &r) || !DMSMAttrLastInteractionTime(w[2], &t) || n >= 64) return NO;   // (unreadable: as built)
        [deskW addObject:@{@"w": wk, @"b": b, @"r": @(r), @"t": @(t)}];
        if (!deskItem[wk]) deskItem[wk] = w;
        if (!deskItem[b] || t > DMSMAttrTimeOr(deskItem[b][2], 0)) deskItem[b] = w;   // (by app: the app's newest)
        if (at < 0 && (DMSMKeyCovers(k, wk) || DMSMKeyCovers(wk, k))) at = n;
        times[n++] = t;
    }
    if (at < 0) return NO;   // (not a window of the desktop: it joins it the usual way)
    long long newest = 0; for (int i = 0; i < n; i++) newest = MAX(newest, times[i]);
    if (MSBDSMNewestAlone(times, n, at)) { DMLog([NSString stringWithFormat:@"[smjoin] %@ asked for alone: in front already -- left as SpringBoard built it", DMSMKeyText(k)]); return NO; }
    NSString *why = nil;
    NSArray<NSArray *> *decision = DMSMDeskCardPlan(deskW, askedW, 0, &why);
    if (!decision) return NO;
    NSMutableArray<NSArray *> *plan = [NSMutableArray array];
    id frontEntity = nil;
    for (NSArray *d in decision) {
        NSArray *w = deskItem[d[0]];
        BOOL front = [d[2] boolValue];
        id e = front && DMSMIsEntity(askedE) ? askedE : (w ? DMSMEntityForStageItem(w[0], w[1]) : nil), a = w[2];   // (the window asked for: SpringBoard's own entity of it)
        if (front) { a = DMSMAttrWithLastInteractionTime(a, newest + 1); frontEntity = e; }
        if (!e || !a) return NO;
        [plan addObject:@[e, d[1], a]];
    }
    NSArray<NSArray *> *toWrite = DMSMPlanFitted(identity, plan);
    NSString *bad = nil;
    if (!frontEntity || !DMSMPlanValid(toWrite, nil, &bad)) { DMSMAPIFail(@"a window asked for alone (to the front of its desktop)", [NSString stringWithFormat:@"plan refused, left as SpringBoard built it (%@)", bad ?: @"no window in front"]); return NO; }
    if (!DMSMCtxCanWrite(ctx)) return NO;
    SEL setE = NSSelectorFromString(@"setEntity:forLayoutRole:");
    void (^putBack)(void) = ^{ for (NSArray *a in asked) @try { ((void (*)(id, SEL, id, long long))objc_msgSend)(ctx, setE, a[1], [a[0] longLongValue]); } @catch (id y) {} };
    @try { for (NSArray *a in asked) ((void (*)(id, SEL, id, long long))objc_msgSend)(ctx, setE, nil, [a[0] longLongValue]); }
    @catch (NSException *x) { putBack(); DMSMAPIFail(@"a window asked for alone: unsetting SpringBoard's role", [NSString stringWithFormat:@"%@: put back", x.reason ?: @"exception"]); return NO; }
    if (!DMSMWritePlan(ctx, toWrite, frontEntity)) { putBack(); DMLog([NSString stringWithFormat:@"[smjoin] %@ asked for alone: writing its desktop failed, SpringBoard's role put back", DMSMKeyText(k)]); return NO; }
    DMSMCtxMarkActivating(ctx, frontEntity);   // (as Stage Manager's own bring-to-front names it: the activating window too)
    DMSMCtxClearOtherRoles(ctx, toWrite);   // (the desktop's whole stage: nothing else comes with it)
    DM_FEATURE_MARK("sm-launch-alone-brings-forward");
    DMLog([NSString stringWithFormat:@"[smjoin] %@ asked for alone (%@): the desktop instead, that window in front -- %@", DMSMKeyText(k), [label isKindOfClass:[NSString class]] ? label : @"no label", why]);
    return YES;
}
static BOOL DMSMJoinWindowCard(id ctx, NSArray<NSArray *> *asked, NSArray<NSDictionary *> *askedW, NSArray<NSArray *> *wins, int flags, id label, id identity) {
    NSString *tapped = flags ? nil : DMSMCardTapOf(askedW, label);
    return tapped && DMSMCardWriteDesk(ctx, asked, askedW, wins, identity, tapped, @"the desktop on screen");
}
static BOOL DMSMJoinWindowCardGo(id ctx, NSArray<NSArray *> *asked, NSArray<NSDictionary *> *askedW, int flags, id label, id identity) {
    NSString *tapped = flags == DMSMJoinOtherDesk && gMSWGoToAppDesk ? DMSMCardTapOf(askedW, label) : nil;
    NSNumber *did = tapped ? DMMSWSMRecordOf(tapped) : nil;
    NSArray<NSArray *> *wins = did ? DMMSWSMDeskWindows(did.integerValue) : nil;
    return wins.count && DMSMCardWriteDesk(ctx, asked, askedW, wins, identity, tapped, [NSString stringWithFormat:@"its own desktop (%@: Go to the App's Desktop)", DMMSWDeskName([gMSWDesks indexOfObject:did])]);
}
// 1.7.4 item 1: with Go to the App's Desktop on, a MINIMIZED window of another Mac Switcher desktop that SpringBoard is asked to show -- its App
// Switcher card, Command-Tab -- opens again as a window of that desktop, as a Dock tap opens it (MacSwitcherSM.h DMMSWSMJoin) and as Aerial, Zetsu
// and MilkyWay4 open it: no longer minimized (DMSMJoinMinimizedReopen, before the flags are read: it is then a window of another desktop), and that
// desktop's windows come with it in front (DMSMJoinMinimizedGo; a card tap: DMSMJoinWindowCardGo). It came here. Off: it comes here, as before.
static BOOL DMSMJoinMinimizedReopen(NSString *k) {
    if (!gMSWOn || !gMSWGoToAppDesk || !DMSMEngine() || gMSWSwitching || !k.length || !DMSMIsMinimized(k) || !DMMSWForMain() || !DMMSWMulti()) return NO;
    NSNumber *did = DMMSWSMRecordOf(k);
    if (!did || did.integerValue == DMMSWCurId() || ![gMSWDesks containsObject:did]) return NO;
    DMSMSetMinimized(k, NO);
    DM_FEATURE_MARK("mac-switcher-sm-minimized-go");
    DMLog([NSString stringWithFormat:@"[macswitcher] %@ (minimized on %@) asked for by SpringBoard's own transition: opened again there (Go to the App's Desktop)", DMSMKeyText(k), DMMSWDeskName([gMSWDesks indexOfObject:did])]);
    return YES;
}
static BOOL DMSMJoinMinimizedGo(id ctx, NSArray<NSArray *> *asked, NSArray<NSDictionary *> *askedW, int flags, id identity, NSString *k) {
    NSNumber *did = k && flags == DMSMJoinOtherDesk && askedW.count == 1 ? DMMSWSMRecordOf(k) : nil;
    NSArray<NSArray *> *wins = did ? DMMSWSMDeskWindows(did.integerValue) : nil;   // (alone there: SpringBoard's own transition shows its desktop, below)
    return wins.count > 1 && DMSMCardWriteDesk(ctx, asked, askedW, wins, identity, k, [NSString stringWithFormat:@"its own desktop (%@: minimized there, Go to the App's Desktop)", DMMSWDeskName([gMSWDesks indexOfObject:did])]);
}
// An app opened from its icon at the Home Screen that SpringBoard builds as its whole last stage (roles already set, nothing on screen to keep):
// only that app opens, alone, as a launch from the Home Screen does (SMLaunchAlone.h; DMSMJoinDesktop's "from the Home Screen"). YES when written.
static BOOL DMSMJoinLaunchAlone(id ctx, NSArray<NSArray *> *asked, NSArray<NSDictionary *> *askedW, NSDictionary<NSString *, id> *askedEntity, id label, id identity, NSString *askedText, NSString **aloneKey) {
    NSMutableArray<NSString *> *bs = [NSMutableArray array];
    NSMutableArray<NSNumber *> *rs = [NSMutableArray array];
    for (NSDictionary *w in askedW) { [bs addObject:w[@"b"]]; [rs addObject:w[@"r"]]; }
    NSInteger i = DMSMLaunchAloneIndex([label isKindOfClass:[NSString class]] ? label : nil, YES, bs, rs, DMSMHomeTapLaunching());
    if (i < 0) return NO;
    NSString *k = askedW[(NSUInteger)i][@"w"];
    id e = askedEntity[k];
    id a = e ? DMSMJoinAttributes(k, nil, DMSMOpensAsWindow(k, DMWindowedLaunchOn(), DMSMIsMinimized(k)), 0, nil) : nil;
    if (!e || !a) { DMLog([NSString stringWithFormat:@"[smjoin] an icon launch built as a whole stage (%@): %@ could not be planned alone, left as SpringBoard built it", askedText, DMSMKeyText(k)]); return NO; }
    NSArray<NSArray *> *plan = DMSMPlanFitted(identity, @[@[e, @1, a]]);   // (inside the desktop as it is now, as every launch plan)
    NSString *bad = nil;
    if (!DMSMPlanValid(plan, nil, &bad)) { DMSMAPIFail(@"an icon launch opened alone", [NSString stringWithFormat:@"plan refused, left as SpringBoard built it (%@)", bad]); return NO; }
    SEL setE = NSSelectorFromString(@"setEntity:forLayoutRole:");
    if (!DMSMCtxCanWrite(ctx)) return NO;
    void (^putBack)(void) = ^{ for (NSArray *x in asked) @try { ((void (*)(id, SEL, id, long long))objc_msgSend)(ctx, setE, x[1], [x[0] longLongValue]); } @catch (id y) {} };
    @try { for (NSArray *x in asked) ((void (*)(id, SEL, id, long long))objc_msgSend)(ctx, setE, nil, [x[0] longLongValue]); }
    @catch (NSException *x) { putBack(); DMSMAPIFail(@"an icon launch opened alone: unsetting SpringBoard's roles", [NSString stringWithFormat:@"%@: its roles put back", x.reason ?: @"exception"]); return NO; }
    if (!DMSMWritePlan(ctx, plan, e)) { putBack(); DMLog([NSString stringWithFormat:@"[smjoin] an icon launch built as a whole stage (%@): writing %@ alone failed, SpringBoard's roles put back", askedText, DMSMKeyText(k)]); return NO; }
    DMSMCtxClearOtherRoles(ctx, plan);   // (every other window role emptied: left unset, the stage's other windows would stay)
    DMSMSetMinimized(k, NO);   // (opened again: no longer a minimized window)
    if (aloneKey) *aloneKey = k;
    DM_FEATURE_MARK("sm-launch-from-home-alone");
    DMLog([NSString stringWithFormat:@"[smjoin] an icon launch built as the app's whole last stage (%@): %@ opens alone (nothing on screen to keep)", askedText, DMSMKeyText(k)]);
    return YES;
}
__attribute__((noinline)) MSBD_STAGE_MODULE_SHARED void DMSMJoinStageAsked(id ctx, NSArray<NSArray *> *asked) {   // (noinline: its own range in the release crash map --
    // inlined into DMSMJoinDesktop after the 1.3.8 RC2 edits, test-crashstep's line for it had no symbol on the release build: logic test N-1)
#if DEBUG
    if (DMTestFlag("/tmp/msb-sm-nojoinasked")) { DMLog(@"[smjoin] roles already set: left as SpringBoard built it (debug /tmp/msb-sm-nojoinasked)"); return; }
#endif
    int flags = 0;
    id identity = DMCall(ctx, @"displayIdentity");
    NSSet<NSString *> *moveMay = DMSMMoveMay(ctx, asked);   // (1.9.5.2, SMDisplayMove.h: iPadOS's own Move to iPad / Move to Display; nil for everything else)
    // (1.8.6, tv-parity-audit row 27: a stage SpringBoard asks for on the TV -- Command-Tab, the App Switcher's card -- joins the TV's desktop as the
    //  iPad's do; the Mac Switcher's desktops stay the iPad's. DMSMJoinNotMain only where the TV's desktop can't be read. Review of 1.8.6: so on the
    //  TV none of the Mac Switcher's paths runs, as a TV launch has it (!tv && DMMSWSMJoin): no "another desktop's window" (DMSMJoinOtherDesk, which
    //  alone leads to DMMSWSMAskedBringHere, DMSMJoinWindowCardGo and DMSMJoinMinimizedGo, each writing an iPad desktop's windows into the TV's
    //  transition), no minimized window reopened on its iPad desktop, no new iPad desktop for a full TV desktop (DMMSWSMAskedFull), and nothing
    //  recorded on the iPad's current desktop after the join (DMSMDeskJoinDone): the TV's desktop joins as SpringBoard asked.)
    BOOL tv = !DMSMIsMainIdentity(identity);
    if (tv) DM_FEATURE_MARK("sm-join-asked-tv");
    long long env = DMSMCtxLong(ctx, @"requestedUnlockedEnvironmentMode", 0);
    if (env == 1) flags |= DMSMJoinToHome;
    if (env == 2) flags |= DMSMJoinToSwitcher;
    SEL rem = NSSelectorFromString(@"entitiesWithRemovalContexts");
    id removals = [ctx respondsToSelector:rem] && DMSMSigOK(ctx, rem, DMSMSigObj(), "entitiesWithRemovalContexts") ? ((id (*)(id, SEL))objc_msgSend)(ctx, rem) : nil;
    if ([removals isKindOfClass:[NSArray class]] && [removals count]) flags |= DMSMJoinRemoval;
    SEL expose = NSSelectorFromString(@"requestedAppExposeBundleID");
    if ([ctx respondsToSelector:expose] && DMSMSigOK(ctx, expose, DMSMSigObj(), "requestedAppExposeBundleID") && ((id (*)(id, SEL))objc_msgSend)(ctx, expose)) flags |= DMSMJoinNonApp;
    NSMutableArray<NSDictionary *> *askedW = [NSMutableArray array];
    NSMutableDictionary<NSString *, id> *askedEntity = [NSMutableDictionary dictionary];
    NSMutableArray<NSString *> *seen = [NSMutableArray array];
    NSString *reopenAsk = nil;
    for (NSArray *a in asked) {
        long long r = [a[0] longLongValue]; id e = a[1];
        // (roles 3 and 4 -- the floating app and the centre window -- matter only with an app in them: the App Switcher's card sets 3 to "as it
        //  was" and 4 to empty on every pick, iPad 2 4 Oct: "1 com.apple.weather, 2 empty, 3 SBPreviousWorkspaceEntity, 4 empty, 5 empty, 6 empty")
        if (r == 3 || r == 4) {
            if (DMSMIsEntity(e)) { flags |= DMSMJoinFloatCentre; [seen addObject:[NSString stringWithFormat:@"%lld app", r]]; }
            else [seen addObject:[NSString stringWithFormat:@"%lld %@", r, DMSMEntityFlag(e, @"isEmptyWorkspaceEntity") ? @"empty" : NSStringFromClass([e class])]];
            continue;
        }
        if (DMSMIsEntity(e)) {
            NSString *b = DMCall(DMCall(e, @"application"), @"bundleIdentifier");
            if (![b isKindOfClass:[NSString class]] || !b.length) { flags |= DMSMJoinNonApp; continue; }
            NSString *k = DMSMEntityKey(e) ?: b;   // (the window: two windows of one app are two -- M-2)
            [askedW addObject:@{@"w": k, @"b": b, @"r": @(r)}];
            if (!reopenAsk && DMSMIsMinimized(k)) reopenAsk = k;   // (1.7.4 item 1: opened again below, when it is a plain activation of it)
            if (!tv && DMSMDeskOnOtherDesktop(k)) flags |= DMSMJoinOtherDesk;
            if (!askedEntity[k]) askedEntity[k] = e;
            if (!askedEntity[b]) askedEntity[b] = e;   // (by app, when the decision compares apps: the first of the app's)
            [seen addObject:[NSString stringWithFormat:@"%lld %@", r, DMSMKeyText(k)]];
        } else if (DMSMEntityFlag(e, @"isEmptyWorkspaceEntity")) {
            [seen addObject:[NSString stringWithFormat:@"%lld empty", r]];   // (a role emptied: part of showing that stage alone -- not a window)
        } else { flags |= DMSMJoinNonApp; [seen addObject:[NSString stringWithFormat:@"%lld %@", r, NSStringFromClass([e class])]]; }
    }
    // (cheap answers first, before the desktop's stages are read -- 16 transitions in 0.6 s for one resize gesture, 1.3.5 logic test L2: a switcher
    //  gesture still in progress, which SpringBoard follows with its end, and whatever the flags or the asked windows alone decide)
    id req0 = [ctx respondsToSelector:NSSelectorFromString(@"request")] && DMSMSigOK(ctx, NSSelectorFromString(@"request"), DMSMSigObj(), "request") ? DMCall(ctx, @"request") : nil;
    id label0 = [req0 respondsToSelector:NSSelectorFromString(@"eventLabel")] ? DMCall(req0, @"eventLabel") : nil;
    if ([label0 isKindOfClass:[NSString class]] && [label0 isEqualToString:@"UpdateFluidSwitcherGestureAction"]) return;
    // (1.7.4 item 1: a minimized window of another desktop asked for alone -- not by a switcher gesture, which shows it SpringBoard's way and
    //  DMSMShownByGesture unmarks it then -- with Go to the App's Desktop on: a window of its desktop again, that desktop's switch below)
    NSString *reopened = nil;
    if (!tv && reopenAsk && askedW.count == 1 && !(flags & ~DMSMJoinOtherDesk) && !([label0 isKindOfClass:[NSString class]] && [label0 isEqualToString:@"FinalFluidSwitcherGestureAction"])
        && !DMSMGestureCtx(ctx) && DMSMJoinMinimizedReopen(reopenAsk)) { reopened = reopenAsk; if (DMSMDeskOnOtherDesktop(reopened)) flags |= DMSMJoinOtherDesk; }
    // (1.7.1: a window of another desktop that an app switch asks for -- an App Switcher card, nothing else in the context -- comes to the desktop
    //  on screen unless Go to the App's Desktop is on, as a launch's does: MacSwitcherSM.h DMMSWSMAskedBringHere. A switcher gesture's end stays
    //  SpringBoard's own switch to that stage, below.)
    if (flags == DMSMJoinOtherDesk && !([label0 isKindOfClass:[NSString class]] && [label0 isEqualToString:@"FinalFluidSwitcherGestureAction"]) && !DMSMGestureCtx(ctx)
        && DMMSWSMAskedBringHere(ctx, asked, askedW, askedEntity, identity)) return;
    if (DMSMJoinWindowCardGo(ctx, asked, askedW, flags, label0, identity)) return;   // (one card per window, SMCards.h: Go on -- its own desktop comes)
    if (reopened && DMSMJoinMinimizedGo(ctx, asked, askedW, flags, identity, reopened)) return;   // (1.7.4 item 1: a minimized one by another way, Command-Tab)
    // (1.8.7: the TV with Mac Switcher desktops of its own -- a stage of another of its desktops, or an empty current desktop there: as SpringBoard
    //  built it, MacSwitcherSM.h DMMSWSMAskedLeaveOn)
    if (tv) { NSMutableArray *ks = [NSMutableArray array]; for (NSDictionary *w in askedW) [ks addObject:w[@"w"]]; if (DMMSWSMAskedLeaveOn(identity, ks)) return; }
    NSString *early = nil;
    if (!DMSMDeskJoinPlan(@[], askedW, flags, &early) && ![early isEqualToString:@"no desktop to keep"]) {
        DMLog([NSString stringWithFormat:@"[smjoin] roles already set (%@; %@): left as SpringBoard built it -- %@", [seen componentsJoinedByString:@", "], [label0 isKindOfClass:[NSString class]] ? label0 : @"no label", early]);
        return;
    }
    // The desktop: with Mac Switcher desktops the CURRENT one's windows (MacSwitcherSM.h DMMSWSMAskedDeskWindows: recorded on it, or in the stage on
    // screen and recorded nowhere yet -- the most recent stage can be another desktop's), else the most recent stage on the iPad with a window that is
    // not minimized, not an app in full screen sent to the background unless that is what is asked for (as DMSMJoinDesktop has it: StatusBar.x
    // DMSMDesktopFor). Each window @[stage, item, attributes, its key] (SMWindowKey.h): after a Mac Switcher remove a desktop's windows are in two
    // stages until it is shown.
    NSMutableSet<NSString *> *askedK = [NSMutableSet set];   // (the windows asked for: their keys -- an app key where windows are told apart by app, M-2)
    for (NSDictionary *w in askedW) [askedK addObject:w[@"w"]];
    NSArray<NSArray *> *mswWins = tv ? nil : DMMSWSMAskedDeskWindows();
    NSMutableArray<NSArray *> *wins = [NSMutableArray array];
    id desk = nil;   // (the stage of the desktop's newest window: its screen, and where new windows cascade from)
    if (mswWins) { [wins addObjectsFromArray:mswWins]; desk = mswWins.firstObject[0]; }
    else {
        NSMutableDictionary *map = nil;
        desk = DMSMDesktopFor(tv ? nil : DMSMStageShownBefore(ctx), askedK, &map, tv ? identity : nil);
        for (id it in map) { NSString *k = DMSMItemKey(it); if (k) [wins addObject:@[desk, it, map[it], k]]; }
    }
    // (1.9.5.2: a window that comes from another display joins the desktop's windows that are in sight. The others would count as windows that move
    //  too, and SpringBoard ends: SMDisplayMove.h. None in sight -- the Home Screen in front -- and it comes alone, as an app opened from there.)
    if (moveMay && wins.count && !DMSMMoveInSight(wins, moveMay)) {
        DMLog([NSString stringWithFormat:@"[smjoin] roles already set (%@): a window from another display, and the desktop's windows are not in sight -- left as SpringBoard built it", [seen componentsJoinedByString:@", "]]);
        DM_FEATURE_MARK("sm-display-move-alone");
        return;
    }
    NSMutableArray<NSDictionary *> *deskW = [NSMutableArray array];
    NSMutableDictionary<NSString *, NSArray *> *deskItem = [NSMutableDictionary dictionary];   // (window key -> its window; bundle -> the app's newest, by app)
    for (NSArray *w in wins) {
        NSString *b = DMSMItemBundle(w[1]), *k = w[3];
        long long r = 0, t = 0;
        if (!b.length || !k.length || !DMSMStageRoleOfItem(w[0], w[1], &r) || !DMSMAttrLastInteractionTime(w[2], &t)) return;   // (unreadable: SpringBoard's as built)
        [deskW addObject:@{@"w": k, @"b": b, @"r": @(r), @"t": @(t)}];
        if (![k isEqualToString:b]) deskItem[k] = w;   // (by app -- the key is the bundle -- only the app's newest, below)
        if (!deskItem[b] || t > DMSMAttrTimeOr(deskItem[b][2], 0)) deskItem[b] = w;
    }
    if (DMSMJoinWindowCard(ctx, asked, askedW, wins, flags, label0, identity)) return;   // (one card per window: SMCards.h -- a window of the desktop)
    if (DMSMJoinActivatesWindow(ctx, asked, askedW, wins, flags, label0, identity)) return;   // (a window of the desktop asked for alone: to the front, GitHub #10)
    NSString *why = nil;
    NSArray<NSArray *> *decision = DMSMDeskJoinPlan(deskW, askedW, flags, &why);
    // (which of SpringBoard's paths built it, for the log: the request's event label and source -- "DismissSwitcherNoninteractive" is the App
    //  Switcher's card ("-EmbeddedDisplay" after it on 18.5), "FinalFluidSwitcherGestureAction" a switcher gesture's end, read on 16.7.7)
    id req = [ctx respondsToSelector:NSSelectorFromString(@"request")] && DMSMSigOK(ctx, NSSelectorFromString(@"request"), DMSMSigObj(), "request") ? DMCall(ctx, @"request") : nil;
    id label = [req respondsToSelector:NSSelectorFromString(@"eventLabel")] ? DMCall(req, @"eventLabel") : nil;
    long long source = [req respondsToSelector:NSSelectorFromString(@"source")] ? DMSMCtxLong(req, @"source", -1) : -1;
    NSString *askedText = [NSString stringWithFormat:@"%@; %@ source %lld env %lld", [seen componentsJoinedByString:@", "], [label isKindOfClass:[NSString class]] ? label : @"no label", source, env];
    if (!decision) {
        // (an icon launch from the Home Screen that SpringBoard built as the app's whole last stage: alone, SMLaunchAlone.h -- with Mac Switcher
        //  desktops too, where the empty current desktop then takes only that window)
        NSString *alone = nil;
        if (!tv && !deskW.count && [why isEqualToString:@"no desktop to keep"] && DMSMJoinLaunchAlone(ctx, asked, askedW, askedEntity, label, identity, askedText, &alone)) {
            if (mswWins && alone) DMMSWSMAskedOnEmpty(@[alone]);
            return;
        }
        DMLog([NSString stringWithFormat:@"[smjoin] roles already set (%@): left as SpringBoard built it -- %@", askedText, why]);
        if (mswWins && !deskW.count && [why isEqualToString:@"no desktop to keep"]) {   // (the current Mac Switcher desktop is empty: that stage is it now)
            NSMutableOrderedSet<NSString *> *bs = [NSMutableOrderedSet orderedSet];
            for (NSDictionary *a in askedW) [bs addObject:a[@"w"]];   // (each window by its key)
            DMMSWSMAskedOnEmpty(bs.array);
        }
        return;
    }
    // A switcher gesture's own end -- the previous / next app by a swipe along the bottom edge (four fingers, up and sideways) -- that would join the
    // desktop: 1.4.5-1.5.1 joined it right after the gesture (MSBDJoinAfterGesture, below). Since 1.5.2 SpringBoard's own switch to that stage
    // stands, as Apple, Aerial and Zetsu have it and as a Mac moves between spaces: the app comes back in its own stage, full screen as it was, and
    // nothing joins the desktop (KT, 26 Oct). Its windows are on screen again: none of them a minimized one any more once the gesture's transition
    // is over (DMSMShownByGesture). Asked before a full desktop's answer (nothing joins: no desktop is full). Everything above stays as it was --
    // the Home rule's own windows, another desktop's, the Home Screen, the App Switcher -- and launches, Dock taps, the App Library and the Mac
    // Switcher are no gesture's end: they still join.
    if ([label isKindOfClass:[NSString class]] && [label isEqualToString:@"FinalFluidSwitcherGestureAction"]) {
        NSMutableSet<NSString *> *keys = [NSMutableSet set];
        for (NSDictionary *w in askedW) if ([w[@"w"] length]) [keys addObject:w[@"w"]];
        DMLog([NSString stringWithFormat:@"[smjoin] a switcher gesture's end (%@): SpringBoard's own switch to that stage stands -- nothing joins the desktop (1.5.1 joined: %@)", askedText, why]);
        DM_FEATURE_MARK("sm-gesture-switch-like-apple");
        if (keys.count) DMSMAfterGestureOnce(@"the swiped-to windows shown", ^{ DMSMShownByGesture(keys); });
        return;
    }
    // The plan in entities and attributes: the desktop's windows as they are, the new ones in front (newest interaction times) at their own last
    // place (DMSMJoinAttributes: their own window attributes, fitted to the desktop as it is now). The one in front -- with the keyboard focus --
    // is the app SpringBoard is activating, else the first new one; it gets the newest time (Stage Manager orders windows by it).
    BOOL windowed = DMWindowedLaunchOn();
    long long newest = 0; id frontAttrs = nil;
    for (NSArray *w in wins) { long long t = DMSMAttrTimeOr(w[2], 0); if (t >= newest) { newest = t; frontAttrs = w[2]; } }
    NSMutableArray<NSString *> *freshB = [NSMutableArray array];   // (the new windows: their keys -- the bundles when the decision compared apps)
    for (NSArray *d in decision) if ([d[2] boolValue]) [freshB addObject:d[0]];
    id act = [ctx respondsToSelector:NSSelectorFromString(@"activatingEntity")] ? DMCall(ctx, @"activatingEntity") : nil;
    NSString *actB = DMSMIsEntity(act) ? DMCall(DMCall(act, @"application"), @"bundleIdentifier") : nil, *actK = DMSMIsEntity(act) ? DMSMEntityKey(act) : nil;
    NSString *frontB = [actK isKindOfClass:[NSString class]] && [freshB containsObject:actK] ? actK : ([actB isKindOfClass:[NSString class]] && [freshB containsObject:actB] ? actB : freshB.firstObject);
    // (apps opening full screen -- Open Apps as Windows off: one full-screen app at a time, so two new ones at once stay Stage Manager's)
    if (!windowed && freshB.count > 1) { DMLog([NSString stringWithFormat:@"[smjoin] another stage asked for (%@): %lu new windows while apps open full screen -- left as SpringBoard built it", askedText, (unsigned long)freshB.count]); return; }
    // (a full desktop: the plan keeps its newest windows and leaves the oldest out -- with the Mac Switcher on, what it answers for a full desktop
    //  comes first: today the new windows open on a new desktop instead, MacSwitcherSM.h DMMSWSMAtCap)
    NSArray<NSString *> *leftOut = DMSMDeskJoinLeftOut(deskW, decision);
    if (!tv && leftOut.count && DMMSWSMAskedFull(ctx, asked, freshB, askedEntity, identity, frontB)) return;   // (the TV: its oldest left out, as a TV launch)
    NSMutableArray<NSArray *> *plan = [NSMutableArray array];
    NSMutableArray<NSString *> *fresh = [NSMutableArray array];
    id frontEntity = nil; long k = 0;
    NSMutableSet<NSString *> *asWin = [NSMutableSet set];   // (new windows that come back as windows although apps open full screen: DMSMOpensAsWindow)
    for (NSArray *d in decision) {
        NSString *b = d[0]; long long r = [d[1] longLongValue]; BOOL isNew = [d[2] boolValue];
        id e = nil, a = nil;
        if (isNew) {
            e = askedEntity[b] ?: DMSMNewEntity(DMSMKeyBundle(b), identity);
            BOOL front = [b isEqualToString:frontB];
            long t = front ? (long)(newest + (long long)freshB.count) : (long)(newest + k);   // (DMSMJoinAttributes puts it at t + 1)
            BOOL win = DMSMOpensAsWindow(b, windowed, DMSMIsMinimized(b));   // (a minimized window: as that window)
            if (win && !windowed) [asWin addObject:b];
            a = DMSMJoinAttributes(b, frontAttrs, win, t, desk);
            if (!front) k++;
            if (front) frontEntity = e;
            [fresh addObject:b];
        } else {
            e = DMSMEntityForStageItem(deskItem[b][0], deskItem[b][1]);   // (that window's own scene, in its own stage)
            a = deskItem[b][2];
        }
        if (!e || !a) { DMLog([NSString stringWithFormat:@"[smjoin] another stage asked for (%@): %@ could not be planned, left as SpringBoard built it", askedText, DMSMKeyText(b)]); return; }
        [plan addObject:@[e, @(r), a]];
    }
    NSArray<NSArray *> *toWrite = DMSMPlanFitted(identity, plan);
    NSString *bad = nil;
    if (!DMSMPlanValid(toWrite, DMSMNewWindowRoles(), &bad)) { DMSMAPIFail(@"joining the desktop (a stage SpringBoard asked for)", [NSString stringWithFormat:@"plan refused, left as SpringBoard built it (%@)", bad]); return; }
    // (another transition while a switcher gesture's transaction runs -- its own end joins nothing since 1.5.2, above: written here, the desktop and
    //  the new window make a new stage that shares windows with the stage the gesture holds, which SpringBoard then drops while the gesture still
    //  looks it up -- SMGestureHold.h, issue #7. SpringBoard's switch is left as built, and the same join is asked for as one stage right after.)
    if (DMSMGestureCtx(ctx)) {
        NSArray<NSArray *> *planC = [toWrite copy];
        NSArray<NSString *> *freshC = [fresh copy], *leftOutC = [leftOut copy];
        NSArray<NSDictionary *> *deskWC = [deskW copy];
        NSSet<NSString *> *asWinC = [asWin copy];
        id deskC = desk, frontC = frontEntity;
        DMLog([NSString stringWithFormat:@"[smjoin] SpringBoard asked for another stage at a switcher gesture's end (%@): left as it built it while the gesture holds the desktop's stage -- it joins the desktop right after (%@)", askedText, why]);
        DMSMAfterGestureOnce(@"the desktop join", ^{
            if (!DMSMRequestPlan(identity, DMSMIsMainIdentity(identity), @"MSBDJoinAfterGesture", planC, DMSMNewWindowRoles(), frontC, YES)) { DMLog(@"[smjoin] after the gesture: the desktop could not be asked for -- left as it is"); return; }
            DMSMDeskJoinDone(freshC, leftOutC, deskWC, deskC, windowed, asWinC, tv, @"after the switcher gesture");
#if DEBUG
            DMSMTestBarRefreshSoon("/tmp/msb-test-barrefresh-join", @"the join after the gesture");
#endif
        });
        return;
    }
    // (SpringBoard's roles unset: the context is now a plain activation -- then ours written; on a failure SpringBoard's put back)
    SEL setE = NSSelectorFromString(@"setEntity:forLayoutRole:");
    if (!DMSMCtxCanWrite(ctx)) return;
    void (^putBack)(void) = ^{ for (NSArray *a in asked) @try { ((void (*)(id, SEL, id, long long))objc_msgSend)(ctx, setE, a[1], [a[0] longLongValue]); } @catch (id y) {} };
    @try { for (NSArray *a in asked) ((void (*)(id, SEL, id, long long))objc_msgSend)(ctx, setE, nil, [a[0] longLongValue]); }
    @catch (NSException *x) { putBack(); DMSMAPIFail(@"joining the desktop: unsetting SpringBoard's roles", [NSString stringWithFormat:@"%@: its roles put back", x.reason ?: @"exception"]); return; }
    BOOL ok = DMSMWritePlan(ctx, toWrite, frontEntity);
    if (!ok) {
        putBack();
        DMLog([NSString stringWithFormat:@"[smjoin] another stage asked for (%@): writing the desktop failed, SpringBoard's roles put back", askedText]);
        return;
    }
    DMSMDeskJoinDone(fresh, leftOut, deskW, desk, windowed, asWin, tv, [NSString stringWithFormat:@"SpringBoard asked for another stage (%@): it joins the desktop instead -- %@", askedText, why]);
}
// (after a join: the new windows are no longer minimized ones, one full-screen app at a time, Mac Switcher's records (the iPad's: tv, none), and the log line)
static void DMSMDeskJoinDone(NSArray<NSString *> *fresh, NSArray<NSString *> *leftOut, NSArray<NSDictionary *> *deskW, id desk, BOOL windowed, NSSet<NSString *> *asWindow, BOOL tv, NSString *how) {
    NSMutableArray<NSString *> *freshText = [NSMutableArray array];
    for (NSString *b in fresh) { DMSMSetMinimized(b, NO); [freshText addObject:DMSMKeyText(b)]; }   // (opened again: no longer a minimized window)
    if (!windowed && desk) for (NSString *b in fresh) if (![asWindow containsObject:b]) DMSMDismissOtherFullScreen(desk, b);   // (full screen: one full-screen app at a time, as a launch; a minimized window back as a window leaves it)
    DMSMMarkLeftOut(leftOut, @"a stage joined to a full desktop");   // (minimized with the Mac Switcher or not: the restore must not take one for the desktop)
    if (tv) DMMSWSMLeftOut(leftOut, nil);   // (the TV: no Mac Switcher desktop of its own -- its left-out windows minimized and said, as a TV launch's)
    else DMMSWSMAskedJoined(fresh, leftOut);   // (Mac Switcher: recorded on the current desktop; a full desktop's left-out windows minimized and said)
    DM_FEATURE_MARK("sm-join-asked-stage");
    for (NSString *b in fresh) {   // (a window of an app already on the desktop joined it: M-2's case)
        if (DMSMKeyIsApp(b)) continue;
        for (NSDictionary *w in deskW) if (![w[@"w"] isEqualToString:b] && [w[@"b"] isEqualToString:DMSMKeyBundle(b)]) { DM_FEATURE_MARK("sm-second-window-joins"); break; }
    }
    DMLog([NSString stringWithFormat:@"[smjoin] %@ (%@ in front)", how, [freshText componentsJoinedByString:@", "]]);
}
// ==== END SECTION: SMDesktop.h ====
// ==== SECTION: SMSpotKeyboard.h ====
// SMSpotKeyboard.h -- Spotlight over the windows keeps its keyboard (1.7.0, the Stage Manager engine). Included by StatusBar.x after SMDesktop.h;
// installed by the engine's start-up self-check (optional: a method missing or of another signature = Apple's way, the engine runs).
//   Found on the 17.5 (17.5.1, TrollPad 1.3, no hardware keyboard; 29 Oct): Spotlight brought up over a window showed its on-screen keyboard and lost it
//   as its presentation ended; a tap in the search field did not bring it back, so nothing could be typed (a hardware keyboard typed). The same with
//   Apple's Stage Manager on its own (our engine's start-up left out); at Home and with Aerial the keyboard stays. Read on the device (the keyboard
//   arbiter's state traced while Spotlight opened, and each step's code):
//    - the keyboard arbiter (KeyboardArbiter.framework, in SpringBoard) works out the keyboard focus from -_activeHandleForFocusEvaluation: the client
//      that last asked for focus (_focusRequestedHandle), else the one last activated. Spotlight's search field asked and had the keyboard; as the
//      presentation ended the window's app (Clock) asked again and the focus went to it, whose empty keyboard state replaced Spotlight's;
//    - that request was SpringBoard's own: -[SBWorkspaceKeyboardFocusController userFocusRequestForScene:reason:completion:] (what a tap in an app's
//      window asks), passed on by SpringBoard's arbiter client (-userSelectedProcessIdentifier:withSceneIdentity:onCompletion:) for Clock's pid;
//    - and it came from -[SBMainSwitcherControllerCoordinator _focusNewlyAddedApplicationIfNeededTransitioningFromLayoutState:toLayoutState:
//      windowScene:] at the end of the switcher transition Spotlight's presentation runs (SBTransientOverlayPresentWorkspaceTransaction, the stage as it
//      was): with Stage Manager's windowing on and the stage's app layout the same before and after, it hands the user focus to the stage's front
//      window (the first of its -zOrderedItems) -- while Spotlight shows its keyboard above it. At Home, and with Aerial, SpringBoard's stage holds no
//      app, so nothing is handed the focus there.
//   (The coordinator's -noteKeyboardIsForMedusaWithOwningScene: / -noteKeyboardIsNotForMedusa, the first idea, only change the scene handle it watches
//    and the keyboard's Home-affordance assertion -- their one caller is SBMedusaHostedKeyboardWindowController: they decide nothing about the focus.)
//   So while Spotlight's overlay is up over our engine's windows and is not being dismissed, a transition on Spotlight's screen that leaves the stage as
//   it was does not hand its front window the focus: Spotlight keeps the keyboard. Everything else stays Apple's: a window added or the stage changed (a
//   result opened), Spotlight's own dismissal (its transition hands the window in front its focus back, so it types again at once), every other
//   overlay, and another screen's stage (an external display's: the switcher hands its front window the focus there as before, review of 1.7.0).
//   Debug /tmp/msb-sm-nospotkb: Apple's way.
//   1.8.8.3: also not while the display in use is the other one and held (StatusBar.x DMBarFrontInUseKeepsKeys, common/DisplayInUse.h): an action
//   from a display's own bar on its window (the TV bar's green, iPadOS 18.5) asks a transition there whose end handed that window the keys while
//   the iPad's app stayed the active one; the keys stay with it.
MSBD_STAGE_MODULE_SHARED unsigned gSMSpotKept;   // (how often Spotlight kept its keyboard over the windows: the diagnostics record)
// SpringBoard is dismissing a transient overlay right now (its workspace's current transaction): its own dismissal, or the one an app's transition
// asks for while the overlay is up (a result opened, an app already in the stage too: 17.5.1 runs that as ...DismissToApps..., a sibling class).
static BOOL DMSMOverlayGoing(void) {
    id ws = DMCall(objc_getClass("SBMainWorkspace"), @"sharedInstance");
    SEL cur = NSSelectorFromString(@"currentTransaction");
    id tx = ws && DMSMSigOK(ws, cur, DMSMSigObj(), "currentTransaction") ? ((id (*)(id, SEL))objc_msgSend)(ws, cur) : nil;
    if (!tx) return NO;
    for (NSString *n in @[@"SBTransientOverlayDismissWorkspaceTransaction", @"SBTransientOverlayDismissToAppsWorkspaceTransaction"]) {
        Class going = objc_getClass(n.UTF8String);
        if (going && [tx isKindOfClass:going]) return YES;
    }
    return NO;
}
// The two layout states hold the same stage (their app layouts are equal; none missing): nothing was added, removed or moved by the transition.
static BOOL DMSMSameStage(id from, id to) {
    SEL al = NSSelectorFromString(@"appLayout");
    if (!DMSMSigOK(from, al, DMSMSigObj(), "appLayout") || !DMSMSigOK(to, al, DMSMSigObj(), "appLayout")) return NO;
    id a = ((id (*)(id, SEL))objc_msgSend)(from, al), b = ((id (*)(id, SEL))objc_msgSend)(to, al);
    return a && b && [a isEqual:b];
}
static void (*o_SMSpotFocusNew)(id, SEL, id, id, id);
static void DMSMSpotFocusNew(id self, SEL _cmd, id from, id to, id windowScene) {
    // (Spotlight on the screen whose stage this is: with Spotlight up on the iPad, a transition on an external display's stage hands that stage's
    //  front window the focus as Apple does. Not a window scene: Spotlight on any screen, as before)
    UIWindowScene *screen = [windowScene isKindOfClass:[UIWindowScene class]] ? windowScene : nil;
    BOOL spot = DMSMEngine() && !DMTestFlag("/tmp/msb-sm-nospotkb") && DMSpotlightShownOn(screen);   // (the cheap part first: most transitions have no Spotlight)
    BOOL keep = spot && !DMSMOverlayGoing() && DMSMSameStage(from, to);
    // (1.8.8.1: the desktop types -- a name, a sticky note, in its own window over the stage -- and the stage stays as it was: the keys stay the
    //  desktop's, on any screen's transition. A long note session meets window opens, closes and resizes; a touch elsewhere ends the typing first.)
    BOOL typing = !keep && DMSMEngine() && DMDesktopTypingNow() && DMSMSameStage(from, to);
    // (1.8.8.3: a transition on a display that is not the one in use while that one is held -- an action from this display's bar on its window: the
    //  keys stay with the active window's app, StatusBar.x DMBarFrontInUseKeepsKeys)
    BOOL held = !keep && !typing && DMSMEngine() && DMBarFrontInUseKeepsKeys(screen);
#if DEBUG
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[smspotkb] the stage's front window to be handed the focus? %@ -> %@ (Spotlight up on this screen %d, on any %d, dismissing %d; %@ screen; the desktop types %d): %@",
        DMSWDescribe(DMCall(from, @"appLayout")), DMSWDescribe(DMCall(to, @"appLayout")), DMSpotlightShownOn(screen), DMSpotlightShown(), DMSMOverlayGoing(),
        !screen ? @"no" : screen == MSBDMainWindowScene() ? @"the iPad's" : @"another", DMDesktopTypingNow(), keep ? @"no, Spotlight keeps the keyboard" : typing ? @"no, the desktop's typing keeps the keyboard"
        : held ? @"no, the display in use is held on the other display: the keys stay with its active window" : @"Apple's way"]);
#endif
    if (keep) {
        DM_FEATURE_MARK("sm-spotlight-keeps-keyboard");
        if (gSMSpotKept < 100000) gSMSpotKept++;
        return;
    }
    if (typing) { DM_FEATURE_MARK("sm-desktop-typing-keeps-keyboard"); return; }
    if (held) { DM_FEATURE_MARK("sm-inuse-keeps-keyboard"); return; }
    o_SMSpotFocusNew(self, _cmd, from, to, windowScene);
}
MSBD_STAGE_MODULE_SHARED void DMSMSpotKeyboardInstall(void) {   // (optional: once, from the start-up self-check)
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class c = objc_getClass("SBMainSwitcherControllerCoordinator");
    SEL sel = sel_registerName("_focusNewlyAddedApplicationIfNeededTransitioningFromLayoutState:toLayoutState:windowScene:");
    Method m = c ? class_getInstanceMethod(c, sel) : NULL;
    if (!m || ![DMSMSigOfMethod(m) isEqualToString:DMSMExpect(@encode(void), @encode(id), @encode(id), @encode(id), NULL)]) {
        DMLog([NSString stringWithFormat:@"[smspotkb] the switcher's focus for a stage's front window is %s here: Spotlight over the windows keeps Apple's keyboard focus", m ? method_getTypeEncoding(m) : "not there"]);
        return;
    }
    MSHookMessageEx(c, sel, (IMP)DMSMSpotFocusNew, (IMP *)&o_SMSpotFocusNew);
    DMLog(@"[smspotkb] Spotlight over the windows keeps its keyboard: the stage's front window is not handed the focus while Spotlight is up");
}
// ==== END SECTION: SMSpotKeyboard.h ====
// ==== SECTION: SMLimit.h ====
// SMLimit.h -- more than four windows on a Stage Manager desktop (sm-nolimit, 4 Oct 2026). Included by StatusBar.x after SMDesktop.h (every DMSM
// helper it uses is defined above that point; StatusBar.x's calls into it are declared before their use).
// Apple's 4 is a setting: -[SBSwitcherChamoisSettings maximumNumberOfAppsOnStage] (its ivar, 4 from setDefaultValues; TrollPad's TweakSB.x
// answers 5 and never asks the original). -[SBMainDisplayLayoutStateManager _layoutStateForApplicationTransitionContext:] drops the oldest
// windows past it from every new layout state (16.7.7 disassembled; the 17.6.1 decompile the same), and Stage Manager's own drags and drops
// refuse a full stage by it. While our engine runs it is answered with the number of window roles SpringBoard has (SMRoles.h, filled here from
// SpringBoard's own exported role functions: 7 on 16.7.7) -- SpringBoard's own ceiling, past which a stage can't hold a window at all; otherwise
// (another engine, Stage Manager off, the engine not picked) with whatever answered before. Optional: a missing row, another signature or role
// functions that do not answer as expected leave Apple's limit and the engine's table at 1, 2, 5, 6 (four windows, as in 1.3.5), logged once.
// Order of hooks: TrollPadSB.dylib loads after us and replaces the same getter without calling the one before it, so ours is put on top again
// once every tweak has loaded (the main queue after %ctor) and whenever the watcher finds another implementation there (a few times at most:
// another tweak doing the same would trade places with us forever). A hook put on top of ours that does call its original comes back into
// ours: that inner call answers with the implementation from before our first hook, so nothing loops.
#include "SMRoles.h"
#include "SMRoleRepair.h"

static NSString *gSMLimitOff = @"not set up";               // (nil: answered with the window roles' count while our engine runs; else why not)
static unsigned long long (*o_SMMaxApps)(id, SEL);          // (the implementation before our latest hook: Apple's, or another tweak's)
static unsigned long long (*o_SMMaxAppsFirst)(id, SEL);     // (the one before our first hook: what a re-entered call answers with)
static __thread int tSMLimitDepth;
static int gSMLimitRehooks = 0;
static NSString *gSMLimitUnder = nil;                       // (where the implementation under ours lives: SpringBoard, TrollPadSB, ...)
static unsigned long long gSMLimitLastApple = 0, gSMLimitLastAnswer = 0;
static unsigned long long DMSMMaxAppsOnStage(id self, SEL _cmd) {
    if (tSMLimitDepth) return o_SMMaxAppsFirst ? o_SMMaxAppsFirst(self, _cmd) : 4;   // (re-entered through a hook put on top of ours)
    tSMLimitDepth++;
    unsigned long long apple = o_SMMaxApps ? o_SMMaxApps(self, _cmd) : 4, r = apple;
    if (!gSMLimitOff && [NSThread isMainThread] && DMSMEngine()) { unsigned long long cap = (unsigned long long)DMSMWindowCap(); if (cap > r) r = cap; }
    tSMLimitDepth--;
    if ((r != gSMLimitLastAnswer || apple != gSMLimitLastApple) && [NSThread isMainThread]) {   // (one line per change, not per question)
        gSMLimitLastAnswer = r; gSMLimitLastApple = apple;
        if (r > apple) DM_FEATURE_MARK("sm-window-limit-lifted");
        DMLog([NSString stringWithFormat:@"[smlimit] Stage Manager's window limit asked: %llu%@", r, r != apple ? [NSString stringWithFormat:@" (the window roles SpringBoard has; %@ answered %llu)", gSMLimitUnder ?: @"Apple", apple] : @" (not our engine now: as answered under ours)"]);
    }
    return r;
}
// The image an implementation lives in, for the log ("SpringBoard", "TrollPadSB", ...).
static NSString *DMSMLimitImageOf(IMP imp) {
    Dl_info info;
    void *p = (void *)imp;
#if __has_feature(ptrauth_calls)
    p = ptrauth_strip(p, ptrauth_key_function_pointer);
#endif
    if (!p || !dladdr(p, &info) || !info.dli_fname) return @"?";
    NSString *n = [@(info.dli_fname) lastPathComponent];
    return [n stringByDeletingPathExtension];
}
// Ours on top of the getter (again). YES when ours is the one answering afterwards.
static BOOL DMSMLimitHookNow(NSString *why) {
    Class c = objc_getClass("SBSwitcherChamoisSettings");
    SEL s = sel_registerName("maximumNumberOfAppsOnStage");
    Method m = c ? class_getInstanceMethod(c, s) : NULL;
    if (!m) return NO;
    IMP now = method_getImplementation(m);
    if (now == (IMP)DMSMMaxAppsOnStage) return YES;
    IMP before = NULL;
    MSHookMessageEx(c, s, (IMP)DMSMMaxAppsOnStage, &before);
    Method after = class_getInstanceMethod(c, s);
    if (!before || before == (IMP)DMSMMaxAppsOnStage || !after || method_getImplementation(after) != (IMP)DMSMMaxAppsOnStage) {
        DMLog([NSString stringWithFormat:@"[smlimit] could not answer Stage Manager's window limit (%@): the hook did not take", why]);
        return NO;
    }
    if (!o_SMMaxAppsFirst) o_SMMaxAppsFirst = (unsigned long long (*)(id, SEL))before;
    o_SMMaxApps = (unsigned long long (*)(id, SEL))before;
    gSMLimitUnder = DMSMLimitImageOf(before);
    DMLog([NSString stringWithFormat:@"[smlimit] Stage Manager's window limit answered by us (%@; under ours: %@)", why, gSMLimitUnder]);
    return YES;
}
// The table from SpringBoard's own role functions, the row checked, ours on the getter. Once, from the start-up self-check (engine checked).
static void *DMSMSBSymbol(const char *name) {
    static void *h = NULL;
    if (!h) h = dlopen("/System/Library/PrivateFrameworks/SpringBoard.framework/SpringBoard", RTLD_NOLOAD | RTLD_LAZY);
    void *p = h ? dlsym(h, name) : NULL;
    return p ?: dlsym(RTLD_DEFAULT, name);
}
static long long DMSMSBConstant(const char *name) { const long long *p = DMSMDataSymbolIn(DMSMSBSymbol(name)); return p ? *p : -1; }   // (data only, SMEngineAPI.h: 18.5 made one a function)
// A role value SpringBoard exports: a constant (data), as on 16/17; or -- iPadOS 18.5's SBLayoutRoleAdditionalSideRangeMax and SBLayoutRoleMax --
// a function answering it (checked to be code first, SMEngineAPI.h DMSMCodeSymbolIn), called only once SpringBoard is up (callNow): each computes
// its value the first time it is asked, and SpringBoard's own start is what should ask first. -1: not exported, neither data nor code, or a
// function not to be called yet (*isFunction says which).
static long long DMSMSBRoleValue(const char *name, BOOL callNow, BOOL *isFunction) {
    void *p = DMSMSBSymbol(name);
    const long long *d = DMSMDataSymbolIn(p);
    if (d) return *d;
    void *f = DMSMCodeSymbolIn(p);
    if (isFunction && f) *isFunction = YES;
    if (!f || !callNow) return -1;
    return ((long long (*)(void))f)();
}
// More than four windows are only safe where the role repair below can run: Apple's own Minimize keeps the window of the highest role in two roles
// of a desktop of seven, and SpringBoard aborts (SMRoleRepair.h; the same shift in 16.7.7's disassembly and in the 17.6.1 decompile, 1.4). A
// repair that can't read its context leaves it as SpringBoard built it -- so every class, method and type it reads is checked once here, before
// Apple's limit is answered: anything missing or different keeps the four of 1.3.5 on that build. (All 15 16.x builds' class dumps have them,
// checked; iPadOS 17 runs the engine's untested 17 layout code.) nil = all there.
static NSString *DMSMRepairMissing(void) {
    static const struct { const char *cls, *sel; BOOL meta; } need[] = {
        {"SBWorkspaceApplicationSceneTransitionContext", "previousLayoutState", NO},
        {"SBWorkspaceApplicationSceneTransitionContext", "entityForLayoutRole:", NO},
        {"SBWorkspaceApplicationSceneTransitionContext", "setEntity:forLayoutRole:", NO},
        {"SBMainDisplayLayoutState", "elementWithRole:", NO},
        {"SBPreviousWorkspaceEntity", "entityWithPreviousLayoutRole:", YES},
        {"SBPreviousWorkspaceEntity", "previousLayoutRole", NO},
        {"SBPreviousWorkspaceEntity", "isPreviousWorkspaceEntity", NO},
        {"SBEmptyWorkspaceEntity", "entity", YES},
        {"SBEmptyWorkspaceEntity", "isEmptyWorkspaceEntity", NO},
        {"SBLayoutElement", "uniqueIdentifier", NO},     // (a layout state's window, as the repair names it)
        {"SBWorkspaceEntity", "uniqueIdentifier", NO},   // (a context's window: the same name)
    };
    NSString *(*sigs[])(void) = {DMSMSigObj, DMSMSigObjLong, DMSMSigSetRole, DMSMSigObjLong, DMSMSigWithLong, DMSMSigTime, DMSMSigBool, DMSMSigObj, DMSMSigBool, DMSMSigObj, DMSMSigObj};
    _Static_assert(sizeof(sigs) / sizeof(sigs[0]) == sizeof(need) / sizeof(need[0]), "one signature per row");
    for (size_t i = 0; i < sizeof(need) / sizeof(need[0]); i++) {
        Class c = objc_getClass(need[i].cls);
        SEL s = sel_registerName(need[i].sel);
        Method m = !c ? NULL : (need[i].meta ? class_getClassMethod(c, s) : class_getInstanceMethod(c, s));
        if (!m) return [NSString stringWithFormat:@"%c[%s %s] missing", need[i].meta ? '+' : '-', need[i].cls, need[i].sel];
        NSString *have = DMSMSigOfMethod(m), *want = sigs[i]();
        if (![have isEqualToString:want]) return [NSString stringWithFormat:@"%c[%s %s] is %@, the repair reads %@", need[i].meta ? '+' : '-', need[i].cls, need[i].sel, have, want];
    }
    return nil;
}
static BOOL gSMLimitLater = NO;   // (iPadOS 18: a role value is a function -- read once SpringBoard is up, from the watcher: DMSMLimitTick)
static void DMSMLimitSetUp(BOOL later);
MSBD_STAGE_MODULE_SHARED void DMSMLimitInstall(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
#if DEBUG
    if (DMTestFlag("/tmp/msb-sm-limit4")) {   // (debug A/B: the engine as 1.3.5 -- four windows, Apple's limit answered as it is)
        DMSMRolesReset();
        gSMLimitOff = @"debug /tmp/msb-sm-limit4";
        DMLog(@"[smlimit] four windows per desktop (debug /tmp/msb-sm-limit4): Apple's limit as it is, roles 1, 2, 5, 6");
        return;
    }
#endif
    DMSMLimitSetUp(NO);
}
// The table, the row, the repair's needs, ours on the getter. At start (later NO); on iPadOS 18, where a role value is a function, once more from
// the watcher once SpringBoard is up (later YES: the functions are called then). Until then: four windows, as in 1.3.5.
static void DMSMLimitSetUp(BOOL later) {
    NSString *why = nil;
    DMSMRoleTestFn split = (DMSMRoleTestFn)DMSMSBSymbol("SBLayoutRoleIsValidForSplitView");
    BOOL fnMax = NO, fnRoleMax = NO;
    long long addMax = DMSMSBRoleValue("SBLayoutRoleAdditionalSideRangeMax", later, &fnMax), roleMax = DMSMSBRoleValue("SBLayoutRoleMax", later, &fnRoleMax);
    if (!later && (fnMax || fnRoleMax)) {   // (18.5: read from the watcher once SpringBoard is up -- see DMSMSBRoleValue)
        DMSMRolesReset();
        gSMLimitOff = @"SpringBoard's role values are functions here: read once it is up";
        gSMLimitLater = YES;
        DMLog(@"[smlimit] four windows per desktop until SpringBoard is up: its role values are functions here (iPadOS 18), read then");
        return;
    }
    BOOL roles = DMSMRolesSetFrom(split, DMSMSBConstant("SBLayoutRolePrimary"), DMSMSBConstant("SBLayoutRoleSide"), DMSMSBConstant("SBLayoutRoleAdditionalSideRangeMin"),
                                  addMax, roleMax, &why);
    if (later) DMLog([NSString stringWithFormat:@"[smlimit] SpringBoard's role functions answered: additional sides up to %lld, roles up to %lld", addMax, roleMax]);
    // (the row: the getter is there with the signature we answer with -- an unsigned 64-bit count, Q16@0:8)
    Class c = objc_getClass("SBSwitcherChamoisSettings");
    Method m = c ? class_getInstanceMethod(c, sel_registerName("maximumNumberOfAppsOnStage")) : NULL;
    NSString *row = !m ? @"-[SBSwitcherChamoisSettings maximumNumberOfAppsOnStage] missing"
                  : (![DMSMSigOfMethod(m) isEqualToString:DMSMSigULL()] ? [NSString stringWithFormat:@"-[SBSwitcherChamoisSettings maximumNumberOfAppsOnStage] is %@, we answer %@", DMSMSigOfMethod(m), DMSMSigULL()] : nil);
    if (!roles || row) {
        if (row) DMSMRolesReset();   // (Apple's limit can't be answered: the engine keeps its four, as in 1.3.5)
        gSMLimitOff = row ?: [@"SpringBoard's role functions: " stringByAppendingString:why ?: @"?"];
        DMLog([NSString stringWithFormat:@"[smlimit] four windows per desktop here (as in 1.3.5): %@", gSMLimitOff]);
        return;
    }
    NSString *repair = DMSMRepairMissing();
    if (repair) {   // (seven windows without the repair: SpringBoard would abort on the first Minimize of a full desktop)
        DMSMRolesReset();
        gSMLimitOff = [@"the role repair can't run here: " stringByAppendingString:repair];
        DMLog([NSString stringWithFormat:@"[smlimit] four windows per desktop here (as in 1.3.5): %@", gSMLimitOff]);
        return;
    }
    if (!DMSMLimitHookNow(later ? @"once SpringBoard is up" : @"at start")) { DMSMRolesReset(); gSMLimitOff = @"the hook did not take"; return; }
    gSMLimitOff = nil;
    DM_FEATURE_MARK("sm-window-roles");
    DMLog([NSString stringWithFormat:@"[smlimit] %zu windows per desktop: SpringBoard's window roles %@ (Apple's setting: 4)", DMSMWindowCap(), DMSMRolesText()]);
    // (every tweak loaded by the time the main queue runs: TrollPad's replacement, installed after ours, is put under ours again)
    if (!later) dispatch_async(dispatch_get_main_queue(), ^{ DMSMLimitHookNow(@"after every tweak loaded"); });
}
// The watcher, while our engine runs (every 2 s at most): ours still the one answering? Put back on top a few times, then left (logged).
MSBD_STAGE_MODULE_SHARED void DMSMLimitTick(void) {
    static CFTimeInterval last = 0;
    if (gSMLimitLater && [NSThread isMainThread]) { gSMLimitLater = NO; DMSMLimitSetUp(YES); }   // (18: the role functions, now that SpringBoard is up)
    if (gSMLimitOff) return;
    CFTimeInterval now = CACurrentMediaTime();
    if (now - last < 2.0) return;
    last = now;
    Class c = objc_getClass("SBSwitcherChamoisSettings");
    Method m = c ? class_getInstanceMethod(c, sel_registerName("maximumNumberOfAppsOnStage")) : NULL;
    if (!m || method_getImplementation(m) == (IMP)DMSMMaxAppsOnStage) return;
    if (gSMLimitRehooks >= 3) {   // (left to it -- and the engine back to its four, which every answer we know of allows: Apple 4, TrollPad 5)
        NSString *who = DMSMLimitImageOf(method_getImplementation(m));
        DMSMRolesReset();
        gSMLimitOff = [NSString stringWithFormat:@"%@ keeps answering the limit itself", who];
        DMLog([NSString stringWithFormat:@"[smlimit] another implementation keeps answering Stage Manager's window limit (%@): left to it, four windows per desktop", who]);
        return;
    }
    gSMLimitRehooks++;
    DMSMLimitHookNow([NSString stringWithFormat:@"%@ had put its own over ours", DMSMLimitImageOf(method_getImplementation(m))]);
}
#if DEBUG
// smlimit: the table, Apple's setting as asked now, the stage on screen's windows and roles (read-only).
static void DMSMLimitDebug(void) {
    @try {
        NSMutableString *o = [NSMutableString stringWithFormat:@"[smlimit] roles %@ (%@), %zu windows per desktop; %@", DMSMRolesText(), gDMSMRolesFromSB ? @"SpringBoard's" : @"the engine's four",
                              DMSMWindowCap(), gSMLimitOff ? [@"off: " stringByAppendingString:gSMLimitOff] : @"answered by us"];
        Class c = objc_getClass("SBSwitcherChamoisSettings");
        Method m = c ? class_getInstanceMethod(c, sel_registerName("maximumNumberOfAppsOnStage")) : NULL;
        if (m) [o appendFormat:@"; getter in %@%@, under ours %@, put back %d time(s)", DMSMLimitImageOf(method_getImplementation(m)), method_getImplementation(m) == (IMP)DMSMMaxAppsOnStage ? @" (ours)" : @"", gSMLimitUnder ?: @"-", gSMLimitRehooks];
        id root = DMCall(objc_getClass("SBAppSwitcherDomain"), @"rootSettings");
        id cs = [root respondsToSelector:NSSelectorFromString(@"chamoisSettings")] ? DMCall(root, @"chamoisSettings") : nil;
        if (cs && m && [DMSMSigOfMethod(m) isEqualToString:DMSMSigULL()]) [o appendFormat:@"; asked now: %llu", ((unsigned long long (*)(id, SEL))objc_msgSend)(cs, sel_registerName("maximumNumberOfAppsOnStage"))];
        id stage = DMSMFrontStage();
        NSDictionary *map = DMSMStageItemsMap(stage);
        NSMutableArray *w = [NSMutableArray array];
        for (id it in map) [w addObject:[NSString stringWithFormat:@"%@ %lld", DMSMKeyText(DMSMItemKey(it)), DMSMRoleOr(stage, it, -1)]];
        [o appendFormat:@"; stage on screen: %lu window(s) [%@]; engine %d", (unsigned long)map.count, [w componentsJoinedByString:@", "], DMSMEngine()];
        DMLog(o);
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[smlimit] failed: %@", e.reason]); }
}
#endif

// ---- Minimize keeps the other windows, one window per role (SMRoleRepair.h has the why and the rule; Mac test tools/test-smrolerepair.sh) ----
// Called from the finalize hook (StatusBar.x, %group SMEngine) for every transition context while our engine runs, after the desktop join and
// before SpringBoard builds the layout state from it. The previous windows are read from the context's previous layout state (its provider's
// current one, as -layoutState reads it; -finalize clears and recomputes both) -- not from -previousEntityForLayoutRole:, which SpringBoard fills
// only while it builds the layout state (-[SBLayoutStateManager layoutStateForApplicationTransitionContext:]). Read with the same checks as
// everything else; a refused read leaves the context as SpringBoard built it.
MSBD_STAGE_MODULE_SHARED NSString *gSMRemovingId = nil;   // (the window our own Minimize takes out, until the context that does it comes: DMSMNoteRemoving)
static long long gSMRemovingRole = 0;
MSBD_STAGE_MODULE_SHARED CFTimeInterval gSMRemovingAt = 0;
// DMSMWindowAction, right before it runs a window's own Minimize: which window (its scene identifier, as SpringBoard's layout elements name it),
// in which role of its stage (the context comes at once, or once the workspace's queue gets to it -- taken by the first context that shows it,
// or dropped after 2 s).
MSBD_STAGE_MODULE_SHARED void DMSMNoteRemoving(NSString *key, id stage) {   // (key: the window -- SMWindowKey.h; an app key: the app's newest window there)
    gSMRemovingId = nil; gSMRemovingRole = 0;
    if (!key.length || !DMSMEngine()) return;
    id it = DMSMItemFor(stage, key, nil);   // (that very window: the app's other windows keep their roles, M-2)
    if (!it) return;
    id u = DMCall(it, @"uniqueIdentifier");
    if (![u isKindOfClass:[NSString class]] || ![u length]) return;
    gSMRemovingRole = DMSMRoleOr(stage, it, 0);
    if (gSMRemovingRole <= 0) return;
    gSMRemovingId = [u copy];
    gSMRemovingAt = CACurrentMediaTime();
}
// The window a layout state has in a role (its element's identifier), nil when none; NO when it could not be read.
static BOOL DMSMStateWindowInRole(id state, long long role, NSString **out) {
    *out = nil;
    SEL ew = NSSelectorFromString(@"elementWithRole:");
    if (![state respondsToSelector:ew] || !DMSMSigOK(state, ew, DMSMSigObjLong(), "elementWithRole:")) return NO;
    id el = ((id (*)(id, SEL, long long))objc_msgSend)(state, ew, role);
    if (!el) return YES;
    SEL ui = NSSelectorFromString(@"uniqueIdentifier");
    if (![el respondsToSelector:ui] || !DMSMSigOK(el, ui, DMSMSigObj(), "uniqueIdentifier")) return NO;
    id u = ((id (*)(id, SEL))objc_msgSend)(el, ui);
    if ([u isKindOfClass:[NSString class]] && [u length]) *out = u;
    return YES;
}
// A workspace entity's identifier: the key SpringBoard's layout elements and their traits participants are matched by.
static NSString *DMSMEntityIdent(id e) {
    SEL sel = NSSelectorFromString(@"uniqueIdentifier");
    if (![e respondsToSelector:sel] || !DMSMSigOK(e, sel, DMSMSigObj(), "uniqueIdentifier")) return nil;
    id u = ((id (*)(id, SEL))objc_msgSend)(e, sel);
    return [u isKindOfClass:[NSString class]] && [u length] ? u : nil;
}
// ---- a window that moves between two displays (SMDisplayMove.h has SpringBoard's rule, 1.9.5.2) ----
// The windows such a request may name on ctx's display: the ones in its layout before (read from the previous layout state's elements, by the same
// identifiers SpringBoard compares) and the ones SpringBoard asks for itself (asked: @[role, entity] each). nil: no move between displays, every
// other rule as it was. Noted on the context the first time -- the roles are unset by then when a plan is written. What cannot be read is not
// taken for in sight: the window then comes alone, as SpringBoard built it.
static char kSMMoveMayKey;
MSBD_STAGE_MODULE_SHARED NSSet<NSString *> *DMSMMoveMay(id ctx, NSArray<NSArray *> *asked) {
    if (!ctx) return nil;
    NSSet<NSString *> *noted = objc_getAssociatedObject(ctx, &kSMMoveMayKey);
    if (noted) return noted;
    SEL rq = NSSelectorFromString(@"request"), cr = NSSelectorFromString(@"isCrossingDisplays");
    id req = [ctx respondsToSelector:rq] && DMSMSigOK(ctx, rq, DMSMSigObj(), "request") ? ((id (*)(id, SEL))objc_msgSend)(ctx, rq) : nil;
    if (!req) return nil;
    int crossing = [req respondsToSelector:cr] && DMSMSigOK(req, cr, DMSMSigBool(), "isCrossingDisplays") ? (((BOOL (*)(id, SEL))objc_msgSend)(req, cr) ? 1 : 0) : -1;
    if (!DMSMMoveIs(crossing, DMSMCtxLong(req, @"source", -1))) return nil;
    NSMutableSet<NSString *> *may = [NSMutableSet set];
    id state = DMSMHomePrevState(ctx);
    size_t n = 0; const long long *list = DMSMRepairRoleList(&n);
    for (size_t i = 0; state && i < n; i++) { NSString *u = nil; if (DMSMStateWindowInRole(state, list[i], &u) && u) [may addObject:u]; }
    NSUInteger before = may.count;
    for (NSArray *a in asked) { if (!DMSMIsEntity(a[1])) continue; NSString *u = DMSMEntityIdent(a[1]); if (u) [may addObject:u]; }   // (SpringBoard's own)
    if (asked) objc_setAssociatedObject(ctx, &kSMMoveMayKey, may, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    DMLog([NSString stringWithFormat:@"[smmove] a window moves between two displays: %lu window(s) in sight here before, %lu may be named", (unsigned long)before, (unsigned long)may.count]);
    return may;
}
// The desktop's windows (@[stage, item, attributes, key] each) that such a request may name stay in wins; NO: none of them.
static BOOL DMSMMoveInSight(NSMutableArray<NSArray *> *wins, NSSet<NSString *> *may) {
    NSMutableArray<NSArray *> *keep = [NSMutableArray array];
    for (NSArray *w in wins) { NSString *u = DMSMEntityIdent(w[1]); if (u && [may containsObject:u]) [keep addObject:w]; }   // (an item names its window as its entity does)
    [wins setArray:keep];
    return keep.count > 0;
}
// SpringBoard's own entities: empty (+[SBWorkspaceEntity entity] on SBEmptyWorkspaceEntity -- what a vacated role resolves to) and "the previous
// window of role r" (+[SBPreviousWorkspaceEntity entityWithPreviousLayoutRole:] -- what Minimize writes for every window it moves).
static id DMSMEmptyEntityNew(void) {
    Class c = objc_getClass("SBEmptyWorkspaceEntity");
    SEL s = NSSelectorFromString(@"entity");
    Method m = c ? class_getClassMethod(c, s) : NULL;
    if (!m || ![DMSMSigOfMethod(m) isEqualToString:DMSMSigObj()]) return nil;
    id e = nil;
    @try { e = ((id (*)(id, SEL))objc_msgSend)(c, s); } @catch (NSException *x) { e = nil; }
    return DMSMEntityFlag(e, @"isEmptyWorkspaceEntity") ? e : nil;
}
static id DMSMPreviousEntityNew(long long role) {
    Class c = objc_getClass("SBPreviousWorkspaceEntity");
    SEL s = NSSelectorFromString(@"entityWithPreviousLayoutRole:");
    Method m = c ? class_getClassMethod(c, s) : NULL;
    if (!m || ![DMSMSigOfMethod(m) isEqualToString:DMSMSigWithLong()]) return nil;
    id e = nil;
    @try { e = ((id (*)(id, SEL, long long))objc_msgSend)(c, s, role); } @catch (NSException *x) { e = nil; }
    SEL pr = NSSelectorFromString(@"previousLayoutRole");
    if (!DMSMEntityFlag(e, @"isPreviousWorkspaceEntity") || ![e respondsToSelector:pr] || !DMSMSigOK(e, pr, DMSMSigTime(), "previousLayoutRole")) return nil;
    return ((long long (*)(id, SEL))objc_msgSend)(e, pr) == role ? e : nil;
}
__attribute__((noinline)) MSBD_STAGE_MODULE_SHARED void DMSMRepairRoles(id ctx) {   // (noinline: its own range in the release crash map, test-crashstep)
    if (!ctx || !DMSMEngine()) return;
    BOOL removing = gSMRemovingId && CACurrentMediaTime() - gSMRemovingAt < 2.0;
    if (gSMRemovingId && !removing) { gSMRemovingId = nil; gSMRemovingRole = 0; }
    {   // (a background activation: SpringBoard builds it from the layout state as it is and reads no role -- nothing to put right, and the
        //  Minimize note stays for the context that does take the window out)
        SEL bg = NSSelectorFromString(@"isBackground");
        if ([ctx respondsToSelector:bg] && DMSMSigOK(ctx, bg, DMSMSigBool(), "isBackground") && ((BOOL (*)(id, SEL))objc_msgSend)(ctx, bg)) return;
    }
    SEL pls = NSSelectorFromString(@"previousLayoutState");
    if (![ctx respondsToSelector:pls] || !DMSMSigOK(ctx, pls, DMSMSigObj(), "previousLayoutState")) return;
    id state = ((id (*)(id, SEL))objc_msgSend)(ctx, pls);
    if (!state) return;   // (no layout state before this one: nothing on screen to keep)
    NSMutableArray<NSDictionary *> *slots = [NSMutableArray array];
    SEL prevRoleSel = NSSelectorFromString(@"previousLayoutRole");
    size_t nRoles = 0;
    const long long *list = DMSMRepairRoleList(&nRoles);   // (SpringBoard's own window roles: also after the engine's table fell back to four)
    long long top = 0;
    for (size_t i = 0; i < nRoles; i++) if (list[i] > top) top = list[i];
    for (size_t i = 0; i < nRoles; i++) {
        long long r = list[i];
        BOOL ok = NO;
        id e = DMSMCtxEntityForRole(ctx, r, &ok);
        NSString *was = nil;
        if (!ok || !DMSMStateWindowInRole(state, r, &was)) return;   // (refused: DMSMAPIFail said why; left as SpringBoard built it)
        NSMutableDictionary *s = [NSMutableDictionary dictionaryWithObject:@(r) forKey:@"r"];
        if (!e) s[@"k"] = @(DMSMSlotUnset);
        else if (DMSMEntityFlag(e, @"isPreviousWorkspaceEntity")) {
            if (![e respondsToSelector:prevRoleSel] || !DMSMSigOK(e, prevRoleSel, DMSMSigTime(), "previousLayoutRole")) return;
            long long to = ((long long (*)(id, SEL))objc_msgSend)(e, prevRoleSel);
            s[@"k"] = @(DMSMSlotPrev);
            s[@"to"] = @(to >= 1 && to <= MAX(top, 9LL) ? to : 0);   // (SBLayoutRoleUndefined -- "as it was" -- or anything else: no role named)
        } else if (DMSMIsEntity(e)) {
            NSString *ident = DMSMEntityIdent(e);
            if (!ident) return;
            s[@"k"] = @(DMSMSlotApp); s[@"id"] = ident;
        } else if (DMSMEntityFlag(e, @"isEmptyWorkspaceEntity")) s[@"k"] = @(DMSMSlotEmpty);
        else s[@"k"] = @(DMSMSlotOther);
        if (was) s[@"was"] = was;
        [slots addObject:s];
    }
    NSString *why = nil;
    NSDictionary<NSString *, NSArray<NSNumber *> *> *plan = DMSMRoleRepairPlan(slots, nRoles > 2 ? list[2] : 5, removing ? gSMRemovingRole : 0, removing ? gSMRemovingId : nil, &why);
    NSArray<NSNumber *> *keep = plan[@"keep"], *empty = plan[@"empty"];
    if (removing) {   // (taken by this context when it is the one that takes the window out: it names its role, or the repair empties it)
        NSDictionary *mine = nil;
        for (NSDictionary *s in slots) if ([s[@"r"] longLongValue] == gSMRemovingRole) mine = s;
        if (!mine || [mine[@"k"] intValue] != DMSMSlotUnset || [empty containsObject:@(gSMRemovingRole)]) { gSMRemovingId = nil; gSMRemovingRole = 0; }
    }
    // (a switcher gesture's own transition names every window of the stage it holds: a role emptied here would make another stage of it, which
    //  SpringBoard drops while the gesture still looks it up -- SMGestureHold.h. The "as it was" roles change nothing and stay.)
    if (empty.count && DMSMGestureCtx(ctx)) {
        DMLog([NSString stringWithFormat:@"[smroles] a switcher gesture's own transition: role(s) %@ left as SpringBoard built them (the gesture holds that stage)", [empty componentsJoinedByString:@", "]]);
        empty = @[];
    }
    if (!keep.count && !empty.count) {
        if (why) DMLog([NSString stringWithFormat:@"[smroles] left as SpringBoard built it: %@", why]);
        return;
    }
    if (!DMSMCtxCanWrite(ctx)) return;
    SEL setE = NSSelectorFromString(@"setEntity:forLayoutRole:");
    NSMutableArray<NSString *> *done = [NSMutableArray array];
    for (NSNumber *r in keep) {
        id e = DMSMPreviousEntityNew(r.longLongValue);
        if (!e) { DMSMAPIFail(@"Minimize keeps the other windows", [NSString stringWithFormat:@"no previous-window entity for role %@: left", r]); continue; }
        @try { ((void (*)(id, SEL, id, long long))objc_msgSend)(ctx, setE, e, r.longLongValue); [done addObject:[NSString stringWithFormat:@"%@ kept", r]]; }
        @catch (NSException *x) { DMSMAPIFail(@"Minimize keeps the other windows", [NSString stringWithFormat:@"role %@: %@", r, x.reason ?: @"exception"]); }
    }
    for (NSNumber *r in empty) {   // (a new empty entity for each role, as SpringBoard makes them: -setEntity:forLayoutRole: gives the entity its role)
        id none = DMSMEmptyEntityNew();
        if (!none) { DMSMAPIFail(@"one window, one role", @"SpringBoard's empty entity is not there: left"); break; }
        @try { ((void (*)(id, SEL, id, long long))objc_msgSend)(ctx, setE, none, r.longLongValue); [done addObject:[NSString stringWithFormat:@"%@ emptied", r]]; }
        @catch (NSException *x) { DMSMAPIFail(@"one window, one role", [NSString stringWithFormat:@"emptying role %@ failed: %@", r, x.reason ?: @"exception"]); }
    }
    if (!done.count) return;
    if (keep.count) DM_FEATURE_MARK("sm-minimize-keeps-windows");
    if (empty.count) DM_FEATURE_MARK("sm-one-role-per-window");
    DMLog([NSString stringWithFormat:@"[smroles] roles put right before SpringBoard reads the transition: %@ (%@)", [done componentsJoinedByString:@", "], why ?: @"?"]);
}
#if DEBUG
// Debug only: the inputs of the check that aborted (-[SBSwitcherController _orientationsForLayoutStateElements:withAssociatedParticipants:]),
// logged when they do not match -- the elements (role and identifier) and the participants' identifiers -- before Apple's own check runs.
static id (*o_SMOrientCheck)(id, SEL, id, id);
static id DMSMOrientCheck(id self, SEL _cmd, id elements, id participants) {
    @try {
        NSUInteger ne = [elements respondsToSelector:@selector(count)] ? [elements count] : 0, np = [participants respondsToSelector:@selector(count)] ? [participants count] : 0;
        if (ne != np) {
            NSMutableArray *els = [NSMutableArray array];
            for (id el in elements) [els addObject:[NSString stringWithFormat:@"%@ %@", DMCall(el, @"uniqueIdentifier") ?: @"?", [el respondsToSelector:NSSelectorFromString(@"layoutRole")] ? @(((long long (*)(id, SEL))objc_msgSend)(el, NSSelectorFromString(@"layoutRole"))) : @"?"]];
            NSArray *keys = [participants isKindOfClass:[NSDictionary class]] ? [(NSDictionary *)participants allKeys] : @[];
            DMLog([NSString stringWithFormat:@"[smroles] OUT OF SYNC: %lu elements [%@], %lu participants [%@]", (unsigned long)ne, [els componentsJoinedByString:@", "], (unsigned long)np, [keys componentsJoinedByString:@", "]]);
        }
    } @catch (NSException *e) {}
    return o_SMOrientCheck(self, _cmd, elements, participants);
}
MSBD_STAGE_MODULE_SHARED void DMSMHookOrientCheckDebug(void) {
    Class c = objc_getClass("SBSwitcherController");
    SEL s = NSSelectorFromString(@"_orientationsForLayoutStateElements:withAssociatedParticipants:");
    Method m = c ? class_getInstanceMethod(c, s) : NULL;
    if (!m || ![DMSMSigOfMethod(m) isEqualToString:DMSMSigObjObjObj()]) { DMLog(@"[smroles] debug: the orientation check is not as expected here (not watched)"); return; }
    MSHookMessageEx(c, s, (IMP)DMSMOrientCheck, (IMP *)&o_SMOrientCheck);
    DMLog(@"[smroles] debug: the layout state's elements and participants are watched (logged when they do not match)");
}
#endif
// ==== END SECTION: SMLimit.h ====
// ==== SECTION: SMHome.h ====
// SMHome.h -- the Stage Manager engine at Home: the windows stay on screen, like Aerial's and Zetsu's (sm-free, 4 Oct 2026). Included by StatusBar.x
// after SMLimit.h (every DMSM helper it uses is defined above that point; the few StatusBar.x calls into it are declared before their use).
//  A. Home keeps the windows (SMHomeRule.h has the why and the rule; Mac test tools/test-smhomerule.sh): the Home Screen transition is rewritten, as
//     it is finalized, into the desktop's windows in their roles; a full-screen window goes to the background. A person already on the Home Screen
//     behind the windows gets the Home Screen's own Home press (SBIconController -handleHomeButtonTap: an open folder, the App Library, jiggle mode,
//     Spotlight or the Today View close; the first page) and the windowed apps put their keyboard away -- as when the Home Screen is tapped (Aerial).
//  B. The Home Screen keeps its look behind the windows during a Home gesture (SpringBoard's gesture blurred it as if an app covered it), and (B2,
//     1.3.9) with Reduce Motion off the windows keep still during the gesture until it becomes the App Switcher -- they shrank with the finger.
//  C. After a respring the desktop comes back by itself.
// Optional rows (kSMNeeds, "windows stay at Home ...", "the Home Screen's own Home press ...", "the Home Screen stays sharp under a Home gesture ...",
// "windows keep still in a Home gesture ..."): a row missing or of another signature leaves that part as Apple has it (logged once, listed in the
// verdict); nothing else depends on them.
#include "SMHomeRule.h"

static BOOL gSMHomeOn = NO;                 // (A: every row there -- the Home rule runs while our engine does)
static BOOL gSMHomeTapOn = NO;              // (the Home Screen's own Home press is there)
static BOOL gSMHomeGestureOn = NO;          // (B: the gesture's blur answers replaced)
static CFTimeInterval gSMRealHomeUntil = 0; // (the fallback of a real Home: SpringBoard's Home press -- every Home transition until then is SpringBoard's)
// Each real Home of ours is numbered, and the transition context it builds carries its number (DMSMRealHomeGenOf): SMAfterHome.h ties the desktop's
// last window's removal to the end of exactly that Home -- not to whichever transition ends first (code review CR1). gSMRealHomeAskedGen: the
// number of the real Home asked for last -- the next number while it waits for a switcher gesture's end, 0 when SpringBoard's Home press stood in.
static NSUInteger gSMRealHomeGen = 0, gSMRealHomeAskedGen = 0;
static char kSMRealHomeGenKey;
static NSUInteger DMSMRealHomeGenOf(id ctx) {
    if (!ctx) return 0;
    NSNumber *n = objc_getAssociatedObject(ctx, &kSMRealHomeGenKey);
    if ([n isKindOfClass:[NSNumber class]]) return n.unsignedIntegerValue;
    // (a context SpringBoard made anew from our request: the number in the request's event label, "MSBDRealHome-<n>")
    SEL rq = NSSelectorFromString(@"request"), lb = NSSelectorFromString(@"eventLabel");
    id req = [ctx respondsToSelector:rq] && DMSMSigOK(ctx, rq, DMSMSigObj(), "request") ? ((id (*)(id, SEL))objc_msgSend)(ctx, rq) : nil;
    id label = [req respondsToSelector:lb] && DMSMSigOK(req, lb, DMSMSigObj(), "eventLabel") ? ((id (*)(id, SEL))objc_msgSend)(req, lb) : nil;
    if (![label isKindOfClass:[NSString class]] || ![label hasPrefix:@"MSBDRealHome-"]) return 0;
    NSInteger v = [[label substringFromIndex:13] integerValue];
    return v > 0 ? (NSUInteger)v : 0;
}
static NSSet<NSString *> *gSMSwitcherDesk;  // (the App Switcher on screen was opened from the desktop: its windows' identifiers)

// Our own Home that must stay a real Home: the desktop's last window minimized or closed (DMSMWindowAction; Minimize All Windows ends with it),
// 1.4's switch to an empty desktop. Asked for as a Home transition of OUR own: the Home Screen as the activating entity, as SpringBoard's own Home
// press builds it (__SBWorkspaceActivateSpringBoardWithResult: +[SBHomeScreenEntity entity] in -modifyApplicationContext:), with our event label,
// which the Home rule leaves as it is (DMSMHomeOurs; the desktop join does too). It used to be SpringBoard's simulated Home press with a 2 s "real
// Home" flag used up by the first Home transition: one press made TWO Home transitions 20 ms apart while the previous window's Minimize was still
// settling, and the second kept the last window on screen, marked minimized (Minimize All Windows, 1.3.8 logic test H-2); a system alert took the
// press for itself and no Home came at all. The press is left only as the fallback when SpringBoard does not take our request (then every Home in
// the next 2 s is SpringBoard's own).
// gSMHomeQuiet: with no animation of iPadOS's, for the last window that goes as a Genie (DMSMFlyHomeAsGenie). The zoom into the icon does not stand in the
// window's card but in a view of its own beside it (SBFluidSwitcherSpaceOverlayAccessoryView: a picture of the app that turns into its icon), so with the
// card out of sight it still flew beside the Genie (18.5, 25 Dec). As SpringBoard's own requests turn it off: the context's -setAnimationDisabled:.
MSBD_STAGE_MODULE_SHARED BOOL gSMHomeQuiet = NO;
MSBD_STAGE_MODULE_SHARED BOOL DMSMHomeCanBeQuiet(void) {
    return gSMHomeOn && [objc_getClass("SBWorkspaceApplicationSceneTransitionContext") instancesRespondToSelector:NSSelectorFromString(@"setAnimationDisabled:")];
}
static void DMSMHomeCtxQuiet(id ctx) {
    SEL s = NSSelectorFromString(@"setAnimationDisabled:");
    if (![ctx respondsToSelector:s] || !DMSMSigOK(ctx, s, DMSMSigVoidBool(), "setAnimationDisabled:")) return;
    ((void (*)(id, SEL, BOOL))objc_msgSend)(ctx, s, YES);
    DM_FEATURE_MARK("sm-home-quiet");
}
__attribute__((noinline)) static BOOL DMSMRequestRealHome(NSString *why) {   // (noinline: its own range in the release crash map)
    id home = DMCall(objc_getClass("SBHomeScreenEntity"), @"entity");
    if (!home || !DMSMEntityFlag(home, @"isHomeScreenEntity")) { DMSMAPIFail(@"a real Home", @"no Home Screen entity"); return NO; }
    id ws = DMCall(objc_getClass("SBMainWorkspace"), @"sharedInstance");
    SEL sel = NSSelectorFromString(@"requestTransitionWithBuilder:");
    if (!ws || ![ws respondsToSelector:sel] || !DMSMSigOK(ws, sel, DMSMSigRequest(), "requestTransitionWithBuilder:")) return NO;
    __block BOOL built = NO, wrote = NO;
    BOOL quiet = gSMHomeQuiet;   // (SpringBoard may run the builder later)
    NSUInteger gen = ++gSMRealHomeGen;   // (this Home's number: on its transition context, read at the transition's end -- SMAfterHome.h)
    void (^builder)(id) = ^(id req) {
        built = YES;
        SEL lab = NSSelectorFromString(@"setEventLabel:"), mod = NSSelectorFromString(@"modifyApplicationContext:");
        if (![req respondsToSelector:lab] || !DMSMSigOK(req, lab, DMSMSigVoidObj(), "setEventLabel:")) return;   // (unlabelled it would not be ours: not asked)
        if (![req respondsToSelector:mod] || !DMSMSigOK(req, mod, DMSMSigVoidObj(), "modifyApplicationContext:")) return;
        ((void (*)(id, SEL, id))objc_msgSend)(req, lab, [NSString stringWithFormat:@"MSBDRealHome-%lu", (unsigned long)gen]);   // (its number too: DMSMRealHomeGenOf)
        ((void (*)(id, SEL, id))objc_msgSend)(req, mod, ^(id ctx) {
            SEL setAct = NSSelectorFromString(@"setActivatingEntity:");
            if (![ctx respondsToSelector:setAct] || !DMSMSigOK(ctx, setAct, DMSMSigVoidObj(), "setActivatingEntity:")) return;
            @try { ((void (*)(id, SEL, id))objc_msgSend)(ctx, setAct, home); DMSMCtxMarkOurs(ctx); objc_setAssociatedObject(ctx, &kSMRealHomeGenKey, @(gen), OBJC_ASSOCIATION_RETAIN_NONATOMIC); wrote = YES; if (quiet) DMSMHomeCtxQuiet(ctx); } @catch (id e) {}
        });
    };
    @try {
        BOOL taken = ((BOOL (*)(id, SEL, id))objc_msgSend)(ws, sel, builder);
        DMLog([NSString stringWithFormat:@"[smhome] a real Home of our own (%@%@): taken %d, built %d, the Home Screen asked for %d", why ?: @"?", quiet ? @", without iPadOS's zoom" : @"", taken, built, wrote]);
        if (!taken) return NO;
        gSMRealHomeAskedGen = gen;   // (its transition will carry gen: also when SpringBoard runs the builder later)
        if (!built) return YES;   // (SpringBoard runs the builder later: our request stands -- a press as well would be a second Home)
        if (wrote) DM_FEATURE_MARK("sm-home-real-home");
        return wrote;
    } @catch (NSException *e) { DMSMAPIFail(@"a real Home", e.reason ?: @"exception"); return NO; }
}
// The same for another display (the TV): its desktop emptied by a transition on THAT display whose activating entity is the Home Screen's (or the
// empty workspace's), as the iPad's Home empties the iPad. 1.8.6: closing the TV desktop's last window brought Stage Manager's previous TV stage
// forward (an old hidden window) because the iPad's rule -- the Home Screen first, the close after -- had no TV equivalent.
__attribute__((noinline)) static BOOL DMSMRequestDisplayHome(id identity, NSString *why, BOOL emptyEntity) {
    if (!identity || DMSMIsMainIdentity(identity)) return NO;
    id ent = DMCall(objc_getClass(emptyEntity ? "SBEmptyWorkspaceEntity" : "SBHomeScreenEntity"), @"entity");
    if (!ent) { DMSMAPIFail(@"a TV Home", emptyEntity ? @"no empty workspace entity" : @"no Home Screen entity"); return NO; }
    id cfg = nil;
    for (UIScreen *sc in [UIScreen screens]) {
        id c = [sc respondsToSelector:NSSelectorFromString(@"displayConfiguration")] ? DMCall(sc, @"displayConfiguration") : nil;
        if (c && [DMCall(c, @"identity") isEqual:identity]) cfg = c;
    }
    id ws = DMCall(objc_getClass("SBMainWorkspace"), @"sharedInstance");
    SEL sel = NSSelectorFromString(@"requestTransitionWithOptions:displayConfiguration:builder:");
    if (!cfg || !ws || ![ws respondsToSelector:sel] || !DMSMSigOK(ws, sel, DMSMSigRequestOnDisplay(), "requestTransitionWithOptions:displayConfiguration:builder:")) return NO;
    __block BOOL built = NO, wrote = NO;
    void (^builder)(id) = ^(id req) {
        built = YES;
        SEL lab = NSSelectorFromString(@"setEventLabel:"), mod = NSSelectorFromString(@"modifyApplicationContext:");
        if (![req respondsToSelector:lab] || !DMSMSigOK(req, lab, DMSMSigVoidObj(), "setEventLabel:")) return;
        if (![req respondsToSelector:mod] || !DMSMSigOK(req, mod, DMSMSigVoidObj(), "modifyApplicationContext:")) return;
        ((void (*)(id, SEL, id))objc_msgSend)(req, lab, @"MSBDDisplayHome");
        ((void (*)(id, SEL, id))objc_msgSend)(req, mod, ^(id ctx) {
            SEL setAct = NSSelectorFromString(@"setActivatingEntity:");
            if (![ctx respondsToSelector:setAct] || !DMSMSigOK(ctx, setAct, DMSMSigVoidObj(), "setActivatingEntity:")) return;
            @try {
                ((void (*)(id, SEL, id))objc_msgSend)(ctx, setAct, ent); DMSMCtxMarkOurs(ctx); wrote = YES;
#if DEBUG
                SEL setMode = NSSelectorFromString(@"setRequestedUnlockedEnvironmentMode:");
                if (gDMSMDisplayHomeMode && DMSMSigOK(ctx, setMode, DMSMSigVoidLong(), "setRequestedUnlockedEnvironmentMode:")) ((void (*)(id, SEL, long long))objc_msgSend)(ctx, setMode, gDMSMDisplayHomeMode);
#endif
            } @catch (id e) {}
        });
    };
    @try {
        BOOL taken = ((BOOL (*)(id, SEL, unsigned long long, id, id))objc_msgSend)(ws, sel, 0ULL, cfg, builder);
        DMLog([NSString stringWithFormat:@"[smhome] a Home on the TV (%@, %@): taken %d, built %d, written %d", why ?: @"?", emptyEntity ? @"empty" : @"home", taken, built, wrote]);
        return taken && (!built || wrote);
    } @catch (NSException *e) { DMSMAPIFail(@"a TV Home", e.reason ?: @"exception"); return NO; }
}
MSBD_STAGE_MODULE_SHARED void DMSMGoHomeForReal(NSString *why) {
    // (while a switcher gesture's transaction runs, our Home request waits for its end like every other write of ours (SMGestureHold.h): a request
    //  of our own in the middle of it interrupts SpringBoard's gesture transition. Deferred, not refused: the user still gets the Home Screen --
    //  a Mac Switcher desktop with no window, the desktop's last window minimized or closed. GitHub PR #8)
    if (DMSMGestureLive()) {
        NSString *w = [why copy];
        DMLog([NSString stringWithFormat:@"[smhome] a real Home asked for (%@) while a switcher gesture's transition runs: it waits for its end", why ?: @"?"]);
        gSMRealHomeAskedGen = gSMRealHomeGen + 1;   // (the Home asked for at the gesture's end: the next number)
        DMSMAfterGestureUsers(@"a real Home", ^{ DMSMGoHomeForReal(w); });   // (the user's own: never dropped, one at a time -- logic test L3)
        return;
    }
    DMLog([NSString stringWithFormat:@"[smhome] a real Home asked for (%@): the windows go with it", why ?: @"?"]);
    if (gSMHomeOn && DMSMRequestRealHome(why)) return;
    gSMRealHomeAskedGen = 0;   // (no Home of ours: SpringBoard's own press below, unnumbered)
    gSMRealHomeUntil = CACurrentMediaTime() + 2.0;   // (the fallback: SpringBoard's own Home press, every Home transition of the next 2 s left as built)
    DMMinimize();
}

// ---- A. reading the transition and what is on screen (checked) ------------------------------------------------------------------------------------
// A layout state's environment (1 Home, 2 App Switcher, 3 application) and its stage; NO when it could not be read as expected.
MSBD_STAGE_MODULE_SHARED BOOL DMSMHomeStateOf(id state, long long *env, id *stage) {
    *env = 0; *stage = nil;
    if (!state) return NO;
    SEL e = NSSelectorFromString(@"unlockedEnvironmentMode"), a = NSSelectorFromString(@"appLayout");
    if (![state respondsToSelector:e] || !DMSMSigOK(state, e, DMSMSigTime(), "unlockedEnvironmentMode")) return NO;
    *env = ((long long (*)(id, SEL))objc_msgSend)(state, e);
    if ([state respondsToSelector:a] && DMSMSigOK(state, a, DMSMSigObj(), "appLayout")) { id s = ((id (*)(id, SEL))objc_msgSend)(state, a); if (DMSMIsStage(s)) *stage = s; }
    return YES;
}
MSBD_STAGE_MODULE_SHARED id DMSMHomePrevState(id ctx) {
    SEL pls = NSSelectorFromString(@"previousLayoutState");
    if (![ctx respondsToSelector:pls] || !DMSMSigOK(ctx, pls, DMSMSigObj(), "previousLayoutState")) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(ctx, pls);
}
static NSString *DMSMHomeItemIdent(id item) {
    SEL u = NSSelectorFromString(@"uniqueIdentifier");
    if (![item respondsToSelector:u] || !DMSMSigOK(item, u, DMSMSigObj(), "uniqueIdentifier")) return nil;
    id s = ((id (*)(id, SEL))objc_msgSend)(item, u);
    return [s isKindOfClass:[NSString class]] && [s length] ? s : nil;
}
// The stage's windows as the rule reads them (@{id, r, t, p}), and each identifier's item; nil when one could not be read whole.
static NSArray<NSDictionary *> *DMSMHomeDeskOf(id stage, NSMutableDictionary<NSString *, id> *byId) {
    NSDictionary *map = DMSMStageItemsMap(stage);
    if (!map) return nil;   // (not read as expected: DMSMStageItemsMap said why)
    NSMutableArray *out = [NSMutableArray array];
    for (id it in map) {
        NSString *ident = DMSMHomeItemIdent(it);
        long long r = 0, t = 0;
        if (!ident || !DMSMStageRoleOfItem(stage, it, &r) || !DMSMAttrLastInteractionTime(map[it], &t)) return nil;
        [out addObject:@{@"id": ident, @"r": @(r), @"t": @(t), @"p": @(DMSMAttrsFullScreen(map[it]) ? 2LL : (long long)DMSMPolicyOf(map[it]))}];   // (2: full screen in either of Stage Manager's forms)
        if (byId) byId[ident] = it;
    }
    return out;
}
// The stage of the desktop the App Switcher was opened from: the most recent stage on the iPad holding exactly those windows (Stage Manager makes a
// new stage object whenever one changes; the windows are what it is), less any closed in the App Switcher since (SMHomeRule.h DMSMSwitcherDeskStage).
static id DMSMHomeSwitcherStage(void) {
    if (!gSMSwitcherDesk.count) return nil;
    NSMutableArray *stages = [NSMutableArray array];
    NSMutableArray<NSSet<NSString *> *> *ids = [NSMutableArray array];
    NSMutableSet<NSString *> *live = [NSMutableSet set];
    for (id al in DMSMRecentStages()) {
        NSMutableSet *s = [NSMutableSet set];
        for (id it in DMSMStageItemsMap(al)) { NSString *i = DMSMHomeItemIdent(it); if (i) [s addObject:i]; }
        [live unionSet:s];
        if (!DMSMIsMainIdentity(DMSMStageDisplayIdentity(al))) continue;
        [stages addObject:al]; [ids addObject:s];
    }
    NSUInteger i = DMSMSwitcherDeskStage(gSMSwitcherDesk, ids, live);
    return i == NSNotFound ? nil : stages[i];
}
// The App Switcher's bookkeeping, after SpringBoard has finalized each transition (StatusBar.x's finalize hook, after %orig; the Home rule has read
// it before): where SpringBoard WENT decides -- the context's resulting layout state (-[SBWorkspaceApplicationSceneTransitionContext finalize] works
// it out and keeps it: -layoutState). The App Switcher opened from the desktop (application mode with windows -> the App Switcher): its windows are
// remembered; still in the App Switcher (SpringBoard's own transitions inside it): kept; anywhere else: forgotten (SMHomeRule.h DMSMSwitcherNote).
// By what was ASKED (environment 2 or not) the desktop was forgotten on SpringBoard's follow-up after a switcher gesture ("...FollowupRotation-N",
// no environment asked for): Home from an App Switcher opened by the Home gesture dropped the windows (1.3.8 logic test H-1).
__attribute__((noinline)) MSBD_STAGE_MODULE_SHARED void DMSMHomeNoteResult(id ctx) {   // (noinline: its own range in the release crash map, test-crashstep)
    if (!ctx || !gSMHomeOn || !DMSMFree()) return;
    if (!DMSMIsMainIdentity(DMCall(ctx, @"displayIdentity"))) return;   // (the iPad's own App Switcher only: a transition on the TV changes nothing here)
    SEL ls = NSSelectorFromString(@"layoutState");
    if (![ctx respondsToSelector:ls] || !DMSMSigOK(ctx, ls, DMSMSigObj(), "layoutState")) return;
    long long env = 0, prevEnv = 0; id stage = nil, prevStage = nil;
    if (!DMSMHomeStateOf(((id (*)(id, SEL))objc_msgSend)(ctx, ls), &env, &stage)) return;   // (not readable: as it was)
    if (!DMSMHomeStateOf(DMSMHomePrevState(ctx), &prevEnv, &prevStage)) prevEnv = 0;
    NSMutableSet<NSString *> *ids = [NSMutableSet set];
    BOOL window = NO;
    if (env == 2 && prevEnv == 3) {
        NSDictionary *map = DMSMStageItemsMap(prevStage);
        for (id it in map) { NSString *i = DMSMHomeItemIdent(it); if (i) [ids addObject:i]; if (!DMSMAttrsFullScreen(map[it])) window = YES; }
    }
    // (a switcher gesture's own first transition is no destination: its event label -- SMHomeRule.h DMSMSwitcherNote)
    id req = [ctx respondsToSelector:NSSelectorFromString(@"request")] && DMSMSigOK(ctx, NSSelectorFromString(@"request"), DMSMSigObj(), "request") ? DMCall(ctx, @"request") : nil;
    id label = [req respondsToSelector:NSSelectorFromString(@"eventLabel")] ? DMCall(req, @"eventLabel") : nil;
    if (![label isKindOfClass:[NSString class]]) label = nil;
    int note = DMSMSwitcherNote(env, prevEnv, window, label);
#if DEBUG
    BOOL provisional = note == 0 && [label isEqualToString:@"SBFluidSwitcherGesture"];
#endif
#if DEBUG
    if (DMTestFlag("/tmp/macstatusbar-debug") && (note > 0 || (note < 0 && gSMSwitcherDesk.count) || env == 2 || prevEnv == 2)) {
        DMLog([NSString stringWithFormat:@"[smhome] App Switcher bookkeeping: %lld from %lld (%@): %@", env, prevEnv, label ?: @"no label",
               note > 0 ? [NSString stringWithFormat:@"remembers the desktop's %lu window(s)", (unsigned long)ids.count] : (note < 0 ? (gSMSwitcherDesk.count ? @"forgets the desktop" : @"nothing remembered") : (provisional ? @"a gesture's first transition: keeps what it had" : @"keeps what it had"))]);
    }
#endif
    if (note > 0) gSMSwitcherDesk = ids;
    else if (note < 0) gSMSwitcherDesk = nil;
}
MSBD_STAGE_MODULE_SHARED BOOL DMSMHomeUILocked(void) { id m = DMSBManager("SBLockScreenManager"); return m && DMLockUp(m); }

// The Home Screen's own Home press (a person on the Home Screen behind the windows): what SpringBoard does for Home while it is on the Home Screen,
// which it no longer is in its own eyes (the windows keep it in application mode) -- and the windowed apps put their keyboard away.
static void DMSMHomePressAtHome(void) {
    DMSMDeskOutsideTouch();
    if (!gSMHomeTapOn) return;
    id ic = DMCall(objc_getClass("SBIconController"), @"sharedInstance");
    SEL tap = NSSelectorFromString(@"handleHomeButtonTap");
    if (!ic || ![ic respondsToSelector:tap] || !DMSMSigOK(ic, tap, DMSMSigVoid(), "handleHomeButtonTap")) return;
    @try { ((void (*)(id, SEL))objc_msgSend)(ic, tap); DM_FEATURE_MARK("sm-home-press-at-home"); }
    @catch (NSException *e) { DMSMAPIFail(@"handleHomeButtonTap", e.reason ?: @"exception"); }
}
// After every Home the rule kept the windows for: our own open menu, dialog or question closes (the Fit question applies its default, as for any
// close) and so does the Dock's Downloads panel -- Home closes transient things, and SpringBoard's front app (which closed them before: the panel on
// "the front app changed") no longer changes when the windows stay (iPad 2: the Downloads panel stayed open after Home). Then, for a person already
// on the Home Screen, the Home Screen's own press.
static void DMSMHomeAfterKeep(BOOL atHome) {
    if (gOverlay) { DMLog(@"[smhome] Home: our open menu or panel closes, as Home closes the Home Screen's own"); DMCloseOverlay(); }
    notify_post("com.besiktasliseba.dockmagnification/frontAppChanged");   // (the Dock's Downloads panel closes: DockMagnification listens to it)
    if (atHome) DMSMHomePressAtHome();
}

// ---- A. a switcher gesture's own Home (1.4.5, issue #7) -------------------------------------------------------------------------------------------
// The rewrite below makes the gesture end on the desktop's stage. With the same windows in the same roles that IS the stage the gesture holds (an
// equal stage: SpringBoard finds it again). Any other set -- a full-screen window going to the background, the roles closed up -- is a new stage
// that shares windows with the held one, which SpringBoard then drops while the gesture still looks it up (SMGestureHold.h): SpringBoard aborted
// (iPad 2 16.7.7, 13 Oct). Then SpringBoard's Home is left as it built it, and right after the gesture's transition the desktop's other windows
// are asked for as one stage, the full-screen window minimized -- where the rewrite would have left them.
MSBD_STAGE_MODULE_SHARED id DMSMHomeCurrentState(void);
__attribute__((noinline)) static NSSet<NSString *> *DMSMHomePinnedSet(NSArray<NSDictionary *> *windows, NSDictionary<NSString *, id> *byId) {
    if (!MSBD_PIN_HOME_SHIPPED || !windows.count || DMPinHomeSkipped()) return nil;
    NSMutableSet<NSString *> *out = nil;
    for (NSDictionary *w in windows) {
        NSString *ident = w[@"id"];
        id item = ident.length ? byId[ident] : nil;
        NSString *pk = item ? DMSMItemKey(item) : nil;
        if (pk.length && DMPinKeyKeepsAtHomeOnMain(pk)) {
            if (!out) out = [NSMutableSet set];
            [out addObject:ident];
        }
    }
    return out;
}
static BOOL DMSMHomeKeepsStage(NSDictionary *plan, NSArray<NSDictionary *> *windows) {
    if ([plan[@"away"] count] || [plan[@"hide"] count] || [plan[@"keep"] count] != windows.count) return NO;
    for (NSArray *k in plan[@"keep"]) {
        BOOL same = NO;
        for (NSDictionary *w in windows) if ([w[@"id"] isEqualToString:k[0]] && [w[@"r"] isEqual:k[1]]) { same = YES; break; }
        if (!same) return NO;
    }
    return YES;
}
static void DMSMHomeKeepAfterGesture(NSArray<NSArray *> *rows, id front, NSArray<NSString *> *awayKeys, id identity, BOOL folderPress) {
    if (!gSMHomeOn || !DMSMFree()) return;
    long long env = 0; id shown = nil;
    if (!DMSMHomeStateOf(DMSMHomeCurrentState(), &env, &shown) || env != 1 || DMSMHomeUILocked()) {
        DMLog([NSString stringWithFormat:@"[smhome] after the Home gesture: not on the Home Screen any more (environment %lld) -- the windows are left as they are", env]);
        return;
    }
    NSMutableArray<NSString *> *names = [NSMutableArray array];
    for (NSString *k in awayKeys) [names addObject:DMSMKeyText(k)];
    BOOL ok = DMSMRequestPlan(identity, YES, @"MSBDHomeKeep", rows, nil, front, YES);   // (whole: the window that went away is in no role of it)
    // (the full-screen window: minimized, back with its app -- only once the request is taken, and after it when it was queued: the mark stayed when
    //  the request failed, 1.4.5 logic test F4)
    NSArray<NSString *> *awayC = [awayKeys copy];
    void (^markAway)(void) = ^{ for (NSString *k in awayC) DMSMSetMinimized(k, YES); };
    if (ok && gSMRequestDeferred) DMSMAfterGesture(@"after keeping the windows at Home", markAway);
    else if (ok) markAway();
    DMLog([NSString stringWithFormat:@"[smhome] after the Home gesture: the desktop's %lu window(s) %@%@", (unsigned long)rows.count, ok ? @"stay over the Home Screen" : @"could not be asked for",
           names.count ? [NSString stringWithFormat:@" (%@ to the background)", [names componentsJoinedByString:@", "]] : @""]);
    if (ok) {
        DM_FEATURE_MARK("sm-home-keeps-windows-after-gesture");
        BOOL press = folderPress && DMHomeFolderOpenNow();
        if (!front && !press) DMSMDeskOutsideTouch();
        DMSMHomeAfterKeep(press);
    }
}

// ---- A removed app's window leaves the desktop (511; SMRoleRepair.h DMSMWindowIsOf / DMSMGoneWindowsPlan have the why and the rule, Mac test
// tools/test-smrolerepair.sh) ----------------------------------------------------------------------------------------------------------------------
// The apps removed since SpringBoard started and not installed again (SpringBoard's own notification names them; an update names none).
static NSMutableSet<NSString *> *gSMGoneApps = nil;
// What a role of a transition would hold, in the shape of SMRoleRepair.h; NO when it could not be read.
static BOOL DMSMSlotRead(id ctx, id state, long long r, NSMutableDictionary *s, id *entity) {
    BOOL ok = NO;
    id e = DMSMCtxEntityForRole(ctx, r, &ok);
    NSString *was = nil;
    if (!ok || (state && !DMSMStateWindowInRole(state, r, &was))) return NO;
    s[@"r"] = @(r);
    if (was) s[@"was"] = was;
    *entity = e;
    SEL prevRole = NSSelectorFromString(@"previousLayoutRole");
    if (!e) s[@"k"] = @(DMSMSlotUnset);
    else if (DMSMEntityFlag(e, @"isPreviousWorkspaceEntity")) {
        s[@"k"] = @(DMSMSlotPrev);
        if (![e respondsToSelector:prevRole] || !DMSMSigOK(e, prevRole, DMSMSigTime(), "previousLayoutRole")) return NO;
        long long to = ((long long (*)(id, SEL))objc_msgSend)(e, prevRole);
        s[@"to"] = @(to >= 1 && to <= 9 ? to : 0);
    } else if (DMSMIsEntity(e)) { NSString *i = DMSMEntityIdent(e); if (!i) return NO; s[@"k"] = @(DMSMSlotApp); s[@"id"] = i; }
    else s[@"k"] = @(DMSMEntityFlag(e, @"isEmptyWorkspaceEntity") ? DMSMSlotEmpty : DMSMSlotOther);
    return YES;
}
// Last in the finalize hook, after the desktop join and the role repair: whoever built this transition, no role names or keeps a window of a removed
// app. The others close up into the primary role; with none left the iPad goes to its Home Screen. Nothing at all until an app was removed.
__attribute__((noinline)) MSBD_STAGE_MODULE_SHARED void DMSMDropGoneWindows(id ctx) {   // (noinline: its own range in the release crash map)
    if (!ctx || !gSMGoneApps.count || !DMSMEngine()) return;
    SEL bg = NSSelectorFromString(@"isBackground"), pls = NSSelectorFromString(@"previousLayoutState");
    if ([ctx respondsToSelector:bg] && DMSMSigOK(ctx, bg, DMSMSigBool(), "isBackground") && ((BOOL (*)(id, SEL))objc_msgSend)(ctx, bg)) return;
    id act = [ctx respondsToSelector:NSSelectorFromString(@"activatingEntity")] ? DMCall(ctx, @"activatingEntity") : nil;
    long long requested = DMSMCtxLong(ctx, @"requestedUnlockedEnvironmentMode", 0);
    if (requested != 3 && DMSMEntityFlag(act, @"isHomeScreenEntity")) return;   // (going Home: no window of a stage is asked for)
    id state = [ctx respondsToSelector:pls] && DMSMSigOK(ctx, pls, DMSMSigObj(), "previousLayoutState") ? ((id (*)(id, SEL))objc_msgSend)(ctx, pls) : nil;
    size_t n = 0;
    const long long *list = DMSMRepairRoleList(&n);
    NSMutableArray<NSDictionary *> *slots = [NSMutableArray array];
    NSMutableDictionary<NSNumber *, id> *entities = [NSMutableDictionary dictionary];
    for (size_t i = 0; i < n; i++) {
        NSMutableDictionary *s = [NSMutableDictionary dictionary]; id e = nil;
        if (!DMSMSlotRead(ctx, state, list[i], s, &e)) return;   // (refused: DMSMAPIFail said why)
        if (e) entities[s[@"r"]] = e;
        [slots addObject:s];
    }
    // (an app that is there and is being opened: it is never turned away -- its window, or nothing is touched when it can't be read)
    BOOL app = DMSMIsEntity(act), actGone = app && DMSMWindowIsOf(DMSMEntityIdent(act), gSMGoneApps);
    NSString *opening = app && !actGone ? DMSMEntityIdent(act) : nil;
    if (app && !actGone && !opening) return;
    NSDictionary *plan = DMSMGoneWindowsPlan(slots, gSMGoneApps, opening);
    if (!plan || !DMSMCtxCanWrite(ctx)) return;
    SEL setE = NSSelectorFromString(@"setEntity:forLayoutRole:"), setAct = NSSelectorFromString(@"setActivatingEntity:"), setMode = NSSelectorFromString(@"setRequestedUnlockedEnvironmentMode:");
    BOOL canAct = [ctx respondsToSelector:setAct] && DMSMSigOK(ctx, setAct, DMSMSigVoidObj(), "setActivatingEntity:");
    BOOL home = [plan[@"home"] boolValue] && requested != 2 && !opening;   // (the App Switcher stays asked for)
    id first = nil;   // (the window that moves into the primary role: read before its own role is emptied)
    NSNumber *from = plan[@"first"], *opens = plan[@"opens"];
    if (from) {
        id e = entities[from];
        first = DMSMIsEntity(e) ? e : nil;
        if (!first) {
            long long to = 0;
            for (NSDictionary *s in slots) if ([s[@"r"] isEqual:from]) to = [s[@"to"] longLongValue];
            first = DMSMPreviousEntityNew(to > 0 ? to : from.longLongValue);
        }
    } else if (home) {
        first = DMCall(objc_getClass("SBHomeScreenEntity"), @"entity");
        if (!DMSMEntityFlag(first, @"isHomeScreenEntity") || !canAct || ![ctx respondsToSelector:setMode] || !DMSMSigOK(ctx, setMode, DMSMSigVoidLong(), "setRequestedUnlockedEnvironmentMode:")) { home = NO; first = nil; }
    }
    @try {
        for (NSNumber *r in plan[@"empty"]) {
            id none = DMSMEmptyEntityNew();
            if (!none) { DMSMAPIFail(@"a removed app's window", @"SpringBoard's empty entity is not there: left"); return; }
            ((void (*)(id, SEL, id, long long))objc_msgSend)(ctx, setE, none, r.longLongValue);
        }
        if (opens) {   // (writing an entity into a role takes it out of "activating", read on 18.5: named there again)
            ((void (*)(id, SEL, id, long long))objc_msgSend)(ctx, setE, act, opens.longLongValue);
            if (canAct) ((void (*)(id, SEL, id))objc_msgSend)(ctx, setAct, act);
        }
        if (home) ((void (*)(id, SEL, long long))objc_msgSend)(ctx, setMode, 1);
        if (first) ((void (*)(id, SEL, id, long long))objc_msgSend)(ctx, setE, first, 1);
        if (home) ((void (*)(id, SEL, id))objc_msgSend)(ctx, setAct, first);
        else if (actGone && canAct) ((void (*)(id, SEL, id))objc_msgSend)(ctx, setAct, DMSMIsEntity(first) ? first : nil);
    } @catch (NSException *x) { DMSMAPIFail(@"a removed app's window", x.reason ?: @"exception"); return; }
    DM_FEATURE_MARK("sm-removed-app-window");
    DMLog([NSString stringWithFormat:@"[smgone] a transition named a removed app's window: role(s) %@ emptied%@%@%@", [plan[@"empty"] componentsJoinedByString:@", "],
        opens ? [NSString stringWithFormat:@", the app being opened in role %@", opens] : @"",
        from ? [NSString stringWithFormat:@", the window of role %@ in front", from] : @"", home ? @", no window left: the Home Screen" : @""]);
}
// Right after an app was removed: its window goes from the desktop the iPad shows, as on a Mac an app put in the Trash and quit leaves no window. The
// others stay in their places; the desktop's last window goes to the Home Screen.
__attribute__((noinline)) static void DMSMRemovedAppsLeave(void) {   // (noinline: its own range in the release crash map)
    if (!gSMGoneApps.count || !DMSMFree()) return;
    long long env = 0; id stage = nil;
    id state = DMSMHomeCurrentState();
    if (!DMSMHomeStateOf(state, &env, &stage) || env != 3) return;
    NSDictionary *map = stage ? DMSMStageItemsMap(stage) : nil;
    NSMutableArray *left = [NSMutableArray array];
    NSUInteger gone = 0;
    size_t nr = 0; const long long *rl = DMSMRepairRoleList(&nr);
    for (size_t i = 0; i < nr; i++) { NSString *w = nil; if (DMSMStateWindowInRole(state, rl[i], &w) && DMSMWindowIsOf(w, gSMGoneApps)) gone++; }   // (SpringBoard's own list: its stage may name another one by now)
    for (id it in map) { if (DMSMWindowIsOf(DMSMHomeItemIdent(it), gSMGoneApps)) gone++; else [left addObject:it]; }
    if (!gone) return;
    DM_FEATURE_MARK("sm-removed-app-leaves");
    if (left.count) {
        [left sortUsingComparator:^NSComparisonResult(id a, id b) { return [@(DMSMRoleOr(stage, a, 99)) compare:@(DMSMRoleOr(stage, b, 99))]; }];
        size_t n = 0; const long long *list = DMSMRepairRoleList(&n);
        NSMutableArray<NSArray *> *plan = [NSMutableArray array];
        id front = nil; long long newest = 0;
        for (NSUInteger i = 0; i < left.count && i < n; i++) {
            id e = DMSMEntityForStageItem(stage, left[i]), a = map[left[i]]; long long t = 0;
            if (!e || !DMSMAttrLastInteractionTime(a, &t)) { plan = nil; break; }
            [plan addObject:@[e, @(list[i]), a]];
            if (!front || t > newest) { front = e; newest = t; }
        }
        BOOL asked = plan.count && DMSMRequestPlan(nil, YES, @"MSBDAppRemoved", plan, DMSMNewWindowRoles(), front, YES);
        DMLog([NSString stringWithFormat:@"[smgone] a removed app's window leaves the desktop, %lu stay(s): %@", (unsigned long)left.count, asked ? @"asked" : @"NOT asked"]);
        return;
    }
    DMLog(@"[smgone] the desktop's last window was a removed app's: the Home Screen");
    DMSMGoHomeForReal(@"the desktop's last window was a removed app's");
}
MSBD_STAGE_MODULE_SHARED void DMSMWatchRemovedApps(void) {   // (once, with the engine)
    static BOOL done = NO;
    if (done) return;
    done = YES;
    gSMGoneApps = [NSMutableSet set];
    [[NSNotificationCenter defaultCenter] addObserverForName:@"SBInstalledApplicationsDidChangeNotification" object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *note) {
        NSDictionary *u = note.userInfo;
        NSSet<NSString *> *(^ids)(NSString *) = ^NSSet<NSString *> *(NSString *name) {   // (a set or an array of names, whichever this iPadOS sends)
            id v = u[[NSString stringWithFormat:@"SBInstalledApplications%@BundleIDs", name]];
            NSMutableSet *s = [NSMutableSet set];
            if ([v isKindOfClass:[NSSet class]] || [v isKindOfClass:[NSArray class]]) for (id b in v) if ([b isKindOfClass:[NSString class]]) [s addObject:b];
            return s;
        };
        NSSet *removed = ids(@"Removed");
        [gSMGoneApps unionSet:removed];
        for (NSString *back in @[@"Added", @"Replaced", @"Updated"]) [gSMGoneApps minusSet:ids(back)];
        if (removed.count && DMTestFlag("/tmp/msb-smgone-guardonly")) { DMLog(@"[smgone] test: the watcher stands aside, only the check of each transition"); return; }   // (DMTestFlag: never in a release build)
        if (removed.count) dispatch_async(dispatch_get_main_queue(), ^{ @try { DMSMRemovedAppsLeave(); } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[smgone] failed: %@", e.reason]); } });
    }];
}

// ---- A. the rule's rewrite ---------------------------------------------------------------------------------------------------------------------
// Called first in the finalize hook (StatusBar.x, %group SMEngine), for every transition context while our engine runs. Cheap unless the transition
// is SpringBoard's Home (its activating entity is the Home Screen).
__attribute__((noinline)) MSBD_STAGE_MODULE_SHARED void DMSMHomeKeepsDesktop(id ctx) {   // (noinline: its own range in the release crash map, test-crashstep)
    if (!ctx || !gSMHomeOn || !DMSMFree()) return;
    // (a Guided Access session: SpringBoard's transitions stay as Guided Access has them, as the desktop join does -- 1.3.8 logic test L-3)
    if (MSBDGuidedAccessActive()) return;
    id act = [ctx respondsToSelector:NSSelectorFromString(@"activatingEntity")] ? DMCall(ctx, @"activatingEntity") : nil;
    if (!DMSMEntityFlag(act, @"isHomeScreenEntity")) return;   // (not SpringBoard's Home: cheap way out for every other transition)
    long long requested = DMSMCtxLong(ctx, @"requestedUnlockedEnvironmentMode", 0);
    long long prevEnv = 0; id prevStage = nil;
    id prev = DMSMHomePrevState(ctx);
    if (!DMSMHomeStateOf(prev, &prevEnv, &prevStage)) prevEnv = 0;
    int flags = 0;
    if (DMSMCtxIsOurs(ctx)) flags |= DMSMHomeOurs;
    if (CACurrentMediaTime() < gSMRealHomeUntil) flags |= DMSMHomeRealHome;   // (the press fallback: every Home of its 2 s -- one press can make two)
    id identity = DMCall(ctx, @"displayIdentity");
    if (!DMSMIsMainIdentity(identity)) flags |= DMSMHomeNotMain;
    SEL bg = NSSelectorFromString(@"isBackground");
    if ([ctx respondsToSelector:bg] && DMSMSigOK(ctx, bg, DMSMSigBool(), "isBackground") && ((BOOL (*)(id, SEL))objc_msgSend)(ctx, bg)) flags |= DMSMHomeBackground;
    if (DMSMHomeUILocked()) flags |= DMSMHomeLocked;
    SEL rem = NSSelectorFromString(@"entitiesWithRemovalContexts");
    id removals = [ctx respondsToSelector:rem] && DMSMSigOK(ctx, rem, DMSMSigObj(), "entitiesWithRemovalContexts") ? ((id (*)(id, SEL))objc_msgSend)(ctx, rem) : nil;
    if ([removals isKindOfClass:[NSArray class]] && [removals count]) flags |= DMSMHomeRemoval;
    size_t nRoles = 0;
    const long long *roles = DMSMRepairRoleList(&nRoles);   // (SpringBoard's own window roles: 1, 2, 5-9 on 16.7.7)
    for (size_t i = 0; i < nRoles; i++) {
        BOOL ok = NO;
        id e = DMSMCtxEntityForRole(ctx, roles[i], &ok);
        if (!ok) return;   // (refused: DMSMAPIFail said why)
        if (DMSMIsEntity(e)) flags |= DMSMHomeRolesSet;
    }
    // The desktop it leaves: the stage on screen (application mode), or the one the App Switcher was opened from.
    id desk = nil;
    if (prevEnv == 3) desk = prevStage;
    else if (prevEnv == 2) { desk = DMSMHomeSwitcherStage(); if (desk) flags |= DMSMHomeSwitcherDesk; }
    NSMutableDictionary<NSString *, id> *byId = [NSMutableDictionary dictionary];
    NSArray<NSDictionary *> *windows = desk ? DMSMHomeDeskOf(desk, byId) : @[];
    BOOL showsDesk = prevEnv == 3 && desk && windows.count;
    id req = [ctx respondsToSelector:NSSelectorFromString(@"request")] && DMSMSigOK(ctx, NSSelectorFromString(@"request"), DMSMSigObj(), "request") ? DMCall(ctx, @"request") : nil;
    id label = [req respondsToSelector:NSSelectorFromString(@"eventLabel")] ? DMCall(req, @"eventLabel") : nil;
    long long source = [req respondsToSelector:NSSelectorFromString(@"source")] ? DMSMCtxLong(req, @"source", -1) : -1;
    NSString *what = [NSString stringWithFormat:@"%@ source %lld, from environment %lld, %lu window(s)", [label isKindOfClass:[NSString class]] ? label : @"no label", source, prevEnv, (unsigned long)windows.count];
    if (!windows) { DMLog([NSString stringWithFormat:@"[smhome] Home (%@): the desktop could not be read -- Home as SpringBoard built it", what]); return; }
    // (Home Minimizes Windows: the user's Home takes the windows with it -- never our own simulated press, DMMinimize, a full-screen app sent away,
    //  nor Cmd-H's: a Home from the keyboard keeps the windows as before, StatusBar.x DMHomeFromKeys. As it applies to this Home: with Adapt to
    //  Trackpad & Mouse and a trackpad or mouse connected, the windows stay -- asked last, never for our own Home or the keyboard's, 1.8.8.1)
    if (!DMHomeIsOurs() && !DMHomeFromKeys() && DMHomeAdaptMinimizes(NULL)) flags |= DMSMHomeHide;
    NSSet<NSString *> *pinnedIds = (flags & DMSMHomeHide) ? DMSMHomePinnedSet(windows, byId) : nil;
    NSString *why = nil;
    NSDictionary *plan = pinnedIds.count ? DMSMHomePlanPinned(windows, roles, nRoles, flags, requested, prevEnv, showsDesk, pinnedIds, &why)
                                         : DMSMHomePlan(windows, roles, nRoles, flags, requested, prevEnv, showsDesk, &why);
    if (!plan) {
        DMLog([NSString stringWithFormat:@"[smhome] Home (%@): as SpringBoard built it -- %@", what, why]);
        // (Mac Switcher desktops: a desktop of a full-screen window alone goes Home as Apple has it, and that window goes to the background as a
        //  full-screen window does from a desktop with windows below (marked minimized for the joins, back with its app). The desktop's records still
        //  named it: the next app opened there joined it and brought it back full screen behind the new window, and so did a switch back to that
        //  desktop and the restore after a respring -- the 1.3.8 logic test's H-3 on the Mac Switcher's own path, which joins by its records, not by
        //  StatusBar.x DMSMDesktopFor. As with Aerial's Mac Switcher, Home takes a full-screen app off its desktop.)
        if ([why isEqualToString:kDMSMHomeOnlyFullScreen] && DMMSWForMain() && DMMSWMulti()) {   // (1.8.7: the iPad's desktops; none while another display's session runs)
            NSMutableArray<NSString *> *away = [NSMutableArray array];
            for (NSDictionary *w in windows) { NSString *k = DMSMItemKey(byId[w[@"id"]]); if (k.length) { DMSMSetMinimized(k, YES); [away addObject:DMSMKeyText(k)]; } }   // (each window by its key, as below)
            if (away.count) DMLog([NSString stringWithFormat:@"[smhome] Home: %@ to the background (Mac Switcher desktops: no longer one of %@'s windows)", [away componentsJoinedByString:@", "], DMMSWDeskName(gMSWCur)]);
        }
        return;
    }
    if (plan[@"hide"]) {   // (Home Minimizes Windows: Home as SpringBoard built it -- the stage goes, Apple's way -- and each window is a minimized one,
        // back with its own app or from the Dock, the others staying away: the joins, the restore after a respring and the Mac Switcher leave
        // minimized windows out, SMWindowKey.h's keys, as the yellow light's)
        if (!plan[@"keep"]) {
            NSMutableArray<NSString *> *names = [NSMutableArray array];
            for (NSString *ident in plan[@"hide"]) { NSString *k = DMSMItemKey(byId[ident]); if (k.length) { DMSMSetMinimized(k, YES); [names addObject:DMSMKeyText(k)]; } }
            DM_FEATURE_MARK("sm-home-minimizes-windows");
            DMLog([NSString stringWithFormat:@"[smhome] Home (%@): the windows go with it -- %@ (%@ minimized)", what, why, [names componentsJoinedByString:@", "]]);
            // (our open menu and the Downloads panel close, as at every Home; a Home Screen folder the person was looking at behind the windows closes with
            //  this one Home too, as with the other engines and with the switch off: the Home Screen's own press, only while that folder is still open --
            //  with nothing of the Home Screen's open the press would go to the first page, which Apple's Home from an app does not. SMHomeRule.h
            //  DMSMHomePressesAtHome, L43)
            BOOL pressAtHome = DMSMHomePressesAtHome(plan, prevEnv, gHomeFolder.showing);
            dispatch_async(dispatch_get_main_queue(), ^{
                BOOL press = pressAtHome && DMHomeFolderOpenNow();
                if (pressAtHome) DMLog(press ? @"[smhome] Home: the folder open behind the windows closes with it (the Home Screen's own press)" : @"[smhome] Home: the folder behind the windows has closed already -- no press");
                DMSMHomeAfterKeep(press);
            });
            return;
        }
    }
    // The plan in SpringBoard's terms: each window's own entity (its scene -- two windows of one app are two), its attributes as they are on screen.
    id mainIdentity = identity ?: DMSMIdentityOfScreen([UIScreen mainScreen]);
    NSMutableArray<NSArray *> *rows = [NSMutableArray array];
    BOOL wantsFront = plan[@"front"] != nil;
    id frontEntity = nil;
    for (NSArray *k in plan[@"keep"]) {
        id item = byId[k[0]];
        id e = DMSMEntityForItem(item, mainIdentity);
        id a = DMSMStageItemsMap(desk)[item];
        if (!e || !a) { DMLog([NSString stringWithFormat:@"[smhome] Home (%@): %@ could not be planned -- Home as SpringBoard built it", what, k[0]]); return; }
        [rows addObject:@[e, k[1], a]];
        if (wantsFront && [k[0] isEqualToString:plan[@"front"]]) frontEntity = e;
    }
    NSString *bad = nil;
    if ((wantsFront && !frontEntity) || !DMSMPlanValid(rows, nil, &bad)) { DMSMAPIFail(@"windows stay at Home", [NSString stringWithFormat:@"plan refused, Home as SpringBoard built it (%@)", bad ?: @"no front window"]); return; }
    if (DMSMGestureCtx(ctx) && !DMSMHomeKeepsStage(plan, windows)) {   // (a switcher gesture's own Home that would make another stage: above)
        NSMutableArray<NSString *> *awayKeys = [NSMutableArray array];
        for (NSString *ident in plan[@"away"]) { NSString *k = DMSMItemKey(byId[ident]); if (k.length) [awayKeys addObject:k]; }
        for (NSString *ident in plan[@"hide"]) { NSString *k = DMSMItemKey(byId[ident]); if (k.length) [awayKeys addObject:k]; }
        NSArray<NSArray *> *keepRows = [rows copy];
        BOOL folderPress = plan[@"hide"] != nil && DMSMHomePressesAtHome(plan, prevEnv, gHomeFolder.showing);
        DMLog([NSString stringWithFormat:@"[smhome] Home (%@): a switcher gesture's own Home -- as SpringBoard built it while the gesture holds the desktop's stage; %@ right after it", what, why]);
        DMSMAfterGestureOnce(@"Home: the desktop's windows", ^{ DMSMHomeKeepAfterGesture(keepRows, frontEntity, awayKeys, mainIdentity, folderPress); });
        return;
    }
    // Written as one: the mode (application), the front app (the window in front), the windows in their roles with their attributes (DMSMWritePlan:
    // also marks the context ours and the front window frontmost), every other window role emptied (a role left unset keeps the window it had --
    // the full-screen window that leaves would stay). Any failure puts SpringBoard's Home back as it was.
    SEL setMode = NSSelectorFromString(@"setRequestedUnlockedEnvironmentMode:"), setAct = NSSelectorFromString(@"setActivatingEntity:"), setE = NSSelectorFromString(@"setEntity:forLayoutRole:");
    if (!DMSMCtxCanWrite(ctx) || !DMSMSigOK(ctx, setMode, DMSMSigVoidLong(), "setRequestedUnlockedEnvironmentMode:") || !DMSMSigOK(ctx, setAct, DMSMSigVoidObj(), "setActivatingEntity:")) return;
    NSMutableArray<NSNumber *> *emptied = [NSMutableArray array];
    void (^backToHome)(void) = ^{
        @try { ((void (*)(id, SEL, long long))objc_msgSend)(ctx, setMode, requested); } @catch (id x) {}
        @try { ((void (*)(id, SEL, id))objc_msgSend)(ctx, setAct, act); } @catch (id x) {}
        for (NSNumber *r in emptied) @try { ((void (*)(id, SEL, id, long long))objc_msgSend)(ctx, setE, nil, r.longLongValue); } @catch (id x) {}
        SEL fm = NSSelectorFromString(@"_setRequestedFrontmostEntity:");   // (DMSMWritePlan named our front window frontmost: no longer)
        if ([ctx respondsToSelector:fm] && DMSMSigOK(ctx, fm, DMSMSigVoidObj(), "_setRequestedFrontmostEntity:")) @try { ((void (*)(id, SEL, id))objc_msgSend)(ctx, fm, nil); } @catch (id x) {}
        objc_setAssociatedObject(ctx, &kSMOwnCtxKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (nor is the context ours: DMSMWritePlan marked it -- L-2)
    };
    @try {
        ((void (*)(id, SEL, long long))objc_msgSend)(ctx, setMode, 3);
        ((void (*)(id, SEL, id))objc_msgSend)(ctx, setAct, frontEntity);
    } @catch (NSException *x) { backToHome(); DMSMAPIFail(@"windows stay at Home", [NSString stringWithFormat:@"%@: Home as SpringBoard built it", x.reason ?: @"exception"]); return; }
    if (!DMSMWritePlan(ctx, rows, frontEntity)) { backToHome(); DMLog([NSString stringWithFormat:@"[smhome] Home (%@): writing the windows failed -- Home as SpringBoard built it", what]); return; }
    for (NSNumber *r in plan[@"empty"]) {
        id none = DMSMEmptyEntityNew();   // (a new one per role, as SpringBoard makes them)
        BOOL ok = none != nil;
        if (ok) { @try { ((void (*)(id, SEL, id, long long))objc_msgSend)(ctx, setE, none, r.longLongValue); [emptied addObject:r]; } @catch (NSException *x) { ok = NO; } }
        if (!ok) {
            for (NSArray *row in rows) @try { ((void (*)(id, SEL, id, long long))objc_msgSend)(ctx, setE, nil, [row[1] longLongValue]); } @catch (id y) {}
            backToHome();
            DMSMAPIFail(@"windows stay at Home", [NSString stringWithFormat:@"emptying role %@ failed: Home as SpringBoard built it", r]);
            return;
        }
    }
    NSMutableArray<NSString *> *awayNames = [NSMutableArray array];
    for (NSString *ident in plan[@"away"]) {   // (the full-screen app went to the background: a minimized window to the joins, back with its app)
        NSString *k = DMSMItemKey(byId[ident]);   // (that window: the app's other windows stay windows, M-2)
        if (k.length) { DMSMSetMinimized(k, YES); [awayNames addObject:DMSMKeyText(k)]; }
    }
    for (NSString *ident in plan[@"hide"]) {
        NSString *k = DMSMItemKey(byId[ident]);
        if (k.length) { DMSMSetMinimized(k, YES); [awayNames addObject:DMSMKeyText(k)]; }
    }
    if ([plan[@"hide"] count]) DM_FEATURE_MARK("sm-home-minimizes-windows");
    DM_FEATURE_MARK("sm-home-keeps-windows");
    DMLog([NSString stringWithFormat:@"[smhome] Home (%@): the windows stay over the Home Screen -- %@%@", what, why,
           awayNames.count ? [NSString stringWithFormat:@" (%@ to the background)", [awayNames componentsJoinedByString:@", "]] : @""]);
    BOOL pressAtHome = DMSMHomePressesAtHome(plan, prevEnv, gHomeFolder.showing);   // (SMHomeRule.h: the same rule as for the windows that go)
    BOOL hasHide = plan[@"hide"] != nil;
    dispatch_async(dispatch_get_main_queue(), ^{
        BOOL press = hasHide ? (pressAtHome && DMHomeFolderOpenNow()) : pressAtHome;
        if (!wantsFront && !press) DMSMDeskOutsideTouch();
        DMSMHomeAfterKeep(press);
    });
}

// KeyPilot's Home on the Stage Manager engine: unpinned windows on the shown stage minimize, pinned ones stay in closed-up roles with keyboard to Home.
__attribute__((noinline)) static void DMSMMinimizeUnpinnedForHome(NSString *why) {
    id stage = DMSMIPadStageShown();
    NSMutableDictionary<NSString *, id> *byId = [NSMutableDictionary dictionary];
    NSArray<NSDictionary *> *windows = stage ? DMSMHomeDeskOf(stage, byId) : @[];
    NSSet<NSString *> *pinnedIds = windows.count ? DMSMHomePinnedSet(windows, byId) : nil;
    if (pinnedIds.count) {
        size_t nRoles = 0;
        const long long *roles = DMSMRepairRoleList(&nRoles);
        NSString *planWhy = nil;
        NSDictionary *plan = DMSMHomePlanPinned(windows, roles, nRoles, DMSMHomeHide, 1, 3, windows.count > 0, pinnedIds, &planWhy);
        if (plan[@"keep"]) {
            id mainIdentity = DMSMIdentityOfScreen([UIScreen mainScreen]);
            NSArray<NSString *> *hideIds = plan[@"hide"];
            if (!hideIds.count) {
                DMLog([NSString stringWithFormat:@"[winapi] %@: Home, only pinned windows on screen -- nothing minimized", why]);
                DMSMDeskOutsideTouch();
                dispatch_async(dispatch_get_main_queue(), ^{ DMSMHomeAfterKeep(NO); });
                return;
            }
            NSMutableArray<NSArray *> *rows = [NSMutableArray array];
            BOOL rowsOK = YES;
            for (NSArray *k in plan[@"keep"]) {
                id item = byId[k[0]];
                id e = DMSMEntityForItem(item, mainIdentity);
                id a = DMSMStageItemsMap(stage)[item];
                if (!e || !a) { rowsOK = NO; break; }
                [rows addObject:@[e, k[1], a]];
            }
            if (rowsOK && DMSMRequestPlan(mainIdentity, YES, @"MSBDHomeKeep", rows, nil, nil, YES)) {
                NSMutableArray<NSString *> *names = [NSMutableArray array];
                for (NSString *ident in hideIds) {
                    NSString *k = DMSMItemKey(byId[ident]);
                    if (k.length) { DMSMSetMinimized(k, YES); [names addObject:DMSMKeyText(k)]; }
                }
                DMLog([NSString stringWithFormat:@"[winapi] %@: Home, %@ minimized (pinned kept)", why, names.count ? [names componentsJoinedByString:@", "] : @"no window"]);
                DMSMDeskOutsideTouch();
                dispatch_async(dispatch_get_main_queue(), ^{ DMSMHomeAfterKeep(NO); });
                return;
            }
        }
    }
    NSMutableArray<NSString *> *names = [NSMutableArray array];
    for (id it in DMSMStageItemsMap(stage)) {
        NSString *k = DMSMItemKey(it);
        if (k.length) { DMSMSetMinimized(k, YES); [names addObject:DMSMKeyText(k)]; }
    }
    DMLog([NSString stringWithFormat:@"[winapi] %@: Home, %@ minimized", why, names.count ? [names componentsJoinedByString:@", "] : @"no window"]);
    DMSMGoHomeForReal(why);
    dispatch_async(dispatch_get_main_queue(), ^{ DMSMHomeAfterKeep(NO); });
}

// ---- B. the Home Screen keeps its look behind the windows during a Home gesture -----------------------------------------------------------------
// The Home Screen behind the windows blurred heavily at the gesture's start and cleared as the finger rose (iPad 2, Reduce Motion off, mid-gesture
// capture) -- the gesture assumes the Home Screen was covered by an app: blur type 3 from the start (-homeScreenBackdropBlurType) and a blur
// progress taken from the stage floor toward Home's (-homeScreenBackdropBlurProgress); with Reduce Motion on, type 2 on a vertical swipe. Over a
// desktop of windows with the Home Screen behind them (SMDesktop.h), the gesture answers what the floor below it answers (the Home Screen's own,
// sharp look -- as the original methods' own [super ...] calls read it); with a full-screen window in front, from the Home Screen, or anything
// else, Apple's answers.
static long long (*o_SMHGBlurType)(id, SEL), (*o_SMRMBlurType)(id, SEL);
static double (*o_SMHGBlurProgress)(id, SEL);
static Ivar gSMHGStart, gSMRMStart;
static Class gSMHGSuper, gSMRMSuper;
static char kSMHGDeskKey;
static BOOL DMSMHGAllPinnedOnMain(void) {
    if (!MSBD_PIN_HOME_SHIPPED || DMPinHomeSkipped()) return NO;
    id stage = DMSMFrontStageOnDisplay(DMSMIdentityOfScreen([UIScreen mainScreen]));
    NSDictionary *m = DMSMStageItemsMap(stage);
    if (!m.count) return NO;
    for (id it in m) {
        if (DMSMAttrsFullScreen(m[it])) return NO;
        NSString *pk = DMSMItemKey(it);
        if (!pk.length || !DMPinKeyKeepsAtHomeOnMain(pk)) return NO;
    }
    return YES;
}
// This gesture runs over a desktop of windows with the Home Screen behind them: started in application mode, the iPad's stage on screen has
// windows and none full screen, the Home Screen is shown behind windows (SMDesktop.h's floor answers on). Decided once per gesture.
static BOOL DMSMHGOverDesk(id mod, Ivar start) {
    if (!gSMHomeGestureOn || !DMSMFree() || !gSMDeskHooked || gSMDeskOff) return NO;
    NSNumber *cached = objc_getAssociatedObject(mod, &kSMHGDeskKey);
    if (cached) return cached.boolValue;
    long long env = 0;
    memcpy(&env, (const char *)(__bridge const void *)mod + ivar_getOffset(start), sizeof env);
    // (Home Minimizes Windows as it applies to this gesture's Home, StatusBar.x DMHomeAdaptMinimizes: the windows go with it -- Apple's look, the
    //  stage following the finger, and the stage is not read, as before Adapt to Trackpad & Mouse. Asked once, for a gesture from application mode
    //  only, inside the one answer kept for the gesture, so no later frame of it answers half of it)
    BOOL goes = env == 3 && DMHomeAdaptMinimizes(NULL), yes = NO;
    if (goes && DMSMHGAllPinnedOnMain()) goes = NO;
    if (env == 3 && !goes) {
        id stage = DMSMFrontStageOnDisplay(DMSMIdentityOfScreen([UIScreen mainScreen]));
        NSDictionary *m = DMSMStageItemsMap(stage);
        yes = m.count > 0;
        for (id it in m) if (DMSMAttrsFullScreen(m[it])) { yes = NO; break; }
    }
    objc_setAssociatedObject(mod, &kSMHGDeskKey, @(yes), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (yes) DM_FEATURE_MARK("sm-home-gesture-sharp");
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[smhome] Home gesture (%@, from environment %lld): %@", NSStringFromClass([mod class]), env,
                                                      yes ? @"over the desktop's windows -- the Home Screen behind them keeps its look"
                                                      : goes ? @"Apple's look (the windows go with this Home: Home Minimizes Windows)" : @"Apple's look"]);
    return yes;
}
static long long DMSMHGBlurType(id self, SEL _cmd) {
    if (!DMSMHGOverDesk(self, gSMHGStart)) return o_SMHGBlurType(self, _cmd);
    struct objc_super su = { self, gSMHGSuper };
    return ((long long (*)(struct objc_super *, SEL))objc_msgSendSuper)(&su, _cmd);
}
#if DEBUG
static void DMSMHGProbeKick(id mod);
#endif
static double DMSMHGBlurProgress(id self, SEL _cmd) {
    if (!DMSMHGOverDesk(self, gSMHGStart)) return o_SMHGBlurProgress(self, _cmd);
#if DEBUG
    DMSMHGProbeKick(self);   // (also without B2's hooks: the debug A/B /tmp/msb-sm-applegestureshrink shows Apple's numbers -- logic test L-5)
#endif
    struct objc_super su = { self, gSMHGSuper };
    return ((double (*)(struct objc_super *, SEL))objc_msgSendSuper)(&su, _cmd);
}
static long long DMSMRMBlurType(id self, SEL _cmd) {
    if (!DMSMHGOverDesk(self, gSMRMStart)) return o_SMRMBlurType(self, _cmd);
    struct objc_super su = { self, gSMRMSuper };
    return ((long long (*)(struct objc_super *, SEL))objc_msgSendSuper)(&su, _cmd);
}

// ---- B2. the windows keep still during a Home gesture (Reduce Motion off) until it becomes the App Switcher ---------------------------------------
// With Reduce Motion off, a Home swipe over the desktop shrank the windows with the finger and moved them up; they came back when it ended (the rule
// keeps them). Root cause (16.7.7, measured on the iPad 2 with a probe of the root modifier's answers, 7 Oct): SpringBoard's Home gesture takes the
// stage under the finger as the app going Home (-[SBDeckSwitcherPanGestureWorkspaceTransaction selectedAppLayoutForGestureRecognizer:] -> the item
// container at the touch). When a window of the desktop lies under the finger's path (a window across the bottom middle of the screen), the whole
// stage is that "selected app": -[SBHomeGestureSwitcherModifier scaleForIndex:] answers -_scaleForTranslation: (1.0 -> 0.48 over a slow swipe) and
// -frameForIndex: the rest frame offset by -_frameOffsetForTranslation:, as for an app going Home, and every window scales with its stage. With no
// window under the finger (Fit's tiles leave a gap in the middle), nothing is selected and nothing moves. sm-free answered these two queries already
// but only until the gesture modifier's _inMultitasking, which turns on after about 90 pt of every swipe -- so the windows shrank for the rest of
// it (its fly-in flag and its App Switcher haptic turn on at the same moment, they are no pause either). Now the desktop's stage keeps its rest
// answers -- the floor's, read through the gesture modifier's own super, as the blur answers above -- until the finger has held still in the App
// Switcher's range for 0.3 s: SpringBoard counts those frames itself (-_displayLinkFired: -> _gestureHoldTimer, frames whose average velocity is under
// its fly-in limit while lifting would open the App Switcher). From then on Apple's answers take the desktop into its App Switcher card with
// SpringBoard's own springs. (SpringBoard's -_hasPausedEnoughForFlyIn also counts an "acceleration dip", which every injected swipe on the iPad 2
// tripped mid-way at full speed: not used.) A Home swipe therefore moves no window, fast or slow; a swipe that ends in the App Switcher without a hold
// animates into it as it ends. A sideways swipe along the bottom edge (switching stages: |x| > |y|), a full-screen window in front, Reduce Motion on
// (its own modifier moves nothing), the Home Screen with no windows: Apple's. The rule itself: SMHomeRule.h DMSMHGKeepStill (Mac-tested).
static double (*o_SMHGScale)(id, SEL, unsigned long long);
static CGRect (*o_SMHGFrame)(id, SEL, unsigned long long);
static Ivar gSMHGSelIv, gSMHGHoldIv, gSMHGTransIv;
static SEL gSMHGIsSelected;
static long long DMSMHGHoldFrames(id mod) {   // (SpringBoard's own count of the frames the finger held still in the App Switcher's range)
    long long frames = 0;
    memcpy(&frames, (const char *)(__bridge const void *)mod + ivar_getOffset(gSMHGHoldIv), sizeof frames);
    return frames;
}
static BOOL gSMHomeStillOn = NO;            // (B2: the gesture's two answers replaced)
static char kSMHGStillKey, kSMHGWayKey;
// The gesture's stage keeps still at this index now: the gesture runs over a desktop of windows (DMSMHGOverDesk), the index is the stage the
// gesture took (its selected app layout) and that stage is the desktop on screen, and the finger has not held still for the App Switcher.
__attribute__((noinline)) static BOOL DMSMHGStill(id mod, unsigned long long index) {   // (noinline: its own range in the release crash map)
    if (!gSMHomeStillOn || !DMSMHGOverDesk(mod, gSMHGStart)) return NO;   // (cheap ways out first: every other gesture, every other mode)
    BOOL selected = ((BOOL (*)(id, SEL, unsigned long long))objc_msgSend)(mod, gSMHGIsSelected, index);
    if (!selected) return NO;
    NSNumber *cached = objc_getAssociatedObject(mod, &kSMHGStillKey);   // (the stage it took is the desktop: once per gesture, it does not change)
    if (!cached) {
        id taken = object_getIvar(mod, gSMHGSelIv);
        id desk = DMSMFrontStageOnDisplay(DMSMIdentityOfScreen([UIScreen mainScreen]));
        BOOL yes = taken && desk && [taken isEqual:desk];
        cached = @(yes);
        objc_setAssociatedObject(mod, &kSMHGStillKey, cached, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (yes) DM_FEATURE_MARK("sm-home-gesture-still");
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[smhome] Home gesture over a window of the desktop: %@", yes ? @"the windows keep still until the App Switcher is asked for" : @"the stage it took is not the desktop -- Apple's movement"]);
    }
    CGPoint t = CGPointZero;
    memcpy(&t, (const char *)(__bridge const void *)mod + ivar_getOffset(gSMHGTransIv), sizeof t);
    // (up or sideways: decided once per gesture, after kDMSMHGWayTravel pt, and kept -- SMHomeRule.h DMSMHGSwipeWay)
    NSNumber *wayWas = objc_getAssociatedObject(mod, &kSMHGWayKey);
    int way = DMSMHGSwipeWay(t.x, t.y, wayWas.intValue);
    if (way && !wayWas) {
        objc_setAssociatedObject(mod, &kSMHGWayKey, @(way), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[smhome] Home gesture: %@ (decided at %.0f, %.0f)", way == 2 ? @"sideways along the bottom -- Apple's movement" : @"up -- the windows keep still", t.x, t.y]);
    }
    NSInteger fps = [UIScreen mainScreen].maximumFramesPerSecond;
    return DMSMHGKeepStill(YES, selected, cached.boolValue, DMSMHGHoldFrames(mod), fps, way);   // (the rule: SMHomeRule.h, Mac test test-smhomerule)
}
static double DMSMHGScale(id self, SEL _cmd, unsigned long long index) {
#if DEBUG
    DMSMHGProbeKick(self);
#endif
    if (!DMSMHGStill(self, index)) return o_SMHGScale(self, _cmd, index);
    struct objc_super su = { self, gSMHGSuper };
    return ((double (*)(struct objc_super *, SEL, unsigned long long))objc_msgSendSuper)(&su, _cmd, index);
}
static CGRect DMSMHGFrame(id self, SEL _cmd, unsigned long long index) {
    if (!DMSMHGStill(self, index)) return o_SMHGFrame(self, _cmd, index);
    struct objc_super su = { self, gSMHGSuper };
    return ((CGRect (*)(struct objc_super *, SEL, unsigned long long))objc_msgSendSuper)(&su, _cmd, index);
}
#if DEBUG
// debug /tmp/msb-sm-hgprobe: during a Home gesture over the desktop, every ~120 ms (outside the layout pass), what the switcher's ROOT modifier answers
// for each of its app layouts (what -[SBFluidSwitcherViewController _layoutAppLayout:roleMask:completion:] reads), the gesture modifier's own and its
// super's answers, whether it took the desktop and the App Switcher's flags, and the desktop's windows' item containers on screen. Read-only.
static __weak id gSMHGProbeMod;
static CFTimeInterval gSMHGProbeLast = 0;
static void DMSMHGProbeRun(void) {
    id mod = gSMHGProbeMod;
    if (!mod) return;
    @try {
        id coord = DMSMCoordinator();
        id scene = MSBDMainWindowScene();
        SEL forScene = NSSelectorFromString(@"switcherControllerForWindowScene:");
        id sc = scene && [coord respondsToSelector:forScene] ? ((id (*)(id, SEL, id))objc_msgSend)(coord, forScene, scene) : nil;
        id vc = DMCall(sc, @"contentViewController");
        id root = [vc respondsToSelector:NSSelectorFromString(@"rootModifier")] ? DMCall(vc, @"rootModifier") : nil;
        if (!root) { DMLog(@"[hgprobe] no root modifier"); return; }
        id als = DMCall(root, @"appLayouts");
        Ivar multiIv = class_getInstanceVariable(object_getClass(mod), "_inMultitasking"), transIv = class_getInstanceVariable(object_getClass(mod), "_translation");
        BOOL multi = NO; CGPoint tr = CGPointZero; long long hold = -1;
        if (multiIv) memcpy(&multi, (const char *)(__bridge const void *)mod + ivar_getOffset(multiIv), sizeof multi);
        if (gSMHGHoldIv) hold = DMSMHGHoldFrames(mod);
        SEL pausedSel = NSSelectorFromString(@"_hasPausedEnoughForFlyIn");
        BOOL paused = [mod respondsToSelector:pausedSel] && ((BOOL (*)(id, SEL))objc_msgSend)(mod, pausedSel);
        if (transIv) memcpy(&tr, (const char *)(__bridge const void *)mod + ivar_getOffset(transIv), sizeof tr);
        id taken = gSMHGSelIv ? object_getIvar(mod, gSMHGSelIv) : nil;
        id desk = DMSMFrontStageOnDisplay(DMSMIdentityOfScreen([UIScreen mainScreen]));
        NSUInteger count = [als isKindOfClass:[NSArray class]] ? [(NSArray *)als count] : 0;
        NSMutableString *o = [NSMutableString stringWithFormat:@"[hgprobe] %lu app layouts, took %@, multitasking %d, Apple's paused-enough %d, hold frames %lld (held %d), translation %@, still on %d",
                              (unsigned long)count, !taken ? @"none" : ([taken isEqual:desk] ? @"the desktop" : @"another stage"), multi, paused, hold,
                              hold > (long long)(0.3 * (double)MAX((NSInteger)1, [UIScreen mainScreen].maximumFramesPerSecond)), NSStringFromCGPoint(tr), gSMHomeStillOn];
        SEL scaleSel = NSSelectorFromString(@"scaleForIndex:"), frameSel = NSSelectorFromString(@"frameForIndex:");
        for (NSUInteger j = 0; j < count && j < 4; j++) {
            id a = ((NSArray *)als)[j];
            double S = ((double (*)(id, SEL, unsigned long long))objc_msgSend)(root, scaleSel, (unsigned long long)j);
            CGRect F = ((CGRect (*)(id, SEL, unsigned long long))objc_msgSend)(root, frameSel, (unsigned long long)j);
            struct objc_super su = { mod, gSMHGSuper };
            double sup = ((double (*)(struct objc_super *, SEL, unsigned long long))objc_msgSendSuper)(&su, scaleSel, (unsigned long long)j);
            [o appendFormat:@" || %lu%@: root scale %.3f frame %@ (the floor's %.3f)", (unsigned long)j, [a isEqual:desk] ? @" (the desktop)" : @"", S, NSStringFromCGRect(F), sup];
            if (![a isEqual:desk]) continue;
            id leaves = DMCall(a, @"leafAppLayouts");
            SEL icSel = NSSelectorFromString(@"_itemContainerForAppLayoutIfExists:");
            for (id leaf in ([leaves isKindOfClass:[NSArray class]] ? leaves : @[])) {
                UIView *cont = [vc respondsToSelector:icSel] ? ((id (*)(id, SEL, id))objc_msgSend)(vc, icSel, leaf) : nil;
                CALayer *pl = cont.layer.presentationLayer;
                [o appendFormat:@" | %@ on screen %.3f %@", DMSMItemBundle([DMCall(leaf, @"allItems") firstObject]) ?: @"?", pl ? pl.transform.m11 : -1, pl ? NSStringFromCGRect(pl.frame) : @"-"];
            }
        }
        DMLog(o);
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[hgprobe] failed: %@", e.reason]); }
}
static void DMSMHGProbeKick(id mod) {
    CFTimeInterval now = CACurrentMediaTime();
    if (now - gSMHGProbeLast < 0.12) return;
    gSMHGProbeLast = now;
    if (!DMTestFlag("/tmp/msb-sm-hgprobe") || !DMSMHGOverDesk(mod, gSMHGStart)) return;
    gSMHGProbeMod = mod;
    dispatch_async(dispatch_get_main_queue(), ^{ DMSMHGProbeRun(); });
}
#endif

// ---- C. after a respring the desktop comes back by itself ----------------------------------------------------------------------------------------
// The other engines' windows come back after a respring (DMRestoreWindows, our own restore). Stage Manager keeps the desktop's stage among its
// recent stages but starts on the Home Screen, and the first app opened brought every window back with it (the desktop join) -- "I open one app
// and it opens others". Now, once per SpringBoard start, when the Home Screen is up after the unlock, the desktop is asked for by itself (its
// windows' apps start, as with the other engines); an app opened later only adds its own window. Not when something was opened first (the join
// took the desktop along), on the Lock Screen, with the screen off, after 20 min of use, or when the last start ended while a restore was running (a
// crash loop must not repeat itself). debug /tmp/msb-sm-norestore: not restored.
static CFTimeInterval gSMHomeStart = 0;
MSBD_STAGE_MODULE_SHARED BOOL gSMRestoreDone = NO;
MSBD_STAGE_MODULE_SHARED BOOL gSMRestoreTimedOut = NO;   // (... because its time was over: MSBDMacSwitcher.m, another display's desktop)
static id DMSMHomeSwitcherController(void) {   // (the iPad's switcher controller)
    id coord = DMSMCoordinator();
    UIWindowScene *scene = MSBDMainWindowScene();
    SEL forScene = NSSelectorFromString(@"switcherControllerForWindowScene:");
    return scene && [coord respondsToSelector:forScene] && DMSMSigOK(coord, forScene, DMSMSigObjObj(), "switcherControllerForWindowScene:") ? ((id (*)(id, SEL, id))objc_msgSend)(coord, forScene, scene) : nil;
}
MSBD_STAGE_MODULE_SHARED id DMSMHomeCurrentState(void) {   // (the iPad switcher's layout state now)
    return DMCall(DMCall(DMCall(DMSMHomeSwitcherController(), @"contentViewController"), @"layoutContext"), @"layoutState");
}
// Stage Manager's own switch-on is over: SpringBoard's switcher shows its windowing UI -- its handler of the setting has run, a moment after the
// setting is written -- and nothing animates any more (no workspace transaction, no switcher transition event for 0.35 s, as DMSMTurnSettling).
// A desktop asked for before that went to the switcher without Stage Manager -- the app launched zooming up from its Dock icon -- and the handler,
// finding that app in front, started a transition of its own ("ChamoisWindowingEnabled") in the middle of the zoom, whose end then never came:
// the app's Dock icon stayed hidden and the icon's overlay stayed on the window's card (a big app icon over the window on the A12Z, 18.5) until a
// respring -- after an engine switch from Aerial with the app open as a window (iPad 2, 16.7.7: our request at 23.56, the icon lent to the zoom
// at 23.64, SpringBoard's transition at 23.73; A12Z 27 Oct). Not readable: as before (no wait).
static BOOL DMSMSwitchOnSettled(void) {
    id sc = DMSMHomeSwitcherController();
    SEL ui = NSSelectorFromString(@"isChamoisWindowingUIEnabled");
    if (!sc || !DMSMSigOK(sc, ui, DMSMSigBool(), "isChamoisWindowingUIEnabled")) return YES;
    if (!((BOOL (*)(id, SEL))objc_msgSend)(sc, ui)) return NO;
    return !DMSMWorkspaceBusy() && CACurrentMediaTime() - gSwitcherEventAt >= 0.35;
}
// A room pending since the start (regression 1.8.4 F2; StatusBar.x DMDockRoomAfterStartSM), as DockAutoHide.h MSBDRoomTick has it: only with the
// Stage Manager engine -- this tick runs on any iPad that can run Stage Manager, and another engine's restore has the room (the review of the fixes,
// H1: it dropped the room Aerial's restore had just read).
static void DMSMRoomTick(void) {
    if (gDMWindowsRoomPending < 0) return;   // (nothing pending: nothing asked -- the tick runs for SpringBoard's whole life; the re-review's Low 2)
    int a = MSBDRoomTick(gDMWindowsRoomPending, DMSMEngine(), DMSMFree(), gSMHomeOn && gSMHomeStart > 0,
                         DMProcessAge() > 10.0 && !gDMScreenOff && !DMSMHomeUILocked() && !DMCoverSheetShown());
    if (a == MSBDRoomTickDrop) gDMWindowsRoomPending = -1;
    else if (a == MSBDRoomTickFollow) DMDockRoomAfterStartSM();
}
// (1.8.9.8: the desktop's return is looked at every 0.2 s from here on, not only once the window watcher runs -- it starts 8 s after our start
//  (MSBDCoreInit.x), and that, not the 6 s below, was what held the desktop back: it came 3 s after SpringBoard's Home Screen showed, 17.5.1
//  9 Dec. Until it is back or decided, at most 12 s; the watcher goes on calling the tick as before)
static void DMSMRestoreEarlyTick(int n) {
    if (gSMRestoreDone || n > 60) return;
    if (gSMCheckOK) DMSMRestoreDesktopTick();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSMRestoreEarlyTick(n + 1); });
}
#if DEBUG
// (291c, P24, debug: whether the desktop asked for after the start is on the iPad's screen 2 s later -- the re-check rows tell a restore that did
//  not come from a Home that came after it)
static void DMSMRestoreLookLater(NSString *what) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        long long env = 0; id st = nil;
        BOOL read = DMSMHomeStateOf(DMSMHomeCurrentState(), &env, &st);
        DMLog([NSString stringWithFormat:@"[smhome] after the start, 2 s after %@: the iPad shows %@ (environment %lld%@; SpringBoard's front app %@)", what,
               DMSMShownMainStage() ? @"the desktop" : @"no stage", env, read ? @"" : @", not readable", [DMFrontApp() bundleIdentifier] ?: @"none"]);
    });
}
#endif
__attribute__((visibility("hidden"))) BOOL MSBDWebAppEngineBlocksOpenSilent(NSString *bundleID);   // (372: MSBDWebAppDock.m, silent restore)
// (a release crash-loop guard, allowed in tools/verify-release.sh: the mark is written just before the desktop is asked for, taken away 20 s later.
//  Still there at a start: the last one ended in between. A crash then, whoever is blamed for it, leaves the desktop out once, whatever the mark's
//  age -- the next try waits for the unlock, 1.3.8 logic test L-5; a respring does not: RestoreGuard.h, 2)
static BOOL DMSMRestoreCrashedAt(double at) {
    return access("/var/mobile/.eksafemode", F_OK) == 0 || MSBDGuardFakeReport() >= 0
        || MSBDCrashReportsBetween(MSBD_GUARD_REPORTS, "SpringBoard", at, at + kMSBDSMRestoreEndsIn) > 0;
}
MSBD_STAGE_MODULE_SHARED int DMSMRestoreMarkLook(const char *mark, int *ends) {   // (MSBDMacSwitcher.m asks it about another display's mark)
    double at = 0;
    *ends = MSBDRestoreMarkRead(mark, &at);
    int says = MSBDRestoreMarkSays(*ends, *ends >= 0 && DMSMRestoreCrashedAt(at), DMProcessAge());
    if (says == MSBDRestoreSkip) unlink(mark);
    return says;
}
MSBD_STAGE_MODULE_SHARED void DMSMRestoreDesktopTick(void) {
    DMSMRoomTick();
    if (gSMRestoreDone || !gSMHomeOn || gSMHomeStart <= 0) return;
    CFTimeInterval age = CACurrentMediaTime() - gSMHomeStart;
    // (an iPad left locked after the respring: its time counts from the unlock, RestoreGuard.h, 3. With Stage Manager off as well: switched on in Control
    //  Center hours later, the desktop of before the respring is not opened behind it. From 12 s: the lock is read for sure by then)
    static double usedFrom = 0;
    if (!DMSMFree()) { if (usedFrom <= 0 && age > 12.0 && !gDMScreenOff && !DMSMHomeUILocked() && !DMCoverSheetShown()) usedFrom = CACurrentMediaTime(); return; }
    // (1.8.9.8: from 1 s, once SpringBoard's recent stages are read and its Home Screen is what is up -- 6 s before: the windows came 3 s after the
    //  Home Screen, 17.5.1 9 Dec. Until 6 s nothing else is decided early: no stage read yet -- a model still loading must not read as "nothing to
    //  bring back" -- or SpringBoard not at Home yet -- it may still be bringing back the stage in front itself, iPadOS 16.7.7 -- waits for 6 s as before)
    if (age < 1.0) return;
    if (age < 6.0) { long long env0 = 0; id shown0 = nil; if (!DMSMRecentStages().count || !DMSMHomeStateOf(DMSMHomeCurrentState(), &env0, &shown0) || env0 != 1) return; }
    if (gDMScreenOff || DMSMHomeUILocked() || DMCoverSheetShown() || gOverlay) return;
    if (MSBDRestoreTimeOver(&usedFrom, CACurrentMediaTime())) { gSMRestoreDone = gSMRestoreTimedOut = YES; if (DMSMEngine()) gDMWindowsRoomPending = -1; DMLog(@"[smhome] the desktop was not brought back: no Home Screen within 20 min of the unlock"); return; }
    if (!DMSMSwitchOnSettled()) {   // (Stage Manager still being switched on by SpringBoard: the desktop is asked for once that is over)
        DM_FEATURE_MARK("sm-desktop-waits-switch-on");
        static BOOL told = NO;
        if (!told) { told = YES; DMLog(@"[smhome] after the start: the desktop waits until SpringBoard has finished switching Stage Manager on"); }
        return;
    }
    long long env = 0; id shown = nil;
    if (!DMSMHomeStateOf(DMSMHomeCurrentState(), &env, &shown)) return;   // (not readable yet)
    // (iPadOS 18: how many windows a desktop takes is read now, before this one is planned. The watcher reads it 8 s after the start, this look comes from
    //  1 s on: a desktop of five to seven windows was planned with four, given up at the fifth and never asked for again; with the Mac Switcher the
    //  windows after the fourth were put away. SpringBoard's Home Screen is up and its stages are read here: its own code has asked for the roles.
    //  Before the two waits below: a desktop switched to by hand meanwhile, or a display's, is planned by the same number)
    if (gSMLimitLater) DMSMLimitTick();
    // (1.8.7: the iPad's desktops in use for it; while the Mac Switcher runs on another display -- opened there within 6 s of the start -- it waits
    //  for the next tick after that: it read that display's current desktop and asked for its windows on the iPad, 1.8.7 review)
    if (!DMMSWForMain()) return;
    int ends = 0, says = DMSMRestoreMarkLook(MSBD_SM_RESTORE_MARK, &ends);
    if (says == MSBDRestoreWait) return;   // (the last start ended while the desktop came back: a crash's report can still come, until 8 s)
    gSMRestoreDone = YES;
    // (the windows placed for another answer of the Dock's auto-hide than the one taken now follow the room as it is, once the desktop below is back:
    //  StatusBar.x DMDockRoomAfterStartSM, regression 1.8.4 F2)
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMDockRoomAfterStartSM(); });
    {   // (the saved minimized marks of windows that are gone -- their stage removed, e.g. the app quit from the App Switcher: a window's scene ends
        //  with it -- leave the saved set now that SpringBoard's stages are read; the set only grew, 1.3.9 logic test L-3. SMWindowKey.h DMSMKeysGone)
        NSArray *stages = DMSMRecentStages();
        NSMutableSet<NSString *> *present = [NSMutableSet set];
        for (id al in stages) for (id it in DMSMStageItemsMap(al)) { NSString *k = DMSMItemKey(it); if (k) [present addObject:k]; }
        // (every recent stage counts, the hidden ones too: a window minimized, or one on another Mac Switcher desktop, waits in a hidden stage that
        //  Stage Manager keeps across a respring. No stage read at all -- SpringBoard's model not there yet -- drops nothing.)
        NSSet<NSString *> *gone = stages.count && present.count && DMSMPerWindow() ? DMSMKeysGone(DMSMMinimizedSet(), present) : nil;   // (window keys compare only per window)
        if (gone.count) {
            DMSMMinimizedDrop(gone);
            DMLog([NSString stringWithFormat:@"[smhome] after the start: %lu minimized mark(s) of windows that no longer exist dropped", (unsigned long)gone.count]);
        }
        // (the windows' layouts the same way, memory and the file together -- one closed before the respring, an app quit from the App Switcher: 1.8.2.1
        //  review, findings 1 and 2. A stage not read drops none, StatusBar.x DMSMWindowKeysIn. From here on a window that closes takes its own along)
        gSMTurnStartSettled = YES;
        NSSet<NSString *> *notesHere = DMSMWindowKeysIn(stages);
        if (notesHere) DMSMTurnForget(DMSMFitClosedKeys([NSSet setWithArray:DMSMTurnLayouts().allKeys], notesHere, nil), @"after the start");
    }
    if (env != 1) { DMLog([NSString stringWithFormat:@"[smhome] after the start: not on the Home Screen (environment %lld) -- the desktop is as it was opened", env]); return; }
#if DEBUG
    if (DMTestFlag("/tmp/msb-sm-norestore")) { DMLog(@"[smhome] debug /tmp/msb-sm-norestore: the desktop is not brought back"); return; }
#endif
    if (says == MSBDRestoreSkip) { DMLog(@"[smhome] the desktop is not brought back: SpringBoard crashed while it came back the last time"); return; }
    // Mac Switcher desktops: the CURRENT desktop's windows (its records, saved with the desktops), asked for together as a switch asks for them
    // (MacSwitcherSM.h DMMSWSMShowDesk: every stage they are in, at most a full desktop) -- the engine's desktop below is the most recent stage with
    // a window, which can be another desktop's (the one left last before the respring) or only part of the current one (after a remove).
    if (DMMSWMulti()) {
        NSArray<NSArray *> *cw = DMMSWSMDeskWindows(DMMSWCurId());
        if (!cw.count) { DMLog([NSString stringWithFormat:@"[smhome] after the start: %@ has no window to bring back", DMMSWDeskName(gMSWCur)]); return; }
        NSMutableArray<NSString *> *tiled = [NSMutableArray array];
        for (NSArray *w in cw) if (!DMSMAttrsFullScreen(w[2])) [tiled addObject:w[3]];
        MSBDRestoreMarkWrite(MSBD_SM_RESTORE_MARK, ends + 1);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(20.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ unlink(MSBD_SM_RESTORE_MARK); });
        gSMRequestQuiet = YES;   // (as it was, at once: 1.8.9.8)
        NSString *front = DMMSWSMShowDesk(DMMSWCurId(), @"after the start");
        gSMRequestQuiet = NO;
        if (front) { DM_FEATURE_MARK("sm-desktop-back-after-respring"); DMSMFitAdoptRestored(tiled); }
        DMLog([NSString stringWithFormat:@"[smhome] after the start: %@'s %lu window(s) %@", DMMSWDeskName(gMSWCur), (unsigned long)cw.count, front ? @"come back by themselves" : @"could not be asked for -- they come back with the first app opened"]);
#if DEBUG
        if (front) DMSMRestoreLookLater(@"the desktop's request");
#endif
        return;
    }
    // The desktop: the most recent stage on the iPad with a window that is not minimized, not an app in full screen sent to the background (as the
    // joins have it: StatusBar.x DMSMDesktopFor; minimized windows are known across a respring: DMSMMinimizedSet, one entry per window).
    id desk = DMSMDesktopFor(nil, nil, NULL, nil);
    if (!desk) { DMLog(@"[smhome] after the start: no desktop with windows to bring back"); return; }
    NSDictionary *map = DMSMStageItemsMap(desk);
    NSMutableDictionary<NSString *, id> *byId = [NSMutableDictionary dictionary];
    NSArray<NSDictionary *> *all = DMSMHomeDeskOf(desk, byId);
    if (!all.count) return;
    id identity = DMSMIdentityOfScreen([UIScreen mainScreen]);
    NSMutableArray<NSArray *> *rows = [NSMutableArray array];
    NSMutableSet<NSNumber *> *used = [NSMutableSet set];
    id front = nil; long long newest = -1;
    NSMutableArray<NSString *> *names = [NSMutableArray array], *tiled = [NSMutableArray array];
    for (NSDictionary *w in [all sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) { return [a[@"r"] compare:b[@"r"]]; }]) {
        id item = byId[w[@"id"]];
        NSString *b = DMSMItemBundle(item);
        if (DMSMIsMinimized(DMSMItemKey(item))) continue;   // (a minimized window stays minimized -- that window, not its app's others)
        if (b.length && MSBDWebAppEngineBlocksOpenSilent(b)) {   // (372: not brought back silently: its profile was last used with a newer web engine)
            DMLog([NSString stringWithFormat:@"[smhome] after the start: %@ not brought back: its profile was last used with a newer web engine", b]);
            continue;
        }
        long long r = DMSMFirstFreeRole(used);   // (closed up in role order, as SpringBoard does: a stage always has its primary window)
        id e = DMSMEntityForItem(item, identity);
        if (!r || !e || !map[item]) { DMLog([NSString stringWithFormat:@"[smhome] after the start: %@ could not be planned -- the desktop comes back with the first app opened", b ?: @"a window"]); return; }
        [rows addObject:@[e, @(r), map[item]]];
        NSString *k = DMSMItemKey(item);   // (Fit to Window knows the windows by their keys: two windows of one app are two tiles, M-2)
        if (b) [names addObject:DMSMKeyText(k ?: b)];
        if (k && [w[@"p"] longLongValue] != 2) [tiled addObject:k];
        if ([w[@"t"] longLongValue] > newest) { newest = [w[@"t"] longLongValue]; front = e; }
    }
    if (!rows.count) return;
    MSBDRestoreMarkWrite(MSBD_SM_RESTORE_MARK, ends + 1);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(20.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ unlink(MSBD_SM_RESTORE_MARK); });
    gSMRequestQuiet = YES;   // (as it was, at once: 1.8.9.8)
    BOOL ok = DMSMRequestOn(identity, @"MSBDRestoreDesktop", rows, nil, front);
    gSMRequestQuiet = NO;
    if (ok) { DM_FEATURE_MARK("sm-desktop-back-after-respring"); DMSMFitAdoptRestored(tiled); }   // (Fit to Window takes them as they come back)
    DMLog([NSString stringWithFormat:@"[smhome] after the start: the desktop's %lu window(s) %@ (%@)", (unsigned long)rows.count, ok ? @"come back by themselves" : @"could not be asked for -- they come back with the first app opened", [names componentsJoinedByString:@", "]]);
#if DEBUG
    if (ok) DMSMRestoreLookLater(@"the desktop's request");
#endif
}

// ---- install (once, from the start-up self-check, after the engine's hooks) ----------------------------------------------------------------------
static BOOL DMSMHomeRowsPassed(const char *const *rows, size_t n, NSMutableArray<NSString *> *missing) {
    BOOL all = YES;
    for (size_t i = 0; i + 1 < n; i += 2) if (!DMSMRowPassed(rows[i], rows[i + 1])) { all = NO; [missing addObject:[NSString stringWithFormat:@"%s %s", rows[i], rows[i + 1]]]; }
    return all;
}
MSBD_STAGE_MODULE_SHARED void DMSMHomeInstall(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    static const char *const ruleRows[] = {
        "SBWorkspaceApplicationSceneTransitionContext", "setActivatingEntity:", "SBWorkspaceApplicationSceneTransitionContext", "requestedUnlockedEnvironmentMode",
        "SBWorkspaceApplicationSceneTransitionContext", "setRequestedUnlockedEnvironmentMode:", "SBWorkspaceApplicationSceneTransitionContext", "previousLayoutState",
        "SBMainDisplayLayoutState", "unlockedEnvironmentMode", "SBMainDisplayLayoutState", "appLayout", "SBWorkspaceEntity", "isHomeScreenEntity",
        "SBEmptyWorkspaceEntity", "entity", "SBMainSwitcherControllerCoordinator", "_entityForDisplayItem:displayIdentity:", "SBDisplayItem", "uniqueIdentifier",
        "SBWorkspaceApplicationSceneTransitionContext", "layoutState", "SBHomeScreenEntity", "entity", "SBWorkspaceApplicationSceneTransitionContext", "request",
        "SBWorkspaceTransitionRequest", "eventLabel", "SBWorkspaceTransitionRequest", "setEventLabel:", "SBWorkspaceApplicationSceneTransitionContext", "isBackground",
        "SBWorkspaceApplicationSceneTransitionContext", "entitiesWithRemovalContexts", "SBWorkspaceApplicationSceneTransitionContext", "_setRequestedFrontmostEntity:",
    };
    static const char *const tapRows[] = {"SBIconController", "sharedInstance", "SBIconController", "handleHomeButtonTap"};
    static const char *const gestureRows[] = {
        "SBHomeGestureSwitcherModifier", "homeScreenBackdropBlurType", "SBHomeGestureSwitcherModifier", "homeScreenBackdropBlurProgress", "SBHomeGestureSwitcherModifier", "_startingEnvironmentMode",
        "SBReduceMotionHomeGestureSwitcherModifier", "homeScreenBackdropBlurType", "SBReduceMotionHomeGestureSwitcherModifier", "_startingEnvironmentMode",
    };
    NSMutableArray<NSString *> *missing = [NSMutableArray array];
#if DEBUG
    if (DMTestFlag("/tmp/msb-sm-applehome")) { DMLog(@"[smhome] debug /tmp/msb-sm-applehome: Home as Apple has it (the windows go)"); return; }
#endif
    gSMHomeStart = CACurrentMediaTime();
    gSMHomeOn = DMSMHomeRowsPassed(ruleRows, sizeof ruleRows / sizeof ruleRows[0], missing);
    if (!gSMHomeOn) { DMLog([NSString stringWithFormat:@"[smhome] Home puts the windows away here (Apple's way): not as expected -- %@", [missing componentsJoinedByString:@"; "]]); return; }
    gSMHomeTapOn = DMSMHomeRowsPassed(tapRows, sizeof tapRows / sizeof tapRows[0], missing);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSMRestoreEarlyTick(0); });   // (1.8.9.8)
    DMLog([NSString stringWithFormat:@"[smhome] the windows stay on screen at Home%@", gSMHomeTapOn ? @" (and the Home Screen's own Home press applies under them)" : @" (the Home Screen's own Home press is not there: Home does not close its folders)"]);
#if DEBUG
    if (DMTestFlag("/tmp/msb-sm-applegesture")) { DMLog(@"[smhome] debug /tmp/msb-sm-applegesture: the Home gesture blurs the Home Screen as Apple has it"); return; }
#endif
    [missing removeAllObjects];
    if (!DMSMHomeRowsPassed(gestureRows, sizeof gestureRows / sizeof gestureRows[0], missing)) {
        DMLog([NSString stringWithFormat:@"[smhome] the Home gesture blurs the Home Screen as Apple has it here: %@", [missing componentsJoinedByString:@"; "]]);
        return;
    }
    Class c = objc_getClass("SBHomeGestureSwitcherModifier"), rm = objc_getClass("SBReduceMotionHomeGestureSwitcherModifier");
    gSMHGStart = class_getInstanceVariable(c, "_startingEnvironmentMode");
    gSMRMStart = class_getInstanceVariable(rm, "_startingEnvironmentMode");
    gSMHGSuper = class_getSuperclass(c); gSMRMSuper = class_getSuperclass(rm);
    if (!gSMHGStart || !gSMRMStart || !gSMHGSuper || !gSMRMSuper) return;   // (checked as rows above; kept as a guard)
    MSHookMessageEx(c, sel_registerName("homeScreenBackdropBlurType"), (IMP)DMSMHGBlurType, (IMP *)&o_SMHGBlurType);
    MSHookMessageEx(c, sel_registerName("homeScreenBackdropBlurProgress"), (IMP)DMSMHGBlurProgress, (IMP *)&o_SMHGBlurProgress);
    MSHookMessageEx(rm, sel_registerName("homeScreenBackdropBlurType"), (IMP)DMSMRMBlurType, (IMP *)&o_SMRMBlurType);
    Method m1 = class_getInstanceMethod(c, sel_registerName("homeScreenBackdropBlurType")), m2 = class_getInstanceMethod(c, sel_registerName("homeScreenBackdropBlurProgress"));
    Method m3 = class_getInstanceMethod(rm, sel_registerName("homeScreenBackdropBlurType"));
    // (all three or none: a half-replaced gesture would blur with one kind and not the other)
    gSMHomeGestureOn = o_SMHGBlurType && o_SMHGBlurProgress && o_SMRMBlurType && m1 && m2 && m3 && method_getImplementation(m1) == (IMP)DMSMHGBlurType
                    && method_getImplementation(m2) == (IMP)DMSMHGBlurProgress && method_getImplementation(m3) == (IMP)DMSMRMBlurType;
    DMLog(gSMHomeGestureOn ? @"[smhome] the Home Screen keeps its look behind the windows during a Home gesture" : @"[smhome] the Home gesture's blur answers could not all be replaced: Apple's look");
    if (!gSMHomeGestureOn) return;   // (B2 reads B's per-gesture decision and super class)
#if DEBUG
    if (DMTestFlag("/tmp/msb-sm-applegestureshrink")) { DMLog(@"[smhome] debug /tmp/msb-sm-applegestureshrink: the Home gesture moves the windows as Apple has it"); return; }
#endif
    static const char *const stillRows[] = {
        "SBHomeGestureSwitcherModifier", "frameForIndex:", "SBHomeGestureSwitcherModifier", "scaleForIndex:", "SBHomeGestureSwitcherModifier", "_isSelectedAppLayoutAtIndex:",
        "SBHomeGestureSwitcherModifier", "_selectedAppLayout", "SBHomeGestureSwitcherModifier", "_gestureHoldTimer", "SBHomeGestureSwitcherModifier", "_translation",
    };
    [missing removeAllObjects];
    if (!DMSMHomeRowsPassed(stillRows, sizeof stillRows / sizeof stillRows[0], missing)) {
        DMLog([NSString stringWithFormat:@"[smhome] the Home gesture moves the windows as Apple has it here: %@", [missing componentsJoinedByString:@"; "]]);
        return;
    }
    gSMHGSelIv = class_getInstanceVariable(c, "_selectedAppLayout");
    gSMHGHoldIv = class_getInstanceVariable(c, "_gestureHoldTimer");
    gSMHGTransIv = class_getInstanceVariable(c, "_translation");
    gSMHGIsSelected = sel_registerName("_isSelectedAppLayoutAtIndex:");
    if (!gSMHGSelIv || !gSMHGHoldIv || !gSMHGTransIv) return;   // (checked as rows above; kept as a guard)
    MSHookMessageEx(c, sel_registerName("scaleForIndex:"), (IMP)DMSMHGScale, (IMP *)&o_SMHGScale);
    MSHookMessageEx(c, sel_registerName("frameForIndex:"), (IMP)DMSMHGFrame, (IMP *)&o_SMHGFrame);
    Method ms = class_getInstanceMethod(c, sel_registerName("scaleForIndex:")), mf = class_getInstanceMethod(c, sel_registerName("frameForIndex:"));
    // (both or neither: a half-replaced gesture would keep the size but move the windows, or the other way round)
    gSMHomeStillOn = o_SMHGScale && o_SMHGFrame && ms && mf && method_getImplementation(ms) == (IMP)DMSMHGScale && method_getImplementation(mf) == (IMP)DMSMHGFrame;
    DMLog(gSMHomeStillOn ? @"[smhome] the windows keep still during a Home gesture (until the App Switcher is asked for)" : @"[smhome] the Home gesture's frame and scale answers could not both be replaced: the windows move as Apple has it");
}

#if DEBUG
// debug trigger smhome: what the Home rule would do now (read-only) -- the switcher's layout state, the desktop on screen, the plan.
static void DMSMHomeDebug(void) {
    @try {
        id coord = DMSMCoordinator();
        UIWindowScene *scene = MSBDMainWindowScene();
        SEL forScene = NSSelectorFromString(@"switcherControllerForWindowScene:");
        id sc = scene && [coord respondsToSelector:forScene] ? ((id (*)(id, SEL, id))objc_msgSend)(coord, forScene, scene) : nil;
        id state = DMCall(DMCall(DMCall(sc, @"contentViewController"), @"layoutContext"), @"layoutState");
        long long env = 0; id stage = nil;
        BOOL ok = DMSMHomeStateOf(state, &env, &stage);
        NSMutableDictionary *byId = [NSMutableDictionary dictionary];
        NSArray *w = stage ? DMSMHomeDeskOf(stage, byId) : nil;
        size_t n = 0; const long long *roles = DMSMRepairRoleList(&n);
        NSString *why = nil;
        NSDictionary *plan = DMSMHomePlan(w ?: @[], roles, n, gSMSwitcherDesk.count ? DMSMHomeSwitcherDesk : 0, 1, env, env == 3 && w.count, &why);
        DMLog([NSString stringWithFormat:@"[smhome] now: read %d, environment %lld, stage windows %@; switcher desk %@; rule on %d, tap %d, gesture %d; Home would: %@ %@",
               ok, env, w ?: @"none", gSMSwitcherDesk ?: @"none", gSMHomeOn, gSMHomeTapOn, gSMHomeGestureOn, plan ? @"keep" : @"leave", plan ?: why]);
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[smhome] debug failed: %@", e.reason]); }
}
#endif
// ==== END SECTION: SMHome.h ====
// ==== SECTION: SMGestureHook.h ====
// SMGestureHook.h -- SpringBoard's side of SMGestureHold.h: the gesture transaction's begin and end, and the stage it holds from its begin.
// Included by StatusBar.x with SMHome.h (the Stage Manager engine's start installs it: DMSMGestureHoldInstall).
// The stage on the iPad's screen when the gesture began (application mode only: from the Home Screen or the App Switcher nothing is taken).
static id DMSMGestureStageOnScreen(void) {   // (SMHome.h's checked reading of the layout state, as DMSMShownMainStage: logic test L5)
    long long env = 0; id s = nil;
    if (!DMSMHomeStateOf(DMSMHomeCurrentState(), &env, &s) || env != 3) return nil;
    return s ?: DMSMFrontStageOnDisplay(DMSMIdentityOfScreen([UIScreen mainScreen]));
}
// SpringBoard's gesture transaction (SBFluidSwitcherGestureWorkspaceTransaction, the base of the Home / deck pan gesture's): its begin and end.
static void (*o_SMGTBegin)(id, SEL), (*o_SMGTDidComplete)(id, SEL);
// (163-SM: Stage Manager's own window drag -- SBWindowDragGestureWorkspaceTransaction -- and a live resize move a window in place: its stages are
//  written once that has settled, SMSaveSoon.h; asked at the begin and again at the end, so a resize the cap lets go is written too)
static BOOL DMSMGTMovesWindow(id t) {
    static Class drag; static BOOL looked;
    if (!looked) { looked = YES; drag = objc_getClass("SBWindowDragGestureWorkspaceTransaction"); }
    if (drag && [t isKindOfClass:drag]) return YES;
    SEL lr = NSSelectorFromString(@"isLiveResize");
    return DMSMGTGetter(t, lr, 'B') && ((BOOL (*)(id, SEL))objc_msgSend)(t, lr);
}
static void DMSMGTBegin(id self, SEL _cmd) {
    o_SMGTBegin(self, _cmd);
    @try {
        if (!gSMGestureTxs) gSMGestureTxs = [NSHashTable weakObjectsHashTable];
        if (!DMSMGestureLive()) {
            gSMGestureSince = CACurrentMediaTime(); gSMGestureHeld = [NSMutableSet set];
            // (writes still waiting from the gesture before -- its flush not run yet -- belong to where that gesture went: a new gesture takes the
            //  user elsewhere, and a join run after it brought the app back over the Home Screen the new gesture went to: review of r5. The user's
            //  own actions stay: they run at this gesture's end instead -- DMSMAfterGestureUsers, logic test L3)
            if (gSMAfterGesture.count) {
                NSMutableArray *users = [NSMutableArray array];
                for (NSArray *w in gSMAfterGesture) if (DMSMAfterGestureIsUsers(w)) [users addObject:w];
                NSUInteger left = gSMAfterGesture.count - users.count;
                if (left) DMLog([NSString stringWithFormat:@"[smgesture] a new switcher gesture: %lu write(s) from the one before left", (unsigned long)left]);
                if (users.count) DMLog([NSString stringWithFormat:@"[smgesture] a new switcher gesture: the user's own %lu action(s) wait for its end", (unsigned long)users.count]);
                gSMAfterGesture = users.count ? users : nil;
            }
        }
        [gSMGestureTxs addObject:self];
        if (DMSMGTMovesWindow(self)) DMSMSaveStagesSoon(@"Stage Manager's own drag or resize");   // (163-SM: written after its end, SMSaveSoon.h)
        id st = DMSMGestureStageOnScreen();
        DMSMGestureHold(st);
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[smgesture] %@ began: holds %lu window(s)", NSStringFromClass(object_getClass(self)), (unsigned long)gSMGestureHeld.count]);
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[smgesture] begin: %@", e.reason]); }
}
static void DMSMGTDidComplete(id self, SEL _cmd) {
    o_SMGTDidComplete(self, _cmd);
    @try {
#if DEBUG
        SEL lr = NSSelectorFromString(@"isLiveResize");
        if (DMTestFlag("/tmp/msb-gesture-stuck") && DMSMGTGetter(self, lr, 'B') && ((BOOL (*)(id, SEL))objc_msgSend)(self, lr)) {   // (test: as if it never completed)
            if (!gSMGTStuck) gSMGTStuck = [NSMutableArray array];
            [gSMGTStuck addObject:self];
            DMLog([NSString stringWithFormat:@"[smgesture] (test) %@ completed after %.0f ms: kept as one that never completes, %lu write(s) waiting", NSStringFromClass(object_getClass(self)), (CACurrentMediaTime() - gSMGestureSince) * 1000.0, (unsigned long)gSMAfterGesture.count]);
            DMSMGestureWatchCap();
            return;
        }
#endif
        [gSMGestureTxs removeObject:self];
        gSMGestureEndedAt = CACurrentMediaTime();   // (its modifier may hold the stage a moment longer: SMGestureHold.h DMSMGestureModifierHolds)
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[smgesture] %@ ended after %.0f ms: %lu write(s) waiting", NSStringFromClass(object_getClass(self)), (CACurrentMediaTime() - gSMGestureSince) * 1000.0, (unsigned long)gSMAfterGesture.count]);
        if (!DMSMGestureLive()) { if (gSMAfterGesture.count) DMSMGestureFlushSoon(); else gSMGestureHeld = nil; }
        if (DMSMGTMovesWindow(self)) DMSMSaveStagesSoon(@"Stage Manager's own drag or resize"); else DMSMSaveStagesLook();   // (163-SM: 1.5 s after this end)
        DMSMBarsSettleSoon(@"a switcher gesture's end");   // (the top bar decided again once everything has settled: StatusBar.x)
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[smgesture] end: %@", e.reason]); }
}
static BOOL DMSMGTVoidMethod(Class c, SEL s) {   // (no arguments, no result: what our hooks are written for)
    Method m = c ? class_getInstanceMethod(c, s) : NULL;
    if (!m || method_getNumberOfArguments(m) != 2) return NO;
    char r[8] = {0};
    method_getReturnType(m, r, sizeof r);
    return r[0] == 'v';
}
// The previous / next app by a swipe along the bottom edge: SpringBoard's own switch to that app's stage stands since 1.5.2 (SMDesktop.h, nothing
// joins the desktop -- KT: like a Mac, like Aerial and Zetsu). A stage whose windows are all minimized is not one to go to: a minimized window
// lives in the Dock (a Mac's swipe between spaces never brings one back), and Aerial and Zetsu do nothing when the app swiped to is a window. Such a
// swipe stays where it is: the gesture's destination becomes 0 ("stay") at the one place a final destination becomes a transition request -- the
// Mac Switcher's way of taking a side swipe over (MacSwitcher.h DMMSWActivateWith). The stage it would go to: the neighbour of the stage under the
// finger in the switcher's list, 2 (the fingers went right: an older stage) after it, 1 before it.
static id (*o_SMSwipeActivate)(id, SEL, long long), (*o_SMSwipeActivateCE)(id, SEL, long long);
// (fromHome: a gesture that took no stage -- from the Home Screen -- goes to the most recent one with 2, as SpringBoard's own next layout from there;
//  the Stage Manager engine never asks for it: its desktop is the stage taken, DMSMGestureTakes)
static id DMSMSwipeTarget(id modifier, long long dest, BOOL fromHome) {
    if (dest != 1 && dest != 2) return nil;
    SEL list = NSSelectorFromString(@"appLayouts"), sel = NSSelectorFromString(@"_selectedAppLayoutIndex");
    if (![modifier respondsToSelector:list] || ![modifier respondsToSelector:sel] || !DMSMSigOK(modifier, list, DMSMSigObj(), "appLayouts")
        || !DMSMSigOK(modifier, sel, DMSMSigULongLong(), "_selectedAppLayoutIndex")) return nil;   // (both checked: logic test L5)
    id layouts = ((id (*)(id, SEL))objc_msgSend)(modifier, list);
    unsigned long long i = ((unsigned long long (*)(id, SEL))objc_msgSend)(modifier, sel);
    if (![layouts isKindOfClass:[NSArray class]]) return nil;
    if (i >= [layouts count]) {
        if (!fromHome || dest != 2 || ![layouts count]) return nil;
        id t = layouts[0];
        return DMSMIsStage(t) ? t : nil;
    }
    long long j = (long long)i + (dest == 2 ? 1 : -1);
    if (j < 0 || j >= (long long)[layouts count]) return nil;
    id t = layouts[(NSUInteger)j];
    return DMSMIsStage(t) ? t : nil;
}
static BOOL DMSMStageOnlyMinimizedWindows(id stage) {   // (every window of it minimized, none full screen: nothing of it is shown anywhere)
    NSDictionary *map = DMSMStageItemsMap(stage);
    if (!map.count) return NO;
    for (id it in map) {
        NSString *k = DMSMItemKey(it);
        if (!k.length || !DMSMIsMinimized(k) || DMSMAttrsFullScreen(map[it])) return NO;
    }
    return YES;
}
static id DMSMSwipeActivateWith(id self, SEL _cmd, long long dest, id (*orig)(id, SEL, long long)) {
    // (the Mac Switcher's own side swipe comes first: with two desktops or more, or while its slide follows the gesture, the swipe is its desktop
    //  switch and SpringBoard stays whatever stage is next -- MacSwitcher.h DMMSWActivateWith, whose hook may wrap this one or be wrapped by it)
    if (gMSWTrackEnding || (DMMSWGesturesOn() && DMMSWMulti())) return orig(self, _cmd, dest);
    @try {
        // Aerial, Zetsu, MilkyWay4: the app swiped to has one of our windows -- SpringBoard would open it full screen, under or over its window, and
        // our window rules took that full-screen scene for the window's: Zetsu on iPadOS 16 turned the full-screen app, and with it the whole screen,
        // to portrait on a landscape-locked iPad (1.4-1.5.1, iPad 2 16.7.7; its Flex frame and iPadOS 16's window orientation 1). Aerial does not let
        // SpringBoard switch to such an app at all, and Aerial and Zetsu on iPadOS 15 showed nothing either: the swipe stays where it is, on every
        // window engine (KT, 26 Oct: as Aerial and Zetsu do when the app swiped to is a window). The window is the app's place, as for a Dock tap.
        if (!DMSMEngine() && DMActiveEngine() != DMEngineNone && !DMTestFlag("/tmp/msb-swipe-nostay")) {
            id target = DMSMSwipeTarget(self, dest, YES);
            NSString *app = nil;
            for (id it in [target respondsToSelector:NSSelectorFromString(@"allItems")] ? DMCall(target, @"allItems") : nil) { app = DMSMItemBundle(it); if (app.length) break; }
#if DEBUG
            if (target && DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[swipe] destination %lld: SpringBoard would open %@%@", dest, app ?: @"?", app.length && DMHasWindowFor(app) ? @" (it has a window)" : @""]);
#endif
            if (app.length && DMHasWindowFor(app)) {
                DM_FEATURE_MARK("window-swipe-stays");
                DMLog([NSString stringWithFormat:@"[swipe] the swipe goes to %@, which has a window: it stays (destination %lld -> 0)", app, dest]);
                return orig(self, _cmd, 0);
            }
            return orig(self, _cmd, dest);
        }
        id target = DMSMFree() ? DMSMSwipeTarget(self, dest, NO) : nil;
#if DEBUG
        if (DMTestFlag("/tmp/msb-swipedebug")) {   // (debug, 17/18 check of 1.5.2 item 3: what the destination check reads)
            SEL ls = NSSelectorFromString(@"appLayouts"), si = NSSelectorFromString(@"_selectedAppLayoutIndex");
            NSArray *l = [self respondsToSelector:ls] ? ((id (*)(id, SEL))objc_msgSend)(self, ls) : nil;
            unsigned long long idx = [self respondsToSelector:si] ? ((unsigned long long (*)(id, SEL))objc_msgSend)(self, si) : ULLONG_MAX;
            NSMutableArray *rows = [NSMutableArray array];
            for (id a in ([l isKindOfClass:[NSArray class]] ? l : @[])) {
                NSMutableArray *k = [NSMutableArray array];
                for (id it in DMSMStageItemsMap(a)) [k addObject:[NSString stringWithFormat:@"%@%@", DMSMKeyText(DMSMItemKey(it)) ?: @"?", DMSMIsMinimized(DMSMItemKey(it)) ? @" (min)" : @""]];
                [rows addObject:[NSString stringWithFormat:@"%@[%@]", NSStringFromClass([a class]), [k componentsJoinedByString:@", "]]];
            }
            DMLog([NSString stringWithFormat:@"[smswipe] check: %@ destination %lld, engine free %d, %lu app layouts, selected index %llu, target %@: %@", NSStringFromClass([self class]), dest, DMSMFree(),
                (unsigned long)rows.count, idx, target ? @"found" : @"none", [rows componentsJoinedByString:@" | "]]);
        }
        if (target && DMTestFlag("/tmp/macstatusbar-debug")) {
            NSMutableArray *names = [NSMutableArray array]; for (id it in DMSMStageItemsMap(target)) [names addObject:DMSMKeyText(DMSMItemKey(it)) ?: @"?"];
            DMLog([NSString stringWithFormat:@"[smswipe] destination %lld: the stage it goes to holds %@%@", dest, [names componentsJoinedByString:@", "], DMSMStageOnlyMinimizedWindows(target) ? @" (minimized windows only)" : @""]);
        }
#endif
        if (target && DMSMStageOnlyMinimizedWindows(target)) {
            DM_FEATURE_MARK("sm-swipe-skips-minimized");
            DMLog([NSString stringWithFormat:@"[smswipe] the swipe goes to a stage of minimized windows only: it stays (destination %lld -> 0)", dest]);
            return orig(self, _cmd, 0);   // (0: stay on the current layout)
        }
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[smswipe] destination check: %@", e.reason]); }
    return orig(self, _cmd, dest);
}
static id DMSMSwipeActivate(id self, SEL _cmd, long long dest) { return DMSMSwipeActivateWith(self, _cmd, dest, o_SMSwipeActivate); }
static id DMSMSwipeActivateCE(id self, SEL _cmd, long long dest) { return DMSMSwipeActivateWith(self, _cmd, dest, o_SMSwipeActivateCE); }
// The stage a switcher gesture takes: SpringBoard's own pick is the stage under the finger (-[SBDeckSwitcherPanGestureWorkspaceTransaction
// selectedAppLayoutForGestureRecognizer:], the item container at the touch). The engine's desktop shows the Home Screen around its windows
// (SMDesktop.h's floor) and its windows end above the Dock: with no window near the finger a gesture from the bottom edge took no stage, so a swipe
// along the bottom edge went nowhere -- the previous app never came back from a desktop of windows (1.4-1.5.1, "only the desktop's own windows",
// iPad 2 26 Oct: "selected -"). Then the desktop on screen is the stage it takes, as with a window under the finger: a side swipe goes to the
// stage next to it; a swipe up for Home keeps the windows still (SMHome.h B2) and the Home rule keeps them; a hold takes the desktop's card into
// the App Switcher (the Mac Switcher instead, with it on).
// Only for a gesture on the iPad's own screen (1.8.7, iPad 2 16.7.7 d41 07:46:54, Safe Mode): every display has its own switcher and its own gesture
// transaction, and the desktop taken is the iPad's stage, which is in no other display's list. A push at the TV's bottom edge with no TV stage under
// the pointer, while the iPad showed a window, gave the TV's transaction the iPad's stage; SpringBoard looked it up in the TV switcher's list
// (-indexOfObject:, no not-found check), and -[SBSwitcherModifier appLayoutsToCacheSnapshotsWithVisibleRange:...] threw NSRangeException
// {NSNotFound, 1}. Another display's gesture keeps SpringBoard's own pick (its own desktop is not taken: the TV's switcher would need its own
// stage in its own list, never read there). Which display: three reads of the transaction, each 1 the iPad's, 0 another display's, -1 not read
// here. The rule (plain C, Mac test test-smgesturedisplay): taken only when no read says another display and one says the iPad's -- or none
// could be read and the iPad has no other display (as before: the iPad alone).
static BOOL DMSMGestureTakesOnIPad(int controller, int request, int screen, BOOL otherDisplay) {
    if (controller == 0 || request == 0 || screen == 0) return NO;
    if (controller == 1 || request == 1 || screen == 1) return YES;
    return !otherDisplay;
}
// (1) the switcher the transaction serves: -[SBFluidSwitcherGestureWorkspaceTransaction switcherController] (18.5's: its
//     -initWithTransitionRequest:switcherController:delegate:, and -selectedAppLayoutForGestureRecognizer: reads its windowManagementStyle), the
//     coordinator's switcher of one of SpringBoard's window scenes, on the iPad's screen or on another. Anything else is not read.
static int DMSMGestureReadController(id tx) {
    SEL s = NSSelectorFromString(@"switcherController"), forScene = NSSelectorFromString(@"switcherControllerForWindowScene:");
    if (![tx respondsToSelector:s] || !DMSMSigOK(tx, s, DMSMSigObj(), "switcherController")) return -1;
    id its = ((id (*)(id, SEL))objc_msgSend)(tx, s), coord = DMSMCoordinator();
    if (!its || ![coord respondsToSelector:forScene] || !DMSMSigOK(coord, forScene, DMSMSigObjObj(), "switcherControllerForWindowScene:")) return -1;
    for (UIScene *sc in [UIApplication sharedApplication].connectedScenes) {
        if (![sc isKindOfClass:[UIWindowScene class]] || ((id (*)(id, SEL, id))objc_msgSend)(coord, forScene, sc) != its) continue;
        UIScreen *on = ((UIWindowScene *)sc).screen;
        return !on ? -1 : (on == [UIScreen mainScreen] ? 1 : 0);
    }
    return -1;
}
// (2) the display its transition request names: -[SBWorkspaceTransaction transitionRequest], -[SBWorkspaceTransitionRequest displayConfiguration]
//     (both on 18.5), its identity: the iPad's screen's, or another screen's.
static int DMSMGestureReadRequest(id tx) {
    SEL tr = NSSelectorFromString(@"transitionRequest"), dc = NSSelectorFromString(@"displayConfiguration");
    if (![tx respondsToSelector:tr] || !DMSMSigOK(tx, tr, DMSMSigObj(), "transitionRequest")) return -1;
    id req = ((id (*)(id, SEL))objc_msgSend)(tx, tr);
    if (![req respondsToSelector:dc] || !DMSMSigOK(req, dc, DMSMSigObj(), "displayConfiguration")) return -1;
    id cfg = ((id (*)(id, SEL))objc_msgSend)(req, dc);
    id ident = [cfg respondsToSelector:NSSelectorFromString(@"identity")] ? DMCall(cfg, @"identity") : nil, mainIdent = DMSMIdentityOfScreen([UIScreen mainScreen]);
    if (!ident || !mainIdent) return -1;
    if ([ident isEqual:mainIdent]) return 1;
    for (UIScreen *s in DMDispScreens()) if (s != [UIScreen mainScreen] && [ident isEqual:DMSMIdentityOfScreen(s)]) return 0;
    return -1;
}
// (3) the screen of the recognizer's window (as the Mac Switcher tells the TV's pointer push: MacSwitcher.h DMMSWPointerPush).
static int DMSMGestureReadScreen(id recognizer) {
    UIScreen *on = [recognizer isKindOfClass:[UIGestureRecognizer class]] ? ((UIGestureRecognizer *)recognizer).view.window.screen : nil;
    return !on ? -1 : (on == [UIScreen mainScreen] ? 1 : 0);
}
static BOOL DMSMGestureOtherDisplay(void) {   // (SpringBoard has a window scene on a screen other than the iPad's)
    for (UIScene *sc in [UIApplication sharedApplication].connectedScenes)
        if ([sc isKindOfClass:[UIWindowScene class]] && ((UIWindowScene *)sc).screen != [UIScreen mainScreen]) return YES;
    return NO;
}
static id (*o_SMGestureTakes)(id, SEL, id);
static id DMSMGestureTakes(id self, SEL _cmd, id recognizer) {
    id taken = o_SMGestureTakes(self, _cmd, recognizer);
    if (taken || !DMSMFree() || !gSMDeskHooked || gSMDeskOff) return taken;
    @try {
        int ctl = DMSMGestureReadController(self), req = DMSMGestureReadRequest(self), scr = DMSMGestureReadScreen(recognizer);
        BOOL other = DMSMGestureOtherDisplay();
        if (!DMSMGestureTakesOnIPad(ctl, req, scr, other)) {
            static BOOL told = NO;   // (none read with another display: said once per start in a release build -- the desktop is not taken while it is there)
            if (DMTestFlag("/tmp/macstatusbar-debug") || (!told && ctl < 0 && req < 0 && scr < 0)) {
                told = YES;
                DMLog([NSString stringWithFormat:@"[smgesture] no stage under the finger, a gesture %@: SpringBoard's own pick (switcher %d, request %d, screen %d)",
                       ctl < 0 && req < 0 && scr < 0 ? @"whose display could not be read with another display there" : @"on another display", ctl, req, scr]);
            }
            return taken;
        }
        id desk = DMSMShownMainStage();   // (the iPad's stage on screen, in application mode; nil at the Home Screen or in the App Switcher)
        NSDictionary *m = desk ? DMSMStageItemsMap(desk) : nil;
        BOOL windows = NO;
        for (id it in m) {
            if (DMSMAttrsFullScreen(m[it])) return taken;   // (a full-screen window fills the screen: SpringBoard's own pick stands)
            NSString *k = DMSMItemKey(it);
            if (k.length && !DMSMIsMinimized(k)) windows = YES;
        }
        if (!windows) return taken;
        DM_FEATURE_MARK("sm-gesture-takes-desktop");
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[smgesture] no stage under the finger: the gesture takes the desktop on screen (%lu window(s) over the Home Screen), as with a window under the finger", (unsigned long)m.count]);
        return desk;
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[smgesture] the stage a gesture takes: %@ -- SpringBoard's own pick", e.reason]); }
    return taken;
}
static void DMSMSwipeHookInstall(void) {   // (iPadOS 16's home gesture modifier; 17+'s Stage Manager one where it has the same method)
    static BOOL done = NO;   // (from the Stage Manager engine's start, or with a window engine from the launch hooks: DMTryHookWindowLaunch)
    if (done) return;
    done = YES;
    // (both hooks whatever the engine: this runs at SpringBoard's start, before the engine is picked -- the hooks ask which engine runs each time)
    {
        Class t = objc_getClass("SBDeckSwitcherPanGestureWorkspaceTransaction");
        SEL s = sel_registerName("selectedAppLayoutForGestureRecognizer:");
        Method m = t ? class_getInstanceMethod(t, s) : NULL;
        if (m && [DMSMSigOfMethod(m) isEqualToString:DMSMExpect(@encode(id), @encode(id), NULL)]) MSHookMessageEx(t, s, (IMP)DMSMGestureTakes, (IMP *)&o_SMGestureTakes);
        DMLog([NSString stringWithFormat:@"[smgesture] a gesture over the desktop's windows takes the desktop: %@", o_SMGestureTakes ? @"on" : @"not here (SpringBoard's own pick only)"]);
    }
    SEL a = sel_registerName("_responseForActivatingFinalDestination:");
    NSString *want = DMSMExpect(@encode(id), @encode(long long), NULL);
    Class c = objc_getClass("SBHomeGestureSwitcherModifier"), ce = objc_getClass("SBContinuousExposeHomeGestureSwitcherModifier");
    Method m = c ? class_getInstanceMethod(c, a) : NULL, mce = ce ? class_getInstanceMethod(ce, a) : NULL;
    if (m && [DMSMSigOfMethod(m) isEqualToString:want]) MSHookMessageEx(c, a, (IMP)DMSMSwipeActivate, (IMP *)&o_SMSwipeActivate);
    if (mce && [DMSMSigOfMethod(mce) isEqualToString:want]) MSHookMessageEx(ce, a, (IMP)DMSMSwipeActivateCE, (IMP *)&o_SMSwipeActivateCE);
    DMLog([NSString stringWithFormat:@"[smswipe] a swipe to the previous app: a Stage Manager stage of minimized windows, or an app with a window of another engine, is not one to go to (%@%@)", o_SMSwipeActivate ? @"home gesture" : @"-", o_SMSwipeActivateCE ? @", Stage Manager's home gesture" : @""]);
}
// A guard behind the hold above (GitHub #12, 16.3.1; iPadOS 16, see its install below): SpringBoard's modifiers
// give this method a visible range that starts at [appLayouts indexOfObject:] of their own stage, with no not-found check, and -[NSArray subarrayWithRange:] then
// throws. A range that starts past the list caches no snapshots (a few not cached ahead); any other goes on as SpringBoard built it. Every time it fires it is a
// stage that left the list under a modifier: logged each time in a debug build, and once in the verdict Report a Problem shows in a release build.
static id (*o_SMCacheRange)(id, SEL, NSRange, unsigned long long, BOOL);
static SEL gSMCacheList;   // (-[SBSwitcherModifier appLayouts], an object getter: its shape checked once at the install -- the hook runs at every snapshot
                           //  cache update of every modifier class, too many classes for a check per class)
static id DMSMCacheRange(id self, SEL _cmd, NSRange visible, unsigned long long count, BOOL biasForward) {
    NSArray *outside = nil;
    @try {
        SEL list = gSMCacheList;
        id all = list && [self respondsToSelector:list] ? ((id (*)(id, SEL))objc_msgSend)(self, list) : nil;
        if ([all isKindOfClass:[NSArray class]] && visible.location >= ((NSArray *)all).count) {
            outside = all;
            DM_FEATURE_MARK("sm-snapshot-cache-guard");
            DMLog([NSString stringWithFormat:@"[smgesture] %@: the snapshots' visible range starts at %lu of %lu app layouts: none cached (a stage left the list under its modifier)",
                   NSStringFromClass(object_getClass(self)), (unsigned long)visible.location, (unsigned long)outside.count]);
            DMSMAPIFail(@"the App Switcher's snapshot cache", @"a visible range past the switcher's list: none cached");
        }
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[smgesture] the snapshot cache's guard: %@", e.reason]); }
    return outside ? @[] : o_SMCacheRange(self, _cmd, visible, count, biasForward);
}
// (iPadOS 16 only: 18.5's SpringBoard checks for NSNotFound itself -- -[SBHomeGestureSwitcherModifier appLayoutsToCacheSnapshots] gives 0 for it, the
//  range method returns none for it, and -appLayoutsToCacheFullsizeSnapshots clips its range: read in 18.5's SpringBoard, 22F76.) The method's
//  argument types are compared, not its encoding's frame offsets: 1.8.4 to 1.8.7 compared the whole string with "@48@0:8{_NSRange=QQ}16Q32B40", but
//  the compiler writes "@44@0:8{_NSRange=QQ}16Q32B40" (a BOOL argument counts 4 bytes in the frame size), so the guard was never installed on any
//  iPad ("not as read on 16.7.7 here" at every start of the iPad 2 16.7.7, d41) and the TV gesture's crash above went straight to SpringBoard's throw.
static void DMSMCacheRangeInstall(void) {
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion != 16) return;
    Class c = objc_getClass("SBSwitcherModifier");
    SEL s = sel_registerName("appLayoutsToCacheSnapshotsWithVisibleRange:numberOfSnapshotsToCache:biasForward:");
    Method m = c ? class_getInstanceMethod(c, s) : NULL;
    NSString *have = DMSMSigOfMethod(m), *want = DMSMExpect(@encode(id), @encode(NSRange), @encode(unsigned long long), @encode(BOOL), NULL);
    SEL list = sel_registerName("appLayouts");
    NSString *listHave = c ? DMSMSigOfMethod(class_getInstanceMethod(c, list)) : nil;
    if (![have isEqualToString:want] || ![listHave isEqualToString:DMSMSigObj()]) {
        DMLog([NSString stringWithFormat:@"[smgesture] the snapshots' cache method is not as expected here (%@, not %@; its list %@): no guard on it", have ?: @"missing", want, listHave ?: @"missing"]);
        return;
    }
    gSMCacheList = list;
    MSHookMessageEx(c, s, (IMP)DMSMCacheRange, (IMP *)&o_SMCacheRange);
    DMLog(o_SMCacheRange ? @"[smgesture] the snapshots' cache: a visible range past the switcher's list caches none (GitHub #12 guard)" : @"[smgesture] the snapshots' cache guard did not go in");
}
// From the Stage Manager engine's start (StatusBar.x, with %init(SMEngine)): the engine only, never on iPadOS 15 or with another engine.
MSBD_STAGE_MODULE_SHARED void DMSMGestureHoldInstall(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    DMSMSwipeHookInstall();
    DMSMCacheRangeInstall();
    Class c = objc_getClass("SBFluidSwitcherGestureWorkspaceTransaction");
    SEL b = sel_registerName("_begin"), d = sel_registerName("_didComplete");
    if (!DMSMGTVoidMethod(c, b) || !DMSMGTVoidMethod(c, d)) {
        DMLog(@"[smgesture] the switcher gesture's transaction is not as expected here: its end is taken as a moment after the gesture's own end");
        return;
    }
    DM_FEATURE_MARK("sm-gesture-hold");
    MSHookMessageEx(c, b, (IMP)DMSMGTBegin, (IMP *)&o_SMGTBegin);
    MSHookMessageEx(c, d, (IMP)DMSMGTDidComplete, (IMP *)&o_SMGTDidComplete);
    gSMGestureHooked = o_SMGTBegin && o_SMGTDidComplete;
    DMLog(gSMGestureHooked ? @"[smgesture] a switcher gesture's stage is left alone until its transition is over" : @"[smgesture] the gesture transaction's hooks did not go in: the moment after the gesture's own end is used");
}
// ==== END SECTION: SMGestureHook.h ====
// ==== SECTION: SMAfterHome.h ====
// SMAfterHome.h -- the red light on a desktop's last window: its stage leaves the App Switcher once the Home transition that takes the window off
// the screen is over (1.5.2: the black "ghost" cards in the App Switcher on iPadOS 17 and 18). Included by StatusBar.x after SMGestureHook.h
// (DMSMHomeStateOf, SMHome.h, is above it); DMSMWindowAction (StatusBar.x) calls DMSMAfterOurHome, declared before it.
//   SpringBoard ends every layout transition in -[SBMainSwitcherControllerCoordinator layoutStateTransitionCoordinator:
//   transitionDidEndWithTransitionContext:], which puts the stage the transition left back at the front of the App Switcher's list
//   (-_addAppLayoutToFront:removeAppLayout: -> -[SBAppSwitcherModel addToFront:]; traced on 17.5.1 and 18.5 with swtrace_, 26 Oct). The desktop's
//   last window goes to the Home Screen first and its stage was taken out 0.6 s later (-deleteAppLayoutForDisplayItem:, the same model removal the
//   App Switcher's swipe-up runs, which also quits the app as a user quit). When the Home transition ended after that -- 0.75 s after the request
//   on the A12Z's 18.5, 0.41 s on a quiet 17.5 iPad and later when it is busy -- its end put the stage back: the app just quit, its pictures
//   dropped with the quit, a black card in the App Switcher; after a respring that stage even came back as the desktop and started the app again.
//   Now the removal waits for the end of THE Home transition we asked for, and runs on the next turn of the main queue, after SpringBoard's own
//   bookkeeping -- as the App Switcher's swipe-up runs, with no transition in flight. That Home is known by its number (SMHome.h: each real Home of
//   ours numbers the transition context it builds, DMSMRealHomeGenOf): any other transition that ends meanwhile -- the App Switcher opening or
//   closing, a Mac Switcher desktop switch, already running when the red light was clicked -- is not it, whatever its end state shows (code review
//   CR1: the first transition whose end state did not show the window, or whose end state could not be read, ran the removal; SpringBoard's later
//   Home end put the stage back -- the ghost card again). Our Home's end seen but its end state not readable here: 0.6 s after it, not at once.
//   SpringBoard's own Home press standing in for our Home (SMHome.h's fallback, unnumbered): a transition to the Home Screen that ends within 3 s,
//   its end state read as the Home Screen. Where no end can be told (the end method missing or of another signature, the context not readable)
//   the removal keeps its 0.6 s wait; one that has waited 4 s runs anyway. A window on screen again when its removal runs after the Home was seen
//   is one the user opened again: left open (DMSMAfterHomeEnded).
static NSMutableArray<NSArray *> *gSMAfterHome;   // (removals waiting: @[what, the window's display item, block, our Home's number (0: the press), when])
static BOOL gSMAfterHomeHooked = NO;
static const CFTimeInterval kSMAfterHomeMaxWait = 4.0;   // (also covers a Home that waits for a switcher gesture's end first, SMGestureHold.h: 3 s at most)

static BOOL gSMAfterHomeEnded = NO;   // (while a removal runs: it runs because the Home transition was seen to end -- not the 4 s / 0.6 s wait)
MSBD_STAGE_MODULE_SHARED BOOL DMSMAfterHomeEnded(void) { return gSMAfterHomeEnded; }
static void DMSMAfterHomeRun(NSArray *w, NSString *why, BOOL ended) {
    dispatch_async(dispatch_get_main_queue(), ^{   // (never inside SpringBoard's own call: the next turn of the main queue)
        DMLog([NSString stringWithFormat:@"[smengine] %@: %@", w[0], why]);
        gSMAfterHomeEnded = ended;
        @try { ((dispatch_block_t)w[2])(); }
        @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[smengine] %@ failed: %@", w[0], e.reason]); }
        gSMAfterHomeEnded = NO;
    });
}
// The TV desktop's last window (1.8.8.2, B86): the TV's own empty desktop is asked for FIRST, while the window's stage is still Stage Manager's and
// on screen there (StatusBar.x DMSMTVEmptyFirst), and the stage leaves the model once that transition is over -- as the iPad's last window goes Home
// first. B86's first version took the stage out first and asked after: SpringBoard began the TV's transition from a layout state naming a stage no
// longer in its switcher's model and raised inside it ("Trying to add an icon overlay but the item container for this app layout doesn't exist");
// the transition it had begun never finished, and every later transition -- every app launch, anywhere -- waited behind it until a SpringBoard
// restart (iPadOS 18.5, twice). The end that counts: one on that display of our request (its event label) or one that ended at its empty desktop;
// none seen in 4 s: the removal runs once the stage is off screen, never while it is on screen (DMSMAfterTVEmptyCap). Meanwhile the app's own
// switcher clean-up after a force quit waits with it
// (DMSMAfterTVEmptyHolds): no stage of the app leaves the model while that transition may still have to begin.
static NSMutableArray<NSArray *> *gSMAfterTVEmpty;   // (@[what, the display's identity, the window's display item, block(ended), when, blocks held])
static NSString *const kSMTVEmptyLabel = @"MSBDDisplayEmptyDesktop";   // (MacSwitcherSM.h DMMSWSMRequestEmpty's event label)
#ifndef MSBD_TV_EMPTY_LONGEST
#define MSBD_TV_EMPTY_LONGEST 30.0   // (tools/test-tvemptyfirst builds with a shorter one)
#endif
static const CFTimeInterval kSMAfterTVEmptyLongest = MSBD_TV_EMPTY_LONGEST;
// (review 1.8.8.2) The window's stage still on screen: the TV's state still names it or its window is still there (the TV's transition to its empty
// desktop has not begun yet -- queued behind another -- or is still running), or the iPad shows it (the TV unplugged meanwhile: SpringBoard moved
// its stage there). A stage on screen is never taken out: a state naming a stage the model no longer has is the very state SpringBoard raised in,
// inside a transition it then never finished. NO: no stage holds the window, or none of that.
MSBD_STAGE_MODULE_SHARED BOOL DMSMTVStageStillShown(id identity, id item) {
    id st = nil;
    for (id al in DMSMRecentStages()) if (DMSMStageItemsMap(al)[item]) { st = al; break; }
    if (!st) return NO;
    id named = DMMSWSMStateStage(identity), ipad = DMSMShownMainStage();
    return (named && (named == st || [named isEqual:st])) || DMSMStageShownOnDisplay(st, identity) || (ipad && (ipad == st || [ipad isEqual:st]));
}
static void DMSMAfterTVEmptyRun(NSArray *w, NSString *why, BOOL ended) {
    if ([gSMAfterTVEmpty indexOfObjectIdenticalTo:w] == NSNotFound) return;
    [gSMAfterTVEmpty removeObjectIdenticalTo:w];
    dispatch_async(dispatch_get_main_queue(), ^{   // (never inside SpringBoard's own call: the next turn of the main queue)
        DMLog([NSString stringWithFormat:@"[smengine] %@: %@", w[0], why]);
        @try { ((void (^)(BOOL))w[3])(ended); }
        @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[smengine] %@ failed: %@", w[0], e.reason]); }
        // (the app's held switcher clean-up deletes its stages: not while one is on screen again -- opened again meanwhile)
        if ([(NSArray *)w[5] count] && DMSMTVStageStillShown(w[1], w[2])) {
            DMLog([NSString stringWithFormat:@"[smengine] %@: its stage is on screen again: the app's switcher clean-up is not run", w[0]]);
            return;
        }
        for (dispatch_block_t b in (NSArray *)w[5]) {
            @try { b(); } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[smengine] %@: a held clean-up failed: %@", w[0], e.reason]); }
        }
    });
}
// (review 1.8.8.2) No end seen in 4 s: the removal runs only once the window's stage is off screen (the TV's transition over, its end not seen here);
// while it is still on screen that transition may still be to come or running -- read again every second, the end still awaited; after 30 s still on
// screen: left in the model with nothing run (the app was ended all the same; SpringBoard's own clean-up of it then begins from a state it knows).
static void DMSMAfterTVEmptyCap(NSArray *w) {
    if ([gSMAfterTVEmpty indexOfObjectIdenticalTo:w] == NSNotFound) return;
    double waited = CACurrentMediaTime() - [w[4] doubleValue];
    if (DMSMTVStageStillShown(w[1], w[2])) {
        if (waited < kSMAfterTVEmptyLongest) {
            if (waited < kSMAfterHomeMaxWait + 0.5) DMLog([NSString stringWithFormat:@"[smengine] %@: no end of the TV's empty desktop seen in 4 s and its stage is still on screen: not taken out, it waits on", w[0]]);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSMAfterTVEmptyCap(w); });
            return;
        }
        [gSMAfterTVEmpty removeObjectIdenticalTo:w];
        DMLog([NSString stringWithFormat:@"[smengine] %@: still on screen after %.0f s: left in the model, nothing run", w[0], waited]);
        return;
    }
    DMSMAfterTVEmptyRun(w, gSMAfterHomeHooked ? @"no end of the TV's empty desktop seen, its stage off screen: now" : @"its stage off screen (the end of SpringBoard's transitions is not seen here): now", NO);
}
// A transition on another display ended: the TV's empty desktop we asked for there, or one that ended at its empty desktop.
static void DMSMAfterTVEmptyEnded(id did, id ac, BOOL toRead, long long env) {
    if (!gSMAfterTVEmpty.count) return;
    SEL rq = NSSelectorFromString(@"request"), lb = NSSelectorFromString(@"eventLabel");
    id req = [ac respondsToSelector:rq] && DMSMSigOK(ac, rq, DMSMSigObj(), "request") ? ((id (*)(id, SEL))objc_msgSend)(ac, rq) : nil;
    id label = [req respondsToSelector:lb] && DMSMSigOK(req, lb, DMSMSigObj(), "eventLabel") ? ((id (*)(id, SEL))objc_msgSend)(req, lb) : nil;
    BOOL ours = [label isKindOfClass:[NSString class]] && [label isEqualToString:kSMTVEmptyLabel];
    for (NSArray *w in [gSMAfterTVEmpty copy]) {
        if (![w[1] isEqual:did]) continue;
        if (!ours && !(toRead && env == 1)) {
            DMLog([NSString stringWithFormat:@"[smengine] %@: a transition ended there that is not its empty desktop (its end state %@): it waits on", w[0], toRead ? [NSString stringWithFormat:@"environment %lld", env] : @"not readable"]);
            continue;
        }
        DMSMAfterTVEmptyRun(w, ours ? @"the TV's empty desktop we asked for is there" : @"that display is at its empty desktop", YES);
    }
}
// The TV desktop's last window: block(ended) once that display's empty desktop transition is over (ended YES), or with no end seen in 4 s once its
// stage is off screen (NO; above).
MSBD_STAGE_MODULE_SHARED void DMSMAfterTVEmpty(NSString *what, id identity, id item, void (^block)(BOOL ended)) {
    if (!block || !identity || !item) return;
    if (!gSMAfterTVEmpty) gSMAfterTVEmpty = [NSMutableArray array];
    NSArray *w = @[what ?: @"a TV window's removal", identity, item, [block copy], @(CACurrentMediaTime()), [NSMutableArray array]];
    [gSMAfterTVEmpty addObject:w];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kSMAfterHomeMaxWait * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSMAfterTVEmptyCap(w); });
}
// B1: one of several windows on another display closed or minimized. SpringBoard carries the window's own Close out on its RECORD of what a display
// shows -- the layout state of the window scene whose display the window's scene handle names (iPadOS 18.5, -[SBMainSwitcherControllerCoordinator
// handleApplicationSceneEntityDestructionIntent:forEntities:]) --: the record's windows less this one are that display's next stage. On 11 Nov the
// record held neither of the two other windows the TV showed: the close emptied the TV and SpringBoard raised inside it ("Trying to add an icon overlay
// but the item container for this app layout doesn't exist"). So the record is read first, the way SpringBoard will read it. A window of the stage
// missing there: a moment for a transition on its way, then the stage is asked for once more, whole (a transition writes the record, and it gives each
// window's scene to that display), and the action runs as soon as the record is right; still not after 3 s: the window stays open. The app's own
// switcher clean-up after a quit takes its windows out the same way, so it waits with it (DMSMAfterTVEmptyHolds).
static NSMutableArray<NSMutableDictionary *> *gSMTVRecordWaits;   // (k: the window's key, item, name, users, asked, n: looks, held: the clean-ups held)
// How many of the stage's windows SpringBoard's record lacks; -1: not readable. where (for the log): what the record names.
__attribute__((noinline)) static int DMSMTVRecordMissing(id stage, id item, NSString **where) {
    id identity = DMSMStageDisplayIdentity(stage);
    id e = DMSMEntityForStageItem(stage, item);
    SEL hs = NSSelectorFromString(@"sceneHandle"), di = NSSelectorFromString(@"displayIdentity"), lp = NSSelectorFromString(@"layoutStateProvider"), ls = NSSelectorFromString(@"layoutState");
    id handle = [e respondsToSelector:hs] ? DMCall(e, @"sceneHandle") : nil;
    id on = ([handle respondsToSelector:di] ? DMCall(handle, @"displayIdentity") : nil) ?: identity;   // (the display SpringBoard will close it on)
    for (UIScene *sc in [UIApplication sharedApplication].connectedScenes) {
        if (![sc isKindOfClass:[UIWindowScene class]] || ![sc respondsToSelector:lp] || ![DMSMIdentityOfScreen(((UIWindowScene *)sc).screen) isEqual:on]) continue;
        id provider = DMCall(sc, @"layoutStateProvider");
        id state = [provider respondsToSelector:ls] ? DMCall(provider, @"layoutState") : nil;
        long long env = 0; id named = nil;
        if (!DMSMHomeStateOf(state, &env, &named)) return -1;
        NSMutableArray<NSString *> *has = [NSMutableArray array];
        if (env != 1) for (id it in named ? DMSMStageItemsMap(named) : nil) { NSString *k = DMSMItemKey(it); if (k) [has addObject:k]; }
        int missing = 0;
        for (id it in DMSMStageItemsMap(stage)) if (![has containsObject:DMSMItemKey(it) ?: @""]) missing++;
        NSMutableArray<NSString *> *said = [NSMutableArray array]; for (NSString *k in has) [said addObject:DMSMKeyText(k)];
        if (where) *where = [NSString stringWithFormat:@"%@, environment %lld: %@", [on isEqual:identity] ? @"that display" : @"ANOTHER display (its scene is still that one's)", env, said.count ? [said componentsJoinedByString:@", "] : @"no window"];
        return missing;
    }
    return -1;
}
// The stage asked for again, whole: every window in its role at its place, the front one in front.
static BOOL DMSMTVRecordAsk(id stage) {
    NSDictionary *map = DMSMStageItemsMap(stage);
    NSMutableArray *plan = [NSMutableArray array]; id front = nil; long long newest = LLONG_MIN;
    for (id it in map) {
        id a = map[it], e = DMSMEntityForStageItem(stage, it);   // (each window's own scene)
        long long role = DMSMRoleOr(stage, it, 0), t = DMSMAttrTimeOr(a, 0);
        if (!e || role <= 0) return NO;
        [plan addObject:@[e, @(role), a]];
        if (t > newest) { newest = t; front = e; }
    }
    id identity = DMSMStageDisplayIdentity(stage);
    return DMSMRequestPlan(identity, NO, @"MSBDStageRecord", DMSMPlanFitted(identity, plan), nil, front, YES);
}
__attribute__((noinline)) static void DMSMTVRecordLook(NSMutableDictionary *w) {
    NSString *wk = w[@"k"], *where = nil;
    id st = nil;
    for (id al in DMSMRecentStages()) if (DMSMStageItemsMap(al)[w[@"item"]]) { st = al; break; }
    id identity = st ? DMSMStageDisplayIdentity(st) : nil;
    // (closed, moved to the iPad, alone or off screen meanwhile: nothing of this left to wait for)
    BOOL still = st && !DMSMIsMainIdentity(identity) && [DMSMStageItemsMap(st) count] > 1 && DMSMStageShownOnDisplay(st, identity);
    int missing = still ? DMSMTVRecordMissing(st, w[@"item"], &where) : 0, looks = [w[@"n"] intValue] + 1;
    int step = DMSMTVRecordStep(missing, [w[@"asked"] boolValue], looks);
    w[@"n"] = @(looks);
    if (step == kMSBDTVRecordAsk) {
        BOOL ok = DMSMTVRecordAsk(st);
        DMLog([NSString stringWithFormat:@"[smengine] %@: SpringBoard's record (%@) lacks %d of the %lu windows shown: the stage %@", w[@"what"], where ?: @"?", missing, (unsigned long)[DMSMStageItemsMap(st) count], ok ? @"asked for once more, whole" : @"could not be asked for"]);
        w[@"asked"] = @YES; w[@"n"] = @0;
    }
    if (step == kMSBDTVRecordAsk || step == kMSBDTVRecordWait) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSMTVRecordLook(w); });
        return;
    }
    [gSMTVRecordWaits removeObjectIdenticalTo:w];
    if (step == kMSBDTVRecordLeave) {   // (the clean-ups held take the window out of the same record: not run either)
        DMLog([NSString stringWithFormat:@"[smengine] %@: SpringBoard's record (%@) still lacks %d window(s): NOT run, the window stays", w[@"what"], where ?: @"?", missing]);
        return;
    }
    DMLog([NSString stringWithFormat:@"[smengine] %@: %@", w[@"what"], !st ? @"the window is gone already" : (still ? @"SpringBoard's record has every window: now" : @"its stage is another one now: the usual way")]);
    if (st && !MSBDWin_DMQuitReopenedSince(DMSMKeyBundle(wk), [w[@"at"] doubleValue])) DMSMWindowActionAs(wk, w[@"name"], [w[@"users"] boolValue]);
    NSArray *held = w[@"held"];
    if (held.count) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.45 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{   // (after the window's close, as DMForceQuitBundle's own)
        for (dispatch_block_t b in held) { @try { b(); } @catch (NSException *x) { DMLog([NSString stringWithFormat:@"[smengine] a held clean-up failed: %@", x.reason]); } }
    });
}
// The action is held (or waits already): YES. NO: run it now.
__attribute__((noinline)) MSBD_STAGE_MODULE_SHARED BOOL DMSMTVRecordFirst(id stage, id item, NSString *wk, NSString *name, BOOL users) {
    if (!item || !wk.length || [DMSMStageItemsMap(stage) count] < 2) return NO;
    for (NSDictionary *w in gSMTVRecordWaits) if ([w[@"k"] isEqualToString:wk]) return YES;   // (pressed again meanwhile: one action)
    if (!DMSMStageShownOnDisplay(stage, DMSMStageDisplayIdentity(stage))) return NO;
    if (DMSMTVRecordStep(DMSMTVRecordMissing(stage, item, NULL), NO, 0) == kMSBDTVRecordGo) return NO;
    DM_FEATURE_MARK("sm-tv-record-first");
    if (!gSMTVRecordWaits) gSMTVRecordWaits = [NSMutableArray array];
    NSMutableDictionary *w = [@{@"k": [wk copy], @"item": item, @"name": [name copy], @"users": @(users), @"n": @0, @"at": @(CACurrentMediaTime()), @"held": [NSMutableArray array],
                                @"what": [NSString stringWithFormat:@"%@ on %@ (one of %lu on another display)", name, DMSMKeyText(wk), (unsigned long)[DMSMStageItemsMap(stage) count]]} mutableCopy];
    [gSMTVRecordWaits addObject:w];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSMTVRecordLook(w); });
    return YES;
}
// An app's switcher clean-up (DMForceQuitBundle) while the TV's empty desktop for its window there is still to come: held, and run right after
// that window's removal. NO: nothing waits for that app (run it now).
static BOOL DMSMAfterTVEmptyHolds(NSString *bundle, dispatch_block_t block) {
    if (!bundle.length || !block) return NO;
    for (NSDictionary *w in gSMTVRecordWaits) if ([DMSMItemBundle(w[@"item"]) isEqualToString:bundle]) { [(NSMutableArray *)w[@"held"] addObject:[block copy]]; return YES; }   // (B1, above)
    for (NSArray *w in gSMAfterTVEmpty) {
        if (![DMSMItemBundle(w[2]) isEqualToString:bundle]) continue;
        [(NSMutableArray *)w[5] addObject:[block copy]];
        DMLog([NSString stringWithFormat:@"[smengine] %@: the app's switcher clean-up waits for it", w[0]]);
        return YES;
    }
    return NO;
}
static void (*o_SMTransitionDidEnd)(id, SEL, id, id);
static void DMSMTransitionDidEnd(id self, SEL _cmd, id coordinator, id ctx) {
    o_SMTransitionDidEnd(self, _cmd, coordinator, ctx);   // (SpringBoard first: its end puts the stage it left at the front of the list)
    if (!gSMAfterHome.count && !gSMAfterTVEmpty.count) return;
    SEL toSel = NSSelectorFromString(@"toLayoutState"), appCtx = NSSelectorFromString(@"applicationTransitionContext");
    id to = ctx && [ctx respondsToSelector:toSel] && DMSMSigOK(ctx, toSel, DMSMSigObj(), "toLayoutState") ? ((id (*)(id, SEL))objc_msgSend)(ctx, toSel) : nil;
    id ac = ctx && [ctx respondsToSelector:appCtx] && DMSMSigOK(ctx, appCtx, DMSMSigObj(), "applicationTransitionContext") ? ((id (*)(id, SEL))objc_msgSend)(ctx, appCtx) : nil;
    if (!ac) return;   // (which transition this is can't be told: not ours -- the removal waits, at most 4 s)
    // (another display's transition -- the TV's -- is not the iPad's Home: left waiting; it may be the TV's empty desktop, above)
    if ([ac respondsToSelector:NSSelectorFromString(@"displayIdentity")]) {
        id did = DMCall(ac, @"displayIdentity");
        if (!DMSMIsMainIdentity(did)) {
            long long tenv = 0; id tstage = nil;
            BOOL tRead = to && DMSMHomeStateOf(to, &tenv, &tstage);
            DMSMAfterTVEmptyEnded(did, ac, tRead, tenv);
            return;
        }
    }
    if (!gSMAfterHome.count) return;
    NSUInteger gen = DMSMRealHomeGenOf(ac);   // (our real Home's number on this transition's context; 0: not a Home of ours)
    long long env = 0; id stage = nil;
    BOOL toRead = to && DMSMHomeStateOf(to, &env, &stage);
    for (NSArray *w in [gSMAfterHome copy]) {
        NSUInteger want = [w[3] unsignedIntegerValue];
        BOOL ours = want ? (gen && gen >= want)   // (that Home -- or a later Home of ours, which ended after it)
                         : (toRead && env == 1 && CACurrentMediaTime() - [w[4] doubleValue] < 3.0 && DMSMEntityFlag(DMCall(ac, @"activatingEntity"), @"isHomeScreenEntity"));   // (the press)
        if (!ours) {   // (another transition ends -- the App Switcher, a desktop switch --: the removal waits on)
            DMLog([NSString stringWithFormat:@"[smengine] %@: a transition ended that is not the Home we asked for (%@, its end state %@): it waits on", w[0],
                   gen ? [NSString stringWithFormat:@"our Home #%lu", (unsigned long)gen] : @"not ours", toRead ? [NSString stringWithFormat:@"environment %lld", env] : @"not readable"]);
            continue;
        }
        [gSMAfterHome removeObjectIdenticalTo:w];
        if (!toRead) {   // (our Home is over, but where it ended can't be read here: a little later, not at once)
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                DMSMAfterHomeRun(w, @"the Home transition we asked for is over (its end state not readable here: 0.6 s after it)", YES);
            });
            continue;
        }
        DMSMAfterHomeRun(w, [NSString stringWithFormat:@"the Home transition we asked for is over (%@)", want ? [NSString stringWithFormat:@"our Home #%lu", (unsigned long)gen] : @"SpringBoard's Home press"], YES);
    }
}
// The desktop's last window, closed (DMSMWindowAction): its removal once the Home transition we asked for is over (above).
MSBD_STAGE_MODULE_SHARED void DMSMAfterOurHome(NSString *what, id item, dispatch_block_t block) {
    if (!block) return;
    if (!gSMAfterHomeHooked || !item) {   // (its end is not seen here: the wait it always had)
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), block);
        return;
    }
    DM_FEATURE_MARK("sm-close-after-home");
    if (!gSMAfterHome) gSMAfterHome = [NSMutableArray array];
    // (the Home asked for just before -- SMHome.h DMSMGoHomeForReal: its number, or 0 when SpringBoard's own Home press stood in)
    NSUInteger want = gSMRealHomeAskedGen;
#if DEBUG
    if (want && DMTestFlag("/tmp/msb-afterhome-otherhome")) want++;   // (test: wait for a Home that never comes -- every end is "not ours", then the 4 s)
#endif
    NSArray *w = @[what ?: @"a window's removal", item, [block copy], @(want), @(CACurrentMediaTime())];
    [gSMAfterHome addObject:w];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kSMAfterHomeMaxWait * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if ([gSMAfterHome indexOfObjectIdenticalTo:w] == NSNotFound) return;
        [gSMAfterHome removeObjectIdenticalTo:w];
        DMSMAfterHomeRun(w, @"no end of the Home transition seen in 4 s: now", NO);
    });
}
MSBD_STAGE_MODULE_SHARED void DMSMAfterHomeInstall(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class c = objc_getClass("SBMainSwitcherControllerCoordinator");
    SEL s = sel_registerName("layoutStateTransitionCoordinator:transitionDidEndWithTransitionContext:");
    Method m = c ? class_getInstanceMethod(c, s) : NULL;
    if (!m || ![DMSMSigOfMethod(m) isEqualToString:DMSMExpect(@encode(void), @encode(id), @encode(id), NULL)]) {
        DMLog(@"[smengine] the end of SpringBoard's layout transitions is not as expected here: the desktop's last window leaves the App Switcher 0.6 s after the Home Screen is asked for");
        return;
    }
    MSHookMessageEx(c, s, (IMP)DMSMTransitionDidEnd, (IMP *)&o_SMTransitionDidEnd);
    gSMAfterHomeHooked = o_SMTransitionDidEnd != NULL;
    DMLog(gSMAfterHomeHooked ? @"[smengine] the desktop's last window leaves the App Switcher once the Home transition is over" : @"[smengine] the layout transition's end hook did not go in: 0.6 s after the Home Screen is asked for");
}
// ==== END SECTION: SMAfterHome.h ====
// ==== SECTION: SMCards.h ====
// SMCards.h -- iPadOS's App Switcher with the Stage Manager engine: one card per window, as Aerial, Zetsu and MilkyWay4 have it (1.7.1 item 6;
// KT, 30 Oct: "We don't group apps like that"). Included by StatusBar.x after SMAfterHome.h; installed by the engine's start-up check
// (DMSMCardsInstall), acts only for the engine (DMSMEngine).
// How SpringBoard draws its App Switcher (16.7.7 and 17.5.1, read on the iPads 30 Oct): the switcher's view controller (SBFluidSwitcherViewController)
// does not show its model's list (SBAppSwitcherModel: the recent stages, each an SBAppLayout) as it is -- -_rebuildCachedAdjustedAppLayouts asks its
// modifier stack for -adjustedAppLayoutsForAppLayouts: of that list ("unadjusted") and lays out what comes back ("adjusted"), and maps each window
// (leaf app layout) both to the card it is shown in (_leafAppLayoutsToAdjustedAppLayouts) and to the stage of the model it lives in
// (_leafAppLayoutsToRecencyAppLayouts). With Stage Manager on, the App Switcher's own modifier is SBAppSwitcherContinuousExposeSwitcherModifier
// ("Fluid Switcher Multitasking Modifier", under SBContinuousExposeRootSwitcherModifier), whose answer is the model's main-environment stages: a
// stage of several windows is one card. Apple's own SBSplitAllDisplayItemsSwitcherModifier answers each window of every stage as a card of its own
// (-[SBAppLayout appLayoutWithItemsPassingTest:]) on the way into App Expose, so the view controller knows cards that are a stage's window:
//  - the list: the App Switcher's answer shows each stage as its windows (DMSMCardsAdjusted, only while the App Switcher is the switcher's state,
//    DMSMCardsInSwitcher; a stage a switcher gesture holds stays whole until the gesture is over, DMSMCardsHeld), and its piles follow (below);
//  - a tap: the App Switcher modifier asks for +[SBSwitcherTransitionRequest requestForActivatingAppLayout:] of the card -- the window alone;
//    noted here (DMSMCardsTap), the transition becomes the desktop with that window in front (SMDesktop.h DMSMJoinWindowCard), a window of
//    another Mac Switcher desktop comes here or its desktop comes (MSWAppDesk.h's Bring or Go);
//  - a swipe up: -killContainer:forReason: tells the coordinator -switcherContentController:deletedDisplayItem:inAppLayout:forReason: for each
//    window of the card, with the stage it lives in -- SpringBoard's own removal of that one window (-_removeDisplayItem:forReason:...: the window
//    leaves its stage, its scene ends, its app quits), the other windows of the stage stay.
// Nothing is written to the model: the stages (our desktops), the strip, Command-Tab's own recents and Stage Manager's restore after a respring are
// untouched -- it is how the list is drawn.
// iPadOS 18 (read on the A12Z, 18.5, 30 Oct): the same calls and type encodings. Its App Switcher modifier would split the stages itself under
// Stage Manager's "additive model" (-adjustedAppLayoutsForAppLayouts: then answers each window alone, its piles are each card's own), a
// SpringBoard feature flag (SpringBoard/AdditiveModel) not declared on 18.5 -- so 18.5 answers the stages, and the piles and a card's stage come
// from the view controller (super), as on 16 and 17. Its new _currentAppLayout (the transition's toAppLayout) is only compared with a removed card
// (-handleRemovalEvent:: the App Switcher's background becomes the Home Screen when the stage it came from goes): a window's card is never equal to
// its stage, so a swipe-up keeps the desktop's other windows behind it. A tap's transition carries the display in its label (SMDeskJoin.h).
#include "SMCardPlan.h"

static id (*o_SMCardsAdjusted)(id, SEL, id);
static BOOL gSMCardsOn = NO;           // (the App Switcher's answer is ours)
static NSString *gSMCardsLast;         // (debug: the last answer shown, so the log tells only changes)
static NSHashTable *gSMCardsLeaves;    // (the windows the last split showed alone: a pile asks for them while they are shown, DMSMCardsPile)
static BOOL gSMCardsBailed = NO;       // (the App Switcher's last answer could not be split: its stages shown whole -- their piles stay whole too, DMSMCardsIdsOf)
static BOOL DMSMCardsWanted(void) {
    if (!gSMCardsOn) return NO;   // (the hooks are all in: DMSMCardsInstall)
#if DEBUG
    if (DMTestFlag("/tmp/msb-smcards-off")) return NO;   // (debug: Apple's stage cards, to compare)
#endif
    return DMSMEngine();
}
static NSString *DMSMCardsText(NSArray *layouts) {   // (debug: each card as its windows' apps, "Clock+Tips | Maps")
    NSMutableArray *parts = [NSMutableArray array];
    for (id al in layouts) {
        NSMutableArray *bs = [NSMutableArray array];
        id items = [al respondsToSelector:NSSelectorFromString(@"allItems")] ? DMCall(al, @"allItems") : nil;
        if ([items isKindOfClass:[NSArray class]]) for (id it in (NSArray *)items) [bs addObject:[[DMSMItemBundle(it) ?: @"?" componentsSeparatedByString:@"."] lastObject]];
        long long env = [al respondsToSelector:NSSelectorFromString(@"environment")] ? ((long long (*)(id, SEL))objc_msgSend)(al, NSSelectorFromString(@"environment")) : -1;
        [parts addObject:[NSString stringWithFormat:@"%@%@", [bs componentsJoinedByString:@"+"], env == 1 ? @"" : [NSString stringWithFormat:@" (env %lld)", env]]];
    }
    return [parts componentsJoinedByString:@" | "];
}
// ---- what a switcher gesture holds stays one card until the gesture is over ----
// SpringBoard's gesture modifiers keep the stage under the finger (SBGestureRootSwitcherModifier / SBHomeGestureSwitcherModifier /
// SBReduceMotionHomeGestureSwitcherModifier _selectedAppLayout, SBHomeGestureToSwitcherSwitcherModifier _appLayout, ...) and look it up in the
// shown list: -[SBHomeGestureToSwitcherSwitcherModifier appLayoutsToCacheSnapshots] takes [appLayouts indexOfObject:_appLayout] as a range's
// start without a not-found check. With that stage shown as its windows it raised (NSRangeException in -[NSArray subarrayWithRange:]) and
// SpringBoard went down at the end of a hold into the App Switcher (iPad 2, sm07, Mac Switcher off). So every stage a gesture modifier of the main
// switcher's modifier tree holds is shown whole while it does -- the stage the finger moves -- and as its windows once that modifier has gone (the
// switcher rebuilds its list after every modifier change: -_performEventResponse: -> -_rebuildCachedAdjustedAppLayouts). 18.5 holds it in
// SBContinuousExposeHomeGesture(Root)SwitcherModifier and SBHomeGestureToSwitcherSwitcherModifier _selectedAppLayout, whose
// -appLayoutsToCacheFullsizeSnapshots now takes [appLayouts indexOfObject:] of it (A12Z: three holds into the App Switcher, the stage whole until
// each gesture was over).
static Ivar gSMCardsRootIvar;   // (SBFluidSwitcherViewController._rootModifier)
static NSMutableDictionary<NSString *, NSArray<NSValue *> *> *gSMCardsHeldIvars;   // (per modifier class: its gesture classes' SBAppLayout ivars)
static NSArray<NSValue *> *DMSMCardsHeldIvarsOf(Class c) {
    NSString *name = NSStringFromClass(c);
    NSArray<NSValue *> *have = gSMCardsHeldIvars[name];
    if (have) return have;
    NSMutableArray<NSValue *> *out = [NSMutableArray array];
    for (Class k = c; k; k = class_getSuperclass(k)) {
        if (![NSStringFromClass(k) containsString:@"Gesture"]) continue;   // (the gestures' own modifiers; a card's own removal / insertion holds a card of the list)
        unsigned n = 0; Ivar *iv = class_copyIvarList(k, &n);
        for (unsigned i = 0; i < n; i++) { const char *t = ivar_getTypeEncoding(iv[i]); if (t && !strcmp(t, "@\"SBAppLayout\"")) [out addObject:[NSValue valueWithPointer:iv[i]]]; }
        free(iv);
    }
    if (!gSMCardsHeldIvars) gSMCardsHeldIvars = [NSMutableDictionary dictionary];
    gSMCardsHeldIvars[name] = out;
    return out;
}
static NSString *gSMCardsHeldLast;   // (debug: the last held set logged)
MSBD_STAGE_MODULE_SHARED NSSet *DMSMCardsHeld(void) {   // (the stages the main switcher's gesture modifiers hold now; nil: none)
    id vc = DMMainSwitcherContent();
    if (!vc) return nil;
    if (!gSMCardsRootIvar) gSMCardsRootIvar = class_getInstanceVariable(object_getClass(vc), "_rootModifier");
    id root = gSMCardsRootIvar ? object_getIvar(vc, gSMCardsRootIvar) : nil;
    if (!root) return nil;
    NSMutableSet *held = nil;
    NSMutableArray *todo = [NSMutableArray arrayWithObject:root];
    SEL en = NSSelectorFromString(@"enumerateChildModifiersWithBlock:");
    BOOL dbg = DMTestFlag("/tmp/msb-smcards-tree");   // (debug: the main switcher's modifier tree and every stage each modifier holds, on each change)
    NSMutableArray *treeText = dbg ? [NSMutableArray array] : nil;
    for (int n = 0; todo.count && n < 96; n++) {
        id m = todo.lastObject; [todo removeLastObject];
        if (dbg) {
            NSMutableString *t = [NSMutableString stringWithString:NSStringFromClass([m class])];
            for (Class k = object_getClass(m); k && k != [NSObject class]; k = class_getSuperclass(k)) {
                unsigned ni = 0; Ivar *iv = class_copyIvarList(k, &ni);
                for (unsigned i = 0; i < ni; i++) { const char *ty = ivar_getTypeEncoding(iv[i]); if (ty && !strcmp(ty, "@\"SBAppLayout\"")) { id al = object_getIvar(m, iv[i]); if (al) [t appendFormat:@" %s=%@", ivar_getName(iv[i]), DMSMCardsText(@[al])]; } }
                free(iv);
            }
            [treeText addObject:t];
        }
        for (NSValue *v in DMSMCardsHeldIvarsOf(object_getClass(m))) {
            id al = object_getIvar(m, (Ivar)v.pointerValue);
            if (!DMSMIsStage(al)) continue;
            if (!held) held = [NSMutableSet set];
            [held addObject:al];
        }
        if ([m respondsToSelector:en]) ((void (*)(id, SEL, id))objc_msgSend)(m, en, ^(id child, BOOL *stop) { if (child) [todo addObject:child]; });
    }
    if (dbg) {
        static NSString *lastTree;
        NSString *tt = [treeText componentsJoinedByString:@" / "];
        if (![tt isEqualToString:lastTree ?: @""]) { lastTree = tt; DMLog([NSString stringWithFormat:@"[smcards] tree: %@", tt]); }
    }
    if (DMTestFlag("/tmp/macstatusbar-debug")) {
        NSString *now = held.count ? DMSMCardsText(held.allObjects) : @"";
        if (![now isEqualToString:gSMCardsHeldLast ?: @""]) { gSMCardsHeldLast = now; DMLog([NSString stringWithFormat:@"[smcards] held by a switcher gesture (shown whole): %@", now.length ? now : @"none"]); }
    }
    return held;
}
// The App Switcher's own moments only: the main switcher's layout state is (or is going to) its App Switcher, environment 2. Its modifier is a
// child of the root in every environment and is asked along with the others; in application mode (the desktop on screen), at the Home Screen and
// in the transitions there (a desktop switch, an app-to-app swipe: SBContinuousExposeAppToAppModifier holds both stages) every list stays
// SpringBoard's own.
// Read from the main switcher's own layout context (SBFluidSwitcherLayoutContext): where its transition is going, from the transition's start
// (-transitioningToLayoutState -- the App Switcher's first layout is then already one card per window, so its scroll position is set for those
// cards), else its layout state. Until the code review of 30 Oct this was the environment of the last switcher transition event SpringBoard made
// (gEnvMode), which every switcher sends -- an external display's too -- and nothing clears: a TV's App Switcher, or a mode left from a transition
// that ended otherwise, could split the main App Switcher modifier's answer while the iPad's own display showed a desktop, where modifiers other
// than the gestures' (DMSMCardsHeld) may look a whole stage up in that list (the sm07 crash kind). The layout context's calls are type-checked; one
// that is not there (another iPadOS): its layout state alone, later by the length of the transition (DMSMCardsNoteShown scrolls once the cards
// became more).
static id DMSMCardsCtxState(id ctx, NSString *name) {
    SEL s = NSSelectorFromString(name);
    return [ctx respondsToSelector:s] && DMSMSigOK(ctx, s, DMSMSigObj(), name.UTF8String) ? ((id (*)(id, SEL))objc_msgSend)(ctx, s) : nil;
}
static BOOL DMSMCardsInSwitcher(void) {
    id ctx = DMSMCardsCtxState(DMMainSwitcherContent(), @"layoutContext");
    id going = DMSMCardsCtxState(ctx, @"transitioningToLayoutState"), state = going ?: DMSMCardsCtxState(ctx, @"layoutState");
    long long env = 0; id stage = nil;
    BOOL in = DMSMHomeStateOf(state, &env, &stage) && env == 2;
#if DEBUG
    if (DMTestFlag("/tmp/macstatusbar-debug")) {   // (each change: where the decision came from, beside the last event of any switcher it no longer follows)
        static NSString *last;
        NSString *now = [NSString stringWithFormat:@"%@ environment %lld (the last transition event of any switcher: %lld)", going ? @"going to" : @"at", env, gEnvMode];
        if (![now isEqualToString:last ?: @""]) { last = now; DMLog([NSString stringWithFormat:@"[smcards] the main switcher: %@ -> %@", now, in ? @"a card per window" : @"SpringBoard's own lists"]); }
    }
#endif
    return in;
}
// The main switcher's own App Switcher modifier (not the TV's: its switcher has a modifier tree of its own).
static BOOL DMSMCardsMainTree(id mod) {
    id vc = DMMainSwitcherContent();
    if (!vc) return NO;
    if (!gSMCardsRootIvar) gSMCardsRootIvar = class_getInstanceVariable(object_getClass(vc), "_rootModifier");
    id root = gSMCardsRootIvar ? object_getIvar(vc, gSMCardsRootIvar) : nil;
    SEL p = NSSelectorFromString(@"parentModifier");
    for (int n = 0; mod && n < 16; n++) {
        if (mod == root) return YES;
        mod = [mod respondsToSelector:p] ? ((id (*)(id, SEL))objc_msgSend)(mod, p) : nil;
    }
    return NO;
}
// ---- the App Switcher's scroll position when its cards become more ----
// The App Switcher scrolls to its newest card as it comes (the newest pile at the right end, the oldest cut off at the left when they don't
// fit: 17.5 portrait, five piles, Apple's own). Its scroll position is set for the cards of that moment; when a stage became its windows only later
// -- the stage a hold into the App Switcher held, once the gesture is over -- there were more piles, the content grew past the screen and the
// newest pile was cut off at the right (17.5, sm12). So when the cards become more with the same stages (not an app opened or quit), the switcher
// is asked to scroll to its newest card again, its own way: -[SBFluidSwitcherViewController _scrollToAppLayout:animated:alignment:completion:]
// (the content size updated, the root modifier's -contentOffsetForIndex:alignment:), with the alignment SpringBoard's gesture-to-switcher uses
// for the card it comes from when that is the first (-[SBHomeGestureToSwitcherSwitcherModifier _appLayoutAlignmentToScrollToDuringTransition]: 2).
static NSArray *gSMCardsLastIn;            // (the stages the App Switcher's answer last had, and how many cards it showed for them)
static NSUInteger gSMCardsLastOutCount = 0;
static long long DMSMCardsAlignment(void) {
#if DEBUG
    NSString *a = [NSString stringWithContentsOfFile:@"/tmp/msb-smcards-align" encoding:NSUTF8StringEncoding error:nil];   // (debug: another alignment, to compare)
    if (a.length) return a.longLongValue;
#endif
    return 2;
}
static void DMSMCardsScrollToNewest(int tries) {
    if (!DMMainSwitcherVisible()) return;   // (gone meanwhile: nothing to do)
    if (DMWinCardBusy()) {   // (a transition or gesture still runs: once it is over, up to 2 s)
        if (tries < 20) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSMCardsScrollToNewest(tries + 1); });
        return;
    }
    id vc = DMMainSwitcherContent();
    SEL sc = NSSelectorFromString(@"_scrollToAppLayout:animated:alignment:completion:");
    if (!vc || !DMSMSigOK(vc, sc, DMSMExpect(@encode(void), @encode(id), @encode(BOOL), @encode(long long), @encode(id), NULL), "_scrollToAppLayout:animated:alignment:completion:")) return;
    id first = [DMCall(vc, @"appLayouts") firstObject];
    if (!DMSMIsStage(first)) return;
    @try { ((void (*)(id, SEL, id, BOOL, long long, id))objc_msgSend)(vc, sc, first, YES, DMSMCardsAlignment(), nil); }
    @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[smcards] scrolling to the newest card failed: %@", e.reason]); return; }
    DM_FEATURE_MARK("sm-switcher-cards-rescroll");
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[smcards] the App Switcher's cards became more: scrolled to its newest card again (%@)", DMSMCardsText(@[first])]);
}
static BOOL gSMCardsSessionScrolled = NO;   // (this App Switcher's first answer with a window shown alone has asked for its scroll position)
// (each switcher transition event: anywhere but the App Switcher, the next App Switcher is a new one -- its modifier is not always asked outside it,
//  so the answers alone missed the end of one and the second App Switcher kept the first's scroll: iPad 2, sm15, rotations)
static void DMSMCardsSwitcherEnv(long long mode) { if (mode != 2) gSMCardsSessionScrolled = NO; }
static void DMSMCardsNoteShown(NSArray *in, NSUInteger shown, BOOL inSwitcher) {   // (each answer of the main App Switcher modifier: in -> how many cards)
    BOOL grew = gSMCardsLastIn && shown > gSMCardsLastOutCount && [in isEqualToArray:gSMCardsLastIn];
    gSMCardsLastIn = in; gSMCardsLastOutCount = shown;
    // (the App Switcher's own scroll to its newest card came with the stages' piles: as it comes up over a desktop of several windows its newest
    //  pile was cut off at the right, its oldest had the margin -- 17.5 portrait, five cards, sm14, Show App Switcher. Once per App Switcher, and
    //  whenever the cards became more for the same stages)
    BOOL first = inSwitcher && shown > in.count && !gSMCardsSessionScrolled;
    if (!inSwitcher) gSMCardsSessionScrolled = NO;
    if (first) gSMCardsSessionScrolled = YES;
    if (grew || first) dispatch_async(dispatch_get_main_queue(), ^{ DMSMCardsScrollToNewest(0); });
}
// (a split that cannot be made -- a window that cannot be shown alone, an exception --: the stages whole, and nothing of a split left behind. Code
//  review, 30 Oct: the windows of the split before stayed in gSMCardsLeaves and the piles were split all the same -- piles and cards disagreed)
static id DMSMCardsBail(NSArray *in, NSString *why) {
    gSMCardsLeaves = nil; gSMCardsBailed = YES;
    DMSMCardsNoteShown(in, in.count, YES);
    static NSString *last;
    if (![why isEqualToString:last ?: @""]) { last = why; DMLog([NSString stringWithFormat:@"[smcards] the App Switcher's cards could not be split (%@): the stages as SpringBoard shows them, their piles too", why]); }
    return in;
}
static id DMSMCardsSplitList(id self, id r) {   // (the App Switcher modifier's answer r, its stages shown as their windows)
    if (![r isKindOfClass:[NSArray class]] || [(NSArray *)r count] == 0 || !DMSMCardsWanted() || !DMSMCardsMainTree(self)) return r;
    if (!DMSMCardsInSwitcher()) { gSMCardsBailed = NO; DMSMCardsNoteShown(r, [(NSArray *)r count], NO); return r; }
    NSArray *in = r;
    @try {
        NSSet *held = DMSMCardsHeld();   // (the stage a switcher gesture moves: whole until it is over)
        SEL allS = NSSelectorFromString(@"allItems"), envS = NSSelectorFromString(@"environment");
        NSMutableArray<NSDictionary *> *cards = [NSMutableArray arrayWithCapacity:in.count];
        NSMutableArray<NSArray *> *itemsOf = [NSMutableArray arrayWithCapacity:in.count];
        for (id al in in) {
            NSArray *items = DMSMIsStage(al) ? ((id (*)(id, SEL))objc_msgSend)(al, allS) : nil;
            if (![items isKindOfClass:[NSArray class]]) items = @[];
            [itemsOf addObject:items];
            long long env = DMSMIsStage(al) ? ((long long (*)(id, SEL))objc_msgSend)(al, envS) : 0;
            if (items.count < 2 || env != 1 || [held containsObject:al]) { [cards addObject:@{@"env": @(env), @"t": @[]}]; continue; }   // (whole)
            NSDictionary *map = DMSMStageItemsMap(al);
            NSMutableArray *t = [NSMutableArray arrayWithCapacity:items.count];
            for (id it in items) { long long v = 0; id a = map[it]; [t addObject:a && DMSMAttrLastInteractionTime(a, &v) ? @(v) : (id)[NSNull null]]; }
            [cards addObject:@{@"env": @(env), @"t": t}];
        }
        NSArray<NSArray<NSNumber *> *> *plan = MSBDSMCardsSplit(cards);
        if (!plan) { gSMCardsLeaves = nil; gSMCardsBailed = NO; DMSMCardsNoteShown(in, in.count, YES); return r; }   // (no stage of several windows: SpringBoard's own list)
        SEL leafS = NSSelectorFromString(@"leafAppLayoutForItem:");
        NSMutableArray *out = [NSMutableArray arrayWithCapacity:plan.count];
        for (NSArray<NSNumber *> *p in plan) {
            NSUInteger c = p[0].unsignedIntegerValue; NSInteger w = p[1].integerValue;
            if (w < 0) { [out addObject:in[c]]; continue; }
            id leaf = ((id (*)(id, SEL, id))objc_msgSend)(in[c], leafS, itemsOf[c][(NSUInteger)w]);
            if (!DMSMIsStage(leaf)) return DMSMCardsBail(in, @"a window that cannot be shown alone");   // (the whole list as SpringBoard has it)
            [out addObject:leaf];
        }
        NSHashTable *leaves = [NSHashTable hashTableWithOptions:NSPointerFunctionsStrongMemory];   // (the windows shown alone now: their piles, DMSMCardsPile)
        for (NSUInteger i = 0; i < plan.count; i++) if (plan[i][1].integerValue >= 0) [leaves addObject:out[i]];
        gSMCardsLeaves = leaves; gSMCardsBailed = NO;
        DMSMCardsNoteShown(in, out.count, YES);
        DM_FEATURE_MARK("sm-switcher-card-per-window");
        if (DMTestFlag("/tmp/macstatusbar-debug")) {
            NSString *now = DMSMCardsText(out);
            if (![now isEqualToString:gSMCardsLast]) { gSMCardsLast = now; DMLog([NSString stringWithFormat:@"[smcards] %@: %@ shown as %@", NSStringFromClass([self class]), DMSMCardsText(in), now]); }
        }
        return out;
    } @catch (NSException *e) {
        return DMSMCardsBail(in, e.reason ?: @"an exception");
    }
}
static id DMSMCardsAdjusted(id self, SEL _cmd, id layouts) {
    id r = o_SMCardsAdjusted(self, _cmd, layouts), out = r;
    DM_PERF("t-smcards-list", out = DMSMCardsSplitList(self, r));   // (its cost per answer, in the debug [perf] summary)
    return out;
}
// ---- the App Switcher's piles ----
// SpringBoard's Stage Manager App Switcher lays its cards out in piles, one per "continuous expose identifier" (the stage's apps, "com.apple.tips&
// com.apple.mobiletimer"; a one-window stage's is its app's): the identifiers in the switcher come from the App Switcher modifier's
// -adjustedContinuousExposeIdentifiersInSwitcherFromPreviousIdentifiersInSwitcher:identifiersInStrip: (each shown card counted under the stage that
// holds it, -appLayoutContainingAppLayout:), and a pile's cards from the view controller's -appLayoutsForContinuousExposeIdentifier: (the model's
// stages of that identifier, -_unadjustedAppLayouts). A window shown alone belongs to no pile there: it was drawn at full size, off the screen
// (iPad 2, sm01). So a split stage's identifier stands for its windows' own (in the order they are shown), and a window's own identifier's pile has
// the windows of split stages with that identifier besides the stages SpringBoard has for it -- two windows of one app are one pile, as two
// one-window stages of an app are in Apple's App Switcher.
static id (*o_SMCardsIds)(id, SEL, id, id);
static id (*o_SMCardsPile)(id, SEL, id);
// The split of the model's main-display stages (the windows' leaf layouts in the split's order) by the stage's identifier -- none at all when a
// window cannot be shown alone, as the list's split (DMSMCardsSplitList) gives up then.
static NSDictionary<NSString *, NSArray *> *DMSMCardsSplitByIdentifier(void) {
    NSMutableDictionary<NSString *, NSMutableArray *> *out = [NSMutableDictionary dictionary];
    NSSet *held = DMSMCardsHeld();   // (shown whole while a switcher gesture holds it: its own pile)
    SEL cidS = NSSelectorFromString(@"continuousExposeIdentifier"), leafS = NSSelectorFromString(@"leafAppLayoutForItem:");
    for (id al in DMSMRecentStages() ?: @[]) {
        if (!DMSMIsMainIdentity(DMSMStageDisplayIdentity(al))) continue;
        NSArray *items = DMCall(al, @"allItems");
        long long env = ((long long (*)(id, SEL))objc_msgSend)(al, NSSelectorFromString(@"environment"));
        if (![items isKindOfClass:[NSArray class]] || items.count < 2 || env != 1 || [held containsObject:al]) continue;
        NSDictionary *map = DMSMStageItemsMap(al);
        NSMutableArray *t = [NSMutableArray array];
        for (id it in items) { long long v = 0; id a = map[it]; [t addObject:a && DMSMAttrLastInteractionTime(a, &v) ? @(v) : (id)[NSNull null]]; }
        NSArray<NSArray<NSNumber *> *> *plan = MSBDSMCardsSplit(@[@{@"env": @1, @"t": t}]);
        NSString *cid = ((id (*)(id, SEL))objc_msgSend)(al, cidS);
        if (!plan || ![cid isKindOfClass:[NSString class]]) continue;
        NSMutableArray *leaves = out[cid] ?: [NSMutableArray array];
        for (NSArray<NSNumber *> *p in plan) { id leaf = ((id (*)(id, SEL, id))objc_msgSend)(al, leafS, items[p[1].unsignedIntegerValue]); if (!DMSMIsStage(leaf)) return nil; [leaves addObject:leaf]; }
        out[cid] = leaves;
    }
    return out;
}
static id DMSMCardsIdsOf(id self, id r) {
    if (![r isKindOfClass:[NSArray class]] || gSMCardsBailed || !DMSMCardsWanted() || !DMSMCardsInSwitcher() || !DMSMCardsMainTree(self)) return r;
    @try {
        NSDictionary<NSString *, NSArray *> *split = DMSMCardsSplitByIdentifier();
        if (!split.count) return r;
        NSMutableOrderedSet *out = [NSMutableOrderedSet orderedSet];
        SEL cidS = NSSelectorFromString(@"continuousExposeIdentifier");
        for (id cid in (NSArray *)r) {
            NSArray *leaves = [cid isKindOfClass:[NSString class]] ? split[cid] : nil;
            if (!leaves.count) { [out addObject:cid]; continue; }
            for (id leaf in leaves) { id lc = ((id (*)(id, SEL))objc_msgSend)(leaf, cidS); if ([lc isKindOfClass:[NSString class]]) [out addObject:lc]; }
        }
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[smcards] piles: %@ -> %@", [(NSArray *)r componentsJoinedByString:@", "], [out.array componentsJoinedByString:@", "]]);
        return out.array;
    } @catch (NSException *e) { return r; }
}
static id DMSMCardsIds(id self, SEL _cmd, id prev, id strip) {
    id r = o_SMCardsIds(self, _cmd, prev, strip), out = r;
    DM_PERF("t-smcards-piles", out = DMSMCardsIdsOf(self, r));
    return out;
}
static id DMSMCardsPileOf(id self, id cid, id r) {
    if (!gSMCardsLeaves.count || ![cid isKindOfClass:[NSString class]] || !DMSMCardsWanted() || self != DMMainSwitcherContent()) return r;
    @try {
        NSArray *shown = DMCall(self, @"appLayouts");   // (what the switcher shows now: our split only while the App Switcher's answer is in)
        if (![shown isKindOfClass:[NSArray class]]) return r;
        SEL cidS = NSSelectorFromString(@"continuousExposeIdentifier");
        NSMutableArray *out = nil;
        for (id al in shown) {
            if (![gSMCardsLeaves containsObject:al]) continue;
            id lc = ((id (*)(id, SEL))objc_msgSend)(al, cidS);
            if (![lc isEqual:cid]) continue;
            if (!out) out = [NSMutableArray array];
            [out addObject:al];
        }
        if (!out) return r;
        for (id al in ([r isKindOfClass:[NSArray class]] ? r : @[])) if (![out containsObject:al]) [out addObject:al];   // (the app's one-window stages: the same pile)
        return out;
    } @catch (NSException *e) { return r; }
}
static id DMSMCardsPile(id self, SEL _cmd, id cid) {
    id r = o_SMCardsPile(self, _cmd, cid), out = r;
    if (gSMCardsLeaves.count) DM_PERF("t-smcards-pile", out = DMSMCardsPileOf(self, cid, r));   // (nothing to add while no window is shown alone)
    return out;
}
// ---- a tap on a window's card ----
// SpringBoard activates the tapped card's layout: for a window shown alone, that window by itself (role 1, every other window role emptied), and
// the desktop's other windows left the screen (iPad 2, sm02: Clock's card, Tips gone). The App Switcher modifier's own tap answer
// (-handleTapAppLayoutEvent:, +[SBSwitcherTransitionRequest requestForActivatingAppLayout:] of the event's card) notes the window here first, and
// the transition it makes is turned into the desktop with that window in front (SMDesktop.h DMSMJoinStageAsked, SMDeskJoin.h DMSMDeskCardPlan) --
// as a click on the window. A window of another Mac Switcher desktop comes here (Bring) or its desktop comes (Go), MSWAppDesk.h; one in no
// desktop's stage (Mac Switcher off: a stage left behind) joins the desktop, as a launch does.
static id (*o_SMCardsTap)(id, SEL, id);
static NSString *gSMCardsTapKey;    // (the window whose card was tapped last, and when: DMSMCardsTappedKey)
static CFTimeInterval gSMCardsTapAt = 0;
static id DMSMCardsTap(id self, SEL _cmd, id event) {
    @try {
        SEL al = NSSelectorFromString(@"appLayout");
        id leaf = gSMCardsLeaves.count && [event respondsToSelector:al] && DMSMSigOK(event, al, DMSMSigObj(), "appLayout") ? ((id (*)(id, SEL))objc_msgSend)(event, al) : nil;
        if (DMSMIsStage(leaf) && [gSMCardsLeaves containsObject:leaf] && DMSMCardsWanted()) {
            NSArray *items = DMCall(leaf, @"allItems");
            NSString *k = [items isKindOfClass:[NSArray class]] && items.count == 1 ? DMSMItemKey(items.firstObject) : nil;
            if (k.length) {
                gSMCardsTapKey = k; gSMCardsTapAt = CACurrentMediaTime();
                DMLog([NSString stringWithFormat:@"[smcards] the card of %@ (a window of a desktop, shown alone) tapped: it comes to the front of the desktop on screen", DMSMKeyText(k)]);
            }
        }
    } @catch (NSException *e) {}
    return o_SMCardsTap(self, _cmd, event);
}
static NSString *DMSMCardsTappedKey(void) {   // (a window's card tapped in the last 2 s: that window's key)
    return gSMCardsTapKey && CACurrentMediaTime() - gSMCardsTapAt < 2.0 ? gSMCardsTapKey : nil;
}
static void DMSMCardsTapDone(void) { gSMCardsTapKey = nil; }
MSBD_STAGE_MODULE_SHARED void DMSMCardsInstall(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    NSInteger major = [NSProcessInfo processInfo].operatingSystemVersion.majorVersion;
    BOOL anyOS = NO;
#if DEBUG
    anyOS = DMTestFlag("/tmp/msb-smcards-anyos");   // (debug: try it on a version not checked yet)
#endif
    if (!anyOS && !MSBDSMCardsOSChecked(major)) { DMLog([NSString stringWithFormat:@"[smcards] iPadOS %ld: the App Switcher's cards stay as iPadOS has them (not checked on this iPadOS yet)", (long)major]); return; }
    Class m = objc_getClass("SBAppSwitcherContinuousExposeSwitcherModifier"), al = objc_getClass("SBAppLayout");
    SEL adj = sel_registerName("adjustedAppLayoutsForAppLayouts:");
    Method ma = m ? class_getInstanceMethod(m, adj) : NULL;
    Method ml = al ? class_getInstanceMethod(al, sel_registerName("leafAppLayoutForItem:")) : NULL, mi = al ? class_getInstanceMethod(al, sel_registerName("allItems")) : NULL;
    Method me = al ? class_getInstanceMethod(al, sel_registerName("environment")) : NULL, mm = al ? class_getInstanceMethod(al, sel_registerName("itemsToLayoutAttributesMap")) : NULL;
    NSString *objObj = DMSMExpect(@encode(id), @encode(id), NULL), *obj = DMSMExpect(@encode(id), NULL);
    BOOL ok = ma && ml && mi && me && mm && [DMSMSigOfMethod(ma) isEqualToString:objObj] && [DMSMSigOfMethod(ml) isEqualToString:objObj]
           && [DMSMSigOfMethod(mi) isEqualToString:obj] && [DMSMSigOfMethod(mm) isEqualToString:obj]
           && [DMSMSigOfMethod(me) isEqualToString:DMSMExpect(@encode(long long), NULL)];
    if (!ok) { DMLog(@"[smcards] the App Switcher's stage cards are not as read on 16.7.7 / 17.5.1 / 18.5: they stay as iPadOS has them (a stage of several windows is one card)"); return; }
    SEL ids = sel_registerName("adjustedContinuousExposeIdentifiersInSwitcherFromPreviousIdentifiersInSwitcher:identifiersInStrip:"), pile = sel_registerName("appLayoutsForContinuousExposeIdentifier:");
    Class vc = objc_getClass("SBFluidSwitcherViewController");
    Method mids = class_getInstanceMethod(m, ids), mp = vc ? class_getInstanceMethod(vc, pile) : NULL;
    if (!mids || !mp || ![DMSMSigOfMethod(mids) isEqualToString:DMSMExpect(@encode(id), @encode(id), @encode(id), NULL)] || ![DMSMSigOfMethod(mp) isEqualToString:objObj]) {
        DMLog(@"[smcards] the App Switcher's piles are not as read on 16.7.7 / 17.5.1 / 18.5: a stage of several windows stays one card"); return;
    }
    SEL tap = sel_registerName("handleTapAppLayoutEvent:");
    Method mt = class_getInstanceMethod(m, tap);
    if (!mt || ![DMSMSigOfMethod(mt) isEqualToString:objObj]) { DMLog(@"[smcards] the App Switcher's tap is not as read on 16.7.7 / 17.5.1 / 18.5: a stage of several windows stays one card"); return; }
    MSHookMessageEx(m, tap, (IMP)DMSMCardsTap, (IMP *)&o_SMCardsTap);
    MSHookMessageEx(m, ids, (IMP)DMSMCardsIds, (IMP *)&o_SMCardsIds);
    MSHookMessageEx(vc, pile, (IMP)DMSMCardsPile, (IMP *)&o_SMCardsPile);
    MSHookMessageEx(m, adj, (IMP)DMSMCardsAdjusted, (IMP *)&o_SMCardsAdjusted);
    // (all four or none: the split without its piles drew the windows full size off the screen, sm01 -- a hook that did not take leaves every one
    //  of them passing SpringBoard's answers through, DMSMCardsWanted)
    gSMCardsOn = o_SMCardsAdjusted && o_SMCardsIds && o_SMCardsPile && o_SMCardsTap
              && method_getImplementation(class_getInstanceMethod(m, adj)) == (IMP)DMSMCardsAdjusted && method_getImplementation(class_getInstanceMethod(m, ids)) == (IMP)DMSMCardsIds
              && method_getImplementation(class_getInstanceMethod(vc, pile)) == (IMP)DMSMCardsPile && method_getImplementation(class_getInstanceMethod(m, tap)) == (IMP)DMSMCardsTap;
    DMLog(gSMCardsOn ? @"[smcards] iPadOS's App Switcher shows each window of a desktop as a card of its own" : @"[smcards] the App Switcher's answer could not be replaced: a stage of several windows stays one card");
}

#if DEBUG
// smcards: the main App Switcher's model list (unadjusted) and what it shows (adjusted), each card as its windows' apps; the root modifier
// (read-only). smcards_leaf: for each stage of several windows, whether its -leafAppLayouts are the windows our split shows (equal, same hash).
static BOOL DMSMCardsTrigger(NSString *cmd) {
    id vc = DMMainSwitcherContent();
    if ([cmd isEqualToString:@"smcards"]) {
        NSArray *un = [vc respondsToSelector:NSSelectorFromString(@"_unadjustedAppLayouts")] ? DMCall(vc, @"_unadjustedAppLayouts") : nil;
        NSArray *adj = [vc respondsToSelector:NSSelectorFromString(@"appLayouts")] ? DMCall(vc, @"appLayouts") : nil;
        id root = nil; @try { root = [vc valueForKey:@"_rootModifier"]; } @catch (id e) { root = nil; }
        DMLog([NSString stringWithFormat:@"[smcards] engine %d, hook %d, switcher shown %d; %@: model %lu: %@", DMSMEngine(), gSMCardsOn, DMMainSwitcherVisible(), vc ? NSStringFromClass([vc class]) : @"no content", (unsigned long)un.count, DMSMCardsText(un)]);
        DMLog([NSString stringWithFormat:@"[smcards] shown %lu: %@; root %@", (unsigned long)adj.count, DMSMCardsText(adj), root ? NSStringFromClass([root class]) : @"none"]);
        return YES;
    }
    if ([cmd isEqualToString:@"smcards_scroll"]) { DMSMCardsScrollToNewest(0); return YES; }   // smcards_scroll: the App Switcher to its newest card now (/tmp/msb-smcards-align: another alignment)
    if ([cmd hasPrefix:@"smcards_frames_"]) {   // smcards_frames_<s>: for <s> seconds, each display frame on which something changed: the main switcher's shown list, each visible card's window(s), where it is on screen, its opacity (read-only)
        CFTimeInterval until = CACurrentMediaTime() + [[cmd substringFromIndex:15] doubleValue];
        __block NSString *last = nil;
        DMBlockLink *l = [DMBlockLink new];
        l.block = ^BOOL {
            id v = DMMainSwitcherContent();
            id vis = [v respondsToSelector:NSSelectorFromString(@"visibleItemContainers")] ? DMCall(v, @"visibleItemContainers") : nil;
            NSArray *conts = [vis isKindOfClass:[NSDictionary class]] ? [(NSDictionary *)vis allValues] : ([vis isKindOfClass:[NSArray class]] ? vis : @[]);
            NSMutableArray *rows = [NSMutableArray array];
            for (UIView *c in conts) {
                if (![c isKindOfClass:[UIView class]]) continue;
                id al = [c respondsToSelector:NSSelectorFromString(@"appLayout")] ? DMCall(c, @"appLayout") : nil;
                CALayer *p = c.layer.presentationLayer ?: c.layer, *wl = c.window.layer.presentationLayer ?: c.window.layer;
                CGRect r = wl ? [p convertRect:p.bounds toLayer:wl] : p.frame;
                [rows addObject:[NSString stringWithFormat:@"%p %@ %.0f,%.0f %.0fx%.0f a%.2f%@", c, al ? DMSMCardsText(@[al]) : @"?", r.origin.x, r.origin.y, r.size.width, r.size.height, p.opacity, c.hidden ? @" hidden" : @""]];
            }
            [rows sortUsingSelector:@selector(compare:)];
            NSString *now = [NSString stringWithFormat:@"shown [%@] going %@ cards: %@", DMSMCardsText(DMCall(v, @"appLayouts")), DMSMCardsCtxState(DMSMCardsCtxState(v, @"layoutContext"), @"transitioningToLayoutState") ? @"yes" : @"no", [rows componentsJoinedByString:@" | "]];
            if (![now isEqualToString:last ?: @""]) { last = now; DMLog([@"[smframes] " stringByAppendingString:now]); }
            return CACurrentMediaTime() < until;
        };
        [l start];
        return YES;
    }
    if ([cmd isEqualToString:@"smcards_leaf"]) {
        for (id al in DMSMRecentStages() ?: @[]) {
            NSArray *items = DMCall(al, @"allItems");
            if (![items isKindOfClass:[NSArray class]] || items.count < 2) continue;
            NSArray *leaves = DMCall(al, @"leafAppLayouts");
            for (id it in items) {
                id mine = ((id (*)(id, SEL, id))objc_msgSend)(al, NSSelectorFromString(@"leafAppLayoutForItem:"), it);
                BOOL found = NO; for (id l in ([leaves isKindOfClass:[NSArray class]] ? leaves : @[])) if ([l isEqual:mine] && [l hash] == [mine hash]) found = YES;
                NSArray *own = DMCall(mine, @"leafAppLayouts");
                DMLog([NSString stringWithFormat:@"[smcards] %@: its window alone is one of the stage's leaves %d; its own leaves %lu, equal %d", DMSMItemBundle(it), found, (unsigned long)[own count], [own count] == 1 && [own.firstObject isEqual:mine]]);
            }
        }
        return YES;
    }
    return NO;
}
#endif
// ==== END SECTION: SMCards.h ====
// ===== end Stage Manager module body =====
MSBD_INTERNAL BOOL MSBDStage_DMSMAfterTVEmptyHolds(NSString *bundle, dispatch_block_t block) { return DMSMAfterTVEmptyHolds(bundle, block); }
MSBD_INTERNAL void MSBDStage_DMSMCardsSwitcherEnv(long long mode) { DMSMCardsSwitcherEnv(mode); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDStage_DMSMCardsTrigger(NSString *cmd) { return DMSMCardsTrigger(cmd); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDStage_DMSMDeskDebugFloor(void) { DMSMDeskDebugFloor(); }
#endif
MSBD_INTERNAL BOOL MSBDStage_DMSMDeskIsFaded(void) { return DMSMDeskIsFaded(); }
MSBD_INTERNAL void MSBDStage_DMSMDeskOutsideTouch(void) { DMSMDeskOutsideTouch(); }
MSBD_INTERNAL void MSBDStage_DMSMDeskSyncFade(void) { DMSMDeskSyncFade(); }
MSBD_INTERNAL long long MSBDStage_DMSMFirstFreeRole(NSSet<NSNumber *> *used) { return DMSMFirstFreeRole(used); }
MSBD_INTERNAL void MSBDStage_DMSMGoHomeForReal(NSString *why) { DMSMGoHomeForReal(why); }
MSBD_INTERNAL id MSBDStage_DMSMHomeCurrentState(void) { return DMSMHomeCurrentState(); }
#if DEBUG
MSBD_INTERNAL void MSBDStage_DMSMHomeDebug(void) { DMSMHomeDebug(); }
#endif
MSBD_INTERNAL BOOL MSBDStage_DMSMHomeStateOf(id state, long long *env, id *stage) { return DMSMHomeStateOf(state, env, stage); }
MSBD_INTERNAL id MSBDStage_DMSMHomeSwitcherController(void) { return DMSMHomeSwitcherController(); }
MSBD_INTERNAL BOOL MSBDStage_DMSMHomeUILocked(void) { return DMSMHomeUILocked(); }
#if DEBUG
MSBD_INTERNAL void MSBDStage_DMSMLimitDebug(void) { DMSMLimitDebug(); }
#endif
MSBD_INTERNAL void MSBDStage_DMSMMinimizeUnpinnedForHome(NSString *why) { DMSMMinimizeUnpinnedForHome(why); }
MSBD_INTERNAL void MSBDStage_DMSMNoteRemoving(NSString *key, id stage) { DMSMNoteRemoving(key, stage); }
MSBD_INTERNAL const long long * MSBDStage_DMSMRepairRoleList(size_t *n) { return DMSMRepairRoleList(n); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDStage_DMSMRequestDisplayHome(id identity, NSString *why, BOOL emptyEntity) { return DMSMRequestDisplayHome(identity, why, emptyEntity); }
#endif
MSBD_INTERNAL void MSBDStage_DMSMSwipeHookInstall(void) { DMSMSwipeHookInstall(); }
// The app's last window on an extended display still goes with that display's empty desktop: asked for, its end not here yet (MSBDSystemUtilities.m: an
// open of the app kept meanwhile runs after it).
MSBD_INTERNAL BOOL MSBDStage_DMSMTVEmptyAwaited(NSString *bundleID) {
    for (NSArray *w in gSMAfterTVEmpty) if (bundleID.length && [DMSMItemBundle(w[2]) isEqualToString:bundleID]) return YES;
    return NO;
}
MSBD_INTERNAL size_t MSBDStage_DMSMWindowCap(void) { return DMSMWindowCap(); }
MSBD_INTERNAL BOOL *MSBDStage_gSMRestoreDone_ref(void) { return &gSMRestoreDone; }
