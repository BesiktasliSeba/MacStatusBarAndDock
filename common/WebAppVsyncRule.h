// WebAppVsyncRule.h -- Web Apps Phase 0 (358a): pure-C rules for pacing the Gecko parent process's CADisplayLink
// (UIKitVsyncTarget -displayLinkFired:) when WebAppsPacer coalesces non-scrolling streaming DOM commits.
// Keeps full native display refresh rate (60..120 Hz) at start-up, during all user input/scrolling/animations/video,
// and in every non-webapp process. Pure C11 so tools/test-webappvsync.sh tests this exact header on the Mac.
#pragma once
#include <stddef.h>
#include <string.h>

#define kMSBDWAVsyncEnvName      "MSBD_WEBAPP_PACED_HZ"
#define kMSBDWAVsyncBundlePrefix "local.webapp."
#define kMSBDWAVsyncHexDigits    16
#define kMSBDWAVsyncMinPacedHz   10
#define kMSBDWAVsyncMaxPacedHz   30
#define kMSBDWAVsyncFloorMaxFPS  60

// Returns 1 iff bid is an exact web app parent bundle identifier ("local.webapp." + 16 lowercase hex digits),
// never a ".Helper" extension or another app.
static inline int MSBDWAVsyncIsWebAppBundleID(const char *bid) {
    if (!bid) return 0;
    const size_t pre = sizeof(kMSBDWAVsyncBundlePrefix) - 1;
    if (strncmp(bid, kMSBDWAVsyncBundlePrefix, pre) != 0) return 0;
    for (size_t i = 0; i < kMSBDWAVsyncHexDigits; i++) {
        char c = bid[pre + i];
        if (!((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f'))) return 0;
    }
    return bid[pre + kMSBDWAVsyncHexDigits] == '\0' ? 1 : 0;
}

// Parses MSBD_WEBAPP_PACED_HZ: returns an integer in [10, 30] when actively coalescing, else 0 (full native rate).
static inline int MSBDWAVsyncParsePacedHz(const char *s) {
    if (!s || !s[0] || s[0] == '0') return 0;
    int v = 0;
    for (size_t i = 0; s[i] != '\0'; i++) {
        if (i >= 3 || s[i] < '0' || s[i] > '9') return 0;
        v = v * 10 + (s[i] - '0');
    }
    return (v >= kMSBDWAVsyncMinPacedHz && v <= kMSBDWAVsyncMaxPacedHz) ? v : 0;
}

static inline int MSBDWAVsyncClampNativeMaxFPS(int maxFPS) {
    return maxFPS >= kMSBDWAVsyncFloorMaxFPS ? (maxFPS <= 240 ? maxFPS : 240) : kMSBDWAVsyncFloorMaxFPS;
}

// Computes the CAFrameRateRange (minimum, maximum, preferred) for pacedHz (0 = full native display rate).
static inline void MSBDWAVsyncFrameRateRange(int pacedHz, int nativeMaxFPS, float *outMin, float *outMax, float *outPref) {
    int nat = MSBDWAVsyncClampNativeMaxFPS(nativeMaxFPS);
    if (pacedHz >= kMSBDWAVsyncMinPacedHz && pacedHz <= kMSBDWAVsyncMaxPacedHz) {
        int hi = pacedHz + 5;
        if (hi > nat) hi = nat;
        if (outMin) *outMin = (float)kMSBDWAVsyncMinPacedHz;
        if (outMax) *outMax = (float)hi;
        if (outPref) *outPref = (float)pacedHz;
    } else {
        if (outMin) *outMin = (float)kMSBDWAVsyncFloorMaxFPS;
        if (outMax) *outMax = (float)nat;
        if (outPref) *outPref = (float)nat;
    }
}
