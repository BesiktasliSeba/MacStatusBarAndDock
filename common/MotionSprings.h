// MotionSprings.h -- the one small table of springs our moves are made of (plain C, Mac-tested by tools/test-motionsprings.sh; used through
// common/ReduceMotion.h MSBAnimateSpring; the external display's desktop, statusbar/Ext15Desktop.m, is the first to use it). MotionFeel.h beside it
// has the speed a spring starts with.
// A spring is written the way Apple writes its own: how long one swing would take (`response`, seconds) and how much of it swings past the end
// (`bounce`: 0 none, 1 for ever). Apple's three, measured on macOS 15.7.7 (Release plan "feel", 1.8.9.6): smooth 0.50 / 0, snappy 0.50 / 0.15, bouncy
// 0.50 / 0.30. Ours are quicker, as a window is answered under a pointer, and stay between those bounces: what arrives or is thrown swings past its place
// once, a little, and comes back; what is only shown (bars, text, alerts) never does. What is under the hand has no spring at all.
#pragma once
#include <math.h>

typedef struct { double response, bounce; } MSBDSpring;

static const MSBDSpring kMSBDSpringArrive = { 0.36, 0.30 };   // it comes into being on its spot: a window opens, an icon joins the Dock, a stack unfolds, a new desktop in a strip
static const MSBDSpring kMSBDSpringPlace  = { 0.38, 0.20 };   // we put it somewhere: Fill, a half, a layout, Zoom, full screen and back, neighbours that make room
static const MSBDSpring kMSBDSpringLetGo  = { 0.36, 0.26 };   // the hand let go of it: it goes on from the hand's speed into its place
static const MSBDSpring kMSBDSpringLand   = { 0.42, 0.22 };   // it comes from far and lands: a window back out of the Dock, Launchpad and its pages, the Mac Switcher's windows
static const MSBDSpring kMSBDSpringCalm   = { 0.32, 0.00 };   // no bounce: a bar at its edge, the way into the Dock, text
#define kMSBDLeaveTime 0.18      // s: what closes speeds up and is gone (a curve, no spring)
#define kMSBDFadeTime  0.14      // s: the picture of what arrives is there well before its spring has ended: only its shape swings, never its opacity

// The same spring for UIKit (+animateWithDuration:usingSpringWithDamping:) and for Core Animation (mass 1): the damping ratio, the time after which it
// counts as at rest (UIKit is given that time and works the swing out from it), stiffness and damping.
static inline double MSBDSpringRatio(MSBDSpring s) { double z = 1.0 - s.bounce; return !(z > 0.05) ? 0.05 : z > 1.0 ? 1.0 : z; }
static inline double MSBDSpringOmega(MSBDSpring s) { return 2.0 * M_PI / (s.response > 0.01 ? s.response : 0.01); }
static inline double MSBDSpringStiffness(MSBDSpring s) { double w = MSBDSpringOmega(s); return w * w; }
static inline double MSBDSpringDamping(MSBDSpring s) { return 2.0 * MSBDSpringRatio(s) * MSBDSpringOmega(s); }
static inline double MSBDSpringSettle(MSBDSpring s) {
    double z = MSBDSpringRatio(s), w = MSBDSpringOmega(s);
    if (z < 1.0) return log(1000.0 * z / sqrt(1.0 - z * z)) / (z * w);   // (UIKit's own rule, measured: it then makes exactly this stiffness and damping)
    return 9.2334 / w;   // (no bounce: (1 + x) e^-x = 0.001)
}
// Where it is t seconds after the start: 0 at the start, 1 at its place, a little more on its way past it. v: the start speed (ways per second).
static inline double MSBDSpringAt(MSBDSpring s, double v, double t) {
    double z = MSBDSpringRatio(s), w = MSBDSpringOmega(s);
    if (!(t > 0.0)) return 0.0;
    if (z >= 1.0) return 1.0 - exp(-w * t) * (1.0 + (w - v) * t);
    double wd = w * sqrt(1.0 - z * z);
    return 1.0 - exp(-z * w * t) * (cos(wd * t) + (z * w - v) / wd * sin(wd * t));
}

// ---- the hand ----
// Its last places, to know its speed as it lets go (points per second). A hand that stood still before it let go has none.
#define MSBD_HAND_N 12
typedef struct { double t[MSBD_HAND_N], x[MSBD_HAND_N], y[MSBD_HAND_N]; int n; } MSBDHand;
static inline void MSBDHandAt(MSBDHand *h, double t, double x, double y) {
    if (h->n == MSBD_HAND_N) { for (int i = 1; i < h->n; i++) { h->t[i - 1] = h->t[i]; h->x[i - 1] = h->x[i]; h->y[i - 1] = h->y[i]; } h->n--; }
    h->t[h->n] = t; h->x[h->n] = x; h->y[h->n] = y; h->n++;
}
static inline void MSBDHandSpeed(const MSBDHand *h, double now, double *vx, double *vy) {   // (over its last 70 ms)
    *vx = *vy = 0.0;
    int last = h->n - 1, first = last;
    if (last < 1 || now - h->t[last] > 0.05) return;
    while (first > 0 && h->t[last] - h->t[first - 1] <= 0.07) first--;
    double dt = h->t[last] - h->t[first];
    if (!(dt >= 0.004)) return;
    *vx = (h->x[last] - h->x[first]) / dt; *vy = (h->y[last] - h->y[first]) / dt;
}
// Dropped in mid-move: it stays where it was let go (or at the edge close by that it snaps to), as a Mac's window does, but it does not stop dead: it
// swings on a little in the hand's direction and comes back. How far for that speed, never more than `most`; 0 for a slow hand, which has put it down.
#define kMSBDDropSwingFrom 120.0   // points per second
static inline double MSBDDropSwing(double speed, double most) {
    if (!(speed > kMSBDDropSwingFrom)) return 0.0;
    double z = MSBDSpringRatio(kMSBDSpringLetGo), r = sqrt(1.0 - z * z);
    double far = (speed - kMSBDDropSwingFrom) / MSBDSpringOmega(kMSBDSpringLetGo) * exp(-z * acos(z) / r);
    return far > most ? most : far;
}
// The start speed of a spring that stands at its place and is to swing `far` out from it (the other way round).
static inline double MSBDDropSpeed(double far) {
    double z = MSBDSpringRatio(kMSBDSpringLetGo);
    return far * MSBDSpringOmega(kMSBDSpringLetGo) * exp(z * acos(z) / sqrt(1.0 - z * z));
}

// Where that swing is t seconds after the hand let go (0 at both ends, `far` at its widest).
static inline double MSBDDropAt(double far, double t) {
    double z = MSBDSpringRatio(kMSBDSpringLetGo), w = MSBDSpringOmega(kMSBDSpringLetGo), wd = w * sqrt(1.0 - z * z);
    return t > 0.0 ? MSBDDropSpeed(far) / wd * exp(-z * w * t) * sin(wd * t) : 0.0;
}

// ---- pages ----
// Where a view of pages comes to rest when the hand lets go of it at x, having taken it at `start`: a fifth of a page turns it, and so does a flick (speed:
// the pages' own points per second, a quarter of a page in a second); anything less goes back. In points, 0 ... most.
static inline double MSBDPageLands(double start, double x, double speed, double page, double most) {
    if (!(page > 0.0)) return x;
    double home = round(start / page) * page;
    double to = x > start + page * 0.2 ? ceil(x / page) * page : x < start - page * 0.2 ? floor(x / page) * page : home;
    if (to == home && fabs(speed) > page * 0.25 && (x - start) * speed >= 0.0) to += speed > 0.0 ? page : -page;
    return to < 0.0 || !(most > 0.0) ? 0.0 : to > most ? most : to;
}
// A page or a list pulled past its end follows the hand less and less (Apple's scroll views: 0.55 of the way at first, never more than the view's length).
static inline double MSBDPulledPast(double past, double length) {
    if (!(length > 0.0) || past == 0.0) return 0.0;
    double a = fabs(past);
    double d = (1.0 - 1.0 / (a * 0.55 / length + 1.0)) * length;
    return past < 0.0 ? -d : d;
}
// Where such a view is drawn while the hand has it at `at`: there, or a little past its first or last page.
static inline double MSBDPagePulled(double at, double length, double most) {
    return at < 0.0 ? MSBDPulledPast(at, length) : at > most ? most + MSBDPulledPast(at - most, length) : at;
}
