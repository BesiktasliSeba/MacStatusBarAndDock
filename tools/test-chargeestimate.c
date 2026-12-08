// test-chargeestimate.c -- the battery menu's time until full (Show Time Until Full, 1.8.9.6): common/ChargeEstimate.h (Jikan's estimator as ported
// by Poyrik, PR #25) and common/ChargeEstimateTarget.h (when the line shows, and until what). tools/test-chargeestimate.sh builds it with
// -std=c11 -O2 -Wall -Wextra -Werror -Wpedantic and under AddressSanitizer + UndefinedBehaviorSanitizer.
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <math.h>
#include "ChargeEstimate.h"
#include "ChargeEstimateTarget.h"

static int fails = 0, checks = 0;
#define CHECK(c, what) do { checks++; if (!(c)) { printf("FAIL  %s\n", what); fails++; } } while (0)
static int line(double s, int target, const char *want) {
    char b[96] = "";
    int r = MSBDEstLine(s, target, b, sizeof b);
    if (!want) return !r;
    return r && !strcmp(b, want);
}

int main(void) {
    // the words (PR #25's, kept): hours and minutes, never "0 hours"; the target named
    CHECK(line(2 * 3600 + 5 * 60, 100, "2 hours 5 minutes until 100%"), "hours and minutes");
    CHECK(line(3600, 100, "1 hour until 100%"), "one hour");
    CHECK(line(61, 100, "1 minute until 100%"), "one minute");
    CHECK(line(45 * 60, 100, "45 minutes until 100%"), "minutes only");
    CHECK(line(20, 100, "Less than a minute until 100%"), "under a minute");
    CHECK(line(3599.9, 100, "1 hour until 100%"), "rounds up into the hour");
    CHECK(line(45 * 60, 80, "45 minutes until 80%"), "until the Charge Limit");
    CHECK(line(NAN, 100, NULL) && line(0, 100, NULL) && line(-5, 100, NULL) && line(30 * 86400.0, 100, NULL) && line(INFINITY, 100, NULL), "nothing to say: no line");

    // the live rate: a 5000 mAh battery at 50% (2500 mAh in), 2500 mA in: 50 mAh a percent = 72 s
    double live = MSBDEstLiveSecondsPerPercent(5000, 2500, -2500, 50);
    CHECK(fabs(live - 72) < 1e-9, "live seconds per percent (the current's sign ignored)");
    CHECK(isnan(MSBDEstLiveSecondsPerPercent(5000, 2500, 0, 50)), "no current: no live rate");
    CHECK(isnan(MSBDEstLiveSecondsPerPercent(5000, 5000, 2500, 50)) && isnan(MSBDEstLiveSecondsPerPercent(5000, 2500, 2500, 100)), "full or nothing missing: no live rate (no division by zero)");
    CHECK(isnan(MSBDEstLiveSecondsPerPercent(NAN, 2500, 2500, 50)) && isnan(MSBDEstLiveSecondsPerPercent(5000, -1, 2500, 50)), "values not known: no live rate");

    MSBDEstHistory h; memset(&h, 0, sizeof h);
    CHECK(fabs(MSBDEstSecondsTo(&h, 50, live, 100) - 50 * 72) < 1e-6, "no history: the live rate for every percent");
    CHECK(isnan(MSBDEstSecondsTo(&h, 50, NAN, 100)), "no history, no live rate: no estimate");
    CHECK(fabs(MSBDEstSecondsTo(&h, 50.5, 72, 100) - 49.5 * 72) < 1e-6, "the percent under way counts for what is left of it");
    for (int p = 80; p < 100; p++) MSBDEstLearn(&h, p, 300);   // (the slow top: 5 min a percent)
    CHECK(fabs(MSBDEstSecondsTo(&h, 50, 72, 100) - (30 * 72 + 20 * 300)) < 1e-6, "history where there is some, live elsewhere");
    CHECK(fabs(MSBDEstSecondsTo(&h, 50, 72, 80) - 30 * 72) < 1e-6, "to the Charge Limit: only the percents below it");
    CHECK(isnan(MSBDEstSecondsTo(&h, 100, 72, 100)) && isnan(MSBDEstSecondsTo(&h, 80, 72, 80)), "at the target: nothing left");
    CHECK(isnan(MSBDEstSecondsTo(&h, 50, 72, 0)) && isnan(MSBDEstSecondsTo(&h, 50, 72, 101)) && isnan(MSBDEstSecondsTo(&h, -1, 72, 100)), "a target or level out of range: no estimate");

    CHECK(!MSBDEstLearn(&h, 10, 2) && !MSBDEstLearn(&h, 10, 9000) && !MSBDEstLearn(&h, 10, NAN) && h.count[10] == 0, "jumps and pauses are not learned");
    CHECK(!MSBDEstLearn(&h, -1, 100) && !MSBDEstLearn(&h, 100, 100) && !MSBDEstLearn(NULL, 10, 100), "a percent out of range: nothing written");
    MSBDEstLearn(&h, 10, 100); CHECK(h.secs[10] == 100 && h.count[10] == 1, "first sample taken as it is");
    MSBDEstLearn(&h, 10, 200); CHECK(fabs(h.secs[10] - 130) < 1e-9, "then a weighted average");
    MSBDEstLearn(&h, 10, 130); MSBDEstLearn(&h, 10, 5000);
    CHECK(h.secs[10] < 130 * 0.7 + 130 * 2.5 * 0.3 + 1e-6, "an outlier is fenced after 3 samples");

    // the watch: whole percents only, a pause or a hold never learned
    MSBDEstHistory g; memset(&g, 0, sizeof g); MSBDEstTracker t; MSBDEstTrackerReset(&t);
    CHECK(!MSBDEstObserve(&t, &g, 1, 40, 0), "first reading: nothing timed");
    CHECK(!MSBDEstObserve(&t, &g, 1, 41, 30) && g.count[40] == 0, "a percent first seen part-way is not learned");
    CHECK(MSBDEstObserve(&t, &g, 1, 42, 120) && g.secs[41] == 90, "a whole percent is learned");
    CHECK(!MSBDEstObserve(&t, &g, 0, 42, 130) && t.pct == -1, "not charging toward the target (unplugged, held, paused): the watch starts over");
    MSBDEstObserve(&t, &g, 1, 42, 200); CHECK(!MSBDEstObserve(&t, &g, 1, 44, 300) && g.count[43] == 0, "a jump of two is not learned");
    CHECK(!MSBDEstObserve(&t, &g, 1, 45, NAN) && t.pct == -1, "a clock not known: the watch starts over");
    // a percent charged while the iPad sleeps (1.8.9.6, review point 1): the caller's clock keeps counting through sleep, so 41 -> 42 over a 30 minute
    // sleep is learned as 30 minutes (PR #25's CACurrentMediaTime stopped: it saw only the seconds awake)
    MSBDEstHistory z; memset(&z, 0, sizeof z); MSBDEstTrackerReset(&t);
    MSBDEstObserve(&t, &z, 1, 40, 1000); MSBDEstObserve(&t, &z, 1, 41, 1100);
    CHECK(MSBDEstObserve(&t, &z, 1, 42, 1100 + 1800) && fabs(z.secs[41] - 1800) < 1e-9, "a percent across 30 minutes of sleep: learned as 30 minutes");
    // a hold in the middle: 60 -> (held 2 hours) -> 61 is never learned
    MSBDEstTrackerReset(&t); memset(&z, 0, sizeof z);
    MSBDEstObserve(&t, &z, 1, 59, 0); MSBDEstObserve(&t, &z, 1, 60, 60); MSBDEstObserve(&t, &z, 0, 60, 120);
    MSBDEstObserve(&t, &z, 1, 60, 7300);
    CHECK(!MSBDEstObserve(&t, &z, 1, 61, 7400) && z.count[60] == 0, "the percent a hold interrupted is not learned");

    // the history read back: only what MSBDEstLearn could have left
    CHECK(MSBDEstStoredOK(90, 1) && MSBDEstStoredOK(5, 1000000) && MSBDEstStoredOK(7200, 3), "stored percents as learned: taken");
    CHECK(!MSBDEstStoredOK(0, 1) && !MSBDEstStoredOK(4.9, 1) && !MSBDEstStoredOK(7200.5, 1) && !MSBDEstStoredOK(NAN, 1) && !MSBDEstStoredOK(INFINITY, 1), "times out of range: dropped");
    CHECK(!MSBDEstStoredOK(90, 0) && !MSBDEstStoredOK(90, -3) && !MSBDEstStoredOK(90, 1000001), "counts out of range: dropped");

    // when the line shows, and until what (common/ChargeEstimateTarget.h)
    uint64_t none = 0, charging80 = MSBDChargeStateWord(kMSBDChargeStateCharging, 80, 1), charging95 = MSBDChargeStateWord(kMSBDChargeStateCharging, 95, 1);
    uint64_t toFull = MSBDChargeStateWord(kMSBDChargeStateToFull, 80, 1), monthly = MSBDChargeStateWord(kMSBDChargeStateMonthlyFull, 80, 1);
    uint64_t chargingOff = MSBDChargeStateWord(kMSBDChargeStateCharging, kMSBDChargeLimitOff, 1);
    CHECK(MSBDEstTarget(1, 1, 1, 1, 50, 0, 0, none) == 100, "charging, no Charge Limit: until 100%");
    CHECK(MSBDEstTarget(0, 1, 1, 1, 50, 0, 0, none) == 0, "switched off: no line, nothing timed");
    // the switch as stored (on by default, as a Mac's battery menu): never set (or not a boolean) is on, updaters too; a stored boolean wins
    CHECK(MSBDEstSwitchOn(0, 0) == 1, "never set: on (on by default, new installs and updaters alike)");
    CHECK(MSBDEstSwitchOn(1, 1) == 1 && MSBDEstSwitchOn(1, 0) == 0, "switched on or off in Settings: as stored");
    CHECK(MSBDEstTarget(1, 0, 1, 1, 50, 0, 0, none) == 0 && MSBDEstTarget(1, 1, 0, 1, 50, 0, 0, none) == 0 && MSBDEstTarget(1, 1, 1, 0, 50, 0, 0, none) == 0,
          "level not known, off the adapter, or not charging: no line");
    CHECK(MSBDEstTarget(1, 1, 1, 1, 50, 0, 0, charging80) == 80 && MSBDEstTarget(1, 1, 1, 1, 50, 0, 0, charging95) == 95, "charging to the Charge Limit: until the limit");
    CHECK(MSBDEstTarget(1, 1, 1, 1, 50, 0, 0, toFull) == 100 && MSBDEstTarget(1, 1, 1, 1, 50, 0, 0, monthly) == 100, "Charge to Full Now, the monthly full charge: until 100%");
    CHECK(MSBDEstTarget(1, 1, 1, 1, 50, 0, 0, chargingOff) == 100, "the job running with no limit: until 100%");
    CHECK(MSBDEstTarget(1, 1, 1, 1, 80, 0, 0, charging80) == 0 && MSBDEstTarget(1, 1, 1, 1, 100, 0, 0, none) == 0, "at the target: no line");
    for (int why = 1; why <= 8; why++) CHECK(MSBDEstTarget(1, 1, 1, 1, 50, why, 0, none) == 0, "a reason why the iPad is not charging (held by iPadOS, too warm...): no line");
    CHECK(MSBDEstTarget(1, 1, 1, 1, 50, 0, 1, charging80) == 0, "the Charge Limit's own hold or coming down: no line");
    CHECK(MSBDEstTarget(1, 1, 1, 1, -1, 0, 0, none) == 0, "a level not known as a number: no line");

    printf("%s  test-chargeestimate.c (%d/%d checks)\n", fails ? "FAIL" : "PASS", checks - fails, checks);
    return fails ? 1 : 0;
}
