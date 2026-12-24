// PointerCross.h -- the pointer between the iPad and an external display on iPadOS 15 (1.9.4, 459): on which display it is after the next bit of
// motion, and where. iPadOS 15's own pointer cannot leave the iPad (backboardd's region arrangement has the iPad's display alone), so the way over is
// ours; the rule is iPadOS 18's (read from 18.5, BKMousePointerRegionArrangement): both displays lie on one surface, side by side as they stand, and
// the pointer is on the display that holds its next point -- on none, at the nearest point of the nearest one. That is all: no hold, no push to be kept
// up, no pause after a crossing. So it leaves where it meets the edge, comes in at the matching place in the same event, with the speed and direction
// it had, and a move back undoes it exactly.
//
// Before (1.9.3): the pointer had to be held against the edge for 0.3 s (up: at the iPad's very top, more than 40 pt from its corners; down: a push of
// 133 pt/s kept up), came in at the same FRACTION of the other display's width and 30 pt inside it, could not go back for 0.35 or 0.4 s, and not at all
// with the button down. Two of the owner's looks asked for those holds (29 Sep, 3 Dec: thrown to the other display while aiming at a menu title or the
// Dock). What made that expensive was the way back, which cost another hold; here an overshoot is undone by the same few points the other way.
// `slack` stays as the one dial for that wish: 0 is Apple's rule; more than 0, that many points of push at the shared edge are taken up by the edge
// before the pointer goes over (never time), and none of them is lost when it does.
//
// Pure C, one unit everywhere: points of the pointer's motion (on the display, MSBDTVPointerGain pixels each). tools/test-pointercross.sh.
#pragma once
#include <math.h>
#include <stdbool.h>

enum { MSBDCrossPad = 0, MSBDCrossTV = 1 };                                               // which display
enum { MSBDCrossAbove = 0, MSBDCrossLeft = 1, MSBDCrossBelow = 2, MSBDCrossRight = 3 };   // where the display stands, seen from the iPad as it is held
#define MSBD_TV_SIDE_KEY "extendArrangement15"   // Settings > Displays > Arrangement (com.besiktasliseba.macstatusbar): one of the four, above when not set
static inline int MSBDCrossSideOf(long stored) { return stored >= MSBDCrossAbove && stored <= MSBDCrossRight ? (int)stored : MSBDCrossAbove; }
static inline const char *MSBDCrossSideTitle(int side) { return side == MSBDCrossLeft ? "Left" : side == MSBDCrossBelow ? "Below" : side == MSBDCrossRight ? "Right" : "Above"; }

typedef struct {
    double padW, padH;   // the iPad as it is held (its interface's size), in points
    double tvW, tvH;     // the display, in points of motion
    int side;            // MSBDCrossAbove and so on
    double along;        // where along that edge: 0.5 = the middles on one line (Apple's own place), 0 and 1 = the left (top) and right (bottom) ends
    double padCorner;    // the iPad's corner radius: iPadOS keeps the pointer out of the round corners; those at the shared edge are open here
    double slack;        // 0 = Apple's rule (above)
    int placed;          // iPadOS 16 to 18: `offset` holds instead of `along` (the user's own arrangement there: points from the iPad's left or top end)
    double offset;
} MSBDCrossPlan;
typedef struct { int on; double x, y; } MSBDCrossPoint;   // (with slack, the point may lie up to `slack` past the shared edge: MSBDCrossShown is what shows)

static inline double MSBDCrossClamp(double v, double lo, double hi) { return v < lo ? lo : v > hi ? hi : v; }
static inline double MSBDCrossW(const MSBDCrossPlan *p, int on) { return on == MSBDCrossTV ? p->tvW : p->padW; }
static inline double MSBDCrossH(const MSBDCrossPlan *p, int on) { return on == MSBDCrossTV ? p->tvH : p->padH; }
// The display's top left corner on the common surface; the iPad's is 0, 0.
static inline void MSBDCrossOrigin(const MSBDCrossPlan *p, int on, double *x, double *y) {
    *x = *y = 0;
    if (on != MSBDCrossTV) return;
    bool level = p->side == MSBDCrossAbove || p->side == MSBDCrossBelow;
    if (level) { *x = p->placed ? p->offset : (p->padW - p->tvW) * p->along; *y = p->side == MSBDCrossAbove ? -p->tvH : p->padH; }
    else { *y = p->placed ? p->offset : (p->padH - p->tvH) * p->along; *x = p->side == MSBDCrossLeft ? -p->tvW : p->padW; }
}
// The nearest point of one display to a point of its own space, and how far that is. The iPad's round corners count, but not those at the shared edge
// (there the way over would be closed for the last few points of the edge). A point inside the display's rectangle is that display's, round corner or
// not: `away` is 0 then.
static inline double MSBDCrossNearest(const MSBDCrossPlan *p, int on, double x, double y, double *nx, double *ny) {
    double w = MSBDCrossW(p, on), h = MSBDCrossH(p, on), cx = MSBDCrossClamp(x, 0, w), cy = MSBDCrossClamp(y, 0, h);
    double away = hypot(x - cx, y - cy), r = on == MSBDCrossPad ? p->padCorner : 0;
    if (r > 0) {
        bool left = cx < r, right = cx > w - r, top = cy < r, bottom = cy > h - r;
        bool open = (p->side == MSBDCrossAbove && top) || (p->side == MSBDCrossBelow && bottom) || (p->side == MSBDCrossLeft && left) || (p->side == MSBDCrossRight && right);
        if ((left || right) && (top || bottom) && !open) {
            double mx = left ? r : w - r, my = top ? r : h - r, d = hypot(cx - mx, cy - my);
            if (d > r) { cx = mx + (cx - mx) * r / d; cy = my + (cy - my) * r / d; }
        }
    }
    *nx = cx; *ny = cy;
    return away;
}
// How far a point of display `on` lies past the edge it shares with the other one (0 = not past it, or no neighbour at that place).
static inline double MSBDCrossPast(const MSBDCrossPlan *p, int on, double x, double y) {
    double ox, oy, tx, ty; MSBDCrossOrigin(p, MSBDCrossTV, &ox, &oy);
    int side = on == MSBDCrossPad ? p->side : (p->side + 2) % 4;   // (the neighbour's side, seen from this display)
    double past = side == MSBDCrossAbove ? -y : side == MSBDCrossBelow ? y - MSBDCrossH(p, on) : side == MSBDCrossLeft ? -x : x - MSBDCrossW(p, on);
    if (past <= 0) return 0;
    double s = on == MSBDCrossPad ? -1 : 1;
    double away = MSBDCrossNearest(p, 1 - on, x + s * ox, y + s * oy, &tx, &ty);
    return away > 0 ? 0 : past;
}
// The next point: `d` is the motion iPadOS made of the finger's (its own speed curve already in it). `closed`: the way over is shut -- one of our menus
// is open on the display the pointer is on (the owner, 29 Sep). The button makes no difference: a drag goes over as a move does.
static inline MSBDCrossPoint MSBDCrossStep(const MSBDCrossPlan *p, MSBDCrossPoint at, double dx, double dy, bool closed) {
    double w = MSBDCrossW(p, at.on), h = MSBDCrossH(p, at.on), x = at.x, y = at.y, ox, oy, nx, ny, tx, ty;
    // (slack taken up and the motion turning back: from the edge at once, the edge gives nothing back)
    if ((x < 0 && dx > 0) || (x > w && dx < 0)) x = MSBDCrossClamp(x, 0, w);
    if ((y < 0 && dy > 0) || (y > h && dy < 0)) y = MSBDCrossClamp(y, 0, h);
    x += dx; y += dy;
    MSBDCrossPoint stay = { at.on, 0, 0 };
    double here = MSBDCrossNearest(p, at.on, x, y, &nx, &ny);
    stay.x = nx; stay.y = ny;
    if (closed || here <= 0) return stay;
    MSBDCrossOrigin(p, MSBDCrossTV, &ox, &oy);
    double s = at.on == MSBDCrossPad ? -1 : 1;   // (this display's space -> the other one's)
    double there = MSBDCrossNearest(p, 1 - at.on, x + s * ox, y + s * oy, &tx, &ty);
    if (there >= here) return stay;              // (as near to both: it stays where it is)
    double past = MSBDCrossPast(p, at.on, x, y);
    if (p->slack > 0 && past > 0 && past <= p->slack) { stay.x = x; stay.y = y; return stay; }   // (kept, not lost)
    MSBDCrossPoint over = { 1 - at.on, tx, ty };
    return over;
}
// What shows: the point itself, at the edge while the slack is being taken up.
static inline MSBDCrossPoint MSBDCrossShown(const MSBDCrossPlan *p, MSBDCrossPoint at) {
    at.x = MSBDCrossClamp(at.x, 0, MSBDCrossW(p, at.on)); at.y = MSBDCrossClamp(at.y, 0, MSBDCrossH(p, at.on));
    return at;
}
// While the pointer is on the iPad it is iPadOS's own: `real` is where iPadOS has it after this event (it also moves it by itself: a glide, the pull
// to a button). Our point follows it, but at an edge or in a corner iPadOS stops the pointer and the motion goes on: there ours counts the motion.
static inline MSBDCrossPoint MSBDCrossFollow(const MSBDCrossPlan *p, MSBDCrossPoint at, double realX, double realY, double dx, double dy, bool closed) {
    MSBDCrossPoint n = MSBDCrossStep(p, at, dx, dy, closed);
    double r = p->padCorner > 1 ? p->padCorner : 1;
    bool ex = realX < 1.5 || realX > p->padW - 1.5, ey = realY < 1.5 || realY > p->padH - 1.5;   // (the last point of an edge may be the display's last one)
    bool corner = (realX < r || realX > p->padW - r) && (realY < r || realY > p->padH - r);
    if (ex || ey || corner) return n;   // (only there can the motion lead out)
    MSBDCrossPoint real = { MSBDCrossPad, realX, realY };
    return real;
}
// Another plan (the iPad turned, another size, the display put elsewhere): the pointer stays on its display, at the place it has there.
static inline MSBDCrossPoint MSBDCrossReplan(const MSBDCrossPlan *p, MSBDCrossPoint at) { return MSBDCrossShown(p, at); }

// ---- the glide after the finger lifts, on the display (on the iPad iPadOS makes it itself) ----
// Apple's own numbers and formula, read from 15.6.1 (pointeruid -_performDecelerationAnimation..., -_decelerationRate, backboardd
// BKMousePointerScrollAnimationDriver): above 250 pt/s, the way left is v/1000 * r/(1-r), and after t ms all but r^t of it is done. r comes from the
// speed curve's factor for the last event (1 = 0.980: 1000 pt/s glides 49 pt). Its steps go through MSBDCrossStep like any motion, so a glide crosses too.
#define MSBDGlideFrom 250.0        // pt/s (minimumVelocityThresholdForDeceleration)
#define MSBDGlideSmoothing 0.75    // the newest event's share in the speed (pointerVelocitySmoothingWeight)
static inline double MSBDGlideRate(double f) { return 0.00192151 * f * f * f * f - 0.0120353 * f * f * f + 0.0237803 * f * f - 0.025559 * f + 0.991966; }
static inline bool MSBDGlides(double vx, double vy) { return vx * vx + vy * vy > MSBDGlideFrom * MSBDGlideFrom; }
static inline double MSBDGlideWay(double v, double rate) { return v / 1000 * rate / (1 - rate); }                              // points, in all
static inline double MSBDGlideDone(double rate, double ms) { return ms <= 0 ? 0 : 1 - pow(rate, ms); }                         // the share done after ms
static inline double MSBDGlideSpeed(double was, double moved, double secs) {                                                   // pt/s, one axis
    if (secs <= 0) return was;
    double now = moved / secs;
    return was == 0 ? now : MSBDGlideSmoothing * now + (1 - MSBDGlideSmoothing) * was;
}
