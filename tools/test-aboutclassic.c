// test-aboutclassic.c -- Pure-C logic tests for Classic About This iPad (1.8.9.2).
// Covers T1 (geometry & bounds fit + traffic-light non-overlap), T2 (spec row expansion & button clearance),
// T3 (storage fraction safety), T4 (OS version/build parser), and T5 (Light/Dark WCAG contrast).
#include <math.h>
#include <stdio.h>
#include <string.h>
#include "../common/AboutClassicRule.h"

static int gFails = 0, gChecks = 0;
#define CHECK(cond, msg) do { \
    gChecks++; \
    if (!(cond)) { gFails++; printf("FAIL: %s (line %d)\n", (msg), __LINE__); } \
} while (0)

int main(void) {
    const MSBDClassicAboutMetrics *m = &kMSBDClassicAboutMac;

    // T1: Landscape 1024x768, 1194x834, Portrait 768x1024, narrow 540x720, and compact 440x680
    double hosts[][2] = { {1024, 768}, {1194, 834}, {768, 1024}, {540, 720}, {440, 680} };
    for (int i = 0; i < 5; i++) {
        MSBDClassicAboutPlan p = MSBDClassicAboutFit(m, hosts[i][0], hosts[i][1], 6, 0);
        CHECK(p.winWidth <= hosts[i][0] - 24.0 + 0.01, "T1a: window width fits inside host margin");
        CHECK(p.winHeight <= hosts[i][1] - 48.0 + 0.01, "T1b: window height fits inside host margin");
        CHECK(p.segLeft >= p.lightsRight + 16.0 - 0.01, "T1c: segmented control clears traffic lights by >= 16 pt");
        CHECK(p.segLeft + p.segWidth <= p.winWidth - 14.0 + 0.01, "T1d: segmented control clears right window edge");
        CHECK(p.rightColWidth >= 140.0, "T1e: right spec column stays readable");
    }
    MSBDClassicAboutPlan full = MSBDClassicAboutFit(m, 1194.0, 834.0, 5, 0);
    CHECK(fabs(full.winWidth - 580.0) < 0.01 && fabs(full.winHeight - 346.0) < 0.01, "T1f: standard landscape uses Monterey 580x346");

    // T2: Row count expansion & button non-overlap across 5, 8, 11, 14 rows + 2-line virtualization note
    int counts[] = { 5, 8, 11, 14 };
    for (int i = 0; i < 4; i++) {
        MSBDClassicAboutPlan p = MSBDClassicAboutFit(m, 1194.0, 834.0, counts[i], i >= 1 ? 2 : 0);
        CHECK(p.specBottom <= p.buttonTop - 10.0 + 0.01, "T2a: spec scroll viewport clears bottom buttons by >= 10 pt");
        CHECK(p.buttonBottom <= p.winHeight - 14.0 + 0.01, "T2b: bottom buttons stay inside window bottom margin");
        CHECK(p.scrollContentHeight >= counts[i] * 18.0, "T2c: scroll content height covers all spec rows");
    }
    CHECK(MSBDClassicAboutFit(m, 1194.0, 834.0, 10, 2).winHeight > full.winHeight, "T2d: 10+ rows gently expands height to 376 pt");

    // T3: Storage bar fraction edge cases
    CHECK(!isnan(MSBDClassicStorageFraction(0, 0)) && MSBDClassicStorageFraction(0, 0) == 0.0, "T3a: total=0 returns 0 without NaN");
    CHECK(MSBDClassicStorageFraction(100ULL, 150ULL) == 0.0, "T3b: avail > total clamped to 0.0");
    CHECK(fabs(MSBDClassicStorageFraction(256ULL << 30, 192ULL << 30) - 0.25) < 0.001, "T3c: 64 GB used of 256 GB == 0.25");
    CHECK(fabs(MSBDClassicStorageFraction(128ULL << 30, 0ULL) - 1.0) < 0.001, "T3d: full disk == 1.0");

    // T4: OS version & build parser
    int maj = 0;
    char ver[32], bld[32];
    MSBDClassicParseOSVersion("15.6.1 (19G82)", &maj, ver, sizeof(ver), bld, sizeof(bld));
    CHECK(maj == 15 && strcmp(ver, "15.6.1") == 0 && strcmp(bld, "19G82") == 0, "T4a: parses 15.6.1 (19G82)");
    MSBDClassicParseOSVersion("18.5", &maj, ver, sizeof(ver), bld, sizeof(bld));
    CHECK(maj == 18 && strcmp(ver, "18.5") == 0 && bld[0] == '\0', "T4b: parses 18.5 without build");
    MSBDClassicParseOSVersion(NULL, &maj, ver, sizeof(ver), bld, sizeof(bld));
    CHECK(maj == 0 && ver[0] == '\0' && bld[0] == '\0', "T4c: NULL input safe");

    // T5: Light & Dark WCAG AA contrast checks
    CHECK(MSBDClassicContrastRatio(kMSBDClassicLight.primaryText, kMSBDClassicLight.body) >= 10.0, "T5a: Light primary text contrast >= 10:1");
    CHECK(MSBDClassicContrastRatio(kMSBDClassicLight.secondaryText, kMSBDClassicLight.body) >= 4.5, "T5b: Light secondary text WCAG AA >= 4.5:1");
    CHECK(MSBDClassicContrastRatio(kMSBDClassicLight.buttonText, kMSBDClassicLight.buttonFill) >= 12.0, "T5c: Light button text contrast >= 12:1");
    CHECK(MSBDClassicContrastRatio(kMSBDClassicDark.primaryText, kMSBDClassicDark.body) >= 10.0, "T5d: Dark primary text contrast >= 10:1");
    CHECK(MSBDClassicContrastRatio(kMSBDClassicDark.secondaryText, kMSBDClassicDark.body) >= 4.5, "T5e: Dark secondary text WCAG AA >= 4.5:1");
    CHECK(MSBDClassicContrastRatio(kMSBDClassicDark.buttonText, kMSBDClassicDark.buttonFill) >= 6.0, "T5f: Dark button text contrast >= 6:1");

    // T6: Default style resolution (the Modern style ON by default in Modern on fresh install and upgrade without saved choice)
    CHECK(MSBDAboutStyleIsClassic(NULL) == 0, "T6a: unset/NULL (fresh install or upgrade without saved choice) -> Modern (0)");
    CHECK(MSBDAboutStyleIsClassic("") == 0, "T6b: empty string -> Modern (0)");
    CHECK(MSBDAboutStyleIsClassic("modern") == 0, "T6c: explicit modern -> Modern (0)");
    CHECK(MSBDAboutStyleIsClassic("classic") == 1, "T6d: explicit classic -> Classic (1)");
    CHECK(MSBDAboutStyleIsClassic("unknown") == 0, "T6e: unknown value safely falls back to Modern (0)");

    if (gFails == 0) {
        printf("PASS: test-aboutclassic (%d checks)\n", gChecks);
        return 0;
    }
    printf("FAIL: test-aboutclassic (%d/%d failed)\n", gFails, gChecks);
    return 1;
}
