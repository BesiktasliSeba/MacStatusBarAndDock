// GenieRule.h -- the Genie (FB06 part B): how every window is minimized, as on a Mac, with no setting for it. The window is drawn in toward its
// place in the Dock through a funnel, the edge near the Dock first, and comes back out of it the same way, as on a Mac. Plain C, no system calls:
// statusbar/MSBDGenie.m bends the window's own layer with it (a mesh transform, played by the render server); tools/test-genie.sh runs this very code.
//
// The window is cut into rows from the edge far from the Dock (u = 0) to the near one (u = 1). They hang on beads, each on a spring of its own
// (MotionSprings.h): 0 in the window, 1 in the Dock. The near rows leave first on the way in, the far ones first on the way back. How wide a row is
// follows from how far down it is: the funnel's two sides run from the window's far corners to the icon's. The funnel itself closes and opens with one
// more spring (the pinch). A way back asked for while the window is still on its way in (or the other way round) starts from every bead's place and
// speed at that moment: nothing jumps.
#ifndef MSBD_GENIE_RULE_H
#define MSBD_GENIE_RULE_H
#include <CoreGraphics/CoreGraphics.h>
#include <math.h>
#include <stdbool.h>
#include <string.h>
#include "MotionSprings.h"

#define kMSBDGenieRows 28       // faces along the way, and across it; close enough together to need no smoothing between them (MSBDGenie.m GMesh)
#define kMSBDGenieCols 4
#define kMSBDGenieArc 4         // of them for each rounded end of a window that clips itself
#define kMSBDGeniePoints ((kMSBDGenieRows + 1) * (kMSBDGenieCols + 1))
#define kMSBDGeniePast 40.0     // points past the window's edges that are drawn with it: its shadow, a title bar that stands above it
#define kMSBDGenieStep (1.0 / 60.0)   // s between two of the pictures the way is described by

static const MSBDSpring kMSBDSpringGenieIn = { 0.40, 0.00 };      // into the Dock: Calm, a little slower, so that the funnel is seen
static const MSBDSpring kMSBDSpringGeniePinch = { 0.26, 0.00 };   // the funnel closes and opens
#define kMSBDGenieSpreadIn 0.13      // s: how much later the far edge leaves than the near one, and on the way back the other way round
#define kMSBDGenieSpreadOut 0.11
#define kMSBDGenieSlideAfter 0.05    // s: the funnel begins to close before the window moves
#define kMSBDGenieInto 1.06          // ways: on the way in every row is drawn to a point a little behind its place and stops there: the Dock swallows it, it does not creep in

// Which way the Dock's place lies, in the window's own space (y down).
enum { MSBDGenieDown = 0, MSBDGenieLeft = 1, MSBDGenieRight = 2, MSBDGenieUp = 3 };

typedef struct {
    double w, h;            // the window
    int way;
    double length, across;  // the window along the way and across it
    double near0, near1;    // the icon along the way (its side toward the window, its far side), from the window's far edge
    double side0, side1;    // the icon across it
    bool clips;             // the window cuts itself off at its edges (MilkyWay4, Zetsu, an app's window on the external display): nothing past them is
    double round;           // drawn with it, and it is cut to its round corners here (that cut would stay where the window stood)
} MSBDGenie;

// The window's picture ends in the icon at one scale, as wide as it fits (a square icon does not squeeze it). false: this window and this place make no
// funnel -- the place is beside the window or too near to its far edge, or a size is no size -- and the Scale Effect goes instead.
static inline bool MSBDGenieMake(CGSize win, CGRect icon, int way, MSBDGenie *g) {
    double w = win.width, h = win.height, iw = icon.size.width, ih = icon.size.height, ix = icon.origin.x, iy = icon.origin.y;
    if (!isfinite(w) || !isfinite(h) || !isfinite(iw) || !isfinite(ih) || !isfinite(ix) || !isfinite(iy)) return false;
    if (!(w >= 40.0) || !(h >= 40.0) || !(iw >= 4.0) || !(ih >= 4.0) || way < MSBDGenieDown || way > MSBDGenieUp) return false;
    double s = fmin(iw / w, ih / h), pw = w * s, ph = h * s;
    if (!(s < 1.0)) return false;
    double px = ix + (iw - pw) / 2.0, py = iy + (ih - ph) / 2.0;
    g->w = w; g->h = h; g->way = way;
    bool upright = way == MSBDGenieDown || way == MSBDGenieUp;
    g->length = upright ? h : w; g->across = upright ? w : h;
    double thick = upright ? ph : pw;
    g->near0 = way == MSBDGenieDown ? py : way == MSBDGenieUp ? h - (py + ph) : way == MSBDGenieRight ? px : w - (px + pw);
    g->near1 = g->near0 + thick;
    g->side0 = upright ? px : py; g->side1 = g->side0 + (upright ? pw : ph);
    g->clips = false; g->round = 0.0;
    return g->near0 >= 0.35 * g->length && g->near0 >= 60.0;
}
static inline CGPoint MSBDGeniePointOf(const MSBDGenie *g, double along, double across) {
    switch (g->way) {
        case MSBDGenieUp:    return CGPointMake(across, g->h - along);
        case MSBDGenieRight: return CGPointMake(along, across);
        case MSBDGenieLeft:  return CGPointMake(g->w - along, across);
        default:             return CGPointMake(across, along);
    }
}
static inline double MSBDGenieSmooth(double t) { t = t < 0.0 ? 0.0 : t > 1.0 ? 1.0 : t; return t * t * (3.0 - 2.0 * t); }
// A window that clips itself (radius: of its corners).
static inline void MSBDGenieClips(MSBDGenie *g, double radius) {
    double most = 0.25 * fmin(g->w, g->h);
    g->clips = true; g->round = radius > 0.0 ? fmin(radius, most) : 0.0;   // (not a number: square)
}
// The row's place in the window: 0 its far edge, 1 its near one. The first and the last row lie kMSBDGeniePast outside; of a window that clips itself
// they are its edges, and the rows at both ends lie as close as its corners' arcs need.
static inline double MSBDGenieRowU(const MSBDGenie *g, int r) {
    if (r < 0) r = 0; else if (r > kMSBDGenieRows) r = kMSBDGenieRows;
    if (g->clips) {
        if (!(g->round > 0.0)) return (double)r / kMSBDGenieRows;
        if (2 * r > kMSBDGenieRows) return 1.0 - MSBDGenieRowU(g, kMSBDGenieRows - r);
        double arc = g->round / g->length;
        if (r <= kMSBDGenieArc) return arc * (1.0 - cos(M_PI_2 * r / kMSBDGenieArc));
        return arc + (1.0 - 2.0 * arc) * (r - kMSBDGenieArc) / (kMSBDGenieRows - 2 * kMSBDGenieArc);
    }
    double past = kMSBDGeniePast / g->length;
    if (r == 0) return -past;
    if (r == kMSBDGenieRows) return 1.0 + past;
    return (double)(r - 1) / (kMSBDGenieRows - 2);
}
static inline double MSBDGenieInset(const MSBDGenie *g, double u) {   // (how far the round corners take a row in from both sides, in points)
    double in = fmin(u, 1.0 - u) * g->length;
    if (!g->clips || !(g->round > 0.0) || in >= g->round) return 0.0;
    double up = g->round - fmax(0.0, in);
    return g->round - sqrt(fmax(0.0, g->round * g->round - up * up));
}
static inline double MSBDGenieColK(const MSBDGenie *g, int c, double u) {
    if (g->clips) { double in = MSBDGenieInset(g, u) / g->across; return in + (1.0 - 2.0 * in) * c / kMSBDGenieCols; }
    double past = kMSBDGeniePast / g->across;
    if (c <= 0) return -past;
    if (c >= kMSBDGenieCols) return 1.0 + past;
    return (double)(c - 1) / (kMSBDGenieCols - 2);
}

// ---- a flight ----
typedef struct { double x[kMSBDGenieRows + 1], v[kMSBDGenieRows + 1], pinch, pinchV; } MSBDGenieBeads;   // every row's place on its way and its speed (ways per second)
typedef struct { bool in, whole; MSBDGenieBeads from; } MSBDGenieFlight;   // whole: from the one end to the other; else turned round on the way

static inline MSBDGenieFlight MSBDGenieFly(bool in) {
    MSBDGenieFlight f; memset(&f, 0, sizeof f);
    f.in = in; f.whole = true;
    if (!in) { for (int r = 0; r <= kMSBDGenieRows; r++) f.from.x[r] = 1.0; f.from.pinch = 1.0; }
    return f;
}
static inline double MSBDGenieBeadAt(MSBDSpring s, double x0, double v0, double to, double t) {
    double way = to - x0;
    if (fabs(way) < 1e-4) return to;
    if (!(t > 0.0)) return x0;
    return x0 + way * MSBDSpringAt(s, v0 / way, t);
}
static inline double MSBDGenieLimit(double x) { return x < -0.08 ? -0.08 : x > 1.0 ? 1.0 : x; }
static inline double MSBDGenieRowAt(const MSBDGenieFlight *f, int r, double t) {
    double u = (double)r / kMSBDGenieRows, late = 0.0;
    if (f->whole) late = f->in ? kMSBDGenieSlideAfter + kMSBDGenieSpreadIn * (1.0 - u) : kMSBDGenieSpreadOut * u;
    return MSBDGenieLimit(MSBDGenieBeadAt(f->in ? kMSBDSpringGenieIn : kMSBDSpringLand, f->from.x[r], f->from.v[r], f->in ? kMSBDGenieInto : 0.0, t - late));
}
static inline double MSBDGeniePinchAt(const MSBDGenieFlight *f, double t) {
    double p = MSBDGenieBeadAt(kMSBDSpringGeniePinch, f->from.pinch, f->from.pinchV, f->in ? 1.0 : 0.0, t - (f->whole && !f->in ? kMSBDGenieSpreadOut : 0.0));
    return p < 0.0 ? 0.0 : p > 1.0 ? 1.0 : p;
}
static inline MSBDGenieBeads MSBDGenieBeadsAt(const MSBDGenieFlight *f, double t) {
    MSBDGenieBeads b; const double d = 1.0 / 480.0;
    for (int r = 0; r <= kMSBDGenieRows; r++) { b.x[r] = MSBDGenieRowAt(f, r, t); b.v[r] = t > d ? (b.x[r] - MSBDGenieRowAt(f, r, t - d)) / d : 0.0; }
    b.pinch = MSBDGeniePinchAt(f, t); b.pinchV = t > d ? (b.pinch - MSBDGeniePinchAt(f, t - d)) / d : 0.0;
    return b;
}
// Turned round t seconds into a flight.
static inline MSBDGenieFlight MSBDGenieTurn(const MSBDGenieFlight *f, double t) {
    MSBDGenieFlight n; memset(&n, 0, sizeof n);
    n.in = !f->in; n.whole = false; n.from = MSBDGenieBeadsAt(f, t);
    return n;
}
// How solid the picture is: gone over its last steps into the icon, there after its first ones out of it.
static inline double MSBDGenieSolid(const MSBDGenieFlight *f, double t) {
    double far = MSBDGenieRowAt(f, 1, t);
    return 1.0 - MSBDGenieSmooth((far - 0.93) / 0.07);
}
// How long it takes: on the way in until the picture is gone, on the way back until every row stands still.
#define kMSBDGenieLongest 1.2
static inline double MSBDGenieTime(const MSBDGenieFlight *f) {
    double last = kMSBDGenieStep;
    for (double t = kMSBDGenieStep; t <= kMSBDGenieLongest; t += kMSBDGenieStep) {
        bool rest = f->in ? MSBDGenieSolid(f, t) <= 0.004 : MSBDGeniePinchAt(f, t) < 0.002;
        for (int r = 0; !f->in && rest && r <= kMSBDGenieRows; r++) rest = fabs(MSBDGenieRowAt(f, r, t)) < 0.0015;
        if (!rest) last = t + kMSBDGenieStep;
        else if (f->in) break;
    }
    return last;
}

// ---- the picture ----
static inline double MSBDGenieBeadOf(const MSBDGenieBeads *b, double u) {   // (how far the row at u is: the beads are spread evenly over the window)
    double x = (u < 0.0 ? 0.0 : u > 1.0 ? 1.0 : u) * kMSBDGenieRows; int r = (int)x;
    return r >= kMSBDGenieRows ? b->x[kMSBDGenieRows] : b->x[r] + (b->x[r + 1] - b->x[r]) * (x - r);
}
// Where every point of the window is drawn: from (in the window, points past its edges included) and to, both in the window's own points, row by row.
static inline void MSBDGenieShape(const MSBDGenie *g, const MSBDGenieBeads *b, CGPoint from[kMSBDGeniePoints], CGPoint to[kMSBDGeniePoints]) {
    double before = -INFINITY;
    for (int r = 0; r <= kMSBDGenieRows; r++) {
        double u = MSBDGenieRowU(g, r), here = u * g->length, there = g->near0 + u * (g->near1 - g->near0);
        double a = here + (there - here) * MSBDGenieBeadOf(b, u);
        if (a < before) a = before;   // (a window that reaches past the icon's near side: its rows may wait for each other, they never fold over)
        before = a;
        double in = b->pinch * MSBDGenieSmooth(a / g->near0), left = g->side0 * in, right = g->across + (g->side1 - g->across) * in;
        for (int c = 0; c <= kMSBDGenieCols; c++) {
            double k = MSBDGenieColK(g, c, u); int i = r * (kMSBDGenieCols + 1) + c;
            from[i] = MSBDGeniePointOf(g, here, k * g->across);
            to[i] = MSBDGeniePointOf(g, a, left + k * (right - left));
        }
    }
}

// ---- smooth enough? ----
// The render server's own count of the pictures it drew during one flight. A flight asks for a new picture at every refresh, so an iPad that keeps up draws
// 60 a second or more; one that draws fewer than nine of ten of those was late. `seconds` is what the flight really took: a tweak that speeds animations
// up makes 0.47 s a 0.23 s flight of 11 to 13 pictures (an A9X with Speedster, at 60 a second). The first picture, the last and one between may miss
// their turn. A count that cannot be read says nothing.
#define kMSBDGenieFewest 54.0
#define kMSBDGenieEnds 3         // pictures
static inline bool MSBDGenieWasLate(long pictures, double seconds) { return pictures > 0 && seconds >= 0.15 && pictures + kMSBDGenieEnds < kMSBDGenieFewest * seconds; }
// Two late ones in a row (never one: another app may have been busy), and the Scale Effect goes for ten minutes. Then the Genie is tried again: late at
// once, and it rests twice as long as the last time, an hour at most; on time, and all is forgotten. No timer: the clock is read when the next window is
// minimized.
#define kMSBDGenieLateMost 2
#define kMSBDGenieRests 600.0    // s
#define kMSBDGenieRestsMost 3600.0
typedef struct { int late; double rest, until; } MSBDGeniePace;   // (all 0 at a start)
static inline bool MSBDGenieKeepsUp(const MSBDGeniePace *p, double now) { return now >= p->until; }
static inline void MSBDGenieCounted(MSBDGeniePace *p, bool late, double now) {
    if (now < p->until) return;   // (a second window's flight, begun before the rest: the same busy moment)
    if (!late) { p->late = 0; p->rest = 0.0; return; }
    if (++p->late < kMSBDGenieLateMost && !(p->rest > 0.0)) return;
    p->rest = p->rest > 0.0 ? fmin(2.0 * p->rest, kMSBDGenieRestsMost) : kMSBDGenieRests;
    p->until = now + p->rest; p->late = 0;
}
#endif
