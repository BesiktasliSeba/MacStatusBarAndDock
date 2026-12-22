// test-dockwave.c -- Mac test of 1.8.9.7, the Dock magnification's wave: common/DockWave.h, the very code Dock.x runs every frame.
// tools/test-dockwave.sh builds it on the header as it is and on made-to-fail copies (each must fail here).
// A Dock of n items (pictures w x h, the same gap between pictures) swept by the cursor in 0.5 pt steps from before its first item to past its last:
//   the gaps between pictures stay what they were (no overlap), every picture's bottom stays on its row, the point under the cursor stays under it
//   (Finder at the start and the Trash at the end included), the background's growth on each side reaches the outermost pictures exactly, nothing
//   jumps between two steps, the dividers stay centred in their gaps, a right-to-left Dock is the mirror image, a side Dock grows inward, a Dock with
//   little room to the screen's edges stays inside it; what cannot be solved is left untouched.
// 1.9.1 (381): the point under the cursor may slide a little (never off its picture) so that the row holds still: over a row of like icons the
//   background and the items far from the cursor do not go back and forth as the cursor crosses pictures and gaps, and the M2's own Dock (from
//   KT's recording) does not jump from side to side at KT's pointer speed.
#include <stdio.h>
#include <math.h>
#include <CoreGraphics/CoreGraphics.h>
#include "../common/DockSide.h"
#ifndef DOCKWAVE_HEADER
#define DOCKWAVE_HEADER "../common/DockWave.h"
#endif
#include DOCKWAVE_HEADER

static int checks = 0, fails = 0;
#define CHECK(cond, ...) do { checks++; if (!(cond)) { if (fails < 10) { printf("FAIL  "); printf(__VA_ARGS__); printf("\n"); } fails++; } } while (0)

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

static void sweep(const char *name, const Dock *d, double mag, double R, double roomL, double roomR, int fixedPoint) {
    int n = d->n;
    double lo = restL(d, 0) - 40.0, hi = restR(d, n - 1) + 40.0;
    MSBDDockWave prev; int have = 0;
    double worstGap = 0, worstBase = 0, worstFix = 0, worstHug = 0, worstJump = 0, worstDiv = 0, peak = 1.0, worstOff = 0, mostExtra = 0;
    double pitch = n > 1 ? (d->x[n - 1] - d->x[0]) / (n - 1) : 0.0, midLo = d->x[0] + R + pitch, midHi = d->x[n - 1] - R - pitch, high = -INFINITY, worstBack = 0;
    int even = n > 3;   // (a row of like icons: the same pitch between all but the end items; the M2's Dock with its dividers is sway()'s)
    for (int i = 1; i + 2 < n; i++) if (fabs((d->x[i + 1] - d->x[i]) - (d->x[2] - d->x[1])) > 1e-9 || fabs(d->w[i] - d->w[1]) > 1e-9) even = 0;
    if (!even) midHi = midLo - 1.0;
    for (double c = lo; c <= hi; c += 0.5) {
        MSBDDockWave v;
        MSBDDockWaveSolve(n, d->x, d->w, d->h, c, mag, 1.0, R, roomL, roomR, &v);
        for (int i = 0; i < n; i++) if (v.scale[i] > peak) peak = v.scale[i];
        for (int i = 0; i + 1 < n; i++) worstGap = fmax(worstGap, fabs((newL(d, &v, i + 1) - newR(d, &v, i)) - (restL(d, i + 1) - restR(d, i))));
        for (int i = 0; i < n; i++) worstBase = fmax(worstBase, fabs((v.ty[i] + d->h[i] * v.scale[i] / 2.0) - d->h[i] / 2.0));
        if (fixedPoint) worstFix = fmax(worstFix, fabs(mapped(d, &v, c) - c));
        for (int i = 0; i < n; i++) {
            mostExtra = fmax(mostExtra, d->w[i] * (v.scale[i] - 1.0));
            if (fixedPoint && c > restL(d, i) + 0.5 && c < restR(d, i) - 0.5) worstOff = fmax(worstOff, fmax(newL(d, &v, i) - c, c - newR(d, &v, i)));   // (> 0: the cursor is off the picture it rested on)
        }
        if (c >= midLo && c <= midHi) { high = fmax(high, v.left); worstBack = fmax(worstBack, high - v.left); }   // (the left edge going back while the cursor goes on)
        worstHug = fmax(worstHug, fabs(newL(d, &v, 0) - (restL(d, 0) - v.left)));
        worstHug = fmax(worstHug, fabs(newR(d, &v, n - 1) - (restR(d, n - 1) + v.right)));
        CHECK(v.left <= roomL + 1e-9 && v.right <= roomR + 1e-9, "%s: cursor %.1f: the background grows %.3f / %.3f past the room %.1f / %.1f", name, c, v.left, v.right, roomL, roomR);
        for (int k = 0; k + 1 < n; k++) {   // (a divider in each gap)
            double div = (restR(d, k) + restL(d, k + 1)) / 2.0;
            double now = div + MSBDDockWaveDividerTx(&v, d->x, d->w, div);
            worstDiv = fmax(worstDiv, fabs(now - (newR(d, &v, k) + newL(d, &v, k + 1)) / 2.0));
        }
        if (have) for (int i = 0; i < n; i++) worstJump = fmax(worstJump, fmax(fabs(v.tx[i] - prev.tx[i]), fabs(v.ty[i] - prev.ty[i])));
        prev = v; have = 1;
    }
    CHECK(worstGap < 1e-9, "%s: the gap between two pictures changed by %.6f pt (pictures overlap or drift apart)", name, worstGap);
    CHECK(worstBase < 1e-9, "%s: a picture's bottom left its row by %.6f pt", name, worstBase);
    CHECK(worstFix <= 0.25 * mostExtra + 1e-9, "%s: the point under the cursor slid by %.3f pt (more than a quarter of the largest growth, %.3f pt)", name, worstFix, mostExtra);
    CHECK(worstOff <= 0.0, "%s: the cursor ended up %.3f pt off the picture it rested on", name, worstOff);
    CHECK(midHi <= midLo || worstBack < 0.05, "%s: in the middle of the row the background's left edge went back %.3f pt while the cursor went on (the row sways)", name, worstBack);
    CHECK(worstHug < 1e-9, "%s: the background's growth misses the outermost pictures by %.6f pt", name, worstHug);
    CHECK(worstJump < 3.0, "%s: an item jumped %.3f pt between two 0.5 pt cursor steps", name, worstJump);
    CHECK(worstDiv < 1e-9, "%s: a divider is %.6f pt off its gap's centre", name, worstDiv);
    if (fixedPoint) CHECK(peak > 1.0 + 0.5 * (mag - 1.0), "%s: the peak scale is only %.3f at %.2fx", name, peak, mag);   // (with room enough)
    printf("  %-34s gap %.1e  baseline %.1e  slide %.2f  back %.3f  hug %.1e  divider %.1e  largest step %.3f pt  peak %.3fx\n", name, worstGap, worstBase, worstFix, worstBack, worstHug, worstDiv, worstJump, peak);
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
static void sway(const char *name, const Dock *d, double mag, double R, double roomL, double roomR) {
    int n = d->n;
    double midLo = d->x[0] + R, midHi = d->x[n - 1] - R, high = -INFINITY, back = 0;
    for (double c = midLo; c <= midHi; c += 0.25) {   // (slowly: the left edge must not go back while the cursor goes on)
        MSBDDockWave v; MSBDDockWaveSolve(n, d->x, d->w, d->h, c, mag, 1.0, R, roomL, roomR, &v);
        high = fmax(high, v.left); back = fmax(back, high - v.left);
    }
    CHECK(back < 2.0, "%s: moved slowly, the row went back %.3f pt while the cursor went on", name, back);
    int jumps = 0; double worstJump = 0; double steps[3] = { 15.0, 22.5, 30.0 };
    for (int k = 0; k < 3; k++) for (double off = 0.0; off < steps[k]; off += steps[k] / 8.0) {   // (at KT's speeds, from 8 starts each)
        double prev = NAN, last = 0.0;
        for (double c = d->x[0] + off; c <= d->x[n - 1]; c += steps[k]) {   // (the cursor over the icons, Finder to the Trash)
            MSBDDockWave v; MSBDDockWaveSolve(n, d->x, d->w, d->h, c, mag, 1.0, R, roomL, roomR, &v);
            if (!isnan(prev)) {
                double dl = v.left - prev;
                if (fabs(dl) > 0.3 && fabs(last) > 0.3 && last * dl < 0) { jumps++; worstJump = fmax(worstJump, fabs(dl - last)); }   // (one frame this way, the next that way)
                last = dl;
            }
            prev = v.left;
        }
    }
    CHECK(jumps == 0, "%s: at 15-30 pt per frame the whole row went one way and straight back %d times (up to %.2f pt: it jumps from side to side)", name, jumps, worstJump);
    printf("  %-34s slow: back %.3f pt; fast: %d jumps back (largest %.2f pt)\n", name, back, jumps, worstJump);
}

int main(void) {
    Dock d;
    const double R = 180.0;   // (Dock.x's kRange)
    int sizes[3] = { 12, 20, 30 };
    double mags[2] = { 2.6, 3.0 };
    for (int a = 0; a < 3; a++) for (int b = 0; b < 2; b++) {
        char name[64]; snprintf(name, sizeof name, "%d items at %.1fx", sizes[a], mags[b]);
        make(&d, sizes[a], 60.0, 10.0, 20.0);
        sweep(name, &d, mags[b], R, INFINITY, INFINITY, 1);
    }
    make(&d, 14, 41.65, 8.0, 0.0);   // (a small Icon Size on 15 / 16: the drawn 41.65 pt pictures, not the 76 pt views)
    sweep("14 small pictures at 2.2x", &d, 2.2, R, INFINITY, INFINITY, 1);

    // 381: KT's M2
    makeM2(&d);
    sway("M2's Dock at 1.214x (381)", &d, 1.214, R, 28.5, 28.5);
    sway("M2's Dock at 1.22x, no edge (381)", &d, 1.22, R, INFINITY, INFINITY);
    sweep("M2's Dock at 1.214x (381)", &d, 1.214, R, 28.5, 28.5, 0);
    sweep("M2's Dock at 2.5x, no edge (381)", &d, 2.5, R, INFINITY, INFINITY, 1);

    // little room to the screen's edges: the Dock stays inside it, moved along, and magnified less when it would not fit even so
    make(&d, 30, 60.0, 10.0, 20.0);
    sweep("30 items, room 10 / 25 pt", &d, 3.0, R, 10.0, 25.0, 0);
    sweep("30 items, room 0 / plenty", &d, 2.6, R, 0.0, INFINITY, 0);
    make(&d, 12, 60.0, 10.0, 20.0);
    sweep("12 items, room 300 / 300 (enough)", &d, 2.6, R, 300.0, 300.0, 1);
    {
        MSBDDockWave v; double c = restL(&d, 0) + 1.0;
        MSBDDockWaveSolve(d.n, d.x, d.w, d.h, c, 3.0, 1.0, R, 0.0, INFINITY, &v);
        CHECK(v.left == 0.0 && newL(&d, &v, 0) >= restL(&d, 0) - 1e-9, "no room on the left: the first picture still went out by %.3f", v.left);
        MSBDDockWaveSolve(d.n, d.x, d.w, d.h, c, 3.0, 1.0, R, 5.0, 5.0, &v);
        CHECK(v.left + v.right <= 10.0 + 1e-9 && v.scale[0] > 1.0, "no room for all of it: grown %.3f in 10 pt, scale %.3f", v.left + v.right, v.scale[0]);
    }

    // a right-to-left Dock: the same Dock mirrored, the cursor mirrored -- every item's move mirrored
    {
        make(&d, 16, 60.0, 10.0, 20.0);
        Dock m; m.n = d.n; m.gap = d.gap;
        double W = 2000.0;
        for (int i = 0; i < d.n; i++) { int j = d.n - 1 - i; m.x[j] = W - d.x[i]; m.w[j] = d.w[i]; m.h[j] = d.h[i]; }
        double worst = 0;
        for (double c = restL(&d, 0) - 20; c <= restR(&d, d.n - 1) + 20; c += 1.0) {
            MSBDDockWave v, vm;
            MSBDDockWaveSolve(d.n, d.x, d.w, d.h, c, 2.6, 1.0, R, INFINITY, INFINITY, &v);
            MSBDDockWaveSolve(m.n, m.x, m.w, m.h, W - c, 2.6, 1.0, R, INFINITY, INFINITY, &vm);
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
        MSBDDockWaveSolve(d.n, d.x, d.w, d.h, d.x[4] + 7.0, 2.6, 1.0, R, INFINITY, INFINITY, &v);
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
        MSBDDockWaveSolve(d.n, d.x, d.w, d.h, c, 2.6, 0.0, R, INFINITY, INFINITY, &v);
        ok = v.left == 0 && v.right == 0; for (int i = 0; i < d.n; i++) ok = ok && v.scale[i] == 1.0 && v.tx[i] == 0 && v.ty[i] == 0;
        CHECK(ok, "no influence: items moved");
        double sx[12]; for (int i = 0; i < 12; i++) sx[i] = d.x[i]; sx[3] = sx[8];
        MSBDDockWaveSolve(d.n, sx, d.w, d.h, c, 2.6, 1.0, R, INFINITY, INFINITY, &v);
        ok = v.left == 0 && v.right == 0; for (int i = 0; i < d.n; i++) ok = ok && v.scale[i] == 1.0 && v.tx[i] == 0 && v.ty[i] == 0;
        CHECK(ok, "items not in order: they were moved (scrambled) rather than left alone");
        MSBDDockWaveSolve(d.n, d.x, d.w, d.h, NAN, 2.6, 1.0, R, INFINITY, INFINITY, &v);
        ok = 1; for (int i = 0; i < d.n; i++) ok = ok && v.scale[i] == 1.0 && v.tx[i] == 0;
        CHECK(ok, "an unknown cursor moved items");
        MSBDDockWaveSolve(MSBD_DOCK_WAVE_MAX + 1, d.x, d.w, d.h, c, 2.6, 1.0, R, INFINITY, INFINITY, &v);
        CHECK(v.n == 0, "more items than the wave holds were solved");
        MSBDDockWaveSolve(d.n, d.x, d.w, d.h, c, 9.0, 1.0, R, INFINITY, INFINITY, &v);
        CHECK(fabs(v.scale[5] - 4.0) < 1e-9, "a magnification past 4x was not held at 4x (%.3f)", v.scale[5]);
        MSBDDockWaveSolve(d.n, d.x, d.w, d.h, c, 2.0, 0.5, R, INFINITY, INFINITY, &v);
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
