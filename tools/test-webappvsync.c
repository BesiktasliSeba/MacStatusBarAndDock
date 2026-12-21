// test-webappvsync.c -- Mac unit test for common/WebAppVsyncRule.h (Web Apps Phase 0, 358a).
#include <math.h>
#include <stdio.h>
#include "../common/WebAppVsyncRule.h"

static int gFails = 0;
static void check(int ok, const char *what) {
    if (!ok) {
        gFails++;
        printf("FAIL  %s\n", what);
    } else {
        printf("PASS  %s\n", what);
    }
}

int main(void) {
    check(MSBDWAVsyncIsWebAppBundleID("local.webapp.0123456789abcdef") == 1, "exact 16-hex web app bundle id matches");
    check(MSBDWAVsyncIsWebAppBundleID("local.webapp.deadbeefcafef00d") == 1, "lowercase hex a-f matches");
    check(MSBDWAVsyncIsWebAppBundleID("local.webapp.0123456789abcdef.Helper") == 0, "Helper app extension bundle id is excluded");
    check(MSBDWAVsyncIsWebAppBundleID("local.webapp.0123456789ABCDEF") == 0, "uppercase hex is excluded");
    check(MSBDWAVsyncIsWebAppBundleID("local.webapp.0123456789abcde") == 0, "15-char hex is excluded");
    check(MSBDWAVsyncIsWebAppBundleID("local.webapp.0123456789abcdef0") == 0, "17-char hex is excluded");
    check(MSBDWAVsyncIsWebAppBundleID("com.apple.springboard") == 0 && MSBDWAVsyncIsWebAppBundleID("com.minh-ton.Reynard") == 0 && MSBDWAVsyncIsWebAppBundleID(NULL) == 0,
          "SpringBoard, Reynard and NULL are excluded");

    check(MSBDWAVsyncParsePacedHz(NULL) == 0 && MSBDWAVsyncParsePacedHz("") == 0 && MSBDWAVsyncParsePacedHz("0") == 0,
          "unset or '0' env restores full native refresh rate (0)");
    check(MSBDWAVsyncParsePacedHz("15") == 15 && MSBDWAVsyncParsePacedHz("10") == 10 && MSBDWAVsyncParsePacedHz("30") == 30,
          "valid streaming paced rates 10..30 Hz parse cleanly");
    check(MSBDWAVsyncParsePacedHz("9") == 0 && MSBDWAVsyncParsePacedHz("31") == 0 && MSBDWAVsyncParsePacedHz("60") == 0
          && MSBDWAVsyncParsePacedHz("-15") == 0 && MSBDWAVsyncParsePacedHz("15x") == 0 && MSBDWAVsyncParsePacedHz("1500") == 0,
          "out-of-range or malformed values fall back safely to full native rate (0)");

    float lo = 0, hi = 0, pref = 0;
    MSBDWAVsyncFrameRateRange(15, 120, &lo, &hi, &pref);
    check(fabsf(lo - 10.0f) < 0.01f && fabsf(hi - 20.0f) < 0.01f && fabsf(pref - 15.0f) < 0.01f,
          "15 Hz streaming range on 120 Hz screen -> (10, 20, 15)");
    MSBDWAVsyncFrameRateRange(0, 120, &lo, &hi, &pref);
    check(fabsf(lo - 60.0f) < 0.01f && fabsf(hi - 120.0f) < 0.01f && fabsf(pref - 120.0f) < 0.01f,
          "unpaced range on 120 Hz screen -> full native (60, 120, 120)");
    MSBDWAVsyncFrameRateRange(0, 60, &lo, &hi, &pref);
    check(fabsf(lo - 60.0f) < 0.01f && fabsf(hi - 60.0f) < 0.01f && fabsf(pref - 60.0f) < 0.01f,
          "unpaced range on 60 Hz screen -> full native (60, 60, 60)");
    MSBDWAVsyncFrameRateRange(0, 0, &lo, &hi, &pref);
    check(fabsf(lo - 60.0f) < 0.01f && fabsf(hi - 60.0f) < 0.01f && fabsf(pref - 60.0f) < 0.01f,
          "unknown native max FPS clamps safely to 60 Hz floor");

    return gFails ? 1 : 0;
}
