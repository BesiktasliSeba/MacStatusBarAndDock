// test-dockhit.c -- the rule of common/DockHit.h: which Dock item a point belongs to. Run by tools/test-dockhit.sh, on the header and on made-to-fail copies.
#include <stdio.h>
#ifndef DOCKHIT_HEADER
#define DOCKHIT_HEADER "../common/DockHit.h"
#endif
#include DOCKHIT_HEADER

static int fails = 0;
static void Int(const char *what, int got, int want) { if (got == want) printf("  ok    %s\n", what); else { printf("  WRONG %s: %d, wanted %d\n", what, got, want); fails++; } }

// The upright Dock the fault was measured on (17 items, pictures 31.6 pt, 40.5 pt apart; the parts of the Dock 49.4 and 51.4 pt apart).
static const double kLeft[17] = { 9.0, 49.4, 90.0, 130.5, 171.0, 211.5, 252.0, 292.5, 333.5, 374.0, 414.5, 455.0, 505.5, 546.0, 586.5, 637.0, 677.5 };
static int Row(MSBDDockPic *p) { for (int i = 0; i < 17; i++) p[i] = (MSBDDockPic){ kLeft[i], kLeft[i] + 31.6, 8.5, 40.1 }; return 17; }
static int Taken(int n, const MSBDDockPic *p, double x, double y) { int i = MSBDDockHitNearest(n, p, x); return MSBDDockHitTakes(n, p, i, x, y, 0, 49.5) ? i : -1; }
// iPadOS 15 and 16 alone: a view 76 pt wide about each app's picture (our own items only their picture), the one added last wins.
static int Before(int n, const MSBDDockPic *p, double x) {
    for (int i = n - 1; i >= 0; i--) { double c = 0.5 * (p[i].lo + p[i].hi), half = i == 0 || i > 14 ? 15.8 : 38.0; if (x >= c - half && x < c + half) return i; }
    return -1;
}

int main(void) {
    MSBDDockPic p[64];
    int n = Row(p), wrong = 0, before = 0, on = 0, gap = 0, neighbours = 1;
    for (double x = 0; x <= 718; x += 0.5) {
        int want = -1;
        for (int i = 0; i < n; i++) if (x >= p[i].lo && x <= p[i].hi) want = i;
        if (want >= 0) { on++; if (Taken(n, p, x, 24) != want) wrong++; if (Before(n, p, x) != want) before++; }
    }
    Int("every point on a picture is that item's", wrong, 0);
    Int("  ... on every picture (half points)", on > 1000, 1);
    Int("  ... and the test sees the fault: iPadOS's rule alone names a neighbour at a quarter of them or more", before * 4 > on, 1);
    for (int i = 0; i + 1 < n; i++) {
        double a = p[i].hi, b = p[i + 1].lo, mid = 0.5 * (a + b);
        if (Taken(n, p, mid - 0.4, 24) != i || Taken(n, p, mid + 0.4, 24) != i + 1) gap++;
        if (Taken(n, p, a + 0.2, 24) != i || Taken(n, p, b - 0.2, 24) != i + 1) neighbours = 0;
    }
    Int("every gap is split in its middle", gap, 0);
    Int("  ... from the picture's edge on", neighbours, 1);
    Int("the measured tap: the right edge of an app's picture opens it", Taken(n, p, 557 - 25, 24), 12);
    Int("over and under the pictures, on the Dock's bar, the same item", Taken(n, p, 520, 2) == 12 && Taken(n, p, 520, 47) == 12, 1);
    Int("over the bar nothing, as long as no picture stands there", Taken(n, p, 520, -3), -1);
    Int("under the bar nothing", Taken(n, p, 520, 52), -1);
    Int("past the last picture: as far out as its gap reaches in", Taken(n, p, p[16].hi + 4.0, 24), 16);
    Int("  ... and no further", Taken(n, p, p[16].hi + 6.0, 24), -1);
    Int("  ... the first one the same", Taken(n, p, p[0].lo - 4.0, 24) == 0 && Taken(n, p, p[0].lo - 6.0, 24) == -1, 1);
    // right to left: the items in the other order, the pictures where they are
    MSBDDockPic r[64]; int same = 1;
    for (int i = 0; i < n; i++) r[i] = p[n - 1 - i];
    for (double x = -10; x <= 728; x += 0.5) { int a = Taken(n, p, x, 24), b = Taken(n, r, x, 24); if ((a < 0) != (b < 0) || (a >= 0 && a != n - 1 - b)) same = 0; }
    Int("a right-to-left Dock: the same picture at every point", same, 1);
    // magnified: pictures of their own size, standing over the bar
    MSBDDockPic m[3] = { { 419.0, 459.0, -0.5, 39.5 }, { 477.5, 521.9, -4.9, 39.5 }, { 530.9, 576.3, -5.9, 39.5 } };
    Int("a magnified picture over the bar takes the point on it", Taken(3, m, 500, -4), 1);
    Int("  ... its neighbour's the same", Taken(3, m, 532, -5), 2);
    Int("  ... beside it over the bar: nothing", Taken(3, m, 526, -4), -1);
    Int("  ... the gap on the bar between two of different sizes: its middle", Taken(3, m, 526.0, 20) == 1 && Taken(3, m, 526.8, 20) == 2, 1);
    // pictures over each other (a layout moves them): the one whose middle is nearer
    MSBDDockPic o[2] = { { 100, 140, 0, 40 }, { 120, 160, 0, 40 } };
    Int("two pictures over each other: the nearer middle", Taken(2, o, 126, 20) == 0 && Taken(2, o, 134, 20) == 1, 1);
    // bad and few
    MSBDDockPic one[1] = { { 100, 140, 8, 48 } }, bad[4] = { { NAN, 140, 0, 40 }, { 342, 342, 0, 40 }, { 300, 340, 0, 40 }, { 350, 390, 0, 40 } };
    Int("an item alone takes its picture and no more", Taken(1, one, 120, 20) == 0 && Taken(1, one, 146, 20) == -1, 1);
    Int("a picture without a size or a place is no item", Taken(4, bad, 342, 20) == 2 && Taken(4, bad, 348, 20) == 3, 1);
    Int("an empty Dock: none", MSBDDockHitNearest(0, p, 100), -1);
    printf(fails ? "%d WRONG\n" : "all right\n", fails);
    return fails ? 1 : 0;
}
