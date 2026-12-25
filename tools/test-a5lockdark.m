// test-a5lockdark.m: when the windows Aerial 5 minimized with the screen are brought back (statusbar/MSBDLegacyEngines.x DMAerial5WatchLock, cut out
// by tools/test-a5lockdark.sh), with stand-ins for the clock, the screen, the lock and the Cover Sheet. One look = one call of the function.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <stdio.h>
typedef NSObject UIView;
static double gNow = 100.0;
#define CACurrentMediaTime() gNow
static BOOL gDMScreenOff = NO, gLocked = NO, gCover = NO;
static CFTimeInterval gDMScreenOffAt = 0;
static const void *kA5MinStateKey = &kA5MinStateKey, *kA5MinSinceKey = &kA5MinSinceKey;
static NSArray *DMAerialStagesAll(void) { return @[]; }
static id DMStageValue(id s, NSArray *n) { return nil; }
static void DMA5CatchBehindHide(id s) { }
static id DMSBManager(const char *n) { return nil; }
static BOOL DMLockUp(id m) { return gLocked; }
static BOOL DMCoverSheetShown(void) { return gCover; }
static void DMLog(NSString *s) { }
static int gBack = 0; static double gSince = 0;
static void DMAerial5RestoreAfterLock(CFTimeInterval since) { gBack++; gSince = since; }
#include WATCH_INC
static int fails = 0;
static void row(const char *what, int backs, double since) {
    BOOL ok = gBack == backs && (!backs || gSince == since);
    printf("%s  %s: brought back %d times, for the dark at %.1f (wanted %d, %.1f)\n", ok ? "PASS" : "FAIL", what, gBack, gSince, backs, since);
    if (!ok) fails = 1;
    gBack = 0; gSince = 0;
}
static void look(double at) { gNow = at; DMAerial5WatchLock(); }
static void off(double at) { gNow = at; gDMScreenOff = YES; gDMScreenOffAt = at; }
static void on(double at) { gNow = at; gDMScreenOff = NO; }
int main(void) { @autoreleasepool {
    off(90.0); on(95.0);
    look(100.0); look(101.0);
    row("a dark from before the first look of all", 0, 0);
    off(101.3); on(101.8); look(101.8);
    row("dark for half a second, no look in it", 1, 101.3);
    look(102.0); look(103.0); look(104.0);
    row("the looks after it", 0, 0);
    off(110.0); look(110.2); on(130.0); look(130.0); look(130.25);
    row("a long dark with a look in it", 1, 110.0);
    off(140.0); on(140.4); gCover = YES; look(140.4); look(141.0);
    row("the Cover Sheet still there", 0, 0);
    gCover = NO; look(142.0); look(143.0);
    row("the Cover Sheet gone", 1, 140.0);
    off(150.0); on(150.2); off(150.4); on(150.6); look(150.6); look(151.0);
    row("dark twice in a row", 1, 150.4);
    off(160.0); gLocked = YES; on(160.5); look(160.5); look(161.0);
    row("a reported lock, no code entered yet", 0, 0);
    gLocked = NO; look(165.0); look(166.0); look(167.0);
    row("its reported unlock (the lock was first seen at 160.5)", 1, 160.5);
    printf(fails ? "test-a5lockdark rows: FAILED\n" : "test-a5lockdark rows: all pass\n");
    return fails;
} }
