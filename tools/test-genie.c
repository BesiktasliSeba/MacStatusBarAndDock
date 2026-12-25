// test-genie.c -- Mac test of the Genie's rule (common/GenieRule.h), run by test-genie.sh (which also builds made-to-fail copies). Windows of many sizes and
// places over a Dock at the bottom, the left, the right and the top, the way in, the way back and one turned round on the way.
#include <stdio.h>
#include <stdlib.h>
#include "../common/GenieRule.h"
static int fails = 0, checks = 0;
static void Expect(const char *what, bool ok) { checks++; if (!ok) { if (fails < 40) printf("FAIL  %s\n", what); fails++; } }
static bool Near(double a, double b, double e) { return fabs(a - b) <= e; }
static CGPoint F[kMSBDGeniePoints], T[kMSBDGeniePoints];
#define AT(r, c) ((r) * (kMSBDGenieCols + 1) + (c))
static double Along(const MSBDGenie *g, CGPoint p) { return g->way == MSBDGenieDown ? p.y : g->way == MSBDGenieUp ? g->h - p.y : g->way == MSBDGenieRight ? p.x : g->w - p.x; }
static double Across(const MSBDGenie *g, CGPoint p) { return g->way == MSBDGenieDown || g->way == MSBDGenieUp ? p.x : p.y; }
int main(int argc, char **argv) {
    // screen 1194 x 834 and 834 x 1194, windows anywhere, an icon of the Dock at each side
    struct { CGRect win, icon; int way; } cases[] = {
        { {{200, 60}, {620, 440}}, {{560, 762}, {52, 52}}, MSBDGenieDown }, { {{0, 24}, {1194, 700}}, {{180, 762}, {52, 52}}, MSBDGenieDown }, { {{700, 300}, {480, 440}}, {{260, 762}, {52, 52}}, MSBDGenieDown },
        { {{-80, 200}, {500, 590}}, {{900, 762}, {64, 64}}, MSBDGenieDown }, { {{40, 40}, {754, 1000}}, {{400, 1120}, {52, 52}}, MSBDGenieDown }, { {{300, 200}, {500, 610}}, {{520, 762}, {52, 52}}, MSBDGenieDown },
        { {{200, 60}, {620, 440}}, {{14, 300}, {52, 52}}, MSBDGenieLeft }, { {{90, 30}, {900, 780}}, {{14, 700}, {52, 52}}, MSBDGenieLeft }, { {{500, 400}, {420, 380}}, {{14, 90}, {52, 52}}, MSBDGenieLeft },
        { {{200, 60}, {620, 440}}, {{1128, 300}, {52, 52}}, MSBDGenieRight }, { {{90, 30}, {900, 780}}, {{1128, 700}, {52, 52}}, MSBDGenieRight }, { {{200, 200}, {500, 500}}, {{400, 10}, {40, 40}}, MSBDGenieUp },
        { {{200, 684}, {300, 160}}, {{330, 735}, {52, 52}}, MSBDGenieDown }, { {{200, 40}, {620, 790}}, {{560, 762}, {52, 52}}, MSBDGenieDown },
        { {{40, 700}, {700, 1000}}, {{400, 1120}, {52, 52}}, MSBDGenieDown } };   // (the last three reach down past the Dock, the last one most of its way: dragged out at the bottom)
    int n = sizeof cases / sizeof *cases; char what[200];
    MSBDGenieFlight in = MSBDGenieFly(true), out = MSBDGenieFly(false);
    for (int k = 0; k < n; k++) {
        MSBDGenie g; CGRect ic = CGRectOffset(cases[k].icon, -cases[k].win.origin.x, -cases[k].win.origin.y);
        snprintf(what, sizeof what, "window %d makes a funnel", k); bool made = MSBDGenieMake(cases[k].win.size, ic, cases[k].way, &g); Expect(what, made); if (!made) continue;
        // flat: every point where it is
        MSBDGenieBeads b; memset(&b, 0, sizeof b); MSBDGenieShape(&g, &b, F, T);
        bool same = true; for (int i = 0; i < kMSBDGeniePoints; i++) same &= Near(F[i].x, T[i].x, 1e-9) && Near(F[i].y, T[i].y, 1e-9);
        snprintf(what, sizeof what, "window %d: before it leaves nothing is moved", k); Expect(what, same);
        snprintf(what, sizeof what, "window %d: its shadow is taken along (points past every edge)", k);
        Expect(what, Near(Along(&g, F[0]), -kMSBDGeniePast, 1e-6) && Near(Across(&g, F[0]), -kMSBDGeniePast, 1e-6) && Near(Along(&g, F[kMSBDGeniePoints - 1]), g.length + kMSBDGeniePast, 1e-6) && Near(Across(&g, F[kMSBDGeniePoints - 1]), g.across + kMSBDGeniePast, 1e-6));
        // a window that clips itself: exactly its own outline with its round corners, nothing past it, nothing moved before it leaves, no fold on the way
        for (int c = 0; c < 2; c++) {
            MSBDGenie q = g; double rad = c ? 12.0 : 0.0; MSBDGenieClips(&q, rad); MSBDGenieShape(&q, &b, F, T);
            double x0 = 1e9, x1 = -1e9, y0 = 1e9, y1 = -1e9, off = 0, area = 0, edge = 0; bool fold = false;
            for (int i = 0; i < kMSBDGeniePoints; i++) { x0 = fmin(x0, F[i].x); x1 = fmax(x1, F[i].x); y0 = fmin(y0, F[i].y); y1 = fmax(y1, F[i].y); off = fmax(off, fmax(fabs(F[i].x - T[i].x), fabs(F[i].y - T[i].y))); }
            for (int r = 0; r <= kMSBDGenieRows; r++) {
                double a = Along(&q, F[AT(r, 0)]), wide = Across(&q, F[AT(r, kMSBDGenieCols)]) - Across(&q, F[AT(r, 0)]), end = fmin(a, q.length - a), up = rad - end;
                double want = q.across - (end < rad ? 2 * (rad - sqrt(fmax(0, rad * rad - up * up))) : 0); edge = fmax(edge, fabs(wide - want));
                if (r) { double a0 = Along(&q, F[AT(r - 1, 0)]), w0 = Across(&q, F[AT(r - 1, kMSBDGenieCols)]) - Across(&q, F[AT(r - 1, 0)]); area += (a - a0) * (wide + w0) / 2; if (a <= a0) fold = true; }
            }
            snprintf(what, sizeof what, "window %d clips itself, corners %.0f: its own outline and nothing past it, nothing moved (%.1f..%.1f x %.1f..%.1f, %.2g off its arcs)", k, rad, x0, x1, y0, y1, edge);
            Expect(what, Near(x0, 0, 1e-6) && Near(x1, q.w, 1e-6) && Near(y0, 0, 1e-6) && Near(y1, q.h, 1e-6) && off < 1e-9 && edge < 1e-6 && !fold);
            snprintf(what, sizeof what, "window %d clips itself, corners %.0f: they are cut off (%.1f of %.1f square points)", k, rad, q.w * q.h - area, (4 - M_PI) * rad * rad);
            Expect(what, fabs(q.w * q.h - area - (4 - M_PI) * rad * rad) < 0.1 * rad * rad + 1e-6);
            fold = false; for (double t = 0; t <= MSBDGenieTime(&in); t += 1.0 / 60.0) { MSBDGenieBeads m = MSBDGenieBeadsAt(&in, t); MSBDGenieShape(&q, &m, F, T); for (int r = 1; r <= kMSBDGenieRows; r++) if (Along(&q, T[AT(r, 0)]) < Along(&q, T[AT(r - 1, 0)]) - 1e-9) fold = true; }
            snprintf(what, sizeof what, "window %d clips itself, corners %.0f: a row folds over on its way", k, rad); Expect(what, !fold);
        }
        // in the Dock: inside the icon, at one scale, in its middle
        for (int r = 0; r <= kMSBDGenieRows; r++) b.x[r] = 1.0; b.pinch = 1.0; MSBDGenieShape(&g, &b, F, T);
        CGPoint p = T[AT(1, 1)], q = T[AT(kMSBDGenieRows - 1, kMSBDGenieCols - 1)]; double x0 = fmin(p.x, q.x), x1 = fmax(p.x, q.x), y0 = fmin(p.y, q.y), y1 = fmax(p.y, q.y);
        snprintf(what, sizeof what, "window %d ends in its icon, at one scale, in its middle", k);
        Expect(what, x0 >= ic.origin.x - 1e-6 && x1 <= CGRectGetMaxX(ic) + 1e-6 && y0 >= ic.origin.y - 1e-6 && y1 <= CGRectGetMaxY(ic) + 1e-6
               && Near((x1 - x0) / g.w, (y1 - y0) / g.h, 1e-6) && Near((x0 + x1) / 2, CGRectGetMidX(ic), 1e-6) && Near((y0 + y1) / 2, CGRectGetMidY(ic), 1e-6) && (Near(x1 - x0, ic.size.width, 1e-6) || Near(y1 - y0, ic.size.height, 1e-6)));
        // on the way, both ways and turned round at five moments: no fold, never wider than its own width, never beyond the icon, inside window and icon
        for (int way = 0; way < 12; way++) {
            MSBDGenieFlight f = way == 0 ? in : way == 1 ? out : way < 7 ? MSBDGenieTurn(&in, 0.08 * (way - 1)) : MSBDGenieTurn(&out, 0.08 * (way - 6));
            bool fold = false, wide = false, past = false, thin = false, away = false;
            for (double t = 0; t <= MSBDGenieTime(&f) + 0.05; t += 1.0 / 120.0) {
                b = MSBDGenieBeadsAt(&f, t); MSBDGenieShape(&g, &b, F, T);
                for (int r = 0; r <= kMSBDGenieRows; r++) {
                    double a = Along(&g, T[AT(r, 0)]), l = Across(&g, T[AT(r, 1)]), e = Across(&g, T[AT(r, kMSBDGenieCols - 1)]);
                    if (r && a < Along(&g, T[AT(r - 1, 0)]) - 1e-9) fold = true;
                    if (e - l > g.across + 1e-6) wide = true;
                    if (e - l < (g.side1 - g.side0) - 1e-6) thin = true;
                    if (l < fmin(0, g.side0) - 1e-6 || e > fmax(g.across, g.side1) + 1e-6) away = true;
                    if (r >= 1 && r < kMSBDGenieRows && (a > fmax(g.near1, g.length) + 0.09 * fmax(0, g.length - g.near0) + 1e-6 || a < -0.09 * g.near1)) past = true;
                }
            }
            snprintf(what, sizeof what, "window %d, flight %d: %s%s%s%s%s", k, way, fold ? "a row folds over; " : "", wide ? "wider than the window; " : "", thin ? "thinner than its place; " : "", past ? "past its two ends; " : "", away ? "outside window and icon" : "");
            Expect(what, !fold && !wide && !past && !thin && !away);
        }
        // a funnel: half way in, the near edge is narrower than the far one, and the far one has hardly moved
        b = MSBDGenieBeadsAt(&in, 0.15); MSBDGenieShape(&g, &b, F, T);
        double farW = Across(&g, T[AT(1, kMSBDGenieCols - 1)]) - Across(&g, T[AT(1, 1)]), nearW = Across(&g, T[AT(kMSBDGenieRows - 1, kMSBDGenieCols - 1)]) - Across(&g, T[AT(kMSBDGenieRows - 1, 1)]);
        snprintf(what, sizeof what, "window %d: a funnel after 0.15 s (far edge %.0f, near edge %.0f of %.0f)", k, farW, nearW, g.across); Expect(what, nearW < 0.72 * farW && farW > 0.9 * g.across);
    }
    // the springs: in without a bounce and the near edge first; back with one small bounce and the far edge first
    double most = 0, least = 0; bool down = true, nearFirst = true, farFirst = true;
    for (double t = 0; t < 1.2; t += 1.0 / 240.0) for (int r = 0; r <= kMSBDGenieRows; r++) {
        double a = MSBDGenieRowAt(&in, r, t), c = MSBDGenieRowAt(&in, r, t + 1.0 / 240.0), o = MSBDGenieRowAt(&out, r, t);
        if (c < a - 1e-9) down = false; if (a > most) most = a; if (o < least) least = o;
        if (r && a < MSBDGenieRowAt(&in, r - 1, t) - 1e-9) nearFirst = false;
        if (r && t < 0.2 && o < MSBDGenieRowAt(&out, r - 1, t) - 1e-9) farFirst = false;
    }
    Expect("in: never back, never past the Dock", down && most <= 1.0);
    Expect("in: the edge near the Dock leaves first", nearFirst && MSBDGenieRowAt(&in, kMSBDGenieRows, 0.12) > MSBDGenieRowAt(&in, 0, 0.12) + 0.1);
    Expect("back: the far edge comes out first", farFirst && MSBDGenieRowAt(&out, 0, 0.12) < MSBDGenieRowAt(&out, kMSBDGenieRows, 0.12) - 0.1);
    snprintf(what, sizeof what, "back: it lands with one small bounce (%.1f %% past its place)", -100 * least); Expect(what, least < -0.005 && least > -0.05);
    double ti = MSBDGenieTime(&in), to = MSBDGenieTime(&out);
    snprintf(what, sizeof what, "how long: in %.2f s, back %.2f s", ti, to); Expect(what, ti > 0.38 && ti < 0.62 && to > 0.4 && to < 0.85);
    double from = 0, till = 0; for (double t = 0; t < 1.2; t += 1.0 / 480.0) { double a = MSBDGenieRowAt(&in, 0, t); if (a < 0.9) from = t; if (a < 1.0) till = t; }
    snprintf(what, sizeof what, "in: the Dock swallows it: the last tenth of the far edge's way in %.3f s", till - from); Expect(what, till - from < 0.09);
    Expect("in: solid until it is nearly in, gone at the end", MSBDGenieSolid(&in, from) > 0.99);
    Expect("in: solid at first, gone at the end", MSBDGenieSolid(&in, 0) == 1.0 && MSBDGenieSolid(&in, 0.2) > 0.99 && MSBDGenieSolid(&in, ti) < 0.01);
    Expect("back: not there at first, solid soon, and it stays so", MSBDGenieSolid(&out, 0) < 0.01 && MSBDGenieSolid(&out, 0.12) > 0.99 && MSBDGenieSolid(&out, to) == 1.0);
    // turned round: every bead goes on from its place with its speed
    double jump = 0, kick = 0; for (int way = 0; way < 2; way++) for (double at = 0.03; at < 0.5; at += 0.03) {
        const MSBDGenieFlight *f = way ? &out : &in; MSBDGenieFlight n2 = MSBDGenieTurn(f, at); MSBDGenieBeads a = MSBDGenieBeadsAt(f, at);
        for (int r = 0; r <= kMSBDGenieRows; r++) { double h = 1e-4, x0 = MSBDGenieRowAt(&n2, r, 0), v = (MSBDGenieRowAt(&n2, r, h) - x0) / h; jump = fmax(jump, fabs(x0 - a.x[r])); if (fabs(a.x[r] - (n2.in ? 1 : 0)) > 0.01 && a.x[r] < 0.999) kick = fmax(kick, fabs(v - a.v[r])); }
        jump = fmax(jump, fabs(MSBDGeniePinchAt(&n2, 0) - a.pinch));
    }
    snprintf(what, sizeof what, "turned round on the way: no jump (%.6f), no kick (%.3f ways per second)", jump, kick); Expect(what, jump < 1e-3 && kick < 0.25);
    bool ends = true; for (double at = 0.02; at < 0.6; at += 0.04) { MSBDGenieFlight a = MSBDGenieTurn(&in, at), c = MSBDGenieTurn(&out, at); double tl = MSBDGenieTime(&a), tc = MSBDGenieTime(&c); if (tl > 1.1 || tc > 1.1) ends = false; for (int r = 0; r <= kMSBDGenieRows; r++) if (fabs(MSBDGenieRowAt(&a, r, tl)) > 0.01) ends = false; if (MSBDGenieSolid(&c, tc) > 0.01) ends = false; }
    Expect("turned round: it ends where it was sent", ends);
    // a Dock on the left is the one on the right in a mirror
    MSBDGenie l, r; CGSize ws = CGSizeMake(620, 440); MSBDGenieMake(ws, CGRectMake(-186, 240, 52, 52), MSBDGenieLeft, &l); MSBDGenieMake(ws, CGRectMake(620 + 134, 240, 52, 52), MSBDGenieRight, &r);
    MSBDGenieBeads b = MSBDGenieBeadsAt(&in, 0.2); static CGPoint T2[kMSBDGeniePoints]; MSBDGenieShape(&l, &b, F, T); MSBDGenieShape(&r, &b, F, T2); bool mirror = true;
    for (int i = 0; i < kMSBDGeniePoints; i++) mirror &= Near(620 - T[i].x, T2[i].x, 1e-6) && Near(T[i].y, T2[i].y, 1e-6);
    Expect("left and right: the same funnel in a mirror", mirror);
    // no funnel: today's effect goes
    MSBDGenie g; Expect("no funnel: the place beside the window, a window as small as the icon, no size, not a number, no such side",
        !MSBDGenieMake(CGSizeMake(600, 700), CGRectMake(700, 60, 52, 52), MSBDGenieDown, &g) && !MSBDGenieMake(CGSizeMake(50, 50), CGRectMake(0, 300, 64, 64), MSBDGenieDown, &g) && !MSBDGenieMake(CGSizeMake(0, 700), CGRectMake(0, 900, 52, 52), MSBDGenieDown, &g)
        && !MSBDGenieMake(CGSizeMake(NAN, 700), CGRectMake(0, 900, 52, 52), MSBDGenieDown, &g) && !MSBDGenieMake(CGSizeMake(600, 400), CGRectNull, MSBDGenieDown, &g) && !MSBDGenieMake(CGSizeMake(600, 400), CGRectMake(0, 900, 52, 52), 7, &g));
    Expect("late: 20 pictures in half a second are too few, 28 are enough, an unread count and a cut flight say nothing", MSBDGenieWasLate(20, 0.5) && !MSBDGenieWasLate(28, 0.5) && !MSBDGenieWasLate(60, 0.5) && !MSBDGenieWasLate(0, 0.5) && !MSBDGenieWasLate(-1, 0.5) && !MSBDGenieWasLate(3, 0.1));
    Expect("late, played twice as fast: 10 to 13 pictures in 0.233 s are 60 a second, 7 are 30", !MSBDGenieWasLate(10, 0.2333) && !MSBDGenieWasLate(13, 0.2333) && MSBDGenieWasLate(7, 0.2333) && MSBDGenieWasLate(14, 0.4667) && MSBDGenieWasLate(10, 0.3333) && !MSBDGenieWasLate(16, 0.3333));
    Expect("late: 60 a second is held with three pictures missed, 50 is not (0.47 s and 0.67 s)", !MSBDGenieWasLate(28, 0.4667) && !MSBDGenieWasLate(25, 0.4667) && MSBDGenieWasLate(21, 0.4667) && !MSBDGenieWasLate(37, 0.6667) && MSBDGenieWasLate(31, 0.6667));
    MSBDGeniePace p; memset(&p, 0, sizeof p); bool at0 = MSBDGenieKeepsUp(&p, 5.0);
    MSBDGenieCounted(&p, true, 5.0); bool one = MSBDGenieKeepsUp(&p, 5.0); MSBDGenieCounted(&p, false, 6.0); MSBDGenieCounted(&p, true, 7.0);
    Expect("one late flight, and one more after one on time: the Genie stays", at0 && one && MSBDGenieKeepsUp(&p, 7.0));
    MSBDGenieCounted(&p, true, 10.0);
    Expect("two late ones in a row: ten minutes without it, then it is tried again", !MSBDGenieKeepsUp(&p, 10.0) && !MSBDGenieKeepsUp(&p, 609.0) && MSBDGenieKeepsUp(&p, 610.0));
    MSBDGenieCounted(&p, true, 10.4); bool same = MSBDGenieKeepsUp(&p, 610.0);
    Expect("a second window's late flight at that moment changes nothing", same);
    MSBDGenieCounted(&p, true, 700.0);
    Expect("late at once when it is tried again: twice as long", !MSBDGenieKeepsUp(&p, 1899.0) && MSBDGenieKeepsUp(&p, 1900.0));
    MSBDGenieCounted(&p, false, 2000.0); MSBDGenieCounted(&p, true, 2010.0); bool kept = MSBDGenieKeepsUp(&p, 2010.0); MSBDGenieCounted(&p, true, 2020.0);
    Expect("on time when it is tried again: all forgotten", kept && !MSBDGenieKeepsUp(&p, 2619.0) && MSBDGenieKeepsUp(&p, 2620.0));
    double t = 2620.0; for (int k = 0; k < 8; k++) { MSBDGenieCounted(&p, true, t); t = p.until; }
    Expect("late each time it is tried: never more than an hour without it", p.rest == 3600.0 && !MSBDGenieKeepsUp(&p, t - 1.0) && MSBDGenieKeepsUp(&p, t));
    if (argc > 1) {   // the points of one flight, for a picture: way (in, out, turn), window
        MSBDGenie s; int k = argc > 2 ? atoi(argv[2]) : 0; CGRect ic = CGRectOffset(cases[k].icon, -cases[k].win.origin.x, -cases[k].win.origin.y); MSBDGenieMake(cases[k].win.size, ic, cases[k].way, &s);
        MSBDGenieFlight f = !strcmp(argv[1], "out") ? out : in;
        printf("#%g %g %g %g %g %g %g %g\n", cases[k].win.origin.x, cases[k].win.origin.y, s.w, s.h, cases[k].icon.origin.x, cases[k].icon.origin.y, cases[k].icon.size.width, cases[k].icon.size.height);
        for (double t = 0; t <= MSBDGenieTime(&f) + 1e-9; t += kMSBDGenieStep) { MSBDGenieBeads a = MSBDGenieBeadsAt(&f, t); MSBDGenieShape(&s, &a, F, T); printf("@%.4f %.3f", t, MSBDGenieSolid(&f, t)); for (int i = 0; i < kMSBDGeniePoints; i++) printf(" %.1f %.1f", T[i].x, T[i].y); printf("\n"); }
        return 0;
    }
    printf("%d checks, %d failed\n", checks, fails);
    return fails ? 1 : 0;
}
