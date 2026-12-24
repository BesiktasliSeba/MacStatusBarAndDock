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
static int DMAppPid(NSString *b) { return gRecordPid; }
static BOOL DMTestFlag(const char *f) { return (gNoHold && !strcmp(f, "/tmp/msb-noopenhold")) || (gNoLaunchWait && !strcmp(f, "/tmp/msb-nolaunchwait")); }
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
static void SpringBoardsTap(NSString *b) { gOpenedAt = T; if (gRecordPid) return; gTapLaunches++; Launch(); }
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
static void DMOpenApp(NSString *b);
static void MSBDOpenApp(NSString *b) { DMOpenApp(b); }
static void DMPrewarmQuitClear(NSString *b);
static NSMutableDictionary<NSString *, NSNumber *> *gWindowLaunchUntil;
static BOOL DMWindowedLaunchEligible(NSString *b) { NSNumber *u = gWindowLaunchUntil[b]; return !(u && T < u.doubleValue) && gEngine != DMEngineNone; }
static NSMutableDictionary<NSString *, NSNumber *> *gMemPendingRelaunch;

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
static void DMOpenApp(NSString *b) { DMPrewarmQuitClear(b); if (DMWindowedLaunch(b)) return; gFullScreenOpens++; gOpenedAt = T; Launch(); }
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
static void DMForceQuitBundle(NSString *b) {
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
    gFullScreenOpens = gTriggers = gAborts = gOtherLaunches = gTapLaunches = 0; gOpenedAt = -1; gEngine = DMEngineAerial; gNoHold = gNoLaunchWait = NO; gScene = [Scene of:100];
    if (windowed) [gStages addObject:[@{ @"b": APP } mutableCopy]];
    [gAppQuitAt removeAllObjects]; [gQuitInstancePid removeAllObjects]; [gWindowLaunchUntil removeAllObjects]; [gMemPendingRelaunch removeAllObjects]; [gMemRelaunchWaiting removeAllObjects];
#ifdef HAVE_HOLD
    [gAppEnding removeAllObjects]; [gMemOpenHeld removeAllObjects];
#endif
    After(0.013, ^{ Tick(); });
}
static void IconTap(void) {   // (a tap on the icon with the engine's own switch on: what our hook decides, then the engine's own handling)
    DMPrewarmQuitClear(APP);
    if (DMStageForBundle(APP) && DMSurfaceWindowForApp(APP)) return;
#ifdef HAVE_HOLD
    if (DMAerialHoldsTap(APP)) return;
#endif
    [AerialCore triggerAerialForBundle:APP withFrame:CGRectZero];
}

// (the other engines: a tap on the icon as each has it. 0: Stage Manager, 1: no window engine, 2: Zetsu, 3: Zetsu, opened from our Dock or Finder)
static const char *kWays[] = { "Stage Manager", "no engine", "Zetsu, a tap", "Zetsu, a launch" };
static void OtherTap(int way) {
    if (way == 0) { DMPrewarmQuitClear(APP); if (!DMSMAddToStage(APP, nil)) DMOpenApp(APP); }
    else if (way == 3) DMOpenApp(APP);
    else if (!DMWindowedLaunch(APP)) { DMPrewarmQuitClear(APP); ActivateFromIcon(APP, @1); }
}
static void OtherFresh(int way, BOOL windowed) { Fresh(windowed && way >= 2); gEngine = way >= 2 ? DMEngineZetsu : DMEngineNone; gWindowed = windowed; }
static BOOL OtherOpened(int way) {   // (opened once, by the new process, on the engine's own way)
    if (gRecordPid != 200 || gTriggers || gTapLaunches + gOtherLaunches + gFullScreenOpens != 1) return NO;
    return way == 0 ? gTapLaunches == 1 : way == 1 ? YES : gOtherLaunches == 1 && gStages.count == 1 && gStages[0][@"new"];
}

int main(int argc, char **argv) { @autoreleasepool {
    BOOL quick = argc > 1;   // (the made-to-fail copies: every sixth moment)
    // 1. The log's own times: quit in full screen, the Dock clicked 3 ms before the process ended and 23 ms before SpringBoard heard of it
    for (int way = 0; way < 2; way++) {
        Fresh(NO); gEndAfterKill = 0.893; gHeardAfterEnd = 0.020; gLookup = 0.0;
        DMForceQuitBundle(APP);
        After(1.330, ^{ if (way) IconTap(); else DMOpenApp(APP); });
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
    for (int n = 2; n <= 3; n++) for (int way = 0; way < 2; way++) {
        Fresh(NO); gEndAfterKill = 0.893; gHeardAfterEnd = 0.02; gLookup = 0.0; DMForceQuitBundle(APP);
        for (int i = 0; i < n; i++) After(0.9 + 0.15 * i, ^{ if (way) IconTap(); else DMOpenApp(APP); });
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
    for (int way = 0; way < 4; way++) for (int kind = 0; kind < 3; kind++) {   // kind 0: quit in full screen, 1: quit in its window, 2: the App Switcher's swipe up
        int n = 0, lost = 0, late = 0, waited = 0;
        for (int e = 0; e < 5; e++) for (int h = 0; h < 3; h++) for (int l = 0; l < (way >= 2 ? 4 : 1); l++)
        for (double click = kind == 2 ? 0.02 : 0.0; click < 6.0; click += (click < 0.6 ? 0.03 : 0.047) * (quick ? 4 : 1)) @autoreleasepool {
            OtherFresh(way, kind > 0); gEndAfterKill = ends[e]; gHeardAfterEnd = hears[h]; gLookup = kind == 2 && l == 3 ? 0.36 : looks[l];   // (0.36: a window that still stands, slow to go)
            double heard = (kind == 0 ? 0.44 : kind == 1 ? 0.3 : 0.0) + ends[e] + hears[h], over = heard + 0.18;
            if (way >= 2 && kind == 2) over = MAX(over, heard + gLookup) + 0.2;   // (its window goes with the process: seen gone by the watcher's tick)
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
    for (int way = 0; way < 4; way++) {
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
    printf("test-reopenending: %d checks, %d failed (%d runs, %d opens waited)\n", checks, fails, runs, held);
    return fails ? 1 : 0;
} }
