// Mac/Linux test of common/ChargeEstimate.h (the battery menu's time until full): tools/test-chargeestimate.sh
#include "../common/ChargeEstimate.h"
#include <assert.h>
static int fails = 0;
#define CHECK(c, what) do { if (c) printf("PASS  %s\n", what); else { printf("FAIL  %s\n", what); fails = 1; } } while (0)
static int line(double s, const char *want) { char b[96] = ""; int r = MSBDEstLine(s, 100, b, sizeof b); if (!want) return !r; return r && !strcmp(b, want); }
int main(void) {
    CHECK(line(2 * 3600 + 5 * 60, "2 hours 5 minutes until 100%"), "hours and minutes");
    CHECK(line(3600, "1 hour until 100%"), "one hour");
    CHECK(line(61, "1 minute until 100%"), "one minute");
    CHECK(line(45 * 60, "45 minutes until 100%"), "minutes only");
    CHECK(line(20, "Less than a minute until 100%"), "under a minute");
    CHECK(line(3599.9, "1 hour until 100%"), "rounds up into the hour");
    CHECK(line(NAN, NULL) && line(0, NULL) && line(30 * 86400.0, NULL), "nothing to say: no line");

    // live rate: 5000 mAh battery at 50% (2500 mAh in), 2500 mA in: 50 mAh per percent = 72 s
    double live = MSBDEstLiveSecondsPerPercent(5000, 2500, -2500, 50);
    CHECK(fabs(live - 72) < 1e-9, "live seconds per percent (sign of the current ignored)");
    CHECK(isnan(MSBDEstLiveSecondsPerPercent(5000, 2500, 0, 50)), "no current: no live rate");

    MSBDEstHistory h; memset(&h, 0, sizeof h);
    CHECK(fabs(MSBDEstSecondsTo(&h, 50, live, 100) - 50 * 72) < 1e-6, "no history: the live rate for every percent");
    CHECK(isnan(MSBDEstSecondsTo(&h, 50, NAN, 100)), "no history, no live rate: no estimate");
    CHECK(fabs(MSBDEstSecondsTo(&h, 50.5, 72, 100) - 49.5 * 72) < 1e-6, "the percent under way counts for what is left of it");
    for (int p = 80; p < 100; p++) MSBDEstLearn(&h, p, 300);   // (the slow top: 5 min a percent)
    CHECK(fabs(MSBDEstSecondsTo(&h, 50, 72, 100) - (30 * 72 + 20 * 300)) < 1e-6, "history where there is some, live elsewhere");
    CHECK(isnan(MSBDEstSecondsTo(&h, 100, 72, 100)), "full: nothing left");

    CHECK(!MSBDEstLearn(&h, 10, 2) && !MSBDEstLearn(&h, 10, 9000) && h.count[10] == 0, "jumps and pauses are not learned");
    MSBDEstLearn(&h, 10, 100); CHECK(h.secs[10] == 100 && h.count[10] == 1, "first sample taken as it is");
    MSBDEstLearn(&h, 10, 200); CHECK(fabs(h.secs[10] - 130) < 1e-9, "then a weighted average");
    MSBDEstLearn(&h, 10, 130); MSBDEstLearn(&h, 10, 5000);
    CHECK(h.secs[10] < 130 * 0.7 + 130 * 2.5 * 0.3 + 1e-6, "an outlier is fenced after 3 samples");

    MSBDEstHistory g; memset(&g, 0, sizeof g); MSBDEstTracker t; MSBDEstTrackerReset(&t);
    CHECK(!MSBDEstObserve(&t, &g, 1, 40, 0), "first reading: nothing timed");
    CHECK(!MSBDEstObserve(&t, &g, 1, 41, 30) && g.count[40] == 0, "a percent first seen part-way is not learned");
    CHECK(MSBDEstObserve(&t, &g, 1, 42, 120) && g.secs[41] == 90, "a whole percent is learned");
    CHECK(!MSBDEstObserve(&t, &g, 0, 42, 130) && t.pct == -1, "unplugged: the watch starts over");
    MSBDEstObserve(&t, &g, 1, 42, 200); CHECK(!MSBDEstObserve(&t, &g, 1, 44, 300) && g.count[43] == 0, "a jump of two is not learned");
    return fails;
}
