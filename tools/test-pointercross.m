// test-pointercross.m: the pointer's way between the iPad and an external display (iPadOS 15). Two rules walk the same paths: "new" =
// common/PointerCross.h, "today" = 1.9.2's own rules, cut out of statusbar/Ext15Desktop.m (today.inc) and joined as that file joins them.
// Each row holds the pointer against the finger's own path on the common surface. Built and run by test-pointercross.sh.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#include "PointerCross.h"
#include "today.inc"

static int gFails, gRows; static bool gToday;
static void row(bool ok, NSString *what, NSString *saw) { gRows++; if (!ok) gFails++; printf("%s  %s: %s\n", ok ? "PASS" : "FAIL", what.UTF8String, saw.UTF8String); }

// ---- the pointer under one of the two rules ----
typedef struct { MSBDCrossPlan p; MSBDCrossPoint at; double t; bool button, closed;
                 double enteredAt, leftAt, armT0, nextWatch; XEdgePush push; bool arm; } Track;
static Track start(MSBDCrossPlan p, int on, double x, double y) { Track s = {0}; s.p = p; s.at.on = on; s.at.x = x; s.at.y = y; s.t = 100; s.enteredAt = s.leftAt = 90; s.nextWatch = 100.05; return s; }
static void todayStep(Track *s, double dx, double dy, double dt) {
    double t1 = s->t + dt, W = s->p.tvW, H = s->p.tvH, w = s->p.padW, h = s->p.padH;
    if (s->at.on == MSBDCrossTV) {   // (MSBExt15ShieldView hover: / press:phase:)
        s->t = t1;
        double px = s->at.x + dx, py = s->at.y + dy;
        BOOL grace = s->t - s->enteredAt < 0.35, pushing = dy > 0 && py > H - 1;
        if (!s->button) s->push = XEdgePushStep(s->push, (grace || s->closed) ? 2 : pushing ? 1 : (dy < 0 || py < H - 1 - 2) ? 2 : 0, py - (H - 1), s->t, gEdgeWindow, gEdgeGap, gEdgePush);
        s->at.x = MIN(MAX(px, 0), W - 1); s->at.y = MIN(MAX(py, 0), H - 1);
        if (!s->button && XEdgePushExits(s->push, s->t, gEdgeDwell)) {   // (XLeaveTV)
            s->at.on = MSBDCrossPad; s->at.x = s->at.x / W * w; s->at.y = 12; s->leftAt = s->t; s->arm = false; s->nextWatch = s->t + 0.1;
        }
        return;
    }
    s->at.x = MIN(MAX(s->at.x + dx, 0), w); s->at.y = MIN(MAX(s->at.y + dy, 0), h);   // (backboardd stops the pointer at the iPad's edge)
    for (; s->t < t1; s->t += 1 / 120.0) {   // (the edge watch 10 times a second, XArm, the hold's display link)
        if (s->arm) {
            if (s->closed || s->button || s->at.y > 2) s->arm = false;
            else if (s->t - s->armT0 >= gEdgeDwell) {   // (XEnterTV)
                s->at.on = MSBDCrossTV; s->at.x = s->at.x / w * W; s->at.y = H - 30; s->enteredAt = s->t; s->arm = false; s->push = (XEdgePush){0, 0, 0}; break;
            }
        } else if (s->t >= s->nextWatch) {
            s->nextWatch += 0.1;
            if (s->at.y <= 1 && s->at.x > 40 && s->at.x < w - 40 && !s->closed && !s->button && s->t - s->leftAt >= 0.4) { s->arm = true; s->armT0 = s->t; }
        }
    }
    s->t = t1;
}
static MSBDCrossPoint step(Track *s, double dx, double dy, double dt) {
    if (gToday) { todayStep(s, dx, dy, dt); return s->at; }
    s->t += dt; s->at = MSBDCrossStep(&s->p, s->at, dx, dy, s->closed);
    return MSBDCrossShown(&s->p, s->at);
}
// ---- the common surface ----
static CGPoint onSurface(const MSBDCrossPlan *p, MSBDCrossPoint a) { double ox, oy; MSBDCrossOrigin(p, a.on, &ox, &oy); return CGPointMake(a.x + ox, a.y + oy); }
static const char *kSide[4] = { "above", "left", "below", "right" };
static MSBDCrossPlan plan(double w, double h, int side) { MSBDCrossPlan p = { w, h, 1920, 1080, side, 0.5, 18, 0, 0, 0 }; return p; }
#define DT 0.008   /* a trackpad's 125 events a second */
// One straight move from a place: when the pointer is over, how far it is from the finger's path at worst from the edge on, and how often it changed.
typedef struct { double waitMs, worst; int changes; MSBDCrossPoint end; } Walk;
static Walk walk(Track *s, double vx, double vy, double secs) {
    CGPoint g = onSurface(&s->p, s->at); Walk r = { -1, 0, 0, s->at }; int from = s->at.on; double due = -1; int was = from;
    for (double t = 0; t < secs - 1e-9; t += DT) {
        g.x += vx * DT; g.y += vy * DT;
        MSBDCrossPoint a = step(s, vx * DT, vy * DT, DT);
        double ox, oy, nx, ny; MSBDCrossOrigin(&s->p, 1 - from, &ox, &oy);
        bool other = MSBDCrossNearest(&s->p, 1 - from, g.x - ox, g.y - oy, &nx, &ny) == 0;   // (the finger's path is on the other display ...
        double hx, hy, px, py; MSBDCrossOrigin(&s->p, from, &hx, &hy); px = MSBDCrossClamp(g.x - hx, 0, MSBDCrossW(&s->p, from)); py = MSBDCrossClamp(g.y - hy, 0, MSBDCrossH(&s->p, from));
        if (hypot(px - (g.x - hx), py - (g.y - hy)) < 1e-6) other = false;                    //  ... and past this one's edge, not on it)
        if (other && due < 0) due = t;
        if (a.on != was) { r.changes++; was = a.on; }
        if (a.on != from && r.waitMs < 0) r.waitMs = due < 0 ? 0 : 1000 * (t - due);
        if (due >= 0) { CGPoint q = onSurface(&s->p, a); r.worst = MAX(r.worst, hypot(q.x - g.x, q.y - g.y)); }
        r.end = a;
    }
    return r;
}
static NSString *say(Walk w) { return [NSString stringWithFormat:@"waited %@, up to %.1f pt off the finger's path, %d change(s)", w.waitMs < 0 ? @"for ever" : [NSString stringWithFormat:@"%.0f ms", w.waitMs], w.worst, w.changes]; }
static bool straight(Walk w) { return w.waitMs >= 0 && w.waitMs < 0.5 && w.worst < 0.5 && w.changes == 1; }

int main(int argc, char **argv) { @autoreleasepool {
    gToday = argc > 1 && !strcmp(argv[1], "today");
    // An 11-inch iPad as it is held on its side and upright.
    const double L = 1194, S = 834;
    // 1 the crossing, up and down, three speeds
    double sp[3] = { 200, 900, 3000 };
    for (int i = 0; i < 3; i++) {
        double v = sp[i], secs = MIN(0.9, 700 / v);
        Track a = start(plan(L, S, MSBDCrossAbove), MSBDCrossPad, 300, 40); Walk w = walk(&a, 0.3 * v, -v, secs);
        row(straight(w), [NSString stringWithFormat:@"iPad to TV, %.0f pt/s", v], say(w));
        Track b = start(plan(L, S, MSBDCrossAbove), MSBDCrossTV, 900, 1040); w = walk(&b, -0.3 * v, v, secs);
        row(straight(w), [NSString stringWithFormat:@"TV to iPad, %.0f pt/s", v], say(w));
    }
    // 2 the same with the button held (a window drag)
    { Track a = start(plan(L, S, MSBDCrossAbove), MSBDCrossPad, 600, 60); a.button = true; Walk w = walk(&a, 200, -900, 0.7); row(straight(w), @"iPad to TV in a drag", say(w));
      Track b = start(plan(L, S, MSBDCrossAbove), MSBDCrossTV, 960, 1000); b.button = true; w = walk(&b, 200, 900, 0.7); row(straight(w), @"TV to iPad in a drag", say(w)); }
    // 3 at the iPad's own corners, slowly along the edge's last points (the menu bar's ends)
    { Track a = start(plan(L, S, MSBDCrossAbove), MSBDCrossPad, 6, 30); Walk w = walk(&a, 0, -150, 0.8); row(straight(w), @"up through the iPad's top left corner", say(w));
      Track b = start(plan(L, S, MSBDCrossAbove), MSBDCrossPad, L - 6, 30); w = walk(&b, 0, -150, 0.8); row(straight(w), @"up through the iPad's top right corner", say(w)); }
    // 4 the iPad upright, and the display at each side
    for (int up = 0; up < 2; up++) for (int side = 0; side < 4; side++) {
        MSBDCrossPlan p = plan(up ? S : L, up ? L : S, side);
        double vx = side == MSBDCrossLeft ? -900 : side == MSBDCrossRight ? 900 : 150, vy = side == MSBDCrossAbove ? -900 : side == MSBDCrossBelow ? 900 : 150;
        double x = side == MSBDCrossLeft ? 60 : side == MSBDCrossRight ? p.padW - 60 : p.padW / 2, y = side == MSBDCrossAbove ? 60 : side == MSBDCrossBelow ? p.padH - 60 : p.padH / 2;
        Track a = start(p, MSBDCrossPad, x, y); Walk w = walk(&a, vx, vy, 0.6);
        Walk back = { -1, 0, 0, w.end }; if (a.at.on == MSBDCrossTV) back = walk(&a, -vx, -vy, 0.6);
        CGPoint e = onSurface(&p, a.at); double miss = hypot(e.x - x, e.y - y);
        row(straight(w) && straight(back) && miss < 0.5, [NSString stringWithFormat:@"iPad %s, TV %s, there and the same way back", up ? "upright" : "on its side", kSide[side]],
            [NSString stringWithFormat:@"%@; ends %.1f pt from where it began", say(w), miss]);
    }
    // 5 aiming at the TV's Dock: 40 pt too far, then the 40 pt back at once (the owner, 3 Dec: "the pointer on the desktop drifts away")
    { Track a = start(plan(L, S, MSBDCrossAbove), MSBDCrossTV, 960, 1000); walk(&a, 0, 1000, 0.12); Walk w = walk(&a, 0, -500, 0.12);
      CGPoint e = onSurface(&a.p, a.at); row(a.at.on == MSBDCrossTV && fabs(e.y + 20) < 0.5, @"40 pt past the TV's Dock and 60 pt back", [NSString stringWithFormat:@"%s, %.1f pt from the finger's place", a.at.on ? "on the TV" : "on the iPad", fabs(e.y + 20)]); (void)w; }
    { Track a = start(plan(L, S, MSBDCrossAbove), MSBDCrossTV, 960, 1000); walk(&a, 0, 1500, 0.48); bool down = a.at.on == MSBDCrossPad; double t0 = a.t; int n = 0;
      while (a.at.on == MSBDCrossPad && n++ < 200) step(&a, 0, -1500 * DT, DT);
      double fair = (1000 + 720 - 1080) / 1500.0; row(down && a.at.on == MSBDCrossTV && a.t - t0 < fair + 2 * DT, @"thrown to the iPad and straight back", [NSString stringWithFormat:@"%s; back after %.0f ms (the way itself %.0f ms)", down ? "went down" : "never went down", 1000 * (a.t - t0), 1000 * fair]); }
    int crossing = gRows;
    if (!gToday) {
        // 6 where the TV has no iPad below it, it ends there; sliding on, the pointer goes over once, above the iPad
        { MSBDCrossPlan p = plan(L, S, MSBDCrossAbove); Track a = start(p, MSBDCrossTV, 50, 1060); int ch = 0, was = a.at.on; double worstY = 0;
          for (int i = 0; i < 400 && a.at.on == MSBDCrossTV; i++) { MSBDCrossPoint q = step(&a, 4, 1, DT); if (q.on == MSBDCrossTV) worstY = MAX(worstY, q.y); if (q.on != was) { ch++; was = q.on; } }
          row(ch == 1 && a.at.on == MSBDCrossPad && a.at.x < 6 && worstY <= 1080, @"along the TV's bottom edge from beside the iPad", [NSString stringWithFormat:@"%d change, comes in at x %.1f", ch, a.at.x]); }
        // 7 the way over shut (one of our menus is open): stays, slides, and when it opens again nothing jumps
        { Track a = start(plan(L, S, MSBDCrossAbove), MSBDCrossPad, 500, 10); a.closed = true; Walk w = walk(&a, 100, -600, 0.3); double x = a.at.x;
          bool held = a.at.on == MSBDCrossPad && a.at.y == 0; a.closed = false; MSBDCrossPoint q = step(&a, 0, 3, DT);
          row(held && w.changes == 0 && fabs(x - 530) < 1.5 && q.on == MSBDCrossPad && q.y == 3, @"an open menu shuts the way over", [NSString stringWithFormat:@"y %.1f, x %.1f, then %.1f", a.at.y, x, q.y]); }
        // 8 the dial for "not while aiming": 24 pt of push are taken up, a firm push goes over with none of it lost, turning back is at once
        { MSBDCrossPlan p = plan(L, S, MSBDCrossAbove); p.slack = 24; Track a = start(p, MSBDCrossTV, 960, 1070); MSBDCrossPoint q = {0};
          for (int i = 0; i < 15; i++) q = step(&a, 0, 2, DT);
          bool stays = q.on == MSBDCrossTV && q.y == 1080; q = step(&a, 0, -2, DT); bool turns = q.y == 1078;
          Track b = start(p, MSBDCrossTV, 960, 1070); Walk w = walk(&b, 100, 900, 0.3); CGPoint e = onSurface(&p, b.at);
          row(stays && turns && w.changes == 1 && fabs(e.y - (-10 + 900 * 0.304)) < 8 && b.at.on == MSBDCrossPad, @"with 24 pt of slack: aiming stays, a push goes over", [NSString stringWithFormat:@"stays %d, turns %d, %d change, ends at y %.1f", stays, turns, w.changes, e.y]); }
        // 9 on the iPad ours follows iPadOS's pointer (its glide, its pull to a button), and counts on where iPadOS stops it
        { MSBDCrossPlan p = plan(L, S, MSBDCrossAbove); MSBDCrossPoint at = { MSBDCrossPad, 400, 300 };
          at = MSBDCrossFollow(&p, at, 420, 310, 5, 5, false); bool follows = at.x == 420 && at.y == 310;
          at = (MSBDCrossPoint){ MSBDCrossPad, 3, 12 }; int n = 0;
          while (at.on == MSBDCrossPad && n++ < 20) at = MSBDCrossFollow(&p, at, 3, 8.05, 0, -2, false);   // (iPadOS holds it at the round corner)
          row(follows && at.on == MSBDCrossTV && n == 7, @"follows iPadOS's pointer, and out of a round corner", [NSString stringWithFormat:@"follows %d, over after %d events", follows, n]); }
        // 10 the other corners stay round, as iPadOS has them
        { MSBDCrossPlan p = plan(L, S, MSBDCrossAbove); Track a = start(p, MSBDCrossPad, 30, S - 30); MSBDCrossPoint q = {0}; for (int i = 0; i < 60; i++) q = step(&a, -3, 3, DT);
          double d = hypot(q.x - 18, q.y - (S - 18)); row(q.on == MSBDCrossPad && fabs(d - 18) < 0.01, @"the iPad's bottom left corner stays round", [NSString stringWithFormat:@"%.2f pt from its middle", d]); }
        // 11 the iPad turned while the pointer is on the TV: it stays put, and the way back fits the new shape
        { Track a = start(plan(L, S, MSBDCrossAbove), MSBDCrossTV, 700, 1000); a.p = plan(S, L, MSBDCrossAbove); a.at = MSBDCrossReplan(&a.p, a.at); bool put = a.at.x == 700 && a.at.y == 1000 && a.at.on == MSBDCrossTV;
          Walk w = walk(&a, 0, 900, 0.3); row(put && straight(w) && fabs(a.at.x - (700 - (1920 - S) / 2)) < 0.5, @"the iPad turned meanwhile", say(w)); }
        // 12 the glide: Apple's way and time, through the edge too
        { double r = MSBDGlideRate(1), way = MSBDGlideWay(1000, r); Track a = start(plan(L, S, MSBDCrossAbove), MSBDCrossTV, 960, 1060); double done = 0; double v = 0;
          for (int i = 1; i <= 80; i++) { double d = way * MSBDGlideDone(r, i * 1000 / 120.0); step(&a, 0, d - done, 1 / 120.0); done = d; }
          for (int i = 0; i < 12; i++) v = MSBDGlideSpeed(v, 8, 0.008);
          CGPoint e = onSurface(&a.p, a.at);
          row(fabs(r - 0.980073) < 1e-5 && fabs(way - 49.2) < 0.2 && a.at.on == MSBDCrossPad && fabs(e.y - (-20 + way)) < 0.1 && MSBDGlides(0, 251) && !MSBDGlides(150, 199) && fabs(v - 1000) < 0.01,
              @"the glide after lifting", [NSString stringWithFormat:@"rate %.5f, %.1f pt from 1000 pt/s, ends at %.1f", r, way, e.y]); }
        // 13 the setting: its four words, and anything else that is stored there means above
        row(MSBDCrossSideOf(0) == MSBDCrossAbove && MSBDCrossSideOf(1) == MSBDCrossLeft && MSBDCrossSideOf(2) == MSBDCrossBelow && MSBDCrossSideOf(3) == MSBDCrossRight && MSBDCrossSideOf(-1) == MSBDCrossAbove && MSBDCrossSideOf(4) == MSBDCrossAbove
            && !strcmp(MSBDCrossSideTitle(0), "Above") && !strcmp(MSBDCrossSideTitle(1), "Left") && !strcmp(MSBDCrossSideTitle(2), "Below") && !strcmp(MSBDCrossSideTitle(3), "Right"), @"the Arrangement setting", @"");
    }
    printf("%s: %d of %d rows fail (%d of them about the crossing itself)\n", gToday ? "today's rules" : "the new rule", gFails, gRows, crossing);
    return gFails > 125 ? 125 : gFails;
} }
