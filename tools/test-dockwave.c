// test-dockwave.c -- Mac test of 1.8.9.7, the Dock magnification's wave: common/DockWave.h, the very code Dock.x runs every frame.
// tools/test-dockwave.sh builds it on the header as it is and on made-to-fail copies (each must fail here).
// A Dock of n items (pictures w x h, the same gap between pictures) swept by the cursor in 0.5 pt steps from before its first item to past its last:
//   the gaps between pictures stay what they were (no overlap), every picture's bottom stays on its row, the cursor stays on its picture
//   (Finder at the start and the Trash at the end included), nothing jumps between two steps, the dividers stay centred in their gaps, a right-to-left
//   Dock is the mirror image, a side Dock grows inward, a Dock with little room to the screen's edges stays inside it; what cannot be solved is left
//   untouched.
// 1.9.1 (381): the point under the cursor may slide a little (never off its picture) so that the row holds still: over a row of like icons the
//   background and the items far from the cursor do not go back and forth as the cursor crosses pictures and gaps, and the M2's own Dock (from
//   KT's recording) does not jump from side to side at KT's pointer speed.
// 1.9.5.2 (566): the background's edges as macOS's Dock moves them (measured on 15.7, the table below): away from an end of the Dock that end's edge does
//   not move at all (0.0 pt, dividers included); within the bell's reach of it, it comes in along the measured line and is at its resting place at the
//   very end; the pictures stay inside the background and reach its edges, the cursor stays on its picture and a tap opens that one; it comes and goes
//   in step with the wave. On rows of like icons, the M2's Dock, a 12.9-inch iPad's, very short Docks and 240 more with dividers anywhere.
#include <stdio.h>
#include <math.h>
#include <CoreGraphics/CoreGraphics.h>
#include "../common/DockSide.h"
#include "../common/DockHit.h"
#ifndef DOCKWAVE_HEADER
#define DOCKWAVE_HEADER "../common/DockWave.h"
#endif
#include DOCKWAVE_HEADER

static int checks = 0, fails = 0;
#ifndef STOP_AT_FIRST
#define STOP_AT_FIRST 0   // (1: the made-to-fail copies, which are caught by their first failure)
#endif
#define CHECK(cond, ...) do { checks++; if (!(cond)) { if (fails < 10) { printf("FAIL  "); printf(__VA_ARGS__); printf("\n"); } fails++; if (STOP_AT_FIRST) return 1; } } while (0)

typedef struct { int n; double x[MSBD_DOCK_WAVE_MAX], w[MSBD_DOCK_WAVE_MAX], h[MSBD_DOCK_WAVE_MAX], gap; } Dock;

// n items left to right from x0; the first (Finder) and the last (the Trash) drawn a little smaller and larger than the apps
static void make(Dock *d, int n, double w, double gap, double x0) {
    d->n = n; d->gap = gap;
    double left = x0;
    for (int i = 0; i < n; i++) {
        double wi = i == 0 ? w - 4.0 : i == n - 1 ? w + 4.0 : w;
        d->w[i] = wi; d->h[i] = wi;
        d->x[i] = left + wi / 2.0;
        left += wi + gap;
    }
}
static double restL(const Dock *d, int i) { return d->x[i] - d->w[i] / 2.0; }
static double restR(const Dock *d, int i) { return d->x[i] + d->w[i] / 2.0; }
static double newL(const Dock *d, const MSBDDockWave *v, int i) { return d->x[i] + v->tx[i] - d->w[i] * v->scale[i] / 2.0; }
static double newR(const Dock *d, const MSBDDockWave *v, int i) { return d->x[i] + v->tx[i] + d->w[i] * v->scale[i] / 2.0; }

// Where the content that rested at c shows now.
static double mapped(const Dock *d, const MSBDDockWave *v, double c) {
    int n = d->n;
    if (c < restL(d, 0)) return newL(d, v, 0) - (restL(d, 0) - c);
    for (int i = 0; i < n; i++) {
        if (c <= restR(d, i)) {
            if (c >= restL(d, i)) return newL(d, v, i) + (c - restL(d, i)) * v->scale[i];
            return newR(d, v, i - 1) + (c - restR(d, i - 1));   // (in the gap before item i)
        }
    }
    return newR(d, v, n - 1) + (c - restR(d, n - 1));
}

// The raised cosine summed from an end (0) to its reach (1): 0 ... 1.
static double bellSum(double t) { return t <= 0.0 ? 0.0 : t >= 1.0 ? 1.0 : t + sin(M_PI * t) / M_PI; }

// fixedPoint: there is as much room on one side as on the other (what is asked of the cursor only holds then). wait: by how much the near edge may stand
// short of the bell's line, waiting for the first or the last picture where that one cannot grow by all of it (0 on a row of like pictures).
static int quiet = 0; static double sweepStep = 0.5;
static int sweep(const char *name, const Dock *d, double mag, double R, double roomL, double roomR, int fixedPoint, double wait) {
    int n = d->n;
    double lo = restL(d, 0) - 40.0, hi = restR(d, n - 1) + 40.0;
    MSBDDockWave prev; int have = 0;
    MSBDDockWaveEnds ends = { 0 };   // (kept over the sweep, as the Docks keep theirs)
    double worstGap = 0, worstBase = 0, worstFix = 0, worstOut = 0, worstJump = 0, worstDiv = 0, peak = 1.0, worstOff = 0, mostExtra = 0;
    double far = 0, edge = 0, waits = 0, edgeBack = 0, worstFill = 0, worstStep = 0, midFar = 0;
    double pitch = n > 1 ? (d->x[n - 1] - d->x[0]) / (n - 1) : 0.0, midLo = d->x[0] + R + pitch, midHi = d->x[n - 1] - R - pitch;
    int wrongTap = 0;
    // the row's two ends: half a gap outside its first and last picture (an only picture: that picture)
    double endL = n > 1 ? d->x[0] - (d->x[1] - d->x[0]) / 2.0 : restL(d, 0), endR = n > 1 ? d->x[n - 1] + (d->x[n - 1] - d->x[n - 2]) / 2.0 : restR(d, 0);
    int even = n > 3;   // (a row of like icons: the same pitch between all but the end items)
    for (int i = 1; i + 2 < n; i++) if (fabs((d->x[i + 1] - d->x[i]) - (d->x[2] - d->x[1])) > 1e-9 || fabs(d->w[i] - d->w[1]) > 1e-9) even = 0;
    for (double c = lo; c <= hi; c += sweepStep) {
        MSBDDockWave v;
        MSBDDockWaveSolve(n, d->x, d->w, d->h, c, mag, 1.0, R, roomL, roomR, &ends, &v);
        for (int i = 0; i < n; i++) if (v.scale[i] > peak) peak = v.scale[i];
        for (int i = 0; i + 1 < n; i++) worstGap = fmax(worstGap, fabs((newL(d, &v, i + 1) - newR(d, &v, i)) - (restL(d, i + 1) - restR(d, i))));
        for (int i = 0; i < n; i++) worstBase = fmax(worstBase, fabs((v.ty[i] + d->h[i] * v.scale[i] / 2.0) - d->h[i] / 2.0));
        MSBDDockPic pic[MSBD_DOCK_WAVE_MAX];
        for (int i = 0; i < n; i++) pic[i] = (MSBDDockPic){ newL(d, &v, i), newR(d, &v, i), 0.0, 1.0 };
        for (int i = 0; i < n; i++) {
            mostExtra = fmax(mostExtra, d->w[i] * (v.scale[i] - 1.0));
            if (fixedPoint && c > restL(d, i) + 0.5 && c < restR(d, i) - 0.5) {
                worstOff = fmax(worstOff, fmax(newL(d, &v, i) - c, c - newR(d, &v, i)));   // (> 0: the cursor is off the picture it rested on)
                if (MSBDDockHitNearest(n, pic, c) != i) wrongTap++;   // (DockHit.h, as Dock.x asks it)
            }
        }
        if (even && c >= midLo && c <= midHi) {
            if (fixedPoint) worstFix = fmax(worstFix, fabs(mapped(d, &v, c) - c));
            for (int i = 0; i < n; i++) if (fabs(c - d->x[i]) > R + pitch) midFar = fmax(midFar, v.scale[i] - 1.0);   // (the bell reaches further near the Dock's ends only)
        }
        // the background: an edge whose end is out of the bell's reach stands still, all the way out; the other one comes in along the bell, to rest
        if (c >= endL + R) far = fmax(far, fabs(v.left - ends.left));
        if (c <= endR - R) far = fmax(far, fabs(v.right - ends.right));
        double on = fmin(fmax(c, endL), endR), nearL = ends.left * bellSum((on - endL) / R), nearR = ends.right * bellSum((endR - on) / R);
        edge = fmax(edge, fmax(v.left - nearL, v.right - nearR)); waits = fmax(waits, fmax(nearL - v.left, nearR - v.right));
        if (have) edgeBack = fmax(edgeBack, fmax(prev.left - v.left, v.right - prev.right));   // (as the cursor goes on neither turns back)
        CHECK((c > endL || v.left == 0.0) && (c < endR || v.right == 0.0), "%s: cursor %.1f, at an end of the Dock: the edge there is %.3f / %.3f pt out, not at rest", name, c, v.left, v.right);
        double inL = newL(d, &v, 0) - (restL(d, 0) - v.left), inR = (restR(d, n - 1) + v.right) - newR(d, &v, n - 1);   // (how far short of the background's edges the row stops)
        worstOut = fmax(worstOut, fmax(-inL, -inR)); worstFill = fmax(worstFill, fmax(inL, inR));
        CHECK(v.left <= roomL + 1e-9 && v.right <= roomR + 1e-9, "%s: cursor %.1f: the background grows %.3f / %.3f past the room %.1f / %.1f", name, c, v.left, v.right, roomL, roomR);
        for (int k = 0; k + 1 < n; k++) {   // (a divider in each gap)
            double div = (restR(d, k) + restL(d, k + 1)) / 2.0;
            double now = div + MSBDDockWaveDividerTx(&v, d->x, d->w, div);
            worstDiv = fmax(worstDiv, fabs(now - (newR(d, &v, k) + newL(d, &v, k + 1)) / 2.0));
        }
        // coming and going: everything in step with the wave, whatever the cursor (looked at every 4 pt)
        if (fmod(c - lo, 4.0) == 0.0) for (double inf = 0.25; inf < 1.0; inf += 0.25) {
            MSBDDockWave q; MSBDDockWaveSolve(n, d->x, d->w, d->h, c, mag, inf, R, roomL, roomR, &ends, &q);
            worstStep = fmax(worstStep, fmax(fabs(q.left - inf * v.left), fabs(q.right - inf * v.right)));
            for (int i = 0; i < n; i++) worstStep = fmax(worstStep, fmax(fabs(q.tx[i] - inf * v.tx[i]), fabs((q.scale[i] - 1.0) - inf * (v.scale[i] - 1.0))));
        }
        if (have) for (int i = 0; i < n; i++) worstJump = fmax(worstJump, fmax(fabs(v.tx[i] - prev.tx[i]), fabs(v.ty[i] - prev.ty[i])));
        prev = v; have = 1;
    }
    CHECK(far == 0.0 || endR - endL < 1.5 * R, "%s: an edge of the background moved %.3f pt with the cursor nowhere near that end of the Dock (it must hold still)", name, far);
    CHECK(edge < 0.003, "%s: near an end the background's edge stands %.3f pt further out than the bell's line", name, edge);
    CHECK(waits < 0.003 + wait, "%s: near an end the background's edge stands %.3f pt short of the bell's line", name, waits);
    CHECK(edgeBack < 0.003, "%s: an edge of the background turned back by %.3f pt while the cursor went on", name, edgeBack);
    CHECK(worstOut < 0.003, "%s: a picture stands %.3f pt outside the background", name, worstOut);
    CHECK(worstFill < 0.003, "%s: the row stops %.3f pt short of the background (an empty end)", name, worstFill);
    CHECK(worstGap < 1e-9, "%s: the gap between two pictures changed by %.6f pt (pictures overlap or drift apart)", name, worstGap);
    CHECK(!fixedPoint || midFar < 0.01 * (mag - 1.0), "%s: in the middle of a row of like icons a picture out of the wave's reach has grown to %.4fx", name, 1.0 + midFar);
    CHECK(worstBase < 1e-9, "%s: a picture's bottom left its row by %.6f pt", name, worstBase);
    CHECK(worstFix <= 0.25 * mostExtra + 1e-9, "%s: the point under the cursor slid by %.3f pt (more than a quarter of the largest growth, %.3f pt)", name, worstFix, mostExtra);
    CHECK(worstOff <= 0.0, "%s: the cursor ended up %.3f pt off the picture it rested on", name, worstOff);
    CHECK(wrongTap == 0, "%s: at %d places a tap would open the picture beside the one the cursor rested on", name, wrongTap);
    CHECK(worstJump < 6.0 * sweepStep, "%s: an item jumped %.3f pt between two %.1f pt cursor steps", name, worstJump, sweepStep);
    CHECK(worstDiv < 1e-9, "%s: a divider is %.6f pt off its gap's centre", name, worstDiv);
    CHECK(worstStep < 1e-9, "%s: half way in or out something is %.6f pt out of step with the wave", name, worstStep);
    if (fixedPoint) CHECK(peak >= 1.0 + 0.95 * (ends.size - 1.0) && peak < 1.0 + 1.03 * (mag - 1.0), "%s: the peak scale is %.3f at %.2fx (room for %.2fx)", name, peak, mag, ends.size);
    CHECK(ends.size == mag || ends.left + ends.right > roomL + roomR - 0.001, "%s: magnified less (%.3fx) with room to spare", name, ends.size);
    if (!quiet) printf("  %-34s edges out %.1f / %.1f; away from them moved %.3f, short of the line near them %.3f  row short of them %.3f  largest step %.3f pt  peak %.3fx\n", name, ends.left, ends.right, far, waits, worstFill, worstJump, peak);
    return 0;
}

// 381 (KT's M2, 16.6, Stage Manager): "the whole Dock shakes" while the pointer moves over it. The M2's own Dock from KT's recording (1920 px
// for its 1194 pt): 16 pictures of 84 px (52.2 pt), 108 px (67.1 pt) apart; a divider after the 12th (132 px, 82.0 pt) and after the 14th
// (134.5 px, 83.5 pt: the recent apps, then Downloads and the Trash); KT's magnification 1.214; 28.5 pt to each screen edge. The wave before
// 1.9.1 kept the point under the cursor exactly still, so the growth left of the cursor rose while the cursor crossed a picture and fell while it
// crossed a gap: the background and every item went back and forth once per icon (4.9 pt here), and at KT's pointer speed (the recording: 30-60
// pt per 60 Hz frame, 15-30 pt per 120 Hz frame) the whole row jumped from side to side.
static void makeM2(Dock *d) {
    d->n = 16; d->gap = 67.1 - 52.2;
    double x = 40.0;
    for (int i = 0; i < 16; i++) { d->w[i] = 52.2; d->h[i] = 52.2; d->x[i] = x; x += i == 11 ? 82.0 : i == 13 ? 83.5 : 67.1; }
}
// A long Dock on iPadOS 18 (KT, 24 Dec: "the dock background still moves with the icons"): 1202.5 pt, 17 pictures, a divider after the 13th and the
// 15th, KT's 1.469x, 80 / 79.5 pt to the screen's edges. Before 1.9.5.2 both edges of its background slid 33.2 pt as the pointer went along it.
static void makeLong(Dock *d) {
    d->n = 17;
    double w = 52.2, pitch = (1202.5 - 2 * 13.0 - w - 2 * 15.0) / 16.0, x = 13.0 + w / 2.0;
    d->gap = pitch - w;
    for (int i = 0; i < 17; i++) { d->w[i] = d->h[i] = w; d->x[i] = x; x += pitch + (i == 12 || i == 14 ? 15.0 : 0.0); }
}
static int sway(const char *name, const Dock *d, double mag, double R, double roomL, double roomR) {
    int n = d->n;
    MSBDDockWaveEnds ends = { 0 };
    double high[MSBD_DOCK_WAVE_MAX], back = 0, edge = 0;
    for (int i = 0; i < n; i++) high[i] = -INFINITY;
    for (double c = d->x[0]; c <= d->x[n - 1]; c += 0.25) {   // (slowly: no picture may go back while the cursor goes on)
        MSBDDockWave v; MSBDDockWaveSolve(n, d->x, d->w, d->h, c, mag, 1.0, R, roomL, roomR, &ends, &v);
        for (int i = 0; i < n; i++) { high[i] = fmax(high[i], -v.tx[i]); back = fmax(back, high[i] + v.tx[i]); }
        if (c >= d->x[0] + R) edge = fmax(edge, fabs(v.left - ends.left));
        if (c <= d->x[n - 1] - R) edge = fmax(edge, fabs(v.right - ends.right));
    }
    CHECK(edge == 0.0, "%s: moved slowly, an edge of the background moved %.3f pt with the cursor away from that end", name, edge);
    CHECK(back < 2.0, "%s: moved slowly, a picture went back %.3f pt while the cursor went on", name, back);
    int jumps = 0; double worstJump = 0, worstTurn = 0; double steps[3] = { 15.0, 22.5, 30.0 };
    for (int k = 0; k < 3; k++) for (double off = 0.0; off < steps[k]; off += steps[k] / 8.0) {   // (at KT's speeds, from 8 starts each)
        double prev[MSBD_DOCK_WAVE_MAX], last[MSBD_DOCK_WAVE_MAX]; int have = 0;
        for (double c = d->x[0] + off; c <= d->x[n - 1]; c += steps[k]) {   // (the cursor over the icons, Finder to the Trash)
            MSBDDockWave v; MSBDDockWaveSolve(n, d->x, d->w, d->h, c, mag, 1.0, R, roomL, roomR, &ends, &v);
            for (int i = 0; i < n; i++) {
                double dl = have ? v.tx[i] - prev[i] : 0.0;
                int far = i == 0 || i == n - 1 || fabs(d->x[i] - c) > R + steps[k];   // (away from the cursor nothing may turn; under the wave a picture that was pushed aside may settle a little)
                if (have > 1 && last[i] * dl < 0) {   // (one frame this way, the next that way)
                    double turn = fmin(fabs(dl), fabs(last[i]));
                    if (!far) worstTurn = fmax(worstTurn, turn);
                    else if (turn > 0.3 * fmax(1.0, (mag - 1.0) / 0.22)) {   // (0.3 pt at the M2's 1.22x, as 381 measured it; in proportion at more)
                        jumps++; worstJump = fmax(worstJump, fabs(dl - last[i]));
                    }
                }
                last[i] = dl; prev[i] = v.tx[i];
            }
            have++;
        }
    }
    CHECK(jumps == 0, "%s: at 15-30 pt per frame a picture went one way and straight back %d times (up to %.2f pt: the row jumps from side to side)", name, jumps, worstJump);
    CHECK(worstTurn < 1.0, "%s: at 15-30 pt per frame a picture under the wave turned back by %.2f pt", name, worstTurn);
    printf("  %-34s slow: edges %.3f pt, a picture back %.3f pt at most; fast: %d jumps back (largest %.2f pt), under the wave %.2f pt back\n", name, edge, back, jumps, worstJump, worstTurn);
    return 0;
}

#define RUN(call) do { if ((call) && STOP_AT_FIRST) return 1; } while (0)
// macOS 15.7.7's own Dock, measured 24 Dec 2026 (a pointer from one end to the other in 12 pt steps, its positions through Accessibility): 45.5 pt
// tiles at 130 pt, 164 pt of growth on a side. How far each edge was out, the pointer that many points inside that end of the Dock. All the while the
// other edge stood still, and with the pointer further in than this neither moved, over both dividers too.
static const double kMac[2][13][2] = {
    { {6, 7}, {18, 29}, {30, 51}, {42, 72}, {54, 92}, {66, 109}, {78, 125}, {90, 138}, {102, 149}, {114, 157}, {126, 162}, {138, 164}, {150, 164} },
    { {4, 3}, {16, 26}, {28, 48}, {40, 69}, {52, 88}, {64, 107}, {76, 123}, {88, 136}, {100, 147}, {112, 156}, {124, 161}, {136, 164}, {148, 164} } };
static int likeTheMac(const char *name, const Dock *d, double mag, double R, double roomL, double roomR, double *most) {
    int n = d->n; MSBDDockWaveEnds e = { 0 }; MSBDDockWave v; double worst = 0, at = 0, other = 0;
    double endL = d->x[0] - (d->x[1] - d->x[0]) / 2.0, endR = d->x[n - 1] + (d->x[n - 1] - d->x[n - 2]) / 2.0;
    for (int side = 0; side < 2; side++) for (int k = 0; k < 13; k++) {
        double in = kMac[side][k][0], mac = kMac[side][k][1] / 164.0;
        MSBDDockWaveSolve(n, d->x, d->w, d->h, side ? endR - in : endL + in, mag, 1.0, R, roomL, roomR, &e, &v);
        double off = (side ? v.right / e.right : v.left / e.left) - mac;
        if (fabs(off) > fabs(worst)) { worst = off; at = in; }
        other = fmax(other, side ? fabs(v.left - e.left) : fabs(v.right - e.right));
    }
    CHECK(fabs(worst) < 0.04, "%s: with the cursor %.0f pt inside an end, that edge is %.3f of the way off where the Mac's stands", name, at, worst);
    CHECK(other == 0.0, "%s: the edge at the other end moved %.3f pt (the Mac's holds still)", name, other);
    printf("  %-34s the edge against the Mac's: %.1f %% of its way off at most (%.0f pt in), the other edge moved %.3f\n", name, 100.0 * worst, at, other);
    *most = e.left;
    return 0;
}
int main(void) {
    Dock d;
    const double R = 180.0;   // (Dock.x's kRange)
    int sizes[3] = { 12, 20, 30 };
    double mags[2] = { 2.6, 3.0 };
    for (int a = 0; a < 3; a++) for (int b = 0; b < 2; b++) {
        char name[64]; snprintf(name, sizeof name, "%d items at %.1fx", sizes[a], mags[b]);
        make(&d, sizes[a], 60.0, 10.0, 20.0);
        RUN(sweep(name, &d, mags[b], R, INFINITY, INFINITY, 1, 2.1 * (mags[b] - 1.0)));
    }
    make(&d, 14, 41.65, 8.0, 0.0);   // (a small Icon Size on 15 / 16: the drawn 41.65 pt pictures, not the 76 pt views)
    RUN(sweep("14 small pictures at 2.2x", &d, 2.2, R, INFINITY, INFINITY, 1, 2.1 * (2.2 - 1.0)));

    // 381: KT's M2
    makeM2(&d);
    RUN(sway("M2's Dock at 1.214x (381)", &d, 1.214, R, 28.5, 28.5));
    RUN(sway("M2's Dock at 1.22x, no edge (381)", &d, 1.22, R, INFINITY, INFINITY));
    RUN(sweep("M2's Dock at 1.214x (381)", &d, 1.214, R, 28.5, 28.5, 1, 0.0));
    RUN(sweep("M2's Dock at 1.469x (no room for all)", &d, 1.469, R, 28.5, 28.5, 1, 0.0));
    RUN(sweep("M2's Dock at 2.5x, no edge (381)", &d, 2.5, R, INFINITY, INFINITY, 1, 0.0));
    RUN(sweep("M2's Dock at 1.214x, no edge", &d, 1.214, R, INFINITY, INFINITY, 1, 0.0));

    // 566: the long one
    makeLong(&d);
    RUN(sway("long Dock at 1.469x (566)", &d, 1.469, R, 80.0, 79.5));
    RUN(sweep("long Dock at 1.469x (566)", &d, 1.469, R, 80.0, 79.5, 1, 0.0));
    {   // the Mac's line, on that Dock and on one like the Mac's own (29 tiles of 45.5 pt side by side, two dividers of 20 pt)
        double most; Dock m; m.n = 29; m.gap = 0.0;
        RUN(likeTheMac("long Dock against the Mac's", &d, 1.469, R, 80.0, 79.5, &most));
        for (int i = 0; i < 29; i++) { m.w[i] = m.h[i] = 45.5; m.x[i] = 60.0 + 45.5 * i + (i > 24 ? 20.0 : 0.0) + (i > 26 ? 20.0 : 0.0); }
        RUN(likeTheMac("the Mac's own Dock", &m, 130.0 / 45.5, R, INFINITY, INFINITY, &most));
        CHECK(fabs(most - 164.0) < 6.0, "the Mac's own Dock goes out %.1f pt on a side here, 164 there", most);
    }
    {
        MSBDDockWave v; MSBDDockWaveEnds e = { 0 };
        MSBDDockWaveSolve(d.n, d.x, d.w, d.h, 600.0, 1.469, 1.0, R, 80.0, 79.5, &e, &v);
        // the ends are kept: what is measured again a hair off does not move them, another Dock or amount gets its own
        double l = e.left, r = e.right; Dock j = d;
        for (int i = 0; i < j.n; i++) { j.x[i] += i % 2 ? 0.004 : -0.004; j.w[i] += 0.003; }
        MSBDDockWaveSolve(j.n, j.x, j.w, j.h, 600.0, 1.469, 1.0, R, 80.004, 79.497, &e, &v);
        CHECK(v.left == l && v.right == r, "measured again 0.004 pt off, the background's edges moved %.6f / %.6f pt", v.left - l, v.right - r);
        MSBDDockWaveSolve(d.n, d.x, d.w, d.h, 600.0, 1.469, 1.0, R, 80.0, 79.5, NULL, &v);
        CHECK(fabs(v.left - l) < 1e-9 && fabs(v.right - r) < 1e-9, "worked out for one call alone the edges are elsewhere (%.3f / %.3f, not %.3f / %.3f)", v.left, v.right, l, r);
        MSBDDockWaveSolve(d.n, d.x, d.w, d.h, 600.0, 2.0, 1.0, R, 80.0, 79.5, &e, &v);
        CHECK(v.left > l + 20.0, "another magnification kept the old edges (%.3f)", v.left);
        MSBDDockWaveSolve(d.n, d.x, d.w, d.h, 600.0, 1.469, 1.0, R, 12.0, 79.5, &e, &v);
        CHECK(v.left <= 12.0, "less room on the left kept the old edges (%.3f in 12 pt)", v.left);
        Dock f = d; for (int i = 0; i < f.n; i++) f.w[i] = 30.0;
        MSBDDockWaveSolve(f.n, f.x, f.w, f.h, 600.0, 1.469, 1.0, R, 80.0, 79.5, &e, &v);
        CHECK(v.left < l - 5.0, "smaller pictures kept the old edges (%.3f)", v.left);
        MSBDDockWaveSolve(d.n - 1, d.x, d.w, d.h, 600.0, 1.469, 1.0, R, 80.0, 79.5, &e, &v);
        CHECK(e.n == d.n - 1, "one item less kept the old ends");
    }
    for (int k = 1; k <= 4; k++) { char name[64]; snprintf(name, sizeof name, "%d item%s at 2.0x", k, k == 1 ? "" : "s"); make(&d, k, 60.0, 10.0, 20.0); RUN(sweep(name, &d, 2.0, R, INFINITY, INFINITY, 1, 3.0 * (2.0 - 1.0))); }

    // 240 Docks with a divider or two anywhere, 1 to 24 pictures of 30 to 74 pt, 1.1x to 3x, every third one with little room (always the same 240)
    {
        unsigned seed = 566; quiet = 1; sweepStep = 2.0;
        #define DICE(k) ((int)((seed = seed * 1103515245u + 12345u) >> 16) % (k))
        for (int t = 0; t < 240; t++) {
            int n = 1 + DICE(24), d1 = DICE(n + 1), d2 = DICE(n + 1); double w = 30 + DICE(45), gap = 5 + DICE(16), div = 8 + DICE(23), mag = 1.1 + DICE(190) / 100.0, x = 30.0, room = DICE(3) ? INFINITY : DICE(60);
            d.n = n; d.gap = gap;
            for (int i = 0; i < n; i++) { d.w[i] = d.h[i] = w; d.x[i] = x; x += w + gap + (i + 1 == d1 || i + 1 == d2 ? div : 0.0); }
            char name[120]; snprintf(name, sizeof name, "%d of %.0f pt, %.0f apart, a divider of %.0f after %d and %d, %.2fx, room %.0f", n, w, gap, div, d1, d2, mag, room);
            RUN(sweep(name, &d, mag, R, room, room, 1, INFINITY));
        }
        quiet = 0; sweepStep = 0.5;
        printf("  240 Docks with dividers anywhere\n");
    }

    // little room to the screen's edges: the Dock stays inside it, moved along, and magnified less when it would not fit even so
    make(&d, 30, 60.0, 10.0, 20.0);
    RUN(sweep("30 items, room 25 / 25 pt", &d, 3.0, R, 25.0, 25.0, 1, 2.1 * (3.0 - 1.0)));
    RUN(sweep("30 items, room 10 / 25 pt", &d, 3.0, R, 10.0, 25.0, 0, 2.1 * (3.0 - 1.0)));
    RUN(sweep("30 items, room 0 / plenty", &d, 2.6, R, 0.0, INFINITY, 0, INFINITY));
    make(&d, 12, 60.0, 10.0, 20.0);
    RUN(sweep("12 items, room 300 / 300 (enough)", &d, 2.6, R, 300.0, 300.0, 1, 2.1 * (2.6 - 1.0)));
    {
        MSBDDockWave v; double c = restL(&d, 0) + 1.0;
        MSBDDockWaveSolve(d.n, d.x, d.w, d.h, c, 3.0, 1.0, R, 0.0, INFINITY, NULL, &v);
        CHECK(v.left == 0.0 && newL(&d, &v, 0) >= restL(&d, 0) - 1e-9, "no room on the left: the first picture still went out by %.3f", v.left);
        MSBDDockWaveSolve(d.n, d.x, d.w, d.h, c, 3.0, 1.0, R, 5.0, 5.0, NULL, &v);
        CHECK(v.left + v.right <= 10.0 + 1e-9 && v.scale[0] > 1.0, "no room for all of it: grown %.3f in 10 pt, scale %.3f", v.left + v.right, v.scale[0]);
    }

    // a right-to-left Dock: the same Dock mirrored, the cursor mirrored -- every item's move mirrored
    {
        make(&d, 16, 60.0, 10.0, 20.0);
        Dock m; m.n = d.n; m.gap = d.gap;
        double W = 2000.0;
        for (int i = 0; i < d.n; i++) { int j = d.n - 1 - i; m.x[j] = W - d.x[i]; m.w[j] = d.w[i]; m.h[j] = d.h[i]; }
        double worst = 0; MSBDDockWaveEnds e = { 0 }, em = { 0 };
        for (double c = restL(&d, 0) - 20; c <= restR(&d, d.n - 1) + 20; c += 1.0) {
            MSBDDockWave v, vm;
            MSBDDockWaveSolve(d.n, d.x, d.w, d.h, c, 2.6, 1.0, R, INFINITY, INFINITY, &e, &v);
            MSBDDockWaveSolve(m.n, m.x, m.w, m.h, W - c, 2.6, 1.0, R, INFINITY, INFINITY, &em, &vm);
            for (int i = 0; i < d.n; i++) { int j = d.n - 1 - i; worst = fmax(worst, fabs(vm.tx[j] + v.tx[i]) + fabs(vm.ty[j] - v.ty[i]) + fabs(vm.scale[j] - v.scale[i])); }
            worst = fmax(worst, fabs(vm.left - v.right) + fabs(vm.right - v.left));
        }
        CHECK(worst < 1e-9, "right-to-left: not the mirror image (off by %.6f)", worst);
        printf("  %-34s mirror off by %.1e\n", "right-to-left (mirrored)", worst);
    }

    // side Docks: the host's turn sends the platter's -y into the screen (Left: rightwards, Right: leftwards) and its +x down the screen
    {
        make(&d, 10, 60.0, 10.0, 20.0);
        MSBDDockWave v;
        MSBDDockWaveSolve(d.n, d.x, d.w, d.h, d.x[4] + 7.0, 2.6, 1.0, R, INFINITY, INFINITY, NULL, &v);
        CHECK(v.ty[4] < -1.0, "the magnified picture does not rise (ty %.3f)", v.ty[4]);
        CGPoint inL = CGPointApplyAffineTransform(CGPointMake(0, v.ty[4]), MSBDDockSideHostTransform(MSBDDockLeft));
        CGPoint inR = CGPointApplyAffineTransform(CGPointMake(0, v.ty[4]), MSBDDockSideHostTransform(MSBDDockRight));
        CGPoint inB = CGPointApplyAffineTransform(CGPointMake(0, v.ty[4]), MSBDDockSideHostTransform(MSBDDockBottom));
        CHECK(inL.x > 1.0 && fabs(inL.y) < 1e-9, "Left Dock: the picture grows %.3f along x (inward is +x)", inL.x);
        CHECK(inR.x < -1.0 && fabs(inR.y) < 1e-9, "Right Dock: the picture grows %.3f along x (inward is -x)", inR.x);
        CHECK(inB.y < -1.0 && fabs(inB.x) < 1e-9, "Bottom Dock: the picture grows %.3f along y (inward is up)", inB.y);
        CGPoint alongL = CGPointApplyAffineTransform(CGPointMake(v.tx[6], 0), MSBDDockSideHostTransform(MSBDDockLeft));
        CGPoint alongR = CGPointApplyAffineTransform(CGPointMake(v.tx[6], 0), MSBDDockSideHostTransform(MSBDDockRight));
        CHECK(v.tx[6] > 1.0 && alongL.y > 1.0 && alongR.y > 1.0 && fabs(alongL.x) < 1e-9 && fabs(alongR.x) < 1e-9, "side Docks: the items after the cursor do not part down the screen (%.3f, %.3f)", alongL.y, alongR.y);
        printf("  %-34s Left +%.2f x, Right %.2f x, Bottom %.2f y (inward), part down %.2f / %.2f\n", "side Docks", inL.x, inR.x, inB.y, alongL.y, alongR.y);
    }

    // the transform: scaled about the centre AND moved by (tx, ty) -- the move not scaled
    {
        double t[6]; double s = 2.2, tx = 31.5, ty = -18.0, w = 60.0, h = 60.0;
        MSBDDockWaveTransform(s, tx, ty, t);
        double bx = t[0] * (w / 2.0) + t[2] * (h / 2.0) + t[4], by = t[1] * (w / 2.0) + t[3] * (h / 2.0) + t[5];   // (the picture's bottom right corner)
        CHECK(fabs(bx - (s * w / 2.0 + tx)) < 1e-12 && fabs(by - (s * h / 2.0 + ty)) < 1e-12, "the transform moves the corner to (%.3f, %.3f), not (%.3f, %.3f)", bx, by, s * w / 2.0 + tx, s * h / 2.0 + ty);
        MSBDDockWaveTransform(1.0, 0.0, 0.0, t);
        CHECK(t[0] == 1 && t[1] == 0 && t[2] == 0 && t[3] == 1 && t[4] == 0 && t[5] == 0, "nothing applied is not the identity");
    }

    // the background: grown on each side, never less than its resting frame
    {
        double x, w;
        MSBDDockWaveWiden(10.0, 500.0, 30.0, 40.0, &x, &w);
        CHECK(x == -20.0 && w == 570.0, "widened to (%.1f, %.1f), not (-20, 570)", x, w);
        MSBDDockWaveWiden(10.0, 500.0, -5.0, NAN, &x, &w);
        CHECK(x == 10.0 && w == 500.0, "a negative or unknown growth changed the background (%.1f, %.1f)", x, w);
    }

    // what cannot be solved: untouched
    {
        make(&d, 12, 60.0, 10.0, 20.0);
        MSBDDockWave v; int ok;
        double c = d.x[5];
        MSBDDockWaveSolve(d.n, d.x, d.w, d.h, c, 2.6, 0.0, R, INFINITY, INFINITY, NULL, &v);
        ok = v.left == 0 && v.right == 0; for (int i = 0; i < d.n; i++) ok = ok && v.scale[i] == 1.0 && v.tx[i] == 0 && v.ty[i] == 0;
        CHECK(ok, "no influence: items moved");
        double sx[12]; for (int i = 0; i < 12; i++) sx[i] = d.x[i]; sx[3] = sx[8];
        MSBDDockWaveSolve(d.n, sx, d.w, d.h, c, 2.6, 1.0, R, INFINITY, INFINITY, NULL, &v);
        ok = v.left == 0 && v.right == 0; for (int i = 0; i < d.n; i++) ok = ok && v.scale[i] == 1.0 && v.tx[i] == 0 && v.ty[i] == 0;
        CHECK(ok, "items not in order: they were moved (scrambled) rather than left alone");
        MSBDDockWaveSolve(d.n, d.x, d.w, d.h, NAN, 2.6, 1.0, R, INFINITY, INFINITY, NULL, &v);
        ok = 1; for (int i = 0; i < d.n; i++) ok = ok && v.scale[i] == 1.0 && v.tx[i] == 0;
        CHECK(ok, "an unknown cursor moved items");
        MSBDDockWaveSolve(MSBD_DOCK_WAVE_MAX + 1, d.x, d.w, d.h, c, 2.6, 1.0, R, INFINITY, INFINITY, NULL, &v);
        CHECK(v.n == 0, "more items than the wave holds were solved");
        MSBDDockWaveSolve(d.n, d.x, d.w, d.h, c, 9.0, 1.0, R, INFINITY, INFINITY, NULL, &v);
        CHECK(fabs(v.scale[5] - 4.0) < 1e-9, "a magnification past 4x was not held at 4x (%.3f)", v.scale[5]);
        MSBDDockWaveSolve(d.n, d.x, d.w, d.h, c, 2.0, 0.5, R, INFINITY, INFINITY, NULL, &v);
        CHECK(fabs(v.scale[5] - 1.5) < 1e-9, "half the influence: scale %.3f at the cursor, not 1.5", v.scale[5]);
    }

    // the cursor's side (MSBDDockWaveHoverStep: the external display's Dock): eased in from nothing, after the cursor, out again, at rest nothing to do
    for (int hz = 60; hz <= 120; hz += 60) {
        MSBDDockWaveHover hv; memset(&hv, 0, sizeof hv);
        double dt = 1.0 / hz; int goesOn, frames;
        MSBDDockWaveHoverAt(&hv, 300.0);
        CHECK(hv.smooth == 300.0 && hv.influence == 0.0 && hv.over, "%d Hz: the wave does not start under the arriving cursor", hz);
        goesOn = MSBDDockWaveHoverStep(&hv, 1, dt);
        CHECK(goesOn && hv.influence > 0.05 && hv.influence < 0.30, "%d Hz: the first frame shows %.2f of the wave (it must ease in)", hz, hv.influence);
        MSBDDockWaveHoverAt(&hv, 420.0);
        for (frames = 0; goesOn && frames < 240; frames++) goesOn = MSBDDockWaveHoverStep(&hv, 1, dt);
        CHECK(!goesOn && hv.influence == 1.0 && hv.smooth == 420.0, "%d Hz: not settled on a resting cursor after %d frames (%.3f at %.2f)", hz, frames, hv.influence, hv.smooth);
        hv.over = 0; goesOn = MSBDDockWaveHoverStep(&hv, 1, dt);
        CHECK(goesOn && hv.influence > 0.80, "%d Hz: the wave is cut off when the cursor leaves (%.2f)", hz, hv.influence);
        for (frames = 0; goesOn && frames < 240; frames++) goesOn = MSBDDockWaveHoverStep(&hv, 1, dt);
        CHECK(!goesOn && hv.influence == 0.0, "%d Hz: not gone after %d frames (%.4f)", hz, frames, hv.influence);
        MSBDDockWaveHoverAt(&hv, 100.0);
        CHECK(!MSBDDockWaveHoverStep(&hv, 0, dt) && hv.influence == 0.0, "%d Hz: Magnify Icons off, and the wave shows", hz);
    }

    printf("test-dockwave.c: %d checks, %d failed\n", checks, fails);
    return fails ? 1 : 0;
}
