// test-motionfeel.c -- Mac test of common/MotionFeel.h (1.8.9.7): a spring that ends a gesture starts at the finger's speed, and a display link
// steps to the frame it is shown on. Run by test-motionfeel.sh.
#include <stdio.h>
#include "../common/MotionFeel.h"
static int fails = 0;
static void Near(const char *what, double got, double want) { if (fabs(got - want) < 1e-9 || (isnan(got) && isnan(want))) printf("PASS  %s\n", what); else { fails++; printf("FAIL  %s (got %.9g, want %.9g)\n", what, got, want); } }
int main(void) {
#if !MSBD_FEEL_FB02_SHIPPED
    double l = 0;
    Near("held: no start speed", MSBDSpringVelocity(800, 100), 0);
    Near("held: the first step is 1/60 s", MSBDLinkStep(10.0, 10.0 + 1.0 / 120.0, &l), 1.0 / 60.0);
    Near("held: the next steps by the timestamp", MSBDLinkStep(10.0 + 1.0 / 120.0, 10.0 + 2.0 / 120.0, &l), 1.0 / 120.0);
    Near("held: 60-120 Hz", kMSBDLinkMinHz, 60.0);
    return fails ? 1 : 0;
#else
    // the spring's start speed (UIKit: distances per second)
    Near("400 pt/s towards a place 100 pt away -> 4 distances/s", MSBDSpringVelocity(400, 100), 4.0);
    Near("the same to the left (both negative) -> 4", MSBDSpringVelocity(-400, -100), 4.0);
    Near("moving away from the place (finger right, place left) -> -4: goes on a little, then back", MSBDSpringVelocity(400, -100), -4.0);
    Near("a fast flick 10 pt from its place (3000 pt/s) -> capped at 12, never flung", MSBDSpringVelocity(3000, 10), 12.0);
    Near("... and away from it -> capped at -12", MSBDSpringVelocity(-3000, 10), -12.0);
    Near("at the limit: 1200 pt/s over 100 pt -> exactly 12", MSBDSpringVelocity(1200, 100), 12.0);
    Near("no way left (0.4 pt) -> 0 (no division by almost nothing)", MSBDSpringVelocity(800, 0.4), 0.0);
    Near("exactly 0.5 pt left -> 1000 pt/s over it is capped", MSBDSpringVelocity(1000, 0.5), 12.0);
    Near("zero way -> 0", MSBDSpringVelocity(800, 0), 0.0);
    Near("a finger at rest -> 0 (as before)", MSBDSpringVelocity(0, 120), 0.0);
    Near("a non-number speed -> 0", MSBDSpringVelocity(NAN, 100), 0.0);
    Near("an infinite speed -> 0", MSBDSpringVelocity(INFINITY, 100), 0.0);
    Near("a non-number way -> 0", MSBDSpringVelocity(300, NAN), 0.0);
    // two directions: the speed along the way
    Near("along the way: (300, 400) pt/s towards (30, 40) -> 500 / 50 = 10", MSBDSpringVelocityAlong(300, 400, 30, 40), 10.0);
    Near("across the way only -> 0", MSBDSpringVelocityAlong(400, 0, 0, 50), 0.0);
    Near("against the way -> negative", MSBDSpringVelocityAlong(0, -100, 0, 50), -2.0);
    Near("a snap of 0.3 pt -> 0", MSBDSpringVelocityAlong(900, 900, 0.2, 0.2), 0.0);
    Near("a long fast drag into a near place -> capped at 12", MSBDSpringVelocityAlong(5000, 0, 8, 0), 12.0);
    Near("non-number speed -> 0", MSBDSpringVelocityAlong(NAN, 0, 10, 0), 0.0);
    // the display link's step
    double last = 0;
    Near("120 Hz, first tick: one frame (8.33 ms), not 16.7", MSBDLinkStep(100.0, 100.0 + 1.0 / 120.0, &last), 1.0 / 120.0);
    Near("  ... and it remembers the frame it is shown on", last, 100.0 + 1.0 / 120.0);
    Near("120 Hz, next tick: frame to frame", MSBDLinkStep(100.0 + 1.0 / 120.0, 100.0 + 2.0 / 120.0, &last), 1.0 / 120.0);
    Near("a frame dropped: two frames", MSBDLinkStep(100.0 + 3.0 / 120.0, 100.0 + 4.0 / 120.0, &last), 2.0 / 120.0);
    Near("a hitch of half a second: at most 1/20 s (no jump)", MSBDLinkStep(101.0, 101.0 + 1.0 / 120.0, &last), 1.0 / 20.0);
    last = 0;
    Near("60 Hz, first tick: 16.7 ms", MSBDLinkStep(5.0, 5.0 + 1.0 / 60.0, &last), 1.0 / 60.0);
    last = 0;
    Near("no target time (0 or before the timestamp): 1/60 s on the first tick", MSBDLinkStep(5.0, 0.0, &last), 1.0 / 60.0);
    Near("  ... then by the timestamp", last, 5.0);
    last = 7.0;
    Near("the same target again (no time passed) -> at least 1/240 s", MSBDLinkStep(6.99, 7.0, &last), 1.0 / 240.0);
    last = 7.0;
    Near("a target time earlier than the last (clock oddity) -> 1/240 s, never negative", MSBDLinkStep(6.0, 6.5, &last), 1.0 / 240.0);
    Near("80-120 Hz while it runs", kMSBDLinkMinHz, 80.0);
    return fails ? 1 : 0;
#endif
}
