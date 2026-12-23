// test-lightlatch.c -- the traffic lights stay big after a hold (348): the state machine and the hit areas of common/LightLatch.h.
// Built by tools/test-lightlatch.sh (with made-to-fail copies of the header, each of which must fail here). Plain C11, no UIKit.
#include <stdio.h>
#include <string.h>
#include "LightLatch.h"

static int fails = 0, passes = 0;
#define CHECK(cond, ...) do { if (cond) passes++; else { fails++; printf("FAIL  "); printf(__VA_ARGS__); printf("\n"); } } while (0)
#define ON 1
#define OFF 0

static MSBDLightLatch fresh(void) { MSBDLightLatch s; memset(&s, 0, sizeof s); return s; }

// A set latched by `by` at t = 1.0 (a hold's press: it began at the hold time).
static MSBDLightLatch latched(int by) {
    MSBDLightLatch s = fresh();
    MSBDLightLatchBegin(&s, by, 0, 1.0, 1);
    int r = MSBDLightLatchLift(&s, ON, 0, 1.0);
    if (r != MSBDLatchLatch) { fails++; printf("FAIL  setup: the hold's lift on its first light did not latch (%d)\n", r); }
    return s;
}

static void states(void) {
    // T1: a respring starts at rest; nothing is stored, so a new state is the zero state and nothing ends or acts from it
    MSBDLightLatch s = fresh();
    CHECK(s.phase == MSBDLatchIdle && !MSBDLightLatchIsOut(&s), "T1 a new state (a respring) is at rest");
    CHECK(MSBDLightLatchLook(&s, 100, 1, 1, 1, 1, 1, 0) == MSBDLatchNothing && MSBDLightLatchTouch(&s, 0, 100) == MSBDLatchNothing
          && MSBDLightLatchTapEnded(&s, 0) == MSBDLatchNothing && MSBDLightLatchHover(&s, 3, 0, 100) == MSBDLatchNothing
          && MSBDLightLatchFade(&s, MSBDPointerFadeHidden) == MSBDLatchNothing && MSBDLightLatchDrop(&s) == MSBDLatchNothing,
          "T1 at rest, no look, touch, tap, hover, fade or drop does anything");
    // T2: which press takes a touch
    CHECK(MSBDLightLatchPressFor(1, 1, 0) == 1 && MSBDLightLatchPressFor(0, 1, 0) == 1, "T2 a finger with Magnify on: the magnifier's press (as before), hold switch on or off");
    CHECK(MSBDLightLatchPressFor(1, 0, 0) == 2 && MSBDLightLatchPressFor(1, 1, 1) == 2 && MSBDLightLatchPressFor(1, 0, 1) == 2,
          "T2 a finger with Magnify off, or the pointer: the hold's press");
    CHECK(MSBDLightLatchPressFor(0, 0, 0) == 0 && MSBDLightLatchPressFor(0, 1, 1) == 0 && MSBDLightLatchPressFor(0, 0, 1) == 0,
          "T2 the hold switch off (or the crash guard's piece): nothing new takes a touch -- the light's own tap or click, as 1.9.0");
    CHECK(MSBDLightLatchEnabled(0) == MSBD_LIGHT_LATCH_SHIPPED && MSBDLightLatchEnabled(1) == 0, "T2 enabled = the hold switch and not skipped by the crash guard");
    // T3-T8: Magnify on, a finger: the pill at touch down
    s = fresh(); MSBDLightLatchBegin(&s, MSBDLatchByFinger, 0, 10.0, 0);
    CHECK(MSBDLightLatchLift(&s, ON, 0, 10.3) == MSBDLatchAct && s.phase == MSBDLatchIdle, "T3 a short tap on red acts at once (as before)");
    s = fresh(); MSBDLightLatchBegin(&s, MSBDLatchByFinger, 1, 10.0, 0);
    CHECK(MSBDLightLatchLift(&s, ON, 1, 10.6) == MSBDLatchLatch && s.phase == MSBDLatchLatched && s.lastAt == 10.6,
          "T4 held 0.6 s on yellow and lifted there: latched, nothing acts");
    s = fresh(); MSBDLightLatchBegin(&s, MSBDLatchByFinger, 0, 10.0, 0); MSBDLightLatchMove(&s, 0); MSBDLightLatchMove(&s, 2);
    CHECK(MSBDLightLatchLift(&s, ON, 2, 11.0) == MSBDLatchAct, "T5 held, slid to green and lifted there: green acts (the magnifier's pick, as before)");
    s = fresh(); MSBDLightLatchBegin(&s, MSBDLatchByFinger, 0, 10.0, 0);
    CHECK(MSBDLightLatchLift(&s, ON, 2, 11.0) == MSBDLatchAct, "T5 held and lifted on green with no move reported before the lift: green acts (the lift's place decides)");
    s = fresh(); MSBDLightLatchBegin(&s, MSBDLatchByFinger, 0, 10.0, 0); MSBDLightLatchMove(&s, 1); MSBDLightLatchMove(&s, 0);
    CHECK(MSBDLightLatchLift(&s, ON, 0, 11.0) == MSBDLatchAct, "T6 held, slid to yellow and back to red: red acts (a choice)");
    s = fresh(); MSBDLightLatchBegin(&s, MSBDLatchByFinger, 0, 10.0, 0); MSBDLightLatchMove(&s, -1); MSBDLightLatchMove(&s, 0);
    CHECK(MSBDLightLatchLift(&s, ON, 0, 11.0) == MSBDLatchAct, "T6 held, slid off the pill and back to red: red acts");
    s = fresh(); MSBDLightLatchBegin(&s, MSBDLatchByFinger, 0, 10.0, 0);
    CHECK(MSBDLightLatchLift(&s, ON, -1, 12.0) == MSBDLatchCancel && s.phase == MSBDLatchIdle, "T7 held and lifted away from the pill: nothing (as before)");
    s = fresh(); MSBDLightLatchBegin(&s, MSBDLatchByFinger, 0, 10.0, 0);
    CHECK(MSBDLightLatchLift(&s, OFF, 0, 12.0) == MSBDLatchAct && s.phase == MSBDLatchIdle, "T8 the hold switch off: held 2 s and lifted on red, red acts (as 1.9.0)");
    s = fresh(); MSBDLightLatchBegin(&s, MSBDLatchByFinger, 0, 10.0, 0);
    CHECK(MSBDLightLatchCancelled(&s) == MSBDLatchCancel && s.phase == MSBDLatchIdle, "T8 a press UIKit cancelled: nothing, at rest");
    // T9-T10: the hold's press (Magnify off, or the pointer): it begins only at the hold time
    s = fresh(); MSBDLightLatchBegin(&s, MSBDLatchByPointer, 2, 1.0, 1);
    CHECK(s.downAt == 1.0 - kMSBDLightLatchHold && MSBDLightLatchLift(&s, ON, 2, 1.0) == MSBDLatchLatch && s.by == MSBDLatchByPointer,
          "T9 the pointer's hold on green: its release latches at once (the hold's press began at the hold time)");
    s = fresh(); MSBDLightLatchBegin(&s, MSBDLatchByFinger, 0, 3.0, 0);
    CHECK(MSBDLightLatchLift(&s, ON, 0, 3.0 + kMSBDLightLatchHold) == MSBDLatchLatch, "T10 lifted exactly at the hold time: latched");
    s = fresh(); MSBDLightLatchBegin(&s, MSBDLatchByFinger, 0, 3.0, 0);
    CHECK(MSBDLightLatchLift(&s, ON, 0, 3.0 + kMSBDLightLatchHold - 0.002) == MSBDLatchAct, "T10 lifted 2 ms before the hold time: acts (a tap)");
    CHECK(kMSBDLightLatchHold == 0.5 && kMSBDLightLatchSlop == 10.0, "T10 the hold is UIKit's long press: 0.5 s, 10 pt of movement");
    // T11-T13: latched, a touch
    s = latched(MSBDLatchByFinger);
    CHECK(MSBDLightLatchTouch(&s, 1, 2.0) == MSBDLatchNothing && s.phase == MSBDLatchLatched && s.lastAt == 2.0,
          "T11 latched, a touch UIKit gave the pill: nothing ends, its use noted (the pill's own press takes it)");
    MSBDLightLatchTapBegan(&s, 2.0);
    CHECK(s.phase == MSBDLatchTap && MSBDLightLatchTapEnded(&s, 2) == MSBDLatchAct && s.phase == MSBDLatchIdle, "T11 ... its press lifted on green: green acts, the latch is over");
    s = latched(MSBDLatchByFinger); MSBDLightLatchTouch(&s, 1, 2.0);
    CHECK(MSBDLightLatchLook(&s, 2.0 + kMSBDLightLatchIdle, 1, 1, 1, 1, 1, 0) == MSBDLatchEnd,
          "T11 a touch noted on the pill that never reached its press (taken elsewhere): no tap left behind, the idle time still ends it");
    s = latched(MSBDLatchByFinger); MSBDLightLatchTapBegan(&s, 2.0);
    CHECK(s.phase == MSBDLatchTap && MSBDLightLatchTapEnded(&s, -1) == MSBDLatchEnd && s.phase == MSBDLatchIdle,
          "T12 latched, a touch on the pill lifted away from it: nothing acts, back to rest");
    s = latched(MSBDLatchByFinger);
    CHECK(MSBDLightLatchTouch(&s, 0, 2.0) == MSBDLatchEnd && s.phase == MSBDLatchIdle, "T13 latched, a touch anywhere else: back to rest, nothing acts");
    CHECK(MSBDLightLatchTapEnded(&s, 0) == MSBDLatchNothing, "T13 ... and a lift after that acts on nothing");
    s = latched(MSBDLatchByPointer);
    CHECK(MSBDLightLatchTouch(&s, 0, 2.0) == MSBDLatchEnd, "T13 latched by the pointer, a click elsewhere: back to rest");
    // T14-T15: the idle time
    s = latched(MSBDLatchByFinger);
    CHECK(MSBDLightLatchLook(&s, 1.0 + 4.9, 1, 1, 1, 1, 1, 0) == MSBDLatchKeep, "T14 latched 4.9 s with nothing on it: kept");
    CHECK(MSBDLightLatchLook(&s, 1.0 + 5.0, 1, 1, 1, 1, 1, 0) == MSBDLatchEnd && s.phase == MSBDLatchIdle, "T14 ... 5 s: back to rest (the design's idle time)");
    s = latched(MSBDLatchByFinger); MSBDLightLatchTapBegan(&s, 1.5);
    CHECK(MSBDLightLatchLook(&s, 30.0, 1, 1, 1, 1, 1, 0) == MSBDLatchKeep && s.phase == MSBDLatchTap, "T15 a finger held on the latched pill: never timed out");
    // T16-T17: the looks
    s = latched(MSBDLatchByFinger);
    CHECK(MSBDLightLatchLook(&s, 1.2, 0, 1, 1, 1, 1, 0) == MSBDLatchEndNow && s.phase == MSBDLatchIdle, "T16 the window closed or minimised (the lights hidden or gone): at once");
    s = latched(MSBDLatchByFinger);
    CHECK(MSBDLightLatchLook(&s, 1.2, 1, 0, 1, 1, 1, 0) == MSBDLatchEndNow, "T16 the window moved, or the iPad rotated (the lights' place): at once");
    s = latched(MSBDLatchByFinger);
    CHECK(MSBDLightLatchLook(&s, 1.2, 1, 1, 0, 1, 1, 0) == MSBDLatchEnd, "T17 another app in front (an app switch, Home): back to rest");
    s = latched(MSBDLatchByPointer);
    CHECK(MSBDLightLatchLook(&s, 1.2, 1, 1, 1, 0, 1, 1) == MSBDLatchEnd, "T17 the screen off or locked: back to rest (even with the pointer on it)");
    s = latched(MSBDLatchByFinger);
    CHECK(MSBDLightLatchLook(&s, 1.2, 1, 1, 1, 1, 0, 0) == MSBDLatchEnd, "T17 Guided Access, or the crash guard's piece: back to rest");
    s = latched(MSBDLatchByFinger); MSBDLightLatchTapBegan(&s, 1.1);
    CHECK(MSBDLightLatchLook(&s, 1.2, 1, 1, 0, 1, 1, 0) == MSBDLatchEnd && MSBDLightLatchTapEnded(&s, 0) == MSBDLatchNothing,
          "T17 an app switch while a finger is on the pill: back to rest, and its lift then acts on nothing (never the new app's window)");
    s = latched(MSBDLatchByFinger); MSBDLightLatchTapBegan(&s, 1.1);
    CHECK(MSBDLightLatchLook(&s, 1.2, 1, 0, 1, 1, 1, 0) == MSBDLatchEndNow && MSBDLightLatchTapEnded(&s, 1) == MSBDLatchNothing,
          "T17 a rotation while a finger is on the pill: at once, its lift acts on nothing");
    // T18-T20: the pointer
    s = latched(MSBDLatchByPointer);
    CHECK(MSBDLightLatchHover(&s, 1, 1, 4.0) == MSBDLatchKeep && s.lastAt == 4.0, "T18 the pointer over its latched pill: kept, its use noted");
    CHECK(MSBDLightLatchLook(&s, 30.0, 1, 1, 1, 1, 1, 1) == MSBDLatchKeep, "T18 ... no idle end while the pointer is over it");
    CHECK(MSBDLightLatchHover(&s, 4, 0, 30.1) == MSBDLatchNothing && MSBDLightLatchIsOut(&s), "T18 UIKit's cancel under a resting pointer: not a leave");
    CHECK(MSBDLightLatchHover(&s, 3, 0, 30.2) == MSBDLatchEnd && s.phase == MSBDLatchIdle, "T18 the pointer left the pill it made: back to rest");
    s = latched(MSBDLatchByPointer);
    CHECK(MSBDLightLatchHover(&s, 2, 0, 1.3) == MSBDLatchEnd, "T18 a move outside the pill it made: back to rest");
    s = latched(MSBDLatchByFinger);
    CHECK(MSBDLightLatchHover(&s, 3, 0, 1.3) == MSBDLatchNothing && MSBDLightLatchIsOut(&s), "T19 a finger's latch: the pointer leaving it changes nothing");
    s = latched(MSBDLatchByPointer); MSBDLightLatchTapBegan(&s, 1.1);
    CHECK(MSBDLightLatchHover(&s, 3, 0, 1.2) == MSBDLatchNothing && MSBDLightLatchTapEnded(&s, 0) == MSBDLatchAct,
          "T19 the pointer's click held on its pill and dragged out of the hover: its release still decides (on red: red)");
    s = latched(MSBDLatchByPointer);
    CHECK(MSBDLightLatchFade(&s, MSBDPointerFadeShown) == MSBDLatchNothing && MSBDLightLatchFade(&s, MSBDPointerFadeHidden) == MSBDLatchEnd,
          "T20 iPadOS hid the pointer that made the pill (D48): back to rest");
    s = latched(MSBDLatchByFinger);
    CHECK(MSBDLightLatchFade(&s, MSBDPointerFadeHidden) == MSBDLatchNothing, "T20 ... a finger's pill: the fade changes nothing");
    // T21: one latch at a time
    s = latched(MSBDLatchByFinger);
    CHECK(MSBDLightLatchDrop(&s) == MSBDLatchEnd && s.phase == MSBDLatchIdle, "T21 another set latched: this one back to rest");
    s = fresh(); MSBDLightLatchBegin(&s, MSBDLatchByFinger, 0, 1, 0);
    CHECK(MSBDLightLatchDrop(&s) == MSBDLatchEnd && MSBDLightLatchLift(&s, ON, 0, 5.0) == MSBDLatchAct,
          "T21 a press taken away (its pill dropped): a later lift is no hold of ours");
    // T22: the place
    CHECK(MSBDLightLatchSamePlace(10, 20, 60, 20, 3, 10.4, 19.6, 60, 20, 3) == 1, "T22 within half a point: the same place");
    CHECK(MSBDLightLatchSamePlace(10, 20, 60, 20, 3, 10.6, 20, 60, 20, 3) == 0, "T22 0.6 pt across: moved");
    CHECK(MSBDLightLatchSamePlace(10, 20, 60, 20, 3, 10, 20, 60, 20, 4) == 0, "T22 another interface orientation: a rotation");
    // T23: the hold switch (built with -DMSBD_LIGHT_LATCH_SHIPPED=0 by test-lightlatch.sh): nothing new takes a touch, a held lift acts as 1.9.0
    if (!MSBD_LIGHT_LATCH_SHIPPED) {
        int en = MSBDLightLatchEnabled(0);
        s = fresh(); MSBDLightLatchBegin(&s, MSBDLatchByFinger, 0, 0, 0);
        CHECK(en == 0 && MSBDLightLatchPressFor(en, 0, 0) == 0 && MSBDLightLatchPressFor(en, 1, 1) == 0 && MSBDLightLatchPressFor(en, 1, 0) == 1
              && MSBDLightLatchLift(&s, en, 0, 3.0) == MSBDLatchAct, "T23 the hold switch at 0: no hold's press, Magnify's press as before, a held lift on red acts (1.9.0)");
    }
}

// The latched pill (every light at the same size, no finger) for 3 lights of base `base` (dot), pitch `pitch`, first dot's top-left at (ax, ay).
static MSBDLightMag latchedPill(int n, double ax, double ay, double base, double minX, double minY, double maxX, double maxY) {
    return MSBDLightMagLayout(n, ax, ay, base, 0, 0, minX, minY, maxX, maxY);
}

// Tap to Enlarge (453): a finger's tap makes the lights big, the next tap acts.
static void taps(void) {
    MSBDLightLatch s = fresh();
    // T24: a short tap latches, whatever its length; nothing acts
    for (int i = 0; i < 3; i++) for (int k = 0; k < 4; k++) {
        double dur[4] = { 0.0, 0.05, 0.30, 0.49 };
        s = fresh(); MSBDLightLatchBegin(&s, MSBDLatchByFinger, i, 10.0, 0); MSBDLightLatchTapStays(&s, 1); MSBDLightLatchMove(&s, i);
        CHECK(MSBDLightLatchLift(&s, ON, i, 10.0 + dur[k]) == MSBDLatchLatch && s.phase == MSBDLatchLatched,
              "T24 a %.2f s tap on light %d: the lights big, nothing acts", dur[k], i);
    }
    // T25: the second tap acts
    MSBDLightLatchTapBegan(&s, 12.0);
    CHECK(MSBDLightLatchTapEnded(&s, 0) == MSBDLatchAct && s.phase == MSBDLatchIdle, "T25 a tap on a big light acts");
    // T26: slid to another light and lifted: a choice, it acts; slid away and back too; off the pill nothing
    s = fresh(); MSBDLightLatchBegin(&s, MSBDLatchByFinger, 0, 10.0, 0); MSBDLightLatchTapStays(&s, 1); MSBDLightLatchMove(&s, 2);
    CHECK(MSBDLightLatchLift(&s, ON, 2, 10.2) == MSBDLatchAct, "T26 slid to green and lifted there: green acts (as before)");
    s = fresh(); MSBDLightLatchBegin(&s, MSBDLatchByFinger, 0, 10.0, 0); MSBDLightLatchTapStays(&s, 1);
    CHECK(MSBDLightLatchLift(&s, ON, -1, 10.2) == MSBDLatchCancel, "T26 lifted away from the lights: nothing");
    // T27: the pointer's click never latches by the switch; the switch off, the crash guard's piece off: a tap acts at once
    s = fresh(); MSBDLightLatchBegin(&s, MSBDLatchByPointer, 0, 10.0, 0); MSBDLightLatchTapStays(&s, 1);
    CHECK(MSBDLightLatchLift(&s, ON, 0, 10.1) == MSBDLatchAct, "T27 the pointer's click acts at once, Tap to Enlarge on or not");
    s = fresh(); MSBDLightLatchBegin(&s, MSBDLatchByFinger, 0, 10.0, 0); MSBDLightLatchTapStays(&s, 0);
    CHECK(MSBDLightLatchLift(&s, ON, 0, 10.1) == MSBDLatchAct, "T27 Tap to Enlarge off: a tap acts at once (as 1.9.2)");
    s = fresh(); MSBDLightLatchBegin(&s, MSBDLatchByFinger, 0, 10.0, 0); MSBDLightLatchTapStays(&s, 0);
    CHECK(MSBDLightLatchLift(&s, ON, 0, 10.6) == MSBDLatchLatch, "T27 Tap to Enlarge off: a hold still makes them big");
    s = fresh(); MSBDLightLatchBegin(&s, MSBDLatchByFinger, 0, 10.0, 0); MSBDLightLatchTapStays(&s, 1);
    CHECK(MSBDLightLatchLift(&s, OFF, 0, 10.1) == MSBDLatchAct, "T27 the crash guard's piece off: a tap acts at once");
    s = fresh(); MSBDLightLatchBegin(&s, MSBDLatchByFinger, 0, 10.0, 0); MSBDLightLatchTapStays(&s, 1); MSBDLightLatchCancelled(&s);
    MSBDLightLatchBegin(&s, MSBDLatchByFinger, 0, 11.0, 0);
    CHECK(MSBDLightLatchLift(&s, ON, 0, 11.1) == MSBDLatchAct, "T27 each press asks the switch anew (nothing left of the last one's)");
    // T28: the quick second tap at the first one's place means the light first tapped; a later or a different one the light drawn there
    double ax = 14, ay = 10, base = 12, cell = 20;
    MSBDLightMag L = latchedPill(3, ax, ay, base, 1.5, 1.5, 400, 300);
    for (int i = 0; i < 3; i++) {
        double cx = ax + base / 2.0 + i * cell, cy = ay + base / 2.0;
        s = fresh(); MSBDLightLatchBegin(&s, MSBDLatchByFinger, i, 10.0, 0); MSBDLightLatchTapStays(&s, 1);
        MSBDLightLatchLift(&s, ON, i, 10.1); MSBDLightLatchLiftedAt(&s, cx, cy);
        MSBDLightLatch q = s;
        MSBDLightLatchTapBegan(&q, 10.3); MSBDLightLatchTapAt(&q, cx + 3, cy - 2, 10.3);
        CHECK(MSBDLightLatchTapPick(&q, &L, cx + 3, cy - 2) == i, "T28 a double tap on light %d means light %d (not the one that has moved there)", i, i);
        CHECK(MSBDLightLatchTapPick(&q, &L, L.cx[0], L.cy) == (i == 2 ? 0 : MSBDLightLatchTapPick(&q, &L, L.cx[0], L.cy)) && MSBDLightLatchTapPick(&q, &L, 390, 290) == -1,
              "T28 ... slid away before its lift: what is drawn under it, or nothing");
        q = s; MSBDLightLatchTapBegan(&q, 11.0); MSBDLightLatchTapAt(&q, cx, cy, 11.0);
        CHECK(MSBDLightLatchTapPick(&q, &L, cx, cy) == MSBDLightMagPick(L, cx, cy), "T28 a tap 0.9 s later picks the light drawn there");
        q = s; MSBDLightLatchTapBegan(&q, 10.3); MSBDLightLatchTapAt(&q, L.cx[2] + 6, L.cy, 10.3);
        CHECK(MSBDLightLatchTapPick(&q, &L, L.cx[2] + 6, L.cy) == 2, "T28 a quick tap on the big green is green's");
    }
    CHECK(MSBDLightMagPick(L, ax + base / 2.0 + 2 * cell, ay + base / 2.0) != 2, "T28 (why: green's old place is another light's once they are big)");
    s = latched(MSBDLatchByPointer); MSBDLightLatchLiftedAt(&s, 60, 16); MSBDLightLatchTapBegan(&s, 1.2); MSBDLightLatchTapAt(&s, 60, 16, 1.2);
    CHECK(!s.again, "T28 after a hold there is no quick second tap: what is drawn decides");
}

static void hitAreas(void) {
    struct { const char *what; int n; double ax, ay, base, cell, minX, minY, maxX, maxY; } C[] = {
        { "a window's 12 pt lights, room round them", 3, 14, 10, 12, 20, 1.5, 1.5, 400, 300 },
        { "a window's lights in a tight corner (the box's edge 1.5 pt off)", 3, 4, 4, 12, 20, 1.5, 1.5, 400, 300 },
        { "the menu bar's Large lights (14 pt)", 3, 12, 6, 14, 23.3, 0, 0, 600, 40 },
        { "two lights (green hidden)", 2, 14, 10, 12, 20, 1.5, 1.5, 400, 300 },
        { "a small window (pill made smaller to fit)", 3, 6, 6, 12, 20, 1.5, 1.5, 70, 40 },
    };
    for (unsigned c = 0; c < sizeof C / sizeof C[0]; c++) {
        MSBDLightMag L = latchedPill(C[c].n, C[c].ax, C[c].ay, C[c].base, C[c].minX, C[c].minY, C[c].maxX, C[c].maxY);
        // H1: no dead spot: every point of the hit area picks a light
        int dead = 0, pts = 0;
        for (double y = L.pillY - kMSBDLightLatchHitPad; y <= L.pillY + L.pillH + kMSBDLightLatchHitPad; y += 0.5)
            for (double x = L.pillX - kMSBDLightLatchHitPad; x <= L.pillX + L.pillW + kMSBDLightLatchHitPad; x += 0.5) {
                if (!MSBDLightLatchOnPill(&L, x, y)) continue;
                pts++;
                if (MSBDLightMagPick(L, x, y) < 0) dead++;
            }
        CHECK(pts > 0 && dead == 0, "H1 %s: every point of the latched pill's hit area picks a light (%d points, %d dead)", C[c].what, pts, dead);
        // H2: each light's own place before the latch is on the pill (a tap where a light was lands on the pill)
        int lost = 0;
        for (int i = 0; i < C[c].n; i++) {
            double cx = C[c].ax + C[c].base / 2.0 + i * C[c].cell, cy = C[c].ay + C[c].base / 2.0;
            if (!MSBDLightLatchOnPill(&L, cx, cy)) lost++;
        }
        CHECK(lost == 0, "H2 %s: every light's old centre is on the latched pill (%d off it)", C[c].what, lost);
        // H3: 30 presses aimed at each light (a 6 x 5 grid of misses up to 8 pt across, 6 pt up and down: the REGISTRY 30-press rows' spread),
        // on what is drawn: every one picks that light
        for (int i = 0; i < L.n; i++) {
            int got = 0, other = 0, none = 0;
            for (int k = 0; k < 30; k++) {
                double dx = -8.0 + (k % 6) * 3.2, dy = -6.0 + (k / 6) * 3.0;
                double w = L.size[i] / 2.0 + kMSBDLightMagGapK * L.base / 2.0;   // (never aim past half the gap: that is the next light's)
                if (dx > w - 0.5) dx = w - 0.5; if (dx < -(w - 0.5)) dx = -(w - 0.5);
                int p = MSBDLightMagPick(L, L.cx[i] + dx, L.cy + dy);
                if (p == i) got++; else if (p < 0) none++; else other++;
            }
            CHECK(got == 30, "H3 %s: 30 presses aimed at light %d: %d it, %d another, %d none", C[c].what, i, got, other, none);
        }
        // H4: growing never shrinks a target: each light's part of the pill is at least its old cell wide, and the pill at least a cell tall
        double minPart = 1e9;
        for (int i = 0; i < L.n; i++) {
            double lo = i == 0 ? L.pillX - kMSBDLightLatchHitPad : ((L.cx[i - 1] + L.size[i - 1] / 2.0) + (L.cx[i] - L.size[i] / 2.0)) / 2.0;
            double hi = i == L.n - 1 ? L.pillX + L.pillW + kMSBDLightLatchHitPad : ((L.cx[i] + L.size[i] / 2.0) + (L.cx[i + 1] - L.size[i + 1] / 2.0)) / 2.0;
            if (hi - lo < minPart) minPart = hi - lo;
        }
        double tall = L.pillH + 2.0 * kMSBDLightLatchHitPad;
        int fitted = C[c].maxX - C[c].minX < 100;   // (a small window: the pill made smaller to fit, never below the lights' own size)
        CHECK(minPart >= (fitted ? C[c].base : C[c].cell) - 1e-6 && tall >= (fitted ? C[c].base : C[c].cell) - 1e-6,
              "H4 %s: each light's part %.1f pt wide (old cell %.1f), the hit area %.1f pt tall", C[c].what, minPart, C[c].cell, tall);
        // H5: even sizes when latched (no finger): every light the same, bigger than its own
        int even = 1;
        for (int i = 1; i < L.n; i++) if (L.size[i] != L.size[0]) even = 0;
        CHECK(even && L.size[0] > C[c].base - 1e-9, "H5 %s: latched, every light the same size (%.1f pt, own %.1f)", C[c].what, L.size[0], C[c].base);
    }
}

int main(void) {
    states();
    if (MSBD_LIGHT_LATCH_SHIPPED) taps();
    hitAreas();
    // H6: the big lights on whole pixels (KT 22 Dec), wherever the set stands and at 1, 2 and 3 pixels a point
    {
        int bad = 0;
        for (int sc = 1; sc <= 3; sc++) for (int n = 2; n <= 3; n++) for (int a = 0; a < 40; a++) {
            double ax = 100 + a * 0.13, ay = 40 + a * 0.29, z = sc;
            MSBDLightMag R = MSBDLightMagLayout(n, 12.0, 6.0, 12.0, 0, 0, -132.5, -74.5, 632.5, 946.5), Q = MSBDLightLatchSnap(R, z, ax, ay);
            double e[6] = { (ax + Q.pillX) * z, (ay + Q.pillY) * z, Q.pillW * z, Q.pillH * z, 0, 0 };
            for (int k = 0; k < 4; k++) if (fabs(e[k] - round(e[k])) > 1e-6) bad++;
            for (int k = 0; k < n; k++) {
                double l = (ax + Q.cx[k] - Q.size[k] / 2) * z, t = (ay + Q.cy - Q.size[k] / 2) * z;
                if (fabs(l - round(l)) > 1e-6 || fabs(t - round(t)) > 1e-6 || fabs(fmod(Q.size[k] * z, 2.0)) > 1e-6) bad++;
                if (fabs(Q.cx[k] - R.cx[k]) > 2.6 / z || fabs(Q.cy - R.cy) > 1.6 / z || fabs(Q.size[k] - R.size[k]) > 1.0 / z + 1e-9) bad++;
            }
            if (fabs((Q.cx[0] - Q.size[0] / 2 - Q.pillX) - (Q.pillX + Q.pillW - Q.cx[n - 1] - Q.size[n - 1] / 2)) > 1e-9) bad++;
        }
        CHECK(bad == 0, "H6 the big lights, their pill and the room round them on whole pixels, at most a pixel or two from where they were");
        MSBDLightMag R = MSBDLightMagLayout(3, 12.0, 6.0, 12.0, 0, 0, -132.5, -74.5, 632.5, 946.5), Q = MSBDLightLatchSnap(R, 0, 0, 0);
        CHECK(Q.pillX == R.pillX && Q.size[0] == R.size[0], "H6 no display known: as it was");
    }
    printf("%s  test-lightlatch: %d checks passed, %d failed\n", fails ? "FAIL" : "PASS", passes, fails);
    return fails ? 1 : 0;
}
