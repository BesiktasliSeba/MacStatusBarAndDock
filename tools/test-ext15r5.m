// test-ext15r5.m -- see test-ext15r5.sh. The iPadOS 15 desktop on an external display: rules cut out of statusbar/Ext15Desktop.m (one-r5.inc), run on
// the Mac against what KT saw on the TV on 3 Dec (the log's own numbers where a case names them).
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#include <math.h>
#include <stdio.h>
#include "one-r5.inc"

static int fails;
#define CHECK(c, what) do { if (c) printf("PASS  %s\n", what); else { printf("FAIL  %s\n", what); fails++; } } while (0)

// ---- finding 3: the stay at the TV's bottom edge. Events as the hover gives them: one segment = events dt apart from t0 to t1, each `past`
// points past the edge with `kind` (1 a push, 2 ends it, 0 neither). The answer: when the pointer leaves for the iPad (-1: it stays).
typedef struct { double t0, t1, dt, past; int kind; } Seg;
static double gPeak;
static double edgeRun(const Seg *segs, int n) {
    XEdgePush s = {0, 0, 0};
    gPeak = 0;
    for (int i = 0; i < n; i++) {
        for (double t = segs[i].t0; t < segs[i].t1 - 1e-9; t += segs[i].dt) {
            s = XEdgePushStep(s, segs[i].kind, segs[i].past, t, gEdgeWindow, gEdgeGap, gEdgePush);
            if (s.level > gPeak) gPeak = s.level;
            if (XEdgePushExits(s, t, gEdgeDwell)) return t;
        }
    }
    return -1;
}
static double oldRuleSum(const Seg *segs, int n) {   // beta1-3's rule: the points pushed past the edge, summed over pushes up to 0.3 s apart (left at > 40)
    double sum = 0, last = -1, most = 0;
    for (int i = 0; i < n; i++) {
        for (double t = segs[i].t0; t < segs[i].t1 - 1e-9; t += segs[i].dt) {
            if (segs[i].kind == 2) { sum = 0; continue; }
            if (segs[i].kind != 1) continue;
            if (last >= 0 && t - last > 0.3) sum = 0;
            sum += segs[i].past; last = t;
            if (sum > most) most = sum;
        }
    }
    return most;
}

// ---- finding 2: the wiring of XScrollReal, XScrollFeed's begin and the momentum tick (the site checks of test-ext15r5.sh hold the source to
// exactly these statements), with the two rules from the source. One stroke = fingers down at the cursor's place, then lifted.
typedef struct { BOOL active, lifted, gliding, hasTarget; double sx, sy; int gesture; } Sc;
static void stroke(Sc *s, double cx, double cy, BOOL targetHere, double liftSpeed) {
    if (XScrollNewStroke(s->active, s->lifted, s->gliding, s->hasTarget, hypot(cx - s->sx, cy - s->sy) > 1)) { s->active = NO; s->gliding = NO; }   // XScrollEnd
    s->lifted = NO; s->gliding = NO;
    if (!s->active) { s->active = YES; s->gesture++; s->hasTarget = targetHere; s->sx = cx; s->sy = cy; }   // XScrollFeed begins a gesture: what is under the cursor now
    s->lifted = YES;   // no event for 30 ms
    if (XScrollGlides(YES, liftSpeed, s->active, s->hasTarget)) s->gliding = YES;
    else if (s->active && !s->hasTarget) s->active = NO;   // XScrollEnd: the fingers lifted over nothing scrollable
}

int main(void) {
    @autoreleasepool {
        // ---------------------------------------------------------------- finding 1: the unplug
        CHECK(XTVDisconnectIsOurs(YES, YES, YES, YES), "unplug: the display the desktop was built on leaves: the desktop goes");
        CHECK(!XTVDisconnectIsOurs(YES, YES, NO, YES), "unplug: another display leaves (not the desktop's): nothing is taken down");
        CHECK(!XTVDisconnectIsOurs(NO, YES, YES, YES) && !XTVDisconnectIsOurs(NO, NO, NO, YES), "unplug: nothing of ours on a TV: nothing to do");
        CHECK(XTVDisconnectIsOurs(YES, NO, NO, YES) && !XTVDisconnectIsOurs(YES, NO, NO, NO), "unplug: the desktop's display not known: any display but the iPad's own counts, the iPad's own never");
        CHECK(XTVDisplayGone(YES, YES, YES, NO), "the display rule: the desktop's display is not in the monitor's list: gone");
        CHECK(!XTVDisplayGone(YES, YES, YES, YES), "the display rule: still in the list: not gone");
        CHECK(!XTVDisplayGone(YES, YES, NO, NO) && !XTVDisplayGone(YES, NO, YES, NO), "the display rule: no list or no identity: not known, nothing is taken down on a guess");
        CHECK(!XTVDisplayGone(NO, YES, YES, NO), "the display rule: no desktop: nothing to take down");

        // ---------------------------------------------------------------- finding 4: the close's order
        CHECK(XTVPictureFirst(YES, NO, YES, NO), "close: a window that is shown leaves the TV as a picture first");
        CHECK(!XTVPictureFirst(YES, NO, YES, YES), "close: only once (a second red while it leaves starts nothing)");
        CHECK(!XTVPictureFirst(YES, YES, YES, NO) && !XTVPictureFirst(NO, NO, YES, NO) && !XTVPictureFirst(YES, NO, NO, NO),
              "close: a minimized window, one with no box in the window, or a hidden desktop: nothing to wait for");

        // ---------------------------------------------------------------- finding 7: Move to iPad
        CHECK(XTVBackOpens(NO, NO, NO, NO) == 1, "Move to iPad: an app first opened on the TV (no iPad window, started in the background) is opened on the iPad");
        CHECK(XTVBackOpens(NO, NO, NO, YES) == 2, "Move to iPad: the same while the iPad is locked: at the unlock, nothing under the Lock Screen");
        CHECK(XTVBackOpens(NO, YES, NO, NO) == 0 && XTVBackOpens(YES, YES, NO, NO) == 0, "Move to iPad: an app that came from the iPad gets its own window back, none is opened");
        CHECK(XTVBackOpens(YES, NO, NO, NO) == 0, "Move to iPad: an app that left in the foreground is shown by iPadOS itself");
        CHECK(XTVBackOpens(NO, NO, YES, NO) == 0 && XTVBackOpens(NO, NO, YES, YES) == 0, "a rebuild or a new place on the TV opens nothing on the iPad");

        // ---------------------------------------------------------------- finding 2: scroll strokes
        CHECK(XScrollNewStroke(YES, YES, YES, YES, NO), "scroll: fingers down during a glide: a new gesture");
        CHECK(XScrollNewStroke(YES, YES, NO, NO, NO), "scroll: fingers down after a stroke with nothing to scroll: a new gesture");
        CHECK(XScrollNewStroke(YES, YES, NO, YES, YES), "scroll: fingers down at another place: a new gesture");
        CHECK(!XScrollNewStroke(YES, YES, NO, YES, NO), "scroll: fingers that rested over what they scroll go on with the same gesture");
        CHECK(!XScrollNewStroke(YES, NO, YES, NO, YES) && !XScrollNewStroke(NO, YES, YES, NO, YES), "scroll: no lift, or no gesture: nothing ends");
        CHECK(XScrollGlides(YES, 900, YES, YES) && !XScrollGlides(YES, 900, YES, NO), "scroll: a lifted stroke glides only with something to scroll");
        CHECK(!XScrollGlides(NO, 900, YES, YES) && !XScrollGlides(YES, 60, YES, YES) && !XScrollGlides(YES, 900, NO, YES), "scroll: no glide switched off, slow, or without a gesture");
        {   // KT, 3 Dec 19:31:06-19:31:20: the first stroke over the Downloads panel (nothing scrollable), the next ones right after; the panel
            // closes, a click into Settings, strokes over Settings: in beta1-2 one gesture "-> nothing" for 14 s and 1,917 events.
            Sc s = {0};
            stroke(&s, 800, 600, NO, 900);
            int g1 = s.gesture; BOOL t1 = s.hasTarget, glide1 = s.gliding, live1 = s.active;
            stroke(&s, 800, 600, NO, 900);
            int g2 = s.gesture;
            stroke(&s, 500, 400, YES, 900);
            int g3 = s.gesture; BOOL t3 = s.hasTarget, glide3 = s.gliding;
            stroke(&s, 500, 400, YES, 900);
            int g4 = s.gesture; BOOL t4 = s.hasTarget;
            CHECK(g1 == 1 && !t1 && !glide1 && !live1, "KT's sequence: the stroke over the panel has nothing to scroll, does not glide and ends at the lift");
            CHECK(g2 == 2, "KT's sequence: the next stroke over the panel is its own gesture");
            CHECK(g3 == 3 && t3 && glide3, "KT's sequence: the stroke over Settings is a new gesture with Settings as its target, and glides");
            CHECK(g4 == 4 && t4, "KT's sequence: a stroke during Settings' glide is a new gesture, its target asked again");
        }
        {   // fingers that rest on the trackpad and go on: one gesture (no glide was started: slow at the lift)
            Sc s = {0};
            stroke(&s, 500, 400, YES, 40);
            stroke(&s, 500, 400, YES, 40);
            CHECK(s.gesture == 1, "a slow stroke that rests and goes on at the same place stays one gesture");
        }

        // ---------------------------------------------------------------- finding 3: the bottom edge, the recentre
        const double f = 1.0 / 120;
        {   Seg a[] = {{100, 100.042, f, 12, 1}};   // an aiming flick at the Dock: 60 pt past the edge in 42 ms (the log: "overshoot 40.7 > 40", 41.4, 141.2)
            double left = edgeRun(a, 1);
            CHECK(left < 0 && gPeak > gEdgePush && oldRuleSum(a, 1) > 40, "edge: an aiming flick at the Dock stays on the TV (beta1-3's rule left: over 40 pt)"); }
        {   Seg a[] = {{100, 100.042, f, 12, 1}, {100.5, 100.53, f, 2, 1}};
            CHECK(edgeRun(a, 2) < 0, "edge: a flick and a nudge half a second later stay on the TV"); }
        {   Seg a[] = {{100, 103, f, 0.5, 1}};   // 60 pt/s downwards for 3 s: 180 pt in sum
            double left = edgeRun(a, 1);
            CHECK(left < 0 && gPeak < gEdgePush && oldRuleSum(a, 1) > 40, "edge: a slide along the Dock with a little downward in it never gets hard and stays (beta1-3's rule left)"); }
        {   Seg a[] = {{100, 101, f, 3, 1}};   // a deliberate push: 360 pt/s kept up
            double left = edgeRun(a, 1);
            CHECK(left > 100 + gEdgeDwell && left < 100.6, "edge: a hard push held leaves for the iPad, after the hold (0.3 s) and within 0.6 s"); }
        {   Seg a[] = {{100, 100.25, f, 3, 1}, {100.25, 100.26, f, 0, 2}, {100.26, 100.51, f, 3, 1}};
            CHECK(edgeRun(a, 3) < 0, "edge: a push broken by a move up starts again from nothing"); }
        {   Seg a[] = {{100, 100.2, f, 3, 1}, {100.35, 100.55, f, 3, 1}};
            CHECK(edgeRun(a, 2) < 0, "edge: a push that stopped (0.15 s without one) is over: the next one starts from nothing"); }
        {   Seg a[] = {{100, 100.2, f, 8, 1}, {100.35, 100.55, f, 8, 1}};   // (so hard that its level is still over the mark after the pause)
            CHECK(edgeRun(a, 2) < 0, "edge: two hard shoves with a stop in between are two pushes, not one held"); }
        {   Seg a[] = {{100, 100.2, f, 3, 1}, {100.2, 100.24, f, 0, 0}, {100.24, 100.6, f, 3, 1}};
            double left = edgeRun(a, 3);
            CHECK(left > 100.3 && left < 100.6, "edge: sideways events inside a push do not break it"); }
        {   Seg a[] = {{100, 101, 0.05, 20, 1}};   // few events (20 a second), each big
            double left = edgeRun(a, 1);
            CHECK(left > 100.3 && left < 100.7, "edge: a hard push that comes as few big events leaves too"); }
        CHECK(!XRecentreWarps(NO, 10, 0, 0.25), "recentre: not near an edge: none");
        CHECK(XRecentreWarps(YES, 10, 0, 0.25), "recentre: near an edge, none on its way: one is sent");
        CHECK(!XRecentreWarps(YES, 10.1, 10, 0.25) && XRecentreWarps(YES, 10.26, 10, 0.25), "recentre: none while one is on its way; again when its landing was not seen in time");
        CHECK(!XRecentreWarps(YES, 10, 10.05, 0.25), "recentre: none while the entry's own is scheduled");
        {   int sent = 0; double warpAt = 0;   // 100 ms of events near the edge before the first recentre lands (12 events at 120 a second)
            for (double t = 50; t < 50.1 - 1e-9; t += f) if (XRecentreWarps(YES, t, warpAt, 0.25)) { warpAt = t; sent++; }
            CHECK(sent == 1, "recentre: one for a run of events that were still on their way (beta1-3 sent one for each)"); }

        // ---------------------------------------------------------------- finding 5: whose lights follow the cursor
        CHECK(XLightsMayFollow(1, YES, NO, NO) && XLightsMayFollow(2, YES, NO, NO), "lights: the window in front at the cursor, or the menu bar, follows the cursor");
        CHECK(!XLightsMayFollow(0, YES, NO, NO) && !XLightsMayFollow(-1, YES, NO, NO), "lights: the Dock, a panel or the desktop in front: no light follows");
        CHECK(!XLightsMayFollow(1, YES, YES, NO) && !XLightsMayFollow(2, YES, YES, NO), "lights: none while a menu is open");
        CHECK(!XLightsMayFollow(1, NO, NO, NO) && !XLightsMayFollow(1, YES, NO, YES), "lights: none without the TV's cursor, none on a window on its way out");

        // ---------------------------------------------------------------- finding 6: the TV Dock's corners
        CHECK(fabs(XDockIconCorner(YES, YES, 0.2253, 54) - 0.2253 * 54) < 1e-9, "Dock: Finder's face is cut with the corner MacDock gives for it");
        CHECK(XDockIconCorner(YES, YES, 0, 54) == 0, "Dock: a Finder picture that comes shaped (an icon theme's, the icon chain's) is not cut again");
        CHECK(fabs(XDockIconCorner(YES, NO, 0, 54) - 54 * 0.2237) < 1e-9, "Dock: Launchpad and Downloads keep their corner");
        CHECK(XDockIconCorner(NO, NO, 0.2253, 54) == 0, "Dock: an app's icon comes shaped from the system");
    }
    return fails ? 1 : 0;
}
