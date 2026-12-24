// DockHit.h -- 1.9.4: which Dock item a touch, a click or the pointer is on. Plain C, no system calls: dock/Dock.x feeds it each item's picture as it is
// drawn at that moment, in the platter's own space (a Dock at a screen side: its host turns that space, x runs along the Dock there too);
// tools/test-dockhit.sh runs this very code.
// Before, iPadOS decided it alone. An icon view asks its image view's frame (-[SBIconView pointInside:withEvent:], 15.6.1 to 18.5 alike), and that frame
// knows nothing of the scale the Dock draws its content at: a 31 pt picture takes touches 76 pt wide. With icons 40 pt apart three views lie over each
// other and the last one added wins, so the right part of an icon's picture opened its neighbour (iPadOS 15 and 16; measured on 16.7.7). iPadOS 17 and 18
// look at the drawn size as well: there the picture is right and the gap between two icons opens nothing.
// Now: a point belongs to the item whose picture it is in, else to the one whose picture is nearest along the Dock -- the gap is split in its middle.
#ifndef MSBD_DOCK_HIT_H
#define MSBD_DOCK_HIT_H
#include <math.h>
#include <stdbool.h>

#define MSBD_DOCK_HIT_MAX 64

typedef struct { double lo, hi, top, bottom; } MSBDDockPic;   // (one item's picture: along the Dock lo to hi, across it top to bottom)

static inline bool MSBDDockPicOK(const MSBDDockPic *p) { return isfinite(p->lo) && isfinite(p->hi) && isfinite(p->top) && isfinite(p->bottom) && p->hi > p->lo && p->bottom > p->top; }
static inline bool MSBDDockPicHolds(const MSBDDockPic *p, double x, double y) { return MSBDDockPicOK(p) && x >= p->lo && x <= p->hi && y >= p->top && y <= p->bottom; }

// The item nearest to x along the Dock (-1: none). By place, never by order: a right-to-left Dock the same. Two pictures over each other at x: the one
// whose middle is nearer.
static inline int MSBDDockHitNearest(int n, const MSBDDockPic *pic, double x) {
    int best = -1;
    double bestD = INFINITY, bestC = INFINITY;
    for (int i = 0; i < n; i++) {
        if (!MSBDDockPicOK(&pic[i])) continue;
        double d = x < pic[i].lo ? pic[i].lo - x : x > pic[i].hi ? x - pic[i].hi : 0.0, c = fabs(x - 0.5 * (pic[i].lo + pic[i].hi));
        bool nearer = d < bestD || (d == bestD && (c < bestC || (c == bestC && best >= 0 && pic[i].lo < pic[best].lo)));   // (the very middle of a gap: the left one, whatever the order)
        if (nearer) { best = i; bestD = d; bestC = c; }
    }
    return best;
}
// How far the item reaches past its picture on one side (-1 left, +1 right): the middle of the gap to the next picture there; at an end of the Dock as far out
// as it reaches in; an item alone: no further than its picture.
static inline double MSBDDockHitGap(int n, const MSBDDockPic *pic, int i, int side) {
    double gap = INFINITY;
    for (int j = 0; j < n; j++) {
        if (j == i || !MSBDDockPicOK(&pic[j])) continue;
        double mid = 0.5 * (pic[j].lo + pic[j].hi), own = 0.5 * (pic[i].lo + pic[i].hi);
        if (side < 0 ? mid >= own : mid <= own) continue;
        double g = side < 0 ? pic[i].lo - pic[j].hi : pic[j].lo - pic[i].hi;
        if (g < gap) gap = g > 0.0 ? g : 0.0;
    }
    return gap;
}
static inline double MSBDDockHitReach(int n, const MSBDDockPic *pic, int i, int side) {
    double g = MSBDDockHitGap(n, pic, i, side);
    if (isinf(g)) g = MSBDDockHitGap(n, pic, i, -side);
    return isinf(g) ? 0.0 : 0.5 * g;
}
// Whether item i (the nearest to x) takes the point: on its picture anywhere, also where a magnified one stands out of the Dock; beside, over or under the
// picture only within the Dock's own height (barTop to barBottom).
static inline bool MSBDDockHitTakes(int n, const MSBDDockPic *pic, int i, double x, double y, double barTop, double barBottom) {
    if (i < 0 || i >= n || !MSBDDockPicOK(&pic[i])) return false;
    if (MSBDDockPicHolds(&pic[i], x, y)) return true;
    if (!(y >= barTop && y <= barBottom)) return false;
    if (x < pic[i].lo) return pic[i].lo - x <= MSBDDockHitReach(n, pic, i, -1);
    if (x > pic[i].hi) return x - pic[i].hi <= MSBDDockHitReach(n, pic, i, 1);
    return true;
}

#endif
