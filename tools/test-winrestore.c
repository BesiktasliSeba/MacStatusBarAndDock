// Mac test of common/RestoreReveal.h (1.8.9.8, task 163): the windows a restore brings back after a respring are shown together.
#include <stdio.h>
#include "../common/RestoreReveal.h"

static int fails = 0;
static void check(const char *what, int ok) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what); if (!ok) fails = 1; }

int main(void) {
    // all ready: shown together once settled, not before
    check("every window ready for 0.1 s: all shown together", MSBDRestoreRevealNow(0.1, 0.5, 0) == MSBDRevealAll);
    check("every window ready for less than 0.1 s: waits (the drawn picture into the render server's frames)", MSBDRestoreRevealNow(0.05, 0.5, 0) == MSBDRevealWait);
    check("not every window ready, 1 s after the last appeared: waits", MSBDRestoreRevealNow(-1.0, 1.0, 0) == MSBDRevealWait);
    // a minimized one still being put away: the reveal waits for it, even with every shown one ready
    check("every shown window ready but a minimized one still being put away: waits", MSBDRestoreRevealNow(2.0, 1.0, 1) == MSBDRevealWait);
    // waited out
    check("4 s after the last window appeared, not every one ready: the ready ones shown", MSBDRestoreRevealNow(-1.0, 4.01, 0) == MSBDRevealReady);
    check("exactly 4 s: still waits", MSBDRestoreRevealNow(-1.0, 4.0, 0) == MSBDRevealWait);
    check("a minimized one still being put away 5 s after: waits (up to 6 s)", MSBDRestoreRevealNow(-1.0, 5.0, 1) == MSBDRevealWait);
    check("a minimized one still being put away 6 s after: the ready ones shown", MSBDRestoreRevealNow(-1.0, 6.01, 2) == MSBDRevealReady);
    check("no window appeared at all (nothing to show): the restore ends at once", MSBDRestoreRevealNow(-1.0, 1e9, 0) == MSBDRevealReady);
    check("no window to veil and none pending, settled: ends", MSBDRestoreRevealNow(0.1, 1e9, 0) == MSBDRevealAll);
    // left out of the reveal
    check("a window left out: shown on its own once its app has drawn", MSBDRestoreShowAlone(1, 5.0) == 1);
    check("  ... not before, within 20 s", MSBDRestoreShowAlone(0, 19.9) == 0);
    check("  ... after 20 s whatever it shows (never kept invisible for long)", MSBDRestoreShowAlone(0, 20.01) == 1);
    return fails;
}
