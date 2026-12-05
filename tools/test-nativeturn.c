// test-nativeturn.c -- Mac logic tests for common/NativeTurn.h (1.8.9.5, GitHub #22: Pin Window turned Finder's and the Trash's windows sideways).
// Run by tools/test-nativeturn.sh (-O2, ASan + UBSan, made-to-fail copies, wiring checks). Exit 0 = all pass, 1 = a check failed.
#include <stdio.h>
#include <math.h>
#include "../common/NativeTurn.h"

static int fails = 0, checks = 0;
#define CHECK(cond, ...) do { checks++; if (!(cond)) { fails++; printf("FAIL  "); printf(__VA_ARGS__); printf("\n"); } } while (0)

typedef struct { const char *name; double winW, winH, ox, oy, xx, xy; } Lie;

// The container is right when it shows the screen's own space: its (0,0) on the screen's (0,0), its far corner on the screen's far corner, its
// x-axis along the screen's x-axis.
static int maps_onto_screen(const MSBDNativeRotator *r, const Lie *l, double scrW, double scrH) {
    double ax, ay, bx, by, cx, cy;
    MSBDNativeRotatorToScreen(r, l->ox, l->oy, l->xx, l->xy, 0, 0, &ax, &ay);
    MSBDNativeRotatorToScreen(r, l->ox, l->oy, l->xx, l->xy, r->bw, r->bh, &bx, &by);
    MSBDNativeRotatorToScreen(r, l->ox, l->oy, l->xx, l->xy, 100, 0, &cx, &cy);
    return fabs(ax) < 0.01 && fabs(ay) < 0.01 && fabs(bx - scrW) < 0.01 && fabs(by - scrH) < 0.01 && fabs(cx - 100) < 0.01 && fabs(cy) < 0.01 &&
           fabs(r->bw - scrW) < 0.01 && fabs(r->bh - scrH) < 0.01;
}

static MSBDNativeRotator own(const Lie *l, double scrW, double scrH) {
    return MSBDNativeRotatorFor(l->winW, l->winH, scrW, scrH, l->ox, l->oy, l->xx, l->xy);
}

int main(void) {
    // 1. The lies measured on iPadOS 16.7.7 (Stage Manager, 4 Dec 2026), screen 1024 x 768 in landscape 4 and 3, 768 x 1024 in portrait.
    //    The native windows' layer was made in landscape 4 and lies straight there; the pinned windows' layer was made hidden and kept 768 x 1024
    //    (its (0,0) at the screen's top right, x-axis down the screen -- the same as the menu window's, [orientinfo] 02:09:05).
    const Lie nativeL4 = { "native layer, landscape 4 (made there)", 1024, 768, 0, 0, 100, 0 };
    const Lie pinnedL4 = { "pinned layer, landscape 4 (kept portrait)", 768, 1024, 1024, 0, 1024, 100 };
    const Lie nativeP1 = { "native layer, portrait (kept 1024 x 768)", 1024, 768, 0, 1024, 0, 924 };
    const Lie pinnedP1 = { "pinned layer, portrait (lies straight)", 768, 1024, 0, 0, 100, 0 };
    const Lie nativeL3 = { "native layer, landscape 3 (half turn)", 1024, 768, 1024, 768, 924, 768 };
    const Lie pinnedL3 = { "pinned layer, landscape 3 (kept portrait)", 768, 1024, 0, 768, 0, 668 };

    struct { const Lie *l; double sw, sh; double wantAngle; } m[] = {
        { &nativeL4, 1024, 768, 0.0 }, { &pinnedL4, 1024, 768, -M_PI_2 },
        { &nativeP1, 768, 1024, M_PI_2 }, { &pinnedP1, 768, 1024, 0.0 },
        { &nativeL3, 1024, 768, -M_PI }, { &pinnedL3, 1024, 768, M_PI_2 },
    };
    for (unsigned i = 0; i < sizeof m / sizeof m[0]; i++) {
        MSBDNativeRotator r = own(m[i].l, m[i].sw, m[i].sh);
        CHECK(fabs(r.angle - m[i].wantAngle) < 1e-9, "%s: angle %.3f, want %.3f", m[i].l->name, r.angle, m[i].wantAngle);
        CHECK(maps_onto_screen(&r, m[i].l, m[i].sw, m[i].sh), "%s: its own container does not show the screen's space", m[i].l->name);
        CHECK(fabs(r.cx - m[i].l->winW / 2) < 1e-9 && fabs(r.cy - m[i].l->winH / 2) < 1e-9, "%s: pivot not the window's own centre", m[i].l->name);
    }

    // 2. GitHub #22 itself: at the same moment the two layers lie differently. The pinned layer's container must be worked out from the PINNED
    //    layer; the native layer's turn and size given to it (what 1.8.9.4 did) leave a pinned window a quarter or half turn off.
    struct { const Lie *native, *pinned; double sw, sh; } pair[] = {
        { &nativeL4, &pinnedL4, 1024, 768 }, { &nativeP1, &pinnedP1, 768, 1024 }, { &nativeL3, &pinnedL3, 1024, 768 },
    };
    for (unsigned i = 0; i < sizeof pair / sizeof pair[0]; i++) {
        MSBDNativeRotator rn = own(pair[i].native, pair[i].sw, pair[i].sh), rp = own(pair[i].pinned, pair[i].sw, pair[i].sh);
        CHECK(maps_onto_screen(&rp, pair[i].pinned, pair[i].sw, pair[i].sh), "%s: pinned container wrong", pair[i].pinned->name);
        MSBDNativeRotator copied = rn; copied.cx = pair[i].pinned->winW / 2; copied.cy = pair[i].pinned->winH / 2;   // 1.8.9.4: turn + bounds copied, centred in the pinned layer
        CHECK(!maps_onto_screen(&copied, pair[i].pinned, pair[i].sw, pair[i].sh), "%s: the copied turn would be right too (the scenario no longer shows #22)", pair[i].pinned->name);
        // both containers then show the same screen-shaped space, so a window reparented between them keeps its frame and place
        CHECK(fabs(rn.bw - rp.bw) < 1e-9 && fabs(rn.bh - rp.bh) < 1e-9, "%s: the two containers' spaces differ (%.0fx%.0f vs %.0fx%.0f)", pair[i].pinned->name, rn.bw, rn.bh, rp.bw, rp.bh);
    }

    // 3. Every quarter lie of a window that covers the screen, both screen shapes: its own container shows the screen's space.
    for (int shape = 0; shape < 2; shape++) {
        double sw = shape ? 768 : 1024, sh = shape ? 1024 : 768;
        for (int q = 0; q < 4; q++) {
            double a = q * M_PI_2, ux = round(cos(a)), uy = round(sin(a));   // the window's x-axis on the screen
            Lie l = { "quarter lie", (q % 2) ? sh : sw, (q % 2) ? sw : sh, 0, 0, 0, 0 };
            // its origin: the screen corner from which its axes span the screen (x-axis right, down, left, up)
            const double cornerX[4] = { 0, sw, sw, 0 }, cornerY[4] = { 0, 0, sh, sh };
            l.ox = cornerX[q]; l.oy = cornerY[q]; l.xx = l.ox + 100 * ux; l.xy = l.oy + 100 * uy;
            MSBDNativeRotator r = own(&l, sw, sh);
            CHECK(maps_onto_screen(&r, &l, sw, sh), "screen %.0fx%.0f, window turned %d quarter(s): container wrong (angle %.3f, %.0fx%.0f)", sw, sh, q, r.angle, r.bw, r.bh);
        }
    }

    // 4. A window UIKit has not placed (both points the same, or nonsense) and a window that lies straight: no turn, the window's own shape.
    MSBDNativeRotator z = MSBDNativeRotatorFor(768, 1024, 1024, 768, 0, 0, 0, 0);
    CHECK(z.angle == 0.0 && z.bw == 768 && z.bh == 1024, "unplaced window: turned (%.3f) or reshaped", z.angle);
    MSBDNativeRotator nn = MSBDNativeRotatorFor(768, 1024, 1024, 768, NAN, 0, 100, 0);
    CHECK(nn.angle == 0.0 && nn.bw == 768, "NaN lie: turned");
    MSBDNativeRotator st = MSBDNativeRotatorFor(1024, 768, 1024, 768, 0, 0, 100, 0);
    CHECK(st.angle == 0.0 && st.bw == 1024 && st.bh == 768 && st.cx == 512 && st.cy == 384, "straight window: changed");
    MSBDNativeRotator near = MSBDNativeRotatorFor(768, 1024, 1024, 768, 1024, 0, 1024, 40);   // 40 pt apart: not a real reading
    CHECK(near.angle == 0.0, "a 40 pt reading was taken for a turn");

    printf("%s  %d checks, %d failed\n", fails ? "FAIL" : "PASS", checks, fails);
    return fails ? 1 : 0;
}
