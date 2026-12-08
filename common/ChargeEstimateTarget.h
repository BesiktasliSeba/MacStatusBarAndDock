// ChargeEstimateTarget.h -- when the battery menu shows the time until full, and until what (Settings > Status Bar > Show Time Until Full, 1.8.9.6;
// the estimate itself: common/ChargeEstimate.h). Plain C: tools/test-chargeestimate.c.
#pragma once
#include <stdint.h>
#include "ChargeLimit.h"

// The switch as stored (Settings > Status Bar > Show Time Until Full): a boolean, else on -- never set is on, new installs and updaters alike (on
// by default, as a Mac's battery menu shows its time until fully charged). Battery Menu off turns it off too (MSBDSystemMenus.m).
static inline int MSBDEstSwitchOn(int isBool, int value) { return isBool ? value != 0 : 1; }

// The percent the battery charges to now, for "... until N%" and for timing a percent. 0 = no line, and nothing timed (the watch starts over, so a
// pause is never learned):
// - switched off, the level not known, off the adapter or not charging;
// - a reason why the iPad is not charging (common/ChargeWhy.h, whyNow: too weak, too warm or too cold, held by iPadOS -- its 80% limit or Optimized
//   Charging --, not charging, full), or the Charge Limit's own hold or coming down (common/BatteryMenu.h MSBDBattOurHold);
// - at or above the target.
// The target: the Charge Limit while the iPad charges to it (the charge limit job running, Charging, a limit on: 80, 85, 90 or 95); else 100 (no
// limit, Charge to Full Now, the monthly full charge).
static inline int MSBDEstTarget(int on, int known, int onAdapter, int charging, int percent, int whyNow, int ourHold, uint64_t word) {
    if (!on || !known || !onAdapter || !charging || whyNow != 0 || ourHold) return 0;
    int target = 100;
    if (((word >> 17) & 1) && MSBDChargeWordState(word) == kMSBDChargeStateCharging && MSBDChargeLimitOn(MSBDChargeWordLimit(word))) target = MSBDChargeWordLimit(word);
    return percent >= 0 && percent < target ? target : 0;
}
