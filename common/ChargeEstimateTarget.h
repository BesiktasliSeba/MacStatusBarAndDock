// ChargeEstimateTarget.h -- when the battery menu shows the time until full, and until what (with Settings > Status Bar > Battery Menu, 1.8.9.6;
// the estimate itself: common/ChargeEstimate.h). Plain C: tools/test-chargeestimate.c.
#pragma once
#include <stdint.h>
#include "ChargeLimit.h"
#include "ChargeEstimate.h"

// The percent the battery charges to now, for "... until N%" and for timing a percent. 0 = the estimate's place closed: no line, and nothing timed
// (the watch starts over, so a hold is never learned):
// - the battery menu off (or this piece of it, by the crash guard), the level not known, off the adapter;
// - a reason why the iPad is not charging (common/ChargeWhy.h, whyNow: too weak, too warm or too cold, held by iPadOS -- its 80% limit or Optimized
//   Charging --, not charging, full), or the Charge Limit's own hold or coming down (common/BatteryMenu.h MSBDBattOurHold);
// - at or above the target.
// Not the charging flag (1.9.1): it reads 1 while the battery gives charge out and it flips (KT's iPad, 19 Dec), and each flip closed the place and
// threw the watch away; the watch reads the current and the level instead (common/ChargeEstimate.h MSBDEstObserve).
// The target: the Charge Limit while the iPad charges to it (the charge limit job running, Charging, a limit on: 80, 85, 90 or 95); else 100 (no
// limit, Charge to Full Now, the monthly full charge).
static inline int MSBDEstTarget(int on, int known, int onAdapter, int percent, int whyNow, int ourHold, uint64_t word) {
    if (!on || !known || !onAdapter || whyNow != 0 || ourHold) return 0;
    int target = 100;
    if (((word >> 17) & 1) && MSBDChargeWordState(word) == kMSBDChargeStateCharging && MSBDChargeLimitOn(MSBDChargeWordLimit(word))) target = MSBDChargeWordLimit(word);
    return percent >= 0 && percent < target ? target : 0;
}

// The estimate's place while iPad is plugged in and not gaining (1.9.1): one plain line, a Mac battery menu's words for it (macOS 15's Control
// Center battery module: "Battery Is Not Charging"; the short form "Not Charging" is this menu's own line for the same state, common/ChargeWhy.h
// MSBDBattWhyLine), until the level really rises.
#define MSBD_EST_NOT_CHARGING_TEXT "Not Charging"
// The place open and no time to say yet (1.9.5.2, KT 24 Dec: iPad charging and nothing there): the words a Mac's battery menu had for it (macOS 10.15 and
// before: "Calculating Time Until Full"; macOS 15 has none), with the Charge Limit's percent where it charges to one.
#define MSBD_EST_CALCULATING_FULL_TEXT "Calculating Time Until Full\xE2\x80\xA6"
#define MSBD_EST_CALCULATING_TO_FORMAT "Calculating Time Until %d%%\xE2\x80\xA6"
enum { kMSBDEstSlotNone = 0, kMSBDEstSlotTime = 1, kMSBDEstSlotNotCharging = 2, kMSBDEstSlotCalculating = 3 };
// What the estimate's place says (t fed with this reading first: MSBDEstObserve): "Not Charging" while not gaining, else the time until the
// target -- at this reading's live rate, or the one of the last reading with charge going in through a reading of none (a dip in the current
// does not take the line away), or the pace learned nearest to the level (1.9.5.2) -- or that it is being calculated. Nothing only while the place
// is closed: then another line says why, or iPad is off the adapter or at the target.
static inline int MSBDEstSlotLine(const MSBDEstHistory *h, const MSBDEstTracker *t, double soc, double live, int target, char *buf, size_t n) {
    if (target <= 0 || !t || !buf || n == 0) return kMSBDEstSlotNone;
    if (t->noGain) { snprintf(buf, n, "%s", MSBD_EST_NOT_CHARGING_TEXT); return kMSBDEstSlotNotCharging; }
    double rate = isfinite(live) && live > 0 ? live : t->rate > 0 ? t->rate : MSBDEstPace(h, soc);
    if (MSBDEstLine(MSBDEstSecondsTo(h, soc, rate, target), target, buf, n)) return kMSBDEstSlotTime;
    if (target >= 100) snprintf(buf, n, "%s", MSBD_EST_CALCULATING_FULL_TEXT);
    else snprintf(buf, n, MSBD_EST_CALCULATING_TO_FORMAT, target);
    return kMSBDEstSlotCalculating;
}
// The job's line under the power source stays -- except one that says iPadOS charges ("Charging to 80%", "Charging to 100%", "Monthly Charge to
// 100%": the lines a reason why iPad is not charging takes the place of, common/ChargeLimit.h MSBDChargeWhyReplaces) while the estimate's place
// says it is not charging. The hold's own lines are never under it (the place is closed for them).
static inline int MSBDEstJobLineStays(int slot, uint64_t word) {
    return slot != kMSBDEstSlotNotCharging || !MSBDChargeWhyReplaces(MSBDChargeWordState(word));
}
