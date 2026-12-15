// test-runningdot.c: which running app has the Dock's running dot (dock/RunningDotRule.h, KT 1.7.8.1), run against the launches iPadOS made on the
// test iPads (2 Nov 2026, their own logs): 18.5 A12Z -- calaccessd opens Calendar suspended after each iCloud calendar sync, every ~36 min,
// "Bootstrapping app<com.apple.mobilecal> with intent background", SpringBoard's process state "taskState: Running; visibility: Background";
// 17.5 -- dasd prewarms Calendar ("Executing launch request ... (DAS Prewarm launch)", ActivePrewarm => 1). Each look is one read of the running
// apps (RunningIndicator.m: the 0.75 s poll while the screen is on, and each Dock icon's layout). Run by test-runningdot.sh.
#include <stdio.h>
#include "../dock/RunningDotRule.h"

static int fails = 0, checks = 0;
static void Int(const char *what, int got, int want) { checks++; if (got == want) printf("PASS  %s\n", what); else { fails++; printf("FAIL  %s (got %d, want %d)\n", what, got, want); } }
static void Pt(const char *what, double got, double want) { checks++; double e = got - want; if (e < 0.005 && e > -0.005) printf("PASS  %s\n", what); else { fails++; printf("FAIL  %s (got %.2f, want %.2f)\n", what, got, want); } }

typedef struct { int seen; } App;   // (what RunningIndicator.m remembers for one app: gRISeenPid)
// One look at a running app, as RIRunningBundleIDs does it: the pid remembered, then whether it has the dot.
static int Look(App *a, int running, int known, int pid, int onScreen, int away) {
    a->seen = known ? MSBDDotSeenPid(running, pid, onScreen, a->seen) : 0;
    if (!running) a->seen = 0;   // (an app no longer running is forgotten)
    return MSBDDotShown(running, known, pid, a->seen, away);
}

int main(void) {
    // ---- the A12Z's Calendar, 2 Nov: KT never opened it ----
    App cal = {0};
    Int("calaccessd's background launch (pid 80747, visibility Background): no dot", Look(&cal, 1, 1, 80747, 0, 0), 0);
    Int("  ... 36 min later its next request reaches the same process, still in the background: no dot", Look(&cal, 1, 1, 80747, 0, 0), 0);
    Int("  ... KT swipes it away in the App Switcher (not running): no dot, nothing remembered", Look(&cal, 0, 1, 0, 0, 0) == 0 && cal.seen == 0, 1);
    Int("  ... the next sync starts it again in the background (another pid): no dot", Look(&cal, 1, 1, 81234, 0, 0), 0);
    // ---- the user opens it ----
    Int("KT opens Calendar (that process on screen): the dot", Look(&cal, 1, 1, 81234, 1, 0), 1);
    Int("  ... KT goes Home (the process in the background, suspended): the dot stays", Look(&cal, 1, 1, 81234, 0, 0), 1);
    Int("  ... calaccessd asks for it again while it runs (same process): the dot stays", Look(&cal, 1, 1, 81234, 0, 0), 1);
    Int("  ... a respring ends it, and the sync starts it again in the background: no dot", Look(&cal, 0, 1, 0, 0, 0) + Look(&cal, 1, 1, 82000, 0, 0), 0);
    Int("  ... memory ends the opened process and another starts at once in the background, never seen: no dot (the pid tells them apart)",
        (Look(&cal, 1, 1, 82000, 1, 0), Look(&cal, 1, 1, 82999, 0, 0)), 0);
    // ---- the 17.5's prewarm ----
    App pre = {0};
    Int("dasd's prewarm of Calendar (ActivePrewarm=1, never on screen): no dot", Look(&pre, 1, 1, 34586, 0, 0), 0);
    Int("  ... the user opens the prewarmed process (the same pid comes on screen): the dot", Look(&pre, 1, 1, 34586, 1, 0), 1);
    // ---- what keeps its dot as before ----
    App away = {0};
    Int("a running app with a window on another desktop or minimized, its process started again in the background: the dot", Look(&away, 1, 1, 500, 0, 1), 1);
    Int("  ... the same app not running: no dot here (RunningIndicator.m adds on-screen windows and our own apps itself)", Look(&away, 0, 1, 0, 0, 1), 0);
    App unknown = {0};
    Int("SpringBoard's process state not in the known shape: every running app has the dot, as before 1.7.8.1", Look(&unknown, 1, 0, 0, 0, 0), 1);
    Int("  ... and nothing is remembered for it", unknown.seen, 0);
    App nopid = {0};
    Int("a state with no pid yet (0), not on screen: no dot", Look(&nopid, 1, 1, 0, 0, 0), 0);
    Int("  ... and on screen with no pid: still nothing remembered (a pid is what is remembered)", (Look(&nopid, 1, 1, 0, 1, 0), nopid.seen), 0);
    // ---- the rule's two functions on their own ----
    Int("MSBDDotSeenPid: not running -> 0", MSBDDotSeenPid(0, 7, 1, 7), 0);
    Int("MSBDDotSeenPid: on screen now -> its pid", MSBDDotSeenPid(1, 7, 1, 0), 7);
    Int("MSBDDotSeenPid: the pid seen before, off screen now -> kept", MSBDDotSeenPid(1, 7, 0, 7), 7);
    Int("MSBDDotSeenPid: another pid than the one seen, off screen -> 0", MSBDDotSeenPid(1, 8, 0, 7), 0);
    Int("MSBDDotShown: not running -> no dot, even with a window away", MSBDDotShown(0, 1, 7, 7, 1), 0);
    // ---- a quit by us (264, KT 14 Dec: "dots don't disappear fast and properly when i closed the app from the red button") ----
    // Measured on the M2 (1.8.9.13+264dbg1, the red light of the last window): the dot went 0.6-1.7 s after the click (the kill 0.45 s after the
    // window's close, the process gone 0.55-0.79 s after the click, then up to one 0.75 s poll). The app the quit is ending has no dot from the
    // click on: the same process (or none left), for 3 s at most.
    Int("the red light's click (process 500, quit 0.0 s ago): no dot from now", MSBDQuitHidesDot(1, 0.0, 500, 500), 1);
    Int("  ... 0.6 s later, the kill not landed yet (the same process): still no dot", MSBDQuitHidesDot(1, 0.6, 500, 500), 1);
    Int("  ... the process gone (no pid): no dot", MSBDQuitHidesDot(1, 0.8, 500, 0), 1);
    Int("  ... KT opens it again at once (another process, 1.2 s after the click): its dot at once", MSBDQuitHidesDot(1, 1.2, 500, 612), 0);
    Int("  ... opened again, still starting (pid -1): not yet (the dot waits for its process anyway: MSBDDotShown)", MSBDQuitHidesDot(1, 1.2, 500, -1), 1);
    Int("  ... 3 s after the click the quit no longer hides it (a kill that failed shows the app running again)", MSBDQuitHidesDot(1, kMSBDQuitDotHoldS, 500, 500), 0);
    Int("a quit of an app that had no process yet (pid 0 or starting at the click): the process it then has, for 3 s", MSBDQuitHidesDot(1, 0.5, -1, 733), 1);
    Int("no quit by us for this app (closed by iPadOS, the switcher): nothing hidden here (the exit refreshes the dots at once)", MSBDQuitHidesDot(0, 0.1, 500, 500), 0);
    Int("a quit time from later than now (clock read across a sleep): nothing hidden", MSBDQuitHidesDot(1, -0.2, 500, 500), 0);
    // ---- where the dot sits under its picture on 15/16 (264, KT 14 Dec, M2 16.6: "the active app dots in the dock aren't well positioned") ----
    // Measured on the M2 ([dotgeo], 1.8.9.13+264dbg2): the 60 pt icon view, the Dock's content scale 0.85 in landscape (picture bottom 55.5 pt, the platter's
    // bottom 70 pt), 0.745 in portrait (52.34 / 65.16), 0.695 with 12 icons (50.85 / 62.65); the dot is 4 pt.
    Pt("M2 landscape, as published (the icon view's bottom as the limit): the dot ON the picture's edge (top 55.5, picture bottom 55.5)", MSBDDotTop1516(55.5, 51.0, 4.0, 60.0, 1), 55.5);
    Pt("  ... the platter as the limit: 5 pt under the picture, 5.5 pt above the platter's edge", MSBDDotTop1516(55.5, 51.0, 4.0, 70.0, 1), 60.5);
    Pt("M2 portrait, as published: 3.16 pt under the picture (clamped by the icon view)", MSBDDotTop1516(52.34, 44.7, 4.0, 60.0, 1), 55.5);
    Pt("  ... the platter as the limit: the Dock's own 4 pt gap (4.82 pt above the platter's edge)", MSBDDotTop1516(52.34, 44.7, 4.0, 65.16, 1), 56.34);
    Pt("M2 portrait, 12 icons (0.695): 4 pt under the picture, as before (room enough inside the view)", MSBDDotTop1516(50.85, 41.7, 4.0, 62.65, 1), 54.85);
    Pt("iPadOS 16.7, 2 Oct (76 pt view, 41.65 pt picture): the same place whatever the limit", MSBDDotTop1516(58.83, 41.65, 4.0, 76.0, 1) - MSBDDotTop1516(58.83, 41.65, 4.0, 90.0, 1), 0.0);
    Pt("a picture filling its room (15/16): the dot at the limit, as 1.2.4 (never pushed out of the room)", MSBDDotTop1516(60.0, 60.0, 4.0, 60.0, 1), 55.5);
    Pt("  ... 17+ (this path only without the drawn picture): under the picture (the 18.7.2 tester)", MSBDDotTop1516(60.0, 60.0, 4.0, 60.0, 0), 65.0);
    Pt("a small picture: at least 3 pt under it", MSBDDotTop1516(20.0, 20.0, 4.0, 60.0, 1), 23.0);
    printf("%s: %d/%d\n", fails ? "test-runningdot FAILED" : "test-runningdot: all pass", checks - fails, checks);
    return fails ? 1 : 0;
}
