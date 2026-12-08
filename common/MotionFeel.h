// MotionFeel.h -- 1.8.9.7: a spring that ends a drag or a swipe starts at the speed the finger let go with, and a display link steps to the frame
// it will be shown on (plain C, Mac-tested by tools/test-motionfeel.sh; used by common/ReduceMotion.h and dock/Dock.x).
// Before: every spring that finished a gesture started at rest (UIKit's initialSpringVelocity 0), so a window let go mid-flick, a Notification
// Center card or banner let go, a Mac Switcher thumbnail let go, stopped dead at the finger's lift and then sped up again. A Mac (and iPadOS's own
// gestures) carry the release speed into the settling motion. Now the speed along the way still to go, over that way, is the spring's start
// (what UIKit's spring takes: distances per second), clamped so that a few points left at a high speed do not fling the view past its place; with
// Reduce Motion on there is no spring at all (ReduceMotion.h). The Dock's magnification link stepped by the last frame's time (16.7 ms on its first
// frame on a 120 Hz iPad) and let ProMotion drop to 60 Hz mid-move: now it steps to the frame it will be shown on and asks for 80 to 120 Hz while
// it runs; at rest it does not run, as before.
#pragma once
#include <math.h>

// Hold switch: 1 = the above; 0 = as in 1.8.9.6 (every spring starts at rest, the Dock's link as it was).
#ifndef MSBD_FEEL_FB02_SHIPPED
#define MSBD_FEEL_FB02_SHIPPED 1
#endif

#define kMSBDSpringVelocityMax 12.0    // (distances per second: at most 12 times the way left per second -- a short snap is never flung)
#define kMSBDSpringVelocityMinWay 0.5  // (points: less way left than this, no start speed -- a division by almost nothing)

// The spring's start speed for a move of `remaining` points (signed: target minus where the view is now) while the finger moved at `ptsPerSec`
// along the same axis (signed the same way). Positive: towards the target; negative: the finger was moving away (the view goes on a little,
// then comes back). 0 with the switch held, for a non-number, or for almost no way left.
static inline double MSBDSpringVelocity(double ptsPerSec, double remaining) {
#if MSBD_FEEL_FB02_SHIPPED
    if (!isfinite(ptsPerSec) || !isfinite(remaining) || fabs(remaining) < kMSBDSpringVelocityMinWay) return 0.0;
    double v = ptsPerSec / remaining;
    return v > kMSBDSpringVelocityMax ? kMSBDSpringVelocityMax : v < -kMSBDSpringVelocityMax ? -kMSBDSpringVelocityMax : v;
#else
    (void)ptsPerSec; (void)remaining;
    return 0.0;
#endif
}
// The same for a move in two directions (a window to its snapped place): the finger's speed along the way (dx, dy) still to go.
static inline double MSBDSpringVelocityAlong(double vx, double vy, double dx, double dy) {
    double way = hypot(dx, dy);
    if (!isfinite(way) || way < kMSBDSpringVelocityMinWay) return 0.0;
    return MSBDSpringVelocity((vx * dx + vy * dy) / way, way);
}

// A display link's step in seconds, given its `timestamp` (the frame just shown) and `targetTimestamp` (the frame this tick's work will be
// shown on), and *last (the previous tick's time; 0 before the first). The first tick steps one frame (target - timestamp: 8.3 ms at 120 Hz,
// 16.7 ms at 60 Hz) instead of a fixed 1/60 s; every tick steps to the frame it will be shown on. Clamped to 1/240 .. 1/20 s (a hitch must
// not make a move jump). With the switch held: the timestamp and 1/60 s, as before.
static inline double MSBDLinkStep(double timestamp, double targetTimestamp, double *last) {
#if MSBD_FEEL_FB02_SHIPPED
    double now = targetTimestamp > timestamp ? targetTimestamp : timestamp;
    double dt = *last > 0.0 ? now - *last : (targetTimestamp > timestamp ? targetTimestamp - timestamp : 1.0 / 60.0);
#else
    double now = timestamp;
    double dt = *last > 0.0 ? now - *last : 1.0 / 60.0;
    (void)targetTimestamp;
#endif
    *last = now;
    if (!(dt >= 1.0 / 240.0)) dt = 1.0 / 240.0;
    if (dt > 1.0 / 20.0) dt = 1.0 / 20.0;
    return dt;
}
// The frame rates a running link asks for: 80-120 Hz (ProMotion stays high while something moves; a 60 Hz screen runs at its 60), or with the
// switch held 60-120 Hz as before.
#if MSBD_FEEL_FB02_SHIPPED
#define kMSBDLinkMinHz 80.0
#else
#define kMSBDLinkMinHz 60.0
#endif
