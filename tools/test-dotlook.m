// test-dotlook.m: the timer's look at the Dock's dots (dock/RunningIndicator.m RIPlanNext, RIResyncDock's record and RILook, cut out by
// tools/test-dotlook.sh) on a virtual clock: how often the Dock's windows and icons are gone through at rest, and how late a change is seen.
#import <Foundation/Foundation.h>
#include <stdio.h>
#include <math.h>
#include "../common/IdlePulse.h"
#include "../dock/RunningDotRule.h"
static double gNow = 1000;
static double CACurrentMediaTime(void) { return gNow; }
static int gPlaced = 0, gReads = 0; static double gNext = 0;
static BOOL gWanted = YES; static NSSet *gRunning;
static BOOL RIWanted(void) { return gWanted; }
static NSSet *RIRunningForStep(BOOL fresh) { gReads++; return [gRunning copy]; }
static CFTimeInterval gRIChangedAt = 0; static uint64_t gRISig = 0; static int gRISigHave = 0;
static NSSet *gRIDrawnFor = nil; static CFTimeInterval gRIPlacedAt = 0.0;
static void RIPlanNext(void) { gNext = gNow + MSBDIdleInterval(gNow - gRIChangedAt, 0.75, kMSBDRunningDotIdleInterval, MSBD_IDLE_SETTLE); }
static void RIResyncDock(void) {   // (the pass itself: a stand-in that counts; what it keeps is the source's own line)
    gPlaced++;
    NSSet *running = RIWanted() ? RIRunningForStep(YES) : nil;
    RECORD
    uint64_t sig = MSBD_IDLE_SEED; for (NSString *b in [running.allObjects sortedArrayUsingSelector:@selector(compare:)]) sig = MSBDIdleMix(sig, b.hash);
    MSBDIdleObserve(&gRISig, &gRISigHave, sig, &gRIChangedAt, gNow);
    RIPlanNext();
}
#include LOOK_INC
static void run(double secs) { double end = gNow + secs; while (gNow < end - 1e-9) { gNow += 0.05; if (gNow >= gNext - 1e-9) RILook(); } }
static int bad = 0;
static void row(int ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) bad = 1; }
int main(void) {
    @autoreleasepool {
        gRunning = [NSSet setWithObjects:@"a", @"b", nil]; gRIChangedAt = gNow; RIResyncDock();
        run(5); row(gPlaced >= 6, [NSString stringWithFormat:@"within 5 s of a change the dots are placed at every look, as before (%d)", gPlaced]);
        run(10); int n = gPlaced, r = gReads; run(60);
        row(gPlaced - n <= 10, [NSString stringWithFormat:@"a minute at rest: the Dock is gone through %d times (at most 10; 80 before 1.9.5.2)", gPlaced - n]);
        row(gReads - r >= 29, [NSString stringWithFormat:@"  ... the running apps are still read at each look (%d)", gReads - r]);
        double t = gNow; n = gPlaced; gRunning = [NSSet setWithObjects:@"a", nil]; while (gPlaced == n && gNow < t + 10) run(0.05);
        row(gNow - t <= 2.05, [NSString stringWithFormat:@"an app that ends without an event: its dot goes with the next look (%.2f s)", gNow - t]);
        run(12); n = gPlaced; gWanted = NO; t = gNow; while (gPlaced == n && gNow < t + 10) run(0.05);
        row(gNow - t <= 2.05, @"the switch off: the same");
        run(12); n = gPlaced; run(6.1); row(gPlaced - n >= 1, @"at the latest every 6 s the whole pass, also with the switch off");
        return bad;
    }
}
