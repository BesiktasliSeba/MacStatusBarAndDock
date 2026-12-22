// test-ext15r7.m -- see test-ext15r7.sh. The iPadOS 15 desktop on an external display: rules cut out of statusbar/Ext15Desktop.m
// (one-r7.inc), run on the Mac against what a device check logged (4 Dec).
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#include <math.h>
#include <stdio.h>
#include "one-r7.inc"

static int fails;
#define CHECK(c, what) do { if (c) printf("PASS  %s\n", what); else { printf("FAIL  %s\n", what); fails++; } } while (0)

// ---- fault B: what a press on the TV starts. The TV root's views at the cursor, FRONT FIRST, as XDragBegin's two loops see them:
// a window's box (isWindow; where on it: the strip, the bottom-right corner or the app's content) or a view of ours (chromeShows: our
// chrome shows something at the point -- XChromeCovers; a pass-through holder with nothing there does not). The model loops keep the
// source's statements (the site checks of test-ext15r7.sh hold the source to them).
typedef struct { BOOL isWindow, chromeShows; int where; } V;   // where: 0 content, 1 title strip, 2 bottom-right corner
enum { kNothing = -1 };
static BOOL oldSeesThrough(BOOL isWindowBox, BOOL chromeCovers) { return NO; }   // beta1-6: any view of ours holding the point stopped the loop
typedef BOOL (*SeeFn)(BOOL, BOOL);
static int resizes(const V *v, int n, SeeFn see) {   // the corner loop: the index of the window resized, or kNothing
    for (int i = 0; i < n; i++) {
        BOOL app = v[i].isWindow;
        if (see(app, app ? NO : v[i].chromeShows)) continue;
        if (!app || v[i].where != 2) break;
        return i;
    }
    return kNothing;
}
static int moves(const V *v, int n, SeeFn see) {   // the strip loop: the index of the window moved, or kNothing
    for (int i = 0; i < n; i++) {
        BOOL app = v[i].isWindow;
        if (see(app, app ? NO : v[i].chromeShows)) continue;
        if (!app) break;
        if (v[i].where == 0) break;   // (content: the app gets the drag)
        return i;
    }
    return kNothing;
}

// ---- the bounce: the stay at the TV's bottom edge (as test-ext15r5.m). One segment = events dt apart from t0 to t1, each `past` points
// past the edge with `kind` (1 a push, 2 ends it, 0 neither). The answer: when the pointer leaves for the iPad (-1: it stays).
typedef struct { double t0, t1, dt, past; int kind; } Seg;
static double edgeRun(const Seg *segs, int n) {
    XEdgePush s = {0, 0, 0};
    for (int i = 0; i < n; i++)
        for (double t = segs[i].t0; t < segs[i].t1 - 1e-9; t += segs[i].dt) {
            s = XEdgePushStep(s, segs[i].kind, segs[i].past, t, gEdgeWindow, gEdgeGap, gEdgePush);
            if (XEdgePushExits(s, t, gEdgeDwell)) return t;
        }
    return -1;
}
static double oldEdgeRun(const Seg *segs, int n) {   // beta1-6: an event that is neither kept the state as it was
    XEdgePush s = {0, 0, 0};
    for (int i = 0; i < n; i++)
        for (double t = segs[i].t0; t < segs[i].t1 - 1e-9; t += segs[i].dt) {
            if (segs[i].kind == 0) { if (XEdgePushExits(s, t, gEdgeDwell)) return t; continue; }
            s = XEdgePushStep(s, segs[i].kind, segs[i].past, t, gEdgeWindow, gEdgeGap, gEdgePush);
            if (XEdgePushExits(s, t, gEdgeDwell)) return t;
        }
    return -1;
}

int main(void) {
    @autoreleasepool {
        // ---------------------------------------------------------------- fault B
        CHECK(XPressSeesThrough(NO, NO), "press: a view of ours that shows nothing at the point (the banner holder after a banner) is looked through");
        CHECK(!XPressSeesThrough(NO, YES), "press: a view of ours that shows something there (the Dock, the menu bar, a banner, a panel) stops the press");
        CHECK(!XPressSeesThrough(YES, NO), "press: a window's box decides the press");
        {   // 58n-check 18:52:54 on: a banner came onto the TV (WhatsApp's own messages came in during the wheel gestures); its holder stays
            // in front, the whole TV, showing nothing once the banner is gone. Then a strip drag and a corner drag on WhatsApp's window.
            V strip[] = {{NO, NO, 0}, {YES, NO, 1}, {YES, NO, 0}};   // banner holder (empty here), WhatsApp's box at its strip, Settings behind
            V corner[] = {{NO, NO, 0}, {YES, NO, 2}};
            CHECK(moves(strip, 3, XPressSeesThrough) == 1, "fault B: after a banner on the TV, a strip drag moves the window under the cursor");
            CHECK(resizes(corner, 2, XPressSeesThrough) == 1, "fault B: after a banner on the TV, a corner drag resizes the window");
            CHECK(moves(strip, 3, oldSeesThrough) == kNothing && resizes(corner, 2, oldSeesThrough) == kNothing,
                  "fault B: beta1-6's rule reproduces the device's fault (no move, no resize: the press goes to the app)");
        }
        {   V v[] = {{NO, YES, 0}, {YES, NO, 1}};   // a banner showing right there (XInSystemHolder takes the press before these loops)
            CHECK(moves(v, 2, XPressSeesThrough) == kNothing && resizes(v, 2, XPressSeesThrough) == kNothing, "press: a banner shown at the point is not looked through"); }
        {   V v[] = {{NO, YES, 0}, {YES, NO, 2}};   // the TV Dock in front of a window's corner
            CHECK(resizes(v, 2, XPressSeesThrough) == kNothing, "press: the Dock in front of a window's corner keeps the press (no resize through the Dock)"); }
        {   V v[] = {{NO, NO, 0}, {NO, NO, 0}, {YES, NO, 1}};   // the banner holder and Control Center's holder, both empty here
            CHECK(moves(v, 3, XPressSeesThrough) == 2, "press: two empty holders in front are both looked through"); }
        {   V v[] = {{NO, NO, 0}, {YES, NO, 0}};   // content under the empty holder: the app gets the drag (not a move)
            CHECK(moves(v, 2, XPressSeesThrough) == kNothing && resizes(v, 2, XPressSeesThrough) == kNothing, "press: on a window's content the app gets the drag, as before"); }
        {   V v[] = {{YES, NO, 1}};   // no holder: as before
            CHECK(moves(v, 1, XPressSeesThrough) == 0 && moves(v, 1, oldSeesThrough) == 0, "press: with no holder on the TV, a strip drag moves the window as in beta1-6"); }

        // ---------------------------------------------------------------- the bounce
        const double f = 1.0 / 87;   // (the device's stay: 61 events in 0.7 s)
        {   // 18:56:31 as the exit line has it: ONE event pushed 112 pt past the bottom edge, then events that are neither (on the bottom row,
            // sideways or no motion), for the rest of the 0.7 s stay
            Seg a[] = {{100, 100 + f, f, 112, 1}, {100 + f, 100.7, f, 0, 0}};
            CHECK(edgeRun(a, 2) < 0, "bounce: one hard event and no push after it stays on the TV");
            CHECK(oldEdgeRun(a, 2) > 100.29 && oldEdgeRun(a, 2) < 100.32, "bounce: beta1-6's rule left 0.3 s after that one event (the device's 0.7 s drop)");
        }
        {   Seg a[] = {{100, 100.042, 1.0 / 120, 30, 1}, {100.05, 102, 1.0 / 120, 0, 0}};   // a hard flick at the Dock, then a slide along it
            CHECK(edgeRun(a, 2) < 0 && oldEdgeRun(a, 2) > 0, "bounce: a hard flick at the Dock then a slide along the bottom row stays (beta1-6 left)"); }
        {   Seg a[] = {{100, 100 + f, f, 112, 1}, {101.5, 101.5 + f, f, 0, 0}};   // one hard event; the next event 1.5 s later is neither
            CHECK(edgeRun(a, 2) < 0 && oldEdgeRun(a, 2) > 0, "bounce: a stale hard push is over when the next event comes (beta1-6 left seconds later)"); }
        {   Seg a[] = {{100, 101, 1.0 / 62, 6, 1}};   // the check's own push down (8-count reports, 62 a second, level ~110)
            double left = edgeRun(a, 1);
            CHECK(left > 100 + gEdgeDwell && left < 100.6, "bounce: a hard push held still leaves for the iPad, after the hold and within 0.6 s"); }
        {   Seg a[] = {{100, 100.2, 1.0 / 120, 3, 1}, {100.2, 100.24, 1.0 / 120, 0, 0}, {100.24, 100.6, 1.0 / 120, 3, 1}};
            double left = edgeRun(a, 3);
            CHECK(left > 100.3 && left < 100.6, "bounce: sideways events inside a held push still do not break it (r5's case)"); }
        {   Seg a[] = {{100, 101, 0.05, 20, 1}};
            double left = edgeRun(a, 1);
            CHECK(left > 100.3 && left < 100.7, "bounce: a hard push that comes as few big events (20 a second) still leaves"); }
        {   Seg a[] = {{100, 100.25, 1.0 / 120, 3, 1}, {100.25, 100.26, 1.0 / 120, 0, 2}, {100.26, 100.51, 1.0 / 120, 3, 1}};
            CHECK(edgeRun(a, 3) < 0, "bounce: a move up still ends a push"); }

        // ---------------------------------------------------------------- the shield gone deaf; the right click
        CHECK(XShieldDeaf(3, 0.35) && XShieldDeaf(9, 2), "deaf: three looks in a row with the pointer moving and nothing heard for 0.3 s");
        CHECK(!XShieldDeaf(2, 5) && !XShieldDeaf(0, 60) && !XShieldDeaf(3, 0.3), "deaf: not after two looks, not for a pointer that rests, not within 0.3 s");
        CHECK(XIsRightClick(2, NO) && XIsRightClick(2, YES) && XIsRightClick(3, NO), "right click: the right button, alone or with the left one held");
        CHECK(XIsRightClick(1, YES), "right click: Control and a click");
        CHECK(!XIsRightClick(1, NO) && !XIsRightClick(0, NO) && !XIsRightClick(0, YES), "right click: not a plain click, not an event that names no button (a finger, or a pointer whose event does not say)");

        CHECK(XWindowAsleep(YES, NO, NO), "deaf: a window's app in the background while the iPad is unlocked is asleep");
        CHECK(!XWindowAsleep(YES, YES, NO) && !XWindowAsleep(YES, NO, YES) && !XWindowAsleep(NO, NO, NO), "deaf: not one in the foreground, not at the Lock Screen, not when the scene does not say");
        // ---------------------------------------------------------------- a press: what is sent as it goes on
        {   XPress p = {0};
            CHECK(XPressStep(&p, 0, YES, 0) == XPressBegin && XPressStep(&p, 1, YES, 1.5) == XPressNone && XPressStep(&p, 2, YES, 1.5) == XPressEnd, "press: into an app at once; a hand that trembles is still a click there"); }
        {   XPress p = {0};
            CHECK(XPressStep(&p, 0, NO, 0) == XPressNone && XPressStep(&p, 1, NO, 2.9) == XPressNone && XPressStep(&p, 2, NO, 2.9) == XPressClick, "press: on something of ours it is a click when the button comes up"); }
        {   XPress p = {0}; XPressStep(&p, 0, NO, 0);
            CHECK(XPressStep(&p, 1, NO, 3) == (XPressBegin | XPressMove) && XPressStep(&p, 1, NO, 0.5) == XPressMove && XPressStep(&p, 2, NO, 0.5) == (XPressEnd | XPressMove), "press: 3 points make a drag of it, once, and it stays one also back at its start"); }
        {   XPress p = {0}; XPressStep(&p, 0, YES, 0);
            CHECK(XPressStep(&p, 1, YES, 4) == XPressMove && XPressStep(&p, 3, YES, 4) == (XPressEnd | XPressMove) && XPressStep(&p, 2, YES, 4) == XPressNone, "press: in an app the drag goes on from the same press, a cancel ends it, and nothing comes after"); }
        {   XPress p = {0}; XPressStep(&p, 0, NO, 0);
            CHECK(XPressStep(&p, 3, NO, 0) == XPressNone && XPressStep(&p, 1, NO, 50) == XPressNone, "press: cancelled before it was a drag, it is nothing"); }

        printf("%s: %d failed\n", fails ? "FAIL" : "ALL PASSED", fails);
    }
    return fails ? 1 : 0;
}
