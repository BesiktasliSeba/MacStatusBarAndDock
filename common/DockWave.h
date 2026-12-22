// DockWave.h -- 1.8.9.7: the Dock's magnification as macOS's Dock does it (
// the solver is the feel model's MSBDFB03SolveDockWave, promoted here). Plain C, no system calls:
// dock/Dock.x feeds it each item's resting centre and drawn picture size in the platter's own space; tools/test-dockwave.sh runs this very code.
// Before: each icon scaled about its own centre (tx = 0, ty = 0): neighbours overlapped once the scale passed pitch / icon width (~1.2-1.35x),
// each icon dipped below its row, the platter and the dividers stayed put while the end icons hung outside it.
// Now, for a cursor at cursorX (platter-local x; the same bell as before: a raised cosine of radius R points around the cursor):
//   scale  s[i] = 1 + (mag - 1) * influence * 0.5 * (1 + cos(pi * d / R)), d = |cursorX - restX[i]| < R (else 1);
//   width  extra[i] = w[i] * (s[i] - 1): what item i grows by; the items part by exactly that, so the gaps between pictures stay as they were;
//   x      tx[i] = (extra of the items before i) + extra[i] / 2 - totalLeft, where totalLeft = the growth that lies left of the cursor: the wave
//          parts around the cursor, and nothing jumps as the cursor crosses an item;
//   y      ty[i] = -h[i] * (s[i] - 1) / 2: the picture's bottom stays on its row (it rises from the baseline instead of growing about its centre);
//   platter the background grows by totalLeft on the left and the rest on the right (never the platter's own frame: its hover recognizer and the
//          side Dock's window tiling read that frame).
// 1.9.1 (381, KT's M2: "the whole Dock shakes"): the bell and totalLeft were taken at points (the bell at each item's centre, totalLeft by the share
// of each PICTURE left of the cursor, which kept the point under the cursor exactly still). Then totalLeft rose while the cursor crossed a picture
// and fell while it crossed the gap after it: the background and every item went back and forth once per icon (4.9 pt on the M2's Dock at
// 1.214x, 13.6 pt on a row of like icons at 2.6x), and at a quick pointer (15-30 pt per frame) the whole row jumped from side to side. Now each
// item owns a SLOT (the row cut halfway between neighbouring items): its bell is the raised cosine's mean over its slot, as a share of that mean
// with the cursor at the item's centre (that item still gets the full magnification), and it counts in totalLeft by the share of its slot's bell
// that lies left of the cursor. Over a row of like icons the growth and its split then hold still while the cursor goes along; the point under the
// cursor slides a little instead (at most a quarter of the largest growth, never off its picture).
// Side Docks: Dock.x's host transform maps platter-local +x along the Dock and -y into the screen, so the same numbers part a Left / Right Dock
// along its length and grow its icons inward.
#ifndef MSBD_DOCK_WAVE_H
#define MSBD_DOCK_WAVE_H
#include <math.h>
#include <string.h>

// Hold switch: 0 = the magnification as before (each icon scaled about its centre, nothing else moves). 1 = the wave.
#define MSBD_DOCKWAVE_SHIPPED 1

#define MSBD_DOCK_WAVE_MAX 48

typedef struct {
    int n;
    double scale[MSBD_DOCK_WAVE_MAX], tx[MSBD_DOCK_WAVE_MAX], ty[MSBD_DOCK_WAVE_MAX];
    double left, right;   // the background's growth on each side (>= 0)
} MSBDDockWave;

static inline double MSBDDockWaveClamp(double x, double lo, double hi) { return x < lo ? lo : x > hi ? hi : x; }

// The pointer's side of the wave: how far the bell reaches on either side of the cursor (points), and how quickly the wave follows the cursor and
// comes and goes (seconds). One set for every Dock of ours: the iPad's (dock/Dock.x) and the one the iPadOS 15 desktop draws on an external
// display (statusbar/Ext15Desktop.m).
#define MSBD_DOCK_WAVE_RANGE     180.0
#define MSBD_DOCK_WAVE_FOCUS_TAU 0.035   // the focus after the cursor (smaller: tighter)
#define MSBD_DOCK_WAVE_IN_TAU    0.070   // in, when the cursor arrives over the Dock
#define MSBD_DOCK_WAVE_OUT_TAU   0.130   // out, when it leaves
// The cursor over one Dock, for a Dock that keeps its own state (the external display's; Dock.x -dm_tick: does the same with its globals): where the
// cursor is, where the wave is centred now, how much of it shows (0...1), and whether the cursor is over the Dock.
typedef struct { double focus, smooth, influence; int over; } MSBDDockWaveHover;
static inline void MSBDDockWaveHoverAt(MSBDDockWaveHover *h, double x) {
    if (!h->over && h->influence < 0.01) h->smooth = x;   // (arriving fresh: under the cursor at once, no slide in from where it last was)
    h->over = 1; h->focus = x;
}
// One frame of dt seconds. 1: it goes on; 0: nothing moves any more -- settled on a resting cursor (influence 1) or gone (influence 0).
static inline int MSBDDockWaveHoverStep(MSBDDockWaveHover *h, int magnifies, double dt) {
    int want = magnifies && h->over;
    h->smooth += (h->focus - h->smooth) * (1.0 - exp(-dt / MSBD_DOCK_WAVE_FOCUS_TAU));
    h->influence += ((want ? 1.0 : 0.0) - h->influence) * (1.0 - exp(-dt / (want ? MSBD_DOCK_WAVE_IN_TAU : MSBD_DOCK_WAVE_OUT_TAU)));
    if (!want && h->influence < 0.002) { h->influence = 0.0; return 0; }
    if (want && fabs(h->focus - h->smooth) < 0.05 && h->influence > 0.998) { h->smooth = h->focus; h->influence = 1.0; return 0; }
    return 1;
}

// The raised cosine 0.5 * (1 + cos(pi * t / R)) summed over t in [a, b] (it is 0 past -R and R).
static inline double MSBDDockWaveBellMass(double a, double b, double R) {
    if (a < -R) a = -R;
    if (b > R) b = R;
    if (!(b > a)) return 0.0;
    return 0.5 * ((b - a) + R / M_PI * (sin(M_PI * b / R) - sin(M_PI * a / R)));
}

// The items sorted by restX (left to right in the platter's space), their drawn picture sizes w x h (h: twice the picture's bottom below the
// item's centre, = its height when centred); R the bell's radius in points. roomLeft / roomRight: how far the Dock may grow on each side before
// the screen's edge (INFINITY: no limit). A Dock that would grow past one edge is moved along instead (the point under the cursor then slides by
// that much), and one that would not fit even so is magnified less, just enough to fit: both continuous in the cursor, nothing jumps.
// An item list that cannot be solved (none, too many, not sorted, nothing magnified) gives scale 1 and no movement for every item.
static inline void MSBDDockWaveSolve(int n, const double *restX, const double *w, const double *h, double cursorX, double maxMag,
                                     double influence, double R, double roomLeft, double roomRight, MSBDDockWave *out) {
    memset(out, 0, sizeof *out);
    if (n <= 0 || n > MSBD_DOCK_WAVE_MAX || !restX || !w || !h) return;
    out->n = n;
    for (int i = 0; i < n; i++) out->scale[i] = 1.0;
    double inf = isfinite(influence) ? MSBDDockWaveClamp(influence, 0.0, 1.0) : 0.0;
    double mag = isfinite(maxMag) ? MSBDDockWaveClamp(maxMag, 1.0, 4.0) : 1.0;
    if (inf <= 0.0 || mag <= 1.0001 || !isfinite(cursorX) || !isfinite(R) || R <= 1.0) return;
    for (int i = 1; i < n; i++) if (!(restX[i] >= restX[i - 1])) return;   // (not sorted: left untouched rather than scrambled)
    double extra[MSBD_DOCK_WAVE_MAX], totalLeft = 0.0, totalAll = 0.0;
    for (int i = 0; i < n; i++) {
        double wi = isfinite(w[i]) && w[i] > 0 ? w[i] : 0.0;
        // (the item's slot: halfway to each neighbour; an end item's reaches as far out as in, a lone item's is its picture)
        double inL = i > 0 ? 0.5 * (restX[i] - restX[i - 1]) : -1.0, inR = i + 1 < n ? 0.5 * (restX[i + 1] - restX[i]) : -1.0;
        if (inL < 0.0) inL = inR >= 0.0 ? inR : 0.5 * wi;
        if (inR < 0.0) inR = inL;
        double lo = restX[i] - (inL > 0.5 ? inL : 0.5), hi = restX[i] + (inR > 0.5 ? inR : 0.5);
        double mass = MSBDDockWaveBellMass(lo - cursorX, hi - cursorX, R), full = MSBDDockWaveBellMass(lo - restX[i], hi - restX[i], R);
        double bell = full > 0.0 ? MSBDDockWaveClamp(mass / full, 0.0, 1.0) : 0.0;
        double s = 1.0 + (mag - 1.0) * inf * bell;
        out->scale[i] = s;
        extra[i] = wi * (s - 1.0);
        totalAll += extra[i];
        double share = cursorX <= lo ? 0.0 : cursorX >= hi ? 1.0 : mass > 0.0 ? MSBDDockWaveBellMass(lo - cursorX, 0.0, R) / mass : 0.5;   // (of its slot's bell, left of the cursor)
        totalLeft += share * extra[i];
    }
    double rl = isnan(roomLeft) ? INFINITY : roomLeft > 0 ? roomLeft : 0.0, rr = isnan(roomRight) ? INFINITY : roomRight > 0 ? roomRight : 0.0;
    if (totalAll > rl + rr) {   // (no room for all of it: every item's growth scaled down alike)
        double k = totalAll > 0 ? (rl + rr) / totalAll : 0.0;
        for (int i = 0; i < n; i++) { out->scale[i] = 1.0 + (out->scale[i] - 1.0) * k; extra[i] *= k; }
        totalLeft *= k; totalAll = rl + rr;
    }
    double anchor = totalLeft;                                 // (the growth left of the cursor: what goes out on the left)
    if (anchor > rl) anchor = rl;                              // (no more than there is room for on the left ...
    if (totalAll - anchor > rr) anchor = totalAll - rr;        //  ... nor on the right)
    double prefix = 0.0;
    for (int i = 0; i < n; i++) {
        out->tx[i] = prefix + 0.5 * extra[i] - anchor;
        prefix += extra[i];
        double hi = isfinite(h[i]) && h[i] > 0 ? h[i] : 0.0;
        out->ty[i] = -0.5 * hi * (out->scale[i] - 1.0);
    }
    out->left = anchor;
    out->right = totalAll - anchor > 0 ? totalAll - anchor : 0.0;
}

// A divider resting at divX: moved by the growth of the items left of it, less the growth left of the cursor (as the items around it; the same
// in a right-to-left Dock, by position, not by order).
static inline double MSBDDockWaveDividerTx(const MSBDDockWave *wv, const double *restX, const double *w, double divX) {
    if (!wv || wv->n <= 0 || !restX || !w || !isfinite(divX)) return 0.0;
    double before = 0.0;
    for (int i = 0; i < wv->n; i++) if (restX[i] < divX) before += (isfinite(w[i]) && w[i] > 0 ? w[i] : 0.0) * (wv->scale[i] - 1.0);
    return before - wv->left;
}

// The transform each item gets, as CGAffineTransformMake(a, b, c, d, tx, ty) takes it: scaled about its centre by s AND its centre moved by
// (tx, ty) -- the move is not scaled (CGAffineTransformTranslate(Scale(s, s), tx, ty) would move it by s * tx). Identity when nothing is applied.
static inline void MSBDDockWaveTransform(double s, double tx, double ty, double t[6]) { t[0] = s; t[1] = 0; t[2] = 0; t[3] = s; t[4] = tx; t[5] = ty; }

// The background's frame for a resting frame (x, width) grown by left / right: the platter's own frame never changes.
static inline void MSBDDockWaveWiden(double restX, double restW, double left, double right, double *x, double *width) {
    double l = isfinite(left) && left > 0 ? left : 0.0, r = isfinite(right) && right > 0 ? right : 0.0;
    *x = restX - l; *width = restW + l + r;
}

#endif
