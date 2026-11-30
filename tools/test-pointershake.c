// test-pointershake.c -- pure-C trajectory tests for common/PointerShake.h (1.8.9.2).
// Verifies T1 canonical rapid shake, T2 fast swipe + single overshoot rejection, T3 fast circular motion rejection across radii,
// T4 micro-jitter rejection, T5 slow wave rejection, T6 sustain / hold / idle poll / 1.0 s lease expiry, and preference / word packing.
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include "../common/PointerShake.h"

#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif

static int gFails = 0, gChecks = 0;
#define CHECK(cond, msg) do { \
    gChecks++; \
    if (!(cond)) { gFails++; printf("FAIL: %s (line %d)\n", (msg), __LINE__); } \
} while (0)

// T1: Canonical 120 Hz rapid shake oscillating x = 400 <-> 465 (65 pt per 60 ms stroke = 1083 pt/s).
static void test_T1_canonical_shake(void) {
    MSBDPtrShake s;
    MSBDPtrShakeReset(&s);
    int startedAtSample = -1;
    double startedAtT = -1.0;
    int dtSteps = 200; // 200 samples @ 120 Hz = 1.66 s, enough for > 4 strokes (each stroke = 60 ms = 7.2 samples)
    for (int i = 0; i <= 45; i++) {
        double t = (double)i / 120.0; // 0 .. 0.375 s
        double cycle = fmod(t, 0.12); // 0.06 s out, 0.06 s back
        double frac = cycle <= 0.06 ? (cycle / 0.06) : (1.0 - (cycle - 0.06) / 0.06);
        double x = 400.0 + 65.0 * frac;
        double y = 300.0 + 3.0 * sin(t * 25.0); // slight natural vertical hand wobble
        MSBDPtrShakeAction a = MSBDPtrShakeStep(&s, x, y, t);
        if (t < 0.235) {
            CHECK(s.shaking == 0 && a == MSBD_SHAKE_NONE, "T1: strokes 1-3 (before 4th reversal) do not trigger shake");
        }
        if (a == MSBD_SHAKE_START && startedAtSample < 0) {
            startedAtSample = i;
            startedAtT = t;
        }
    }
    (void)dtSteps;
    CHECK(startedAtSample > 0, "T1: canonical rapid shake triggers MSBD_SHAKE_START");
    CHECK(startedAtT >= 0.235 && startedAtT <= 0.28, "T1: triggers right on 4th reversal (~0.24-0.26 s)");
    CHECK(s.shaking == 1, "T1: remains in shaking state during active wiggle");

    // Also verify high-polling 500 Hz mouse (sub-5 pt raw steps that must accumulate cleanly across deadband).
    MSBDPtrShakeReset(&s);
    int mouseStarted = 0;
    for (int i = 0; i <= 180; i++) {
        double t = (double)i / 500.0; // 2 ms steps -> ~2.1 pt per sample!
        double cycle = fmod(t, 0.12);
        double frac = cycle <= 0.06 ? (cycle / 0.06) : (1.0 - (cycle - 0.06) / 0.06);
        double x = 500.0 + 65.0 * frac;
        if (MSBDPtrShakeStep(&s, x, 400.0, t) == MSBD_SHAKE_START) mouseStarted = 1;
    }
    CHECK(mouseStarted == 1 && s.shaking == 1, "T1b: 500 Hz high-polling mouse (~2 pt raw steps) accumulates and triggers cleanly");
}

// T2: Fast cross-screen straight swipe + 1 overshoot correction rejected.
static void test_T2_swipe_and_overshoot_rejected(void) {
    MSBDPtrShake s;
    MSBDPtrShakeReset(&s);
    int anyTrigger = 0;
    double t = 0.0;
    // Fast swipe (50, 500) -> (1200, 300) over 0.46 s (~2530 pt/s)
    for (int i = 0; i <= 55; i++) {
        t = (double)i / 120.0;
        double u = (double)i / 55.0;
        double x = 50.0 + (1200.0 - 50.0) * u;
        double y = 500.0 + (300.0 - 500.0) * u;
        if (MSBDPtrShakeStep(&s, x, y, t) != MSBD_SHAKE_NONE) anyTrigger = 1;
    }
    // Single 25 pt overshoot back to (1175, 305) over 50 ms, plus tiny 2nd settle of 20 pt
    double tBase = t;
    for (int i = 1; i <= 6; i++) {
        t = tBase + (double)i / 120.0;
        double u = (double)i / 6.0;
        double x = 1200.0 - 25.0 * u;
        double y = 300.0 + 5.0 * u;
        if (MSBDPtrShakeStep(&s, x, y, t) != MSBD_SHAKE_NONE) anyTrigger = 1;
    }
    tBase = t;
    for (int i = 1; i <= 6; i++) {
        t = tBase + (double)i / 120.0;
        double u = (double)i / 6.0;
        double x = 1175.0 + 20.0 * u;
        double y = 305.0 - 3.0 * u;
        if (MSBDPtrShakeStep(&s, x, y, t) != MSBD_SHAKE_NONE) anyTrigger = 1;
    }
    CHECK(anyTrigger == 0 && s.shaking == 0, "T2: fast cross-screen swipe + overshoot correction (<= 2 reversals) never triggers");
}

// T3: Fast circular motion rejected across small, medium, and large radii.
static void test_T3_circular_motion_rejected(void) {
    const double radii[] = { 10.0, 15.0, 25.0, 60.0, 140.0 };
    for (size_t rIdx = 0; rIdx < sizeof(radii) / sizeof(radii[0]); rIdx++) {
        double R = radii[rIdx];
        MSBDPtrShake s;
        MSBDPtrShakeReset(&s);
        int anyTrigger = 0, maxRev = 0;
        // 3 revolutions per second for 1.5 seconds at 120 Hz
        for (int i = 0; i <= 180; i++) {
            double t = (double)i / 120.0;
            double theta = 2.0 * M_PI * 3.0 * t;
            double x = 500.0 + R * cos(theta);
            double y = 400.0 + R * sin(theta);
            if (MSBDPtrShakeStep(&s, x, y, t) != MSBD_SHAKE_NONE) anyTrigger = 1;
            if (s.revCount > maxRev) maxRev = s.revCount;
        }
        CHECK(anyTrigger == 0 && s.shaking == 0 && maxRev == 0, "T3: fast 3 rev/s circular motion rejected with 0 reversals");
    }
}

// T4: Rapid micro-jitter / sensor noise (< 18 pt stroke) rejected.
static void test_T4_micro_jitter_rejected(void) {
    // Case A: +-3 pt (6 pt peak-to-peak, crosses 5 pt deadband but below 18 pt minimum stroke)
    MSBDPtrShake s;
    MSBDPtrShakeReset(&s);
    int anyTrigger = 0;
    for (int i = 0; i <= 120; i++) {
        double t = (double)i / 120.0;
        double x = 400.0 + ((i % 2 == 0) ? 3.0 : -3.0);
        if (MSBDPtrShakeStep(&s, x, 300.0, t) != MSBD_SHAKE_NONE) anyTrigger = 1;
    }
    CHECK(anyTrigger == 0 && s.shaking == 0 && s.revCount == 0, "T4a: +-3 pt rapid jitter rejected");

    // Case B: 12 pt back-and-forth tremor (< 18 pt stroke threshold)
    MSBDPtrShakeReset(&s);
    for (int i = 0; i <= 120; i++) {
        double t = (double)i / 120.0;
        double cycle = fmod(t, 0.08);
        double frac = cycle <= 0.04 ? (cycle / 0.04) : (1.0 - (cycle - 0.04) / 0.04);
        double x = 400.0 + 12.0 * frac;
        if (MSBDPtrShakeStep(&s, x, 300.0, t) != MSBD_SHAKE_NONE) anyTrigger = 1;
    }
    CHECK(anyTrigger == 0 && s.shaking == 0 && s.revCount == 0, "T4b: 12 pt back-and-forth tremor (< 18 pt stroke) rejected");
}

// T5: Slow wide waves (< 380 pt/s) and spaced-out reversals (> 0.55 s window) rejected.
static void test_T5_slow_wave_rejected(void) {
    MSBDPtrShake s;
    MSBDPtrShakeReset(&s);
    int anyTrigger = 0;
    // 100 pt back-and-forth taking 0.45 s per stroke = 222 pt/s (< 380 pt/s)
    for (int i = 0; i <= 360; i++) {
        double t = (double)i / 120.0;
        double cycle = fmod(t, 0.90);
        double frac = cycle <= 0.45 ? (cycle / 0.45) : (1.0 - (cycle - 0.45) / 0.45);
        double x = 300.0 + 100.0 * frac;
        if (MSBDPtrShakeStep(&s, x, 300.0, t) != MSBD_SHAKE_NONE) anyTrigger = 1;
    }
    CHECK(anyTrigger == 0 && s.shaking == 0, "T5a: slow 222 pt/s wide wave never triggers");

    // T5b: 20 pt strokes taking 0.11 s each (4 reversals in 0.44 s <= 0.55 s window, >= 18 pt length, but 182 pt/s < 380 pt/s speed floor!)
    MSBDPtrShakeReset(&s);
    for (int i = 0; i <= 80; i++) {
        double t = (double)i / 120.0;
        double cycle = fmod(t, 0.22);
        double frac = cycle <= 0.11 ? (cycle / 0.11) : (1.0 - (cycle - 0.11) / 0.11);
        double x = 300.0 + 21.0 * frac;
        if (MSBDPtrShakeStep(&s, x, 300.0, t) != MSBD_SHAKE_NONE) anyTrigger = 1;
    }
    CHECK(anyTrigger == 0 && s.shaking == 0, "T5b: slow 190 pt/s short strokes inside 0.55 s window rejected by speed floor");
}

// T6: Sustain, lease renewal, hold after stopping, idle poll, cancel, and 1.0 s pointeruid lease expiry.
static void test_T6_sustain_hold_and_lease(void) {
    MSBDPtrShake s;
    MSBDPtrShakeReset(&s);
    int startCount = 0, renewCount = 0, stopCount = 0;
    uint32_t gen = 0;
    uint64_t lastWord = 0;
    double lastWordAt = 0.0;

    // Shake continuously for 1.20 s
    for (int i = 0; i <= 144; i++) {
        double t = (double)i / 120.0;
        double cycle = fmod(t, 0.12);
        double frac = cycle <= 0.06 ? (cycle / 0.06) : (1.0 - (cycle - 0.06) / 0.06);
        double x = 400.0 + 65.0 * frac;
        MSBDPtrShakeAction a = MSBDPtrShakeStep(&s, x, 300.0, t);
        if (a == MSBD_SHAKE_START) {
            startCount++;
            lastWord = MSBDPtrShakePack(1, 1, ++gen);
            lastWordAt = t;
        } else if (a == MSBD_SHAKE_RENEW) {
            renewCount++;
            lastWord = MSBDPtrShakePack(1, 1, ++gen);
            lastWordAt = t;
        } else if (a == MSBD_SHAKE_STOP) {
            stopCount++;
        }
    }
    CHECK(startCount == 1 && stopCount == 0 && s.shaking == 1, "T6a: stays continuously active through 1.20 s of shaking");
    CHECK(renewCount >= 4, "T6b: renews pointeruid lease periodically (~0.18 s) while shaking continues");
    CHECK(MSBDPtrShakeActive(lastWord) == 1 && MSBDPtrShakeDisplay(lastWord) == 1 && MSBDPtrShakeGen(lastWord) == gen, "T6c: packed Darwin word preserves active, display, and generation");

    // Hand stops completely at t = 1.20 s: still active at t = 1.50 s (within 0.40 s hold), clears by t = 1.62 s.
    CHECK(MSBDPtrShakePoll(&s, 1.50) == MSBD_SHAKE_NONE && s.shaking == 1, "T6d: holds enlarged state at +0.30 s after hand stops");
    CHECK(MSBDPtrShakePoll(&s, 1.62) == MSBD_SHAKE_STOP && s.shaking == 0, "T6e: MSBDPtrShakePoll emits STOP once +0.40 s hold expires");

    // Simulate SpringBoard death mid-shake: no STOP word sent, pointeruid's 1.0 s lease expires automatically.
    CHECK(MSBDPtrShakeLeaseFresh(lastWord, lastWordAt, lastWordAt + 0.50) == 1, "T6f: pointeruid lease fresh at +0.50 s");
    CHECK(MSBDPtrShakeLeaseFresh(lastWord, lastWordAt, lastWordAt + 0.99) == 1, "T6g: pointeruid lease fresh at +0.99 s");
    CHECK(MSBDPtrShakeLeaseFresh(lastWord, lastWordAt, lastWordAt + 1.01) == 0, "T6h: pointeruid lease expires at +1.01 s if SpringBoard stops renewing");
    CHECK(MSBDPtrShakeLeaseFresh(0ULL, lastWordAt, lastWordAt + 0.10) == 0, "T6i: zero word is never active");

    // Default ON preference check
    CHECK(MSBDPtrShakeOn(-1) == 1 && MSBDPtrShakeOn(1) == 1 && MSBDPtrShakeOn(0) == 0, "T6j: preference defaults to ON when unset and honours explicit 0/1");
}

int main(void) {
    test_T1_canonical_shake();
    test_T2_swipe_and_overshoot_rejected();
    test_T3_circular_motion_rejected();
    test_T4_micro_jitter_rejected();
    test_T5_slow_wave_rejected();
    test_T6_sustain_hold_and_lease();
    if (gFails == 0) {
        printf("PASS: test-pointershake (%d checks)\n", gChecks);
        return 0;
    }
    printf("FAIL: test-pointershake (%d/%d failed)\n", gFails, gChecks);
    return 1;
}
