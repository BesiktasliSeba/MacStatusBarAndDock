// test-barshown.m -- the bar asked for over a full-screen game while Automatically Hide holds it above the edge (652), for test-barshown.sh: the real
// DMBarRevealShow and the tick's own decision to hide (statusbar/MSBDBarAutoHide.x).
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
static int fails; static void Check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) fails++; }
static NSString *gBarRevealApp; static int gBarRevealBy; static CFTimeInterval gBarRevealAt, gBarRevealLastUse, gBarRevealLeftAt, gSBRevealedAt = -100; static BOOL gBarRevealTouchedBelow, gSBHidden; static id gOverlay;
enum { kMSBDRevealByTouch = 1 };
#define DM_FEATURE_MARK(x) ((void)0)
static void DMLog(NSString *s) {} static int gTold; static void DMBarOverHidingApply(void) { gTold++; } static BOOL DMMenuOpenOnTV(void) { return NO; } static BOOL DMAutoHidePressHolds(void) { return NO; }
static void DMStatusBarSetHidden(BOOL h, NSString *w) { gSBHidden = h; if (!h) gSBRevealedAt = CACurrentMediaTime(); }
#include "bs-real.inc"
static void Tick(BOOL pointerAtBar, CFTimeInterval now) { CFTimeInterval leftAt = now - 10; (void)leftAt;
#include "bs-tick.inc"
}
int main(void) { @autoreleasepool {
    gSBHidden = YES; DMBarRevealShow(@"game", kMSBDRevealByTouch, @"a swipe"); Check(!gSBHidden && gTold == 1, @"a finger's swipe down over a full-screen game: the bar comes into sight and takes touches");
    CFTimeInterval now = CACurrentMediaTime(); Tick(NO, now + 5); Check(!gSBHidden, @"  ... and stays while it is asked for, though no pointer is at it");
    gBarRevealApp = nil; Tick(NO, now + 6); Check(gSBHidden, @"  ... and goes once it is over, as it always hides");
    gSBHidden = NO; gSBRevealedAt = now; Tick(YES, now + 9); Check(!gSBHidden, @"with the pointer at the bar it stays, as before"); Tick(NO, now + 9); Check(gSBHidden, @"  ... and goes when the pointer has left it, as before");
    printf(fails ? "test-barshown: %d FAILED\n" : "test-barshown: all rows pass\n", fails); return fails ? 1 : 0;
} }
