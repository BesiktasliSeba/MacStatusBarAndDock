// test-ext15r6.m: The iPadOS 15 desktop on an external display: rules cut out of statusbar/Ext15Desktop.m by
// test-ext15r6.sh (one-r6.inc), run against the cases reproduced on the device on 4 Dec.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#include "TitleBarRule.h"
#include "one-r6.inc"
static int gFail, gPass;
static void check(BOOL ok, NSString *what) { if (ok) { gPass++; printf("PASS  %s\n", what.UTF8String); } else { gFail++; printf("FAIL  %s\n", what.UTF8String); } }
static BOOL eq(CGPoint a, CGPoint b) { return fabs(a.x - b.x) < 0.01 && fabs(a.y - b.y) < 0.01; }
// -- fault 5: a drag across recentres, a trackpad at `rate` events/s moving (vx, vy) pt/s; the warp lands `lat` events after it is sent.
// Returns the motion the drag took minus the finger's real motion (pt; 0 = it follows exactly). old: the drag's rule before 58n.
static double simDrag(int rate, double vx, double vy, int lat, double seconds, BOOL old, int *warps) {
    CGPoint c = CGPointMake(597, 417); double W = 1194, H = 834, m = 150;
    CGPoint P = c, last = c, step = CGPointZero; double warpAt = 0, ax = 0, ay = 0, tx = 0, ty = 0; int landAt = -1, n = (int)(rate * seconds); *warps = 0;
    for (int i = 1; i <= n; i++) {
        double now = 100.0 + (double)i / rate;
        if (i == landAt) P = c;
        P.x += vx / rate; P.y += vy / rate; tx += vx / rate; ty += vy / rate;
        CGPoint L = P;
        if (old) {
            double dx = L.x - last.x, dy = L.y - last.y;
            BOOL ourWarp = now - warpAt < 0.12 && hypot(L.x - c.x, L.y - c.y) < 40;
            if (!ourWarp && hypot(dx, dy) < 200) { ax += dx; ay += dy; }
            last = L;
        } else { CGPoint d = XDragStep(L, c, &last, &step, &warpAt, now, 0.25, 400, NULL); ax += d.x; ay += d.y; }
        BOOL nearEdge = old ? L.x < m || L.y < m || L.x > W - m || L.y > H - m : XRecentreNear(L, CGSizeMake(W, H), step);
        if (XRecentreWarps(nearEdge, now, warpAt, old ? 0.12 : 0.25)) { warpAt = now; landAt = i + lat; (*warps)++; }
    }
    return hypot(ax - tx, ay - ty);
}
// -- fast moves: a finger swinging to and fro on one axis (a sine: `v` pt/s at its fastest, `amp` pt from end to end); the hidden pointer stops at
// the display's edges, as the real one does. Returns the furthest the cursor there got from the finger. old: the rule before (a landing = within 80 pt
// of the centre, the warp sent 150 pt before the edge at any speed).
static double simSwing(double W, double v, int rate, int lat, double amp, double phase, BOOL old) {
    CGPoint c = CGPointMake(W / 2, W / 2), last = c, step = CGPointZero; double x = c.x, tv = 0, truth = 0, worst = 0, warpAt = 0, om = 2 * v / amp; int landAt = -1;
    for (int i = 1; i <= 4 * rate; i++) {
        double now = 100.0 + (double)i / rate, m = amp / 2 * (sin(om * (double)i / rate + phase) - sin(om * (double)(i - 1) / rate + phase));
        if (i == landAt) x = c.x;
        truth += m; x = MIN(W, MAX(0, x + m));
        CGPoint L = CGPointMake(x, c.y); BOOL nearEdge;
        if (old) {
            BOOL landed = warpAt > 0 && now - warpAt < 0.25 && fabs(L.x - c.x) < 80;
            tv += landed ? L.x - c.x : L.x - last.x; if (landed) warpAt = 0;
            last = L; nearEdge = L.x < 150 || L.x > W - 150;
        } else { tv += XDragStep(L, c, &last, &step, &warpAt, now, 0.25, 400, NULL).x; nearEdge = XRecentreNearOn(L.x, W, step.x); }
        worst = MAX(worst, fabs(tv - truth));
        if (XRecentreWarps(nearEdge, now, warpAt, 0.25)) { warpAt = now; landAt = i + lat; }
    }
    return worst;
}
static double worstSwing(double W, double v, int rate, BOOL old) {
    const double wide[3] = { 600, 1500, 3000 }, high[3] = { 400, 900, 1500 }; double w = 0;
    for (int lat = 1; lat <= 4; lat++) for (int a = 0; a < 3; a++) for (int ph = 0; ph < 4; ph++) w = MAX(w, simSwing(W, v, rate, lat, W > 1000 ? wide[a] : high[a], ph, old));
    return w;
}
int main(void) {
    @autoreleasepool {
        // -- fault 2: the scene view under the title strip
        CGSize s = CGSizeMake(880, 540);
        check(eq(XSceneViewCenter(s, 1, 28), CGPointMake(440, 298)), @"1080p window: the scene view's centre is 28 pt below the box's top half (440, 298)");
        check(eq(XSceneViewCenter(s, 2, 56), CGPointMake(880, 596)), @"4K desktop (x2): centre (880, 596), the strip 56 px");
        check(eq(XSceneViewCenter(s, 1, 0), CGPointMake(440, 270)), @"full screen (no strip): centre (440, 270)");
        CGPoint want = XSceneViewCenter(s, 1, 28);
        check(XSceneViewMisplaced(CGPointMake(440, 270), s, want, s), @"KT's Notes (14:54): the view at the box's top (centre y 270) is misplaced");
        check(!XSceneViewMisplaced(want, s, want, s), @"a view where it belongs is left alone");
        check(!XSceneViewMisplaced(CGPointMake(440.3, 298.2), s, want, s), @"a sub-half-point difference is not a move");
        check(XSceneViewMisplaced(want, CGSizeMake(834, 1194), want, s), @"the app's own full-iPad size ({834, 1194}) is misplaced");
        check(XSceneViewMisplaced(CGPointMake(441, 298), s, want, s), @"one point sideways is misplaced");
        // -- fault 3: the double-click on a title strip
        CGPoint p = CGPointMake(705.9, 165.3);
        check(XStripDoubleClick(YES, 10.00, p, 10.07, p, 0.5, 6), @"58n-dev's double-click (~70 ms, same place, same window) is a double-click");
        check(XStripDoubleClick(YES, 10.00, p, 10.50, CGPointMake(p.x + 6, p.y - 6), 0.5, 6), @"at the limits (0.5 s, 6 pt) still a double-click");
        check(!XStripDoubleClick(YES, 10.00, p, 10.51, p, 0.5, 6), @"0.51 s apart: two clicks");
        check(!XStripDoubleClick(YES, 10.00, p, 10.10, CGPointMake(p.x + 7, p.y), 0.5, 6), @"7 pt apart: two clicks");
        check(!XStripDoubleClick(NO, 10.00, p, 10.07, p, 0.5, 6), @"on another window's strip: two clicks");
        check(!XStripDoubleClick(YES, 0, p, 0.07, p, 0.5, 6), @"no click before: not a double-click");
        check(!XStripDoubleClick(YES, 10.00, p, 9.90, p, 0.5, 6), @"a clock going back: not a double-click");
        check(XStripDoubleClick(YES, 10.00, p, 10.07, p, 0.5, 12) && !XStripDoubleClick(YES, 10.00, p, 10.07, CGPointMake(p.x + 13, p.y), 0.5, 12), @"the 4K desktop's slop (x2 = 12 px) scales");
        check([XStripDoubleClickVerb(MSBDTitleActionFor(MSBDTitleActionFromStored("fill"), false)) isEqualToString:@"fill"], @"KT's setting Fill -> the TV Window menu's Fill Screen (\"fill\")");
        check([XStripDoubleClickVerb(MSBDTitleActionFor(MSBDTitleActionFromStored("zoom"), false)) isEqualToString:@"titlezoom"], @"Zoom -> as large as the desktop allows in the window's own shape, as on the iPad");
        check([XStripDoubleClickVerb(MSBDTitleActionFor(MSBDTitleActionFromStored("minimize"), false)) isEqualToString:@"min"], @"Minimize -> the TV Window menu's Minimize (\"min\")");
        check(XStripDoubleClickVerb(MSBDTitleActionFor(MSBDTitleActionFromStored("none"), false)) == nil, @"Do Nothing -> nothing");
        check(XStripDoubleClickVerb(MSBDTitleActionFor(MSBDTitleActionFromStored(NULL), false)) == nil, @"never set -> nothing (the iPad's rule for app windows)");
        check(XStripDoubleClickVerb(MSBDTitleActionFor(MSBDTitleActionFromStored("bogus"), false)) == nil, @"an unknown stored value -> nothing");
        // -- fault 5: drags at a real trackpad's rates (KT: ~63 events/s) across many recentres
        struct { int rate; double vx, vy; int lat; } cs[] = { {60, 900, 0, 1}, {60, 900, 0, 3}, {63, -600, 350, 2}, {120, 900, 0, 1}, {120, 300, -300, 4}, {60, 250, 0, 2}, {120, 3000, 0, 2}, {60, 3000, 1500, 1} };
        for (unsigned i = 0; i < sizeof cs / sizeof cs[0]; i++) {
            int w = 0, wo = 0; double e = simDrag(cs[i].rate, cs[i].vx, cs[i].vy, cs[i].lat, 10, NO, &w), eo = simDrag(cs[i].rate, cs[i].vx, cs[i].vy, cs[i].lat, 10, YES, &wo);
            double path = hypot(cs[i].vx, cs[i].vy) * 10;
            check(w >= 3 && e < 0.001, [NSString stringWithFormat:@"drag at %d events/s, (%.0f, %.0f) pt/s, the warp landing %d events later: %d recentres in 10 s, the TV cursor follows exactly (off by %.4f pt of %.0f)", cs[i].rate, cs[i].vx, cs[i].vy, cs[i].lat, w, e, path]);
            if (i < 6) check(eo > 0.02 * path, [NSString stringWithFormat:@"  the rule before 58n fell behind by %.0f pt (%.0f %%) in the same drag", eo, 100 * eo / path]);
        }
        {   // the landing is the first event near the centre, once: the events after it are plain motion (a second "landing" would add the centre's offset again)
            CGPoint c = CGPointMake(597, 417), last = CGPointMake(1100, 417), step = CGPointMake(10, 0); double wa = 50; BOOL br = NO;
            CGPoint d1 = XDragStep(CGPointMake(607, 417), c, &last, &step, &wa, 50.02, 0.25, 400, &br);
            BOOL ok1 = br && wa == 0 && fabs(d1.x - 10) < 1e-9;
            CGPoint d2 = XDragStep(CGPointMake(617, 417), c, &last, &step, &wa, 50.03, 0.25, 400, &br);
            check(ok1 && !br && fabs(d2.x - 10) < 1e-9, @"the landing counts from the centre (10 pt), the next event from the landing (10 pt), not from the centre again");
            last = CGPointMake(1100, 417); step = CGPointMake(100, 0); wa = 50;
            CGPoint d3 = XDragStep(CGPointMake(700, 417), c, &last, &step, &wa, 50.02, 0.25, 400, &br);
            check(br && wa == 0 && fabs(d3.x - 103) < 1e-9, @"a fast landing 103 pt out is the landing: it counts from the centre");
            last = CGPointMake(1000, 417); step = CGPointMake(90, 0); wa = 50;
            CGPoint d5 = XDragStep(CGPointMake(1090, 417), c, &last, &step, &wa, 50.01, 0.25, 400, &br);
            check(!br && wa == 50 && fabs(d5.x - 90) < 1e-9, @"an event from before the landing goes on from the last one, and the warp is still on its way");
            last = CGPointMake(1130, 417); step = CGPointZero; wa = 50;
            CGPoint d6 = XDragStep(CGPointMake(597, 417), c, &last, &step, &wa, 50.4, 0.25, 400, &br);
            check(!br && d6.x == 0 && d6.y == 0, @"a warp that lands after it was given up: the 533 pt step back is no motion");
            last = CGPointMake(500, 300); step = CGPointZero; wa = 0;
            CGPoint d4 = XDragStep(CGPointMake(590, 410), c, &last, &step, &wa, 60, 0.25, 400, &br);
            check(!br && fabs(d4.x - 90) < 1e-9 && fabs(d4.y - 110) < 1e-9, @"no warp on its way: an event near the centre is plain motion");
        }
        // -- fast moves
        for (int r = 0; r < 2; r++) for (int a = 0; a < 2; a++) {
            int rate = r ? 120 : 63; double W = a ? 834 : 1194, n = 0, o = 0;
            for (int v = 1000; v <= 5000; v += 1000) { n = MAX(n, worstSwing(W, v, rate, NO)); o = MAX(o, worstSwing(W, v, rate, YES)); }
            check(n <= 10, [NSString stringWithFormat:@"a swing up to 5000 pt/s at %d events/s on the %.0f pt side, landings 1 to 4 events late: the cursor stays within %.1f pt of the finger", rate, W, n]);
            if (!r) check(o > 50, [NSString stringWithFormat:@"  the rule before was off by %.0f pt in the same swings", o]);
        }
        CGSize S = CGSizeMake(1194, 834); CGPoint C = CGPointMake(597, 417);
        check(XRecentreNear(CGPointMake(149, 417), S, CGPointZero) && XRecentreNear(CGPointMake(597, 685), S, CGPointZero) && !XRecentreNear(CGPointMake(151, 417), S, CGPointZero) && !XRecentreNear(C, S, CGPointZero),
              @"at rest: 150 pt from an edge, as before");
        check(XRecentreNear(CGPointMake(900, 417), S, CGPointMake(70, 0)) && !XRecentreNear(CGPointMake(900, 417), S, CGPointMake(-70, 0)) && !XRecentreNear(CGPointMake(900, 417), S, CGPointMake(20, 0)),
              @"70 pt an event toward the edge: sent 350 pt before it; not on the way back, not when slow");
        check(!XRecentreNear(C, S, CGPointMake(500, 300)) && !XRecentreNear(CGPointMake(597 + 119, 417 + 119), S, CGPointMake(500, 300)) && XRecentreNear(CGPointMake(597 + 121, 417), S, CGPointMake(500, 0)),
              @"at any speed never within 120 pt of the centre (a landing must differ from where the pointer was)");
    }
    printf("%d passed, %d failed\n", gPass, gFail);
    return gFail ? 1 : 0;
}
