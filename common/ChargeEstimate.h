// ChargeEstimate.h -- how long until the battery is full (or at the Charge Limit), for the battery menu's "1 hour 20 minutes until 100%" line
// (statusbar/MSBDSystemMenus.m, Settings > Status Bar > Show Time Until Full), in plain C (tools/test-chargeestimate.sh).
//
// Licence and origin. This file is derived from Jikan's time-to-100% history estimator (Tweak/TT100/TT100HistoryEstimator.m in
// https://github.com/waruhachi/Jikan, by waruhachi). Jikan is free software under the GNU General Public License version 3 (its LICENSE file; its
// README: "Jikan is open source under the GNU GPLv3 license"); the upstream file carries no copyright line of its own. This file is distributed under
// the same licence, the GNU General Public License version 3, WITHOUT ANY WARRANTY. It is not covered by the optional relicensing grant in
// CONTRIBUTING: that grant cannot extend to code derived from Jikan. The port into C was contributed by Poyrik (pull request #25, "Battery menu:
// Show Time Until Full").
//
// The estimate: the time to full is the sum, over every percent still to charge, of how long that one percent took on earlier charges (learned here
// as the iPad charges: MSBDEstLearn), and where a percent has no history yet, the live rate -- the charge still missing over the current going in
// (MSBDEstLiveSecondsPerPercent). The percent under way counts only for the part of it still left. Times are seconds of a clock that keeps counting
// while the iPad sleeps (the caller's: statusbar/MSBDSystemMenus.m DMBattEstClock, mach_continuous_time), so a percent charged while locked is
// learned at its real length.
#pragma once
#include <math.h>
#include <stdio.h>
#include <string.h>

#define MSBD_EST_ALPHA 0.3          // (a new sample's weight in a percent's learned time)
#define MSBD_EST_MIN_SAMPLE 5.0     // (a percent faster than this, or slower than MSBD_EST_MAX_SAMPLE, is a jump or a pause: not learned)
#define MSBD_EST_MAX_SAMPLE 7200.0
#define MSBD_EST_FENCE 2.5          // (once a percent has 3 samples, a new one is held within 1/2.5 .. 2.5 times what it learned, as Jikan fences outliers)
#define MSBD_EST_MAX_COUNT 1000000

typedef struct {
    double secs[100];   // secs[p]: how long p% -> p+1% took (0: never seen)
    int count[100];
} MSBDEstHistory;

// The live rate (Jikan's liveSecondsPerPercent): rawMax, rawCur in mAh, amps in mA (its sign ignored), soc in percent. NAN: not known.
static inline double MSBDEstLiveSecondsPerPercent(double rawMax, double rawCur, double amps, double soc) {
    amps = fabs(amps);
    if (!(isfinite(rawMax) && isfinite(rawCur) && rawMax > rawCur && rawCur >= 0 && isfinite(amps) && amps > 0 && soc < 100)) return NAN;
    return ((rawMax - rawCur) / (100.0 - soc)) / amps * 3600.0;
}

// Seconds until `target`% (1..100) from soc (may be fractional); NAN when neither history nor the live rate covers every percent left.
static inline double MSBDEstSecondsTo(const MSBDEstHistory *h, double soc, double live, int target) {
    if (!(soc >= 0) || target < 1 || target > 100 || soc >= target) return NAN;
    double total = 0;
    for (int p = (int)floor(soc); p < target; p++) {
        double frac = p + 1.0 - (soc > p ? soc : p);
        double s = h && h->count[p] > 0 && h->secs[p] > 0 ? h->secs[p] : live;
        if (!(isfinite(s) && s > 0)) return NAN;
        total += s * frac;
    }
    return total > 0 ? total : NAN;
}

// One percent charged: from p% to p+1% in `secs`. 1: learned, 0: thrown away (a jump, a pause, out of range).
static inline int MSBDEstLearn(MSBDEstHistory *h, int p, double secs) {
    if (!h || p < 0 || p > 99 || !isfinite(secs) || secs < MSBD_EST_MIN_SAMPLE || secs > MSBD_EST_MAX_SAMPLE) return 0;
    if (h->count[p] <= 0 || !(h->secs[p] > 0)) { h->secs[p] = secs; h->count[p] = 1; return 1; }
    if (h->count[p] >= 3) {
        double lo = h->secs[p] / MSBD_EST_FENCE, hi = h->secs[p] * MSBD_EST_FENCE;
        if (secs < lo) secs = lo;
        if (secs > hi) secs = hi;
    }
    h->secs[p] = h->secs[p] * (1.0 - MSBD_EST_ALPHA) + secs * MSBD_EST_ALPHA;
    if (h->count[p] < MSBD_EST_MAX_COUNT) h->count[p]++;
    return 1;
}

// A stored percent read back (the history file): taken only as MSBDEstLearn could have left it; anything else is dropped (the percent starts afresh).
static inline int MSBDEstStoredOK(double secs, long count) {
    return isfinite(secs) && secs >= MSBD_EST_MIN_SAMPLE && secs <= MSBD_EST_MAX_SAMPLE && count >= 1 && count <= MSBD_EST_MAX_COUNT;
}

// Following the charge: the percent seen last and when it began (a percent first seen part-way is not timed). Feed it every reading.
typedef struct { int pct; double since; int timed; } MSBDEstTracker;
static inline void MSBDEstTrackerReset(MSBDEstTracker *t) { t->pct = -1; t->since = 0; t->timed = 0; }
// charging: the iPad charges toward its target now (statusbar/MSBDSystemMenus.m: not held, not paused, below the target); now: seconds of a clock
// that counts sleep. Returns 1 when a percent was learned.
static inline int MSBDEstObserve(MSBDEstTracker *t, MSBDEstHistory *h, int charging, int pct, double now) {
    if (!charging || pct < 0 || pct > 100 || !isfinite(now)) { MSBDEstTrackerReset(t); return 0; }
    if (t->pct < 0) { t->pct = pct; t->since = now; t->timed = 0; return 0; }
    if (pct == t->pct) return 0;
    int learned = 0;
    if (pct == t->pct + 1 && t->timed) learned = MSBDEstLearn(h, t->pct, now - t->since);
    t->pct = pct; t->since = now; t->timed = pct > 0;   // (from here on a whole percent is watched)
    return learned;
}

// The menu's words: "2 hours 5 minutes until 100%", "1 hour until 80%", "45 minutes until 100%", "Less than a minute until 100%". 0: no line.
static inline int MSBDEstLine(double secs, int target, char *buf, size_t n) {
    if (!(isfinite(secs) && secs > 0) || secs > 7 * 86400.0) return 0;
    long mins = lround(secs / 60.0);
    if (mins < 1) { snprintf(buf, n, "Less than a minute until %d%%", target); return 1; }
    long hrs = mins / 60; mins %= 60;
    char hp[32] = "", mp[32] = "";
    if (hrs > 0) snprintf(hp, sizeof hp, "%ld hour%s", hrs, hrs == 1 ? "" : "s");
    if (mins > 0) snprintf(mp, sizeof mp, "%ld minute%s", mins, mins == 1 ? "" : "s");
    snprintf(buf, n, "%s%s%s until %d%%", hp, (hrs > 0 && mins > 0) ? " " : "", mp, target);
    return 1;
}
