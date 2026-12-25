// ChargeEstimate.h -- how long until the battery is full (or at the Charge Limit), for the battery menu's "1 hour 20 minutes until 100%" line
// (statusbar/MSBDSystemMenus.m, with Settings > Status Bar > Battery Menu), in plain C (tools/test-chargeestimate.sh).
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
// Plugged in and not gaining (1.9.1, KT 19 Dec: the line "keeps disappearing" on a 7 W adapter while iPad used more than it gave): the iPad's own
// charging flag (IsCharging) reads 1 while the current is negative and the level stands still, and it flips; so the watch goes by the current
// and the level. Charge going in: over 100 mA, the same band the battery menu's reasons and the Charge Limit's job use (common/ChargeWhy.h
// MSBDBattWhyCharging). No charge going in for 3 minutes -- the wait common/ChargeWhy.h gives before it says "Not Charging" (MSBD_WHY_WAIT: a
// charger starting after a plug-in, the battery's own 120 s wait after a hold or cut ends), so neither shows as not charging -- or the level
// falling: the estimate's place says so, until the level passes the highest it reached with charge going in. A pause shorter than that keeps
// the percent under way timed; a longer one, or a fall, is never learned.
#define MSBD_EST_IN_MA 100
#define MSBD_EST_PAUSE_GRACE 180.0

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

// The pace learned nearest to the level (seconds a percent; of two as near, the one still to come): the rate where nothing gives a better one -- the
// current not to be read, or no reading yet with charge going in (1.9.5.2). NAN: no percent learned.
static inline double MSBDEstPace(const MSBDEstHistory *h, double soc) {
    if (!h || !(soc >= 0) || soc > 100) return NAN;
    int at = (int)floor(soc);
    for (int d = 0; d <= 100; d++) {
        for (int side = 1; side >= -1; side -= 2) {
            int p = at + side * d;
            if (p >= 0 && p < 100 && h->count[p] > 0 && h->secs[p] > 0) return h->secs[p];
        }
    }
    return NAN;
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

// Charge going into the battery at a reading: 1 in (over MSBD_EST_IN_MA), 0 none (the current at or below 0; where the current is not read, the
// charging flag 0), -1 not known (a trickle up to 100 mA; the flag 1 without the current, as it reads 1 while the battery gives charge out).
static inline int MSBDEstGain(int ampKnown, int amp, int charging) {
    if (ampKnown) return amp > MSBD_EST_IN_MA ? 1 : amp <= 0 ? 0 : -1;
    return charging ? -1 : 0;
}

// Following the charge: the percent seen last and when it was first seen (a percent first seen part-way is not timed), the highest percent of
// this watch, whether iPad is plugged in and not gaining (noGain: the estimate's place says so), since when no charge has gone in (dry), since
// when the charging flag has read 0 at every reading (off), and the live rate at the last reading with charge going in (rate: the estimate holds
// it through a reading of no charge). Feed it every reading.
typedef struct {
    int pct; double since; int timed;   // (the percent seen last; when it was first seen; 1: seen from its start, its whole length watched)
    int peak;                           // (the highest percent of this watch)
    int noGain;                         // (1: plugged in and not gaining, until the level passes peak with charge going in)
    int dry; double drySince;           // (1: a reading said no charge goes in, and none since drySince said it does)
    int off; double offSince;           // (1: the charging flag has read 0 at every reading since offSince; kept when the watch starts over)
    double rate;                        // (seconds a percent at the last reading with charge going in; 0: none in this watch)
    int opened; double openSince;       // (1: the place open at every reading since openSince; kept when the watch waits for the flag)
} MSBDEstTracker;
#define MSBD_EST_TRACKER_INIT { -1, 0, 0, -1, 0, 0, 0, 0, 0, 0, 0, 0 }
static inline void MSBDEstTrackerReset(MSBDEstTracker *t) { MSBDEstTracker z = MSBD_EST_TRACKER_INIT; *t = z; }
// open: the estimate's place is open (common/ChargeEstimateTarget.h MSBDEstTarget: on the adapter below the target, no reason why iPad is not
// charging, no hold of the Charge Limit's); gain: MSBDEstGain of this reading; charging: the charging flag; live: this reading's live rate (NAN
// not read); now: seconds of a clock that counts sleep. Closed, the watch starts over. The flag 0 for MSBD_EST_PAUSE_GRACE without a break: a
// reason why iPad is not charging may apply (held by iPadOS, too warm: common/ChargeWhy.h, read only with the menu built), so the watch waits
// for the flag; the place open for as long too (no reason was named) and no charge going in: it says not gaining until the flag is back (1.9.5.2). Returns 1 when a percent
// was learned.
static inline int MSBDEstObserve(MSBDEstTracker *t, MSBDEstHistory *h, int open, int gain, int charging, double live, int pct, double now) {
    if (!isfinite(now)) { MSBDEstTrackerReset(t); return 0; }
    if (charging) t->off = 0;
    else if (!t->off) { t->off = 1; t->offSince = now; }
    if (!open) t->opened = 0;
    else if (!t->opened) { t->opened = 1; t->openSince = now; }
    if (!open || pct < 0 || pct > 100 || (t->off && now - t->offSince >= MSBD_EST_PAUSE_GRACE)) {
        int off = t->off, opened = t->opened; double offSince = t->offSince, openSince = t->openSince;
        MSBDEstTrackerReset(t); t->off = off; t->offSince = offSince;
        t->opened = opened; t->openSince = openSince;
        t->noGain = gain == 0 && off && opened && now - offSince >= MSBD_EST_PAUSE_GRACE && now - openSince >= MSBD_EST_PAUSE_GRACE;
        return 0;
    }
    if (gain == 1) { t->dry = 0; if (isfinite(live) && live > 0) t->rate = live; }
    else if (gain == 0 && !t->dry) { t->dry = 1; t->drySince = now; }
    if (t->pct < 0) { t->pct = pct; t->since = now; t->timed = 0; t->peak = pct; t->noGain = 0; return 0; }
    if (t->dry && now - t->drySince >= MSBD_EST_PAUSE_GRACE) {   // (no charge in for 3 minutes: the percent under way is not learned)
        t->timed = 0;
        if (gain == 0) t->noGain = 1;   // (... and with this reading saying so too: not gaining)
    }
    if (pct == t->pct) return 0;
    int learned = 0;
    if (pct < t->pct) { t->noGain = 1; t->timed = 0; }   // (a fall: not gaining; nothing of it learned)
    else if (pct > t->peak && gain != 0) {           // (a real rise: past the highest of this watch, charge going in)
        if (pct == t->pct + 1 && t->timed) learned = MSBDEstLearn(h, t->pct, now - t->since);
        t->noGain = 0; t->dry = 0; t->peak = pct; t->timed = pct > 0;   // (from here on a whole percent is watched)
    } else {                                         // (back up after a fall, or up with no charge going in: not timed)
        t->timed = 0;
        if (pct > t->peak) t->peak = pct;
    }
    t->pct = pct; t->since = now;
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
