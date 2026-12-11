// test-zoomstill.c -- Mac test of the green light's zoom geometry (common/ZoomStill.h, FB06 part A): the window's picture grows at ONE scale until
// its content area covers the screen (centred across, its top at the screen's top), and the way back puts the full-screen picture into the window
// at one scale covering its content area. Every iPad's screen both ways, the TV, windows of many shapes, bars of every engine. Run by
// test-zoomstill.sh (which also builds a made-to-fail copy with two scales: it must FAIL here).
#include <stdio.h>
#include <math.h>
#include "../common/ZoomStill.h"
static int fails = 0, checks = 0;
static void Expect(const char *what, int ok) { checks++; if (!ok) { fails++; printf("FAIL  %s\n", what); } }
static int Near(double a, double b) { return fabs(a - b) < 1e-6 * fmax(1.0, fmax(fabs(a), fabs(b))); }
int main(void) {
    const CGSize screens[] = { {1194, 834}, {834, 1194}, {1366, 1024}, {1024, 1366}, {1024, 768}, {768, 1024}, {2560, 1440} };
    const CGRect windows[] = { {{100, 80}, {600, 420}}, {{40, 30}, {900, 700}}, {{0, 24}, {1194, 790}}, {{300, 60}, {420, 700}}, {{10, 200}, {1000, 300}},
                               {{-120, 50}, {700, 500}}, {{500, 400}, {320, 240}}, {{0, 0}, {834, 1194}}, {{20, 20}, {1300, 960}} };
    const CGFloat bars[] = { 0.0, 24.0, 28.0, 44.0 };
    int grows = 0, backs = 0;
    for (unsigned n = 0; n < (sizeof screens / sizeof *screens) * (sizeof windows / sizeof *windows) * (sizeof bars / sizeof *bars); n++) {
        unsigned nb = sizeof bars / sizeof *bars, nw = sizeof windows / sizeof *windows;
        CGSize sc = screens[n / (nb * nw)]; CGRect w = windows[(n / nb) % nw]; CGFloat bar = bars[n % nb];
        char what[256];
        CGFloat s = -1.0;
        CGRect to = MSBDZoomGrownFrame(w, bar, sc, &s);
        snprintf(what, sizeof what, "grow: screen %.0fx%.0f, window %.0fx%.0f at %.0f,%.0f, bar %.0f", sc.width, sc.height, w.size.width, w.size.height, w.origin.x, w.origin.y, bar);
        Expect(what, !CGRectIsNull(to) && s > 0.0);
        if (CGRectIsNull(to) || s <= 0.0) continue;
        grows++;
        // one scale for both sides: the grown window keeps its shape exactly
        Expect(what, Near(to.size.width / w.size.width, s) && Near(to.size.height / w.size.height, s));
        // the content area covers the screen: its top at the screen's top, its bottom at or below the screen's bottom, both sides past the edges
        Expect(what, Near(to.origin.y + bar * s, 0.0) && to.origin.y + to.size.height >= sc.height - 1e-6);
        Expect(what, to.origin.x <= 1e-6 && to.origin.x + to.size.width >= sc.width - 1e-6);
        // centred across
        Expect(what, Near(to.origin.x, (sc.width - to.size.width) / 2.0));
        // the least such scale: one side of the content area is exactly the screen's
        Expect(what, Near(w.size.width * s, sc.width) || Near((w.size.height - bar) * s, sc.height));
        // the still's transform: one scale; the window's corners land on the grown view's corners
        CGAffineTransform t = MSBDZoomStillTransform(w, s);
        Expect(what, Near(t.a, s) && Near(t.d, s) && t.b == 0.0 && t.c == 0.0);
        double x0 = -w.origin.x + t.a * w.origin.x + t.tx, y0 = -w.origin.y + t.d * w.origin.y + t.ty;
        double x1 = -w.origin.x + t.a * (w.origin.x + w.size.width) + t.tx, y1 = -w.origin.y + t.d * (w.origin.y + w.size.height) + t.ty;
        Expect(what, Near(x0, 0.0) && Near(y0, 0.0) && Near(x1, to.size.width) && Near(y1, to.size.height));
        // the way back into the same window
        CGFloat k = -1.0;
        CGRect pic = MSBDZoomBackFrame(sc, w.size, bar, &k);
        snprintf(what, sizeof what, "back: screen %.0fx%.0f into window %.0fx%.0f, bar %.0f", sc.width, sc.height, w.size.width, w.size.height, bar);
        Expect(what, !CGRectIsNull(pic) && k > 0.0);
        if (CGRectIsNull(pic) || k <= 0.0) continue;
        backs++;
        Expect(what, Near(pic.size.width / sc.width, k) && Near(pic.size.height / sc.height, k));          // one scale: the screen's shape kept
        Expect(what, Near(pic.origin.y, bar) && pic.origin.y + pic.size.height >= w.size.height - 1e-6);   // from the content area's top, to the bottom or past it
        Expect(what, pic.origin.x <= 1e-6 && pic.origin.x + pic.size.width >= w.size.width - 1e-6);        // both sides covered
        Expect(what, Near(pic.origin.x, (w.size.width - pic.size.width) / 2.0));                            // centred across (cropped evenly)
        Expect(what, Near(pic.size.width, w.size.width) || Near(pic.size.height, w.size.height - bar));     // the least such scale
    }
    printf("grow + back geometry: %d growths, %d ways back\n", grows, backs);
    Expect("every combination checked (7 screens x 9 windows x 4 bars, both ways)", grows == 252 && backs == 252);
    // nothing sensible: CGRectNull, never a zero or infinite scale
    CGFloat s = 7.0;
    Expect("grow: an empty window, a bar as tall as the window, a negative bar or an empty screen give no zoom",
           CGRectIsNull(MSBDZoomGrownFrame(CGRectMake(0, 0, 0, 300), 0, CGSizeMake(1194, 834), &s))
           && CGRectIsNull(MSBDZoomGrownFrame(CGRectMake(0, 0, 400, 24), 24, CGSizeMake(1194, 834), &s))
           && CGRectIsNull(MSBDZoomGrownFrame(CGRectMake(0, 0, 400, 300), -5, CGSizeMake(1194, 834), &s))
           && CGRectIsNull(MSBDZoomGrownFrame(CGRectMake(0, 0, 400, 300), 24, CGSizeMake(0, 834), &s)) && s == 7.0);
    Expect("grow: NaN sizes give no zoom", CGRectIsNull(MSBDZoomGrownFrame(CGRectMake(0, 0, NAN, 300), 24, CGSizeMake(1194, 834), NULL)));
    Expect("back: an empty picture or window, or a bar as tall as the window, give nothing",
           CGRectIsNull(MSBDZoomBackFrame(CGSizeMake(0, 834), CGSizeMake(600, 400), 24, NULL)) && CGRectIsNull(MSBDZoomBackFrame(CGSizeMake(1194, 834), CGSizeMake(600, 24), 24, NULL))
           && CGRectIsNull(MSBDZoomBackFrame(CGSizeMake(1194, 834), CGSizeMake(600, 400), -1, NULL)));
    // Aerial's numbers before the move (1.7.8, DMAerialToFullScreen): s = MAX(W / w, H / (h - 24)), to = ((W - w s) / 2, -24 s, w s, h s)
    { CGRect f = CGRectMake(150, 90, 640, 480); CGFloat a = 0; CGRect to = MSBDZoomGrownFrame(f, 24.0, CGSizeMake(1194, 834), &a);
      double s0 = fmax(1194.0 / 640.0, 834.0 / (480.0 - 24.0));
      Expect("Aerial's own zoom unchanged by the move (its scale and frame, bar 24)", Near(a, s0) && Near(to.origin.x, (1194.0 - 640.0 * s0) / 2.0) && Near(to.origin.y, -24.0 * s0)
             && Near(to.size.width, 640.0 * s0) && Near(to.size.height, 480.0 * s0)); }
    // the bar reading
    Expect("bar: a reading in range is kept", MSBDZoomBarFrom(24.0, 500.0) == 24.0 && MSBDZoomBarFrom(250.0, 500.0) == 250.0);
    Expect("bar: none, negative or more than half the window counts as no bar", MSBDZoomBarFrom(0.0, 500.0) == 0.0 && MSBDZoomBarFrom(-3.0, 500.0) == 0.0
           && MSBDZoomBarFrom(251.0, 500.0) == 0.0 && MSBDZoomBarFrom(NAN, 500.0) == 0.0);
    Expect("the hold MSBD_FB06_SHIPPED is 1", MSBD_FB06_SHIPPED == 1);
    printf("zoomstill: %d checks, %d failed\n", checks, fails);
    return fails ? 1 : 0;
}
