// test-ext15scale.c -- see test-ext15scale.sh: common/TVDesktopScale.h, run on the Mac.
#include <stdio.h>
#include <string.h>
#include <math.h>
#include "TVDesktopScale.h"
static int gFails;
static void check(int ok, const char *what) { if (!ok) gFails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what); }
static int same(double a, double b) { return fabs(a - b) < 0.0005; }
int main(void) {
    // which sizes, and which one without a choice
    check(MSBDTVPoints(3840, 0) == 2560 && MSBDTVPoints(2560, 0) == 2560, "D1 no choice: 2560 points on a 4K TV, at its full resolution and at 2560 x 1440");
    check(MSBDTVPoints(1920, 0) == 1920 && MSBDTVPoints(1280, 0) == 1280 && MSBDTVPoints(2048, 0) == 2048, "D2 no choice below 2560 pixels: one point a pixel");
    check(MSBDTVPoints(0, 0) == 0 && MSBDTVScale(0, 0) == 1, "D3 no display: no size, and a scale that divides by nothing");
    check(MSBDTVPoints(3840, 1280) == 1280 && MSBDTVPoints(3840, 1920) == 1920 && MSBDTVPoints(2560, 1920) == 1920, "D4 a choice the display offers is used");
    check(MSBDTVPoints(1920, 2560) == 1920 && MSBDTVPoints(1280, 1920) == 1280, "D5 more points than pixels are never used (chosen at 4K, now at 1080p)");
    check(MSBDTVPoints(3840, 1000) == 2560 && MSBDTVPoints(3840, -5) == 2560, "D6 a value that is no size counts as none");
    // the scales
    check(same(MSBDTVScale(2560, 2560), 1) && same(MSBDTVScale(3840, 2560), 1.5) && same(MSBDTVScale(3840, 1280), 3) && same(MSBDTVScale(2560, 1920), 4.0 / 3), "S1 pixels for one point");
    check(MSBDTVDrawScale(1) == 1 && MSBDTVDrawScale(4.0 / 3) == 2 && MSBDTVDrawScale(1.5) == 2 && MSBDTVDrawScale(2) == 2 && MSBDTVDrawScale(3) == 3 && MSBDTVDrawScale(4) == 3 && MSBDTVDrawScale(0.5) == 1,
          "S2 drawn at a whole scale, never less than is shown, at most 3");
    check(MSBDTVFullAppScale(3840) == 2 && MSBDTVFullAppScale(2560) == 2 && MSBDTVFullAppScale(1920) == 1, "S3 a full-screen-only app keeps its size at every desktop size");
    check(MSBDTVPointerGain(2560) == 2 && MSBDTVPointerGain(1920) == 1, "S4 the pointer crosses the display as fast at every desktop size");
    // scene sizes end on whole pixels
    {
        static const double px[] = { 1920, 2560, 3840 }; int ok = 1;
        for (int d = 0; d < 3; d++) for (int i = 0; i < MSBD_TV_SIZE_COUNT; i++) {
            if (!MSBDTVSizeOffered(px[d], MSBDTVSizeAt(i))) continue;
            double k = MSBDTVScale(px[d], MSBDTVSizeAt(i));
            for (double v = 300; v < 2600; v += 7) {
                double w = MSBDTVSnap(v, 16, k), h = MSBDTVSnap(v, 4, k);
                if (!same(w * k, round(w * k)) || !same(h * k, round(h * k)) || fabs(w - v) > 24.01 || fabs(h - v) > 6.01 || fmod(w, 16) != 0 || fmod(h, 4) != 0) ok = 0;
            }
        }
        check(ok, "P1 every window size ends on a whole pixel at every size on 1080p, 1440p and 4K, and moves by at most half a step");
        check(MSBDTVSnap(883, 16, 1) == 880 && MSBDTVSnap(501, 4, 2) == 500, "P2 at whole scales the steps are 16 and 4 points, as they were");
    }
    // the words
    char t[64];
    check(MSBDTVSizeTitle(0, 2560, 1440, t, sizeof t) && !strcmp(t, "Larger Text (1280 x 720)"), "W1 the smallest size");
    check(MSBDTVSizeTitle(1, 2560, 1440, t, sizeof t) && !strcmp(t, "1920 x 1080"), "W2 the one between");
    check(MSBDTVSizeTitle(2, 2560, 1440, t, sizeof t) && !strcmp(t, "More Space (2560 x 1440)"), "W3 the largest");
    check(MSBDTVSizeTitle(1, 1920, 1200, t, sizeof t) && !strcmp(t, "More Space (1920 x 1200)") && !MSBDTVSizeTitle(2, 1920, 1200, t, sizeof t), "W4 a 1920 x 1200 display: its own shape, and two sizes");
    check(!MSBDTVSizeTitle(0, 0, 0, t, sizeof t) && !MSBDTVSizeTitle(9, 3840, 2160, t, sizeof t), "W5 no display, no such size: no words");
    // a remembered place at another size
    double x, y, w, h;
#define FRAME(a, b, c, d) (x = a, y = b, w = c, h = d)
    FRAME(0.2, 0.2, 0.46, 0.5);
    check(!MSBDTVFrameConvert(&x, &y, &w, &h, 2560, 2560, 2560, 0.46, 0.5) && x == 0.2 && w == 0.46, "F1 the same size: untouched");
    FRAME(0.05, 0.1, 0.46, 0.5);
    check(MSBDTVFrameConvert(&x, &y, &w, &h, 1280, 2560, 2560, 0.46, 0.5) && same(w, 0.46) && same(h, 0.5) && same(x, 0.05), "F2 a window of a new one's size stays one (not a phone's size in the corner)");
    FRAME(0.01, 0.04, 0.98, 0.86);
    check(MSBDTVFrameConvert(&x, &y, &w, &h, 1280, 2560, 2560, 0.46, 0.5) && same(w, 0.49) && same(h, 0.5) && same(x + w / 2, 0.5) && same(y + h / 2, 0.47), "F3 a big window keeps its points and its middle");
    FRAME(0.7, 0.6, 0.2, 0.3);
    check(MSBDTVFrameConvert(&x, &y, &w, &h, 1280, 2560, 2560, 0.46, 0.5) && same(w, 0.2) && same(h, 0.3), "F4 a small window does not get smaller");
    FRAME(0.6, 0.55, 0.39, 0.42);
    check(MSBDTVFrameConvert(&x, &y, &w, &h, 2560, 1280, 2560, 0.46, 0.5) && same(w, 0.78) && same(h, 0.84) && x >= 0 && x + w <= 1.0001 && y >= 0 && y + h <= 1.0001, "F5 Larger Text: its points again, all of it on the desktop");
    FRAME(0.1, 0.1, 0.9, 0.9);
    check(MSBDTVFrameConvert(&x, &y, &w, &h, 2560, 1280, 2560, 0.46, 0.5) && w <= 0.98 && h <= 0.92, "F6 ... and never the whole display (that is another state)");
    FRAME(0.01, 0.04, 0.98, 0.86);
    check(MSBDTVFrameConvert(&x, &y, &w, &h, 0, 2560, 3840, 0.46, 0.5) && same(w, 0.735) && same(h, 0.645), "F7 kept by a version that did not say its size: the size it had then (1920 points at 4K)");
    FRAME(0, 0.0208, 0.5, 0.9222);   // (the left half at 2560 points, to 1920: the free height is less of the display there)
    MSBDTVFrameConvert(&x, &y, &w, &h, 2560, 1920, 3840, 0.46, 0.5); MSBDTVFrameAboveDock(&y, &h, 0.0278, 0.9222);
    check(same(y, 0.0278) && same(h, 0.8944) && same(w, 0.6667), "F8 a full-height window ends at the Dock, not under it");
    FRAME(0.5, 0.5, 0.3, 0.6); MSBDTVFrameAboveDock(&y, &h, 0.03, 0.92);
    check(same(h, 0.6) && same(y, 0.32), "F9 a lower one goes up and keeps its size");
    FRAME(0.5, 0.2, 0.3, 0.6); MSBDTVFrameAboveDock(&y, &h, 0.03, 0.92); check(same(y, 0.2) && same(h, 0.6), "F10 one that ends above the Dock stays");
    MSBDTVFrameAboveDock(&y, &h, 0, 0); check(same(y, 0.2) && same(h, 0.6), "F11 no free height known: untouched");
    printf("%s\n", gFails ? "test-ext15scale: FAILED" : "test-ext15scale: all pass");
    return gFails > 0;
}
