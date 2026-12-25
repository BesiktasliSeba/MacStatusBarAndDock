// DockWave.h -- 1.8.9.7: the Dock's magnification as macOS's Dock does it (
// the solver is the feel model's MSBDFB03SolveDockWave, promoted here). Plain C, no system calls:
// dock/Dock.x feeds it each item's resting centre and drawn picture size in the platter's own space; tools/test-dockwave.sh runs this very code.
// Before: each icon scaled about its own centre (tx = 0, ty = 0): neighbours overlapped once the scale passed pitch / icon width (~1.2-1.35x),
// each icon dipped below its row, the platter and the dividers stayed put while the end icons hung outside it.
// Now, for a cursor at cursorX (platter-local x; the same bell as before: a raised cosine of radius R points around the cursor):
//   scale  s[i] = 1 + (mag - 1) * influence * 0.5 * (1 + cos(pi * d / R)), d = |cursorX - restX[i]| < R (else 1);
//   width  extra[i] = w[i] * (s[i] - 1): what item i grows by; the items part by exactly that, so the gaps between pictures stay as they were;
//   x      tx[i] = (extra of the items before i) + extra[i] / 2 - what the row goes out on the left: the wave parts around the cursor, and nothing
//          jumps as the cursor crosses an item;
//   y      ty[i] = -h[i] * (s[i] - 1) / 2: the picture's bottom stays on its row (it rises from the baseline instead of growing about its centre);
//   platter the background grows on both sides (never the platter's own frame: its hover recognizer and the side Dock's window tiling read it).
// 1.9.1 (381, KT's M2: "the whole Dock shakes"): the bell and totalLeft were taken at points (the bell at each item's centre, totalLeft by the share
// of each PICTURE left of the cursor, which kept the point under the cursor exactly still). Then totalLeft rose while the cursor crossed a picture
// and fell while it crossed the gap after it: the background and every item went back and forth once per icon (4.9 pt on the M2's Dock at
// 1.214x, 13.6 pt on a row of like icons at 2.6x), and at a quick pointer (15-30 pt per frame) the whole row jumped from side to side. Now each
// item owns a SLOT (the row cut halfway between neighbouring items): its bell is the raised cosine's mean over its slot, as a share of that mean
// with the cursor at the item's centre (that item still gets the full magnification), and it counts in totalLeft by the share of its slot's bell
// that lies left of the cursor. Over a row of like icons the growth and its split then hold still while the cursor goes along; the point under the
// cursor slides a little instead (at most a quarter of the largest growth, never off its picture).
// 1.9.5.2 (566, KT: "the dock background still moves with the icons", then "go with mac version of magnification"): the background went out by the
// growth left and right of the cursor, so at each divider both its edges swayed by 1 to 3 pt, and near an end of the Dock the far edge gave way too.
// Now each edge knows only how far the cursor is from ITS end (MSBDDockWaveEdge), as measured on macOS 15.7's Dock: past the bell's reach it stands
// still, out by the most this Dock can grow on a side; within it, it comes in along the bell and is at its resting place with the cursor at that very
// end; the edge at the other end does not move at all. The row fills that background: on each side of the cursor
// that half of the bell reaches just so far that the pictures there grow by what the edge went out (a little further at a divider; the same on a row
// of like icons). So the cursor never leaves its picture, and the gaps stay what they were.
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

// What one Dock's wave can grow to on each side (at its full size), worked out once and kept while the Dock is the same: it does not know the cursor.
typedef struct {
    int n;
    double x[MSBD_DOCK_WAVE_MAX], w[MSBD_DOCK_WAVE_MAX], mag, R, roomL, roomR;   // (the Dock it was worked out for)
    double lo, hi;                                                   // the row's two ends (the outer ends of the first and the last slot)
    double left, right;                                              // how far the background goes out on each side, the cursor away from that end
    double size;                                                     // the magnification it has room for (mag, or less: the same wherever the cursor is)
} MSBDDockWaveEnds;

static inline double MSBDDockWaveClamp(double x, double lo, double hi) { return x < lo ? lo : x > hi ? hi : x; }

// The pointer's side of the wave: how far the bell reaches on either side of the cursor (points), and how quickly the wave follows the cursor and
// comes and goes (seconds). One set for every Dock of ours: the iPad's (dock/Dock.x) and the one the iPadOS 15 desktop draws on an external
// display (statusbar/Ext15Desktop.m).
#define MSBD_DOCK_WAVE_RANGE     180.0
#define MSBD_DOCK_WAVE_REACH     2.5     // at a divider either half of the bell may reach up to this many times as far, or as near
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

// Item i's slot: halfway to each neighbour; an end item's reaches as far out as in, a lone item's is its picture.
static inline void MSBDDockWaveSlot(int n, const double *restX, double wi, int i, double *lo, double *hi) {
    double inL = i > 0 ? 0.5 * (restX[i] - restX[i - 1]) : -1.0, inR = i + 1 < n ? 0.5 * (restX[i + 1] - restX[i]) : -1.0;
    if (inL < 0.0) inL = inR >= 0.0 ? inR : 0.5 * wi;
    if (inR < 0.0) inR = inL;
    *lo = restX[i] - (inL > 0.5 ? inL : 0.5); *hi = restX[i] + (inR > 0.5 ? inR : 0.5);
}
// What grows on one side of the cursor (side -1: left of it, 1: right of it) at the wave's full size, the bell reaching R points there: part[i], the
// points of width item i gains from its slot's share of that half of the bell; the sum is returned.
static inline double MSBDDockWaveSide(int n, const double *restX, const double *w, double cursorX, double mag, double R, int side, double *part) {
    double sum = 0.0;
    for (int i = 0; i < n; i++) {
        double wi = isfinite(w[i]) && w[i] > 0 ? w[i] : 0.0, lo, hi;
        MSBDDockWaveSlot(n, restX, wi, i, &lo, &hi);
        double a = lo - cursorX, b = hi - cursorX, full = MSBDDockWaveBellMass(lo - restX[i], hi - restX[i], R);
        double mass = side < 0 ? MSBDDockWaveBellMass(a, b < 0.0 ? b : 0.0, R) : MSBDDockWaveBellMass(a > 0.0 ? a : 0.0, b, R);
        part[i] = full > 0.0 ? wi * (mag - 1.0) * mass / full : 0.0;
        sum += part[i];
    }
    return sum;
}
// The same with that half of the bell reaching just so far that the growth there is `want`, to MSBD_DOCK_WAVE_FINE points (as far or as near as it may go
// when even that is not enough). False position from R: 3 to 5 steps, none on a row of like icons, and the last one is what the caller gets.
#define MSBD_DOCK_WAVE_FINE 0.001
static inline double MSBDDockWaveSideOf(int n, const double *restX, const double *w, double cursorX, double mag, double R, int side, double want, double *part) {
    double got = MSBDDockWaveSide(n, restX, w, cursorX, mag, R, side, part), miss = got - want;
    if (fabs(miss) <= MSBD_DOCK_WAVE_FINE) return got;
    double a = R, fa = miss, b = miss < 0.0 ? R * MSBD_DOCK_WAVE_REACH : R / MSBD_DOCK_WAVE_REACH, fb;
    got = MSBDDockWaveSide(n, restX, w, cursorX, mag, b, side, part); fb = got - want;
    if ((fa < 0.0) == (fb < 0.0)) return got;
    int last = 0;
    for (int k = 0; k < 16 && fabs(got - want) > MSBD_DOCK_WAVE_FINE; k++) {
        double m = (a * fb - b * fa) / (fb - fa), f;
        got = MSBDDockWaveSide(n, restX, w, cursorX, mag, m, side, part); f = got - want;
        if ((f < 0.0) == (fa < 0.0)) { a = m; fa = f; if (last < 0) fb *= 0.5; last = -1; }
        else                         { b = m; fb = f; if (last > 0) fa *= 0.5; last = 1; }
    }
    return got;
}
static inline double MSBDDockWaveHalf(const double *w, int i) { return isfinite(w[i]) && w[i] > 0 ? 0.5 * w[i] : 0.0; }

// What goes out on each side when there is only so much room: up to `need` in all, what one side has no room for goes out on the other as far as
// there is room there.
static inline void MSBDDockWaveFit(double *left, double *right, double need, double roomL, double roomR) {
    if (*left > roomL) *left = roomL;
    if (*right > roomR) *right = roomR;
    double more = need - *left - *right;
    if (more > 0.0) { double r = roomR - *right < more ? roomR - *right : more; *right += r; more -= r; }
    if (more > 0.0) *left += roomL - *left < more ? roomL - *left : more;
}
// How far out an edge of the background stands, as a share of the most (0 ... 1), the cursor `d` points inside the row's end there: the bell's own sum
// from that end to the cursor. macOS's Dock (15.7, 164 pt of growth) follows the same line to 4 hundredths: tools/test-dockwave.c holds its measured places.
static inline double MSBDDockWaveEdge(double d, double R) { return d <= 0.0 ? 0.0 : d >= R ? 1.0 : d / R + sin(M_PI * d / R) / M_PI; }

// The ends for this Dock: kept when it is the same as last time to 0.01 pt (so nothing that is measured again under a resting or moving cursor can
// move the background either), worked out again when it is another. The inputs as MSBDDockWaveSolve checked them.
static inline void MSBDDockWaveEndsFor(MSBDDockWaveEnds *e, int n, const double *restX, const double *w, double mag, double R, double rl, double rr) {
    int same = e->n == n && e->mag == mag && e->R == R && (e->roomL == rl || fabs(e->roomL - rl) < 0.01) && (e->roomR == rr || fabs(e->roomR - rr) < 0.01);
    for (int i = 0; same && i < n; i++) same = fabs(e->x[i] - restX[i]) < 0.01 && fabs(e->w[i] - 2.0 * MSBDDockWaveHalf(w, i)) < 0.01;
    if (same) return;
    e->n = n; e->mag = mag; e->R = R; e->roomL = rl; e->roomR = rr;
    double part[MSBD_DOCK_WAVE_MAX], lo, hi, mostL = 0.0, mostR = 0.0;
    for (int i = 0; i < n; i++) {
        e->x[i] = restX[i]; e->w[i] = 2.0 * MSBDDockWaveHalf(w, i);
        MSBDDockWaveSlot(n, restX, e->w[i], i, &lo, &hi);
        if (i == 0) e->lo = lo;
        e->hi = hi;
        for (int k = 0; k <= 16; k++) {   // (the growth is smooth across a slot: 17 places in each find the most of it to a few hundredths of a point)
            double c = lo + (hi - lo) * k / 16.0, l = MSBDDockWaveSide(n, restX, w, c, mag, R, -1, part), r = MSBDDockWaveSide(n, restX, w, c, mag, R, 1, part);
            if (l > mostL) mostL = l;
            if (r > mostR) mostR = r;
        }
    }
    double far = MSBDDockWaveEdge(e->hi - e->lo, R);   // (a Dock shorter than the bell's reach: its edge is still on its way with the cursor at the other end)
    double need = far > 0.0 ? (mostL + mostR) / far : 0.0;
    e->left = far > 0.0 ? mostL / far : 0.0; e->right = need - e->left;
    MSBDDockWaveFit(&e->left, &e->right, need, rl, rr);
    e->size = need > 0.0 ? 1.0 + (mag - 1.0) * MSBDDockWaveClamp((e->left + e->right) / need, 0.0, 1.0) : 1.0;
}

// The items sorted by restX (left to right in the platter's space), their drawn picture sizes w x h (h: twice the picture's bottom below the
// item's centre, = its height when centred); R the bell's radius in points. roomLeft / roomRight: how far the Dock may grow on each side before
// the screen's edge (INFINITY: no limit). A Dock that would grow past one edge goes out further at the other one, and one that would not fit even so is magnified less, by the same wherever the cursor is, just enough to fit.
// ends: where the caller keeps this Dock's ends from frame to frame (NULL: worked out for this call alone).
// An item list that cannot be solved (none, too many, not sorted, nothing magnified) gives scale 1 and no movement for every item.
static inline void MSBDDockWaveSolve(int n, const double *restX, const double *w, const double *h, double cursorX, double maxMag,
                                     double influence, double R, double roomLeft, double roomRight, MSBDDockWaveEnds *ends, MSBDDockWave *out) {
    memset(out, 0, sizeof *out);
    if (n <= 0 || n > MSBD_DOCK_WAVE_MAX || !restX || !w || !h) return;
    out->n = n;
    for (int i = 0; i < n; i++) out->scale[i] = 1.0;
    double inf = isfinite(influence) ? MSBDDockWaveClamp(influence, 0.0, 1.0) : 0.0;
    double mag = isfinite(maxMag) ? MSBDDockWaveClamp(maxMag, 1.0, 4.0) : 1.0;
    if (inf <= 0.0 || mag <= 1.0001 || !isfinite(cursorX) || !isfinite(R) || R <= 1.0) return;
    for (int i = 0; i < n; i++) if (!isfinite(restX[i]) || (i && !(restX[i] >= restX[i - 1]))) return;   // (not sorted: left untouched rather than scrambled)
    double rl = isnan(roomLeft) ? INFINITY : roomLeft > 0 ? roomLeft : 0.0, rr = isnan(roomRight) ? INFINITY : roomRight > 0 ? roomRight : 0.0;
    MSBDDockWaveEnds once;
    if (!ends) { once.n = 0; ends = &once; }
    MSBDDockWaveEndsFor(ends, n, restX, w, mag, R, rl, rr);
    double at = MSBDDockWaveClamp(cursorX, ends->lo, ends->hi), extra[MSBD_DOCK_WAVE_MAX], more[MSBD_DOCK_WAVE_MAX];
    double goL = ends->left * MSBDDockWaveEdge(at - ends->lo, R), goR = ends->right * MSBDDockWaveEdge(ends->hi - at, R);
    double gotL = MSBDDockWaveSideOf(n, restX, w, at, ends->size, R, -1, goL, extra), gotR = MSBDDockWaveSideOf(n, restX, w, at, ends->size, R, 1, goR, more);
    double all = gotL + gotR, k = all > goL + goR && all > 0.0 ? (goL + goR) / all : 1.0;   // (more than fits even so: every item's growth scaled down alike)
    for (int i = 0; i < n; i++) { extra[i] = k * (extra[i] + more[i]); out->scale[i] = extra[i] > 0.0 ? 1.0 + extra[i] / w[i] : 1.0; }
    // The row goes out on each side by what grew there, so the cursor stays on its picture; an edge of the background waits for it where the pictures
    // on that side cannot grow by all of it (one picture alone between that end and a divider the cursor is crossing).
    double rowL = k < 1.0 ? goL : fmin(fmax(gotL, all - goR), goL), rowR = k * all - rowL, prefix = -rowL;
    if (goL - rowL > MSBD_DOCK_WAVE_FINE) goL = rowL;
    if (goR - rowR > MSBD_DOCK_WAVE_FINE) goR = rowR;
    out->left = inf * goL; out->right = inf * goR;
    for (int i = 0; i < n; i++) {
        double hi = isfinite(h[i]) && h[i] > 0 ? h[i] : 0.0;
        out->tx[i] = inf * (prefix + 0.5 * extra[i]);
        out->scale[i] = 1.0 + inf * (out->scale[i] - 1.0);   // (coming and going: all of it in step, so what holds at rest and at full size holds between)
        out->ty[i] = -0.5 * hi * (out->scale[i] - 1.0);
        prefix += extra[i];
    }
}

// A divider resting at divX: moved as the middle of the gap it stands in (by place, not by order: the same in a right-to-left Dock); past the last
// item or before the first, along with that one's edge.
static inline double MSBDDockWaveDividerTx(const MSBDDockWave *wv, const double *restX, const double *w, double divX) {
    if (!wv || wv->n <= 0 || !restX || !w || !isfinite(divX)) return 0.0;
    int j = 0;
    while (j < wv->n && restX[j] < divX) j++;   // (the first item after it)
    double before = 0.0, after = 0.0;
    if (j > 0) before = wv->tx[j - 1] + MSBDDockWaveHalf(w, j - 1) * (wv->scale[j - 1] - 1.0);
    if (j < wv->n) after = wv->tx[j] - MSBDDockWaveHalf(w, j) * (wv->scale[j] - 1.0);
    return j == 0 ? after : j == wv->n ? before : 0.5 * (before + after);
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
