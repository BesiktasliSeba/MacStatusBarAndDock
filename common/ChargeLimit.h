// ChargeLimit.h -- MacStatusBar&Dock's Charge Limit (1.7.8 item 5, plans/battery-charging.md): what the root helper chargehelper/ (msbdcharge, launchd
// job com.besiktasliseba.chargelimit) does with the battery while the iPad is on power. Shared by the helper, the Battery Health page's Charging
// group (macsettings/BatteryHealth.x) and the menu bar's battery (statusbar/), and tested on the Mac (tools/test-chargelimit.c). Plain C.
//
// The limit is Settings' "Charge Limit" (80, 85, 90, 95 %; 100 or none = off). On power, below the limit: iPadOS charges as always (the helper keeps
// the iPad from idle sleep meanwhile, or it would charge on past the limit while the helper sleeps). At the limit, or a percent or two over it:
// charging is held there -- the battery idles, the adapter powers the iPad (a hold, not a discharge) -- until the battery is 5 % under it
// (Apple's own band on the iPads that have the limit: stop at 80, resume at 75). Further above the limit on power (it was full when the limit was
// set, or after a full charge): with coming down on (MSBD_CHARGE_COMEDOWN_KEY, on unless switched off), the adapter is cut so the iPad runs from
// its battery down to the limit, kept awake meanwhile (asleep it would take days), then the hold; with it off, held where it is. The end of a cut
// looks like plugging in to iPadOS (A12Z: the Lock Screen lit for ~9 s), so a small overshoot is held, not cut. "Charge to Full Now" lets it
// charge to 100 % until the cable comes out; with coming down on, so does a monthly full charge (Apple's limit charges to 100 % now and then, to
// keep the battery reading accurate), which comes back down after an hour at full. Off the cable, with the limit off, and whenever the tweak is
// not meant to run: nothing held, iPadOS's own charging.
#pragma once
// (common/Texts.h: a translation, only in the parts Settings loads; everywhere else the text itself)
#ifndef TXC8
#define TXC8(english) (english)
#endif
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include "ChargeWhy.h"   // (why iPad is not charging on the adapter: the job publishes it in its state word, bits 18-31)

#ifndef MSBD_CHARGE_WEAK_SLEEP_SHIPPED
#define MSBD_CHARGE_WEAK_SLEEP_SHIPPED 1
#endif

#define MSBD_CHARGE_DOMAIN "com.besiktasliseba.macstatusbar"         // (Settings writes it as mobile; the helper reads it as mobile)
#define MSBD_CHARGE_LIMIT_KEY "chargeLimit"                             // 80 / 85 / 90 / 95; 100 or missing = off
#define MSBD_CHARGE_COMEDOWN_KEY "chargeComeDown"                       // YES: above the limit on power, come down to it; NO: held where it is
#define MSBD_CHARGE_ADAPTER_KEY "chargeRunOnAdapter"                    // YES: Run on Power Adapter (MSBDChargeAdapterLimit); missing = off
#define MSBD_CHARGE_PREFS_CHANGED "com.besiktasliseba.macstatusbar/prefsChanged"
#define MSBD_CHARGE_STATE "com.besiktasliseba.chargelimit.state"       // the helper's state for the bar and Settings (notify state word, below)
#define MSBD_CHARGE_FULL_NOW "com.besiktasliseba.chargelimit.fullnow"  // Settings -> helper: Charge to Full Now (until the cable comes out)
#define MSBD_CHARGE_FULL_CANCEL "com.besiktasliseba.chargelimit.fullcancel"   // Settings -> helper: back to the limit
#define MSBD_CHARGE_CUT_ENDING "com.besiktasliseba.chargelimit.cutending"  // helper -> SpringBoard: our adapter cut is let go now (iPadOS will take the
                                                                           // power coming back for a new connection: SpringBoard keeps it quiet)
#define MSBD_CHARGE_STOP "com.besiktasliseba.chargelimit.stop"         // the package -> helper (msbdcharge --stop, the prerm): let go of everything
                                                                       // now, you are about to be stopped (MSBDChargeStopping)
#if DEBUG
#define MSBD_CHARGE_TEST_LIMIT_KEY "chargeTestLimit"                   // debug builds: any limit 1-99, so a hold can be tried at any charge
#endif

enum { kMSBDChargeLimitOff = 100 };
// Coming down to the limit is on unless switched off (each end of a cut looks like plugging in to iPadOS -- the charging chime, the Lock Screen
// lit for ~9 s on the A12Z -- until SpringBoard hides it; accepted for that). Off: above the limit on power, charging is held where the battery
// is, and there is no monthly full charge (nothing would bring it back down).
enum { kMSBDChargeComeDownDefault = 1 };
// What the helper does now: nothing held (iPadOS charges), hold (charging stopped, the adapter powers the iPad), or down (the adapter cut: the
// iPad runs from its battery while plugged in).
enum { kMSBDChargeAllow = 0, kMSBDChargeHold = 1, kMSBDChargeDown = 2 };
// What the bar and Settings show (bits 0-7 of the state word): limit off or not on power; charging to the limit; on hold at the limit; coming
// down to it; charging to full for Charge to Full Now (until unplugged); not running (a start loop or the tweak not meant to run); charging to
// full for the monthly full charge (an hour at full, then back down: the helper's own, MSBDChargeDecide answers ToFull for both); charging can't
// be paused (the hold lets charge in on this iPad with this adapter, MSBDChargeLeverCheck: iPadOS charges as always until the cable comes out);
// 1.8.9.8: using the battery because the power source is unstable (MSBDChargeIn unstable: down to MSBDChargeUnstableFloor of the limit, then charging
// back to the limit and held there).
enum { kMSBDChargeStateOff = 0, kMSBDChargeStateCharging = 1, kMSBDChargeStateOnHold = 2, kMSBDChargeStateComingDown = 3, kMSBDChargeStateToFull = 4,
       kMSBDChargeStateStopped = 5, kMSBDChargeStateMonthlyFull = 6, kMSBDChargeStateCantHold = 7, kMSBDChargeStateUnstable = 8 };

static inline int MSBDChargeLimitOn(int limit) { return limit >= 1 && limit < kMSBDChargeLimitOff; }
// The limit as stored: 80, 85, 90 or 95 (Apple's steps, iOS 18 / macOS 26); anything else is off (a debug build's test limit goes through
// MSBDChargeTestLimit instead).
static inline int MSBDChargeLimitFromPref(int stored) {
    return stored == 80 || stored == 85 || stored == 90 || stored == 95 ? stored : kMSBDChargeLimitOff;
}
static inline int MSBDChargeTestLimit(int stored) { return stored >= 1 && stored <= 99 ? stored : 0; }
// The battery level as 0-100 %, scaled where the battery service reports raw mAh (MaxCapacity > 0 and not 100, as statusbar/BatteryMenu.h scales it).
static inline int MSBDChargePercentFromCapacity(int cur, int max) {
    if (cur < 0) return -1;
    if (max > 0 && max != 100) {
        long long p = (100LL * cur + max / 2) / max;
        return p < 0 ? 0 : p > 100 ? 100 : (int)p;
    }
    return cur;
}

// The state word (notify state): bits 0-7 the state, 8-15 the limit (100 = off), bit 16 on power, bit 17 the helper is running; 1.8.8.1: bits
// 18-21 why iPad is not charging on the adapter and 24-31 the adapter's watts with it (common/ChargeWhy.h MSBDChargeWhyBits, OR-ed in by the job).
static inline uint64_t MSBDChargeStateWord(int state, int limit, int plugged) {
    return (uint64_t)(state & 0xff) | ((uint64_t)(limit & 0xff) << 8) | ((uint64_t)(plugged ? 1 : 0) << 16) | (1ULL << 17);
}
static inline int MSBDChargeWordState(uint64_t w) { return (w >> 17) & 1 ? (int)(w & 0xff) : kMSBDChargeStateOff; }
static inline int MSBDChargeWordLimit(uint64_t w) { return (w >> 17) & 1 ? (int)((w >> 8) & 0xff) : kMSBDChargeLimitOff; }
static inline int MSBDChargeWordPlugged(uint64_t w) { return (int)((w >> 16) & 1); }
// The job's lines a reason why iPad is not charging takes the place of (the menu's and the footer's alike): what it says iPadOS does -- charging to
// the limit or to full -- while the battery says it does not charge. Its own hold and cut ("Charging On Hold", "Using Battery Until") stay: the
// reason is never decided for them (MSBDBattWhyIn ourHold).
static inline int MSBDChargeWhyReplaces(int state) {
    return state == kMSBDChargeStateCharging || state == kMSBDChargeStateToFull || state == kMSBDChargeStateMonthlyFull;
}
// The job's line a reason is said before, the line kept after it (1.8.8.1, review of the line): "Charging Can't Be Paused" says the Charge Limit
// cannot hold the battery with this adapter. That stays so once the battery stops charging (full at 100 % with an 80 % limit, a stop at 95-99 %),
// and it is the only word on why the battery is above the limit, so the reason says what the battery does now and this line follows it ("Fully
// Charged", then "Charging Can't Be Paused"; in the footer the reason's sentence, then the can't-pause one).
static inline int MSBDChargeWhyBefore(int state) { return state == kMSBDChargeStateCantHold; }
#define MSBD_CHARGE_CANT_PAUSE_TEXT "iPad can't pause charging with this power adapter, so it charges as usual until it is unplugged."

typedef struct {
    int limit;          // 1-99 on, 100 off (MSBDChargeLimitFromPref / MSBDChargeTestLimit)
    int soc;            // the battery level as iPadOS shows it (CurrentCapacity, 0-100)
    int plugged;        // the cable is in (AppleRawExternalConnected; while our "down" is up the SMC iPads read it as out: see the helper)
    int toFull;         // Charge to Full Now, or the monthly full charge under way
    int prev;           // what the helper did last (kMSBDChargeAllow / Hold / Down)
    int running;        // the tweak is meant to run (iPad, tested iPadOS or Enable Anyway, not the crash guard's safe mode) and no start loop
    int cutAllowed;     // a new adapter cut may start (MSBDChargeCutAllowed); an ongoing one always goes on to the limit
    int comeDown;       // coming down to the limit is on (MSBD_CHARGE_COMEDOWN_KEY); off: held above the limit, a cut under way ends
    int holdIgnored;    // the hold has let charge in during this plug-in (MSBDChargeLeverCheck): nothing held, nothing cut, iPadOS's own charging
    int cutIgnored;     // the cut has let charge in during this plug-in: above the limit held where it is, as with coming down off
    int holdOnTrial;    // the hold is up and charge still goes in (or it has just gone up): no cut for a level passing the band meanwhile, the
                        // check decides first (else a hold that does not take turns into a cut at the band's top and back, again and again)
    int holdRetried;    // the hold is remembered as not taking with this adapter (MSBDChargeHoldKnownIgnored) and tried again in this plug-in: held
                        // where the battery is above the limit (no cut), not kept awake on the way to the limit (charging as iPadOS would; only for
                        // the check's minutes: holdChecked), until it is seen to take (forgotten then) or given up again
    int holdChecked;    // charge goes in while the hold is up (MSBDChargeLeverCheck's stretch under way): kept awake while held, so that the check
                        // can finish -- its few minutes, a look a minute. (1.8.7.5: without it an iPad asleep under a hold that does not take was looked
                        // at once in 10 minutes, each look after a gap starts the check over, and it never gave up: the cut and back, kept awake for days)
    int noChargePause;  // on power below the limit, but no net charge enters the battery (a weak USB host/adapter after 3 minutes, or an explicit
                        // non-charging state from the battery): let go of stay-awake so iPad can idle-sleep instead of draining on the cable, and raise
                        // stay-awake again as soon as net charge enters
    int unstable;       // 1.8.9.8: the power source is unstable in this plug-in (MSBDChargeSourceUnstable: it went away and came back again and again --
                        // an under-powered USB-C hub or dock that collapses whenever iPad draws from it). Every state in which iPad takes power from it
                        // (charging, the hold) makes it collapse and come back every few seconds, each time with iPadOS's charging chime; the cut is the
                        // one state that keeps it quiet. So at or above the limit the battery is used (the cut) instead of held, and a cut under way goes
                        // on down to the floor (MSBDChargeUnstableFloor), then lets go once (unstableLetGo): charging back to the limit and held there,
                        // with no second cut unless the mark clears after 30 steady minutes on the adapter (MSBDChargeUnstableSteady). Only with coming
                        // down on (off: never the battery while plugged in) and where the cut takes.
    int unstableLetGo;  // the cut on an unstable source reached the floor and let go in this plug-in: no such cut again until the cable comes out
} MSBDChargeIn;
typedef struct {
    int action;         // kMSBDChargeAllow / Hold / Down
    int keepAwake;      // keep the iPad from idle sleep (charging toward the limit: the helper must see it get there)
    int state;          // kMSBDChargeState...
} MSBDChargeOut;
// The floor a cut on an unstable source comes down to: 20 % under the limit, never under 50 % (80 % -> 60 %), and at least 5 % under the limit
// (a low Run on Power Adapter level), never under 20 % (nothing is cut there).
#define MSBD_CHARGE_UNSTABLE_FLOOR_BELOW 20
#define MSBD_CHARGE_UNSTABLE_FLOOR_MIN 50
static inline int MSBDChargeUnstableFloor(int limit) {
    int f = limit - MSBD_CHARGE_UNSTABLE_FLOOR_BELOW;
    if (f < MSBD_CHARGE_UNSTABLE_FLOOR_MIN) f = MSBD_CHARGE_UNSTABLE_FLOOR_MIN;
    if (f > limit - 5) f = limit - 5;
    return f < 20 ? 20 : f;
}

static inline MSBDChargeOut MSBDChargeDecide(MSBDChargeIn in) {
    // (the hold's check under way: kept awake while the hold stays up -- a trial's too -- for the check's minutes)
    if (in.holdChecked) { in.holdChecked = 0; MSBDChargeOut r = MSBDChargeDecide(in); if (r.action == kMSBDChargeHold) r.keepAwake = 1; return r; }
    // (a hold tried again where it was remembered as not taking: decided as with a cut that does not take, and not kept awake -- where it does not
    //  take, the cost is the check's few minutes of the charging iPadOS does anyway: no cut, no stay-awake but the check's, no Lock Screen lit.
    //  At 95 % and over no charge goes in with or without a hold once the battery has topped up, so a hold there that lets none in shows nothing:
    //  the trial is not started up there -- the give-up remembered stands, iPadOS's own charging -- only under 95 %, where it can be seen to take,
    //  or kept up there while its check is under way (a level that passed 95 % meanwhile). Else a plug-in at 95 % or more, or a wake at 100 %,
    //  showed "on hold" far over the limit for the whole plug-in, with no come-down where the hold works and nothing found out.)
    if (in.holdRetried && !in.holdIgnored) {
        in.holdRetried = 0; in.cutIgnored = 1; MSBDChargeOut r = MSBDChargeDecide(in); r.keepAwake = 0;
        if (r.action == kMSBDChargeHold && in.soc >= 95 && !(in.prev == kMSBDChargeHold && in.holdOnTrial)) { r.action = kMSBDChargeAllow; r.state = kMSBDChargeStateCantHold; }
        return r;
    }
    MSBDChargeOut o = { kMSBDChargeAllow, 0, kMSBDChargeStateOff };
    if (!in.running) { o.state = kMSBDChargeStateStopped; return o; }
    if (!MSBDChargeLimitOn(in.limit) || !in.plugged) return o;                    // iPadOS's own charging
    if (in.toFull) { o.state = kMSBDChargeStateToFull; return o; }
    if (in.holdIgnored) { o.state = kMSBDChargeStateCantHold; return o; }   // (a cut that ends where nothing holds would only come back, again and again)
    if (in.soc < 20) { o.keepAwake = (!MSBD_CHARGE_WEAK_SLEEP_SHIPPED || !in.noChargePause) ? 1 : 0; o.state = kMSBDChargeStateCharging; return o; }   // never hold or cut a nearly empty battery
    int limit = in.limit;
    // an unstable power source (MSBDChargeIn unstable): the cut instead of the hold at or above the limit, a cut under way on down to the floor
    if (in.unstable && in.comeDown && !in.cutIgnored && !in.unstableLetGo &&
        (in.soc >= limit || (in.prev == kMSBDChargeDown && in.soc > MSBDChargeUnstableFloor(limit)))) {
        o.action = kMSBDChargeDown; o.keepAwake = 1; o.state = kMSBDChargeStateUnstable; return o;
    }
    if (in.soc > limit) {
        // a percent or two over the limit (the gauge settling after a hold, a level that passed the limit between two readings, plugged in at
        // 81 %): held there -- unless already coming down, which goes on down to the limit. A hold on trial stays one, however far over.
        if (in.prev != kMSBDChargeDown && (in.soc <= limit + 2 || (in.prev == kMSBDChargeHold && in.holdOnTrial))) { o.action = kMSBDChargeHold; o.state = kMSBDChargeStateOnHold; return o; }
        // further over: coming down -- or held where it is, with coming down off, a cut that does not take, or when a new cut may not start now
        if (!in.comeDown || in.cutIgnored || (in.prev != kMSBDChargeDown && !in.cutAllowed)) { o.action = kMSBDChargeHold; o.state = kMSBDChargeStateOnHold; return o; }
        o.action = kMSBDChargeDown; o.keepAwake = 1; o.state = kMSBDChargeStateComingDown; return o;
    }
    if (in.soc == limit) { o.action = kMSBDChargeHold; o.state = kMSBDChargeStateOnHold; return o; }
    // under the limit: held on until 5 % under it after a hold or a come-down, else charging toward it (kept awake)
    if ((in.prev == kMSBDChargeHold || in.prev == kMSBDChargeDown) && in.soc > limit - 5) { o.action = kMSBDChargeHold; o.state = kMSBDChargeStateOnHold; return o; }
    o.keepAwake = (!MSBD_CHARGE_WEAK_SLEEP_SHIPPED || !in.noChargePause) ? 1 : 0; o.state = kMSBDChargeStateCharging; return o;
}

// while the helper allows charging toward the limit (kMSBDChargeAllow, kMSBDChargeStateCharging), any net current entering the battery -- even a
// PMU trickle (+87..+240 mA with IsCharging 0 on the 17.5.1 PMU iPad) -- can carry the level past the limit over hours and keeps stay-awake up. When
// IsCharging is 0 and no positive current enters (<= 0 mA), stay-awake is paused at once for a stop the battery states itself (full, too warm, too cold,
// held by iPadOS, held by another process) and after MSBD_WHY_WAIT (3 minutes) of continuous non-charging on a weak USB port or adapter, unless our own
// hold/cut just ended (wi.ourHold) or an earlier job's leftover hold/cut is waiting to be cleared (leftoverInWay). Hysteresis: once paused, reduced load
// when the screen blanks (-380 mA -> -22 mA, still <= 0 mA) keeps stay-awake paused instead of flapping it back on.
static inline int MSBDChargeNetCurrentIn(int charging, int ampKnown, int amp) {
    return charging == 1 || (ampKnown && amp > 0);
}
static inline int MSBDChargeStayAwakePaused(int action, int state, MSBDBattWhyIn wi, int leftoverInWay, double noChargeFor) {
    if (!MSBD_CHARGE_WEAK_SLEEP_SHIPPED) return 0;
    if (action != kMSBDChargeAllow || state != kMSBDChargeStateCharging) return 0;
    if (wi.onAdapter != 1 || wi.ourHold || leftoverInWay || wi.charging != 0 || MSBDChargeNetCurrentIn(wi.charging, wi.ampKnown, wi.amp)) return 0;
    MSBDBattWhyIn w0 = wi;
    w0.notChargingFor = 0;
    w0.drainingFor = 0;
    if (MSBDBattWhyDecide(w0) != kMSBDWhyNone) return 1;
    return wi.ampKnown && noChargeFor >= MSBD_WHY_WAIT ? 1 : 0;
}

// Run on Power Adapter (KT, 6 Nov: "run fully on the charger, without relying on the battery"): while plugged in, the battery is held where it was
// when the cable went in (or when the option was switched on) -- the adapter powers iPad, the battery neither charges nor runs it -- with the
// Charge Limit's own hold, band and checks: the level it holds is the limit MSBDChargeDecide works to. Never above the Charge Limit when one is set
// (plugged in above it: the limit's own rules, coming down to it), never under MSBD_CHARGE_ADAPTER_FLOOR (charged to it first), and at most 99 %
// (plugged in full: held full, no top-ups). Off: the Charge Limit as it is. A load the adapter cannot carry draws the battery down under the hold,
// and 5 % under the level it charges back to it (as a Mac does). Where the hold does not take, nothing is held (MSBDChargeIn holdIgnored). The
// monthly full charge (only with a Charge Limit set) leaves the battery full: the helper then holds "full" (levelAtPlugIn 100), so it comes back
// down to the limit after it.
// 251 (KT 14 Dec): the floor was 20 %. An 18.5 iPad whose hub lost its power overnight ran flat; plugged in again at 4-6 % it charged to 20 % and
// was held there, with ~1 hour of battery left if the power went again (the same iPad: 100 -> 82 % in an hour on its battery, kept awake, 9 Dec;
// 72 % -> 5 % in ~5 hours with the hub on it, 13-14 Dec), and parked on iPadOS's own low-battery level (its 20 % alert and Low Power Mode offer).
// 50 % is the floor: ~2.8 hours at that rate, and about where a lithium-ion battery kept for weeks ages least (Apple's battery advice for storing a
// device: around 50 %), so the feature's purpose -- no cycling for an iPad that stays plugged in -- is kept: above 50 % the level at plug-in is
// held as before; only an iPad plugged in below it charges first. Never above the Charge Limit (80 % at least).
#define MSBD_CHARGE_ADAPTER_FLOOR 50
static inline int MSBDChargeAdapterLimit(int limit, int runOnAdapter, int levelAtPlugIn) {
    if (!runOnAdapter || levelAtPlugIn < 0) return limit;
    int at = levelAtPlugIn < MSBD_CHARGE_ADAPTER_FLOOR ? MSBD_CHARGE_ADAPTER_FLOOR : levelAtPlugIn > 99 ? 99 : levelAtPlugIn;
    return MSBDChargeLimitOn(limit) && limit < at ? limit : at;
}

// The monthly full charge: due once 30 days have passed since the battery was last seen full on power (lastFull 0 = never seen: counted from the
// helper's first start instead, so a new install does not begin with one), only while a limit is on. Done after an hour at full.
#define MSBD_CHARGE_CALIBRATION_DAYS 30
static inline int MSBDChargeCalibrationDue(double now, double lastFull, double firstStart, int limitOn) {
    double since = lastFull > 0 ? lastFull : firstStart;
    return limitOn && since > 0 && now - since >= MSBD_CHARGE_CALIBRATION_DAYS * 86400.0;
}
static inline int MSBDChargeCalibrationDone(double fullSince, double now) { return fullSince > 0 && now - fullSince >= 3600; }

// The self-checks. Allowed but not charging though well under full, the cable in and the adapter not cut (iPadOS itself charges below 95 %):
// after 3 minutes (the battery's own 120 s settle, and then some), once per 10 minutes -- the helper raises and releases a hold, so powerd writes
// "charging allowed" to the battery again (a hold left behind by a restarted powerd; BattSafePro's fix for the same).
static inline int MSBDChargeNeedsPulse(int action, int plugged, int isCharging, int fullyCharged, int soc, double allowedFor, double sinceLastPulse) {
    return action == kMSBDChargeAllow && plugged && !isCharging && !fullyCharged && soc < 95 && allowedFor >= 180 && sinceLastPulse >= 600;
}
// 1.8.9.8: ... but not where it cannot help and would only change the intake for nothing (an 18.5 iPad, 9 Dec: 4 raise-and-let-go inside an under-powered
// hub's storm, reasons 0x80 / 0x2080): the battery says the power is short (NotChargingReason bit 7: the adapter cannot cover the load; the PMU
// iPads' cut), the power source went away and came back in the last 10 minutes (sinceLastBlip, < 0: none seen), or it is unstable.
static inline int MSBDChargePulseSkipped(uint64_t ncr, double sinceLastBlip, int unstable) {
    return (ncr & MSBD_NCR_NO_POWER) != 0 || (sinceLastBlip >= 0 && sinceLastBlip < 600) || unstable;
}
// The hold and the cut checked against the battery. One takes when no charge goes in (Amperage at most 100 mA) once the battery has settled (holds
// took within 20-30 s on the M1 and the iPad 2). Each stretch of charge going in while one is up is checked from its own start: still going in 2
// minutes into it, raised again (a restarted powerd, a driver that missed it, a hold that lapsed: powerd writes it to the battery anew); still going
// in 2 minutes after that, or the level 3 % above where the stretch began: it does not take here, with this adapter -- given up until the cable
// comes out (MSBDChargeIn holdIgnored / cutIgnored). A look with no charge going in ends the stretch (it takes again: the next one is raised again
// first), and so does a gap in the helper's looks (the iPad asleep: what went on meanwhile was not seen); while a stretch is checked the iPad is kept
// awake (MSBDChargeIn holdChecked), so the check finishes in its minutes. One that takes again after each raise-again but lets charge in again
// soon is raised again 3 times in 6 hours at most: the next stretch gives it up (one that lapses now and then, once a night in sleep, is raised
// again each time, for as long as the plug-in lasts: Run on Power Adapter is for an iPad left on the cable for weeks). (1.8.7.5, GitHub issue
// #13: the check judged the whole hold. Once raised again, early on, any later look with charge going in gave it up at once, hours on; a level 3 %
// above where the hold went up, after a lapse while the iPad slept, gave it up with no raise-again tried. Remembered for the adapter, the hold was
// then never up again with it, so nothing could show that it takes: only a charge setting switched off and on brought it back.)
// Seen: the A12Z's hold on 18.5 (2.2-2.9 A in with powerd
// holding our ChargeInhibit, not-charging reasons 0, at every hold of the 72-hour run, which then went on to the cut at 83 % and back for two days,
// the iPad kept awake) and the 17.5 on a 19 W adapter (93 % -> 100 % under our cut, 6 Nov), while both held on their 5-10 W bricks.
enum { kMSBDLeverFine = 0, kMSBDLeverRaiseAgain = 1, kMSBDLeverIgnored = 2 };
// A hold that did not take, and was not seen to take earlier in that plug-in, is remembered for that adapter (its kind and name) on that iPadOS
// build, by that build of the helper (a later one may hold where it could not), for 7 days: the next plug-ins with it do not come down from above
// the limit for hours, kept awake, nor are kept awake charging to it, only to find again that it does not hold at the bottom (the A12Z is plugged
// in at 85-95 % most days). The hold is still tried with it when it is due, held where the battery is (MSBDChargeIn holdRetried): where it does not
// take, given up again after the check's minutes and remembered anew; seen to take (MSBDChargeHoldSeenTaking), forgotten. A change to a charge
// setting forgets it too (the limit, coming down, Run on Power Adapter, by their values -- not the tweak's other settings, whose rows post the same
// note). One that gives up after it took in the plug-in (a hold that lapses again and again) is given up for that plug-in only.
#define MSBD_CHARGE_REMEMBER_DAYS 7
static inline int MSBDChargeHoldKnownIgnored(const char *remembered, double rememberedAt, const char *now_key, double now) {
    return remembered && now_key && *remembered && !strcmp(remembered, now_key) && rememberedAt > 0 && now >= rememberedAt &&
           now - rememberedAt < MSBD_CHARGE_REMEMBER_DAYS * 86400.0;
}
// 275 (1.9.0): a hold given up by its check moves to the SMC's own charge inhibit instead (chargehelper/main.m, "the SMC's own charge inhibit"):
// only powerd's ChargeInhibit on an SMC iPad (not the PMU key, not iPadOS's own charge limit, not one already on the SMC), with charge seen going
// in (unknown readings never move it), never seen to take in this plug-in (a hold that took and lapses is powerd's working one), and where the
// SMC has a writable CHTE. Else the give-up as before.
static inline int MSBDChargeHoldToSmc(int chargingIn, int pmu, int soc, int onSmc, int tookInPlugIn, int smcHere) {
    return chargingIn > 0 && !pmu && !soc && !onSmc && !tookInPlugIn && smcHere;
}
// chargingIn: 1 charge going in (an Amperage reading over 100 mA, or IsCharging 1); 0 none (an Amperage reading of at most 100 mA, IsCharging not
// 1): it takes; -1 unknown (no Amperage reading, IsCharging not 1). Unknown is never "it takes": it is timed as charge going in (raised again, then
// given up -- for the plug-in only, the helper remembers no adapter for it), as a hold that cannot be checked means iPadOS's own charging. The
// stretch: chargingFor how long it has gone on, raisedAgain whether it was raised again in it (sinceRaisedAgain: how long ago), risenBy the level's
// rise since it began; raises: how many times it was raised again in the last 6 hours of this plug-in (MSBDChargeLeverRaisesSince). The level 3 % up
// counts only with charge seen going in (a gauge correction during a long hold -- Run on Power Adapter, coming down off -- is no charge), and only
// after the raise-again (it repairs a lapse).
#define MSBD_CHARGE_LEVER_RAISES 3
#define MSBD_CHARGE_LEVER_WINDOW (6 * 3600.0)   // (s: the raise-agains that count against the bound)
#define MSBD_CHARGE_LEVER_GAP 150.0   // (s: the helper looks every minute while a hold or a cut is up; no look for longer: the iPad was asleep)
// The raise-agains that count: those of the last 6 hours (at: when each was, 0 none; n of them)
static inline int MSBDChargeLeverRaisesSince(const double *at, int n, double now) {
    int c = 0;
    for (int i = 0; i < n; i++) if (at[i] > 0 && now >= at[i] && now - at[i] < MSBD_CHARGE_LEVER_WINDOW) c++;
    return c;
}
static inline int MSBDChargeLeverCheck(int chargingIn, double chargingFor, int raisedAgain, double sinceRaisedAgain, int risenBy, int raises) {
    if (!chargingIn) return kMSBDLeverFine;
    if (!raisedAgain) return chargingFor < 120 ? kMSBDLeverFine : raises >= MSBD_CHARGE_LEVER_RAISES ? kMSBDLeverIgnored : kMSBDLeverRaiseAgain;
    if (chargingIn > 0 && risenBy >= 3) return kMSBDLeverIgnored;
    return sinceRaisedAgain >= 120 ? kMSBDLeverIgnored : kMSBDLeverFine;
}
// The hold seen to take: up past the battery's settle (2 minutes), no charge going in, where iPadOS itself would charge (not full, under 95 %: plugged
// in full, or near it, no charge goes in with or without a hold). What forgets a hold remembered as not taking, and what makes a later give-up in the
// same plug-in one for that plug-in only.
static inline int MSBDChargeHoldSeenTaking(int chargingIn, double upFor, int full, int soc) {
    return chargingIn == 0 && upFor >= 120 && !full && soc >= 0 && soc < 95;
}
// An adapter cut showing in the battery service (one the helper does not hold: left by a powerd that restarted while one of ours was up; the
// driver keeps it, the new powerd does not know it). PMU iPads: the cable in (AppleRawExternalConnected) but ExternalConnected false. SMC iPads
// read the cable as out during a cut; their charger data shows it instead (A12Z, 1 Nov: NotChargingReason bit 54 and ChargerInhibitReason
// 0x10000 for exactly as long as the cut was up).
static inline int MSBDChargeCutShown(int raw, int ext, uint64_t notChargingReason, long long chargerInhibitReason) {
    return (raw == 1 && ext == 0) || (notChargingReason & (1ULL << 54)) || (chargerInhibitReason > 0 && (chargerInhibitReason & 0x10000));
}
// A PMU hold showing in the charger driver (ChargingOverride 2 or NotChargingReason bit 15 while PredictiveChargingInhibit is active).
static inline int MSBDChargePMUHoldShown(int chargingOverride, uint64_t notChargingReason) {
    return chargingOverride == 2 || (notChargingReason & MSBD_NCR_PREDICTIVE) != 0;
}
// The cable while the helper's own cut is up. PMU iPads still read it (AppleRawExternalConnected). SMC iPads read it as out, but keep the
// adapter's details (AdapterDetails: A12Z 13 W before and during the cut); unplugged they change (A12Z: 0 W; M1 on its keyboard: the
// keyboard's 3 W). So: in while the adapter is the one seen when the cut went up.
typedef struct { long long watts, familyCode, adapterID; unsigned long descriptionHash; } MSBDChargeAdapter;
// (The wattage itself may change -- an adapter renegotiating -- so only "none" counts; the adapter's kind, ID and name must stay.) No adapter
// figure when the cut went up: no way to tell, so in until the limit, as the cut lasts no longer. An ID of 0 is one not read yet: a USB-C charger
// has its watts, kind and name in the plug-in's first second and its ID (28687) only after it. A cut raised in that second took the ID coming in
// for another adapter, and let go 26 s later as if the cable had come out (18 Dec, 2 of 2); the kind and name decide until both sides have one.
static inline int MSBDChargeSameAdapter(MSBDChargeAdapter atCut, MSBDChargeAdapter now) {
    return now.watts > 0 && atCut.familyCode == now.familyCode && atCut.descriptionHash == now.descriptionHash &&
           (atCut.adapterID == now.adapterID || !atCut.adapterID || !now.adapterID);
}
static inline int MSBDChargePlugged(int raw, int ourCutUp, MSBDChargeAdapter atCut, MSBDChargeAdapter now) {
    return raw == 1 || (ourCutUp && (atCut.watts <= 0 || MSBDChargeSameAdapter(atCut, now)));
}
// ---- 304: the cable under the job's cut, from the SMC. The M2 on 16.6, 16 Dec 22:49-23:39: the cable was pulled during the cut and its battery
// service went on reading the plug-in's adapter (15 W, kind e000400a, "pd charger"; read anew only once the cut ended: "orion", 3 W), so
// MSBDChargePlugged kept the cable in for 50 minutes: the cut, the stay-awake and the bar's plug, on the battery. The SMC's own AC-W (the port
// iPad takes its power from; -1 none) reads the port whatever the cut: 1 with and without the cut while plugged in, -1 unplugged (M2 smcDiagnose
// 15 and 17 Dec, with ACPW 15000 -> 0 and VBUS 1 -> 0; the 18.5 iPad reads 2 on its hub). MSBDChargeSmcTrustStep, at each look that read it:
// trust 1 (it follows the cable) once it said an adapter at a look that read the cable in -- AppleRawExternalConnected 1 is never a cut's doing,
// so whatever cut is up or showing (315: 304 learnt it only with no cut showing, and a job started again during a cut -- the cut's bits still
// showing at its first look, which raised its own cut -- never used it for that come-down); 2 (not used in this run: an SMC whose AC-W is
// something else never ends a cut) once it said none with the cable read in and no cut up or showing at two looks of one plug-in at least
// MSBD_CHARGE_SMC_SETTLE s apart (315: 304 counted the looks of one burst -- a plug-in and the adapter's figure a second later, AC-W not settled --
// and a single such look took a trusted AC-W away, for a cut raised at that look; the strikes start over when the cable reads out). cutSeen: it
// said an adapter while the job's cut (DisableInflow) was up -- the cut does not hide the adapter from it. Only the M2's AC-W under the cut is
// known (1, 275's smcdiag-cut); on an iPad where the cut made it read none, 304 would let every cut go after the grace, so under the cut its
// word counts only once cutSeen (MSBDChargeSmcSays). port: -2 no reading, -1 none, else the port.
#define MSBD_CHARGE_SMC_SETTLE 10.0
typedef struct { int trust, strikes, cutSeen; double struckAt; } MSBDChargeSmcTrust;
static inline void MSBDChargeSmcCutLook(MSBDChargeSmcTrust *t, int inflowCut, int port) { if (t->trust != 2 && inflowCut && port >= 0) t->cutSeen = 1; }
static inline void MSBDChargeSmcTrustStep(MSBDChargeSmcTrust *t, int raw, int cutUp, int cutShown, int inflowCut, int port, double now) {
    if (t->trust == 2) return;
    MSBDChargeSmcCutLook(t, inflowCut, port);
    if (raw != 1) { if (!cutUp && !cutShown) t->strikes = 0; return; }   // (the cable read out, no cut hiding it: the next plug-in counts anew)
    if (port >= 0) { t->trust = 1; t->strikes = 0; return; }
    if (port < -1 || cutUp || cutShown) return;
    if (t->strikes > 0 && now >= t->struckAt && now - t->struckAt < MSBD_CHARGE_SMC_SETTLE) return;   // (the same burst of looks)
    t->struckAt = now;
    if (++t->strikes >= 2) t->trust = 2;   // (one: kept as it was -- a trusted AC-W stays trusted for a cut raised at that look)
}
// What the SMC says of the adapter at this look, for where the cable bit cannot say (under the job's cut): 1 an adapter, 0 none, -1 nothing to go
// by (not trusted; not seen to read the adapter under a cut of ours in this run; no reading)
static inline int MSBDChargeSmcSays(const MSBDChargeSmcTrust *t, int port) { return t->trust != 1 || !t->cutSeen || port < -1 ? -1 : port >= 0; }
// The cable under the job's cut (and in the 30 s after it): out when the SMC says no adapter, whatever the battery service still reads of the
// plug-in's; else as MSBDChargePlugged has it. (The SMC saying an adapter keeps no cable in that the battery service reads out: a hub's drop
// reads out on both, and the blip grace decides.)
static inline int MSBDChargePluggedUnderCut(int plugged, int raw, int ourCutUp, int smcSays) {
    return plugged && !(ourCutUp && raw != 1 && smcSays == 0);
}
// While the cut is up (its blip grace too: the cut stays up through it) the SMC is looked at every MSBD_CHARGE_SMC_LOOK s where it is trusted: an
// unplug under the cut changes nothing iPadOS notes, nor, on the M2, the battery service. (Only then: the iPad is kept awake for the cut anyway.
// 315: not in a hold's grace -- the cable bit shows an unplug there -- nor after the job's --stop.)
#define MSBD_CHARGE_SMC_LOOK 10.0
static inline int MSBDChargeSmcWatchOn(int trust, int cutUp) { return trust == 1 && cutUp; }
// ---- 304: no stay-awake on the battery. The stay-awake (PreventUserIdleSystemSleep) comes only with the cable in (MSBDChargeDecide), but the
// decision's cable can be wrong (the M2 above: kept awake 50 minutes on its battery). So none is kept, whatever the decision says, when the iPad
// reads as on its battery by what our cut cannot hide: the SMC's no adapter with the cable read out (smcSays 0), or -- no cut of ours up or
// showing, nor in the 30 s after one -- the cable read out and iPadOS on its battery (AppleRawExternalConnected 0, ExternalConnected 0). Never in
// a blip grace (315, 310 F2.1): the grace keeps what is up until its look, the cut too, and the stay-awake goes with them there -- 304 let it go
// at the SMC's first "none", 20 s before the cut: with the screen off the iPad could sleep with the cut up, and asleep nothing of the job runs
// (the grace's look is on the clock that stops in sleep) to let it go or see a plug-in it hides. 1: on the battery, no stay-awake.
static inline int MSBDChargeAwakeOnBattery(int smcSays, int raw, int ext, int ourCutUp, int cutShown, int graced) {
    if (graced) return 0;
    if (smcSays == 0 && raw != 1) return 1;
    return !ourCutUp && !cutShown && raw == 0 && ext == 0;
}
// SpringBoard after the job's "cut ending" note (statusbar/ChargeQuiet.x): the charging chime and the screen wake for a power change are skipped
// for 20 s -- the power coming back is our cut's end, not a connection -- unless another adapter is in by then (a real plug-in: as always). The
// same adapter unplugged and plugged in again within those 20 s cannot be told apart, and stays quiet.
#define MSBD_CHARGE_QUIET_SECONDS 20.0
static inline int MSBDChargeQuietAfterCut(double sinceCutEnd, MSBDChargeAdapter atCutEnd, MSBDChargeAdapter now) {
    if (sinceCutEnd < 0 || sinceCutEnd > MSBD_CHARGE_QUIET_SECONDS) return 0;
    return !(atCutEnd.watts > 0 && now.watts > 0 && !MSBDChargeSameAdapter(atCutEnd, now));
}
// ---- 1.8.9.8 (179): a power source that goes away and comes back -- an under-powered USB-C hub or dock (an 18.5 iPad, 9 Dec: a weaker charger behind an
// Anker hub, 5 V only: whenever iPad drew from the hub its power collapsed for ~4.5 s of every ~6.5 s, iPad read the adapter as 3 W, kind 0 -- it
// fed the hub -- then the adapter again, and each return was iPadOS's charging chime and our plug; under our cut, which keeps iPad from drawing, 9
// isolated drops an hour). 1.8.9.7 took one such drop during its cut for the cable coming out: it let go of the cut at 82 %, held with iPadOS's
// charge limit (iPad drawing again), and ~200 chimes followed in 80 minutes. Now the adapter gone and back (the same one) within
// MSBD_CHARGE_BLIP_GRACE is a blip: while the job's cut or hold is up the cable counts as in through the grace (MSBDChargeBlipStep kMSBDBlipAway),
// and as out only once the grace has passed with no adapter, or another adapter is in. Blips are counted in every state (the self-check, the mark).
// 400 (20 Dec): a steady charger through a keyboard's Smart Connector pass-through port (kind e0024005, 5 V / 13 W idle contract on hold at 80 %)
// pulses AppleRawExternalConnected 0 -> 1 for 0 s or ~1 s while powerlog ExternalConnected stays 1 and the adapter keeps powering the system load,
// whereas every real collapsing-hub power drop (9 Dec and 12-13 Dec: 200 drops across two hubs, 189 of which still read stale 10 W, kind e000400a
// on the first away look) lasts 2-8 s for physical VBUS collapse and USB-PD recovery. Sub-2 s dips still use the grace while our hold or cut is up
// (nothing let go, no plug flap), and another adapter within 2 s still ends the plug-in (kMSBDBlipOut), but only drops away >= MSBD_CHARGE_BLIP_MIN
// count as power-source blips toward the unstable mark and the 10-minute self-check skip.
#define MSBD_CHARGE_BLIP_MIN 2.0
#define MSBD_CHARGE_BLIP_GRACE 20.0
#define MSBD_CHARGE_BLIP_RING 4
typedef struct {
    double awaySince;                   // the adapter read away (0: not away now)
    int graced;                         // ... while the job's cut or hold was up: counted as in until the grace ends
    MSBDChargeAdapter before;           // the adapter at the last look that read it in
    double at[MSBD_CHARGE_BLIP_RING];   // when the last blips came back (0: none)
    int count;                          // blips counted (the job's log)
    double away;                        // how long the last one was away
} MSBDChargeBlips;
enum { kMSBDBlipNone = 0, kMSBDBlipAway = 1, kMSBDBlipBack = 2, kMSBDBlipOut = 3 };
// One look: pluggedRead (the cable as read: MSBDChargePlugged), oursUp (the job's cut or hold is up), the adapter now. None: nothing to do; Away: in
// the grace, the cable counted as in; Back: the same adapter back within the grace (a blip, counted); Out: the cable out now -- the grace passed
// with no adapter, or another adapter came in during it (a real unplug and plug-in). Away and back with ours not up: out as always, but counted.
static inline int MSBDChargeBlipStep(MSBDChargeBlips *c, int pluggedRead, int oursUp, MSBDChargeAdapter now, double t) {
    if (pluggedRead) {
        int r = kMSBDBlipNone;
        if (c->awaySince > 0) {
            double away = t - c->awaySince;
            // (the same adapter: kind, ID and name as before it went; no figure on one side -- the driver not settled yet -- cannot tell: the same)
            int same = c->before.watts <= 0 || now.watts <= 0 || MSBDChargeSameAdapter(c->before, now);
            if (same && away >= MSBD_CHARGE_BLIP_MIN && away <= MSBD_CHARGE_BLIP_GRACE) {
                int slot = 0;
                for (int i = 1; i < MSBD_CHARGE_BLIP_RING; i++) if (c->at[i] < c->at[slot]) slot = i;
                c->at[slot] = t; c->count++; c->away = away; r = kMSBDBlipBack;
            } else if (c->graced && !same) r = kMSBDBlipOut;
            c->awaySince = 0; c->graced = 0;
        }
        if (now.watts > 0) c->before = now;
        return r;
    }
    if (c->awaySince <= 0) { c->awaySince = t; c->graced = oursUp; }
    if (!c->graced) return kMSBDBlipNone;
    if (t - c->awaySince < MSBD_CHARGE_BLIP_GRACE) return kMSBDBlipAway;
    c->graced = 0;
    return kMSBDBlipOut;
}
static inline int MSBDChargeBlipsWithin(const MSBDChargeBlips *c, double t, double window) {
    int n = 0;
    for (int i = 0; i < MSBD_CHARGE_BLIP_RING; i++) if (c->at[i] > 0 && t >= c->at[i] && t - c->at[i] <= window) n++;
    return n;
}
static inline double MSBDChargeSinceLastBlip(const MSBDChargeBlips *c, double t) {   // (< 0: none)
    double last = 0;
    for (int i = 0; i < MSBD_CHARGE_BLIP_RING; i++) if (c->at[i] > last) last = c->at[i];
    return last > 0 && t >= last ? t - last : -1;
}
// 251: the plug-in's own memory -- Run on Power Adapter's level, Charge to Full Now, a hold or cut given up for the plug-in, what the hold was seen
// to do -- ends with the plug-in, not with a blip. MSBDChargeBlipStep counts the cable as in through a blip only while the job's cut or hold is up;
// with nothing of ours up (charging toward the level, Charge to Full Now, "can't pause") a look in the drop reads the cable as out, and until 251
// each such look ended the plug-in: Run on Power Adapter took the level anew when the power came back (the 18.5 iPad, 14 Dec 09:10-09:15: "held at
// 20 %" three times in 5 minutes, a 7 s drop among them), so a battery drawn 5 % under its level and charging back was held 1-5 % lower after a
// drop (and again, and again, on a hub that drops every few minutes), and a drop ended Charge to Full Now. Over: out for longer than the blip grace
// (at a look while out, or at the look that sees it back), or another adapter back (kind, ID, name; no figure on one side: the same, as
// MSBDChargeBlipStep). outSince: when the cable was first read out (0: in at every look), outAdapter: the adapter at the last look that read it in.
static inline int MSBDChargePlugInOver(int pluggedRead, double outSince, double now, MSBDChargeAdapter outAdapter, MSBDChargeAdapter adapterNow) {
    if (outSince <= 0 || now < outSince) return 0;
    if (now - outSince > MSBD_CHARGE_BLIP_GRACE) return 1;
    if (!pluggedRead) return 0;
    return !(outAdapter.watts <= 0 || adapterNow.watts <= 0 || MSBDChargeSameAdapter(outAdapter, adapterNow));
}
// The source is unstable (MSBDChargeIn unstable) after 3 blips within 10 minutes (9 Dec: 4 within 47 s at 12:26-12:27; on hold, a blip every
// ~6.5 s). Not 2: a person re-seating a cable twice is not a hub that collapses. Marked for the plug-in, with the adapter it was seen with
// (MSBDChargeUnstableKept); never remembered across a real unplug: a good USB-C PD charger reads the same kind and name as a weak one, and on the
// next plug-in three blips mark it again within seconds (each one quiet: MSBDChargeReplugQuiet).
#define MSBD_CHARGE_UNSTABLE_BLIPS 3
#define MSBD_CHARGE_UNSTABLE_WINDOW 600.0
#define MSBD_CHARGE_UNSTABLE_OUT 120.0          // (s: out longer than this -- not a hub that latched off for a while -- the mark goes)
#define MSBD_CHARGE_UNSTABLE_KEEP (24 * 3600.0) // (s after its last blip: the mark goes, as a plug-in of a day with no blip has shown nothing)
static inline int MSBDChargeSourceUnstable(const MSBDChargeBlips *c, double t) {
    return MSBDChargeBlipsWithin(c, t, MSBD_CHARGE_UNSTABLE_WINDOW) >= MSBD_CHARGE_UNSTABLE_BLIPS;
}
// The mark kept at this look: not a day without a blip, not out for more than MSBD_CHARGE_UNSTABLE_OUT (outSince: when it went out, 0 never;
// also at the first look after it is in again -- the job may not have looked while it was out), and, in, the same adapter (no figure: cannot
// tell, kept).
static inline int MSBDChargeUnstableKept(MSBDChargeAdapter marked, double lastBlip, int pluggedRead, MSBDChargeAdapter now, double outSince, double t) {
    if (lastBlip <= 0 || t - lastBlip > MSBD_CHARGE_UNSTABLE_KEEP) return 0;
    if (outSince > 0 && t - outSince > MSBD_CHARGE_UNSTABLE_OUT) return 0;
    return !pluggedRead || marked.watts <= 0 || now.watts <= 0 || MSBDChargeSameAdapter(marked, now);
}
// 400: a transiently unstable source (three brief bumps while charging, or a charger that recovered after the floor) clears its unstable mark once
// iPad has run steadily on the adapter for 30 continuous minutes with no blip and without our cut hiding the load (!ourCut: while DisableInflow is
// up or in its 30 s settle, iPad draws nothing from the source, so a collapsing hub stays quiet only because of the cut).
#define MSBD_CHARGE_UNSTABLE_STEADY 1800.0
static inline int MSBDChargeUnstableSteady(double steadySince, int plugged, int ourCut, double now) {
    return plugged && !ourCut && steadySince > 0 && now >= steadySince && now - steadySince >= MSBD_CHARGE_UNSTABLE_STEADY;
}
static inline int MSBDChargeUnstableSteadyStep(double *steadySince, int plugged, int ourCut, int blipNone, double now) {
    if (!steadySince) return 0;
    if (!plugged || ourCut || !blipNone) { *steadySince = 0; return 0; }
    if (*steadySince <= 0) { *steadySince = now; return 0; }
    return MSBDChargeUnstableSteady(*steadySince, plugged, ourCut, now);
}
// SpringBoard (statusbar/ChargeQuiet.x), while the Charge Limit is on (limitOn: the job's state word): the charging chime and the screen wake for a
// power change are skipped when the SAME adapter comes back within MSBD_CHARGE_REPLUG_QUIET of going (a blip of the source, not a plug-in), and,
// after 2 of those within 2 minutes, for every return of that adapter until 10 minutes after the last one (a storm whose drops it missed). Also
// while the job's state word says its cut is up (coming down, an unstable source: a job that ended or restarted mid-cut lets the power back in
// without its note). Another adapter, or the same one back after longer, chimes and wakes as always. What SpringBoard keeps: the adapter at its
// last look on power (lastIn), when the power went (wentAt; 0 never seen), when the last two quiet returns were (and for which going: a chime and
// a wake for one return count once), and until when a storm's returns are quiet (stormTill: 10 minutes after its last quiet return).
#define MSBD_CHARGE_REPLUG_QUIET 30.0
#define MSBD_CHARGE_REPLUG_BURST 120.0
#define MSBD_CHARGE_REPLUG_BURST_QUIET 600.0
typedef struct { MSBDChargeAdapter lastIn; int on; double wentAt, quietAt[2], quietFor, stormTill; } MSBDChargeReplug;
static inline void MSBDChargeReplugSeen(MSBDChargeReplug *r, int connected, MSBDChargeAdapter a, double t) {
    if (connected) { if (a.watts > 0) r->lastIn = a; r->on = 1; return; }
    if (r->on) r->wentAt = t;
    r->on = 0;
}
static inline int MSBDChargeReplugQuiet(MSBDChargeReplug *r, int limitOn, int cutUp, MSBDChargeAdapter now, double t) {
    if (!limitOn || r->lastIn.watts <= 0 || now.watts <= 0 || !MSBDChargeSameAdapter(r->lastIn, now)) return 0;
    if (cutUp) return 1;
    int blip = r->wentAt > 0 && t >= r->wentAt && t - r->wentAt <= MSBD_CHARGE_REPLUG_QUIET;
    int storm = r->stormTill > 0 && t <= r->stormTill;
    if (!blip && !storm) return 0;
    if (r->quietFor != r->wentAt || !blip) {   // (one return counted once: its chime and its wake ask alike)
        int old = r->quietAt[0] <= r->quietAt[1] ? 0 : 1;
        r->quietAt[old] = t; r->quietFor = r->wentAt;
        double gap = r->quietAt[0] > r->quietAt[1] ? r->quietAt[0] - r->quietAt[1] : r->quietAt[1] - r->quietAt[0];
        if (storm || (r->quietAt[0] > 0 && r->quietAt[1] > 0 && gap <= MSBD_CHARGE_REPLUG_BURST)) r->stormTill = t + MSBD_CHARGE_REPLUG_BURST_QUIET;
    }
    return 1;
}
// When a new cut may start. Every end of a cut lights the Lock Screen, so cuts must never come and go in a loop, whatever the cause: at most one
// start per 30 minutes, and none for the rest of a plug-in once a cut ended as "cable out" but the cable read in again right after (the
// adapter reading was wrong: holding instead is safe). A real unplug (the cable out with no cut of ours up) clears that.
static inline int MSBDChargeCutAllowed(double now, double lastCutStart, int misreadThisPlugIn) {
    return !misreadThisPlugIn && (lastCutStart <= 0 || now - lastCutStart >= 1800);
}

// ---- Settings > Battery > Battery Health: our Charging group (macsettings/BatteryHealth.x), in place of Apple's iPhone-only groups
// The group's footer: what the helper does now (from its state word; only on power, or when it is paused or not running) and what the limit and
// Run on Power Adapter do (from the settings). "Charge to Full Now" is offered while either is on and the helper holds the battery below full on
// power. 1.8.8.1: while the battery does not charge though the helper lets it, why (the reason the helper publishes, MSBDChargeWordWhy) in place of
// what the helper does ("Charging to 80%." with a 7 W adapter that gives less than iPad uses: "Not charging: the power adapter (7 W) ..."), or
// before it where it stays (the can't-pause sentence: MSBDChargeWhyBefore).
static inline void MSBDChargeFooterText(uint64_t word, int limitPref, int comeDown, int runOnAdapter, char *buf, size_t n) {
    int limit = MSBDChargeLimitFromPref(limitPref), on = MSBDChargeLimitOn(limit) || runOnAdapter, running = (int)((word >> 17) & 1);
    int state = MSBDChargeWordState(word), at = MSBDChargeWordLimit(word), plugged = MSBDChargeWordPlugged(word);
    char now[960] = "", why[480] = "";   // (a translation's letters take up to 3 bytes)
    if (on && !running) snprintf(now, sizeof now, TXC8("Charge Limit is not running right now.\n\n"));
    else if (on && state == kMSBDChargeStateStopped) snprintf(now, sizeof now, TXC8("Charge Limit is paused while MacStatusBar&Dock is off.\n\n"));
    else if (on && plugged && MSBDChargeLimitOn(at) && (MSBDChargeWhyReplaces(state) || MSBDChargeWhyBefore(state))
             && MSBDBattWhyFooter(MSBDChargeWordWhy(word), MSBDChargeWordWatts(word), why, sizeof why))
        snprintf(now, sizeof now, "%s%s%s\n\n", why, MSBDChargeWhyBefore(state) ? TXC8(" ") : "", MSBDChargeWhyBefore(state) ? TXC8(MSBD_CHARGE_CANT_PAUSE_TEXT) : "");
    else if (on && plugged && MSBDChargeLimitOn(at)) {
        switch (state) {
            case kMSBDChargeStateCharging: snprintf(now, sizeof now, TXC8("Charging to %d%%.\n\n"), at); break;
            case kMSBDChargeStateOnHold: snprintf(now, sizeof now, TXC8("Charging on hold. iPad is using the power adapter.\n\n")); break;   // (at the limit, or above it with coming down off)
            case kMSBDChargeStateComingDown: snprintf(now, sizeof now, TXC8("Using the battery until it is down to %d%%, then charging on hold.\n\n"), at); break;
            case kMSBDChargeStateToFull: snprintf(now, sizeof now, TXC8("Charging to 100%% until iPad is unplugged.\n\n")); break;
            case kMSBDChargeStateMonthlyFull: snprintf(now, sizeof now, TXC8("Monthly full charge: charging to 100%%, then back to %d%%.\n\n"), at); break;
            case kMSBDChargeStateCantHold: snprintf(now, sizeof now, "%s\n\n", TXC8(MSBD_CHARGE_CANT_PAUSE_TEXT)); break;
            case kMSBDChargeStateUnstable: snprintf(now, sizeof now, TXC8("The power source keeps dropping out while iPad uses it, so iPad uses its battery until it is "
                                                    "down to %d%%, then charges as usual.\n\n"), MSBDChargeUnstableFloor(at)); break;
            default: break;
        }
    }
    if (runOnAdapter && MSBDChargeLimitOn(limit) && comeDown) snprintf(buf, n, TXC8("%sWhile iPad is plugged in, it runs on the power adapter and its battery keeps the charge "
                                                         "it had, up to %d%%. Below %d%%, iPad charges to %d%% first."), now, limit,
                                                         MSBD_CHARGE_ADAPTER_FLOOR, MSBD_CHARGE_ADAPTER_FLOOR);
    else if (runOnAdapter) snprintf(buf, n, TXC8("%sWhile iPad is plugged in, it runs on the power adapter and its battery keeps the charge it had. Below %d%%, "
                                    "iPad charges to %d%% first."), now, MSBD_CHARGE_ADAPTER_FLOOR, MSBD_CHARGE_ADAPTER_FLOOR);
    else if (on && comeDown) snprintf(buf, n, TXC8("%sWhile iPad is plugged in, charging stops at %d%% to reduce battery wear and starts again at %d%%. About once a "
                                      "month iPad charges to 100%% to keep its battery reading accurate."), now, limit, limit - 5);
    else if (on) snprintf(buf, n, TXC8("%sWhile iPad is plugged in, charging stops at %d%% to reduce battery wear and starts again at %d%%. Plugged in above "
                          "%d%%, iPad keeps its charge where it is."), now, limit, limit - 5, limit);
    else snprintf(buf, n, TXC8("Stops charging at the level you choose while iPad stays plugged in, to reduce battery wear."));
}
// (The level held is the state word's: with Run on Power Adapter on and no limit set, the level it holds.)
static inline int MSBDChargeOffersFullNow(uint64_t word, int limitPref) {
    int state = MSBDChargeWordState(word);
    return (MSBDChargeLimitOn(MSBDChargeLimitFromPref(limitPref)) || MSBDChargeLimitOn(MSBDChargeWordLimit(word))) && ((word >> 17) & 1) && MSBDChargeWordPlugged(word) &&
           (state == kMSBDChargeStateCharging || state == kMSBDChargeStateOnHold || state == kMSBDChargeStateComingDown || state == kMSBDChargeStateUnstable);
}

// A hold or an adapter cut of the Charge Limit's that no helper holds any more: powerd can keep what a helper held after the helper is gone (the
// M1, 5-7 Nov: three "Charge Limit (on hold)" holds listed under dead pids, one as dasd's, one as backboardd's -- pids powerd still had a record
// of from a process before ours). Ours by the name, held under a pid that is not this helper's. A leftover hold keeps charging off and a
// leftover cut keeps the adapter cut, whatever this helper does: powerd lets go of a kind only when the last one goes (with the job removed the
// M1 did not charge at 80 %, regression-1.8.2-m1.md F3), and nobody but the owner process can let go of an assertion. Only powerd started over
// drops it (as the Sleep Guard does for a dead process's keep-awake one). 0 none, 1 a hold, 2 a cut.
#define MSBD_CHARGE_ASSERT_PREFIX "MacStatusBar&Dock Charge Limit"
static inline int MSBDChargeLeftoverKind(const char *type, const char *name, int pid, int helperPid) {
    if (pid == helperPid || !type || !name || strncmp(name, MSBD_CHARGE_ASSERT_PREFIX, strlen(MSBD_CHARGE_ASSERT_PREFIX))) return 0;
    return !strcmp(type, "ChargeInhibit") ? 1 : !strcmp(type, "DisableInflow") ? 2 : 0;
}
// In the way: it visibly stops what the helper wants now, with the cable in. A leftover hold: charging allowed, the cable in (AppleRawExternal-
// Connected), and the battery saying it does not charge (IsCharging 0, no current going in) though it is not full and under 95 % (iPadOS itself
// charges there) -- not unplugged, and not on an iPad whose charger ignores the hold (the A12Z on 18.5 charges under it). A leftover cut: the
// battery shows the adapter cut (MSBDChargeCutShown) while the helper does not cut, the cable in -- on the SMC iPads, whose cable reads as out
// during a cut, the adapter still described (adapterIn: some watts and its kind; unplugged the A12Z reads 0 W, the M1 on its keyboard no kind).
// Anything else blocks nothing, and is left alone: clearing it takes a powerd restart. The helper then clears it by the Sleep Guard's own rule
// (common/SleepGuard.h MSBDSGDecide): in the way for a minute (an install's old job is let go of within moments), the screen off, no live
// keep-awake assertion of another process (the restart drops those too: a download would go on with iPad asleep), at most once in 30 minutes
// and 6 times a day.
static inline int MSBDChargeLeftoverInTheWay(int hold, int cut, int action, int cableRaw, int adapterIn, int notCharging, int full, int soc, int cutShown) {
    int holdBlocks = hold && cableRaw && action == kMSBDChargeAllow && notCharging && !full && soc >= 0 && soc < 95;
    int cutBlocks = cut && (cableRaw || adapterIn) && action != kMSBDChargeDown && cutShown;
    return holdBlocks || cutBlocks;
}

// Told to stop (msbdcharge --stop: the prerm, right before its launchctl unload, which ends the helper without a SIGTERM it sees): the helper lets
// go of its hold, its cut and its stay-awake at once and raises nothing for 2 minutes, by when the package has stopped it -- what it still held at
// its death could stay with powerd (the M1, 5-7 Nov). Still running after that (the package step failed): back at work.
#define MSBD_CHARGE_STOP_SECONDS 120.0
static inline int MSBDChargeStopping(double stopAsked, double now) { return stopAsked > 0 && now >= stopAsked && now - stopAsked < MSBD_CHARGE_STOP_SECONDS; }

// Power-source callback filter: IOPSNotificationCreateRunLoopSource delivers time-remaining posts every few seconds on SMC chargers as fuel-gauge
// telemetry (millivolts, small idle milliamps, hundredths of a degree, time estimates) updates while none of the battery fields Evaluate acts on
// changed. Comparing the quantized battery snapshot lets unchanged callbacks return early without touching cfprefsd, sysctl or powerd, while any
// change to level, cable or adapter state, charging or drain band, inhibit or not-charging reasons, or temperature band -- or a crossed timing
// threshold -- runs Evaluate at once, and the 60 s / 900 s dispatch timer still runs Evaluate unconditionally for self-checks and daemon restarts.
typedef struct {
    int valid, soc, raw, ext, isCharging, full, chargeIn, draining, cutShown, ncrKnown, tempBand, positiveAmp;
    uint64_t ncr;
    long long inhibit;
    MSBDChargeAdapter adapter;
} MSBDChargePowerSnap;

static inline int MSBDChargeTempBand(int tempKnown, int tempCC) {
    if (!tempKnown) return 0;
    return tempCC <= MSBD_WHY_COLD_CC ? 1 : tempCC >= MSBD_WHY_WARM_CC ? 3 : 2;
}

static inline int MSBDChargePowerSnapEqual(const MSBDChargePowerSnap *a, const MSBDChargePowerSnap *b) {
    if (!a || !b || !a->valid || !b->valid) return 0;
    return a->soc == b->soc && a->raw == b->raw && a->ext == b->ext && a->isCharging == b->isCharging &&
           a->full == b->full && a->chargeIn == b->chargeIn && a->draining == b->draining && a->cutShown == b->cutShown &&
           a->ncrKnown == b->ncrKnown && a->ncr == b->ncr && a->inhibit == b->inhibit && a->tempBand == b->tempBand &&
           a->positiveAmp == b->positiveAmp &&
           a->adapter.watts == b->adapter.watts && a->adapter.familyCode == b->adapter.familyCode &&
           a->adapter.adapterID == b->adapter.adapterID && a->adapter.descriptionHash == b->adapter.descriptionHash;
}

static inline int MSBDChargeThresholdCrossed(double since, double waitSec, double lastEvalAt, double now) {
    return since > 0 && now - since >= waitSec && lastEvalAt < since + waitSec;
}

static inline int MSBDChargePowerShouldEvaluate(const MSBDChargePowerSnap *prev, const MSBDChargePowerSnap *cur,
                                                double lastEvalAt, double now, int timerFast, int timedDue) {
    if (timedDue || !MSBDChargePowerSnapEqual(prev, cur)) return 1;
    if (lastEvalAt <= 0 || now < lastEvalAt) return 1;
    double wakeGap = timerFast ? MSBD_CHARGE_LEVER_GAP : 900.0;
    return now - lastEvalAt >= wakeGap;
}

// ---- 218b: the cable during the job's own cut, seen when it changes. iPadOS's power note (IOPSNotificationCreateRunLoopSource: a change of the time
// remaining, or of AC <-> battery) says nothing while the cut is up: iPadOS reads the iPad as on battery for the whole cut (ExternalConnected 0 on
// all four iPadOS versions; the SMC iPads read the cable as out too), so a real unplug changes only what the battery service says of the adapter
// (the PMU iPads: the cable as read), and no note comes for that. An 18.5 iPad on 9 Dec: 9 drops of its hub during the cut (3-4.5 s each, every
// one an event in iPadOS's power log), and the job, which looks at every note that changes what it reads and at its minute, saw 1. An unplug
// during the cut was seen at the job's next minute (up to 70 s later), and since 1.8.9.8 the blip grace (MSBD_CHARGE_BLIP_GRACE) ran from that
// look: the bar's plug and "Using Battery Until 80%" could stay 21-91 s after the cable came out (seen on a 15.6.1 iPad, 12 Dec). While the cut is up, in
// the 30 s after it ends (the SMC iPads settle) and through the grace, the job also takes the battery service's own notes (IOKit's interest note
// on it: kIOPMMessageBatteryStatusHasChanged, "new data resides in the IORegistry"), and looks at once when one shows the adapter or the cable
// changed: the grace runs from the unplug itself, and a hub's drop during the cut is seen and counted as the blip it is. Only then: the service
// notes every few seconds (the fuel gauge), and nothing of it is wanted at rest. sinceCutEnded: seconds since the job's own cut ended (< 0: none).
#define MSBD_CHARGE_SERVICE_NOTE 1
#define MSBD_CHARGE_CUT_SETTLE 30.0
static inline int MSBDChargeServiceWatchOn(int cutUp, double sinceCutEnded, int graced) {
    return cutUp || (sinceCutEnded >= 0 && sinceCutEnded < MSBD_CHARGE_CUT_SETTLE) || graced;
}
// A note of the battery service looked at (1) when what the cut hides from iPadOS's note differs from the job's last look: the adapter (kind, ID,
// name, watts), the cable as read, ExternalConnected. The fuel gauge's figures alone (most of its notes): not looked at (0), the minute and
// iPadOS's note bring those.
static inline int MSBDChargeServiceNoteLooks(const MSBDChargePowerSnap *last, int raw, int ext, MSBDChargeAdapter now) {
    if (!last || !last->valid) return 1;
    return raw != last->raw || ext != last->ext || now.watts != last->adapter.watts || now.familyCode != last->adapter.familyCode ||
           now.adapterID != last->adapter.adapterID || now.descriptionHash != last->adapter.descriptionHash;
}

// A start loop: 5 starts within 10 minutes -> the helper stays idle (holds nothing) for an hour, then works again (1.9.5; up to 1.9.4 for the rest of
// that run, which can be weeks, and the iPad charged to 100 %). An hour, not less: a job that really ends again and again lights the Lock Screen each
// time. An install restarts the job itself: that is no loop, so --reset (the package's prerm and postinst) forgets the starts.
#define MSBD_CHARGE_LOOP_REST 3600.0
static inline int MSBDChargeLoopOver(double idleSince, double now) { double t = now - idleSince; return idleSince > 0 && (t >= MSBD_CHARGE_LOOP_REST || t <= -MSBD_CHARGE_LOOP_REST); }
static inline int MSBDChargeStartLoop(const double *starts, int count, double now) {
    int recent = 0;
    for (int i = 0; i < count; i++) if (starts[i] > 0 && now - starts[i] >= 0 && now - starts[i] <= 600) recent++;
    return recent >= 5;
}
