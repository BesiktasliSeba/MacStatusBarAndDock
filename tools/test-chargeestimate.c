// test-chargeestimate.c -- the battery menu's time until full (1.8.9.6): common/ChargeEstimate.h (Jikan's estimator as ported
// by Poyrik, PR #25) and common/ChargeEstimateTarget.h (when the line shows, and until what; 1.9.1: "Not Charging" in its place while iPad is
// plugged in and not gaining). tools/test-chargeestimate.sh builds it with -std=c11 -O2 -Wall -Wextra -Werror -Wpedantic and under
// AddressSanitizer + UndefinedBehaviorSanitizer.
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <math.h>
#include "ChargeEstimate.h"
#include "ChargeEstimateTarget.h"
#include "BatteryMenu.h"   // (the job's line and its hold, as the menu says them: the menu model below)

static int fails = 0, checks = 0;
#define CHECK(c, what) do { checks++; if (!(c)) { printf("FAIL  %s\n", what); fails++; } } while (0)
static int line(double s, int target, const char *want) {
    char b[96] = "";
    int r = MSBDEstLine(s, target, b, sizeof b);
    if (!want) return !r;
    return r && !strcmp(b, want);
}
// a reading while charging well: charge going in (gain 1), the flag 1, 72 s a percent
static int obs(MSBDEstTracker *t, MSBDEstHistory *h, int open, int pct, double now) { return MSBDEstObserve(t, h, open, 1, 1, 72, pct, now); }

// ---- the battery menu as statusbar/MSBDSystemMenus.m builds it (DMBattMenuItems: the reason, the target, DMBattEstSlot, the job's line) and the
// power sources' note (DMBattEstSeen), on a battery as given: the level, the charging flag, the current (mA, + into the battery)
typedef struct {
    MSBDEstHistory h; MSBDEstTracker t; MSBDBattWhyClock wc; uint64_t word;
    int kind;                 // the estimate's place at the last menu built: kMSBDEstSlot...
    char slot[96], job[96];   // what it said; the line under the power source ("" none)
    int shown, changes, notCharging, times, jobHidden; char last[96];
} Menu;
static void MenuInit(Menu *m, uint64_t word) { memset(m, 0, sizeof *m); MSBDEstTrackerReset(&m->t); m->word = word; strcpy(m->last, "?"); }
static double Live(int amp, int pct) { return amp > 0 ? MSBDEstLiveSecondsPerPercent(7500, 7500 * pct / 100.0, amp, pct) : NAN; }
static void Note(Menu *m, double now, int pct, int flag) {   // (closed: the level and the flag only, no reason, no current)
    int target = MSBDEstTarget(1, 1, 1, pct, kMSBDWhyNone, MSBDBattOurHold(m->word), m->word);
    MSBDEstObserve(&m->t, &m->h, target > 0, MSBDEstGain(0, 0, flag), flag, NAN, pct, now);
    MSBDBattWhyTick(&m->wc, now, !flag, -1);
}
static void Open(Menu *m, double now, int pct, int flag, int amp) {   // (the menu built: the reason, the current)
    MSBDBattWhyOurs(&m->wc, now, MSBDBattOurHold(m->word));
    MSBDBattWhyTick(&m->wc, now, !flag, !flag && pct < 95 ? amp <= MSBD_WHY_DRAIN_MA : -1);
    MSBDBattWhyIn in = { .onAdapter = 1, .charging = flag, .ampKnown = 1, .amp = amp, .full = 0, .soc = pct, .ext = 1, .raw = 1, .watts = 7, .ncrKnown = 1,
                         .ncr = 0, .inhibit = 0, .tempKnown = 0, .pmu = 0, .obc = -1 };
    MSBDBattWhyTimes(&m->wc, now, &in);
    int why = MSBDBattWhyDecide(in), target = MSBDEstTarget(1, 1, 1, pct, why, MSBDBattOurHold(m->word), m->word), gain = MSBDEstGain(1, amp, flag);
    double live = target > 0 ? Live(amp, pct) : NAN;
    MSBDEstObserve(&m->t, &m->h, target > 0, gain, flag, live, pct, now);
    m->slot[0] = 0; m->job[0] = 0;
    m->kind = MSBDEstSlotLine(&m->h, &m->t, pct, live, target, m->slot, sizeof m->slot);
    if (!m->kind) m->slot[0] = 0;
    char j[96] = "";
    if (MSBDBattMenuLine(m->word, pct, why, in.watts, j, sizeof j)) { if (MSBDEstJobLineStays(m->kind, m->word)) strcpy(m->job, j); else m->jobHidden++; }
    if (m->kind) m->shown++;
    if (m->kind == kMSBDEstSlotNotCharging) m->notCharging++;
    if (m->kind == kMSBDEstSlotTime) m->times++;
    if (strcmp(m->last, "?") && strcmp(m->last, m->slot)) m->changes++;
    strcpy(m->last, m->slot);
}
// ... the same with a current that cannot be read (no current, no live rate, no reason from the service)
static void OpenBlind(Menu *m, double now, int pct, int flag) {
    int target = MSBDEstTarget(1, 1, 1, pct, kMSBDWhyNone, MSBDBattOurHold(m->word), m->word);
    MSBDEstObserve(&m->t, &m->h, target > 0, MSBDEstGain(0, 0, flag), flag, NAN, pct, now);
    m->slot[0] = 0; m->job[0] = 0;
    m->kind = MSBDEstSlotLine(&m->h, &m->t, pct, NAN, target, m->slot, sizeof m->slot);
    char j[96] = "";
    if (MSBDBattMenuLine(m->word, pct, kMSBDWhyNone, 0, j, sizeof j) && MSBDEstJobLineStays(m->kind, m->word)) strcpy(m->job, j);
    if (m->kind) m->shown++;
    if (m->kind == kMSBDEstSlotNotCharging) m->notCharging++;
    if (m->kind == kMSBDEstSlotTime) m->times++;
    if (strcmp(m->last, "?") && strcmp(m->last, m->slot)) m->changes++;
    strcpy(m->last, m->slot);
}
static int learnedAny(const MSBDEstHistory *a, const MSBDEstHistory *b) { return memcmp(a, b, sizeof *a) != 0; }
// a percent of a 7500 mAh battery at 1500 mA: 50 mAh -> 120 s
static void History(MSBDEstHistory *h, int from, int to) { for (int p = from; p < to; p++) MSBDEstLearn(h, p, 300); }
// KT's 19 Dec (iPadOS 15.6.1, 7 W, heavy work; the lab's battery watch): plugged in at 37 %, Charge Limit 80 % charging, the flag flipping (mostly 1),
// the current -24 .. -464 mA, the level flat (and once a percent down and back). Menu open from minute 3 (3 s refreshes), notes between.
static void KT19Dec(Menu *m, double from, double to, int dip) {
    unsigned x = 12345;
    for (double now = from; now < to; now += 3) {
        x = x * 1103515245u + 12345u;
        int flag = now > from && (x >> 16) % 5 != 0;   // (1 four times in five; 0 at the plug-in, as the charger starts)
        int amp = -24 - (int)((x >> 8) % 441);
        int pct = dip && now >= from + 120 && now < from + 240 ? 36 : 37;
        if (((int)now / 3) % 7 == 0) Note(m, now, pct, flag);
        if (now >= 180) Open(m, now, pct, flag, amp);
    }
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

    // the watch: whole percents only, a hold never learned
    MSBDEstHistory g; memset(&g, 0, sizeof g); MSBDEstTracker t; MSBDEstTrackerReset(&t);
    CHECK(!obs(&t, &g, 1, 40, 0), "first reading: nothing timed");
    CHECK(!obs(&t, &g, 1, 41, 30) && g.count[40] == 0, "a percent first seen part-way is not learned");
    CHECK(obs(&t, &g, 1, 42, 120) && g.secs[41] == 90, "a whole percent is learned");
    CHECK(!obs(&t, &g, 0, 42, 130) && t.pct == -1, "the estimate's place closed (unplugged, held, a reason, at the target): the watch starts over");
    obs(&t, &g, 1, 42, 200); CHECK(!obs(&t, &g, 1, 44, 300) && g.count[43] == 0, "a jump of two is not learned");
    CHECK(!obs(&t, &g, 1, 45, NAN) && t.pct == -1, "a clock not known: the watch starts over");
    // a percent charged while the iPad sleeps (1.8.9.6, review point 1): the caller's clock keeps counting through sleep, so 41 -> 42 over a 30 minute
    // sleep is learned as 30 minutes (PR #25's CACurrentMediaTime stopped: it saw only the seconds awake)
    MSBDEstHistory z; memset(&z, 0, sizeof z); MSBDEstTrackerReset(&t);
    obs(&t, &z, 1, 40, 1000); obs(&t, &z, 1, 41, 1100);
    CHECK(obs(&t, &z, 1, 42, 1100 + 1800) && fabs(z.secs[41] - 1800) < 1e-9, "a percent across 30 minutes of sleep: learned as 30 minutes");
    // a hold in the middle: 60 -> (held 2 hours) -> 61 is never learned
    MSBDEstTrackerReset(&t); memset(&z, 0, sizeof z);
    obs(&t, &z, 1, 59, 0); obs(&t, &z, 1, 60, 60); obs(&t, &z, 0, 60, 120);
    obs(&t, &z, 1, 60, 7300);
    CHECK(!obs(&t, &z, 1, 61, 7400) && z.count[60] == 0, "the percent a hold interrupted is not learned");

    // the history read back: only what MSBDEstLearn could have left
    CHECK(MSBDEstStoredOK(90, 1) && MSBDEstStoredOK(5, 1000000) && MSBDEstStoredOK(7200, 3), "stored percents as learned: taken");
    CHECK(!MSBDEstStoredOK(0, 1) && !MSBDEstStoredOK(4.9, 1) && !MSBDEstStoredOK(7200.5, 1) && !MSBDEstStoredOK(NAN, 1) && !MSBDEstStoredOK(INFINITY, 1), "times out of range: dropped");
    CHECK(!MSBDEstStoredOK(90, 0) && !MSBDEstStoredOK(90, -3) && !MSBDEstStoredOK(90, 1000001), "counts out of range: dropped");

    // when the line shows, and until what (common/ChargeEstimateTarget.h)
    uint64_t none = 0, charging80 = MSBDChargeStateWord(kMSBDChargeStateCharging, 80, 1), charging95 = MSBDChargeStateWord(kMSBDChargeStateCharging, 95, 1);
    uint64_t toFull = MSBDChargeStateWord(kMSBDChargeStateToFull, 80, 1), monthly = MSBDChargeStateWord(kMSBDChargeStateMonthlyFull, 80, 1);
    uint64_t chargingOff = MSBDChargeStateWord(kMSBDChargeStateCharging, kMSBDChargeLimitOff, 1), onHold80 = MSBDChargeStateWord(kMSBDChargeStateOnHold, 80, 1);
    uint64_t cantHold = MSBDChargeStateWord(kMSBDChargeStateCantHold, 80, 1), comingDown = MSBDChargeStateWord(kMSBDChargeStateComingDown, 80, 1);
    CHECK(MSBDEstTarget(1, 1, 1, 50, 0, 0, none) == 100, "on the adapter, no Charge Limit: until 100%");
    CHECK(MSBDEstTarget(0, 1, 1, 50, 0, 0, none) == 0, "switched off: no line, nothing timed");
    CHECK(MSBDEstTarget(1, 0, 1, 50, 0, 0, none) == 0 && MSBDEstTarget(1, 1, 0, 50, 0, 0, none) == 0, "level not known, or off the adapter: no line");
    CHECK(MSBDEstTarget(1, 1, 1, 50, 0, 0, charging80) == 80 && MSBDEstTarget(1, 1, 1, 50, 0, 0, charging95) == 95, "charging to the Charge Limit: until the limit");
    CHECK(MSBDEstTarget(1, 1, 1, 50, 0, 0, toFull) == 100 && MSBDEstTarget(1, 1, 1, 50, 0, 0, monthly) == 100, "Charge to Full Now, the monthly full charge: until 100%");
    CHECK(MSBDEstTarget(1, 1, 1, 50, 0, 0, chargingOff) == 100, "the job running with no limit: until 100%");
    CHECK(MSBDEstTarget(1, 1, 1, 80, 0, 0, charging80) == 0 && MSBDEstTarget(1, 1, 1, 100, 0, 0, none) == 0, "at the target: no line");
    for (int why = 1; why <= 8; why++) CHECK(MSBDEstTarget(1, 1, 1, 50, why, 0, none) == 0, "a reason why the iPad is not charging (held by iPadOS, too warm...): no line");
    CHECK(MSBDEstTarget(1, 1, 1, 50, 0, 1, charging80) == 0 && MSBDEstTarget(1, 1, 1, 90, 0, MSBDBattOurHold(comingDown), comingDown) == 0
          && MSBDEstTarget(1, 1, 1, 80, 0, MSBDBattOurHold(onHold80), onHold80) == 0, "the Charge Limit's own hold or coming down: no line");
    CHECK(MSBDEstTarget(1, 1, 1, -1, 0, 0, none) == 0, "a level not known as a number: no line");

    // ---- 1.9.1: plugged in and not gaining (KT 19 Dec: "time until full on battery menu keeps disappearing")
    CHECK(MSBD_EST_PAUSE_GRACE == MSBD_WHY_WAIT && MSBD_EST_IN_MA == -MSBD_WHY_DRAIN_MA, "the grace and the band are the battery menu's own (3 minutes before \"Not Charging\", 100 mA)");
    CHECK(MSBDEstGain(1, 2400, 0) == 1 && MSBDEstGain(1, 101, 1) == 1, "charge going in: over 100 mA, whatever the flag says");
    CHECK(MSBDEstGain(1, -200, 1) == 0 && MSBDEstGain(1, 0, 1) == 0, "the current at or below 0: no charge going in, even with the flag 1 (KT's 19 Dec)");
    CHECK(MSBDEstGain(1, 60, 0) == -1 && MSBDEstGain(0, 0, 1) == -1 && MSBDEstGain(0, 0, 0) == 0, "a trickle, or the flag alone: 1 says nothing, 0 says none");
    char b[96];
    CHECK(MSBDEstSlotLine(&g, NULL, 50, 72, 100, b, sizeof b) == kMSBDEstSlotNone && MSBDEstSlotLine(&g, &t, 50, 72, 100, NULL, 9) == kMSBDEstSlotNone, "no watch or no buffer: nothing");
    CHECK(MSBDEstJobLineStays(kMSBDEstSlotNotCharging, charging80) == 0 && MSBDEstJobLineStays(kMSBDEstSlotNotCharging, toFull) == 0 && MSBDEstJobLineStays(kMSBDEstSlotNotCharging, monthly) == 0,
          "\"Not Charging\" in the estimate's place: no \"Charging to 80%\" (or to 100%) under it");
    CHECK(MSBDEstJobLineStays(kMSBDEstSlotNotCharging, cantHold) && MSBDEstJobLineStays(kMSBDEstSlotNotCharging, onHold80) && MSBDEstJobLineStays(kMSBDEstSlotTime, charging80)
          && MSBDEstJobLineStays(kMSBDEstSlotNone, charging80) && MSBDEstJobLineStays(kMSBDEstSlotNotCharging, none), "... every other line stays (\"Charging Can't Be Paused\", a hold's, with a time)");

    // KT's case, the history learned on daily charges (37-79 %): before 1.9.1 the line came and went with the flag
    Menu m; MenuInit(&m, charging80); History(&m.h, 37, 80);
    MSBDEstHistory before = m.h;
    KT19Dec(&m, 0, 900, 0);
    CHECK(m.shown == m.notCharging + m.times && m.shown == 240, "KT 19 Dec (learned history): the estimate's place never empty with the menu open (12 minutes)");
    CHECK(m.changes == 0 && m.notCharging == 240 && !strcmp(m.slot, "Not Charging"), "  ... \"Not Charging\" from the first frame, steady (no flicker: the flag flipping and the current changing say nothing new)");
    CHECK(m.jobHidden == 240 && m.job[0] == 0, "  ... and no \"Charging to 80%\" under it");
    CHECK(!learnedAny(&before, &m.h), "  ... nothing learned");
    // ... with only 50-79 % learned (the live rate needed below 50 %, and none while the current is negative)
    MenuInit(&m, charging80); History(&m.h, 50, 80); before = m.h;
    KT19Dec(&m, 0, 900, 0);
    CHECK(m.changes == 0 && m.notCharging == 240 && !learnedAny(&before, &m.h), "KT 19 Dec (partial history): \"Not Charging\" steady too, nothing learned");
    // ... with a percent down and back up (36 % for 2 minutes)
    MenuInit(&m, charging80); History(&m.h, 37, 80); before = m.h;
    KT19Dec(&m, 0, 900, 1);
    CHECK(m.changes == 0 && m.notCharging == 240 && !learnedAny(&before, &m.h), "KT 19 Dec (a percent down and back): steady, nothing learned from the fall or the way back");
    // the load lifts: charge goes in, the level passes the highest it reached (37 %): the estimate comes back, the next whole percent is learned
    Open(&m, 903, 37, 1, 1500);
    CHECK(m.kind == kMSBDEstSlotNotCharging, "charge going in again, the level still at 37 %: still \"Not Charging\" (it returns only when the level really rises)");
    Open(&m, 1020, 38, 1, 1500);
    CHECK(m.kind == kMSBDEstSlotTime && !strcmp(m.job, "Charging to 80%") && m.h.count[37] == before.count[37] && m.h.secs[37] == before.secs[37],
          "  ... 38 %: the time until 80% again, \"Charging to 80%\" under the power source, 37 -> 38 not learned (it began in the stall)");
    Open(&m, 1140, 39, 1, 1500);
    CHECK(m.h.count[38] == before.count[38] + 1, "  ... 38 -> 39 learned (a whole percent with charge going in)");

    // a fresh stall seen first with the menu open (no note before): the time while the 3 minutes run, then "Not Charging", once
    MenuInit(&m, charging80); History(&m.h, 37, 80);
    for (double now = 0; now <= 300; now += 3) Open(&m, now, 60, 1, now < 60 ? 1800 : -300);
    CHECK(m.changes == 1 && m.kind == kMSBDEstSlotNotCharging && m.times == 80 && m.notCharging == 21, "a stall with the menu open: the time, then \"Not Charging\" after 3 minutes of no charge (one change)");
    // the grace: a pause shorter than 3 minutes keeps the line and the percent's timing (learned at its real length); a longer one is not learned
    MenuInit(&m, none); memset(&m.h, 0, sizeof m.h);
    Open(&m, 0, 60, 1, 1500); Open(&m, 30, 61, 1, 1500);
    for (double now = 33; now < 150; now += 3) Open(&m, now, 61, 1, -200);   // (2 minutes of no charge: a game's load spike, the charger's own wait)
    CHECK(m.kind == kMSBDEstSlotTime && m.notCharging == 0, "a 2-minute pause: the time stays (at the last rate with charge going in: no empty place either)");
    Open(&m, 200, 62, 1, 1500);
    CHECK(m.h.count[61] == 1 && fabs(m.h.secs[61] - 170) < 1e-9, "  ... the percent under way learned at its real length (the pause in it)");
    for (double now = 203; now < 420; now += 3) Open(&m, now, 62, 1, -200);   // (3 minutes 37 s)
    CHECK(m.kind == kMSBDEstSlotNotCharging, "a pause of more than 3 minutes: \"Not Charging\"");
    Open(&m, 430, 63, 1, 1500);
    CHECK(m.h.count[62] == 0 && m.kind == kMSBDEstSlotTime, "  ... that percent is not learned; the level rose: the time again");
    // a single reading of no charge in a strong charge: nothing changes (one reading in a load spike is not a stall)
    MenuInit(&m, none); memset(&m.h, 0, sizeof m.h);
    for (double now = 0; now < 120; now += 3) Open(&m, now, 50, 1, ((int)now / 3) % 10 == 5 ? -50 : 2000);
    CHECK(m.changes == 0 && m.times == 40, "a current dipping below 0 now and then while charging: the time stays, never empty (no history: the last rate)");
    // plugged in with the menu open: no current for the first seconds (the charger starting), then 2.4 A: the time at once, never "Not Charging"
    MenuInit(&m, none); memset(&m.h, 0, sizeof m.h);
    Open(&m, 0, 50, 0, 0); Open(&m, 3, 50, 0, 0); Open(&m, 6, 50, 1, 2400);
    for (double now = 9; now < 300; now += 3) Open(&m, now, 50 + (int)(now / 120), 1, 2400);
    CHECK(m.notCharging == 0 && m.kind == kMSBDEstSlotTime, "a plug-in with the menu open: the time once charge goes in, never \"Not Charging\"");
    // ... with the menu closed (the note at the plug-in says the flag 0), opened 4 minutes later while charging slowly
    MenuInit(&m, none); memset(&m.h, 0, sizeof m.h);
    Note(&m, 0, 50, 0); Note(&m, 2, 50, 1);
    Open(&m, 240, 50, 1, 400);
    CHECK(m.kind == kMSBDEstSlotTime, "a plug-in with the menu closed: the time when it opens (the note's flag 0 did not make it \"Not Charging\")");
    // Charge to Full Now at 80 % under the Charge Limit's hold: the battery's own 120 s wait (PostChargeWaitSeconds), then 2 A: never "Not Charging"
    MenuInit(&m, onHold80); memset(&m.h, 0, sizeof m.h);
    for (double now = 0; now < 60; now += 3) Open(&m, now, 80, 0, 0);
    CHECK(m.shown == 0 && !strcmp(m.job, "Charging On Hold at 80%"), "the Charge Limit holding: no line in the estimate's place, its own line under the power source (unchanged)");
    m.word = toFull;
    for (double now = 60; now < 180; now += 3) Open(&m, now, 80, 0, 0);
    for (double now = 180; now < 400; now += 3) Open(&m, now, 80 + (int)((now - 180) / 100), 1, 2000);
    CHECK(m.notCharging == 0 && m.kind == kMSBDEstSlotTime && !strcmp(m.job, "Charging to 100%"), "Charge to Full Now: the battery's 120 s wait is not \"Not Charging\"; then the time until 100%");
    // iPadOS's own hold with the menu closed (the flag 0 for 10 minutes, the level 80 -> 78), then it charges again: the time at once
    MenuInit(&m, none); memset(&m.h, 0, sizeof m.h);
    Note(&m, 0, 80, 1); Note(&m, 10, 80, 0); Note(&m, 200, 79, 0); Note(&m, 500, 78, 0); Note(&m, 550, 77, 0);
    Note(&m, 600, 77, 1); Open(&m, 603, 77, 1, 2000);
    CHECK(m.kind == kMSBDEstSlotTime, "a hold of iPadOS's seen only by notes, the level falling meanwhile: the time when it charges again (the watch waited for the flag)");
    // the flag flipping while it really charges (before 1.9.1 each flip threw the watch away): the time steady, the percents learned
    MenuInit(&m, none); memset(&m.h, 0, sizeof m.h);
    for (double now = 0; now < 600; now += 3) Open(&m, now, 40 + (int)(now / 100), ((int)now / 3) % 6 != 0, 1500);
    CHECK(m.changes > 0 && m.notCharging == 0 && m.times == 200 && m.h.count[41] == 1 && m.h.count[44] == 1, "the flag flipping while charging: the time every frame, the whole percents learned");
    // a percent up with no charge going in (the gauge settling): not a rise, still "Not Charging", nothing learned
    MenuInit(&m, none); memset(&m.h, 0, sizeof m.h);
    for (double now = 0; now < 240; now += 3) Open(&m, now, 37, 1, -200);
    Open(&m, 243, 38, 1, -200); Open(&m, 246, 38, 1, 60); Open(&m, 249, 38, 1, -200);
    CHECK(m.kind == kMSBDEstSlotNotCharging && m.changes == 1 && m.h.count[37] == 0 && m.t.peak == 38, "the level up a percent with no charge going in: still \"Not Charging\", nothing learned");
    // a fall shows at once (no 3-minute wait); back up to where it fell from, with charge going in, is not a rise yet; past it is
    MenuInit(&m, none); memset(&m.h, 0, sizeof m.h);
    Open(&m, 0, 60, 1, 1500); Open(&m, 3, 60, 1, -300); Open(&m, 30, 59, 1, -300);
    CHECK(m.kind == kMSBDEstSlotNotCharging, "the level falls: \"Not Charging\" at once");
    Open(&m, 60, 59, 1, 1500); Open(&m, 150, 60, 1, 1500);
    CHECK(m.kind == kMSBDEstSlotNotCharging && m.h.count[59] == 0, "  ... back to the level it fell from, charge going in: still \"Not Charging\", nothing learned");
    Open(&m, 250, 61, 1, 1500);
    CHECK(m.kind == kMSBDEstSlotTime && m.h.count[60] == 0, "  ... past it: the time again (60 -> 61 not learned: it began below the high)");
    Open(&m, 350, 62, 1, 1500);
    CHECK(m.h.count[61] == 1 && fabs(m.h.secs[61] - 100) < 1e-9, "  ... and the next whole percent learned");
    // the 7 W adapter case of 15 Nov (the flag 0 throughout, the battery giving 800 mA): after 3 minutes the reason under the power source, the
    // estimate's place closed (one line says it, not two)
    MenuInit(&m, charging80); memset(&m.h, 0, sizeof m.h);
    Note(&m, 0, 45, 0);
    for (double now = 3; now < 400; now += 3) Open(&m, now, 45, 0, -800);
    CHECK(m.kind == kMSBDEstSlotNone && !strcmp(m.job, "Not Charging: Power Adapter Too Weak (7 W)"), "the flag 0 for 3 minutes, draining: the reason in its own line, the estimate's place closed");

    // ---- 1.9.5.2: the place is never empty while iPad is on the adapter below the target and no other line says why (KT 24 Dec: iPad charging, no time
    // until full). Two ways to it: the menu opened on a reading of no charge going in, and a current that cannot be read.
    { MSBDEstHistory n; memset(&n, 0, sizeof n);
      CHECK(isnan(MSBDEstPace(&n, 50)) && isnan(MSBDEstPace(NULL, 50)) && isnan(MSBDEstPace(&n, -1)), "the pace: nothing learned, none");
      MSBDEstLearn(&n, 20, 100); MSBDEstLearn(&n, 90, 400);
      CHECK(MSBDEstPace(&n, 30) == 100 && MSBDEstPace(&n, 85.5) == 400 && MSBDEstPace(&n, 55) == 400 && MSBDEstPace(&n, 100) == 400, "the pace: the learned percent nearest to the level, of two as near the one still to come"); }
    // (a) nothing learned, the first look on 0 or a negative current with the flag 1: the words for it, never empty; charge goes in: the time
    MenuInit(&m, none);
    Open(&m, 1000, 60, 1, 0);
    CHECK(m.kind == kMSBDEstSlotCalculating && !strcmp(m.slot, "Calculating Time Until Full\xE2\x80\xA6"), "the first look on a current of 0, nothing learned: \"Calculating Time Until Full\"");
    Open(&m, 1003, 60, 1, -50); Open(&m, 1006, 60, 1, 2000);
    CHECK(m.shown == 3 && m.changes == 1 && m.kind == kMSBDEstSlotTime, "  ... then the time as soon as a reading has charge going in (one change)");
    // ... and it stays at no charge: \"Not Charging\" after the 3 minutes, one change, never empty
    MenuInit(&m, none);
    for (double now = 0; now <= 300; now += 3) Open(&m, now, 60, 1, -300);
    CHECK(m.shown == 101 && m.changes == 1 && m.kind == kMSBDEstSlotNotCharging && m.notCharging == 41, "  ... no charge for 3 minutes: from \"Calculating\" to \"Not Charging\", never empty between");
    // ... something learned on earlier charges, but not every percent left: the time at once, at the pace of the nearest
    MenuInit(&m, none); History(&m.h, 55, 80);
    Open(&m, 0, 60, 1, -50);
    CHECK(m.kind == kMSBDEstSlotTime && !strcmp(m.slot, "3 hours 20 minutes until 100%"), "the first look on no charge, 55-79 % learned: the time at the learned pace (40 percents of 5 minutes)");
    // (b) the current cannot be read (the flag 1, no current, no live rate), nothing learned: the words; a whole percent timed: the time
    MenuInit(&m, none);
    for (double now = 0; now < 900; now += 3) OpenBlind(&m, now, 60 + (int)(now / 240), 1);
    CHECK(m.shown == 300 && m.kind == kMSBDEstSlotTime && m.changes >= 1 && m.notCharging == 0 && m.times == 140, "the current not readable: \"Calculating\" until one whole percent was timed, then the time; never empty");
    CHECK(!strcmp(m.slot, "2 hours 28 minutes until 100%"), "  ... at the pace of that percent (37 percents of 4 minutes)");
    MenuInit(&m, charging80);
    OpenBlind(&m, 0, 60, 1);
    CHECK(!strcmp(m.slot, "Calculating Time Until 80%\xE2\x80\xA6") && !strcmp(m.job, "Charging to 80%"), "  ... charging to the Charge Limit: until 80%, and the job's line stays under it");
    // a rate that is no estimate (over a week): the words, not an empty place
    MenuInit(&m, none); Open(&m, 0, 5, 1, 1);
    CHECK(m.kind == kMSBDEstSlotCalculating, "a current of 1 mA: no time from it, and not empty");
    // the flag 0 with no reason to be had (the service not read): not \"Calculating\" for ever
    MenuInit(&m, none);
    for (double now = 0; now <= 420; now += 3) OpenBlind(&m, now, 60, 0);
    CHECK(m.shown == 141 && m.changes == 1 && m.kind == kMSBDEstSlotNotCharging, "the flag 0 and no reason known: \"Not Charging\" in the end");
    OpenBlind(&m, 423, 60, 1);
    CHECK(m.kind == kMSBDEstSlotCalculating, "  ... and gone at once when the flag says it charges");
    // ... but the flag 0 while 2 A go in: the time all along
    MenuInit(&m, none);
    for (double now = 0; now <= 420; now += 3) Open(&m, now, 60, 0, 2000);
    CHECK(m.times == 141 && m.changes == 0, "the flag 0 for 7 minutes while 2 A go in: the time all along");
    // still empty where it has to be: off, the target reached, a hold, a reason
    MSBDEstTrackerReset(&t); b[0] = 0;
    CHECK(MSBDEstSlotLine(&z, &t, 80, 72, 0, b, sizeof b) == kMSBDEstSlotNone && b[0] == 0, "the place closed: still nothing");

    printf("%s  test-chargeestimate.c (%d/%d checks)\n", fails ? "FAIL" : "PASS", checks - fails, checks);
    return fails ? 1 : 0;
}
