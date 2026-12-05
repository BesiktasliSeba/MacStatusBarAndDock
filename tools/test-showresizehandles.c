// test-showresizehandles.c -- Pure C11 logic tests for ShowResizeHandlesRule.h (1.8.9.5).
#include <math.h>
#include <stdio.h>
#include <string.h>
#include "common/ShowResizeHandlesRule.h"

static int gFails = 0, gChecks = 0;
static void Expect(int ok, const char *what) {
    gChecks++;
    if (!ok) {
        gFails++;
        printf("FAIL  %s\n", what);
    }
}

int main(void) {
    // 1. Preference parsing and round-trip text
    Expect(MSBDShowHandlesModeFromText(NULL) == kMSBDShowHandlesAlways, "NULL stored value defaults to Always");
    Expect(MSBDShowHandlesModeFromText("") == kMSBDShowHandlesAlways, "empty stored value defaults to Always");
    Expect(MSBDShowHandlesModeFromText("always") == kMSBDShowHandlesAlways, "\"always\" -> kMSBDShowHandlesAlways");
    Expect(MSBDShowHandlesModeFromText("front") == kMSBDShowHandlesFrontOnly, "\"front\" -> kMSBDShowHandlesFrontOnly");
    Expect(MSBDShowHandlesModeFromText("never") == kMSBDShowHandlesNever, "\"never\" -> kMSBDShowHandlesNever");
    Expect(MSBDShowHandlesModeFromText("ALWAYS") == kMSBDShowHandlesAlways, "case-mismatched value falls back to Always");
    Expect(MSBDShowHandlesModeFromText("front_only") == kMSBDShowHandlesAlways, "unrecognised value falls back to Always");

    Expect(!strcmp(MSBDShowHandlesModeText(kMSBDShowHandlesAlways), "always"), "mode text Always");
    Expect(!strcmp(MSBDShowHandlesModeText(kMSBDShowHandlesFrontOnly), "front"), "mode text Front Window Only");
    Expect(!strcmp(MSBDShowHandlesModeText(kMSBDShowHandlesNever), "never"), "mode text Never");
    Expect(!strcmp(MSBDShowHandlesModeText((MSBDShowHandlesMode)99), "always"), "out-of-range mode text falls back to always");

    // 2. Effective mode with/without working engine
    Expect(MSBDShowHandlesEffectiveMode(kMSBDShowHandlesAlways, true) == kMSBDShowHandlesAlways, "effective: Always with engine");
    Expect(MSBDShowHandlesEffectiveMode(kMSBDShowHandlesFrontOnly, true) == kMSBDShowHandlesFrontOnly, "effective: Front with engine");
    Expect(MSBDShowHandlesEffectiveMode(kMSBDShowHandlesNever, true) == kMSBDShowHandlesNever, "effective: Never with engine");
    Expect(MSBDShowHandlesEffectiveMode(kMSBDShowHandlesFrontOnly, false) == kMSBDShowHandlesAlways, "effective: no engine -> Always (row hidden)");
    Expect(MSBDShowHandlesEffectiveMode(kMSBDShowHandlesNever, false) == kMSBDShowHandlesAlways, "effective: Never with no engine -> Always");
    Expect(MSBDShowHandlesEffectiveMode((MSBDShowHandlesMode)42, true) == kMSBDShowHandlesAlways, "effective: invalid enum -> Always");

    // 3. Idle tick gate
    Expect(!MSBDShowHandlesTickNeeded(kMSBDShowHandlesAlways, false), "tick gate: Always + clean = zero work at rest");
    Expect(MSBDShowHandlesTickNeeded(kMSBDShowHandlesAlways, true), "tick gate: Always + dirty = runs once to restore hidden marks");
    Expect(MSBDShowHandlesTickNeeded(kMSBDShowHandlesFrontOnly, false), "tick gate: Front Window Only runs watcher check");
    Expect(MSBDShowHandlesTickNeeded(kMSBDShowHandlesNever, false), "tick gate: Never runs watcher check");

    // 4. Exhaustive truth table for mark visibility & touch-box invariance
    MSBDShowHandlesMode modes[3] = { kMSBDShowHandlesAlways, kMSBDShowHandlesFrontOnly, kMSBDShowHandlesNever };
    for (int mi = 0; mi < 3; mi++) {
        MSBDShowHandlesMode m = modes[mi];
        for (int live = 0; live <= 1; live++) {
            // Core invariant: touch box hidden state NEVER changes with Show Resize Handles!
            Expect(MSBDShowHandlesTouchBoxHidden(live != 0) == (live == 0), "touch box hidden depends ONLY on handleLive");
            for (int shown = 0; shown <= 1; shown++) {
                for (int front = 0; front <= 1; front++) {
                    bool got = MSBDShowHandlesMarkVisible(m, live != 0, shown != 0, front != 0);
                    bool want = false;
                    if (live && shown) {
                        if (m == kMSBDShowHandlesAlways) want = true;
                        else if (m == kMSBDShowHandlesFrontOnly) want = (front != 0);
                        else want = false;
                    }
                    char desc[128];
                    snprintf(desc, sizeof desc, "markVisible(mode=%s, live=%d, shown=%d, front=%d) == %d",
                             MSBDShowHandlesModeText(m), live, shown, front, (int)want);
                    Expect(got == want, desc);
                }
            }
        }
    }

    // 5. Stage Manager SBAppResizeGrabberView alpha preservation rules
    Expect(MSBDGrabberShouldRecordAppleAlpha(0), "Apple's own setAlpha: (depth 0) is recorded");
    Expect(!MSBDGrabberShouldRecordAppleAlpha(1) && !MSBDGrabberShouldRecordAppleAlpha(2), "our own setAlpha: (depth > 0) is NEVER recorded as Apple's");

    Expect(fabs(MSBDGrabberSetAlphaPassThrough(false, false, false, 0.85) - 0.85) < 1e-6, "non-SM engine passes alpha straight through");
    Expect(fabs(MSBDGrabberSetAlphaPassThrough(true, false, true, 1.0) - 0.0) < 1e-6, "SM engine with Mac handles hides Apple grabber");
    Expect(fabs(MSBDGrabberSetAlphaPassThrough(true, true, false, 1.0) - 0.0) < 1e-6, "SM engine with SM handles + disallowed card hides Apple grabber");
    Expect(fabs(MSBDGrabberSetAlphaPassThrough(true, true, true, 0.4) - 0.4) < 1e-6, "SM engine with SM handles + allowed card passes Apple's 0.4");

    double target = -1.0;
    Expect(MSBDGrabberSyncDecide(true, false, 1.0, true, 1.0, &target) == kMSBDGrabberActHide && fabs(target - 0.0) < 1e-6,
           "sync: disallowed card with alpha 1.0 -> hide to 0.0");
    Expect(MSBDGrabberSyncDecide(true, false, 0.0, true, 1.0, &target) == kMSBDGrabberActNone,
           "sync: disallowed card already at 0.0 -> no-op at rest");
    Expect(MSBDGrabberSyncDecide(false, true, 0.75, true, 0.75, &target) == kMSBDGrabberActHide && fabs(target - 0.0) < 1e-6,
           "sync: Mac handles selected -> hide grabber at 0.75 to 0.0");
    Expect(MSBDGrabberSyncDecide(true, true, 0.0, true, 0.4, &target) == kMSBDGrabberActRestore && fabs(target - 0.4) < 1e-6,
           "sync: newly-front card restores Apple's saved 0.4 alpha");
    Expect(MSBDGrabberSyncDecide(true, true, 0.0, true, 0.0, &target) == kMSBDGrabberActNone,
           "sync: top-corner grabber where Apple wanted 0.0 stays at 0.0 when card becomes front");
    Expect(MSBDGrabberSyncDecide(true, true, 1.0, false, 0.0, &target) == kMSBDGrabberActNone,
           "sync: grabber never written by us keeps its own alpha");
    Expect(MSBDGrabberSyncDecide(true, true, 0.4004, true, 0.4, &target) == kMSBDGrabberActNone,
           "sync: sub-0.001 alpha jitter ignored at rest");

    printf("test-showresizehandles (C): %d/%d passed\n", gChecks - gFails, gChecks);
    return gFails ? 1 : 0;
}
