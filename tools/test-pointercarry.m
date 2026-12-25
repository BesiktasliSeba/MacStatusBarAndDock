// test-pointercarry.m: common/PointerCarry.h against a stand-in for iPadOS 15's own pointer as it was seen on 15.6.1: its place is in the iPad's upright
// space, the motion in its events as the iPad is held; it stops at the iPad's edge, stands still while it is held, and takes no put as long as the hold has
// not ended, a moment after we let go. What the arrow does is held against the finger's own path. Run by test-pointercarry.sh.
#import <Foundation/Foundation.h>
#include "PointerCarry.h"
#include "CrashReports.h"
#include <sys/time.h>
#include <unistd.h>
static int gFails;
static void row(bool ok, NSString *what, NSString *saw) { if (!ok) gFails++; printf("%s  %s: %s\n", ok ? "PASS" : "FAIL", what.UTF8String, saw.UTF8String); }

// ---- the pointer program ends: XCarryWatch itself, a clock and a folder of reports of the test's own
static double gWall; static char gReports[600];
static int gCarryFalls, gCarryPid; static uint32_t gCarryLayer; static BOOL gCarryWanted, gOnTV, gStayCarried;
static BOOL XPidThere(int pid) { (void)pid; return NO; }
static void XLeaveTV(int x) { (void)x; gOnTV = NO; }
static void XCarryShow(void) { } static void XCarrySay(void) { } static BOOL XCarried(void) { return gCarryWanted; }
#define XL(...) do { } while (0)
#define MSBD_CARRY_REPORTS gReports
#define time(p) ((time_t)gWall)
#include "watch.inc"
#undef time
static void report(double at) {   // (written 3 s after the crash)
    char d[64], p[800]; time_t t = (time_t)at; struct tm tm; localtime_r(&t, &tm); strftime(d, sizeof d, "%Y-%m-%d-%H%M%S", &tm);
    snprintf(p, sizeof p, "%s/pointeruid-%s.ips", gReports, d); FILE *f = fopen(p, "w"); if (f) fclose(f);
    struct timeval w[2] = { { t + 3, 0 }, { t + 3, 0 } }; utimes(p, w);
}
// `n` ends, `apart` s from one to the next: after how many the pointer goes its old way (0: never)
static int ends(int n, double apart, bool crash) {
    for (int i = 1; i <= n; i++) { gWall += apart; gCarryPid = 100 + i; gCarryLayer = 7; gOnTV = gStayCarried = YES; XCarryWatch(); if (crash) report(gWall); if (gOnTV || gCarryPid) return -1; if (!gCarryWanted) return i; }
    return 0;
}
static void fresh(void) { char c[700]; snprintf(c, sizeof c, "/bin/rm -rf '%s'; /bin/mkdir -p '%s'", gReports, gReports); system(c); gCarryFalls = 0; gCarryWanted = YES; gWall = 1800000000; }
static void watchRows(void) {
    snprintf(gReports, sizeof gReports, "%s/ptcarry-%d", NSTemporaryDirectory().UTF8String, getpid());
    fresh(); int a = ends(1, 0, false), b = ends(1, 5 * 3600, false);
    row(a == 0 && b == 0, @"an update starts the pointer program again, iPadOS ends it 5 h later: the crossing stays", [NSString stringWithFormat:@"%d, %d", a, b]);
    fresh(); a = ends(12, 3600, false); row(a == 0, @"twelve ends without a crash, an hour apart: it stays", [NSString stringWithFormat:@"%d", a]);
    fresh(); report(gWall - 86400); report(gWall + 600); a = ends(1, 0, false); b = ends(1, 3600, false); row(a == 0 && b == 0, @"crashes that were not these ends do not count", [NSString stringWithFormat:@"%d, %d", a, b]);
    fresh(); a = ends(6, 10, true); row(a == 2, @"it crashes at each crossing, 10 s apart: the second end stops it, as up to 1.9.5", [NSString stringWithFormat:@"%d", a]);
    fresh(); a = ends(6, 900, true); row(a == 2, @"  ... a crash every 15 min: the second too", [NSString stringWithFormat:@"%d", a]);
    fresh(); a = ends(6, 20, false); row(a == 2, @"  ... 20 s apart and no report is ever written: the second too", [NSString stringWithFormat:@"%d", a]);
    fresh(); a = ends(1, 0, false); b = ends(6, 7200, true); row(a == 0 && b == 2, @"  ... an update, and crashes from two hours later on: the second crash", [NSString stringWithFormat:@"%d, %d", a, b]);
    char c[700]; snprintf(c, sizeof c, "/bin/rm -rf '%s'", gReports); system(c);
}

typedef struct { double x, y; bool held; double freeAt; double late; double put[64]; int puts; bool said; double sayX, sayY; bool canHold; } Sys;   // (iPadOS: in the iPad's upright space; a put takes the newest place said when it is done, and none once that is taken back)
typedef struct { MSBDCarry c; Sys s; double t; bool down, shown; int fingers, toTV, toPad, landed, puts; double wait[64]; int waits; } Run;
static MSBDCarryPlan plan(int turn, int side) {
    MSBDCarryPlan p = { 1, { turn & 1 ? 1194 : 834, turn & 1 ? 834 : 1194, 1920, 1080, side, 0.5, 18, 0 }, turn, 2, 0, 0, 0 };
    return p;
}
static Run start(int turn, int side, double hx, double hy) {
    Run r; memset(&r, 0, sizeof r); r.t = 50; r.s.late = 0.001; r.fingers = 1; r.shown = true; r.s.canHold = true;
    MSBDCarrySetPlan(&r.c, plan(turn, side)); MSBDCarryUpright(&r.c.plan, hx, hy, &r.s.x, &r.s.y); return r;
}
static void turned(int turn, double dx, double dy, double *x, double *y) {   // (a motion in the upright space, as the iPad is held)
    switch (turn & 3) { case 1: *x = dy; *y = -dx; break; case 2: *x = -dx; *y = -dy; break; case 3: *x = -dy; *y = dx; break; default: *x = dx; *y = dy; }
}
static void act(Run *r, int did) {   // (what the pointer program does with it: MPCarry.h)
    const MSBDCarryPlan *p = &r->c.plan;
    if (did & MSBDCarryToTV) { r->toTV++; r->shown = false; }
    if (did & MSBDCarryToPad) { r->toPad++; if (r->s.held) { r->s.held = false; r->s.freeAt = r->t + 0.0015; } }   // (iPadOS ends its hold a moment later)
    if ((did & MSBDCarryPut) && r->s.puts < 64) { r->puts++; r->s.put[r->s.puts++] = r->t + r->s.late; r->s.said = true; MSBDCarryUpright(p, r->c.putX, r->c.putY, &r->s.sayX, &r->s.sayY); }
    if (did & MSBDCarryHold) { r->s.held = r->s.canHold; r->s.said = false; }
    if (did & MSBDCarryLanded) { r->landed++; r->shown = true; r->s.said = false; }
    if (did & (MSBDCarryToTV | MSBDCarryToPad)) for (int i = 0; i < 4 && r->waits < 64; i++) r->wait[r->waits++] = r->t + (const double[]){ .002, .005, .010, .025 }[i];
}
static void pass(Run *r, double to) {   // (the time between two events: puts arrive, our own looks)
    for (;;) {
        double at = to; int put = -1, look = -1;
        for (int i = 0; i < r->s.puts; i++) if (r->s.put[i] < at) { at = r->s.put[i]; put = i; }
        for (int i = 0; i < r->waits; i++) if (r->wait[i] < at) { at = r->wait[i]; look = i; put = -1; }
        if (put < 0 && look < 0) break;
        r->t = at;
        if (look >= 0) { r->wait[look] = r->wait[--r->waits]; act(r, MSBDCarryWait(&r->c, at)); }
        else { if (r->s.said && !r->s.held && at >= r->s.freeAt) { r->s.x = r->s.sayX; r->s.y = r->s.sayY; } r->s.put[put] = r->s.put[--r->s.puts]; }
    }
    r->t = to;
}
static void ev(Run *r, double hx, double hy, double dt) {   // (a motion as held)
    const MSBDCarryPlan *p = &r->c.plan; double dx, dy; turned((4 - (p->turn & 3)) & 3, hx, hy, &dx, &dy); pass(r, r->t + dt);
    if (!r->s.held) {
        double W = p->turn & 1 ? p->cross.padH : p->cross.padW, H = p->turn & 1 ? p->cross.padW : p->cross.padH;
        r->s.x = MSBDCrossClamp(r->s.x + dx, 0, W); r->s.y = MSBDCrossClamp(r->s.y + dy, 0, H);
    }
    act(r, MSBDCarryEvent(&r->c, r->s.x, r->s.y, hx, hy, r->t, r->down, r->fingers, MSBDGlideRate(1)));
}
static double middle(const Run *r) { double hx, hy; MSBDCarryHeld(&r->c.plan, r->s.x, r->s.y, &hx, &hy); return hypot(hx - r->c.plan.cross.padW / 2, hy - r->c.plan.cross.padH / 2); }   // (how far iPadOS's own pointer is from the iPad's)
static NSPoint surf(const Run *r) { double x, y; MSBDCrossOrigin(&r->c.plan.cross, r->c.at.on, &x, &y); return NSMakePoint(x + r->c.at.x, y + r->c.at.y); }
static double lift(Run *r) { r->fingers = 0; ev(r, 0, 0, 0.004); double t0 = r->t; for (int i = 0; i < 400 && r->c.gliding; i++) { pass(r, r->t + 1 / 120.0); act(r, MSBDCarryGlide(&r->c, r->t)); } return r->t - t0; }
#define N(f, ...) [NSString stringWithFormat:@f, ##__VA_ARGS__]

int main(void) { @autoreleasepool {
    // 1 the words
    int bad = 0;
    for (int turn = 0; turn < 4; turn++) for (int side = 0; side < 4; side++) for (int k = 0; k < 8; k++) {
        MSBDCarryPlan p = plan(turn, side); p.shutPad = k & 1; p.shutTV = (k >> 1) & 1; p.heldCrosses = k >> 2; p.cross.along = k / 7.0; p.cross.slack = k * 12; p.cross.along = round(p.cross.along * 100) / 100;
        MSBDCarryPlan q = MSBDCarryPlanOf(MSBDCarryPlanWord(&p), MSBDCarryPadWord(&p, 0xfedcba98u));
        if (!q.on || q.turn != turn || q.gain != 2 || q.shutPad != p.shutPad || q.shutTV != p.shutTV || q.heldCrosses != p.heldCrosses || q.cross.side != side || q.cross.padW != p.cross.padW
            || q.cross.padH != p.cross.padH || q.cross.tvW != 1920 || q.cross.tvH != 1080 || q.cross.padCorner != 18 || q.cross.slack != p.cross.slack || fabs(q.cross.along - p.cross.along) > 1e-9
            || (uint32_t)MSBDCarryPadWord(&p, 0xfedcba98u) != 0xfedcba98u) bad++;
    }
    MSBDCarryPlan p0 = plan(1, 0);
    if (MSBDCarryPlanOf(MSBDCarryPlanWord(&p0), 0).on || MSBDCarryPlanOf(0, MSBDCarryPadWord(&p0, 1)).on || MSBDCarryPlanOf(MSBDCarryPlanWord(&p0), MSBDCarryPadWord(&p0, 0)).on) bad++;
    row(!bad, @"the plan's words", N("%d wrong", bad));
    double off = 0; for (int i = 0; i < 2000; i++) { MSBDCrossPoint a = { i & 1, i * 1.9133, i * 1.0711 }, b = MSBDCarryPlaceOf(MSBDCarryPlaceWord(a, i, i)); uint64_t w = MSBDCarryPlaceWord(a, i, i); off = MAX(off, b.on != a.on || MSBDCarryCountOf(w) != (unsigned)i || MSBDCarryHeardOf(w) != (unsigned)(i & 255) ? 99 : hypot(a.x - b.x, a.y - b.y)); }
    row(off < 0.05, @"a place's word", N("up to %.3f pt off", off));
    row(MSBDCarryPidOf(MSBDCarryLayerWord(0xffffffffu, 7391)) == 7391 && MSBDCarryLayerOf(MSBDCarryLayerWord(0xffffffffu, 7391)) == 0xffffffffu, @"the layer's word", @"layer and pid");
    // 2 the iPad's four ways to be held
    bad = 0;
    for (int turn = 0; turn < 4; turn++) { MSBDCarryPlan p = plan(turn, 0); double x, y, hx, hy, hx2, hy2, mx, my;
        MSBDCarryUpright(&p, 100, 40, &x, &y); MSBDCarryHeld(&p, x, y, &hx, &hy); MSBDCarryHeld(&p, x + 3, y + 5, &hx2, &hy2); turned(turn, 3, 5, &mx, &my);
        if (hypot(hx - 100, hy - 40) > 1e-9 || hypot(hx2 - hx - mx, hy2 - hy - my) > 1e-9 || x < 0 || y < 0 || x > 834 || y > 1194) bad++;
        turned(turn, 1, 0, &mx, &my); if (MSBDCarryTurnOf(mx, my) != turn) bad++; }
    row(!bad, @"four orientations, there and back", N("%d wrong", bad));
    // 3 over and back at three speeds, each orientation; iPadOS puts its pointer 1 ms after we ask, or one or two events later: then no more is lost than what
    //   the finger moved in that time, and nothing jumps in sight. On the display iPadOS's own pointer waits in the iPad's middle, away from every edge.
    for (int late = 0; late < 3; late++) for (int turn = 0; turn < 4; turn++) for (int fast = 0; fast < 3; fast++) {
        double v = (double[]){ 200, 900, 3000 }[fast], dt = 0.008, w = turn & 1 ? 1194 : 834;
        Run r = start(turn, MSBDCrossAbove, w / 2, 30); r.s.late = .001 + late * dt; double away = 0; ev(&r, 0, 0, dt); double may = late * 1.02 * v * dt + 0.01, seen = 0;
        NSPoint g = surf(&r); double worst = 0; int n = (int)ceil(160 / (v * dt)), both = 0;
        for (int i = 0; i < 2 * n; i++) { double s = i < n ? -1 : 1; ev(&r, 0.2 * v * dt * s, v * dt * s, dt); g.x += 0.2 * v * dt * s; g.y += v * dt * s; NSPoint q = surf(&r); worst = MAX(worst, hypot(q.x - g.x, q.y - g.y)); bool was = r.shown; NSPoint o = q; (void)o;
            if (was && r.c.at.on == MSBDCrossPad) { double hx, hy; MSBDCarryHeld(&r.c.plan, r.s.x, r.s.y, &hx, &hy); seen = MAX(seen, hypot(hx - r.c.at.x, hy - r.c.at.y)); }
            if (r.shown && r.c.at.on == MSBDCrossTV) both++; if (i == n - 1) away = middle(&r); }
        for (int i = 0; i < 6; i++) ev(&r, 0, 0.2, dt);
        double hx, hy; MSBDCarryHeld(&r.c.plan, r.s.x, r.s.y, &hx, &hy);
        row(worst < may && seen < 0.01 && r.toTV == 1 && r.toPad == 1 && r.landed == 1 && r.shown && !both && (n < 4 + late || away < 1 + (late + 1) * 1.02 * v * dt) && hypot(hx - r.c.at.x, hy - r.c.at.y) < 1, N("over and back, turn %d, %.0f pt/s, the put %d event(s) late", turn, v, late),
            N("%.2f pt off the finger's path, %d over, %d back, landed %d, iPadOS's own pointer %.2f pt away, twice on the picture %d times", worst, r.toTV, r.toPad, r.landed, hypot(hx - r.c.at.x, hy - r.c.at.y), both));
    }
    // 4 right back before iPadOS has put its pointer
    { Run r = start(1, 0, 600, 5); ev(&r, 0, 0, .008); ev(&r, 0, -9, .008); ev(&r, 0, 8, .008); ev(&r, 0, -8, .008); ev(&r, 0, -20, .008); NSPoint q = surf(&r);
      row(r.c.at.on == MSBDCrossTV && r.toTV == 2 && r.toPad == 1 && fabs(q.y + 24) < 0.01 && !r.shown, @"over, back and over within 25 ms", N("at %.2f above the edge", -q.y)); }
    // 4b the hand stops in the very event that crosses, nothing comes after it: the pointer is held where it should be all the same, and shown again on the iPad
    { Run r = start(1, 0, 600, 5); ev(&r, 0, 0, .008); ev(&r, 0, -9, .008); pass(&r, r.t + .04); bool parked = r.c.at.on == MSBDCrossTV && r.s.held && !r.c.parking && middle(&r) < 0.1 && !r.shown;
      ev(&r, 0, 12, .008); pass(&r, r.t + .04); double hx, hy; MSBDCarryHeld(&r.c.plan, r.s.x, r.s.y, &hx, &hy);
      row(parked && r.c.at.on == MSBDCrossPad && r.shown && !r.s.held && hypot(hx - 600, hy - 8) < 0.1, @"the hand stops right at the crossing", N("held in the middle %d; shown on the iPad %d at %.1f, %.1f", parked, r.shown, hx, hy)); }
    // 5 the hold not given: the pointer's own places on the iPad mean nothing while it is on the display
    { Run r = start(1, 0, 600, 5); r.s.canHold = false; ev(&r, 0, 0, .008); for (int i = 0; i < 60; i++) ev(&r, 12, -9, .008); NSPoint q = surf(&r);
      row(r.c.at.on == MSBDCrossTV && fabs(q.y - (5 - 540)) < 0.01, @"without iPadOS's hold", N("%.2f pt above the edge (535 wanted)", -q.y)); }
    // 6 the button
    { Run r = start(1, 0, 600, 5); ev(&r, 0, 0, .008); r.down = true; for (int i = 0; i < 20; i++) ev(&r, 0, -9, .008); bool stays = r.c.at.on == MSBDCrossPad; r.down = false; ev(&r, 0, -9, .008);
      Run h = start(1, 0, 600, 5); h.c.plan.heldCrosses = 1; ev(&h, 0, 0, .008); h.down = true; ev(&h, 0, -9, .008);
      row(stays && r.c.at.on == MSBDCrossTV && h.c.at.on == MSBDCrossTV, @"a held button", N("held: stays %d, let go: over %d; with Apple's rule: over %d", stays, r.c.at.on, h.c.at.on)); }
    // 6b a window dragged from the display to the iPad and back with the button held: over once each way, none of the way lost, iPadOS's pointer shown there
    { Run r = start(1, 0, 600, 5); r.c.plan.heldCrosses = 1; ev(&r, 0, 0, .008); for (int i = 0; i < 6; i++) ev(&r, 0, -9, .008); r.down = true; NSPoint a = surf(&r);
      for (int i = 0; i < 20; i++) ev(&r, 3, 6, .008); NSPoint b = surf(&r); bool pad = r.c.at.on == MSBDCrossPad && r.shown && r.toPad == 1; for (int i = 0; i < 20; i++) ev(&r, -3, -6, .008); NSPoint c = surf(&r);
      row(pad && fabs(b.y - a.y - 120) < 0.6 && fabs(b.x - a.x - 60) < 0.6 && r.c.at.on == MSBDCrossTV && r.toTV == 2 && fabs(c.y - a.y) < 0.6 && fabs(c.x - a.x) < 0.6, @"a held window to the iPad and back", N("on the iPad %d after %.1f, %.1f; back %.2f off", pad, b.x - a.x, b.y - a.y, hypot(c.x - a.x, c.y - a.y))); }
    // 7 our menu open on the iPad
    { Run r = start(1, 0, 600, 5); r.c.plan.shutPad = 1; ev(&r, 0, 0, .008); for (int i = 0; i < 20; i++) ev(&r, 0, -9, .008); row(r.c.at.on == MSBDCrossPad && !r.toTV, @"a menu open on the iPad", @"stays"); }
    // 8 the glide: on the display as long as Apple's (49 pt from 1000 pt/s), over the border as far as without one, none for a mouse, none below 250 pt/s
    { Run r = start(1, 0, 600, 5); ev(&r, 0, 0, .008); for (int i = 0; i < 40; i++) ev(&r, 0, -8, .008); NSPoint a = surf(&r); double s = lift(&r); NSPoint b = surf(&r);
      row(fabs(a.y - b.y - 49.2) < 0.6 && s < 0.35, @"glide on the display from 1000 pt/s", N("%.1f pt in %.2f s", a.y - b.y, s)); }
    { Run r = start(1, 0, 600, 100); ev(&r, 0, 0, .008); for (int i = 0; i < 10; i++) ev(&r, 0, -8, .008); NSPoint a = surf(&r); lift(&r); NSPoint b = surf(&r);
      row(r.c.at.on == MSBDCrossTV && fabs(a.y - b.y - 49.2) < 0.6 && r.toTV == 1, @"glide from the iPad over the border", N("%.1f pt, on the display %d", a.y - b.y, r.c.at.on)); }
    { Run r = start(1, 0, 600, 5); ev(&r, 0, 0, .008); for (int i = 0; i < 12; i++) ev(&r, 0, -8, .008); for (int i = 0; i < 10; i++) ev(&r, 0, 8, .008); NSPoint a = surf(&r); lift(&r); for (int i = 0; i < 4; i++) ev(&r, 0, 0, .008); NSPoint b = surf(&r); double hx, hy; MSBDCarryHeld(&r.c.plan, r.s.x, r.s.y, &hx, &hy);
      row(r.c.at.on == MSBDCrossPad && fabs(b.y - a.y - 49.2) < 0.6 && hypot(hx - r.c.at.x, hy - r.c.at.y) < 1 && r.shown, @"glide from the display down to the iPad", N("%.1f pt, iPadOS's own pointer %.2f pt away, shown %d", b.y - a.y, hypot(hx - r.c.at.x, hy - r.c.at.y), r.shown)); }
    { Run r = start(1, 0, 600, 400); ev(&r, 0, 0, .008); for (int i = 0; i < 10; i++) ev(&r, 0, -8, .008); lift(&r); bool own = r.puts; Run m = start(1, 0, 600, 5); m.fingers = 0; ev(&m, 0, 0, .008); for (int i = 0; i < 40; i++) ev(&m, 0, -8, .008); NSPoint a = surf(&m); ev(&m, 0, 0, .008);
      Run q = start(1, 0, 600, 5); ev(&q, 0, 0, .008); for (int i = 0; i < 60; i++) ev(&q, 0, -1.5, .008); NSPoint c = surf(&q); lift(&q);
      row(!own && !m.c.gliding && surf(&m).y == a.y && surf(&q).y == c.y, @"no glide of ours: on the iPad alone, with a mouse, at 190 pt/s", N("puts %d, mouse glides %d", own, m.c.gliding)); }
    { Run r = start(1, 0, 600, 5); ev(&r, 0, 0, .008); for (int i = 0; i < 40; i++) ev(&r, 0, -8, .008); r.fingers = 0; ev(&r, 0, 0, .004); r.t += .02; act(&r, MSBDCarryGlide(&r.c, r.t)); double y = surf(&r).y; r.fingers = 1; ev(&r, 0, 0, .008); int did = MSBDCarryGlide(&r.c, r.t + .05);
      row(!did && !r.c.gliding && surf(&r).y == y, @"a finger down ends the glide", @"stands"); }
    // 9 SpringBoard's own wishes, and the display gone
    { Run r = start(1, 0, 600, 400); ev(&r, 0, 0, .008); act(&r, MSBDCarryAsk(&r.c, (MSBDCrossPoint){ MSBDCrossTV, 960, 540 }, r.t)); bool over = r.c.at.on == MSBDCrossTV && r.c.at.x == 960; act(&r, MSBDCarryAsk(&r.c, (MSBDCrossPoint){ MSBDCrossPad, 597, 12 }, r.t));
      for (int i = 0; i < 5; i++) ev(&r, 0, 0.5, .008); bool back = r.c.at.on == MSBDCrossPad && r.shown && fabs(r.c.at.y - 14.5) < 1.01;
      act(&r, MSBDCarryAsk(&r.c, (MSBDCrossPoint){ MSBDCrossTV, 960, 540 }, r.t)); MSBDCarryPlan none = plan(1, 0); none.on = 0; act(&r, MSBDCarrySetPlan(&r.c, none)); ev(&r, 0, -9, .008);
      row(over && back && r.shown && !r.s.held && r.c.at.on == MSBDCrossPad, @"asked over, asked back, the display gone", N("over %d, back %d, shown again %d, held %d", over, back, r.shown, r.s.held)); }
    // 9b asked back, and before iPadOS's pointer has arrived the display is gone (the iPad locked, the cable pulled) or the iPad is turned: it is seen again all the same
    for (int k = 0; k < 2; k++) { Run r = start(1, 0, 600, 400); ev(&r, 0, 0, .008); act(&r, MSBDCarryAsk(&r.c, (MSBDCrossPoint){ MSBDCrossTV, 960, 540 }, r.t)); pass(&r, r.t + .05); bool away = !r.shown && r.s.held;
      act(&r, MSBDCarryAsk(&r.c, (MSBDCrossPoint){ MSBDCrossPad, 597, 12 }, r.t)); MSBDCarryPlan next = plan(k ? 0 : 1, 0); next.on = k; act(&r, MSBDCarrySetPlan(&r.c, next)); pass(&r, r.t + .05);
      row(away && r.shown && !r.s.held && r.c.at.on == MSBDCrossPad, k ? @"asked back, then the iPad turned at once" : @"asked back, then the display gone at once", N("out of sight on the display %d, shown again %d, held %d", away, r.shown, r.s.held)); }
    { Run r = start(1, 0, 600, 0); ev(&r, 0, -9, .008); row(r.c.at.on == MSBDCrossPad, @"the first event after a new plan never throws it over", @"on the iPad"); }
    { Run r = start(1, 0, 600, 0.5); ev(&r, 0, 0, .008); MSBDCarryPlan up = plan(0, 0); act(&r, MSBDCarrySetPlan(&r.c, up)); r.s.x = 0.5; r.s.y = 700; ev(&r, 0, -9, .008); ev(&r, 0, -9, .008);   // (at its side now)
      row(r.c.at.on == MSBDCrossPad && fabs(r.c.at.y - r.s.y) < 1e-9, @"at the top edge, then the iPad is turned", N("on the iPad at y %.1f", r.c.at.y)); }
    watchRows();
    printf("%s  test-pointercarry\n", gFails ? "FAIL" : "PASS");
    return gFails;
} }
