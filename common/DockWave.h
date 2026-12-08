// DockWave.h -- 1.8.9.7: the Dock's magnification as macOS's Dock does it (
// the solver is the feel model's MSBDFB03SolveDockWave, promoted here). Plain C, no system calls:
// dock/Dock.x feeds it each item's resting centre and drawn picture size in the platter's own space; tools/test-dockwave.sh runs this very code.
// Before: each icon scaled about its own centre (tx = 0, ty = 0): neighbours overlapped once the scale passed pitch / icon width (~1.2-1.35x),
// each icon dipped below its row, the platter and the dividers stayed put while the end icons hung outside it.
// Now, for a cursor at cursorX (platter-local x; the same bell as before: a raised cosine of radius R points around the cursor):
//   scale  s[i] = 1 + (mag - 1) * influence * 0.5 * (1 + cos(pi * d / R)), d = |cursorX - restX[i]| < R (else 1);
//   width  extra[i] = w[i] * (s[i] - 1): what item i grows by; the items part by exactly that, so the gaps between pictures stay as they were;
//   x      tx[i] = (extra of the items before i) + extra[i] / 2 - totalLeft, where totalLeft = the growth that lies left of the cursor (each item
//          counted by the share of its span left of the cursor): the point under the cursor stays under it (a fixed point), the wave parts
//          around it, and nothing jumps as the cursor crosses an item;
//   y      ty[i] = -h[i] * (s[i] - 1) / 2: the picture's bottom stays on its row (it rises from the baseline instead of growing about its centre);
//   platter the background grows by totalLeft on the left and the rest on the right (never the platter's own frame: its hover recognizer and the
//          side Dock's window tiling read that frame).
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
        double d = fabs(cursorX - restX[i]);
        double bell = d < R ? 0.5 * (1.0 + cos(M_PI * d / R)) : 0.0;
        double s = 1.0 + (mag - 1.0) * inf * bell;
        double wi = isfinite(w[i]) && w[i] > 0 ? w[i] : 0.0;
        out->scale[i] = s;
        extra[i] = wi * (s - 1.0);
        totalAll += extra[i];
        double half = 0.5 * (wi > 1.0 ? wi : 1.0);
        double u = MSBDDockWaveClamp((cursorX - (restX[i] - half)) / (2.0 * half), 0.0, 1.0);   // (the share of the item left of the cursor)
        totalLeft += u * extra[i];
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
