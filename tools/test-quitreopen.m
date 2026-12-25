// test-quitreopen.m -- an app quit and opened again just after stays open, and its neighbour is never ended (1.9.5), on a clock of its own. The functions
// are the shipped ones, cut out of their sources by test-quitreopen.sh (cut.h); SpringBoard's cards, its transitions and the processes are stand-ins.
//
// Two orders of iPadOS 16.6's log (24 Dec 2026, Stage Manager, the TV's desktop), times from Command-Q:
//  two windows on the TV: the app's process ends 0.515, its Dock icon is tapped 1.090, iPadOS puts it beside its neighbour 1.137, the quit's second
//  switcher removal runs just after, before the new process has started: the new app ends 1.96 and the neighbour 2.10, both as the user's quit.
//  one window on the TV: tapped 0.478 while the process ends (0.480), opened by the kept tap 0.661, the removal of the TV's last window, which waited for
//  the TV's empty desktop, runs 0.747 and takes the new window's stage: the app is gone.
#import <Foundation/Foundation.h>
#include <objc/message.h>
#include <objc/runtime.h>
#include "../common/QuitPurge.h"
#include "../statusbar/SMWindowKey.h"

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
#define dispatch_async(q, b) After(0, b)

// ---- SpringBoard: processes, cards, transitions ----
#define APP @"com.apple.tips"
#define NEIGHBOUR @"local.test.neighbour"
static NSArray<NSString *> *gNeighbours;   // (NEIGHBOUR first; three of them beside the app on the iPad's stage: one removal ended them all, iPadOS 18.5)
#define UIView NSObject
static NSMutableDictionary<NSString *, NSNumber *> *gPid;   // (as SpringBoard has it: none, below 0: starting)
static int gNextPid;
static NSMutableSet<NSString *> *gDead;                     // (apps ended by a removal of their card)
static int DMAppPid(NSString *b) { return b ? gPid[b].intValue : 0; }
static void DMLog(NSString *s) { if (getenv("LOG")) printf("%7.3f %s\n", T, s.UTF8String); }
static BOOL gNoLaunchWait;
static BOOL DMTestFlag(const char *f) { return NO; }
@interface Item : NSObject <NSCopying>
@property (nonatomic, copy) NSString *bundleIdentifier;
@end
@implementation Item
- (BOOL)isEqual:(id)o { return [o isKindOfClass:[Item class]] && [[o bundleIdentifier] isEqual:self.bundleIdentifier]; }
- (NSUInteger)hash { return self.bundleIdentifier.hash; }
- (id)copyWithZone:(NSZone *)z { return self; }
@end
static Item *It(NSString *b) { Item *i = [Item new]; i.bundleIdentifier = b; return i; }
@interface Card : NSObject
@property (nonatomic, strong) NSArray<Item *> *allItems;
@property (nonatomic) BOOL shown;
@end
@implementation Card
@end
static NSMutableArray<Card *> *gCards;
static Card *CardOf(NSString *b) { for (Card *c in gCards) for (Item *i in c.allItems) if ([i.bundleIdentifier isEqual:b]) return c; return nil; }
static Card *AddCard(NSArray<NSString *> *apps, BOOL shown) { Card *c = [Card new]; NSMutableArray *a = [NSMutableArray array]; for (NSString *b in apps) [a addObject:It(b)]; c.allItems = a; c.shown = shown; [gCards insertObject:c atIndex:0]; return c; }
static void Ended(NSString *b);
// (iPadOS's own removal of a card: every app in it ends as the user's quit, one that has not started yet does not start: the log's 49.34 and 49.48)
@interface Switcher : NSObject
@end
@implementation Switcher
- (id)recentAppLayouts { return gCards; }
- (BOOL)deleteAppLayoutForDisplayItem:(Item *)item {
    Card *c = CardOf(item.bundleIdentifier); if (!c) return NO;
    [gCards removeObjectIdenticalTo:c];
    for (Item *i in c.allItems) { [gDead addObject:i.bundleIdentifier]; if (DMAppPid(i.bundleIdentifier) > 0) Ended(i.bundleIdentifier); }
    return YES;
}
@end
static Switcher *gSW;
static id DMSwitcherController(void) { return gSW; }
static id DMSMCoordinator(void) { return gSW; }
static id DMCall(id o, NSString *s) { return [o respondsToSelector:NSSelectorFromString(s)] ? ((id (*)(id, SEL))objc_msgSend)(o, NSSelectorFromString(s)) : nil; }
static BOOL gWindowing;
static BOOL DMSMEngine(void) { return gWindowing; }
static BOOL DMSMStageManagerOnNow(void) { return NO; }
static NSMutableSet<NSString *> *gAppsEndedByQuit, *gAppsEndedInCrash;
#define DM_FEATURE_MARK(x) do {} while (0)
static void BKSTerminateApplicationForReasonAndReportWithDescription(NSString *b, int r, BOOL rep, NSString *d) { int p = DMAppPid(b); if (p > 0) After(0.02, ^{ if (DMAppPid(b) == p) Ended(b); }); }
static int DMQuitOrphanProcessesForBundle(NSString *b) { return 0; }
static void DMPrewarmQuitClear(NSString *b);
static void DMOpenApp(NSString *b);
static void MSBDOpenApp(NSString *b);
static void DMMemMonTriggerSample(BOOL now) {}
typedef enum { DMEngineNone = 0, DMEngineMilkyWay, DMEngineAerial, DMEngineZetsu } DMEngine;
static DMEngine DMActiveEngine(void) { return DMEngineNone; }
static NSArray *DMAerialStagesAll(void) { return @[]; }
static NSString *DMStageBundle(id s) { return nil; }
static NSMutableDictionary<NSString *, NSNumber *> *gMemPendingRelaunch, *gWindowLaunchUntil;
#define MSBD_INTERNAL static __attribute__((unused))
#define MSBD_WINDOW_CORE_SHARED static
#define MSBD_STAGE_MODULE_SHARED static
static BOOL DMSMAfterTVEmptyHolds(NSString *b, dispatch_block_t block);

// ---- the stage model as the TV's and the iPad's last window ask it ----
static NSArray *DMSMRecentStages(void) { return [gCards copy]; }
static NSDictionary *DMSMStageItemsMap(Card *c) { NSMutableDictionary *m = [NSMutableDictionary dictionary]; for (Item *i in c.allItems) m[i] = @1; return m; }
static id DMSMIPadStageShown(void) { for (Card *c in gCards) if (c.shown) return c; return nil; }
static BOOL DMSMTVStageStillShown(id identity, id item) { return CardOf([item bundleIdentifier]).shown; }
static void DMSMSetMinimized(NSString *k, BOOL on) {}
static void DMSnapForgetSMFront(void) {}
static BOOL DMBarFrontSkipped(void) { return NO; }
static BOOL gMSWSMEmptyTaken;
static BOOL DMMSWSMRequestEmpty(id identity, NSString *why) { return YES; }
static NSString *DMSMExpect(const char *a, ...) { return @""; }
static NSString *DMSMSigObj(void) { return @""; }
static BOOL DMSMSigOK(id o, SEL s, NSString *want, const char *name) { return YES; }
static void DMSMAPIFail(NSString *a, NSString *b) {}
static void DMSMRunAction(id action, id vc) {}
static double gEmptyAt; static BOOL gTVWaits; static NSMutableArray *gHeld;   // (the TV's empty desktop: when it is there)
static void DMSMAfterTVEmpty(NSString *what, id identity, id item, void (^block)(BOOL)) {
    gTVWaits = YES; gHeld = [NSMutableArray array];
    After(gEmptyAt, ^{ gTVWaits = NO; block(YES); if (gHeld.count && DMSMTVStageStillShown(identity, item)) return; for (dispatch_block_t b in gHeld) b(); });
}
static BOOL DMSMAfterTVEmptyHolds(NSString *b, dispatch_block_t block) { if (!gTVWaits || ![b isEqual:APP]) return NO; [gHeld addObject:[block copy]]; return YES; }

// ---- a transition that brings an app forward ----
@interface App : NSObject
@property (nonatomic, copy) NSString *bundleIdentifier;
@end
@implementation App
@end
@interface Entity : NSObject
@property (nonatomic, strong) App *application;
@end
@implementation Entity
@end
static BOOL DMSMIsEntity(id e) { return [e isKindOfClass:[Entity class]]; }
@interface Ctx : NSObject
@property (nonatomic, strong) id activatingEntity;
@property (nonatomic) BOOL isBackground;
@end
@implementation Ctx
@end
static double gStartDelay; static BOOL gTwo;   // (the new process starts this long after the open; the neighbour is on the same desktop)
static void Finalize(id ctx);
static void Start(NSString *b) { After(gStartDelay, ^{ if ([gDead containsObject:b] || DMAppPid(b)) return; gPid[b] = @(-1); After(0.05, ^{ if (![gDead containsObject:b] && DMAppPid(b) == -1) gPid[b] = @(++gNextPid); }); }); }
static int gOpens;
static NSMutableArray *Items(NSArray *names) { NSMutableArray *a = [NSMutableArray array]; for (NSString *b in names) [a addObject:It(b)]; return a; }
static void Bring(NSString *b, BOOL named) {   // (SpringBoard's launch: to a process that is ending it is lost, and nothing opens)
    if (DMAppPid(b) > 0) return;
    gOpens++; [gDead removeObject:b];
    Ctx *c = [Ctx new];
    if (named) { Entity *e = [Entity new]; e.application = [App new]; e.application.bundleIdentifier = b; c.activatingEntity = e; }
    Finalize(c);
    Card *old = CardOf(b), *n = gTwo ? CardOf(NEIGHBOUR) : nil;
    if (n) { if (old && old != n) [gCards removeObjectIdenticalTo:old]; NSMutableArray *a = Items(gNeighbours); [a addObject:It(b)]; n.allItems = a; } else if (!old) AddCard(@[b], NO);
    After(gStartDelay + 0.4, ^{ CardOf(b).shown = YES; });
    Start(b);
}
static void AddedToStage(NSString *b) { Bring(b, NO); }          // (our own request: it carries roles; read as one that names no app: the tap itself must end the quit)
static void SpringBoardsLaunch(NSString *b) { Bring(b, NO); }    // (an icon's own launch, likewise)

#define MSBDWin_DMAppQuitRecently(b) YES
static BOOL MSBDStage_DMSMTVEmptyAwaited(NSString *b) { return gTVWaits && [b isEqual:APP]; }
#define DMSMTapAgain(bundle, from) do { if (!DMSMAddToStage(bundle, from)) DMOpenApp(bundle); } while (0)
#include "cut.h"   // (the shipped functions)

static void DMPrewarmQuitClear(NSString *b) { DMQuitOpenedAgain(b); }
static void DMOpenApp(NSString *b) { DMPrewarmQuitClear(b); Bring(b, YES); }
static void MSBDOpenApp(NSString *b) { DMOpenApp(b); }
static void Ended(NSString *b) { gPid[b] = @0; if ([b isEqual:APP]) DMMemEndHeard(b); }
static void o_End(id s, SEL c, id a, id x) {}

// ---- a quit as DMForceQuitBundle has it: the window's close first, the kill 0.45 s on ----
enum { TwoTV, OneTV, OneIPad, TwoIPad };
static const char *kScene[] = { "two windows on the TV", "one window on the TV", "one window on the iPad", "four windows on the iPad" };
static double gEndsAfterKill, gCloseAt = 0.2;   // (its own Close takes the window off a shared desktop then)
static void Tick(void) { DMMemRelaunchTick(); After(0.2, ^{ Tick(); }); }   // (the window watcher)
static void Fresh(int scene) {
    T = 0; Drop(); [gMemRelaunchWaiting removeAllObjects]; After(0.013, ^{ Tick(); }); gNeighbours = scene == TwoIPad ? @[NEIGHBOUR, @"local.test.second", @"local.test.third"] : @[NEIGHBOUR];
    gPid = [@{ APP: @100 } mutableCopy]; for (NSString *b in gNeighbours) gPid[b] = @50; gNextPid = 199; gDead = [NSMutableSet set]; gCards = [NSMutableArray array]; gSW = [Switcher new];
    gTwo = scene == TwoTV || scene == TwoIPad; gWindowing = YES; gTVWaits = NO; gHeld = nil; gOpens = 0; gStartDelay = 0.3; gEmptyAt = 0.3; gCloseAt = 0.2;
    gAppsEndedByQuit = [NSMutableSet set]; gAppsEndedInCrash = [NSMutableSet set];
    [gQuitInstancePid removeAllObjects]; [gAppEnding removeAllObjects]; [gMemOpenHeld removeAllObjects]; [gQuitPurgeUntil removeAllObjects];
    o_DMSwitcherTransitionDidEndPurge = o_End;
#ifdef HAVE_SINCE
    [gQuitReopenedAt removeAllObjects];
#endif
    if (gTwo) AddCard([gNeighbours arrayByAddingObject:APP], YES); else { AddCard(@[NEIGHBOUR], NO); AddCard(@[APP], YES); }
}
static void EndOfTransition(void) { DMSwitcherTransitionDidEndPurge(gSW, @selector(description), nil, nil); }
static void Quit(int scene) {
    DMQuitNoteInstance(APP);
    [gAppsEndedByQuit addObject:APP];
    if (!gQuitPurgeUntil) gQuitPurgeUntil = [NSMutableDictionary dictionary];
    gQuitPurgeUntil[APP] = @(T + 5.0);
    if (scene == TwoTV || scene == TwoIPad) After(gCloseAt, ^{ CardOf(NEIGHBOUR).allItems = Items(gNeighbours); });   // (its own Close: only that window leaves the card)
    else if (scene == OneTV) DMSMTVEmptyFirst(@"tv", It(APP), APP);
    else { void (^takeOut)(BOOL) = IPadTakeOut(It(APP), APP); After(gEmptyAt, ^{ takeOut(YES); }); }
    if (scene == OneTV || scene == OneIPad) After(gEmptyAt * 0.9, ^{ CardOf(APP).shown = NO; });
    After(0.45, ^{ TheKill(APP, YES); });
}
static BOOL NeighbourLives(void) { for (NSString *b in gNeighbours) if (DMAppPid(b) != 50 || !CardOf(b)) return NO; return YES; }   // (every one of them)
static BOOL Open(void) { return DMAppPid(APP) >= 200 && CardOf(APP); }

// ---- the ways an app is opened ----
enum { Added, Icon, Named, Menu, Ways };
static const char *kWay[] = { "a Dock, Home Screen or App Library icon with Stage Manager, the TV's Dock (added to the stage)", "an icon, SpringBoard's own launch (every engine and none)",
    "Spotlight, a link, a notification, iPadOS itself (a transition that names the app)", "Finder, our menus" };
static void OpenBy(int way) { if (way == Added) AddToStage(APP); else if (way == Icon) ActivateFromIcon(APP, @1); else if (way == Named) Bring(APP, YES); else DMOpenApp(APP); }

static int NetTwo(void) {   // (only the second net: nothing ends the quit at the open)
    for (int scene = TwoTV; scene <= TwoIPad; scene += TwoIPad - TwoTV) {
        int hurt = 0, n = 0;
        for (int d = 0; d < 4; d++) for (double tap = 0.68; tap < 1.8; tap += 0.02) @autoreleasepool {
            Fresh(scene); gStartDelay = (double[]){ 0.02, 0.1, 0.3, 0.7 }[d]; Quit(scene);
            After(tap, ^{ Bring(APP, NO); }); After(tap + 0.12, ^{ EndOfTransition(); }); RunTo(6); n++;
            if (!NeighbourLives()) hurt++;
        }
        CHECK(!hurt, "the second net alone, %s: the neighbour is ended in %d of %d", kScene[scene], hurt, n);
    }
    return fails;
}

int main(int argc, char **argv) { @autoreleasepool {
    if (argc > 1 && !strcmp(argv[1], "net2")) { NetTwo(); printf("test-quitreopen (the second net alone): %d checks, %d failed\n", checks, fails); return fails ? 1 : 0; }
    // 1. The log's two orders
    Fresh(TwoTV); Quit(TwoTV); After(1.047, ^{ OpenBy(Added); }); RunTo(6);
    CHECK(NeighbourLives(), "the log's order, two windows on the TV: the neighbour is ended");
    CHECK(Open(), "the log's order, two windows on the TV: the app opened again is ended");
    Fresh(OneTV); gEmptyAt = 0.747; gStartDelay = 0.15; Quit(OneTV); After(0.468, ^{ OpenBy(Added); }); RunTo(6);
    CHECK(Open(), "the log's order, one window on the TV: the app opened again is ended by the removal of the TV's last window");
    // 2. Every way, every scene, every moment (the ways without a kept tap: from the process's end on), and iPadOS slow or quick with the new process
    for (int way = 0; way < Ways; way++) for (int scene = 0; scene < 4; scene++) {
        int n = 0, lost = 0, hurt = 0, twice = 0;
        for (int d = 0; d < 4; d++) for (int e = 0; e < 3; e++) for (double tap = way >= Named ? 0.48 : 0.0; tap < 2.0; tap += 0.02) @autoreleasepool {
            Fresh(scene); gStartDelay = (double[]){ 0.02, 0.1, 0.3, 0.7 }[d]; gEmptyAt = (double[]){ 0.3, 0.75, 1.4 }[e];
            Quit(scene); After(tap, ^{ OpenBy(way); }); After(tap + 0.12, ^{ EndOfTransition(); }); RunTo(8); n++;
            if (!Open()) lost++;
            if (!NeighbourLives()) hurt++;
            if (gOpens != 1) twice++;
        }
        CHECK(!lost && !hurt && !twice, "%s, %s: of %d opens %d ended again, %d ended the neighbour, %d not once", kWay[way], kScene[scene], n, lost, hurt, twice);
    }
    // 3. The App Switcher's card, Command-Tab: once the process has ended the app is in neither list, nothing of a quit app can be picked
    for (int scene = 0; scene < 4; scene++) { Fresh(scene); Quit(scene); RunTo(0.48); CHECK(!CardOf(APP) && !DMAppPid(APP), "%s: its card is still there when its process has ended", kScene[scene]); }
    // 4. What a quit has to do stays: its card goes, a card iPadOS puts back goes too, the app does not come back, the neighbour keeps its own
    for (int scene = 0; scene < 4; scene++) for (int back = 0; back < 4; back++) {   // back: iPadOS puts the card back 0: never, 1: before the second removal, 2: at a transition's end 2 s on, 3: as it wakes the app in the background
        Fresh(scene); Quit(scene);
        if (back == 1) After(0.8, ^{ AddCard(@[APP], NO); });
        if (back == 2) After(2.0, ^{ AddCard(@[APP], NO); EndOfTransition(); });
        if (back == 3) After(0.8, ^{ Ctx *c = [Ctx new]; Entity *e = [Entity new]; e.application = [App new]; e.application.bundleIdentifier = APP; c.activatingEntity = e; c.isBackground = YES; Finalize(c); AddCard(@[APP], NO); });
        RunTo(6);
        CHECK(!CardOf(APP) && !DMAppPid(APP) && NeighbourLives(), "%s, not opened again (%d): a card of the quit app stays, it runs, or its neighbour ended", kScene[scene], back);
    }
    // ... and the neighbours live when the window leaves their desktop only after the kill, or never (a gesture holds the stage, a second window on the TV)
    for (int scene = TwoTV; scene <= TwoIPad; scene += TwoIPad - TwoTV) for (int i = 0; i < 4; i++) {
        double at = (double[]){ 0.4, 0.5, 0.8, 99 }[i]; Fresh(scene); gCloseAt = at; Quit(scene); RunTo(6);
        CHECK(NeighbourLives() && !DMAppPid(APP), "%s, the window leaves its desktop at %.1f s: a neighbour ended, or the app runs", kScene[scene], at);
    }
    // 5. Quit, opened, quit again at once: it stays quit, in every scene
    for (int scene = 0; scene < 4; scene++) for (double again = 1.8; again < 3.0; again += 0.1) {
        Fresh(scene); Quit(scene); After(0.9, ^{ OpenBy(Added); }); After(again, ^{ Quit(scene); }); RunTo(8);
        CHECK(!CardOf(APP) && !DMAppPid(APP) && NeighbourLives(), "%s, opened again and quit again %.1f s on: it is still there, or its neighbour ended", kScene[scene], again);
    }
    // ... and its last window closed later on without a quit (another window of the app runs on elsewhere): that window goes, the open was before
    for (int scene = OneTV; scene <= OneIPad; scene++) {
        Fresh(scene); Quit(scene); After(1.8, ^{ OpenBy(Added); });
        After(4.0, ^{ if (scene == OneTV) DMSMTVEmptyFirst(@"tv", It(APP), APP); else { void (^takeOut)(BOOL) = IPadTakeOut(It(APP), APP); After(gEmptyAt, ^{ takeOut(YES); }); } After(0.1, ^{ CardOf(APP).shown = NO; }); });
        RunTo(3.9); BOOL before = Open(); RunTo(8);
        CHECK(before && !CardOf(APP), "%s, opened again and only closed later: its window stays", kScene[scene]);
    }
    // 6. Force Quit All: a card of two apps that are both quit goes
    Fresh(TwoTV); [gCards removeAllObjects]; AddCard(@[NEIGHBOUR, APP], NO); gPid[APP] = @0; gPid[NEIGHBOUR] = @0; [gAppsEndedByQuit addObjectsFromArray:@[APP, NEIGHBOUR]]; LatePurge(APP);
    CHECK(!gCards.count, "two apps both quit: their card stays");
    NetTwo();
    printf("test-quitreopen: %d checks, %d failed\n", checks, fails);
    return fails ? 1 : 0;
} }
