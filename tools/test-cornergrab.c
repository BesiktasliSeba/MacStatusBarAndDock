// test-cornergrab.c -- pure C11 unit tests for common/CornerGrab.h ("Drag a Corner into a Window", 1.8.9.11, 225 / 225e): the corner zones, the
// immediate-overtake (no-hold) move-threshold / commit state machine, system-gesture failure-requirement rules, the live picture's rect and the
// window's final frame. Compiles cleanly under -std=c11 -O2 -Wall -Wextra -Werror -Wpedantic and under -fsanitize=address,undefined.
#include <math.h>
#include <stdarg.h>
#include <stdio.h>
#include "CornerGrab.h"

static int gPass = 0, gFail = 0;
static void check(int ok, const char *what, ...) __attribute__((format(printf, 2, 3)));
static void check(int ok, const char *what, ...) {
    if (ok) { gPass++; return; }
    gFail++;
    va_list ap; va_start(ap, what);
    fprintf(stderr, "FAIL: "); vfprintf(stderr, what, ap); fprintf(stderr, "\n");
    va_end(ap);
}
static int near(double a, double b) { return fabs(a - b) < 0.001; }
static int rectIs(MSBDGrabRect r, double x, double y, double w, double h) { return near(r.x, x) && near(r.y, y) && near(r.w, w) && near(r.h, h); }

// Screen sizes in points: three landscape shapes and one portrait.
static const double kScreens[][2] = {{1194, 834}, {1366, 1024}, {1024, 768}, {834, 1194}};

static void test_zones(void) {
    for (unsigned i = 0; i < sizeof kScreens / sizeof kScreens[0]; i++) {
        double W = kScreens[i][0], H = kScreens[i][1];
        check(MSBDCornerGrabZoneAt(0, H, W, H) == kMSBDCornerBottomLeft, "%gx%g: the very bottom-left corner", W, H);
        check(MSBDCornerGrabZoneAt(W, H, W, H) == kMSBDCornerBottomRight, "%gx%g: the very bottom-right corner", W, H);
        check(MSBDCornerGrabZoneAt(kMSBDCornerGrabZone, H - kMSBDCornerGrabZone, W, H) == kMSBDCornerBottomLeft, "%gx%g: the zone's inner edge counts (left)", W, H);
        check(MSBDCornerGrabZoneAt(W - kMSBDCornerGrabZone, H - kMSBDCornerGrabZone, W, H) == kMSBDCornerBottomRight, "%gx%g: the zone's inner edge counts (right)", W, H);
        check(MSBDCornerGrabZoneAt(kMSBDCornerGrabZone + 0.5, H - 2, W, H) == kMSBDCornerNone, "%gx%g: just right of the left zone: none", W, H);
        check(MSBDCornerGrabZoneAt(10, H - kMSBDCornerGrabZone - 0.5, W, H) == kMSBDCornerNone, "%gx%g: just above the zone: none", W, H);
        check(MSBDCornerGrabZoneAt(W / 2, H - 1, W, H) == kMSBDCornerNone, "%gx%g: the Home indicator's middle: none", W, H);
        check(MSBDCornerGrabZoneAt(1, 1, W, H) == kMSBDCornerNone && MSBDCornerGrabZoneAt(W - 1, 1, W, H) == kMSBDCornerNone, "%gx%g: top corners: none", W, H);
        check(MSBDCornerGrabZoneAt(-1, H, W, H) == kMSBDCornerNone && MSBDCornerGrabZoneAt(W + 1, H, W, H) == kMSBDCornerNone && MSBDCornerGrabZoneAt(5, H + 1, W, H) == kMSBDCornerNone,
              "%gx%g: off screen: none", W, H);
    }
    check(MSBDCornerGrabZoneAt(NAN, 800, 1194, 834) == kMSBDCornerNone && MSBDCornerGrabZoneAt(5, INFINITY, 1194, 834) == kMSBDCornerNone, "not a number: none");
    check(MSBDCornerGrabZoneAt(5, 5, 0, 0) == kMSBDCornerNone && MSBDCornerGrabZoneAt(5, 5, -1, 10) == kMSBDCornerNone, "no screen: none");
}

static MSBDCornerGrab fresh(double W, double H) { MSBDCornerGrab g = {0}; g.screenW = W; g.screenH = H; return g; }

static void test_machine(void) {
    const double W = 1194, H = 834;
    check(kMSBDCornerGrabStart >= 3.0 && kMSBDCornerGrabStart <= 12.0, "move threshold is a few pt (3..12 pt, got %g)", kMSBDCornerGrabStart);
    {   // ineligible (switch off, Stage Manager, no full-screen app, ...): failed at once on touch-down
        MSBDCornerGrab g = fresh(W, H);
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvDown, 5, H - 5, 0, 0) == kMSBDGrabActFail && g.state == kMSBDGrabIdle, "ineligible down: fail, idle");
    }
    {   // down outside the zones (e.g. Home bar middle): failed at once on touch-down so Home swipe runs with 0 delay
        MSBDCornerGrab g = fresh(W, H);
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvDown, W / 2, H - 4, 0, 1) == kMSBDGrabActFail && g.state == kMSBDGrabIdle, "down on Home bar middle: fail immediately");
    }
    {   // a plain tap in the corner (even with slight < kMSBDCornerGrabStart finger roll, short or long): stays the app's without flashing the corner arc (237 N1)
        MSBDCornerGrab g = fresh(W, H);
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvDown, 20, H - 20, 0, 1) == kMSBDGrabActNone && g.state == kMSBDGrabPressed && g.corner == kMSBDCornerBottomLeft, "corner down: pressed silently (no arc flash on tap)");
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvMove, 23, H - 22, 0.03, 1) == kMSBDGrabActNone && g.state == kMSBDGrabPressed, "3.6 pt finger jitter (< 6 pt): still pressed, not grabbed yet");
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvUp, 23, H - 22, 0.08, 1) == kMSBDGrabActFail && g.state == kMSBDGrabIdle, "lifted without moving >= 6 pt: fail (the app's tap)");
        // even if held still 0.5 s without moving >= 6 pt, lifting is still a tap (no timer steals a stationary press!)
        MSBDCornerGrabStep(&g, kMSBDGrabEvDown, 20, H - 20, 1.0, 1);
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvUp, 21, H - 20, 1.55, 1) == kMSBDGrabActFail && g.state == kMSBDGrabIdle, "stationary long press < 6 pt + lift: fail (not stolen without drag)");
    }
    {   // 225e immediate overtake (no hold!): a fast corner swipe/drag at t=0.01 s begins our corner drag at once!
        MSBDCornerGrab g = fresh(W, H);
        MSBDCornerGrabStep(&g, kMSBDGrabEvDown, W - 12, H - 12, 0.0, 1);
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvMove, W - 20, H - 20, 0.01, 1) == kMSBDGrabActBegin && g.state == kMSBDGrabGrabbed, "fast 11.3 pt move at 10 ms (0 hold!): begins immediately");
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvMove, W - 200, H - 150, 0.08, 1) == kMSBDGrabActMove && g.state == kMSBDGrabGrabbed, "subsequent move: move");
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvDown, 10, H - 10, 0.12, 1) == kMSBDGrabActFail && g.state == kMSBDGrabGrabbed, "second finger while grabbed: ignored, grab continues");
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvUp, W - 400, H - 300, 0.22, 1) == kMSBDGrabActCommit && g.state == kMSBDGrabCommitting, "let go far inward after fast 220 ms swipe: commit");
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvDown, 10, H - 10, 0.30, 1) == kMSBDGrabActFail, "new finger while window opens: not ours");
        MSBDCornerGrabStep(&g, kMSBDGrabEvWindowReady, 0, 0, 0.75, 1);
        check(g.state == kMSBDGrabIdle, "window ready: idle");
    }
    {   // exact boundary at kMSBDCornerGrabStart (6.0 pt): 5.99 pt stays Pressed, 6.00 pt begins Grabbed
        MSBDCornerGrab g = fresh(W, H);
        MSBDCornerGrabStep(&g, kMSBDGrabEvDown, 20, H - 20, 0.0, 1);
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvMove, 20 + kMSBDCornerGrabStart - 0.01, H - 20, 0.02, 1) == kMSBDGrabActNone && g.state == kMSBDGrabPressed, "just below threshold: still pressed");
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvMove, 20 + kMSBDCornerGrabStart, H - 20, 0.03, 1) == kMSBDGrabActBegin && g.state == kMSBDGrabGrabbed, "at threshold: begins");
    }
    {   // a second finger BEFORE moving >= 6 pt (e.g. 4-finger scrunch pinch where one finger landed in a corner): fails so pinch works
        MSBDCornerGrab g = fresh(W, H);
        MSBDCornerGrabStep(&g, kMSBDGrabEvDown, 15, H - 15, 0.0, 1);
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvDown, 300, H - 200, 0.01, 1) == kMSBDGrabActFail, "second finger while pressed: fail");
    }
    {   // short corner drag + brief pause (< 64 pt inward, >= 6 pt, paused >= 40 ms): grabs (blocking Screenshot / Quick Note) and springs back cleanly
        MSBDCornerGrab g = fresh(W, H);
        MSBDCornerGrabStep(&g, kMSBDGrabEvDown, 15, H - 15, 0.0, 1);
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvMove, 15 + 40, H - 15 - 40, 0.05, 1) == kMSBDGrabActBegin && g.state == kMSBDGrabGrabbed, "40 pt drag begins our grab (blocking iPadOS corner swipe)");
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvUp, 15 + 40, H - 15 - 40, 0.12, 1) == kMSBDGrabActSpringBack && g.state == kMSBDGrabIdle, "let go after 40 pt + 70 ms pause (< 64 pt, v decayed to 0): spring back");
    }
    {   // Stage-Manager-style quick inward flick (45 pt physical travel at ~600 pt/s, no pause): 55 ms velocity projection carries past 64 pt and commits!
        MSBDCornerGrab g = fresh(W, H);
        MSBDCornerGrabStep(&g, kMSBDGrabEvDown, W - 15, H - 15, 0.0, 1);
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvMove, W - 35, H - 35, 0.030, 1) == kMSBDGrabActBegin, "quick flick sample 1: begins");
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvMove, W - 60, H - 60, 0.070, 1) == kMSBDGrabActMove, "quick flick sample 2: 45 pt inward at ~625 pt/s");
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvUp, W - 60, H - 60, 0.075, 1) == kMSBDGrabActCommit && g.state == kMSBDGrabCommitting,
              "quick 45 pt inward flick commits via 55 ms throw projection");
    }
    {   // tiny < 20 pt edge brush at high speed: never commits accidentally (springs back)
        MSBDCornerGrab g = fresh(W, H);
        MSBDCornerGrabStep(&g, kMSBDGrabEvDown, W - 15, H - 15, 0.0, 1);
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvMove, W - 31, H - 31, 0.012, 1) == kMSBDGrabActBegin, "16 pt fast edge brush: begins");
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvUp, W - 31, H - 31, 0.015, 1) == kMSBDGrabActSpringBack && g.state == kMSBDGrabIdle,
              "16 pt (< 20 pt) fast edge brush: spring back");
    }
    {   // 237 S1 direction gate: outward or downward moves (>= 6 pt toward bottom or side bezel) fail immediately so scrolls, virtual sticks and resting thumbs stay the app's
        MSBDCornerGrab g = fresh(W, H);
        MSBDCornerGrabStep(&g, kMSBDGrabEvDown, 30, H - 30, 0.0, 1);
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvMove, 0, H, 0.05, 1) == kMSBDGrabActFail && g.state == kMSBDGrabIdle,
              "237 S1: diagonal outward move >= 6 pt fails immediately (stays the app's)");
        MSBDCornerGrabStep(&g, kMSBDGrabEvDown, 30, H - 30, 0.2, 1);
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvMove, 31, H - 22, 0.23, 1) == kMSBDGrabActFail && g.state == kMSBDGrabIdle,
              "237 S1: downward scroll move >= 6 pt fails immediately (stays the app's)");
        MSBDCornerGrabStep(&g, kMSBDGrabEvDown, W - 30, H - 30, 0.4, 1);
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvMove, W - 22, H - 29, 0.43, 1) == kMSBDGrabActFail && g.state == kMSBDGrabIdle,
              "237 S1: sideways outward move >= 6 pt on bottom-right fails immediately");
        // once Grabbed via an inward start, moving back outward tracks smoothly and springs back on let-go
        MSBDCornerGrabStep(&g, kMSBDGrabEvDown, 30, H - 30, 0.6, 1);
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvMove, 40, H - 40, 0.62, 1) == kMSBDGrabActBegin && g.state == kMSBDGrabGrabbed, "inward start begins");
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvMove, 10, H - 10, 0.70, 1) == kMSBDGrabActMove, "moving back toward corner after grab tracks");
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvUp, 10, H - 10, 0.80, 1) == kMSBDGrabActSpringBack && g.state == kMSBDGrabIdle, "let go back at corner: spring back");
    }
    {   // straight up from bottom-left corner (0 hold, 70 pt up): begins immediately (preventing Home indicator in the zone) and commits
        MSBDCornerGrab g = fresh(W, H);
        MSBDCornerGrabStep(&g, kMSBDGrabEvDown, 20, H - 10, 0.0, 1);
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvMove, 20, H - 25, 0.02, 1) == kMSBDGrabActBegin, "straight up 15 pt from corner: begins");
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvUp, 20, H - 80, 0.18, 1) == kMSBDGrabActCommit, "straight up 70 pt from corner: commit");
    }
    {   // cancelled (the screen locks, a call): pressed fails, grabbed springs back
        MSBDCornerGrab g = fresh(W, H);
        MSBDCornerGrabStep(&g, kMSBDGrabEvDown, 20, H - 20, 0, 1);
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvCancel, 0, 0, 0.05, 1) == kMSBDGrabActFail && g.state == kMSBDGrabIdle, "cancel while pressed: fail");
        MSBDCornerGrabStep(&g, kMSBDGrabEvDown, 20, H - 20, 1.0, 1);
        MSBDCornerGrabStep(&g, kMSBDGrabEvMove, 40, H - 40, 1.02, 1);
        check(MSBDCornerGrabStep(&g, kMSBDGrabEvCancel, 0, 0, 1.1, 1) == kMSBDGrabActSpringBack && g.state == kMSBDGrabIdle, "cancel while grabbed: spring back");
    }
    check(MSBDCornerGrabStep(NULL, kMSBDGrabEvDown, 0, 0, 0, 1) == kMSBDGrabActNone, "no machine: nothing");
    {   MSBDCornerGrab g = fresh(W, H); check(MSBDCornerGrabStep(&g, 99, 0, 0, 0, 1) == kMSBDGrabActNone && g.state == kMSBDGrabIdle, "an unknown event: nothing"); }
}

static void test_must_fail_before(void) {   // 225e: system-gesture failure-requirement rule + ADD 3 never-attach-on-Stage-Manager + ADD 2 springs
    check(MSBDCornerGrabMustFailBefore(1, 0, 1, 0, 1, 0) == 1,
          "225e: direct-touch external system gesture on UISystemGestureView (SBCornerFingerPan / SBHomeGesturePan) MUST wait for ours to fail");
    check(MSBDCornerGrabMustFailBefore(0, 0, 1, 0, 1, 0) == 0, "225e: switch OFF or Stage Manager -> 0 (stock corner swipes untouched)");
    check(MSBDCornerGrabMustFailBefore(1, 1, 1, 0, 1, 0) == 0, "225e: self -> 0 (never cycle on self)");
    check(MSBDCornerGrabMustFailBefore(1, 0, 0, 0, 1, 0) == 0, "225e: recognizer on another view -> 0");
    check(MSBDCornerGrabMustFailBefore(1, 0, 1, 1, 1, 0) == 0, "225e: UIHoverGestureRecognizer (DMPtrHoverRecognizer) -> 0");
    check(MSBDCornerGrabMustFailBefore(1, 0, 1, 0, 0, 0) == 0, "225e: Pencil-only / indirect-only recognizer -> 0");
    check(MSBDCornerGrabMustFailBefore(1, 0, 1, 0, 1, 1) == 0, "225e: __UISystemGestureManager _internalGestures (_UIExclusiveTouchGestureRecognizer) -> 0");

    // ADD 3: NEVER attach our recognizer on the Stage Manager engine (Apple's resize handle + Apple's corner swipes stay 100% stock)
    check(MSBDCornerGrabShouldAttach(1, 1, 1, 1, 0, 1, 0) == 0 && MSBDCornerGrabShouldAttach(1, 1, 1, 1, 1, 0, 1) == 0,
          "ADD 3: Stage Manager running (smEngine=1) NEVER attaches our recognizer even if switchOn=1");
    check(MSBDCornerGrabShouldAttach(1, 1, 1, 0, 1, 1, 0) == 0,
          "ADD 3: Stage Manager picked (smPicked=1) NEVER attaches our recognizer even during early boot");
    check(MSBDCornerGrabShouldAttach(0, 1, 1, 0, 0, 1, 1) == 0 && MSBDCornerGrabShouldAttach(1, 0, 1, 0, 0, 1, 1) == 0
          && MSBDCornerGrabShouldAttach(1, 1, 0, 0, 0, 1, 1) == 0,
          "ADD 3: switch OFF, hold=0, or windowing OFF never attaches");
    check(MSBDCornerGrabShouldAttach(1, 1, 1, 0, 0, 1, 1) == 1 && MSBDCornerGrabShouldAttach(1, 1, 1, 0, 0, 1, 0) == 1,
          "ADD 3: Aerial / Zetsu / MilkyWay4 with switch ON attaches");
    check(MSBDCornerGrabShouldAttach(1, 1, 1, 0, 0, 0, 0) == 1 && MSBDCornerGrabShouldAttach(1, 1, 1, 0, 0, 0, 1) == 0,
          "ADD 3: pre-settle non-SM boot attaches until engine settles; settled DMEngineNone unregisters");

    // ADD 2: Stage Manager 18.5 measured spring and corner-radius curves
    check(fabs(MSBDCornerGrabSpringStiffness(0.44) - 203.87) < 0.1 && fabs(MSBDCornerGrabSpringDamping(0.44, 0.85) - 24.28) < 0.1,
          "ADD 2: card release spring (resp=0.44, damp=0.85) -> stiffness=203.87, damping=24.28");
    check(fabs(MSBDCornerGrabSpringStiffness(0.532) - 139.49) < 0.1 && fabs(MSBDCornerGrabSpringDamping(0.532, 0.845) - 19.96) < 0.1,
          "ADD 2: measured Stage Manager position settle spring (resp=0.532, damp=0.845) -> stiffness=139.49, damping=19.96");
    check(fabs(MSBDCornerGrabSpringStiffness(NAN) - MSBDCornerGrabSpringStiffness(kMSBDCornerGrabReleaseResponse)) < 0.01
          && fabs(MSBDCornerGrabSpringDamping(0.0, -1.0) - MSBDCornerGrabSpringDamping(kMSBDCornerGrabReleaseResponse, kMSBDCornerGrabReleaseDamping)) < 0.01,
          "ADD 2: non-finite / out-of-range spring parameters fall back cleanly");
    check(near(MSBDCornerGrabCornerRadius(18.0, 0.0), 18.0) && near(MSBDCornerGrabCornerRadius(18.0, 0.5), 15.0)
          && near(MSBDCornerGrabCornerRadius(18.0, 1.0), 12.0),
          "ADD 2 + 237 S7: rounded-bezel display (18.0 pt) morphs continuously 18.0 -> 15.0 -> 12.0 pt (matching kMilkyWayCorner)");
    check(near(MSBDCornerGrabCornerRadius(0.0, 0.0), 0.0) && near(MSBDCornerGrabCornerRadius(0.0, 0.5), 6.0)
          && near(MSBDCornerGrabCornerRadius(0.0, 1.0), 12.0) && near(MSBDCornerGrabCornerRadius(NAN, -1.0), 0.0),
          "ADD 2 + 237 S7: square-bezel display (0.0 pt) morphs continuously 0.0 -> 6.0 -> 12.0 pt");
    double px = 0.0, py = 0.0;
    MSBDCornerGrabThrowPoint(800.0, 600.0, -1000.0, -800.0, &px, &py);
    check(near(px, 800.0 - 55.0) && near(py, 600.0 - 44.0), "ADD 2: 55 ms inertial throw projection");
    MSBDCornerGrabThrowPoint(800.0, 600.0, -99999.0, NAN, &px, &py);
    check(near(px, 800.0 - 0.055 * kMSBDCornerGrabVelocityCap) && near(py, 600.0), "ADD 2: throw projection clamps extreme / NaN velocity");

    // 237 B2: direct corner-swipe refusal rule for SBCornerFingerPanGestureRecognizer -_shouldBegin
    check(MSBDCornerGrabShouldBlockCornerSwipe(1, kMSBDGrabPressed, 0) == 1
          && MSBDCornerGrabShouldBlockCornerSwipe(1, kMSBDGrabGrabbed, 0) == 1
          && MSBDCornerGrabShouldBlockCornerSwipe(1, kMSBDGrabCommitting, 0) == 1
          && MSBDCornerGrabShouldBlockCornerSwipe(1, kMSBDGrabIdle, 1) == 1,
          "237 B2: active engine blocks SBCornerFingerPanGestureRecognizer when grab is active or corner touch is eligible");
    check(MSBDCornerGrabShouldBlockCornerSwipe(0, kMSBDGrabPressed, 1) == 0
          && MSBDCornerGrabShouldBlockCornerSwipe(0, kMSBDGrabGrabbed, 1) == 0
          && MSBDCornerGrabShouldBlockCornerSwipe(1, kMSBDGrabIdle, 0) == 0,
          "237 B2: switch OFF / Stage Manager (active=0) or ineligible corner (Home Screen / failed outward scroll) never blocks stock corner swipe");

    // 237 S2: Split View / Slide Over / Center Window guards
    check(MSBDCornerGrabSceneCoversScreen(0, 0, 1366, 1024, 1366, 1024) == 1
          && MSBDCornerGrabSceneCoversScreen(1.0, -1.0, 1365.0, 1025.0, 1366, 1024) == 1,
          "237 S2: true full-screen app scene covers the screen");
    check(MSBDCornerGrabSceneCoversScreen(0, 0, 678, 1024, 1366, 1024) == 0
          && MSBDCornerGrabSceneCoversScreen(688, 0, 678, 1024, 1366, 1024) == 0
          && MSBDCornerGrabSceneCoversScreen(1026, 48, 320, 952, 1366, 1024) == 0
          && MSBDCornerGrabSceneCoversScreen(333, 112, 700, 800, 1366, 1024) == 0
          && MSBDCornerGrabSceneCoversScreen(NAN, 0, 1366, 1024, 1366, 1024) == 0,
          "237 S2: Split View panes, Slide Over cards and Center Windows do NOT cover the full screen");
    check(MSBDCornerGrabCornerCoveredByOtherScene(kMSBDCornerBottomRight, 1366, 1024, 1026, 48, 320, 952) == 1,
          "237 S2: right-side Slide Over card (inset 20 pt from bezel) blocks bottom-right corner grab");
    check(MSBDCornerGrabCornerCoveredByOtherScene(kMSBDCornerBottomLeft, 1366, 1024, 1026, 48, 320, 952) == 0,
          "237 S2: right-side Slide Over card leaves bottom-left corner clear");
    check(MSBDCornerGrabCornerCoveredByOtherScene(kMSBDCornerBottomLeft, 1366, 1024, 20, 48, 320, 952) == 1,
          "237 S2: left-side Slide Over card blocks bottom-left corner grab");
    check(MSBDCornerGrabCornerCoveredByOtherScene(kMSBDCornerBottomRight, 1366, 1024, 1354, 48, 320, 952) == 0,
          "237 S2: stashed off-screen Slide Over tongue (only 12 pt visible) does NOT block corner grab");
    check(MSBDCornerGrabCornerCoveredByOtherScene(kMSBDCornerBottomRight, 1366, 1024, 0, 0, 1366, 1024) == 0,
          "237 S2: a full-screen background deck view is not treated as a Slide Over card");
}

static void test_inward(void) {
    check(near(MSBDCornerGrabInward(kMSBDCornerBottomRight, 100, 100, 60, 90), 40), "bottom-right: left counts inward");
    check(near(MSBDCornerGrabInward(kMSBDCornerBottomLeft, 100, 100, 160, 90), 60), "bottom-left: right counts inward");
    check(near(MSBDCornerGrabInward(kMSBDCornerBottomLeft, 100, 100, 90, 30), 70), "up counts inward on either corner");
    check(near(MSBDCornerGrabInward(kMSBDCornerBottomRight, 100, 100, 120, 120), 0), "outward: none");
    check(near(MSBDCornerGrabInward(kMSBDCornerNone, 100, 100, 50, 100), 0), "no corner: sideways is not inward");
}

static void test_live_rect(void) {
    const double W = 1194, H = 834, mw = 320, mh = 324;
    check(rectIs(MSBDCornerGrabLiveRect(kMSBDCornerBottomRight, W, H, W - 20, H - 15, W - 20, H - 15, mw, mh), 0, 0, W, H), "bottom-right at the grab: full screen");
    check(rectIs(MSBDCornerGrabLiveRect(kMSBDCornerBottomLeft, W, H, 30, H - 8, 30, H - 8, mw, mh), 0, 0, W, H), "bottom-left at the grab: full screen");
    MSBDGrabRect r = MSBDCornerGrabLiveRect(kMSBDCornerBottomRight, W, H, W - 20, H - 20, W - 420, H - 320, mw, mh);
    check(rectIs(r, 0, 0, W - 400, H - 300), "bottom-right: top-left stays, size follows the finger (%g %g %g %g)", r.x, r.y, r.w, r.h);
    r = MSBDCornerGrabLiveRect(kMSBDCornerBottomLeft, W, H, 20, H - 20, 420, H - 320, mw, mh);
    check(rectIs(r, 400, 0, W - 400, H - 300), "bottom-left: top-right stays (%g %g %g %g)", r.x, r.y, r.w, r.h);
    r = MSBDCornerGrabLiveRect(kMSBDCornerBottomRight, W, H, W - 20, H - 20, 5, 5, mw, mh);
    check(rectIs(r, 0, 0, mw, mh), "dragged to the far corner: the smallest window");
    r = MSBDCornerGrabLiveRect(kMSBDCornerBottomLeft, W, H, 20, H - 20, W - 5, 5, mw, mh);
    check(rectIs(r, W - mw, 0, mw, mh), "bottom-left dragged across: the smallest window at the right");
    r = MSBDCornerGrabLiveRect(kMSBDCornerBottomRight, W, H, W - 20, H - 20, W + 50, H + 50, mw, mh);
    check(rectIs(r, 0, 0, W, H), "dragged outward: the screen, no more");
    r = MSBDCornerGrabLiveRect(kMSBDCornerNone, W, H, 0, 0, 100, 100, mw, mh);
    check(rectIs(r, 0, 0, W, H), "no corner: full screen");
    r = MSBDCornerGrabLiveRect(kMSBDCornerBottomRight, W, H, W - 20, H - 20, NAN, 100, mw, mh);
    check(rectIs(r, 0, 0, W, H), "not a number: full screen");
    r = MSBDCornerGrabLiveRect(kMSBDCornerBottomRight, 300, 300, 290, 290, 0, 0, mw, mh);
    check(rectIs(r, 0, 0, 300, 300), "a minimum larger than the screen: the screen");
}

static void test_final_rect(void) {
    MSBDGrabRect area = {0, 24, 1194, 810 - 2};   // (below a 24 pt menu bar)
    MSBDGrabRect r = MSBDCornerGrabFinalRect((MSBDGrabRect){0, 0, 794, 534}, area, 320, 324);
    check(rectIs(r, 0, 24, 794, 534), "top-left anchored window: moved below the menu bar (%g %g %g %g)", r.x, r.y, r.w, r.h);
    r = MSBDCornerGrabFinalRect((MSBDGrabRect){400, 0, 794, 834}, area, 320, 324);
    check(r.y >= area.y && r.y + r.h <= area.y + area.h + 0.001 && near(r.x, 400) && near(r.w, 794), "a tall window fits the area (%g %g %g %g)", r.x, r.y, r.w, r.h);
    r = MSBDCornerGrabFinalRect((MSBDGrabRect){0, 0, 100, 100}, area, 320, 324);
    check(near(r.w, 320) && near(r.h, 324), "too small: the smallest window");
    MSBDGrabRect side = {84, 24, 1110, 808};   // (a left Dock)
    r = MSBDCornerGrabFinalRect((MSBDGrabRect){0, 0, 600, 500}, side, 320, 324);
    check(near(r.x, 84) && near(r.y, 24), "a side Dock: kept off it");
    r = MSBDCornerGrabFinalRect((MSBDGrabRect){10, 10, 600, 500}, (MSBDGrabRect){0, 0, 0, 0}, 320, 324);
    check(rectIs(r, 10, 10, 600, 500), "no area known: as let go");
}

static void test_picture_scale(void) {
    check(near(MSBDCornerGrabPictureScale((MSBDGrabRect){0, 0, 1194, 834}, 1194, 834), 1.0), "full: 1");
    check(near(MSBDCornerGrabPictureScale((MSBDGrabRect){0, 0, 597, 834}, 1194, 834), 1.0), "half as wide, full height: 1 (cropped, never squeezed)");
    check(near(MSBDCornerGrabPictureScale((MSBDGrabRect){0, 0, 597, 417}, 1194, 834), 0.5), "half each way: 0.5");
    check(near(MSBDCornerGrabPictureScale((MSBDGrabRect){0, 0, 400, 600}, 1194, 834), 600.0 / 834.0), "the larger ratio wins (fills the rect)");
    check(near(MSBDCornerGrabPictureScale((MSBDGrabRect){0, 0, 1, 1}, 1194, 834), 0.05) && near(MSBDCornerGrabPictureScale((MSBDGrabRect){0, 0, 1, 1}, 0, 0), 1.0), "bounds");

    // 259: uniform fit-and-centred picture placement throughout drag and release (0 px offset from content centre, 0 px jump at lift)
    MSBDGrabPlacement p0 = MSBDCornerGrabPicturePlacement((MSBDGrabRect){0, 0, 1194, 834}, 1194, 834, 24.0, 24.0, 0);
    check(near(p0.scale, 1.0) && near(p0.centerX, 597.0) && near(p0.centerY, 417.0) && near(p0.barH, 0.0) && near(p0.barAlpha, 0.0),
          "259: full screen (k=0) is exact 1:1 identity with 0 title bar");

    MSBDGrabPlacement pDrag = MSBDCornerGrabPicturePlacement((MSBDGrabRect){0, 0, 620, 520}, 1194, 834, 24.0, 24.0, 0);
    MSBDGrabPlacement pLift = MSBDCornerGrabPicturePlacement((MSBDGrabRect){0, 24, 620, 520}, 1194, 834, 24.0, 24.0, 1);
    double wantS = 620.0 / 1194.0;   // min(620/1194 = 0.5193, 496/810 = 0.6123): uniform fit, never aspect-fill clipped
    check(near(pDrag.scale, wantS) && near(pDrag.centerX, 310.0) && near(pDrag.barH, 24.0) && near(pDrag.barAlpha, 1.0),
          "259: narrow drag (620x520) scales uniformly to fit width (%.4f) and centres horizontally at 310.0", pDrag.scale);
    check(near(pDrag.centerY + 12.0 * pDrag.scale, 24.0 + 496.0 * 0.5),
          "259: usable app midpoint (y=12..834 midpoint) sits at exact content-area vertical midpoint (272.0)");
    check(near(pDrag.scale, pLift.scale) && near(pDrag.centerX, pLift.centerX) && near(pDrag.centerY, pLift.centerY) && near(pDrag.barH, pLift.barH),
          "259: 0.000 px discontinuity at finger lift between drag (forceTitleBar=0) and release commit (forceTitleBar=1)");

    MSBDGrabPlacement pWide = MSBDCornerGrabPicturePlacement((MSBDGrabRect){194, 0, 1000, 450}, 1194, 834, 24.0, 24.0, 0);
    check(near(pWide.scale, 426.0 / 810.0) && near(pWide.centerX, 500.0) && near(pWide.centerY + 12.0 * pWide.scale, 24.0 + 213.0),
          "259: wide short drag (1000x450, bottom-left) fits height uniformly and centres horizontally at 500.0");

    MSBDGrabPlacement pProp = MSBDCornerGrabPicturePlacement((MSBDGrabRect){0, 0, 597, 429}, 1194, 834, 24.0, 24.0, 1);
    double topOfUsable = (pProp.centerY - 834.0 * 0.5 * pProp.scale) + 24.0 * pProp.scale;
    double botOfUsable = (pProp.centerY + 834.0 * 0.5 * pProp.scale);
    check(near(pProp.scale, 0.5) && near(topOfUsable, 24.0) && near(botOfUsable, 429.0),
          "259: proportional window (597x429) maps usable app area edge-to-edge (24..429) with 0 gap and 0 clip");

    MSBDGrabPlacement pBad = MSBDCornerGrabPicturePlacement((MSBDGrabRect){0, 0, 400, 300}, NAN, 834, -5.0, 999.0, 0);
    check(near(pBad.scale, 1.0) && near(pBad.centerX, 200.0) && near(pBad.centerY, 150.0), "259: non-finite screen handled safely");
}

static void test_stage_ready(void) {   // 225-R1 / 225c-F1: ZetsuWindow is a UIWindow subclass (st.window == nil) + 259 scene-committed hand-off
    check(MSBDCornerGrabStageReady(0.50, 1, 0, 1.0, 0, 1, 1, 0) == 1, "225-R1: Zetsu UIWindow (hasHostWindow=0, zetsuAdopted=1) is ready after 0.45 s");
    check(MSBDCornerGrabStageReady(0.50, 1, 0, 1.0, 0, 1, 0, 0) == 0, "225-R1: Zetsu UIWindow before kZetsuAdoptedKey is NOT ready");
    check(MSBDCornerGrabStageReady(0.30, 1, 0, 1.0, 0, 1, 1, 0) == 0, "225-R1: Zetsu UIWindow before 0.45 s settle is NOT ready");
    check(MSBDCornerGrabStageReady(0.50, 1, 0, 1.0, 0, 0, 0, 1) == 1, "225-R1: Aerial / MilkyWay4 UIView stage (hasHostWindow=1) is ready");
    check(MSBDCornerGrabStageReady(0.50, 1, 0, 1.0, 0, 0, 1, 0) == 0, "225-R1: Aerial / MilkyWay4 UIView without host window is NOT ready");
    check(MSBDCornerGrabStageReady(0.50, 0, 0, 1.0, 0, 0, 0, 1) == 0, "225-R1: missing stage is NOT ready");
    check(MSBDCornerGrabStageReady(0.50, 1, 1, 1.0, 0, 1, 1, 0) == 0, "225-R1: hidden stage is NOT ready");
    check(MSBDCornerGrabStageReady(0.50, 1, 0, 0.85, 0, 1, 1, 0) == 0, "225-R1: translucent stage (alpha <= 0.9) is NOT ready");
    check(MSBDCornerGrabStageReady(0.50, 1, 0, 1.0, 1, 1, 1, 0) == 0, "225-R1: minimized stage is NOT ready");

    // 259: MSBDCornerGrabHandOffReady refuses empty black stages, active veils and uncommitted scene resizes
    check(MSBDCornerGrabHandOffReady(0.55, 0.42, 1, 0.15, 1.60, 1, 0, 1.0, 0, 0, 0, 1, 0, 1, 1, 1, 1) == 0,
          "259: Aerial stage with no _UISceneLayerHostContainerView (hostAttached=0: black early holder) is NOT ready");
    check(MSBDCornerGrabHandOffReady(0.55, 0.42, 1, 0.15, 1.60, 1, 0, 1.0, 0, 0, 0, 1, 1, 0, 1, 1, 1) == 0,
          "259: MilkyWay4 / Aerial stage with active MSBVeil (veilClear=0) is NOT ready");
    check(MSBDCornerGrabHandOffReady(0.55, 0.42, 1, 0.15, 1.60, 1, 0, 1.0, 0, 0, 0, 1, 1, 1, 0, 1, 1) == 0,
          "259: stage whose FBScene contentState != 2 (sceneContentReady=0) is NOT ready");
    check(MSBDCornerGrabHandOffReady(0.55, 0.42, 1, 0.15, 1.60, 1, 0, 1.0, 0, 0, 0, 1, 1, 1, 1, 1, 0) == 0,
          "259: stage whose FBScene resize completion has not fired yet (sceneResizeCommitted=0) is NOT ready");
    check(MSBDCornerGrabHandOffReady(0.35, 0.42, 1, 0.05, 1.60, 1, 0, 1.0, 0, 0, 0, 1, 1, 1, 1, 1, 1) == 0,
          "259: before release spring settle (0.35 < 0.42 s) is NOT ready");
    check(MSBDCornerGrabHandOffReady(0.55, 0.42, 0, 0.15, 1.60, 1, 0, 1.0, 0, 0, 0, 1, 1, 1, 1, 1, 1) == 0,
          "259: before DMWindowLayout placement (layoutPlaced=0) is NOT ready");
    check(MSBDCornerGrabHandOffReady(0.55, 0.42, 1, 0.21, 1.60, 1, 0, 1.0, 0, 0, 0, 1, 1, 1, 1, 1, 1) == 1,
          "259: Aerial / MilkyWay4 stage with hostAttached + veilClear + contentState==2 + resizeCommitted IS ready");
    check(MSBDCornerGrabHandOffReady(0.55, 0.42, 1, 0.21, 1.60, 1, 0, 1.0, 0, 1, 1, 0, 1, 1, 1, 1, 1) == 1,
          "259: Zetsu UIWindow with kZetsuAdoptedKey + hostAttached + contentState==2 + resizeCommitted IS ready");
    check(MSBDCornerGrabHandOffReady(0.55, 0.42, 1, 0.18, 1.60, 1, 0, 1.0, 0, 1, 1, 0, 1, 1, 1, 0, 0) == 1,
          "259: unflexed Zetsu / MilkyWay4 window (needsSceneResize=0) IS ready once hostAttached + veilClear + contentState==2");
    check(MSBDCornerGrabHandOffReady(2.05, 0.42, 1, 1.65, 1.60, 1, 0, 1.0, 0, 0, 0, 1, 1, 1, 1, 1, 0) == 1,
          "259: bounded maxSceneWait fallback (1.65 >= 1.60 s after placement) releases when stage is mounted");
    check(MSBDCornerGrabHandOffReady(2.05, 0.42, 1, 1.65, 1.60, 0, 0, 1.0, 0, 0, 0, 1, 0, 1, 0, 1, 0) == 0,
          "259: maxSceneWait fallback still requires a mounted, visible stage");
    check(MSBDCornerGrabSizeFitsWindow(620.0, 496.0, 620.0, 520.0) == 1
          && MSBDCornerGrabSizeFitsWindow(496.0, 620.0, 620.0, 520.0) == 1
          && MSBDCornerGrabSizeFitsWindow(834.0, 1194.0, 620.0, 520.0) == 0,
          "259: MSBDCornerGrabSizeFitsWindow accepts upright and landscape-turned window scene sizes and rejects full-screen pushes");
}

static void test_overlays_and_layers(void) {   // 225-R3 / 225c-F2, F3
    check(MSBDCornerGrabBlockedByOverlay(1, 0, 0, 0, 0, 0, 0, 0, 0) == 0, "225-R3: unlocked with no overlay/menu is eligible");
    check(MSBDCornerGrabBlockedByOverlay(0, 0, 0, 0, 0, 0, 0, 0, 0) == 1, "225-R3: screen off/locked blocks");
    check(MSBDCornerGrabBlockedByOverlay(1, 1, 0, 0, 0, 0, 0, 0, 0) == 1, "225-R3: stock App Switcher blocks");
    check(MSBDCornerGrabBlockedByOverlay(1, 0, 1, 0, 0, 0, 0, 0, 0) == 1, "225-R3: Cover Sheet blocks");
    check(MSBDCornerGrabBlockedByOverlay(1, 0, 0, 1, 0, 0, 0, 0, 0) == 1, "225-R3 / 225c-F2: Mac Switcher blocks");
    check(MSBDCornerGrabBlockedByOverlay(1, 0, 0, 0, 1, 0, 0, 0, 0) == 1, "225-R3 / 225c-F3: Control Center (Mac or stock) blocks");
    check(MSBDCornerGrabBlockedByOverlay(1, 0, 0, 0, 0, 1, 0, 0, 0) == 1, "225-R3: Spotlight blocks");
    check(MSBDCornerGrabBlockedByOverlay(1, 0, 0, 0, 0, 0, 1, 0, 0) == 1, "225-R3: App Library blocks");
    check(MSBDCornerGrabBlockedByOverlay(1, 0, 0, 0, 0, 0, 0, 1, 0) == 1, "225-R3: open menu-bar menu blocks");
    check(MSBDCornerGrabBlockedByOverlay(1, 0, 0, 0, 0, 0, 0, 0, 1) == 1, "225-R3: open Dock menu blocks");
    check(MSBDCornerGrabWindowLayerInFront(-0.5) == 0 && MSBDCornerGrabWindowLayerInFront(-1.5) == 0 && MSBDCornerGrabWindowLayerInFront(0.0) == 0,
          "225-R3: backgrounded window layers (-0.5 engine, -1.5 native, 0.0 app) are NOT in front");
    check(MSBDCornerGrabWindowLayerInFront(6.0) == 1 && MSBDCornerGrabWindowLayerInFront(1033.0) == 1,
          "225-R3: front floating / pinned window layers (> 0.0) ARE in front");
    check(MSBDCornerGrabWindowLayerInFront(NAN) == 0 && MSBDCornerGrabWindowLayerInFront(-INFINITY) == 0,
          "225-R3: non-finite window levels are NOT in front");
}

static void test_commit_and_edge_states(void) {   // 225-R4 / 225c-F4, 225-R5, 231 polish
    check(MSBDCornerGrabCanCommit(1, 1, 1, 1) == 1, "225-R4: commit allowed when bundle, host, same DMFrontApp and full-screen hold");
    check(!MSBDCornerGrabCanCommit(0, 1, 1, 1) && !MSBDCornerGrabCanCommit(1, 0, 1, 1)
          && !MSBDCornerGrabCanCommit(1, 1, 0, 1) && !MSBDCornerGrabCanCommit(1, 1, 1, 0),
          "225-R4: commit refused if bundle, host, front app identity or full-screen state is lost");

    MSBDCornerGrab g = fresh(1366, 1024);
    MSBDCornerGrabStep(&g, kMSBDGrabEvDown, 1346, 1004, 0.0, 1);
    check(g.state == kMSBDGrabPressed && !MSBDCornerGrabScreenRotated(&g, 1366, 1024) && !MSBDCornerGrabScreenRotated(&g, 1366.4, 1023.6),
          "225-R5: same screen dimensions (within 1 pt) are not a rotation");
    check(MSBDCornerGrabScreenRotated(&g, 1024, 1366) == 1 && MSBDCornerGrabScreenRotated(&g, 1366, 900) == 1 && MSBDCornerGrabScreenRotated(NULL, 100, 100) == 0,
          "225-R5: mid-press / mid-drag orientation change is detected");
    MSBDCornerGrabReset(&g);
    check(g.state == kMSBDGrabIdle && g.corner == kMSBDCornerNone, "225-R5: teardown reset clears active grab state and corner");
    MSBDCornerGrabReset(NULL);

    check(MSBDCornerGrabHostReady(1, 0, 1.0) == 1 && MSBDCornerGrabHostReady(1, 0, 0.06) == 1, "225-R5: visible status-bar window is ready");
    check(!MSBDCornerGrabHostReady(0, 0, 1.0) && !MSBDCornerGrabHostReady(1, 1, 1.0)
          && !MSBDCornerGrabHostReady(1, 0, 0.05) && !MSBDCornerGrabHostReady(1, 0, 0.0) && !MSBDCornerGrabHostReady(1, 0, NAN),
          "225-R5: missing, hidden or faded (alpha <= 0.05) status-bar window is refused");

    check(near(MSBDCornerGrabChromeRamp(1194, 834, 1194, 834), 0.0), "231 polish: full-screen box has 0 chrome ramp");
    check(near(MSBDCornerGrabChromeRamp(1194, 834, 1164, 834), 0.5), "231 polish: 30 pt width shrink gives 0.5 ramp");
    check(near(MSBDCornerGrabChromeRamp(1194, 834, 1194, 804), 0.5), "231 polish: 30 pt height-only shrink (straight-up C7c drag) also gives 0.5 ramp");
    check(near(MSBDCornerGrabChromeRamp(1194, 834, 1194, 574), 1.0) && near(MSBDCornerGrabChromeRamp(1194, 834, 1250, 900), 0.0),
          "231 polish: ramp clamps cleanly to [0, 1]");
}

static void test_still_geometry(void) {   // 259c: the frozen still's bitmap goes where its shape says (the scene's layer host first), never guessed
    check(MSBDCornerGrabStillGeometry(1668, 2388, 834, 1194, 1194, 834) == kMSBDCornerGrabStillHost,
          "259c: a landscape screen: a portrait capture of the scene goes where the portrait layer host lies (the host's own turn)");
    check(MSBDCornerGrabStillGeometry(2388, 1668, 834, 1194, 1194, 834) == kMSBDCornerGrabStillView,
          "259c: a capture of the interface's shape goes where the full-screen view lies");
    check(MSBDCornerGrabStillGeometry(834, 1194, 834, 1194, 834, 1194) == kMSBDCornerGrabStillHost
          && MSBDCornerGrabStillGeometry(1024, 1366, 1024, 1366, 1024, 1366) == kMSBDCornerGrabStillHost,
          "259c: portrait (host and view the same shape): the layer host");
    check(MSBDCornerGrabStillGeometry(1194, 834, 0, 0, 1194, 834) == kMSBDCornerGrabStillView,
          "259c: no live layer host found: the full-screen view's shape still places it");
    check(MSBDCornerGrabStillGeometry(1080, 2388, 834, 1194, 1194, 834) == kMSBDCornerGrabStillNone
          && MSBDCornerGrabStillGeometry(1000, 1000, 834, 1194, 1194, 834) == kMSBDCornerGrabStillNone,
          "259c: a capture of another shape (a window-sized scene, a square) is not this scene's picture: no bitmap");
    check(MSBDCornerGrabStillGeometry(1668 * 1.005, 2388, 834, 1194, 1194, 834) == kMSBDCornerGrabStillHost
          && MSBDCornerGrabStillGeometry(1668 * 1.02, 2388, 834, 1194, 1194, 834) == kMSBDCornerGrabStillNone,
          "259c: the shape is matched within 1 percent (a capture at another scale still fits; 2 percent off does not)");
    check(MSBDCornerGrabStillGeometry(0, 0, 834, 1194, 1194, 834) == kMSBDCornerGrabStillNone
          && MSBDCornerGrabStillGeometry(NAN, 2388, 834, 1194, 1194, 834) == kMSBDCornerGrabStillNone
          && MSBDCornerGrabStillGeometry(1668, 2388, NAN, 1194, NAN, 834) == kMSBDCornerGrabStillNone
          && MSBDCornerGrabStillGeometry(40, 60, 40, 60, 40, 60) == kMSBDCornerGrabStillNone,
          "259c: an empty, NaN or tiny capture (or host / view) gives no bitmap");
}
static void test_hold_rule(void) {   // 259c: the engine's windows held under the card from the re-host to the hand-off, unless they are showing in front already
    check(MSBDCornerGrabHoldWindowsUnderCard(0, 0) && MSBDCornerGrabHoldWindowsUnderCard(0, 3),
          "259c: windows behind the full-screen app (the default): held under the card, however many");
    check(MSBDCornerGrabHoldWindowsUnderCard(1, 0),
          "259c: the window layer in front but no window showing: held (nothing to hide)");
    check(!MSBDCornerGrabHoldWindowsUnderCard(1, 1) && !MSBDCornerGrabHoldWindowsUnderCard(1, 5),
          "259c: windows already showing in front of the app: not held (the card's backdrop would hide them for the wait)");
}
static void test_onscreen_rule(void) {   // 259c: the hand-off waits for what the screen shows, not the model
    check(MSBDCornerGrabOnScreenClear(0.0, 1.0, 1.0) && MSBDCornerGrabOnScreenClear(0.005, 0.99, 1.0),
          "259c: no veil showing and the window fully on screen: clear");
    check(!MSBDCornerGrabOnScreenClear(0.0, 0.0, 1.0) && !MSBDCornerGrabOnScreenClear(0.0, 0.6, 1.0) && !MSBDCornerGrabOnScreenClear(0.0, 0.97, 1.0),
          "259c: Aerial 5 still fading the new window in (on screen under the model's 1): not clear");
    check(!MSBDCornerGrabOnScreenClear(0.3, 1.0, 1.0) && !MSBDCornerGrabOnScreenClear(0.02, 1.0, 1.0),
          "259c: one of our veils still fading out on screen (its alpha already 0): not clear");
    check(MSBDCornerGrabOnScreenClear(0.0, 0.9, 0.9),
          "259c: a window kept part transparent on purpose, no fade running: clear (not waited for)");
    check(!MSBDCornerGrabOnScreenClear(0.0, 1.0, 0.5),
          "259c: a window fading out (on screen over the model): not clear");
    check(!MSBDCornerGrabOnScreenClear(NAN, 1.0, 1.0) && !MSBDCornerGrabOnScreenClear(0.0, NAN, 1.0) && !MSBDCornerGrabOnScreenClear(0.0, 1.0, NAN),
          "259c: NaN anywhere: not clear");
}

int main(void) {
    test_still_geometry();
    test_hold_rule();
    test_onscreen_rule();
    test_zones();
    test_machine();
    test_must_fail_before();
    test_inward();
    test_live_rect();
    test_final_rect();
    test_picture_scale();
    test_stage_ready();
    test_overlays_and_layers();
    test_commit_and_edge_states();
    check(MSBDCornerGrabIsHostClass("UISystemGestureView") == 1, "the host: UIKit's UISystemGestureView (where iPadOS's own system gestures are)");
    check(MSBDCornerGrabIsHostClass("_UISystemGestureWindow") == 0, "never the system gestures window object (it is never asked for an app's touch: 225a1-F1)");
    check(!MSBDCornerGrabIsHostClass("UIView") && !MSBDCornerGrabIsHostClass("UIWindow") && !MSBDCornerGrabIsHostClass("") && !MSBDCornerGrabIsHostClass(NULL),
          "never a plain view, a plain window, an empty or missing name");
    check(!MSBDCornerGrabIsHostClass("UISystemGestureViewX") && !MSBDCornerGrabIsHostClass("UISystemGesture") && !MSBDCornerGrabIsHostClass("_UISystemGestureView"),
          "the exact name only (a longer, shorter or other name is not it; subclasses are found through their superclass chain)");
    check(MSBD_CORNER_GRAB_SHIPPED == 1, "the hold switch is on");
    printf("test-cornergrab: %d passed, %d failed\n", gPass, gFail);
    return gFail ? 1 : 0;
}
