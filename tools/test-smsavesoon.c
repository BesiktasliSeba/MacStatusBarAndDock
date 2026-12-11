// test-smsavesoon.c -- 163-SM's rule (common/SMSaveSoon.h, MSBDSMSaveDecide): when a window's place changed in place under our Stage Manager engine is
// written to SpringBoard's stages. One row per transition of the design's table that the rule decides (design-1899-163sm-save-stages.md section 4).
// Run by tools/test-smsavesoon.sh (also against made-to-fail copies of the header, which must FAIL).
#include <stdio.h>
#include <math.h>
#include "../common/SMSaveSoon.h"

static int fails = 0;
static void row(const char *name, MSBDSMSaveStep got, MSBDSMSaveStep want, double w, double wantWait) {
    int ok = got == want && fabs(w - wantWait) < 0.001;
    printf("%s  %s (step %d, wait %.3f; expected %d, %.3f)\n", ok ? "PASS" : "FAIL", name, (int)got, w, (int)want, wantWait);
    if (!ok) fails = 1;
}
#define D(hold, eng, gest, unl, on, now, ch, ge) MSBDSMSaveDecide(hold, eng, gest, unl, on, now, ch, ge, &w)

int main(void) {
    double w = -1;
    MSBDSMSaveStep s;
    // T1 / T2 / T3: one change (our title bar's drop, Apple's drag or resize ending, a request of ours) at 100 s: written 1.5 s later, not before
    s = D(1, 1, 0, 1, 1, 100.0, 100.0, 0.0); row("T1 the change itself: wait the whole quiet", s, MSBDSMSaveWait, w, 1.5);
    s = D(1, 1, 0, 1, 1, 100.4, 100.0, 0.0); row("T1 0.4 s after: wait the rest", s, MSBDSMSaveWait, w, 1.1);
    s = D(1, 1, 0, 1, 1, 101.5, 100.0, 0.0); row("T1 1.5 s after: written", s, MSBDSMSaveNow, w, 0.0);
    s = D(1, 1, 0, 1, 1, 160.0, 100.0, 0.0); row("T1 long after (a look that came late): written", s, MSBDSMSaveNow, w, 0.0);
    // T4: moves in a row -- the quiet counts from the last (the caller keeps only the newest change time)
    s = D(1, 1, 0, 1, 1, 102.1, 102.0, 0.0); row("T4 five moves in 2 s, a look 0.1 s after the last: wait", s, MSBDSMSaveWait, w, 1.4);
    s = D(1, 1, 0, 1, 1, 103.5, 102.0, 0.0); row("T4 1.5 s after the last: one write", s, MSBDSMSaveNow, w, 0.0);
    // T5: a switcher gesture's transaction runs -- no write; the quiet counts from its end
    s = D(1, 1, 1, 1, 1, 105.0, 100.0, 0.0); row("T5 gesture live: look again in 0.5 s", s, MSBDSMSaveWait, w, 0.5);
    s = D(1, 1, 0, 1, 1, 105.5, 100.0, 105.0); row("T5 gesture ended 0.5 s ago: wait 1 s more", s, MSBDSMSaveWait, w, 1.0);
    s = D(1, 1, 0, 1, 1, 106.5, 100.0, 105.0); row("T5 1.5 s after the gesture's end: written", s, MSBDSMSaveNow, w, 0.0);
    s = D(1, 1, 0, 1, 1, 101.5, 100.0, 90.0); row("T5 a gesture that ended before the change: the change's quiet only", s, MSBDSMSaveNow, w, 0.0);
    s = D(1, 1, 1, 1, 1, 130.5, 100.0, 0.0); row("T5 a gesture still live 30 s after the change: no more looks (its end looks)", s, MSBDSMSaveGestureEnd, w, 0.0);
    // T6: locked or the screen off -- not written; as the user is back
    s = D(1, 1, 0, 0, 1, 101.5, 100.0, 0.0); row("T6 locked, screen on (Lock Screen): look again in 2 s", s, MSBDSMSaveWhenBack, w, 2.0);
    s = D(1, 1, 0, 0, 0, 101.5, 100.0, 0.0); row("T6 screen off: only the lock / screen notifications", s, MSBDSMSaveWhenBack, w, 0.0);
    s = D(1, 1, 0, 0, 0, 100.5, 100.0, 0.0); row("T6 locked within the quiet: the quiet first", s, MSBDSMSaveWait, w, 1.0);
    s = D(1, 1, 0, 1, 1, 400.0, 100.0, 0.0); row("T6 back (unlocked, screen on): written", s, MSBDSMSaveNow, w, 0.0);
    // T11: Stage Manager not (or no longer) our engine -- nothing; T15: the hold 0 -- 1.8.9.9, nothing
    s = D(1, 0, 0, 1, 1, 101.5, 100.0, 0.0); row("T11 another engine: nothing written, the change dropped", s, MSBDSMSaveNothing, w, 0.0);
    s = D(0, 1, 0, 1, 1, 101.5, 100.0, 0.0); row("T15 hold 0: nothing", s, MSBDSMSaveNothing, w, 0.0);
    // nothing pending; a clock read before the change: never more than the quiet
    s = D(1, 1, 0, 1, 1, 101.5, 0.0, 0.0); row("no change pending: nothing", s, MSBDSMSaveNothing, w, 0.0);
    s = D(1, 1, 0, 1, 1, 99.0, 100.0, 0.0); row("a look timed before the change: wait the quiet, no more", s, MSBDSMSaveWait, w, 1.5);
    s = MSBDSMSaveDecide(1, 1, 0, 1, 1, 101.5, 100.0, 0.0, NULL); row("no wait pointer: still decided", s, MSBDSMSaveNow, 0.0, 0.0);
    printf("%s\n", fails ? "test-smsavesoon.c: SOME FAILED" : "test-smsavesoon.c: ALL PASS");
    return fails;
}
