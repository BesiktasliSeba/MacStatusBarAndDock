// test-motionsprings.c -- the numbers of common/MotionSprings.h (see test-motionsprings.sh)
#include <stdio.h>
#include <string.h>
#include "MotionSprings.h"
static int bad;
static void ok(int is, const char *what) { printf("%s  %s\n", is ? "PASS" : "FAIL", what); if (!is) bad = 1; }
static double peak(MSBDSpring s) { double m = 0; for (double t = 0; t < 2; t += 0.001) m = fmax(m, MSBDSpringAt(s, 0, t)); return m - 1; }
static double when(MSBDSpring s, double at) { for (double t = 0; t < 2; t += 0.001) if (MSBDSpringAt(s, 0, t) >= at) return t; return 9; }
int main(void) {
    struct { const char *n; MSBDSpring s; double lo, hi; } all[] = {
        { "arrive", kMSBDSpringArrive, 0.03, 0.07 }, { "place", kMSBDSpringPlace, 0.008, 0.025 }, { "let go", kMSBDSpringLetGo, 0.02, 0.05 }, { "land", kMSBDSpringLand, 0.012, 0.03 }, { "calm", kMSBDSpringCalm, -1, 0.0 } };
    char line[200];
    for (int i = 0; i < 5; i++) {
        MSBDSpring s = all[i].s; double p = peak(s), T = MSBDSpringSettle(s);
        snprintf(line, sizeof line, "%s: goes %.1f %% past its place (%s), once", all[i].n, p * 100, all[i].hi > 0 ? "a little" : "never"); ok(p >= all[i].lo && p <= all[i].hi, line);
        snprintf(line, sizeof line, "%s: nearly there in %.0f ms, at rest after %.0f ms", all[i].n, when(s, 0.9) * 1000, T * 1000); ok(when(s, 0.9) < 0.23 && T < 0.65 && fabs(MSBDSpringAt(s, 0, T) - 1) < 0.0015, line);
        // the closed form against the movement worked out step by step (mass 1, our stiffness and damping), from rest and with a start speed
        double worst = 0;
        for (int k = 0; k < 3; k++) { double v0 = k * 4 - 4, x = 0, v = v0, h = 1e-5; int n = 0;
            for (double t = 0; t < 0.6; t += h, n++) { if (n % 2000 == 0) worst = fmax(worst, fabs(x - MSBDSpringAt(s, v0, t))); v += (MSBDSpringStiffness(s) * (1 - x) - MSBDSpringDamping(s) * v) * h; x += v * h; } }
        snprintf(line, sizeof line, "%s: the formula is the spring (off by %.5f at most)", all[i].n, worst); ok(worst < 0.002, line);
    }
    { MSBDSpring s = kMSBDSpringArrive; double z = MSBDSpringRatio(s), w = MSBDSpringOmega(s), T = MSBDSpringSettle(s); ok(fabs(z / sqrt(1 - z * z) * exp(-z * w * T) - 0.001) < 1e-9, "UIKit's rule gives this spring for this time"); }
    // the hand
    { MSBDHand h = { .n = 0 }; double vx, vy;
      MSBDHandSpeed(&h, 1, &vx, &vy); ok(vx == 0 && vy == 0, "hand: no moves, no speed");
      for (int i = 0; i < 40; i++) MSBDHandAt(&h, 1 + i * 0.008, i * 8, -i * 4);
      MSBDHandSpeed(&h, 1 + 39 * 0.008 + 0.01, &vx, &vy); ok(fabs(vx - 1000) < 1 && fabs(vy + 500) < 1, "hand: its speed as it lets go");
      MSBDHandSpeed(&h, 1 + 39 * 0.008 + 0.2, &vx, &vy); ok(vx == 0 && vy == 0, "hand: it stood still before it let go");
      double t = 1 + 39 * 0.008, x = 39 * 8; for (int i = 1; i <= 12; i++) MSBDHandAt(&h, t + i * 0.008, x - i * 8, 0);
      MSBDHandSpeed(&h, t + 0.1, &vx, &vy); ok(vx < -900, "hand: only its last way counts, not where it came from");
      MSBDHand g = { .n = 0 }; for (int i = 0; i < 12; i++) MSBDHandAt(&g, 1 + i * 0.016, i < 7 ? i * 16 : 96 - (i - 6) * 16, 0);   // (60 moves a second)
      MSBDHandSpeed(&g, 1 + 11 * 0.016, &vx, &vy); ok(vx < -900, "hand: ... also when its moves come more slowly"); }
    // dropped with nothing to snap to
    { ok(MSBDDropSwing(100, 14) == 0, "drop: put down slowly, it stays"); ok(MSBDDropSwing(600, 14) > 2 && MSBDDropSwing(600, 14) < 14, "drop: let go in mid-move, it swings on a little"); ok(MSBDDropSwing(9000, 14) == 14, "drop: thrown, never further than that");
      double m = 0, back = 0; for (double t = 0; t < 0.6; t += 0.0005) { double d = MSBDDropAt(10, t); m = fmax(m, d); back = fmin(back, d); }
      ok(fabs(m - 10) < 0.05, "drop: as far as asked"); ok(back > -1.0 && MSBDDropAt(10, 0) == 0 && fabs(MSBDDropAt(10, MSBDSpringSettle(kMSBDSpringLetGo))) < 0.05, "drop: back in its place at the end"); }
    // pages of 1000 points, four of them
    { struct { double start, x, speed, to; const char *n; } p[] = {
        { 1000, 1100, 0, 1000, "a tenth of a page goes back" }, { 1000, 1250, 0, 2000, "a quarter of a page turns it" }, { 1000, 750, 0, 0, "... and back" }, { 1000, 1080, 900, 2000, "a flick turns it" }, { 1000, 920, -900, 0, "... and back" },
        { 1000, 1080, -900, 1000, "pulled one way and flicked the other: it stays" }, { 3000, 3100, 900, 3000, "there is none after the last" }, { 0, -60, -900, 0, "there is none before the first" }, { 1000, 1000, 0, 1000, "touched only: it stays" }, { 1000, 2600, 0, 3000, "dragged over two pages" } };
      for (unsigned i = 0; i < sizeof p / sizeof *p; i++) { double to = MSBDPageLands(p[i].start, p[i].x, p[i].speed, 1000, 3000); snprintf(line, sizeof line, "pages: %s (%.0f)", p[i].n, to); ok(to == p[i].to, line); } 
      ok(MSBDPageLands(0, 300, 2000, 1000, 0) == 0, "pages: one page only"); }
    { ok(MSBDPagePulled(500, 1000, 3000) == 500 && MSBDPagePulled(0, 1000, 3000) == 0 && MSBDPagePulled(3000, 1000, 3000) == 3000, "pages: under the hand as it is");
      double a = MSBDPagePulled(-100, 1000, 3000), b = MSBDPagePulled(3100, 1000, 3000); ok(a < -40 && a > -60 && fabs(b - 3000 + a) < 1e-9, "pages: past an end about half as far, the same at both"); ok(MSBDPagePulled(-100000, 1000, 3000) > -1000, "pages: never pulled away"); }
    return bad;
}
