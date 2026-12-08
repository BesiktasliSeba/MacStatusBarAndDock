// test-dotsnotch.c: the menu titles go on past iPadOS's multitasking dots (common/DotsNotch.h, 1.8.9.7). Plain C, run by test-dotsnotch.sh.
// N1 no zone: every title where it would start (the bar as before); N2 one zone: a title that would reach into it starts at its end, one that
// ends at its start or starts at its end stays; N3 the zone is the larger of the dots view's half width and their touch area, and a title gap
// each side; N4 the zones by where they start, whatever order the dots come in, and a title past every zone it meets (two that overlap); N5 at
// most kMSBDNotchMax zones, nothing for a middle or width that is not a number; N6 a run of titles; N7 for 200000 titles of every width at
// every place: none in a zone, and none whose touch area (half a title gap past its text) reaches the dots' own.
#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include "DotsNotch.h"

static int fails = 0;
static void check(int ok, const char *what) { if (!ok) { fails++; if (fails <= 20) printf("FAIL  %s\n", what); } }
static int eq(double a, double b) { return fabs(a - b) < 1e-9; }

int main(void) {
    char msg[256];
    // N1
    MSBDNotch none = { 0 };
    for (double x = -10; x < 1400; x += 7.5) check(eq(MSBDNotchSkip(&none, x, 40), x) && eq(MSBDNotchSkip(NULL, x, 40), x), "N1 no zone: a title moved");
    { double w[3] = { 40, 30, 50 }; check(eq(MSBDNotchRunEnd(&none, 380, w, 3, 16), 380 + 40 + 16 + 30 + 16 + 50), "N6 no zone: a run is its widths and gaps"); }
    // N2, N3 (the dots' middle 500, a 30 pt dots view, the title gap 16: the zone 500 +/- (36 + 16))
    MSBDNotch z = { 0 };
    MSBDNotchAdd(&z, 500, 15, 16);
    check(z.n == 1 && eq(z.lo[0], 448) && eq(z.hi[0], 552), "N3 the zone: the touch area (36) and a title gap each side");
    check(eq(MSBDNotchSkip(&z, 400, 40), 400), "N2 a title before the zone moved");
    check(eq(MSBDNotchSkip(&z, 408, 40), 408), "N2 a title ending at the zone's start moved");
    check(eq(MSBDNotchSkip(&z, 409, 40), 552), "N2 a title reaching into the zone not past it");
    check(eq(MSBDNotchSkip(&z, 500, 10), 552), "N2 a title inside the zone not past it");
    check(eq(MSBDNotchSkip(&z, 552, 40), 552) && eq(MSBDNotchSkip(&z, 600, 40), 600), "N2 a title after the zone moved");
    MSBDNotch wide = { 0 };
    MSBDNotchAdd(&wide, 500, 45, 18);
    check(wide.n == 1 && eq(wide.lo[0], 500 - 63) && eq(wide.hi[0], 500 + 63), "N3 a dots view wider than their touch area: its own half width");
    MSBDNotch nogap = { 0 };
    MSBDNotchAdd(&nogap, 500, 10, -4);
    check(nogap.n == 1 && eq(nogap.lo[0], 464) && eq(nogap.hi[0], 536), "N3 a gap below 0 counted as 0");
    // N4
    MSBDNotch two = { 0 };
    MSBDNotchAdd(&two, 900, 15, 16); MSBDNotchAdd(&two, 300, 15, 16); MSBDNotchAdd(&two, 600, 15, 16);
    check(two.n == 3 && two.lo[0] < two.lo[1] && two.lo[1] < two.lo[2] && eq(two.lo[0], 248), "N4 the zones not by where they start");
    MSBDNotch near = { 0 };
    MSBDNotchAdd(&near, 560, 15, 16); MSBDNotchAdd(&near, 500, 15, 16);
    check(eq(MSBDNotchSkip(&near, 440, 20), 612), "N4 a title past the first zone left in the second (two that overlap)");
    check(eq(MSBDNotchSkip(&near, 540, 10), 612), "N4 a title inside two zones not past both");
    // N5
    MSBDNotch many = { 0 };
    for (int i = 0; i < 7; i++) MSBDNotchAdd(&many, 100 + 150 * i, 15, 16);
    check(many.n == kMSBDNotchMax, "N5 more zones than kMSBDNotchMax kept");
    MSBDNotch nan = { 0 };
    MSBDNotchAdd(&nan, NAN, 15, 16); MSBDNotchAdd(&nan, 500, NAN, 16); MSBDNotchAdd(&nan, 500, 15, NAN); MSBDNotchAdd(NULL, 500, 15, 16);
    check(nan.n == 0, "N5 a zone for a middle, width or gap that is not a number");
    // N6 (from 380: 40 ends 420; 30 from 436 reaches into 448..552, so from 552 to 582; 50 from 598 to 648)
    { double w[3] = { 40, 30, 50 }; check(eq(MSBDNotchRunEnd(&z, 380, w, 3, 16), 648), "N6 a run of titles past the zone"); }
    { double w[1] = { 30 }; check(eq(MSBDNotchRunEnd(&z, 430, w, 1, 16), 582), "N6 a run of one title"); check(eq(MSBDNotchRunEnd(&z, 430, w, 0, 16), 430), "N6 an empty run"); }
    // N7 (Split View, Slide Over, a full screen app: every layout of up to three dots, every title width and place, gaps at each Menu Bar Size)
    srand(1897);
    long n7 = 0;
    for (int t = 0; t < 200000; t++) {
        double width = 700 + rand() % 700, gap = 16.0 * (1.0 + 0.125 * (rand() % 3)), half = 10 + rand() % 40;
        MSBDNotch r = { 0 };
        int nd = 1 + rand() % 3; double mid[3];
        for (int i = 0; i < nd; i++) { mid[i] = rand() % (int)width; MSBDNotchAdd(&r, mid[i], half, gap); }
        double x = rand() % (int)width, w = 19 + rand() % 120, s = MSBDNotchSkip(&r, x, w);
        int ok = s >= x;
        for (int i = 0; i < r.n; i++) ok = ok && (s + w <= r.lo[i] || s >= r.hi[i]);
        double touch = half > kMSBDDotsTouchHalf ? half : kMSBDDotsTouchHalf;
        for (int i = 0; i < nd; i++) ok = ok && (s + w + gap / 2 <= mid[i] - touch || s - gap / 2 >= mid[i] + touch);
        if (!ok) { snprintf(msg, sizeof msg, "N7 a title at %.1f..%.1f (from %.1f) in a zone or its touch area in the dots' (%d dots, half %.0f, gap %.0f)", s, s + w, x, nd, half, gap); check(0, msg); }
        n7++;
    }
    printf("%s  N1-N7 (DotsNotch.h): no zone, one, the dots view wider than their touch area, zones in any order and overlapping, the limits, runs; %ld titles at random places with up to three dots: none in a zone or in the dots' touch area\n", fails ? "FAIL" : "PASS", n7);
    return fails ? 1 : 0;
}
