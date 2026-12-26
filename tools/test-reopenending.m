// test-reopenending.m -- an app quit and opened again at once with Aerial, on a clock of its own (nothing waits for real). The functions are the
// shipped ones, cut out of their sources by test-reopenending.sh (cut.h); SpringBoard, the app's process and the window engine are stand-ins.
//
// The engine's stand-in does what iPadOS 15.6.1's log showed of Aerial 5.1 (24 Dec 2026, landscape, quit in full screen): when SpringBoard hears that a
// process has ended, it takes away the window it finds under the app's NAME. Times of that log, from the red light (s): the first switcher removal and the
// kill 0.44, the second removal 0.63, the Dock clicked 1.330, the process ended 1.333, the new window 1.341, SpringBoard hears of the end 1.353, the new
// window still in front 1.447, gone 1.717, SpringBoard aborts 2.451 as the window's picture is let go.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#include "../common/QuitPurge.h"

static int checks, fails;
#define CHECK(ok, ...) do { checks++; if (!(ok)) { fails++; printf("FAIL  "); printf(__VA_ARGS__); printf("\n"); } } while (0)

// ---- the clock ----
static double T;
typedef struct { double t; long n; void *b; } Ev;
static Ev Q[4096]; static int QC; static long QN;
static void After(double s, dispatch_block_t b) { if (QC == 4096) abort(); Q[QC++] = (Ev){ T + s, QN++, (void *)CFBridgingRetain([b copy]) }; }
static void Drop(void) { while (QC) CFRelease(Q[--QC].b); }
static void RunTo(double end) {
    for (;;) {
        int best = -1;
        for (int i = 0; i < QC; i++) if (best < 0 || Q[i].t < Q[best].t || (Q[i].t == Q[best].t && Q[i].n < Q[best].n)) best = i;
        if (best < 0 || Q[best].t > end) break;
        Ev e = Q[best]; Q[best] = Q[--QC];
        T = MAX(T, e.t);
        ((dispatch_block_t)CFBridgingRelease(e.b))();
    }
    T = end;
}
#define CACurrentMediaTime() T
#define dispatch_time(w, ns) ((dispatch_time_t)(ns))
#define dispatch_after(t, q, b) After((double)(t) / 1e9, b)

// ---- SpringBoard and the app ----
#define APP @"local.test.app"
#define UIView NSMutableDictionary
typedef enum { DMEngineNone = 0, DMEngineMilkyWay, DMEngineAerial, DMEngineZetsu } DMEngine;
static DMEngine gEngine;
static int gRecordPid;             // the app's process as SpringBoard has it (0: none, below 0: one that starts)
static int gNextPid, gLaunchWanted;
static int gFullScreenOpens, gTriggers, gAborts, gOtherLaunches;
static double gOpenedAt;
static NSMutableArray<UIView *> *gStages;   // the engine's windows: bundle, pid of the process whose picture it shows
static double gLookup;                      // the engine looks for the window this long after SpringBoard heard of the end
static BOOL gNoHold, gNoLaunchWait;
static int gTapLaunches;                    // (SpringBoard's own launches from a tap)
static const char *gFlag;                   // (another debug switch that is on)
static int DMAppPid(NSString *b) { return gRecordPid; }
static BOOL DMTestFlag(const char *f) { return (gNoHold && !strcmp(f, "/tmp/msb-noopenhold")) || (gNoLaunchWait && !strcmp(f, "/tmp/msb-nolaunchwait")) || (gFlag && !strcmp(f, gFlag)); }
static void DMLog(NSString *s) { if (getenv("LOG")) printf("%7.3f %s\n", T, s.UTF8String); }
static DMEngine DMActiveEngine(void) { return gEngine; }
static NSString *DMStageBundle(UIView *st) { return st[@"b"]; }
static NSArray<UIView *> *DMAerialStagesAll(void) { return gStages; }
static UIView *DMStageForBundle(NSString *b) { for (UIView *s in gStages) if ([s[@"b"] isEqual:b]) return s; return nil; }
// (the app's scene: the process it belongs to, and what was handed to it)
@interface Scene : NSObject
@property (nonatomic) int pid;
@property (nonatomic, strong) NSMutableArray *got;
@end
@implementation Scene
- (id)settings { return self; }
- (BOOL)isForeground { return YES; }
- (long long)contentState { return 2; }
- (void)sendActions:(NSSet *)a { if (!self.got) self.got = [NSMutableArray array]; [self.got addObjectsFromArray:a.allObjects]; }
+ (Scene *)of:(int)pid { Scene *s = [Scene new]; s.pid = pid; return s; }
@end
@interface UIOpenURLAction : NSObject
@property (nonatomic, strong) NSURL *u;
@end
@implementation UIOpenURLAction
- (instancetype)initWithURL:(NSURL *)u { if ((self = [super init])) self.u = u; return self; }
@end
static Scene *gScene;
static id DMSceneForBundle(NSString *b) { return gScene; }
static id DMFrontBoardSceneForBundle(NSString *b) { return nil; }
static id DMCall(id o, NSString *s) { return [o valueForKey:s]; }
static void Launch(void) { if (gRecordPid) gLaunchWanted = 1; else { gRecordPid = -1; After(0.05, ^{ if (gRecordPid == -1) { gRecordPid = gNextPid; gScene = [Scene of:gNextPid]; } }); } }
// (the engine: a new window with the picture of the app's next process, whatever of the old one still stands)
@interface AerialCore : NSObject @end
@implementation AerialCore
+ (void)triggerAerialForBundle:(NSString *)b withFrame:(CGRect)f {
    gTriggers++; gOpenedAt = T;
    if (DMStageForBundle(b)) return;
    [gStages addObject:[@{ @"b": b, @"new": @YES } mutableCopy]];
    Launch();
}
@end
typedef id SBApplication;
static NSString *NSStringFromCGRect_(CGRect r) { return @"-"; }
#define NSStringFromCGRect NSStringFromCGRect_
#include <objc/message.h>
#include <objc/runtime.h>
static BOOL gRestoringWindows, gForceFullScreenLaunch, gIconTapLaunch;
static CGRect gPendingWindowFrame;
static int gAerialFlavor = 5;
static void MSBDLaunchNameNoteWindowLaunch(NSString *b) {}
static CGRect DMNewWindowFrame(void) { return CGRectMake(42, 60, 943, 668); }
static CGRect DMAerialOpeningFor(NSString *b, CGRect r) { return DMNewWindowFrame(); }
static CGRect DMLayoutFrame(NSString *n) { return CGRectMake(0, 24, 1194, 810); }
static void DMLaunchAsWindow(NSString *b) { gOtherLaunches++; gOpenedAt = T; }
static void DMZetsuLaunch(NSString *b);
static BOOL DMSMAddToStage(NSString *b, UIView *from);
// (Zetsu: no second window beside one of the app that still stands; a new window over a process that ends goes with it, Heard)
static void ZetsuAsk(NSString *b) {
    gOtherLaunches++; gOpenedAt = T;
    if (DMStageForBundle(b)) return;
    [gStages addObject:[@{ @"b": b, @"new": @YES } mutableCopy]];
    if (!gRecordPid) Launch();
}
// (SpringBoard's own answer to a tap: a process that runs is brought forward, also one that is ending, and nothing opens once it is gone: 13 of 30
//  taps in the first second after Command-Q, iPadOS 16.6, Stage Manager, 24 Dec 2026)
static BOOL gOldStands;                     // (its last window on an extended display is still on that display's stage: "brought forward" too)
static void SpringBoardsTap(NSString *b) { gOpenedAt = T; if (gRecordPid || gOldStands) return; gTapLaunches++; Launch(); }
static int gAnswers, gRefusals;
static double gMenuClickAt = -9; static BOOL gExt15, gToTV;   // (a row of a menu on the iPadOS 15 TV was clicked then; what opens within 1.5 s of it goes there)
#define DM_EXT15 gExt15
static BOOL MSBExt15TVMenuChosen(void) { return T - gMenuClickAt <= 1.5; }
static void MSBExt15TVMenuChoose(void) { gMenuClickAt = T; }
static BOOL gLocked, gLinkTaken;
static id DMSBManager(const char *name) { return nil; }
static BOOL DMLockUp(id manager) { return gLocked; }
static BOOL MSBDGuidedAccessActive(void) { return NO; }   // (no session here)
static BOOL MSBDWebAppLinkTakes(id request, id options, id origin) { return gLinkTaken; }
static void MSBDWebAppOpenResultRefuse(id block) { if (block) { gRefusals++; ((void (^)(void))block)(); } }
#define dispatch_async(q, b) After(0, b)
static BOOL MSBDMemoryOpenIsHeld(NSString *bid);
static void SpringBoardOpens(NSString *b, id answer) { gToTV = gExt15 && MSBExt15TVMenuChosen(); SpringBoardsTap(b); if (answer) ((void (^)(void))answer)(); }   // (its own open of a request, and the sender's answer)
static NSString *DMOriginName(id origin) { return origin; }
// (what a window engine's own hook of an open request asks and does)
static double gAnsweredAt, gSpotlightAt; static int gTVBrought, gMovedPid; static BOOL gFullScreenOnly;
static void XTVAddFwd(NSString *bundle);
static char DMCompletionShape(id block) { return 'v'; }
@interface FBProcessManager : NSObject
@end
@implementation FBProcessManager   // (an app that is ending is there until its process has ended)
+ (id)sharedInstance { static id m; return m = m ?: [self new]; }
- (id)processesForBundleIdentifier:(NSString *)b { return gRecordPid > 0 ? @[@(gRecordPid)] : @[]; }
@end
static BOOL MSBDWebAppEngineBlocksOpenSilent(NSString *b) { return NO; }
static void MSBDIdleWakeAll(void) {}
static BOOL DMHasWindowFor(NSString *b) { return DMStageForBundle(b) != nil; }
static BOOL DMMSWWindowElsewhere(NSString *b) { return NO; }
static BOOL DMActivationNeedsIcon(NSString *b) { return NO; }
static id DMActiveOtherDisplay(void) { return nil; }
static id DMFrontApp(void) { return nil; }
static void DMCoverSheetPutAway(NSString *b) {}
static void DMDismissSpotlightSoon(void) { gSpotlightAt = T; }
static NSURL *DMPayloadURL(id options) { return [options objectForKey:@"url"]; }
static NSArray *DMPayloadActions(id options) { return nil; }
static void DMDeliverURLToWindow(NSString *bundleID, NSURL *url, int attempt);
static void DMDeliverActionsToWindow(NSString *bundleID, NSArray *actions, int attempt);
#define MSBDFitHoldAfterLaunch(ctx, b, deliver) NO
// (the iPadOS 15 TV desktop: the apps on it, one brought forward there, one that came up moved there; asked for the process that ends, that one goes)
@interface TVBox : NSObject
@property (nonatomic) BOOL hidden;
@end
@implementation TVBox
@end
@interface MSBExt15TVApp : NSObject
@property (nonatomic) BOOL external;
@property (nonatomic, strong) TVBox *box;
@end
@implementation MSBExt15TVApp
@end
static NSMutableDictionary<NSString *, MSBExt15TVApp *> *gTVApps; static BOOL gTVLocked;
static BOOL MSBExt15DesktopUp(void) { return gExt15; }
static BOOL XTVGoneNow(NSString *why) { return NO; }
static void XTVDropStale(NSString *b, NSString *why) { if ([b isEqual:APP] && gRecordPid != 100) [gTVApps removeObjectForKey:b]; }
static BOOL MSBExt15InSightOnTV(NSString *b) { return gTVApps[b] != nil; }
static void MSBExt15OpenOnTV(NSString *b, NSString *from, int route) { if (route == 1) gTVBrought++; if (route == 2) XTVAddFwd(b); }
static void MSBExt15AfterTVMenuOpen(NSString *b) { if (!MSBExt15TVMenuChosen()) return; gMenuClickAt = -9; gMovedPid = gRecordPid ?: -1; }
static BOOL MSBDMemoryLaunchWaits(NSString *bid); static BOOL MSBDMemoryHoldLaunch(NSString *bid, dispatch_block_t open);
static NSString *DMSMItemBundle(id item) { return item; }
static void OpenGoesOn(NSString *b);   // (DMOpenApp once nothing holds it back)
static BOOL DMLibraryVisible(void) { return NO; }
static void DMDismissLibraryForWindow(NSString *b) {}
static BOOL MSBDWebAppEngineBlocksOpen(NSString *b) { return NO; }
static void DMNoteOpenedBeforeRestore(NSString *b) {}
static BOOL DMSurfaceWindowForApp(NSString *b);
static BOOL DMBringFullScreenAppForward(NSString *b) { return NO; }
static BOOL DMThirdWindowSides(NSString *b, NSString **l, NSString **r) { return NO; }
static void DMPromptBeforeLaunch(NSString *b, NSString *l, NSString *r, void (^d)(CGRect)) {}
BOOL DMAerialWarmStartIfNeeded(NSString *b) { return NO; }
BOOL DMAerialNeedsWarmStartFlag(NSString *b) { return NO; }
static BOOL DMAppNeedsFullScreen(NSString *b) { return NO; }
static void DMOpenFullScreen(NSString *b) { gFullScreenOpens++; }
static void DMAerialCheckItWorked(NSString *b) {}
static void DMSendWindowSize(NSString *b, CGSize s) {}
void DMAerial5WatchNow(void);
void DMAerial5WatchNow(void) {}
static void DMCrashNoteUserQuit(NSString *b, int pid) {}
static void DMMemMonTriggerSample(BOOL now) {}
static void DMForceQuitBundle(NSString *b);
static void QuitNow(NSString *b);
// (an icon's menu, up or closing until gMenuGone: a quit chosen in it runs then; asked for again meanwhile it is still one, StatusBar's gCtxWaiting)
static double gMenuGone; static dispatch_block_t gMenuAgain;
static BOOL DMWaitForContextMenu(NSString *key, dispatch_block_t again) {
    if (T >= gMenuGone) return NO;
    if (!gMenuAgain) After(gMenuGone - T, ^{ dispatch_block_t b = gMenuAgain; gMenuAgain = nil; if (b) b(); });
    gMenuAgain = [again copy];
    return YES;
}
static BOOL gGuided; static BOOL DMGARefuses(NSString *what) { return gGuided; }
static double gStripGone;                   // (Stage Manager's strip, brought out by a swipe, is presented until then)
#define DMSMFree() (gStripGone > 0)
#define DMSMStripPresented() (T < gStripGone)
#define DMSMStripSwipeHeld() NO
#define DMSMStripPresentationEnd(what) ((void)0)
#define DM_FEATURE_MARK(x) ((void)0)
#define MSBDWin_DMWindowActionLeft DMWindowActionLeft
static void DMOpenApp(NSString *b);
static void MSBDOpenApp(NSString *b) { DMOpenApp(b); }
static void DMPrewarmQuitClear(NSString *b);
static NSMutableDictionary<NSString *, NSNumber *> *gWindowLaunchUntil;
static BOOL DMWindowedLaunchEligible(NSString *b) { NSNumber *u = gWindowLaunchUntil[b]; return !(u && T < u.doubleValue) && gEngine != DMEngineNone && !gFullScreenOnly; }
static NSMutableDictionary<NSString *, NSNumber *> *gMemPendingRelaunch;

// (the display an icon was tapped on, and the same tap made again there: SpringBoard's launch hook)
@interface UIScreen : NSObject
+ (NSArray *)screens;
@end
static UIScreen *gTV; static BOOL gTVUp; static id gTapOn; static int gTVTaps;
@interface UIScreen (Main)
+ (UIScreen *)mainScreen;
@end
@interface NSMutableDictionary (IconView)   // (an icon: its app, its window, that window's screen; tapped, SpringBoard's launch from there)
- (UIView *)window;
- (UIScreen *)screen;
- (void)_handleTap;
@end
@implementation NSMutableDictionary (IconView)
- (UIView *)window { return self[@"window"]; }
- (UIScreen *)screen { return self[@"screen"]; }
- (void)_handleTap { gTVTaps++; SpringBoardsTap(self[@"b"]); }
@end
static NSString *DMIconViewApp(id icon) { return icon[@"b"]; }
@implementation UIScreen
+ (UIScreen *)mainScreen { static UIScreen *s; return s = s ?: [UIScreen new]; }
+ (NSArray *)screens { return gTVUp && gTV ? @[@"iPad", gTV] : @[@"iPad"]; }
@end
static UIScreen *DMIconTapOtherDisplay(id settings) { return settings; }
@interface TapApp : NSObject
@end
@implementation TapApp
- (NSString *)bundleIdentifier { return APP; }
@end
static void ActivateFromIcon(NSString *bundleID, id icon);
@interface TapCtl : NSObject
@end
@implementation TapCtl
- (void)activateApplication:(id)app fromIcon:(id)icon location:(id)location activationSettings:(id)settings actions:(id)actions { if (settings == gTapOn) gTVTaps++; ActivateFromIcon([app bundleIdentifier], icon); }
@end
#include "cut.h"   // (the shipped functions)

// (an app that has a window: it is shown, not one marked as closing -- nor, where the shipped line says so, one of an app whose quit is under way)
static BOOL DMSurfaceWindowForApp(NSString *b) {
    UIView *s = DMStageForBundle(b);
#ifdef SURFACE_ASKS_END
    if (gEngine != DMEngineZetsu && DMAppIsEnding(b)) return NO;
#endif
#ifdef ZETSU_SURFACE_ASKS_END
    if (gEngine == DMEngineZetsu && MSBDMemoryLaunchWaits(b)) return NO;
#endif
    return s && !s[@"closing"];
}
static void DMPrewarmQuitClear(NSString *b) { DMQuitOpenedAgain(b); }
static void OpenGoesOn(NSString *b) {
    gToTV = gExt15 && MSBExt15TVMenuChosen();
    DMPrewarmQuitClear(b); if (DMWindowedLaunch(b)) return;
    gFullScreenOpens++; gOpenedAt = T;
    if (gEngine == DMEngineNone && (gRecordPid || gOldStands)) return;   // (SpringBoard's own answer again: brought forward, and nothing opens)
    Launch();
}
// (SpringBoard hears that the process has ended)
static void Heard(void) {
    if (gRecordPid <= 0) return;
    gRecordPid = 0; gScene = nil;
    DMMemMonNoteAppExit(nil, APP, 0, 0, YES);
    After(gLookup, ^{   // (the engine takes the window it finds under the app's name; the picture in it is let go 1.1 s later)
        UIView *s = DMStageForBundle(APP);
        if (!s) return;
        [gStages removeObjectIdenticalTo:s];
        if (s[@"new"]) After(1.1, ^{ gAborts++; });
    });
    if (gLaunchWanted) { gLaunchWanted = 0; Launch(); }
}
static double gEndAfterKill, gHeardAfterEnd; static BOOL gWindowed;
static void QuitNow(NSString *b) {   // (DMForceQuitBundle once nothing holds it back)
    DMQuitNoteInstance(b);
    if (!gAppQuitAt) gAppQuitAt = [NSMutableDictionary dictionary];
    gAppQuitAt[b] = @(T);
    if (gWindowed) After(0.25, ^{ [gStages removeAllObjects]; });   // (its own close animation)
    After(gWindowed ? 0.3 : 0.44, ^{
        if (!DMQuitActsOn(b)) return;
        DMNoteAppQuitting(b);
        if (gEndAfterKill >= 0) After(gEndAfterKill + gHeardAfterEnd, ^{ Heard(); });
    });
}
static void SwipeUp(NSString *b) { DMNoteAppQuitting(b); After(gEndAfterKill + gHeardAfterEnd, ^{ Heard(); }); }   // (iPadOS's own quit: only its kill is ours to see)
static void Tick(void) { DMMemRelaunchTick(); After(0.2, ^{ Tick(); }); }
static void Fresh(BOOL windowed) {
    T = 0; Drop(); gStages = [NSMutableArray array]; gRecordPid = 100; gNextPid = 200; gLaunchWanted = 0; gWindowed = windowed;
    gFullScreenOpens = gTriggers = gAborts = gOtherLaunches = gTapLaunches = 0; gOpenedAt = -1; gEngine = DMEngineAerial; gNoHold = gNoLaunchWait = NO; gFlag = NULL; gOldStands = NO; [gSMAfterTVEmpty removeAllObjects]; gMenuGone = gStripGone = 0; gMenuAgain = nil; gGuided = gLocked = gLinkTaken = gExt15 = gToTV = NO; gAnswers = gRefusals = 0; [gSMStripWaiting removeAllObjects]; gScene = [Scene of:100];
    if (windowed) [gStages addObject:[@{ @"b": APP } mutableCopy]];
    [gAppQuitAt removeAllObjects]; [gQuitInstancePid removeAllObjects]; [gWindowLaunchUntil removeAllObjects]; [gMemPendingRelaunch removeAllObjects]; [gMemRelaunchWaiting removeAllObjects];
#ifdef HAVE_HOLD
    [gAppEnding removeAllObjects]; [gMemOpenHeld removeAllObjects]; Drop();   // (and what those let go)
#endif
    After(0.013, ^{ Tick(); });
}
// (Stage Manager: the last window on an extended display goes with that display's empty desktop, asked for as the app is quit, there at `over`; <0: never)
static void LastOnTV(NSString *whose, double over) {
    if (!gSMAfterTVEmpty) gSMAfterTVEmpty = [NSMutableArray array];
    [gSMAfterTVEmpty addObject:@[@"its removal", @"the TV", whose]]; if ([whose isEqual:APP]) gOldStands = YES;
    if (over >= 0) After(over, ^{ [gSMAfterTVEmpty removeAllObjects]; gOldStands = NO; });
}
static void IconTap(void) {   // (a tap on the icon with the engine's own switch on: what our hook decides, then the engine's own handling)
    DMPrewarmQuitClear(APP);
    if (DMStageForBundle(APP) && DMSurfaceWindowForApp(APP)) return;
#ifdef HAVE_HOLD
    if (DMAerialHoldsTap(APP)) return;
#endif
    [AerialCore triggerAerialForBundle:APP withFrame:CGRectZero];
}

static void WindowedTap(void) {   // (the same tap where our hook asks the engine for the window)
    DMPrewarmQuitClear(APP);
    if (!DMWindowedLaunch(APP)) { gFullScreenOpens++; gOpenedAt = T; Launch(); }
}
static void AerialOpens(int way) { if (way == 2) WindowedTap(); else if (way) IconTap(); else DMOpenApp(APP); }

// (the other engines: a tap on the icon as each has it. 0: Stage Manager, 1: no window engine, 2: Zetsu, 3: Zetsu, opened from our Dock or Finder,
//  4: Stage Manager or no engine, opened from Finder or a menu, 5: the Dock of the iPadOS 15 TV desktop, 6: the same two, a link or Spotlight)
enum { Ways = 7 };
static const char *kWays[] = { "Stage Manager", "no engine", "Zetsu, a tap", "Zetsu, a launch", "Finder, a menu", "the iPadOS 15 TV's Dock", "a link" };
static void Link(NSDictionary *options, NSString *from) { int n = 7; OpenRequest(APP, options, nil, from, ^{ gAnswers += n - 6; }); }   // (a block of this very call, as SpringBoard's)
static void EngineLink(NSString *from) { int n = 7; gAnsweredAt = gSpotlightAt = -1; gTVBrought = gMovedPid = 0; WindowLaunchRequest(APP, @{ @"url": [NSURL URLWithString:@"test:1"] }, nil, from, ^{ gAnswers += n - 6; gAnsweredAt = T; }); }
static BOOL Zetsu(int way) { return way == 2 || way == 3; }
static void OtherTap(int way) {
    if (way == 0) { DMPrewarmQuitClear(APP); if (!DMSMAddToStage(APP, nil)) DMOpenApp(APP); }
    else if (way == 5) XTVAddFwd(APP);
    else if (way == 6) Link(nil, @"lsd");
    else if (way >= 3) DMOpenApp(APP);
    else if (!DMWindowedLaunch(APP)) { DMPrewarmQuitClear(APP); ActivateFromIcon(APP, @1); }
}
static void OtherFresh(int way, BOOL windowed) { Fresh(windowed && Zetsu(way)); gEngine = Zetsu(way) ? DMEngineZetsu : DMEngineNone; gWindowed = windowed; }
static BOOL OtherOpened(int way) {   // (opened once, by the new process, on the engine's own way)
    if (gRecordPid != 200 || gTriggers || gTapLaunches + gOtherLaunches + gFullScreenOpens != 1) return NO;
    return way == 0 || way == 5 || way == 6 ? gTapLaunches == 1 : way == 4 ? gFullScreenOpens == 1 : way == 1 ? YES : gOtherLaunches == 1 && gStages.count == 1 && gStages[0][@"new"];
}

#ifdef HAVE_LEAVING
static void Leaving(void) { DMQuitNoteLeaving(APP); }
#else
static void Leaving(void) { DMNoteAppEnding(APP, DMAppPid(APP)); }   // (as before 595's finding)
#endif
int main(int argc, char **argv) { @autoreleasepool {
    BOOL quick = argc > 1;   // (the made-to-fail copies: every sixth moment)
    // 1. The log's own times: quit in full screen, the Dock clicked 3 ms before the process ended and 23 ms before SpringBoard heard of it
    for (int way = 0; way < 3; way++) {
        Fresh(NO); gEndAfterKill = 0.893; gHeardAfterEnd = 0.020; gLookup = 0.0;
        DMForceQuitBundle(APP);
        After(1.330, ^{ AerialOpens(way); });
        RunTo(8);
        CHECK(gAborts == 0, "the log's times (%s): SpringBoard aborts", way ? "a tap on the icon" : "a launch");
        CHECK(gStages.count == 1 && gRecordPid == 200, "the log's times (%s): the app's window stands at the end", way ? "a tap on the icon" : "a launch");
        CHECK(gOpenedAt < 1.353 + 0.18 + 0.001, "the log's times (%s): opened %.3f s after the red light, once the end was over", way ? "a tap on the icon" : "a launch", gOpenedAt);
    }
    // 2. Every moment of the click, over how long the app takes to end, how late SpringBoard hears of it and how late the engine looks for its window
    int runs = 0, aborts = 0, none = 0, twice = 0, late = 0, waited = 0, held = 0;
    double ends[] = { 0.02, 0.2, 0.893, 3.0, 4.9 }, hears[] = { 0.002, 0.020, 0.2 }, looks[] = { 0.0, 0.016, 0.09, 0.17 };
    for (int kind = 0; kind < 4; kind++)   // 0: quit in full screen, 1: quit in its window, 2, 3: the App Switcher's swipe up of it in full screen, in its window
    for (int way = 0; way < 2; way++) for (int e = 0; e < 5; e++) for (int h = 0; h < 3; h++) for (int l = 0; l < 4; l++)
    for (double click = 0.0; click < 6.0; click += (click < 0.6 ? 0.03 : 0.047) * (quick ? 6 : 1)) @autoreleasepool {
        Fresh(kind == 1 || kind == 3); gEndAfterKill = ends[e]; gHeardAfterEnd = hears[h]; gLookup = looks[l];
        double heard = (kind == 0 ? 0.44 : kind == 1 ? 0.3 : 0.0) + ends[e] + hears[h];
        if (kind != 1 && click == 0.0) continue;
        if (kind >= 2) SwipeUp(APP); else DMForceQuitBundle(APP);
        After(click, ^{ if (way) IconTap(); else DMOpenApp(APP); });
        RunTo(MAX(click, heard) + 2.5);
        runs++;
        if (gAborts) aborts++;
        if (!gStages.count) none++;
        if (gTriggers != 1 || gFullScreenOpens) twice++;
        if (gOpenedAt > MAX(click, heard + 0.18) + 0.001) late++;
        if (click > heard + 0.181 && gOpenedAt > click + 0.0001) waited++;
        if (gOpenedAt > click + 0.0001) held++;
    }
    CHECK(aborts == 0, "every moment: SpringBoard aborts in %d of %d runs", aborts, runs);
    CHECK(none == 0, "every moment: no window at the end in %d of %d runs", none, runs);
    CHECK(twice == 0, "every moment: not opened exactly once in %d of %d runs", twice, runs);
    CHECK(late == 0, "every moment: opened later than the end's own step in %d of %d runs", late, runs);
    CHECK(waited == 0, "every moment: an open after the end is over waits in %d of %d runs", waited, runs);
    CHECK(runs > (quick ? 3000 : 20000), "the grid ran whole (%d runs, %d kept for the end)", runs, held);
    // 3. Clicked twice, or three times: one open, never full screen beside its window
    for (int n = 2; n <= 3; n++) for (int way = 0; way < 3; way++) {
        Fresh(NO); gEndAfterKill = 0.893; gHeardAfterEnd = 0.02; gLookup = 0.0; DMForceQuitBundle(APP);
        for (int i = 0; i < n; i++) After(0.9 + 0.15 * i, ^{ AerialOpens(way); });
        RunTo(12);
        CHECK(gTriggers == 1 && gFullScreenOpens == 0 && gAborts == 0 && gStages.count == 1, "clicked %d times (%s): opened %d times, %d of them full screen", n, way ? "taps" : "launches", gTriggers + gFullScreenOpens, gFullScreenOpens);
    }
    // 4. Relaunch alone, and Relaunch with a click during it: one open
    for (int click = 0; click < 2; click++) {
        Fresh(NO); gEndAfterKill = 0.893; gHeardAfterEnd = 0.02; gLookup = 0.0; DMMemRelaunchBegin(APP, 100);
        if (click) After(1.1, ^{ DMOpenApp(APP); });
        RunTo(12);
        CHECK(gTriggers == 1 && gFullScreenOpens == 0 && gAborts == 0 && gStages.count == 1, "Relaunch%s: opened %d times, %d aborts", click ? " and a click" : "", gTriggers + gFullScreenOpens, gAborts);
    }
    //    ... of an app that takes 5 s to end (its exit is waited for since 1.9.5.2): clicked meanwhile or not, opened once
    for (int click = 0; click < 2; click++) {
        Fresh(NO); gEndAfterKill = 5; gHeardAfterEnd = 0.02; gLookup = 0.0; DMMemRelaunchBegin(APP, 100);
        if (click) After(3.5, ^{ DMOpenApp(APP); });
        RunTo(15);
        CHECK(gTriggers == 1 && gFullScreenOpens == 0 && gAborts == 0 && gStages.count == 1, "Relaunch of a slow app%s: opened %d times, %d aborts", click ? " and a click" : "", gTriggers + gFullScreenOpens, gAborts);
    }
    // 5. Quit again while its open waits: it stays quit
    Fresh(NO); gEndAfterKill = 0.893; gHeardAfterEnd = 0.02; gLookup = 0.0; DMForceQuitBundle(APP);
    After(0.9, ^{ DMOpenApp(APP); }); After(1.0, ^{ DMForceQuitBundle(APP); }); RunTo(12);
    CHECK(gTriggers == 0 && gFullScreenOpens == 0 && !gStages.count, "quit again while its open waits: it is opened all the same");
    //    ... and quit again, or clicked again, while the kept open waits for the old window: its process has ended, the engine is slow to let it go
    for (int way = 0; way < 4; way++) {   // 0: nothing more, 1: quit again, 2: launched again, 3: tapped again
        Fresh(YES); gStages[0][@"closing"] = @YES; gEndAfterKill = 0.28; gHeardAfterEnd = 0.02; gLookup = 9.0; gWindowed = NO;
        SwipeUp(APP); After(0.1, ^{ DMOpenApp(APP); });
        if (way) After(0.7, ^{ if (way == 1) DMQuitNoteInstance(APP); else if (way == 2) DMOpenApp(APP); else IconTap(); });
        After(1.2, ^{ for (UIView *s in [gStages copy]) if (!s[@"new"]) [gStages removeObjectIdenticalTo:s]; });
        RunTo(6);
        const char *names[] = { "nothing more", "quit again", "launched again", "tapped again" };
        CHECK(gTriggers + gFullScreenOpens == (way == 1 ? 0 : 1), "the old window slow to go, %s: opened %d times", names[way], gTriggers + gFullScreenOpens);
    }
    //    ... Relaunch, and a click while the old window is slow to go: opened once
    for (int way = 0; way < 2; way++) {
        Fresh(YES); gStages[0][@"closing"] = @YES; gEndAfterKill = 0.28; gHeardAfterEnd = 0.02; gLookup = 9.0; gWindowed = NO;
        DMMemRelaunchBegin(APP, 100); After(1.2, ^{ if (way) IconTap(); else DMOpenApp(APP); });
        After(1.6, ^{ for (UIView *s in [gStages copy]) if (!s[@"new"]) [gStages removeObjectIdenticalTo:s]; });
        RunTo(6);
        CHECK(gTriggers == 1 && gFullScreenOpens == 0, "Relaunch with an old window slow to go, %s: opened %d times, %d of them full screen", way ? "tapped" : "launched", gTriggers + gFullScreenOpens, gFullScreenOpens);
    }
    //    ... the App Switcher's swipe up of a window: Aerial lets it go only 0.36 s after the process ended (the log of 24 Dec). Clicked at any moment
    //    until then, the app opens again in a window of its own
    for (int way = 0; way < 2; way++) {
        int lost = 0, n = 0;
        for (double click = 0.02; click < 1.6; click += 0.02) @autoreleasepool {
            Fresh(YES); gEndAfterKill = 0.28; gHeardAfterEnd = 0.02; gLookup = 0.36;
            SwipeUp(APP); After(click, ^{ if (way) IconTap(); else DMOpenApp(APP); });
            RunTo(5); n++;
            if (gStages.count != 1 || !gStages[0][@"new"] || gRecordPid != 200 || gFullScreenOpens || gAborts) lost++;
        }
        CHECK(!lost, "swiped up, its window 0.36 s slower than the process, %s: %d of %d clicks lost", way ? "tapped" : "launched", lost, n);
    }
    //    ... opened, quit and opened again with nothing cleared in between: the first open's 4 s do not make the second one a full-screen open
    for (int way = 0; way < 2; way++) for (int q = 0; q < 3; q++) {
        double quit = q == 0 ? 1.0 : q == 1 ? 2.5 : 4.0; int full = 0, none = 0, n = 0;
        for (double click = 0.02; click < 2.4; click += 0.06) @autoreleasepool {
            Fresh(NO); gRecordPid = 0; gScene = nil; gEndAfterKill = 0.28; gHeardAfterEnd = 0.02; gLookup = 0.0; gWindowed = YES;
            After(0.001, ^{ DMOpenApp(APP); }); After(0.5, ^{ gNextPid = 300; [gStages[0] removeObjectForKey:@"new"]; });
            After(quit, ^{ DMForceQuitBundle(APP); }); After(quit + click, ^{ if (way) IconTap(); else DMOpenApp(APP); });
            RunTo(quit + click + 4); n++;
            if (gFullScreenOpens) full++;
            else if (gStages.count != 1 || gRecordPid != 300) none++;
        }
        CHECK(!full && !none, "opened, quit after %.1f s, %s: %d of %d full screen, %d not opened", quit, way ? "tapped" : "launched", full, n, none);
    }
    //    ... opened by a link, or for a Spotlight result, while the quit still ends: the new process gets it, not the one that ends
    for (int kind = 0; kind < 2; kind++) {
        int wrong = 0, n = 0;
        for (double click = 0.02; click < 2.4; click += 0.06) @autoreleasepool {
            Fresh(NO); gEndAfterKill = 0.893; gHeardAfterEnd = 0.02; gLookup = 0.0;
            DMForceQuitBundle(APP);
            After(click, ^{ DMOpenApp(APP); if (kind) DMDeliverActionsToWindow(APP, @[@"a"], 0); else DMDeliverURLToWindow(APP, [NSURL URLWithString:@"test:1"], 0); });
            RunTo(8); n++;
            if (gScene.pid != 200 || gScene.got.count != 1) wrong++;
        }
        CHECK(!wrong, "%s while the quit ends: %d of %d not handed to the new process", kind ? "a Spotlight result" : "a link", wrong, n);
    }
    // 6. A process that does not end: a click after 10 s opens as before, and an end much later opens nothing by itself
    Fresh(NO); gEndAfterKill = -1; gLookup = 0.0; DMForceQuitBundle(APP);
    After(1.0, ^{ DMOpenApp(APP); }); RunTo(10.9); int before = gTriggers;
    CHECK(before == 0, "a process that does not end: opened over it");
    After(0.1, ^{ DMOpenApp(APP); }); RunTo(12);
    CHECK(gTriggers == 1, "a process that does not end: a click 11 s later does nothing");
    Fresh(NO); gEndAfterKill = -1; gLookup = 0.0; DMForceQuitBundle(APP);
    After(1.0, ^{ DMOpenApp(APP); }); After(60, ^{ Heard(); }); RunTo(70);
    CHECK(gTriggers == 0 && gFullScreenOpens == 0, "an end a minute later opens the app out of nothing");
    Fresh(NO); gEndAfterKill = -1; gLookup = 0.0; DMForceQuitBundle(APP);
    After(1.0, ^{ DMOpenApp(APP); }); After(60, ^{ gEndAfterKill = 0.3; SwipeUp(APP); }); RunTo(70);
    CHECK(gTriggers == 0 && gFullScreenOpens == 0, "a quit a minute later opens the app out of nothing");
    Fresh(NO); gEndAfterKill = -1; gLookup = 0.0; DMForceQuitBundle(APP);   // (the open is let go by itself 10.5 s after it was asked for: here the later quit comes first)
    After(9.5, ^{ DMOpenApp(APP); }); After(12, ^{ gEndAfterKill = 0.3; SwipeUp(APP); }); RunTo(70);
    CHECK(gTriggers == 0 && gFullScreenOpens == 0, "a quit 2 s after the first was given up: the open asked for in the first one's time is done");
    // 7. An app iPadOS ended by itself, and an app that was not quit at all: opened at once
    Fresh(NO); gLookup = 0.0; Heard(); After(0.05, ^{ DMOpenApp(APP); }); RunTo(3);
    CHECK(gTriggers == 1 && gOpenedAt < 0.051, "an app that was not quit by the user waits");
    // 8. MilkyWay4: opened at the click, as before (it keeps the window of an app that has ended)
    Fresh(NO); gEngine = DMEngineMilkyWay; gEndAfterKill = 0.893; gHeardAfterEnd = 0.02; gLookup = 9.0; DMForceQuitBundle(APP);
    After(1.0, ^{ DMOpenApp(APP); }); RunTo(3);
    CHECK(gOtherLaunches == 1 && gTriggers == 0 && gOpenedAt < 1.0001, "MilkyWay4: not opened at the click");
    //    ... and a tap SpringBoard has with it
    Fresh(NO); gEngine = DMEngineMilkyWay; gEndAfterKill = 0.893; gHeardAfterEnd = 0.02; gLookup = 9.0; DMForceQuitBundle(APP);
    After(1.0, ^{ ActivateFromIcon(APP, @1); }); RunTo(1.1);
    CHECK(gOpenedAt > 0.999 && gOpenedAt < 1.0001, "MilkyWay4: a tap waits");
    // 9. The debug switch puts the old behaviour back (for the iPad's A/B row): the log's times abort again
    Fresh(NO); gNoHold = YES; gEndAfterKill = 0.893; gHeardAfterEnd = 0.020; gLookup = 0.0; DMForceQuitBundle(APP);
    After(1.330, ^{ DMOpenApp(APP); }); RunTo(8);
    CHECK(gAborts == 1, "with /tmp/msb-noopenhold the log's times do not abort: the stand-in proves nothing");
    // 10. Stage Manager, Zetsu and no window engine: every moment of the tap opens the app, once, as soon as the end is over
    for (int way = 0; way < Ways; way++) for (int kind = 0; kind < 3; kind++) {   // kind 0: quit in full screen, 1: quit in its window, 2: the App Switcher's swipe up
        int n = 0, lost = 0, late = 0, waited = 0;
        for (int e = 0; e < 5; e++) for (int h = 0; h < 3; h++) for (int l = 0; l < (Zetsu(way) ? 4 : 1); l++)
        for (double click = kind == 2 ? 0.02 : 0.0; click < 6.0; click += (click < 0.6 ? 0.03 : 0.047) * (quick ? 4 : 1)) @autoreleasepool {
            OtherFresh(way, kind > 0); gEndAfterKill = ends[e]; gHeardAfterEnd = hears[h]; gLookup = kind == 2 && l == 3 ? 0.36 : looks[l];   // (0.36: a window that still stands, slow to go)
            double heard = (kind == 0 ? 0.44 : kind == 1 ? 0.3 : 0.0) + ends[e] + hears[h], over = heard + 0.18;
            if (Zetsu(way) && kind == 2) over = MAX(over, heard + gLookup) + 0.2;   // (its window goes with the process: seen gone by the watcher's tick)
            if (kind == 2) SwipeUp(APP); else DMForceQuitBundle(APP);
            After(click, ^{ OtherTap(way); }); RunTo(MAX(click, heard) + 2.5);
            n++;
            if (!OtherOpened(way)) lost++;
            else if (gOpenedAt > MAX(click, over) + 0.001) late++;
            if (click > over + 0.001 && gOpenedAt > click + 0.0001) waited++;
        }
        const char *kinds[] = { "quit in full screen", "quit in its window", "swiped up" };
        CHECK(!lost, "%s, %s: %d of %d taps lost", kWays[way], kinds[kind], lost, n);
        CHECK(!late && !waited, "%s, %s: %d opened late, %d wait after the end", kWays[way], kinds[kind], late, waited);
    }
    for (int way = 0; way < Ways; way++) {
        //  ... tapped three times: one open
        OtherFresh(way, NO); gEndAfterKill = 0.893; gHeardAfterEnd = 0.02; gLookup = 0.0; DMForceQuitBundle(APP);
        for (int i = 0; i < 3; i++) After(0.9 + 0.15 * i, ^{ OtherTap(way); });
        RunTo(8);
        CHECK(OtherOpened(way), "%s, tapped three times: opened %d times", kWays[way], gTapLaunches + gOtherLaunches + gFullScreenOpens);
        //  ... quit again while its open waits: it stays quit
        OtherFresh(way, NO); gEndAfterKill = 0.893; gHeardAfterEnd = 0.02; gLookup = 0.0; DMForceQuitBundle(APP);
        After(0.9, ^{ OtherTap(way); }); After(1.0, ^{ DMForceQuitBundle(APP); }); RunTo(8);
        CHECK(!gRecordPid && !gTapLaunches && !gOtherLaunches && !gFullScreenOpens, "%s, quit again while its open waits: opened all the same", kWays[way]);
        //  ... a process that does not end: a tap after 10 s goes on as before
        OtherFresh(way, NO); gEndAfterKill = -1; gLookup = 0.0; DMForceQuitBundle(APP);
        After(1.0, ^{ OtherTap(way); }); After(11.0, ^{ OtherTap(way); }); RunTo(12);
        CHECK(gOpenedAt > 10.999 && gOpenedAt < 11.001, "%s, a process that does not end: a tap 11 s later is %s", kWays[way], gOpenedAt < 0 ? "lost" : "not the one that opens");
        //  ... an app that was not quit: at once
        OtherFresh(way, NO); After(0.05, ^{ OtherTap(way); }); RunTo(3);
        CHECK(gOpenedAt > 0.049 && gOpenedAt < 0.0501, "%s: an app that was not quit waits", kWays[way]);
        //  ... the debug switch: as before, a tap in the end's time is lost (else the stand-in proves nothing)
        OtherFresh(way, YES); gNoLaunchWait = YES; gEndAfterKill = 0.893; gHeardAfterEnd = 0.02; gLookup = 0.0; DMForceQuitBundle(APP);
        After(0.6, ^{ OtherTap(way); }); RunTo(4);
        CHECK(gRecordPid != 200 && gOpenedAt < 0.601, "%s: with /tmp/msb-nolaunchwait the tap still waits, or the stand-in loses nothing", kWays[way]);
    }
#ifdef HAVE_GOESON
    // 11. An app that fills an extended display (Zetsu, 1.9.5.2) leaves it before its quit runs: clicked at any moment from the red light on, it opens again, once
    for (int way = 2; way < 4; way++) {
        int n = 0, lost = 0;
        for (double click = 0.02; click < 3.0; click += 0.04) @autoreleasepool {
            OtherFresh(way, NO); gEndAfterKill = 0.893; gHeardAfterEnd = 0.02; gLookup = 0.0;
            Leaving();
            After(0.7, ^{ gQuitGoesOn = APP; DMForceQuitBundle(APP); gQuitGoesOn = nil; });
            After(click, ^{ OtherTap(way); }); RunTo(7); n++;
            if (!OtherOpened(way)) lost++;
        }
        CHECK(!lost, "%s, off an extended display first: %d of %d clicks lost", kWays[way], lost, n);
        n = lost = 0;   //  ... a menu brought out meanwhile (0.3 to 1.1 s) holds the quit back once more: the same
        for (double click = 0.02; click < 3.0; click += 0.04) @autoreleasepool {
            OtherFresh(way, NO); gEndAfterKill = 0.893; gHeardAfterEnd = 0.02; gLookup = 0.0;
            Leaving(); After(0.3, ^{ gMenuGone = 1.1; });
            After(0.7, ^{ gQuitGoesOn = APP; DMForceQuitBundle(APP); gQuitGoesOn = nil; });
            After(click, ^{ OtherTap(way); }); RunTo(7); n++;
            if (!OtherOpened(way)) lost++;
        }
        CHECK(!lost, "%s, off an extended display first, a menu up then: %d of %d clicks lost", kWays[way], lost, n);
    }
    //  ... quit once more on its way off: the last thing asked for was its quit, so an open asked for between the two is not made; one asked for after it is
    for (int way = 2; way < 4; way++) for (int after = 0; after < 2; after++) {
        OtherFresh(way, NO); gEndAfterKill = 0.893; gHeardAfterEnd = 0.02; gLookup = 0.0;
        Leaving();
        After(0.2, ^{ OtherTap(way); }); After(0.4, ^{ Leaving(); }); if (after) After(0.5, ^{ OtherTap(way); });
        After(0.7, ^{ gQuitGoesOn = APP; DMForceQuitBundle(APP); gQuitGoesOn = nil; });
        RunTo(7);
        CHECK(!OtherOpened(way) == !after, "%s, off an extended display first: quit, opened, quit again%s: %s", kWays[way], after ? ", opened" : "", after ? "it does not open" : "it opens again");
    }
#endif
#ifdef HAVE_TAPAGAIN
    // 12. Tapped on another display while the quit ends: the same tap is made again there, not an open on the iPad; the display gone meanwhile: the iPad's
    for (int gone = 0; gone < 2; gone++) {
        OtherFresh(2, NO); gEndAfterKill = 0.893; gHeardAfterEnd = 0.02; gLookup = 0.0; gTV = [UIScreen new]; gTVUp = YES; gTapOn = gTV; gTVTaps = 0; DMForceQuitBundle(APP);
        After(0.6, ^{ DMPrewarmQuitClear(APP); ActivateFromIcon(APP, @1); }); if (gone) After(0.8, ^{ gTVUp = NO; });
        RunTo(6); gTapOn = nil;
        CHECK(gone ? gTVTaps == 0 && gOtherLaunches == 1 && !gTapLaunches : gTVTaps == 1 && gTapLaunches == 1 && !gOtherLaunches && !gFullScreenOpens,
              "tapped on another display while the quit ends%s: %d taps there, %d windows on the iPad", gone ? ", the cable pulled" : "", gTVTaps, gOtherLaunches);
    }
#endif
    // 14. A link while the quit ends: its sender is answered once; a launch in the background is not kept and brings nothing up; the debug switch
    for (int i = 0; i < 4; i++) {
        OtherFresh(6, NO); gEndAfterKill = 0.893; gHeardAfterEnd = 0.02; gLookup = 0.0; gFlag = i == 3 ? "/tmp/msb-nolinkhold" : NULL; DMForceQuitBundle(APP);
        After(0.6, ^{ Link(i == 1 ? @{ @"__ActivateSuspended": @YES } : i == 2 ? nil : @{ @"__ActivateSuspended": @NO }, i == 2 ? @"dasd" : @"lsd"); }); RunTo(6);
        CHECK(gAnswers == 1, "a link while the quit ends (%d): its sender is answered %d times", i, gAnswers);
        CHECK(i ? !gRecordPid && gOpenedAt < 0.601 : OtherOpened(6) && gOpenedAt > 1.3, "a link while the quit ends: %s", i == 0 ? "lost" : i == 3 ? "the debug switch does nothing, or the stand-in loses nothing" : "a launch in the background is kept");
    }
    //     ... one answer whatever becomes of it: quit again, the icon tapped after it, an app that never ends
    for (int i = 0; i < 3; i++) {
        @autoreleasepool {
            OtherFresh(6, NO); gEndAfterKill = i == 2 ? -1 : 0.893; gHeardAfterEnd = 0.02; gLookup = 0.0; DMForceQuitBundle(APP);
            After(0.6, ^{ Link(nil, @"lsd"); }); if (i == 0) After(0.8, ^{ DMForceQuitBundle(APP); }); if (i == 1) After(0.8, ^{ ActivateFromIcon(APP, @1); }); RunTo(14);
        }
        CHECK(gAnswers == 1 && gRefusals == 1, "a link that is not opened after all (%d): its sender is answered %d times, %d of them no", i, gAnswers, gRefusals);
        CHECK(i == 0 ? !gRecordPid : i == 1 ? gRecordPid == 200 && gTapLaunches + gFullScreenOpens == 1 : gRecordPid == 100, "a link that is not opened after all (%d): the app is not as asked last", i);
    }
    //     ... not kept on the Lock Screen, nor when it goes to another app
    for (int i = 0; i < 2; i++) {
        OtherFresh(6, NO); gLocked = !i; gLinkTaken = i; gEndAfterKill = 0.893; gHeardAfterEnd = 0.02; gLookup = 0.0; DMForceQuitBundle(APP); After(0.6, ^{ Link(nil, @"lsd"); }); RunTo(6);
        CHECK(gOpenedAt > 0.599 && gOpenedAt < 0.601 && gAnswers == 1 && !gRefusals, "a link %s waits", i ? "for another app" : "on the Lock Screen");
    }
    //     ... chosen in a menu on the iPadOS 15 TV, of an app that takes its time to end: it still belongs there; one that was not does not
    for (int way = 4; way < 7; way += 2) for (int menu = 0; menu < 2; menu++) {
        OtherFresh(way, NO); gExt15 = YES; gMenuClickAt = -9; gEndAfterKill = 2.4; gHeardAfterEnd = 0.02; gLookup = 0.0; DMForceQuitBundle(APP);
        After(0.6, ^{ if (menu) gMenuClickAt = T; OtherTap(way); }); RunTo(8);
        CHECK(OtherOpened(way) && gOpenedAt > 2.7 && gToTV == menu, "%s on the iPadOS 15 TV, %s a menu there: %s", kWays[way], menu ? "from" : "not from", gToTV ? "it goes to the TV" : "it stays on the iPad");
    }
    // 16. With a window engine its own hook has such an open first: nothing is answered, put away or brought forward for the app that is ending. Once the quit
    //     is over it opens, once, with its link, and its sender hears so then
    for (int zetsu = 0; zetsu < 2; zetsu++) for (int fs = 0; fs < 2; fs++) {
        int n = 0, lost = 0, early = 0, spot = 0, sent = 0, answers = 0;
        for (int w = 0; w < 2; w++) for (int e = 0; e < 3; e++) for (double click = 0.02; click < 2.4; click += 0.03 * (quick ? 3 : 1)) @autoreleasepool {
            Fresh(w); if (zetsu) gEngine = DMEngineZetsu; gFullScreenOnly = fs;
            gEndAfterKill = ends[e]; gHeardAfterEnd = 0.02; gLookup = 0.0; double heard = (w ? 0.3 : 0.44) + ends[e] + 0.02, over = heard + 0.18;
            DMForceQuitBundle(APP); After(click, ^{ EngineLink(@"com.apple.Spotlight"); });
            RunTo(MAX(click, over) + 4.0); n++;
            if (gRecordPid != 200 || gAborts || gFullScreenOpens || gTriggers + gOtherLaunches + gTapLaunches != 1 || (fs ? gTapLaunches != 1 : gStages.count != 1)) lost++;
            if (gAnswers != 1 || gRefusals) answers++;
            if (click < heard && gAnsweredAt < heard) early++;
            if (!fs && click < heard && gSpotlightAt < heard) spot++;
            if (!fs && (gScene.pid != 200 || gScene.got.count != 1)) sent++;
        }
        gFullScreenOnly = NO;
        CHECK(!lost && !answers && !early && !spot && !sent, "%s%s, a link or a Spotlight result: %d of %d opens lost, %d senders without one answer, %d answered while the app was still ending, Spotlight put away then %d times, %d links lost",
              zetsu ? "Zetsu" : "Aerial", fs ? ", an app that cannot be a window" : "", lost, n, answers, early, spot, sent);
    }
    //     ... chosen in a menu on the iPadOS 15 TV, of an app that takes its time to end: what goes to the TV is the new process, not the one that ends
    for (int fs = 0; fs < 2; fs++) for (int menu = 0; menu < 2; menu++) {
        Fresh(NO); gFullScreenOnly = fs; gExt15 = YES; gMenuClickAt = -9; gEndAfterKill = 2.4; gHeardAfterEnd = 0.02; gLookup = 0.0; DMForceQuitBundle(APP);
        After(0.6, ^{ if (menu) gMenuClickAt = T; EngineLink(@"lsd"); }); RunTo(8); gFullScreenOnly = NO;
        CHECK(gRecordPid == 200 && gOpenedAt > 2.7 && (menu ? gMovedPid && gMovedPid != 100 : !gMovedPid), "a link %s a menu on the iPadOS 15 TV: %s", menu ? "from" : "not from", gMovedPid == 100 ? "the app that ends goes to the TV" : gMovedPid ? "it goes to the TV" : "it stays on the iPad");
    }
    //     ... the app lived on that TV: its window there goes with it and is not brought forward; asked for by an app on the TV it opens there
    for (int by = 0; by < 3; by++) {   // (0: from the iPad, 1: a request of an app on the TV, 2: that app's own link, SpringBoard's user action)
        Fresh(NO); gExt15 = YES; gMenuClickAt = -9; gTVApps = [NSMutableDictionary dictionary];
        for (NSString *b in @[APP, @"local.test.tv"]) { MSBExt15TVApp *a = [MSBExt15TVApp new]; a.box = [TVBox new]; gTVApps[b] = a; }
        gEndAfterKill = 0.893; gHeardAfterEnd = 0.02; gLookup = 0.0; DMForceQuitBundle(APP); __block BOOL took = YES;
        After(0.6, ^{ if (by < 2) EngineLink(by ? @"local.test.tv" : @"lsd"); else { gAnsweredAt = -1; gTVBrought = 0; took = MSBExt15UserAction(APP, nil, @"local.test.tv", ^{ gAnswers += by - 1; gAnsweredAt = T; }); } });
        RunTo(6); gExt15 = NO; gTVApps = nil;
        CHECK(took && !gTVBrought && gRecordPid == 200 && gTriggers == !by && gTapLaunches == !!by && gAnswers == 1 && !gRefusals && gAnsweredAt > 1.35,
              "an app that lived on the iPadOS 15 TV, quit and asked for again %s: brought forward there %d times, process %d, answered %d times, at %.2f s", by ? by == 1 ? "by an app there" : "by a link of an app there" : "from the iPad", gTVBrought, gRecordPid, gAnswers, gAnsweredAt);
    }
    // 13. Force Quit chosen in an icon's menu (the Dock's, the Home Screen's): the quit begins once that menu has gone. Tapped at any moment from the choice
    //     on, the app opens again, once, as soon as the quit is over (17.5.1: 0 of 8 taps 0.3 and 0.45 s after the choice came back)
    double gone[] = { 0.2, 0.45, 0.7, 3.2 };
    for (int way = -2; way < Ways; way++) {   // -2, -1: Aerial, a tap on the icon and a launch
        int n = 0, lost = 0, late = 0;
        for (int g = 0; g < 4; g++) for (int e = 0; e < 3; e++) for (double click = 0.02; click < 5.0; click += (click < 1.4 ? 0.03 : 0.11) * (quick ? 3 : 1)) @autoreleasepool {
            if (way < 0) Fresh(NO); else OtherFresh(way, NO);
            gEndAfterKill = ends[e]; gHeardAfterEnd = 0.02; gLookup = 0.0; gMenuGone = gone[g]; double over = gone[g] + 0.44 + ends[e] + 0.02 + 0.18;
            DMForceQuitBundle(APP);
            After(click, ^{ if (way == -2) IconTap(); else if (way == -1) DMOpenApp(APP); else OtherTap(way); });
            RunTo(MAX(click, over) + 2.5); n++;
            if (way < 0 ? gTriggers != 1 || gFullScreenOpens || gAborts || gStages.count != 1 || gRecordPid != 200 : !OtherOpened(way)) lost++;
            else if (gOpenedAt > MAX(click, over) + 0.001) late++;
        }
        const char *name = way == -2 ? "Aerial, a tap" : way == -1 ? "Aerial, a launch" : kWays[way];
        CHECK(!lost && !late, "%s, Force Quit in an icon's menu: %d of %d taps lost, %d opened late", name, lost, n, late);
        //  ... Force Quit chosen once more after the tap, in the menu's time or after it: it stays quit
        for (int i = 0; i < 2; i++) {
            if (way < 0) Fresh(NO); else OtherFresh(way, NO);
            gEndAfterKill = 0.893; gHeardAfterEnd = 0.02; gLookup = 0.0; gMenuGone = 0.7; DMForceQuitBundle(APP);
            After(0.3, ^{ if (way == -2) IconTap(); else if (way == -1) DMOpenApp(APP); else OtherTap(way); }); After(i ? 0.9 : 0.5, ^{ DMForceQuitBundle(APP); }); RunTo(8);
            CHECK(!gRecordPid && !gTriggers && !gTapLaunches && !gOtherLaunches && !gFullScreenOpens, "%s, Force Quit in an icon's menu chosen again %s: opened all the same", name, i ? "after the menu" : "in its time");
        }
    }
    //     ... the debug switch: as before, a tap in the menu's time is lost (else the stand-in proves nothing)
    OtherFresh(1, NO); gFlag = "/tmp/msb-noputoffhold"; gEndAfterKill = 0.2; gHeardAfterEnd = 0.02; gLookup = 0.0; gMenuGone = 0.5; DMForceQuitBundle(APP);
    After(0.3, ^{ OtherTap(1); }); RunTo(5);
    CHECK(gRecordPid != 200, "with /tmp/msb-noputoffhold a tap in the menu's time still opens: the stand-in proves nothing");
    //     ... the app ends by itself while the menu is still up and is opened again: the old quit is not for the new process
    Fresh(NO); gHeardAfterEnd = 0.02; gLookup = 0.0; gMenuGone = 1.2; DMForceQuitBundle(APP); After(0.2, ^{ Heard(); }); After(0.3, ^{ DMOpenApp(APP); }); gEndAfterKill = 0.1; RunTo(6);
    CHECK(gRecordPid == 200, "ended by itself and opened again while the menu was still up: the quit chosen before ends the new process");
    //     ... Guided Access begins while the menu is still up: not quit, and nothing is kept or waited for any more
    for (int i = 0; i < 3; i++) {
        OtherFresh(1, NO); gEndAfterKill = 0.2; gHeardAfterEnd = 0.02; gLookup = 0.0; gMenuGone = 0.6; if (i == 2) DMMemRelaunchBegin(APP, 100); else DMForceQuitBundle(APP);
        After(0.4, ^{ gGuided = YES; }); if (i == 0) After(0.5, ^{ OtherTap(1); }); if (i == 1) After(1.0, ^{ OtherTap(1); }); if (i == 2) After(4.0, ^{ Heard(); }); RunTo(14);
        if (i < 2) CHECK(gRecordPid == 100 && (i ? gOpenedAt > 0.999 && gOpenedAt < 1.001 : gOpenedAt < 0), "Guided Access begins before the quit does, a tap at %.1f s: the app %s", i ? 1.0 : 0.5, i ? "is kept from opening" : "comes up under it");
        else CHECK(!gRecordPid && !gTapLaunches && !gFullScreenOpens, "Guided Access begins before Relaunch's quit does, the app ends later by itself: opened by itself");
    }
    //     ... another app's quit goes on in the same moment: this one, quit again while its open waits, stays quit
    OtherFresh(1, NO); gEndAfterKill = 0.893; gHeardAfterEnd = 0.02; gLookup = 0.0; DMForceQuitBundle(APP); After(0.5, ^{ OtherTap(1); });
    After(0.7, ^{ gQuitGoesOn = @"local.test.other"; DMForceQuitBundle(APP); gQuitGoesOn = nil; }); RunTo(8);
    CHECK(!gRecordPid && !gTapLaunches && !gFullScreenOpens, "another app's quit goes on: this one's open, asked for before its second quit, is done all the same");
    // 15. Stage Manager's strip is out as the quit is asked for: it goes first, up to a second. Tapped meanwhile the app opens again, once; chosen in a menu
    //     before that, the same; the strip that stays: the quit is left, the tap is done then and one after it at once
    {
        int n = 0, lost = 0;
        for (int menu = 0; menu < 2; menu++) for (int way = 0; way < 5; way += 4) for (double gone = 0.1; gone < 1.0; gone += 0.21) for (double click = 0.02; click < 3.0; click += 0.05 * (quick ? 3 : 1)) @autoreleasepool {
            OtherFresh(way, NO); gEndAfterKill = 0.2; gHeardAfterEnd = 0.02; gLookup = 0.0; if (menu) gMenuGone = 0.4; gStripGone = (menu ? 0.4 : 0) + gone; DMForceQuitBundle(APP);
            After(click, ^{ OtherTap(way); }); RunTo(6); n++; if (!OtherOpened(way)) lost++;
        }
        CHECK(!lost, "Stage Manager's strip goes before the quit: %d of %d taps lost", lost, n);
        for (int i = 0; i < 2; i++) {
            OtherFresh(1, NO); gEndAfterKill = 0.2; gHeardAfterEnd = 0.02; gLookup = 0.0; gStripGone = 99; DMForceQuitBundle(APP); After(i ? 2.0 : 0.5, ^{ OtherTap(1); }); RunTo(14);
            CHECK(gRecordPid == 100 && (i ? gOpenedAt > 1.999 && gOpenedAt < 2.001 : gOpenedAt > 0.9 && gOpenedAt < 1.3), "Stage Manager's strip stays, the quit is left: a tap at %.1f s is done at %.2f s", i ? 2.0 : 0.5, gOpenedAt);
        }
        OtherFresh(1, NO); gEndAfterKill = 0.2; gHeardAfterEnd = 0.02; gLookup = 0.0; gStripGone = 0.9; DMForceQuitBundle(APP); After(0.3, ^{ OtherTap(1); }); After(0.5, ^{ DMForceQuitBundle(APP); }); RunTo(8);
        CHECK(!gRecordPid && !gTapLaunches && !gFullScreenOpens, "quit again while the strip still goes and an open waits: opened all the same");
    }
    //     ... Relaunch with a menu still up, of a quick app and of one that takes 5 s to end: opened once
    for (int slow = 0; slow < 2; slow++) {
        Fresh(NO); gEndAfterKill = slow ? 5 : 0.4; gHeardAfterEnd = 0.02; gLookup = 0.0; gMenuGone = 0.6; DMMemRelaunchBegin(APP, 100); RunTo(15);
        CHECK(gTriggers == 1 && !gFullScreenOpens && !gAborts && gStages.count == 1, "Relaunch with a menu still up%s: opened %d times", slow ? ", a slow app" : "", gTriggers + gFullScreenOpens);
    }
    // 14. Stage Manager, the app's only window on an extended display: the process ends 0.45 to 0.5 s after the quit, that window goes only with the display's
    //     empty desktop, 0.7 to 0.9 s after it. Tapped at any moment the app opens again, once, at the latest one look of the watcher (0.2 s) after both
    {
        double empties[] = { 0.3, 0.74, 0.9, 1.6, 2.7 }; int n = 0, lost = 0, late = 0, waited = 0;
        for (int d = 0; d < 5; d++) for (int e = 0; e < 3; e++) for (double click = 0.0; click < 4.0; click += 0.03 * (quick ? 3 : 1)) @autoreleasepool {
            OtherFresh(0, YES); gEndAfterKill = ends[e]; gHeardAfterEnd = 0.02; gLookup = 0.0;
            double over = 0.3 + ends[e] + 0.02 + 0.18; BOOL wait = empties[d] > over; if (wait) over = empties[d];
            LastOnTV(APP, empties[d]); DMForceQuitBundle(APP);
            After(click, ^{ OtherTap(0); }); RunTo(MAX(click, over) + 2.5); n++;
            if (!OtherOpened(0)) lost++;
            else if (gOpenedAt > MAX(click, over + (wait ? 0.2 : 0)) + 0.001) late++;
            if (click > over + 0.05 && gOpenedAt > click + 0.0001) waited++;
        }
        CHECK(!lost && !late && !waited, "Stage Manager, the TV's last window: %d of %d taps lost, %d opened late, %d wait after it has gone", lost, n, late, waited);
        //  ... that end never comes: the tap is not kept longer than 3 s after the quit
        OtherFresh(0, YES); gEndAfterKill = 0.2; gHeardAfterEnd = 0.02; LastOnTV(APP, -1); DMForceQuitBundle(APP); After(0.6, ^{ OtherTap(0); }); RunTo(12);
        CHECK(gOpenedAt > 2.9 && gOpenedAt < 3.3, "Stage Manager, a TV that never comes to its empty desktop: the tap is done at %.2f s", gOpenedAt);
        //  ... tapped in the TV's own Dock: that icon is tapped again there; not when it has gone, shows another app by then, or is the iPad's
        for (int i = 0; i < 4; i++) {
            OtherFresh(0, YES); gEndAfterKill = 0.2; gHeardAfterEnd = 0.02; LastOnTV(APP, 0.74); DMForceQuitBundle(APP); gTVTaps = 0;
            UIView *window = [@{ @"screen": i == 3 ? [UIScreen mainScreen] : [UIScreen new] } mutableCopy], *icon = [@{ @"b": APP, @"window": window } mutableCopy];
            After(0.3, ^{ DMPrewarmQuitClear(APP); DMSMAddToStage(APP, icon); }); After(0.5, ^{ if (i == 1) [icon removeObjectForKey:@"window"]; if (i == 2) icon[@"b"] = @"local.test.other"; }); RunTo(5);
            CHECK(OtherOpened(0) && gTVTaps == (i == 0), "Stage Manager, tapped in the TV's Dock (%d): opened %d times, %d of them by that icon", i, gTapLaunches + gFullScreenOpens, gTVTaps);
        }
        //  ... another app's window goes there: nothing to do with this one
        OtherFresh(0, YES); gEndAfterKill = 0.2; gHeardAfterEnd = 0.02; LastOnTV(@"local.test.other", 2.0); DMForceQuitBundle(APP); After(0.4, ^{ OtherTap(0); }); RunTo(6);
        CHECK(OtherOpened(0) && gOpenedAt < 0.701, "Stage Manager, another app's last window on the TV: this app's tap waits for it (%.2f s)", gOpenedAt);
        //  ... quit again while its open waits for that window: it stays quit
        OtherFresh(0, YES); gEndAfterKill = 0.02; gHeardAfterEnd = 0.02; LastOnTV(APP, 1.6); DMForceQuitBundle(APP); After(0.3, ^{ OtherTap(0); }); After(0.8, ^{ DMForceQuitBundle(APP); }); RunTo(6);
        CHECK(!gRecordPid && !gTapLaunches && !gFullScreenOpens, "Stage Manager, the TV's last window, quit again while the open waits: opened all the same");
        //  ... Relaunch: opened once, after that window has gone
        OtherFresh(0, YES); gEndAfterKill = 0.02; gHeardAfterEnd = 0.02; LastOnTV(APP, 1.6); DMMemRelaunchBegin(APP, 100); RunTo(8);
        CHECK(gRecordPid == 200 && gFullScreenOpens == 1 && gOpenedAt > 1.599 && gOpenedAt < 1.801, "Relaunch of the TV's last window: opened %d times, at %.2f s", gFullScreenOpens, gOpenedAt);
        //  ... the debug switch: as before, the log's times are lost (quit, tapped at once, its end heard 0.49 s, the TV empty 0.74 s)
        OtherFresh(0, YES); gFlag = "/tmp/msb-notvemptyhold"; gEndAfterKill = 0.17; gHeardAfterEnd = 0.02; LastOnTV(APP, 0.74); DMForceQuitBundle(APP); After(0.05, ^{ OtherTap(0); }); RunTo(5);
        CHECK(!gRecordPid && gOpenedAt < 0.70, "with /tmp/msb-notvemptyhold the log's times still open the app: the stand-in proves nothing");
    }
    printf("test-reopenending: %d checks, %d failed (%d runs, %d opens waited)\n", checks, fails, runs, held);
    return fails ? 1 : 0;
} }
