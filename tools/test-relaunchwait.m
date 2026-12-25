// test-relaunchwait.m: Relaunch (the Memory menu's row, Optimize Performance's page) is a whole quit, then an open: its real functions
// (statusbar/MSBDSystemUtilities.m), cut out by test-relaunchwait.sh, on a clock of the test's own.
#import <Foundation/Foundation.h>
#include <math.h>
static double gNow;
static NSMutableArray<NSArray *> *gQueue; static long gOrder;
static void SimAfter(double s, void (^b)(void)) { [gQueue addObject:@[@(gNow + s), @(gOrder++), [b copy]]]; }
#define CACurrentMediaTime() gNow
#undef dispatch_after
#undef dispatch_get_main_queue
#define dispatch_get_main_queue() 0
#define dispatch_time(base, ns) ((double)(ns))
#define dispatch_after(ns, q, b) SimAfter((ns) / (double)NSEC_PER_SEC, b)
#define DMLog(...) ((void)(__VA_ARGS__))
#include "../common/QuitPurge.h"
@class SBApplication;
static NSMutableDictionary<NSString *, NSNumber *> *gMemPendingRelaunch;
static int gPid, gOpened; static double gOpenedAt; static BOOL gWindow;
static BOOL gNoCallback;                     // (SpringBoard never says that the app ended)
static double gEnds;                         // how long the app needs to end after its quit (< 0: the quit is refused)
static int DMAppPid(NSString *b) { (void)b; return gPid; }
static NSArray *DMAerialStagesAll(void) { return gWindow ? @[@1] : @[]; }
static NSString *DMStageBundle(id s) { (void)s; return @"a"; }
static void DMOpenApp(NSString *b) { (void)b; gOpened++; gOpenedAt = gNow; gPid = 200 + gOpened; }
static void DMMemMonTriggerSample(BOOL b) { (void)b; }
static void DMCrashNoteUserQuit(NSString *b, int p) { (void)b; (void)p; }
static void DMMemMonNoteAppExit(SBApplication *app, NSString *bid, unsigned domain, unsigned long long code, BOOL wasVoluntaryQuit);
static void Exit(void) { if (!gPid) return; gPid = 0; if (!gNoCallback) DMMemMonNoteAppExit(nil, @"a", 0, 0, NO); }
// (an open while the quit still ends is kept, and run in Relaunch's place: QuitPurge.h MSBDOpenWaitsForEnd; whose rows are tools/test-reopenending.sh's)
#define MSBD_INTERNAL static __attribute__((unused))
enum { DMEngineNone, DMEngineMilkyWay };
static int DMActiveEngine(void) { return DMEngineNone; }
static BOOL DMTestFlag(const char *p) { (void)p; return NO; }
static void DMPrewarmQuitClear(NSString *b) { (void)b; }
static int gEnding; static double gEndingAt;
static int DMAppEndingPid(NSString *b) { (void)b; return gEnding && gNow - gEndingAt < kMSBDEndGiveUpS ? gEnding : 0; }
static BOOL DMAppIsEnding(NSString *b) { return MSBDOpenWaitsForEnd(gEnding, gNow - gEndingAt, DMAppPid(b)); }
static void DMAppEndOver(NSString *b, int pid) { (void)b; if (gEnding == pid) gEnding = 0; }
static void MSBDMemoryForgetHeldOpen(NSString *bid);
static BOOL MSBDWin_DMAppQuitRecently(NSString *b) { (void)b; return YES; }
static BOOL MSBDStage_DMSMTVEmptyAwaited(NSString *b) { (void)b; return NO; }   // (no window on another display here: test-reopenending's rows)
static double gPutOff;                       // (a quit put off, by an open menu say: it goes ahead this long after it was asked for)
// (as MSBDForceQuit.x: a refused quit notes nothing; one that goes ahead asks MSBDMemoryForgetHeldOpen, twice when another process was ending or none)
static void DMForceQuitBundle(NSString *b) {
    if (gPutOff > 0) { double s = gPutOff; gPutOff = 0; SimAfter(s, ^{ DMForceQuitBundle(b); }); return; }
    if (gEnds < 0) return;
    int was = gPid;
    if (was && DMAppEndingPid(b) != was) MSBDMemoryForgetHeldOpen(b);
    if (was) { gEnding = was; gEndingAt = gNow; }
    MSBDMemoryForgetHeldOpen(b);
    if (was) SimAfter(gEnds, ^{ if (gPid == was) Exit(); });
}
@interface UIView : NSObject
@end
@implementation UIView
@end
#include "relaunch.inc"
static int fails;
static void check(const char *what, BOOL ok) { if (!ok) fails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what); }
static void run(double until, void (^script)(void)) {
    gQueue = [NSMutableArray array]; gNow = 1000; gPid = 100; gOpened = 0; gOpenedAt = 0; gWindow = NO; gNoCallback = NO; gMemPendingRelaunch = nil; gMemRelaunchWaiting = nil; gMemOpenHeld = nil; gEnding = 0; gPutOff = 0;
    script();
    for (double t = 0.5; t < until; t += 0.5) SimAfter(t, ^{ DMMemRelaunchTick(); });
    while (gQueue.count) {
        NSArray *next = nil;
        for (NSArray *e in gQueue) if (!next || [e[0] doubleValue] < [next[0] doubleValue] || ([e[0] doubleValue] == [next[0] doubleValue] && [e[1] longValue] < [next[1] longValue])) next = e;
        if ([next[0] doubleValue] > 1000 + until) break;
        [gQueue removeObjectIdenticalTo:next]; gNow = [next[0] doubleValue];
        ((void (^)(void))next[2])();
    }
}
#define NEAR(a, b) (fabs((a) - (b)) < 0.01)
int main(void) { @autoreleasepool {
    run(30, ^{ gEnds = 0.1; DMMemRelaunchBegin(@"a", 100); });
    check("an app that ends at once: opened again once, right after", gOpened == 1 && NEAR(gOpenedAt, 1000.28));
    run(30, ^{ gEnds = 4; DMMemRelaunchBegin(@"a", 100); });
    check("an app that needs 4 s to end: opened again once, right after", gOpened == 1 && NEAR(gOpenedAt, 1004.18));
    run(30, ^{ gEnds = 5; gNoCallback = YES; DMMemRelaunchBegin(@"a", 100); });
    check("  ... SpringBoard does not say that it ended: seen within a second", gOpened == 1 && gOpenedAt > 1005 && gOpenedAt <= 1006.3);
    run(30, ^{ gEnds = 4; gWindow = YES; SimAfter(6, ^{ gWindow = NO; }); DMMemRelaunchBegin(@"a", 100); });
    check("  ... its window goes 2 s later: opened after that", gOpened == 1 && gOpenedAt >= 1006 && gOpenedAt <= 1006.6);
    run(60, ^{ gEnds = -1; SimAfter(30, ^{ Exit(); }); DMMemRelaunchBegin(@"a", 100); });
    check("a quit that is refused, and the user quits the app half a minute later: not opened behind their back", gOpened == 0);
    run(60, ^{ gEnds = 20; DMMemRelaunchBegin(@"a", 100); });
    check("an app that needs 20 s: given up after 10, as with a window that never goes", gOpened == 0 && !gMemPendingRelaunch.count);
    run(30, ^{ gPid = 0; DMMemRelaunchBegin(@"a", 0); });
    check("an app that was not running: opened after 2.2 s", gOpened == 1 && NEAR(gOpenedAt, 1002.2));
    run(30, ^{ gEnds = 4; DMMemRelaunchBegin(@"a", 100); SimAfter(1.5, ^{ DMMemRelaunchBegin(@"a", 100); }); });
    check("asked twice while it ends: opened once", gOpened == 1 && NEAR(gOpenedAt, 1004.18));
    run(30, ^{ gEnds = 5; DMMemRelaunchBegin(@"a", 100); SimAfter(3, ^{ if (!MSBDMemoryHoldOpen(@"a", ^{ DMOpenApp(@"a"); })) DMOpenApp(@"a"); }); });
    check("the user taps it after 3 s, while it still ends: opened once, when it has ended", gOpened == 1 && NEAR(gOpenedAt, 1005.18));
    run(30, ^{ gEnds = 1; gNoCallback = YES; SimAfter(2, ^{ gPid = 150; gNoCallback = NO; }); SimAfter(7, ^{ Exit(); }); DMMemRelaunchBegin(@"a", 100); });
    check("the user opens it again after 2 s and quits it 5 s later: it stays quit", gOpened == 0);
    // Relaunch, and the user quits the app while it still ends: the later wish counts
    run(30, ^{ gEnds = 6; DMMemRelaunchBegin(@"a", 100); SimAfter(3, ^{ DMForceQuitBundle(@"a"); }); });
    check("the user quits it 3 s after Relaunch, while it still ends: it stays quit", gOpened == 0 && !gMemPendingRelaunch.count);
    run(30, ^{ gEnds = 1.5; DMMemRelaunchBegin(@"a", 100); SimAfter(1, ^{ DMForceQuitBundle(@"a"); }); });
    check("  ... 1 s after it: the same", gOpened == 0 && !gMemPendingRelaunch.count);
    run(30, ^{ gEnds = 6; DMMemRelaunchBegin(@"a", 100); SimAfter(2, ^{ DMForceQuitBundle(@"a"); }); SimAfter(4, ^{ DMMemRelaunchBegin(@"a", 100); }); });
    check("  ... and Relaunch once more after that: opened once", gOpened == 1 && NEAR(gOpenedAt, 1006.18) && !gMemPendingRelaunch.count);
    run(30, ^{ gEnds = 3; gPutOff = 1.5; DMMemRelaunchBegin(@"a", 100); });
    check("Relaunch's own quit put off for 1.5 s is no quit by the user: opened again", gOpened == 1 && NEAR(gOpenedAt, 1004.68) && !gMemPendingRelaunch.count);
    run(30, ^{ gEnds = -1; SimAfter(5, ^{ Exit(); }); DMMemRelaunchBegin(@"a", 100); });
    check("a quit that is refused, and the app ends for another reason 5 s later: not opened", gOpened == 0 && !gMemPendingRelaunch.count);
    printf("%s\n", fails ? "RESULT: FAIL" : "RESULT: PASS");
    return fails ? 1 : 0;
} }
