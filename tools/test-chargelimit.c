// test-chargelimit.c -- Mac test of the Charge Limit's decisions (common/ChargeLimit.h, used by chargehelper/main.m): what the helper does at each
// battery level on and off power, the hold band (stop at the limit, charge again 5 % under it), coming down from above it, the full charges,
// the floor, the self-checks, the start loop, the cable and adapter-cut readings, and the state word the bar and Settings read.
#include <stdio.h>
#include <string.h>
#include "../common/ChargeLimit.h"
static int fails = 0, checks = 0;
static void Expect(const char *what, int got, int want) { checks++; if (got != want) { fails++; printf("FAIL  %s (got %d, want %d)\n", what, got, want); } else printf("PASS  %s\n", what); }
static MSBDChargeOut D(int limit, int soc, int plugged, int toFull, int prev) {
    MSBDChargeIn in = { limit, soc, plugged, toFull, prev, 1, 1, 1 };   // (coming down on: the cases below that need it off say so)
    return MSBDChargeDecide(in);
}
int main(void) {
    MSBDChargeOut o;
    Expect("stored 80 / 85 / 90 / 95 are limits", MSBDChargeLimitFromPref(80) + MSBDChargeLimitFromPref(85) + MSBDChargeLimitFromPref(90) + MSBDChargeLimitFromPref(95), 350);
    Expect("stored 100 is off", MSBDChargeLimitFromPref(100), kMSBDChargeLimitOff);
    Expect("missing (0) is off", MSBDChargeLimitFromPref(0), kMSBDChargeLimitOff);
    Expect("anything else (70, 81) is off: no hidden limits", MSBDChargeLimitFromPref(70) == kMSBDChargeLimitOff && MSBDChargeLimitFromPref(81) == kMSBDChargeLimitOff, 1);
    Expect("debug test limit 1-99 taken, 0 / 100 not", MSBDChargeTestLimit(57) == 57 && MSBDChargeTestLimit(0) == 0 && MSBDChargeTestLimit(100) == 0, 1);
    o = D(kMSBDChargeLimitOff, 100, 1, 0, kMSBDChargeAllow); Expect("limit off, on power at 100 %: iPadOS's own charging", o.action, kMSBDChargeAllow);
    Expect("  ... state off, not kept awake", o.state == kMSBDChargeStateOff && !o.keepAwake, 1);
    o = D(80, 95, 0, 0, kMSBDChargeHold); Expect("off the cable: nothing held (even right after a hold)", o.action, kMSBDChargeAllow);
    Expect("  ... state off", o.state, kMSBDChargeStateOff);
    o = D(80, 60, 1, 0, kMSBDChargeAllow); Expect("on power, 60 % under an 80 % limit: charging", o.action, kMSBDChargeAllow);
    Expect("  ... kept awake (or it would charge on past the limit in sleep)", o.keepAwake, 1);
    Expect("  ... state charging", o.state, kMSBDChargeStateCharging);
    o = D(80, 80, 1, 0, kMSBDChargeAllow); Expect("reaches 80 %: hold", o.action, kMSBDChargeHold);
    Expect("  ... on hold, not kept awake (the hold stays in sleep)", o.state == kMSBDChargeStateOnHold && !o.keepAwake, 1);
    o = D(80, 79, 1, 0, kMSBDChargeHold); Expect("held, drifts to 79: still held", o.action, kMSBDChargeHold);
    o = D(80, 76, 1, 0, kMSBDChargeHold); Expect("held, 76: still held", o.action, kMSBDChargeHold);
    o = D(80, 75, 1, 0, kMSBDChargeHold); Expect("held, 75 (5 % under): charging again", o.action, kMSBDChargeAllow);
    Expect("  ... kept awake again", o.keepAwake, 1);
    o = D(80, 77, 1, 0, kMSBDChargeAllow); Expect("charging, 77: goes on charging up to the limit (no stop inside the band)", o.action, kMSBDChargeAllow);
    o = D(80, 81, 1, 0, kMSBDChargeHold); Expect("held, the gauge settles to 81: still held, not cut", o.action, kMSBDChargeHold);
    o = D(80, 82, 1, 0, kMSBDChargeHold); Expect("held, 82: still held", o.action, kMSBDChargeHold);
    o = D(80, 83, 1, 0, kMSBDChargeHold); Expect("held, 83: coming down", o.action, kMSBDChargeDown);
    o = D(80, 81, 1, 0, kMSBDChargeAllow); Expect("charging, the level passes the limit between two readings (81): held there, not cut", o.action, kMSBDChargeHold);
    o = D(80, 82, 1, 0, kMSBDChargeAllow); Expect("plugged in at 82 % with an 80 % limit: held there (the end of a cut lights the Lock Screen)", o.action, kMSBDChargeHold);
    o = D(80, 83, 1, 0, kMSBDChargeAllow); Expect("plugged in at 83 %: coming down", o.action, kMSBDChargeDown);
    o = D(80, 100, 1, 0, kMSBDChargeAllow); Expect("plugged in at 100 % with an 80 % limit: coming down (adapter cut)", o.action, kMSBDChargeDown);
    Expect("  ... state coming down, kept awake (asleep it would take days)", o.state == kMSBDChargeStateComingDown && o.keepAwake, 1);
    o = D(80, 81, 1, 0, kMSBDChargeDown); Expect("coming down, 81: still coming down", o.action, kMSBDChargeDown);
    o = D(80, 80, 1, 0, kMSBDChargeDown); Expect("coming down, reaches 80: hold", o.action, kMSBDChargeHold);
    o = D(80, 78, 1, 0, kMSBDChargeDown); Expect("coming down, overshoots to 78: hold (inside the band)", o.action, kMSBDChargeHold);
    o = D(80, 74, 1, 0, kMSBDChargeDown); Expect("coming down, the gauge jumps to 74: charging", o.action, kMSBDChargeAllow);
    o = D(95, 96, 1, 0, kMSBDChargeAllow); Expect("95 % limit, at 96: held there", o.action, kMSBDChargeHold);
    o = D(95, 98, 1, 0, kMSBDChargeAllow); Expect("95 % limit, at 98: coming down", o.action, kMSBDChargeDown);
    o = D(80, 82, 1, 0, kMSBDChargeDown); Expect("coming down, 82: still coming down (no stop short of the limit once cut)", o.action, kMSBDChargeDown);
    o = D(80, 90, 1, 1, kMSBDChargeHold); Expect("Charge to Full Now: charging past the limit", o.action, kMSBDChargeAllow);
    Expect("  ... state charging to full, not kept awake (no limit to catch)", o.state == kMSBDChargeStateToFull && !o.keepAwake, 1);
    o = D(80, 100, 1, 1, kMSBDChargeAllow); Expect("Charge to Full Now at 100 %: left to iPadOS", o.action, kMSBDChargeAllow);
    o = D(80, 19, 1, 0, kMSBDChargeHold); Expect("19 %: never held (the floor)", o.action, kMSBDChargeAllow);
    Expect("  ... kept awake (charging toward the limit all the same)", o.keepAwake, 1);
    o = D(10, 15, 1, 0, kMSBDChargeHold); Expect("a test limit of 10, at 15: the floor wins, charging", o.action, kMSBDChargeAllow);
    MSBDChargeIn stopped = { 80, 100, 1, 0, kMSBDChargeHold, 0, 1, 1 };
    o = MSBDChargeDecide(stopped); Expect("tweak not meant to run (safe mode, untested iPadOS) or a start loop: nothing held", o.action, kMSBDChargeAllow);
    Expect("  ... state stopped", o.state, kMSBDChargeStateStopped);
    double day = 86400;
    Expect("full charge due 30 days after the last full", MSBDChargeCalibrationDue(31 * day, 1 * day, 0, 1), 1);
    Expect("  ... not after 29 days", MSBDChargeCalibrationDue(30 * day, 1.5 * day, 0, 1), 0);
    Expect("  ... never seen full: counted from the first start (a new install does not begin with one)", MSBDChargeCalibrationDue(10 * day, 0, 1 * day, 1), 0);
    Expect("  ... nor with the limit off", MSBDChargeCalibrationDue(100 * day, 1 * day, 0, 0), 0);
    Expect("full charge done after an hour at full", MSBDChargeCalibrationDone(1000, 1000 + 3600), 1);
    Expect("  ... not after 59 minutes", MSBDChargeCalibrationDone(1000, 1000 + 3540), 0);
    Expect("self-check: allowed, plugged, not charging at 60 % for 3 min: pulse", MSBDChargeNeedsPulse(kMSBDChargeAllow, 1, 0, 0, 60, 180, 9999), 1);
    Expect("  ... not before the battery's 120 s settle and more (170 s)", MSBDChargeNeedsPulse(kMSBDChargeAllow, 1, 0, 0, 60, 170, 9999), 0);
    Expect("  ... not at 96 % (iPadOS itself stops near full)", MSBDChargeNeedsPulse(kMSBDChargeAllow, 1, 0, 0, 96, 999, 9999), 0);
    Expect("  ... not when full", MSBDChargeNeedsPulse(kMSBDChargeAllow, 1, 0, 1, 60, 999, 9999), 0);
    Expect("  ... not while holding", MSBDChargeNeedsPulse(kMSBDChargeHold, 1, 0, 0, 60, 999, 9999), 0);
    Expect("  ... not twice in 10 minutes", MSBDChargeNeedsPulse(kMSBDChargeAllow, 1, 0, 0, 60, 999, 300), 0);
    // the hold and the cut checked against the battery (MSBDChargeLeverCheck, for a stretch of charge going in: charge in, for how long, raised again
    // in it, since when, the level's rise since it began, raise-agains earlier in the plug-in)
    Expect("lever: charge going in for 2 minutes: raised again", MSBDChargeLeverCheck(1, 120, 0, 0, 1, 0), kMSBDLeverRaiseAgain);
    Expect("  ... for 100 s (the battery settling): wait", MSBDChargeLeverCheck(1, 100, 0, 0, 0, 0), kMSBDLeverFine);
    Expect("  ... raised again and still in 2 minutes later: it does not take here", MSBDChargeLeverCheck(1, 300, 1, 120, 2, 1), kMSBDLeverIgnored);
    Expect("  ... raised again, 1 minute later: wait", MSBDChargeLeverCheck(1, 200, 1, 60, 2, 1), kMSBDLeverFine);
    Expect("  ... the level 3 % above where the stretch began, not raised again yet: raised again first (a lapse, issue #13), not given up",
           MSBDChargeLeverCheck(1, 30, 0, 0, 3, 0), kMSBDLeverFine);
    Expect("  ... the same 2 minutes into the stretch: raised again", MSBDChargeLeverCheck(1, 120, 0, 0, 5, 0), kMSBDLeverRaiseAgain);
    Expect("  ... the level 3 % up after the raise-again: it does not take, at once", MSBDChargeLeverCheck(1, 30, 1, 30, 3, 1), kMSBDLeverIgnored);
    Expect("  ... raised again 3 times in the plug-in: a 4th stretch 2 minutes on gives it up", MSBDChargeLeverCheck(1, 120, 0, 0, 0, 3), kMSBDLeverIgnored);
    Expect("  ... after 2: raised again", MSBDChargeLeverCheck(1, 120, 0, 0, 0, 2), kMSBDLeverRaiseAgain);
    double raisedAt[3] = { 10000, 20000, 30000 }, h6 = 6 * 3600;
    Expect("raise-agains that count: 3 in the last 6 hours", MSBDChargeLeverRaisesSince(raisedAt, 3, 30000 + 60), 3);
    Expect("  ... the first 6 hours ago or more: given back (a lapse once a night is raised again every night)", MSBDChargeLeverRaisesSince(raisedAt, 3, 10000 + h6), 2);
    Expect("  ... all of them over 6 hours ago: none", MSBDChargeLeverRaisesSince(raisedAt, 3, 30000 + h6 + 1), 0);
    Expect("  ... an empty slot, or one after now (the clock set back), does not count", MSBDChargeLeverRaisesSince((double[3]){ 0, 40000, 20000 }, 3, 30000), 1);
    Expect("  ... no charge in (a trickle or a load the adapter cannot carry): it takes", MSBDChargeLeverCheck(0, 0, 1, 500, 0, 1), kMSBDLeverFine);
    Expect("  ... the level 3 % up with no charge in (a gauge correction during a long hold): it takes", MSBDChargeLeverCheck(0, 0, 0, 0, 3, 0), kMSBDLeverFine);
    Expect("  ... no current reading (unknown) for 2 minutes: not \"it takes\", raised again", MSBDChargeLeverCheck(-1, 120, 0, 0, 0, 0), kMSBDLeverRaiseAgain);
    Expect("  ... unknown, raised again 2 minutes before: given up (iPadOS's own charging)", MSBDChargeLeverCheck(-1, 300, 1, 120, 0, 1), kMSBDLeverIgnored);
    Expect("  ... unknown, the level 3 % up after 30 s: no verdict from the level alone", MSBDChargeLeverCheck(-1, 30, 0, 0, 3, 0), kMSBDLeverFine);
    Expect("  ... unknown, raised again, the level 3 % up after 30 s: no verdict from the level alone", MSBDChargeLeverCheck(-1, 30, 1, 30, 3, 1), kMSBDLeverFine);
    Expect("hold seen to take: up 2 minutes, no charge in, at 60 %", MSBDChargeHoldSeenTaking(0, 120, 0, 60), 1);
    Expect("  ... not 100 s up (settling), nor with charge in or unknown", MSBDChargeHoldSeenTaking(0, 100, 0, 60) || MSBDChargeHoldSeenTaking(1, 500, 0, 60) ||
           MSBDChargeHoldSeenTaking(-1, 500, 0, 60), 0);
    Expect("  ... nor full or at 95 % and over (iPadOS charges nothing there either)", MSBDChargeHoldSeenTaking(0, 500, 1, 100) || MSBDChargeHoldSeenTaking(0, 500, 0, 95), 0);
    Expect("can't-pause state's number in the state word (the bar and Settings read it)", kMSBDChargeStateCantHold, 7);
    Expect("a hold that did not take, remembered: the same adapter on the same build 6 days on", MSBDChargeHoldKnownIgnored("22F76|e0024005|", 1000, "22F76|e0024005|", 1000 + 6 * day), 1);
    Expect("  ... not after 7 days", MSBDChargeHoldKnownIgnored("22F76|e0024005|", 1000, "22F76|e0024005|", 1000 + 7 * day), 0);
    Expect("  ... not with another adapter, nor on another build", MSBDChargeHoldKnownIgnored("22F76|e0024005|", 1000, "22F76|e0004003|usb brick", 2000) ||
           MSBDChargeHoldKnownIgnored("22F76|e0024005|", 1000, "22G86|e0024005|", 2000), 0);
    Expect("  ... nor with the clock set back before it", MSBDChargeHoldKnownIgnored("22F76|e0024005|", 5000, "22F76|e0024005|", 4000), 0);
    // 275: a hold given up moves to the SMC's own charge inhibit (CHTE) only for powerd's ChargeInhibit on an SMC iPad whose SMC has it
    Expect("275: powerd's hold lets charge in on an SMC iPad with CHTE, never seen to take: moved to CHTE", MSBDChargeHoldToSmc(1, 0, 0, 0, 0, 1), 1);
    Expect("  ... not on unknown readings", MSBDChargeHoldToSmc(-1, 0, 0, 0, 0, 1), 0);
    Expect("  ... not for the PMU key, nor iPadOS's own charge limit", MSBDChargeHoldToSmc(1, 1, 0, 0, 0, 1) || MSBDChargeHoldToSmc(1, 0, 1, 0, 0, 1), 0);
    Expect("  ... not when it is CHTE that lets charge in (given up as before)", MSBDChargeHoldToSmc(1, 0, 0, 1, 0, 1), 0);
    Expect("  ... not for a hold that took earlier in this plug-in (a lapse of a working hold)", MSBDChargeHoldToSmc(1, 0, 0, 0, 1, 1), 0);
    Expect("  ... not without CHTE", MSBDChargeHoldToSmc(1, 0, 0, 0, 0, 0), 0);
    MSBDChargeIn ig = { 80, 82, 1, 0, kMSBDChargeHold, 1, 1, 1, 1, 0, 0 };
    o = MSBDChargeDecide(ig); Expect("hold given up for the plug-in: nothing held, nothing cut, not kept awake, state can't pause", o.action == kMSBDChargeAllow && !o.keepAwake && o.state == kMSBDChargeStateCantHold, 1);
    ig.soc = 100; o = MSBDChargeDecide(ig); Expect("  ... at 100 % too: no cut (it would only come back at the band's top)", o.action, kMSBDChargeAllow);
    ig.toFull = 1; o = MSBDChargeDecide(ig); Expect("  ... Charge to Full Now still says charging to full", o.state, kMSBDChargeStateToFull);
    MSBDChargeIn trial = { 80, 85, 1, 0, kMSBDChargeHold, 1, 1, 1, 0, 0, 1 };
    o = MSBDChargeDecide(trial); Expect("hold on trial (charge still going in), level 85: held, no cut while the check decides", o.action, kMSBDChargeHold);
    trial.holdOnTrial = 0; o = MSBDChargeDecide(trial); Expect("  ... a hold that took, the gauge at 85: coming down as before", o.action, kMSBDChargeDown);
    MSBDChargeIn re = { 80, 90, 1, 0, kMSBDChargeAllow, 1, 1, 1, 0, 0, 0, 1 };
    o = MSBDChargeDecide(re); Expect("a remembered hold tried again, plugged in at 90 %: held where it is (no cut), not kept awake",
                                     o.action == kMSBDChargeHold && o.state == kMSBDChargeStateOnHold && !o.keepAwake, 1);
    re.soc = 70; o = MSBDChargeDecide(re); Expect("  ... at 70 %: charging to the limit, not kept awake", o.action == kMSBDChargeAllow && o.state == kMSBDChargeStateCharging && !o.keepAwake, 1);
    re.soc = 80; o = MSBDChargeDecide(re); Expect("  ... at the limit: held", o.action, kMSBDChargeHold);
    re.soc = 90; re.holdIgnored = 1; o = MSBDChargeDecide(re); Expect("  ... given up again: \"can't pause charging\"", o.action == kMSBDChargeAllow && o.state == kMSBDChargeStateCantHold, 1);
    re.holdIgnored = 0; re.holdRetried = 0; o = MSBDChargeDecide(re); Expect("  ... not tried (none remembered), at 90 %: coming down as always", o.action == kMSBDChargeDown && o.keepAwake, 1);
    // the trial at 95 % and over: no charge goes in there with or without a hold once topped up, so nothing can show it takes
    MSBDChargeIn top = { 80, 100, 1, 0, kMSBDChargeAllow, 1, 1, 1, 0, 0, 0, 1 };
    o = MSBDChargeDecide(top); Expect("a remembered hold, plugged in (or woken) at 100 %: not tried up there (nothing held), \"can't pause\" as remembered",
                                      o.action == kMSBDChargeAllow && o.state == kMSBDChargeStateCantHold && !o.keepAwake, 1);
    top.soc = 95; o = MSBDChargeDecide(top); Expect("  ... at 95 % too", o.action == kMSBDChargeAllow && o.state == kMSBDChargeStateCantHold, 1);
    top.soc = 94; o = MSBDChargeDecide(top); Expect("  ... at 94 % (iPadOS charges there): tried, held where it is", o.action == kMSBDChargeHold && o.state == kMSBDChargeStateOnHold, 1);
    top.soc = 96; top.prev = kMSBDChargeHold; top.holdOnTrial = 1; o = MSBDChargeDecide(top);
    Expect("  ... tried at 94 %, charge going in, the level at 96 % meanwhile: kept up until its check decides", o.action, kMSBDChargeHold);
    top.holdOnTrial = 0; o = MSBDChargeDecide(top); Expect("  ... at 96 % with no charge going in: let go (it cannot be seen to take there)", o.action == kMSBDChargeAllow && o.state == kMSBDChargeStateCantHold, 1);
    top.holdRetried = 0; top.prev = kMSBDChargeAllow; o = MSBDChargeDecide(top); Expect("  ... none remembered, at 96 %: coming down as always", o.action, kMSBDChargeDown);
    // the hold's check under way (charge going in while it is up): kept awake while held, so that it can finish
    MSBDChargeIn chk = { 80, 80, 1, 0, kMSBDChargeHold, 1, 1, 1, 0, 0, 0, 0, 1 };
    o = MSBDChargeDecide(chk); Expect("charge going in while on hold at the limit: held, kept awake (the check's minutes: asleep it never finishes)",
                                      o.action == kMSBDChargeHold && o.state == kMSBDChargeStateOnHold && o.keepAwake, 1);
    chk.soc = 86; chk.holdOnTrial = 1; o = MSBDChargeDecide(chk); Expect("  ... the level passing the band meanwhile: held on trial, kept awake", o.action == kMSBDChargeHold && o.keepAwake, 1);
    chk.holdRetried = 1; o = MSBDChargeDecide(chk); Expect("  ... a remembered hold tried again: kept awake for its check too, no cut", o.action == kMSBDChargeHold && o.keepAwake, 1);
    chk.holdRetried = 0; chk.holdIgnored = 1; o = MSBDChargeDecide(chk); Expect("  ... given up: nothing held, not kept awake", o.action == kMSBDChargeAllow && !o.keepAwake, 1);
    chk.holdIgnored = 0; chk.holdChecked = 0; o = MSBDChargeDecide(chk); Expect("  ... no charge going in (it takes): held, not kept awake (the hold stays in sleep)",
                                                                                o.action == kMSBDChargeHold && !o.keepAwake, 1);
    chk.soc = 70; chk.holdChecked = 1; o = MSBDChargeDecide(chk); Expect("  ... under the band (charging to the limit): kept awake as always", o.action == kMSBDChargeAllow && o.keepAwake, 1);
    MSBDChargeIn cutIg = { 80, 95, 1, 0, kMSBDChargeDown, 1, 1, 1, 0, 1, 0 };
    o = MSBDChargeDecide(cutIg); Expect("cut given up during a cut at 95 %: the cut ends, held where it is", o.action == kMSBDChargeHold && o.state == kMSBDChargeStateOnHold, 1);
    cutIg.prev = kMSBDChargeAllow; cutIg.soc = 100; o = MSBDChargeDecide(cutIg); Expect("  ... plugged in at 100 %: held, no cut", o.action, kMSBDChargeHold);
    double starts[6] = { 1000, 1100, 1200, 1300, 1400, 0 };
    Expect("5 starts in 10 minutes: a start loop", MSBDChargeStartLoop(starts, 6, 1500), 1);
    Expect("  ... 5 starts over 20 minutes: not", MSBDChargeStartLoop(starts, 6, 1000 + 1200), 0);
    Expect("  ... idle for an hour, not longer", MSBDChargeLoopOver(5000, 5000 + 3599) == 0 && MSBDChargeLoopOver(5000, 5000 + 3600) == 1, 1);
    Expect("  ... the clock set back: never stuck, nor ended by a second's step", MSBDChargeLoopOver(50000, 40000) == 1 && MSBDChargeLoopOver(50000, 49998) == 0, 1);
    Expect("  ... nothing to end where it was not idle", MSBDChargeLoopOver(0, 90000), 0);
    // the battery service as read on the iPads, 1 Nov (ct178): a cut shows on PMU iPads as the cable in but not connected, on SMC iPads in the
    // charger data only
    Expect("cut shown: PMU (17.5 / iPad 2: raw 1, connected 0, reason 0x80)", MSBDChargeCutShown(1, 0, 0x80, -1), 1);
    Expect("cut shown: SMC (A12Z: raw 0, connected 0, reasons 0x40000000000001 / 0x10001)", MSBDChargeCutShown(0, 0, 0x40000000000001ULL, 0x10001), 1);
    Expect("  ... SMC, inhibit reason only", MSBDChargeCutShown(0, 0, 0, 0x10001), 1);
    Expect("no cut: A12Z full on power (raw 1, connected 1, 0x1 / 0)", MSBDChargeCutShown(1, 1, 0x1, 0), 0);
    Expect("no cut: unplugged (raw 0, connected 0, no reasons)", MSBDChargeCutShown(0, 0, 0, 0), 0);
    Expect("no cut: M1 on hold (ChargeInhibit: reason 0x4001)", MSBDChargeCutShown(1, 1, 0x4001, 0), 0);
    Expect("no cut: no inhibit reason key (-1)", MSBDChargeCutShown(0, 0, 0, -1), 0);
    MSBDChargeAdapter a12z = { 13, 0xe0024005LL, 0, 0 }, a12zOut = { 0, 0xe0024005LL, 0, 0 };
    MSBDChargeAdapter m1 = { 17, (long long)0xFFFFFFFFE0024005ULL, 0, 4242 }, m1Keyboard = { 3, 0, 0, 777 };
    Expect("cable read as in: raw 1", MSBDChargePlugged(1, 0, a12z, a12zOut), 1);
    Expect("cable during our cut (SMC reads raw 0): the same adapter -> in", MSBDChargePlugged(0, 1, a12z, a12z), 1);
    Expect("  ... A12Z unplugged during the cut (0 W) -> out", MSBDChargePlugged(0, 1, a12z, a12zOut), 0);
    Expect("  ... M1 unplugged during the cut (its keyboard's 3 W) -> out", MSBDChargePlugged(0, 1, m1, m1Keyboard), 0);
    Expect("raw 0 and no cut of ours -> out (an adapter reading alone is not the cable: M1 keyboard)", MSBDChargePlugged(0, 0, m1, m1), 0);
    Expect("our cut but no adapter figure when it went up -> in until the limit (no way to tell)", MSBDChargePlugged(0, 1, a12zOut, a12zOut), 1);
    MSBDChargeAdapter a12z9 = { 9, 0xe0024005LL, 0, 0 }, other = { 13, 0xe0004003LL, 0, 0 };
    Expect("  ... the adapter renegotiating (13 -> 9 W) during the cut: still in", MSBDChargePlugged(0, 1, a12z, a12z9), 1);
    Expect("  ... another kind of adapter (unplugged, another plugged in): out", MSBDChargePlugged(0, 1, a12z, other), 0);
    // 18 Dec, a 20 W USB-C charger: in the plug-in's first second its watts, kind and name, no ID yet
    MSBDChargeAdapter early = { 20, (long long)0xFFFFFFFFE000400AULL, 0, 4242 }, full = { 20, (long long)0xFFFFFFFFE000400AULL, 28687, 4242 };
    MSBDChargeAdapter otherID = { 20, (long long)0xFFFFFFFFE000400AULL, 28690, 4242 }, otherName = { 20, (long long)0xFFFFFFFFE000400AULL, 28687, 77 };
    Expect("  ... the cut up in the plug-in's first second (no ID yet), then the ID read: still in", MSBDChargePlugged(0, 1, early, full), 1);
    Expect("  ... the ID known at the cut, a look without one (a plug-in settling): the same", MSBDChargeSameAdapter(full, early), 1);
    Expect("  ... another ID, both read: another adapter, out", MSBDChargePlugged(0, 1, full, otherID), 0);
    Expect("  ... no ID yet but another name: another adapter, out", MSBDChargePlugged(0, 1, early, otherName), 0);
    MSBDChargeIn noCut = { 80, 100, 1, 0, kMSBDChargeAllow, 1, 0, 1 };
    o = MSBDChargeDecide(noCut); Expect("at 100 % with a new cut not allowed now: held there instead", o.action == kMSBDChargeHold && o.state == kMSBDChargeStateOnHold, 1);
    noCut.prev = kMSBDChargeDown; noCut.soc = 90;
    o = MSBDChargeDecide(noCut); Expect("  ... an ongoing cut goes on to the limit all the same", o.action, kMSBDChargeDown);
    // coming down switched off: above the limit on power, held where it is
    Expect("coming down is on unless switched off", kMSBDChargeComeDownDefault, 1);
    MSBDChargeIn hold = { 80, 100, 1, 0, kMSBDChargeAllow, 1, 1, 0 };
    o = MSBDChargeDecide(hold); Expect("coming down off, plugged in at 100 %: held there", o.action == kMSBDChargeHold && o.state == kMSBDChargeStateOnHold, 1);
    Expect("  ... not kept awake (the hold stays in sleep)", o.keepAwake, 0);
    hold.prev = kMSBDChargeDown; hold.soc = 90;
    o = MSBDChargeDecide(hold); Expect("  ... switched off during a cut at 90 %: the cut ends, held there", o.action, kMSBDChargeHold);
    hold.prev = kMSBDChargeHold; hold.soc = 95;
    o = MSBDChargeDecide(hold); Expect("  ... held at 95 %, stays held", o.action, kMSBDChargeHold);
    hold.prev = kMSBDChargeAllow; hold.soc = 60;
    o = MSBDChargeDecide(hold); Expect("  ... under the limit: charging to it as always", o.action == kMSBDChargeAllow && o.keepAwake, 1);
    hold.soc = 80;
    o = MSBDChargeDecide(hold); Expect("  ... at the limit: hold", o.action, kMSBDChargeHold);
    hold.plugged = 0; hold.soc = 100;
    o = MSBDChargeDecide(hold); Expect("  ... off the cable: nothing held", o.action, kMSBDChargeAllow);
    Expect("cut allowed: never cut before", MSBDChargeCutAllowed(5000, 0, 0), 1);
    Expect("  ... not 20 minutes after the last start", MSBDChargeCutAllowed(1000 + 1200, 1000, 0), 0);
    Expect("  ... again after 30 minutes", MSBDChargeCutAllowed(1000 + 1800, 1000, 0), 1);
    Expect("  ... not after a misread cable in this plug-in", MSBDChargeCutAllowed(99999, 1000, 1), 0);
    uint64_t w = MSBDChargeStateWord(kMSBDChargeStateOnHold, 80, 1);
    Expect("state word: state", MSBDChargeWordState(w), kMSBDChargeStateOnHold);
    Expect("state word: limit", MSBDChargeWordLimit(w), 80);
    Expect("state word: on power", MSBDChargeWordPlugged(w), 1);
    Expect("no helper running (word 0): off, limit off", MSBDChargeWordState(0) == kMSBDChargeStateOff && MSBDChargeWordLimit(0) == kMSBDChargeLimitOff, 1);
    Expect("state word: the monthly full charge's own state", MSBDChargeWordState(MSBDChargeStateWord(kMSBDChargeStateMonthlyFull, 80, 1)), kMSBDChargeStateMonthlyFull);
    // the Charging group's footer and its Charge to Full Now row (Settings > Battery > Battery Health)
    char t[600];
    MSBDChargeFooterText(MSBDChargeStateWord(kMSBDChargeStateOnHold, 80, 1), 80, 1, 0, t, sizeof t);
    Expect("footer: on hold says so, then what the limit does", strstr(t, "Charging on hold. iPad is using the power adapter.") == t && strstr(t, "stops at 80% to reduce battery wear and starts again at 75%") != NULL, 1);
    MSBDChargeFooterText(MSBDChargeStateWord(kMSBDChargeStateCharging, 85, 1), 85, 1, 0, t, sizeof t);
    Expect("footer: charging to the limit", strstr(t, "Charging to 85%.") == t, 1);
    MSBDChargeFooterText(MSBDChargeStateWord(kMSBDChargeStateComingDown, 80, 1), 80, 1, 0, t, sizeof t);
    Expect("footer: coming down", strstr(t, "Using the battery until it is down to 80%, then charging on hold.") == t, 1);
    MSBDChargeFooterText(MSBDChargeStateWord(kMSBDChargeStateToFull, 80, 1), 80, 1, 0, t, sizeof t);
    Expect("footer: Charge to Full Now", strstr(t, "Charging to 100% until iPad is unplugged.") == t, 1);
    MSBDChargeFooterText(MSBDChargeStateWord(kMSBDChargeStateMonthlyFull, 90, 1), 90, 1, 0, t, sizeof t);
    Expect("footer: the monthly full charge", strstr(t, "Monthly full charge: charging to 100%, then back to 90%.") == t, 1);
    MSBDChargeFooterText(MSBDChargeStateWord(kMSBDChargeStateOff, 80, 0), 80, 1, 0, t, sizeof t);
    Expect("footer: off the cable, no status line", strncmp(t, "While iPad is plugged in", 24) == 0, 1);
    MSBDChargeFooterText(MSBDChargeStateWord(kMSBDChargeStateStopped, 80, 1), 80, 1, 0, t, sizeof t);
    Expect("footer: the tweak off -> paused", strstr(t, "Charge Limit is paused while MacStatusBar&Dock is off.") == t, 1);
    MSBDChargeFooterText(0, 80, 1, 0, t, sizeof t);
    Expect("footer: a limit set but no helper running -> said", strstr(t, "Charge Limit is not running right now.") == t, 1);
    MSBDChargeFooterText(MSBDChargeStateWord(kMSBDChargeStateOff, 100, 1), 100, 1, 0, t, sizeof t);
    Expect("footer: the limit off -> what it would do, nothing else", strncmp(t, "Stops charging at the level you choose", 38) == 0, 1);
    MSBDChargeFooterText(MSBDChargeStateWord(kMSBDChargeStateOnHold, 80, 1), 90, 1, 0, t, sizeof t);
    Expect("footer: just changed 80 -> 90: the status from the helper (80), the rule from the setting (90)", strstr(t, "Charging on hold.") == t && strstr(t, "stops at 90%") != NULL, 1);
    MSBDChargeFooterText(MSBDChargeStateWord(kMSBDChargeStateOnHold, 80, 1), 80, 0, 0, t, sizeof t);
    Expect("footer: coming down off -> held where it is, no monthly full charge", strstr(t, "Plugged in above 80%, iPad keeps its charge where it is.") != NULL && strstr(t, "once a month") == NULL, 1);
    Expect("Charge to Full Now offered: on hold on power", MSBDChargeOffersFullNow(MSBDChargeStateWord(kMSBDChargeStateOnHold, 80, 1), 80), 1);
    Expect("  ... coming down", MSBDChargeOffersFullNow(MSBDChargeStateWord(kMSBDChargeStateComingDown, 80, 1), 80), 1);
    Expect("  ... not while already charging to full", MSBDChargeOffersFullNow(MSBDChargeStateWord(kMSBDChargeStateToFull, 80, 1), 80), 0);
    Expect("  ... not off the cable", MSBDChargeOffersFullNow(MSBDChargeStateWord(kMSBDChargeStateOff, 80, 0), 80), 0);
    Expect("  ... not with the limit off", MSBDChargeOffersFullNow(MSBDChargeStateWord(kMSBDChargeStateOff, 100, 1), 100), 0);
    Expect("  ... not with no helper running", MSBDChargeOffersFullNow(0, 80), 0);
    Expect("  ... not while charging can't be paused (it charges as usual anyway)", MSBDChargeOffersFullNow(MSBDChargeStateWord(kMSBDChargeStateCantHold, 80, 1), 80), 0);
    MSBDChargeFooterText(MSBDChargeStateWord(kMSBDChargeStateCantHold, 80, 1), 80, 1, 0, t, sizeof t);
    Expect("footer: can't pause charging with this adapter, said first", strstr(t, "iPad can't pause charging with this power adapter, so it charges as usual until it is unplugged.") == t, 1);
    // 1.8.8.1 BATTWHY: why iPad is not charging on the adapter, in the state word (bits 18-21, the adapter's watts 24-31: common/ChargeWhy.h) and the footer
    uint64_t weak = MSBDChargeStateWord(kMSBDChargeStateCharging, 80, 1) | MSBDChargeWhyBits(kMSBDWhyTooWeak, 7);
    Expect("state word with a reason: too weak and 7 W read back", MSBDChargeWordWhy(weak) == kMSBDWhyTooWeak && MSBDChargeWordWatts(weak) == 7, 1);
    Expect("  ... the state, limit, on power and running bits as without it", MSBDChargeWordState(weak) == kMSBDChargeStateCharging && MSBDChargeWordLimit(weak) == 80
           && MSBDChargeWordPlugged(weak) == 1 && ((weak >> 17) & 1) == 1, 1);
    uint64_t all = MSBDChargeStateWord(kMSBDChargeStateOnHold, 80, 1) | 0xfffc0000ULL;   // (bits 18-31 all set: what a reader before 1.8.8.1 must not see)
    Expect("  ... bits 18-31 all set: every reader before 1.8.8.1 (state, limit, on power, Charge to Full Now, the footer) reads the word as before",
           MSBDChargeWordState(all) == kMSBDChargeStateOnHold && MSBDChargeWordLimit(all) == 80 && MSBDChargeWordPlugged(all) == 1 && MSBDChargeOffersFullNow(all, 80) == MSBDChargeOffersFullNow(MSBDChargeStateWord(kMSBDChargeStateOnHold, 80, 1), 80), 1);
    Expect("  ... watts only with \"too weak\" (the word changes only when what is shown does), at most 255; none and unknown reasons: no bits",
           MSBDChargeWordWatts(MSBDChargeStateWord(1, 80, 1) | MSBDChargeWhyBits(kMSBDWhyNotCharging, 7)) == 0 && MSBDChargeWordWatts(MSBDChargeStateWord(1, 80, 1) | MSBDChargeWhyBits(kMSBDWhyTooWeak, 300)) == 255
           && MSBDChargeWhyBits(kMSBDWhyNone, 7) == 0 && MSBDChargeWhyBits(9, 7) == 0 && MSBDChargeWhyBits(-1, 7) == 0, 1);
    Expect("  ... no job running (bit 17 off): no reason, no watts", MSBDChargeWordWhy(weak & ~(1ULL << 17)) == kMSBDWhyNone && MSBDChargeWordWatts(weak & ~(1ULL << 17)) == 0, 1);
    for (int r = kMSBDWhyNotCharging; r <= kMSBDWhyFull; r++)
        if (MSBDChargeWordWhy(MSBDChargeStateWord(kMSBDChargeStateCharging, 80, 1) | MSBDChargeWhyBits(r, 0)) != r) Expect("  ... every reason round-trips", r, -1);
    Expect("which job states a reason takes the place of: charging to the limit, to full, the monthly full charge; never can't be paused, on hold, coming down, off, stopped",
           MSBDChargeWhyReplaces(kMSBDChargeStateCharging) && MSBDChargeWhyReplaces(kMSBDChargeStateToFull) && MSBDChargeWhyReplaces(kMSBDChargeStateMonthlyFull) && !MSBDChargeWhyReplaces(kMSBDChargeStateCantHold)
           && !MSBDChargeWhyReplaces(kMSBDChargeStateOnHold) && !MSBDChargeWhyReplaces(kMSBDChargeStateComingDown) && !MSBDChargeWhyReplaces(kMSBDChargeStateOff) && !MSBDChargeWhyReplaces(kMSBDChargeStateStopped), 1);
    // (1.8.8.1, review of the line) can't be paused is the only word on why the battery is above the limit: a reason is said before it, it stays
    int before = 1;
    for (int s = kMSBDChargeStateOff; s <= kMSBDChargeStateCantHold; s++) if (MSBDChargeWhyBefore(s) != (s == kMSBDChargeStateCantHold)) before = 0;
    Expect("  ... the one a reason is said before, the line kept after it: can't be paused, no other", before, 1);
    MSBDChargeFooterText(weak, 80, 1, 0, t, sizeof t);
    Expect("footer, KT's 7 W case after 3 minutes: the reason in place of \"Charging to 80%.\", then what the limit does",
           strstr(t, "Not charging: the power adapter (7 W) gives less power than iPad is using.\n\nWhile iPad is plugged in, charging stops at 80%") == t && !strstr(t, "Charging to 80%"), 1);
    MSBDChargeFooterText(MSBDChargeStateWord(kMSBDChargeStateCharging, 80, 1) | MSBDChargeWhyBits(kMSBDWhyTooWeak, 0), 80, 1, 0, t, sizeof t);
    Expect("  ... no watts known: \"Not charging: the power adapter gives less power than iPad is using.\"", strstr(t, "Not charging: the power adapter gives less power than iPad is using.\n\n") == t, 1);
    struct { int state, why; const char *line; } fw[] = {
        { kMSBDChargeStateCharging, kMSBDWhyTooWarm, "Not charging: the battery is too warm.\n\n" },
        { kMSBDChargeStateCharging, kMSBDWhyTooCold, "Not charging: the battery is too cold.\n\n" },
        { kMSBDChargeStateCharging, kMSBDWhyHeldByIPadOS, "Charging is on hold by iPadOS.\n\n" },
        { kMSBDChargeStateCharging, kMSBDWhyOnHold, "Charging is on hold.\n\n" },
        { kMSBDChargeStateToFull, kMSBDWhyFull, "Fully charged.\n\n" },
        { kMSBDChargeStateMonthlyFull, kMSBDWhyFull, "Fully charged.\n\n" },
        { kMSBDChargeStateCantHold, kMSBDWhyNotCharging, "Not charging. iPad can't pause charging with this power adapter, so it charges as usual until it is unplugged.\n\n" },
        { kMSBDChargeStateCantHold, kMSBDWhyFull, "Fully charged. iPad can't pause charging with this power adapter, so it charges as usual until it is unplugged.\n\n" },
        { kMSBDChargeStateCantHold, kMSBDWhyOnHold, "Charging is on hold. iPad can't pause charging with this power adapter, so it charges as usual until it is unplugged.\n\n" },
        { kMSBDChargeStateOnHold, kMSBDWhyNotCharging, "Charging on hold. iPad is using the power adapter.\n\n" },
        { kMSBDChargeStateComingDown, kMSBDWhyTooWeak, "Using the battery until it is down to 80%, then charging on hold.\n\n" },
        { kMSBDChargeStateCharging, kMSBDWhyNone, "Charging to 80%.\n\n" } };
    int fwOK = 1;
    for (unsigned i = 0; i < sizeof fw / sizeof fw[0]; i++) {
        MSBDChargeFooterText(MSBDChargeStateWord(fw[i].state, 80, 1) | MSBDChargeWhyBits(fw[i].why, 0), 80, 1, 0, t, sizeof t);
        if (strstr(t, fw[i].line) != t) { fwOK = 0; printf("      (state %d, reason %d: \"%.60s\")\n", fw[i].state, fw[i].why, t); }
    }
    Expect("  ... each reason's sentence (warm, cold, on hold by iPadOS, on hold, fully charged, not charging); can't be paused after its reason; our own hold and coming down keep theirs; no reason, as before", fwOK, 1);
    MSBDChargeFooterText(MSBDChargeStateWord(kMSBDChargeStateCantHold, 80, 1) | MSBDChargeWhyBits(kMSBDWhyTooWeak, 255), 80, 1, 1, t, sizeof t);
    Expect("  ... the longest: too weak at 255 W before can't pause, with Run on Power Adapter's text after it, whole (Settings' 600 bytes, the status's 320)",
           strstr(t, "Not charging: the power adapter (255 W) gives less power than iPad is using. " MSBD_CHARGE_CANT_PAUSE_TEXT "\n\nWhile iPad is plugged in, it runs on the power adapter") == t
           && strlen(t) > 26 && !strcmp(t + strlen(t) - 26, "iPad charges to 50% first."), 1);
    MSBDChargeFooterText(MSBDChargeStateWord(kMSBDChargeStateCharging, 80, 0) | MSBDChargeWhyBits(kMSBDWhyTooWeak, 7), 80, 1, 0, t, sizeof t);
    Expect("  ... off the cable: no status line, reason or not", strncmp(t, "While iPad is plugged in", 24) == 0, 1);
    // Run on Power Adapter: the level each plug-in holds (MSBDChargeAdapterLimit(limit, on, level at plug-in))
    Expect("Run on Power Adapter off: the Charge Limit as it is", MSBDChargeAdapterLimit(80, 0, 55), 80);
    Expect("  ... on, no limit, plugged in at 55 %: 55", MSBDChargeAdapterLimit(kMSBDChargeLimitOff, 1, 55), 55);
    Expect("  ... on, an 80 % limit, plugged in at 95 %: the limit (coming down to it first)", MSBDChargeAdapterLimit(80, 1, 95), 80);
    Expect("  ... on, an 80 % limit, plugged in at 60 %: 60", MSBDChargeAdapterLimit(80, 1, 60), 60);
    // 251: the floor is 50 % (was 20 %: an iPad plugged in again at 5 % after its battery ran flat was held at 20 %, ~1 hour of battery if the power went)
    Expect("  ... plugged in at 12 %: 50 (charged to the 50 % floor first, never held under it)", MSBDChargeAdapterLimit(kMSBDChargeLimitOff, 1, 12), 50);
    Expect("  ... plugged in at 5 % (after a dead battery), an 80 % limit: 50, not 20", MSBDChargeAdapterLimit(80, 1, 5), 50);
    Expect("  ... plugged in at 0 %: 50", MSBDChargeAdapterLimit(80, 1, 0), 50);
    Expect("  ... plugged in at 49 %: 50; at 50 %: 50; at 51 %: 51 (above the floor: the level it had, as before)",
           MSBDChargeAdapterLimit(80, 1, 49) == 50 && MSBDChargeAdapterLimit(80, 1, 50) == 50 && MSBDChargeAdapterLimit(80, 1, 51) == 51, 1);
    Expect("  ... the floor is under every Charge Limit Settings offers (80-95): never above the limit", MSBD_CHARGE_ADAPTER_FLOOR < 80 &&
           MSBDChargeAdapterLimit(80, 1, 5) <= 80 && MSBDChargeAdapterLimit(95, 1, 5) <= 95, 1);
    // 251: the plug-in over (MSBDChargePlugInOver(cable read, out since, now, adapter before, adapter now)): not at a blip of the source
    {
        MSBDChargeAdapter a = { 10, (long long)0xFFFFFFFFE000400AULL, 0, 77 }, other = { 20, (long long)0xFFFFFFFFE0024005ULL, 0, 99 }, none = { 0, 0, 0, 0 };
        Expect("plug-in over: never out: no", MSBDChargePlugInOver(1, 0, 1000, a, a), 0);
        Expect("  ... out 3 s (a hub's drop), seen while out: no", MSBDChargePlugInOver(0, 997, 1000, a, none), 0);
        Expect("  ... back after 3 s, the same adapter: no (a blip)", MSBDChargePlugInOver(1, 997, 1000, a, a), 0);
        Expect("  ... back after 7 s with no adapter figure yet: no (cannot tell: the same)", MSBDChargePlugInOver(1, 993, 1000, a, none), 0);
        Expect("  ... out 21 s (longer than the 20 s grace), seen while out: yes", MSBDChargePlugInOver(0, 979, 1000, a, none), 1);
        Expect("  ... back after 30 s, the same adapter: yes (a real unplug and plug-in)", MSBDChargePlugInOver(1, 970, 1000, a, a), 1);
        Expect("  ... back after 3 s with another adapter: yes", MSBDChargePlugInOver(1, 997, 1000, a, other), 1);
        Expect("  ... a clock that went back: no", MSBDChargePlugInOver(0, 2000, 1000, a, a), 0);
    }
    Expect("  ... plugged in full: 99 (held full, no top-ups; 100 would be no limit at all)", MSBDChargeAdapterLimit(kMSBDChargeLimitOff, 1, 100), 99);
    Expect("  ... no level yet (-1): the limit as it is", MSBDChargeAdapterLimit(80, 1, -1), 80);
    MSBDChargeFooterText(MSBDChargeStateWord(kMSBDChargeStateOnHold, 55, 1), 100, 1, 1, t, sizeof t);
    Expect("footer, Run on Power Adapter on and no limit: on hold now, then what it does", strstr(t, "Charging on hold. iPad is using the power adapter.") == t &&
           strstr(t, "it runs on the power adapter and its battery keeps the charge it had. Below 50%, iPad charges to 50% first.") != NULL, 1);
    MSBDChargeFooterText(MSBDChargeStateWord(kMSBDChargeStateOnHold, 80, 1), 80, 1, 1, t, sizeof t);
    Expect("  ... with an 80 % limit: up to 80%", strstr(t, "keeps the charge it had, up to 80%. Below 50%, iPad charges to 50% first.") != NULL, 1);
    Expect("Charge to Full Now offered with Run on Power Adapter on and no limit (the state word's level)", MSBDChargeOffersFullNow(MSBDChargeStateWord(kMSBDChargeStateOnHold, 55, 1), 100), 1);
    // a hold or cut an earlier job left with powerd: in the way only when it visibly blocks (MSBDChargeLeftoverInTheWay(hold, cut, action, cable,
    // adapter described, not charging, full, level, cut showing))
    Expect("leftover hold: charging allowed at 60 %, the cable in, the battery not charging: in the way", MSBDChargeLeftoverInTheWay(1, 0, kMSBDChargeAllow, 1, 1, 1, 0, 60, 0), 1);
    Expect("  ... off the cable: blocks nothing", MSBDChargeLeftoverInTheWay(1, 0, kMSBDChargeAllow, 0, 0, 1, 0, 60, 0), 0);
    Expect("  ... charging all the same (the A12Z on 18.5 ignores the hold): blocks nothing", MSBDChargeLeftoverInTheWay(1, 0, kMSBDChargeAllow, 1, 1, 0, 0, 60, 0), 0);
    Expect("  ... the job holds there itself: not in the way", MSBDChargeLeftoverInTheWay(1, 0, kMSBDChargeHold, 1, 1, 1, 0, 80, 0), 0);
    Expect("  ... full, or at 96 % (iPadOS's own stop near full): not in the way", MSBDChargeLeftoverInTheWay(1, 0, kMSBDChargeAllow, 1, 1, 1, 1, 100, 0) ||
           MSBDChargeLeftoverInTheWay(1, 0, kMSBDChargeAllow, 1, 1, 1, 0, 96, 0), 0);
    Expect("leftover cut showing on an SMC iPad (the cable reads as out, the adapter still described), the job not cutting: in the way",
           MSBDChargeLeftoverInTheWay(0, 1, kMSBDChargeAllow, 0, 1, 1, 0, 60, 1), 1);
    Expect("  ... not showing in the battery: blocks nothing", MSBDChargeLeftoverInTheWay(0, 1, kMSBDChargeAllow, 0, 1, 1, 0, 60, 0), 0);
    Expect("  ... no adapter described (unplugged): blocks nothing", MSBDChargeLeftoverInTheWay(0, 1, kMSBDChargeAllow, 0, 0, 1, 0, 60, 1), 0);
    Expect("  ... the job cuts itself: not in the way", MSBDChargeLeftoverInTheWay(0, 1, kMSBDChargeDown, 0, 1, 1, 0, 90, 1), 0);
    // SpringBoard after our cut ends (statusbar/ChargeQuiet.x): quiet for 20 s with the same adapter, as always with another one
    Expect("cut end: 3 s later, the same adapter -> chime and wake skipped", MSBDChargeQuietAfterCut(3, a12z, a12z), 1);
    Expect("  ... the adapter renegotiating (13 -> 9 W): still ours, skipped", MSBDChargeQuietAfterCut(3, a12z, a12z9), 1);
    Expect("  ... another adapter plugged in meanwhile: as always", MSBDChargeQuietAfterCut(3, a12z, other), 0);
    Expect("  ... 25 s later: as always", MSBDChargeQuietAfterCut(25, a12z, a12z), 0);
    Expect("  ... no adapter figure now (0 W): ours, skipped", MSBDChargeQuietAfterCut(5, a12z, a12zOut), 1);
    Expect("  ... a clock going backwards: as always", MSBDChargeQuietAfterCut(-1, a12z, a12z), 0);
    // raw mAh capacity scaling and PMU driver hold detection
    Expect("capacity scaling: 0-100 with MaxCapacity 100 or missing stays unchanged",
           MSBDChargePercentFromCapacity(17, 100) == 17 && MSBDChargePercentFromCapacity(80, -1) == 80 && MSBDChargePercentFromCapacity(-1, 6500) == -1, 1);
    Expect("  ... raw mAh (1105 of 6500 -> 17 %, 5200 of 6500 -> 80 %, clamped at 100 %)",
           MSBDChargePercentFromCapacity(1105, 6500) == 17 && MSBDChargePercentFromCapacity(5200, 6500) == 80 &&
           MSBDChargePercentFromCapacity(6600, 6500) == 100 && MSBDChargePercentFromCapacity(0, 6500) == 0, 1);
    Expect("PMU hold shown: ChargingOverride 2 or NotChargingReason bit 15",
           MSBDChargePMUHoldShown(2, 0) && MSBDChargePMUHoldShown(0, MSBD_NCR_PREDICTIVE) && !MSBDChargePMUHoldShown(0, 0), 1);
    // power-source callback filter: unchanged fuel-gauge telemetry skipped, real changes and crossed thresholds evaluated
    MSBDChargePowerSnap s0 = { .valid = 1, .soc = 80, .raw = 1, .ext = 1, .isCharging = 0, .full = 0, .chargeIn = 0, .draining = 0,
                               .cutShown = 0, .ncrKnown = 1, .ncr = 0x4000, .inhibit = 0, .tempBand = MSBDChargeTempBand(1, 2850), .adapter = a12z };
    MSBDChargePowerSnap s1 = s0;
    s1.tempBand = MSBDChargeTempBand(1, 2910);   // 28.50 C -> 29.10 C: same normal band
    Expect("power-source filter: steady hold telemetry (same band, 5 s later) skips full Evaluate",
           MSBDChargePowerSnapEqual(&s0, &s1) && !MSBDChargePowerShouldEvaluate(&s0, &s1, 1000.0, 1005.0, 1, 0), 1);
    Expect("  ... temperature bands separate cold, normal, warm, unknown",
           MSBDChargeTempBand(0, 2500) == 0 && MSBDChargeTempBand(1, 1000) == 1 && MSBDChargeTempBand(1, 1001) == 2 &&
           MSBDChargeTempBand(1, 3699) == 2 && MSBDChargeTempBand(1, 3700) == 3, 1);
    MSBDChargePowerSnap sSoc = s0; sSoc.soc = 75;
    Expect("  ... SOC change (80 -> 75) evaluates at once", MSBDChargePowerShouldEvaluate(&s0, &sSoc, 1000.0, 1005.0, 1, 0), 1);
    MSBDChargePowerSnap sChg = s0; sChg.chargeIn = 1;
    Expect("  ... charge going in (>100 mA / IsCharging) evaluates at once", MSBDChargePowerShouldEvaluate(&s0, &sChg, 1000.0, 1005.0, 1, 0), 1);
    MSBDChargePowerSnap sPlug = s0; sPlug.raw = 0; sPlug.ext = 0;
    Expect("  ... cable change evaluates at once", MSBDChargePowerShouldEvaluate(&s0, &sPlug, 1000.0, 1005.0, 1, 0), 1);
    MSBDChargePowerSnap sNil = {0};
    Expect("  ... invalid / nil snapshot always evaluates", MSBDChargePowerShouldEvaluate(&s0, &sNil, 1000.0, 1005.0, 1, 0) &&
           MSBDChargePowerShouldEvaluate(&sNil, &s0, 1000.0, 1005.0, 1, 0), 1);
    Expect("  ... crossed timing threshold evaluates once, then stays quiet",
           !MSBDChargeThresholdCrossed(900.0, 180.0, 1070.0, 1079.0) &&
           MSBDChargeThresholdCrossed(900.0, 180.0, 1070.0, 1080.0) &&
           !MSBDChargeThresholdCrossed(900.0, 180.0, 1080.0, 1085.0) &&
           MSBDChargePowerShouldEvaluate(&s0, &s1, 1070.0, 1080.0, 1, 1), 1);
    Expect("  ... wake after sleep gap (>=150 s fast, >=900 s slow) evaluates",
           MSBDChargePowerShouldEvaluate(&s0, &s1, 1000.0, 1150.0, 1, 0) &&
           !MSBDChargePowerShouldEvaluate(&s0, &s1, 1000.0, 1500.0, 0, 0) &&
           MSBDChargePowerShouldEvaluate(&s0, &s1, 1000.0, 1900.0, 0, 0), 1);
    MSBDChargePowerSnap sTrickle = s0; sTrickle.positiveAmp = 1;
    Expect("  ... PMU trickle transition (-20 mA -> +85 mA, IsCharging still 0) evaluates at once",
           !MSBDChargePowerSnapEqual(&s0, &sTrickle) && MSBDChargePowerShouldEvaluate(&s0, &sTrickle, 1000.0, 1005.0, 1, 0), 1);
    // pause stay-awake when on power below the limit with zero/negative current into the battery; keep stay-awake for any net charge (PMU trickle too)
    Expect("weak power: net current in: IsCharging 1 or positive Amperage (+87 mA PMU trickle with IsCharging 0)",
           MSBDChargeNetCurrentIn(1, 0, 0) && MSBDChargeNetCurrentIn(0, 1, 87) && MSBDChargeNetCurrentIn(0, 1, 1) &&
           !MSBDChargeNetCurrentIn(0, 1, 0) && !MSBDChargeNetCurrentIn(0, 1, -22) && !MSBDChargeNetCurrentIn(0, 1, -380) &&
           !MSBDChargeNetCurrentIn(0, 0, 87), 1);
    MSBDBattWhyIn bw = { .onAdapter = 1, .charging = 0, .ampKnown = 1, .amp = -380, .full = 0, .soc = 75, .ext = 1, .raw = 1, .watts = 2,
                         .ncrKnown = 1, .ncr = MSBD_NCR_NO_POWER, .inhibit = -1, .tempKnown = 1, .tempCC = 2400, .pmu = 1, .obc = 0, .ourHold = 0 };
    int wantPause = MSBD_CHARGE_WEAK_SLEEP_SHIPPED ? 1 : 0;
    Expect("weak power: stay-awake pause: 2 W USB host (-380 mA) stays awake during 179 s settle, pauses at 180 s",
           MSBDChargeStayAwakePaused(kMSBDChargeAllow, kMSBDChargeStateCharging, bw, 0, 179.0) == 0 &&
           MSBDChargeStayAwakePaused(kMSBDChargeAllow, kMSBDChargeStateCharging, bw, 0, 180.0) == wantPause, 1);
    bw.amp = -22;
    Expect("  ... hysteresis: reduced blank-screen drain (-22 mA) and 0 mA keep stay-awake paused",
           MSBDChargeStayAwakePaused(kMSBDChargeAllow, kMSBDChargeStateCharging, bw, 0, 240.0) == wantPause, 1);
    bw.amp = 0;
    Expect("  ... 0 mA after 3 minutes also keeps stay-awake paused",
           MSBDChargeStayAwakePaused(kMSBDChargeAllow, kMSBDChargeStateCharging, bw, 0, 240.0) == wantPause, 1);
    bw.amp = 87;
    Expect("  ... PMU trickle (+87 mA, IsCharging 0) keeps stay-awake active even after 10 minutes",
           MSBDChargeStayAwakePaused(kMSBDChargeAllow, kMSBDChargeStateCharging, bw, 0, 600.0) == 0, 1);
    bw.amp = -22; bw.ampKnown = 0; bw.ncr = 0;
    Expect("  ... missing Amperage without an explicit battery stop reason never guesses pause",
           MSBDChargeStayAwakePaused(kMSBDChargeAllow, kMSBDChargeStateCharging, bw, 0, 600.0) == 0, 1);
    bw.ampKnown = 1; bw.charging = -1;
    Expect("  ... unknown IsCharging (-1) never pauses stay-awake",
           MSBDChargeStayAwakePaused(kMSBDChargeAllow, kMSBDChargeStateCharging, bw, 0, 600.0) == 0, 1);
    bw.charging = 0; bw.ncr = MSBD_NCR_INHIBIT; bw.pmu = 0;
    Expect("  ... explicit third-party ChargeInhibit pauses stay-awake at once (0 s), unless our hold just ended or leftover clear is pending",
           MSBDChargeStayAwakePaused(kMSBDChargeAllow, kMSBDChargeStateCharging, bw, 0, 0.0) == wantPause &&
           MSBDChargeStayAwakePaused(kMSBDChargeAllow, kMSBDChargeStateCharging, bw, 1, 0.0) == 0, 1);
    bw.ourHold = 1;
    Expect("  ... our own post-hold linger (ourHold 1) keeps stay-awake active",
           MSBDChargeStayAwakePaused(kMSBDChargeAllow, kMSBDChargeStateCharging, bw, 0, 0.0) == 0, 1);
    bw.ourHold = 0; bw.ncr = MSBD_NCR_WARM; bw.tempCC = 3800;
    Expect("  ... battery too warm (38 C + bit) pauses stay-awake at once, and non-Charging states report 0",
           MSBDChargeStayAwakePaused(kMSBDChargeAllow, kMSBDChargeStateCharging, bw, 0, 0.0) == wantPause &&
           MSBDChargeStayAwakePaused(kMSBDChargeDown, kMSBDChargeStateComingDown, bw, 0, 600.0) == 0, 1);
    MSBDChargeIn wp = { 80, 60, 1, 0, kMSBDChargeAllow, 1, 1, 1 }; wp.noChargePause = 1;
    o = MSBDChargeDecide(wp);
    Expect("weak power: MSBDChargeDecide: noChargePause drops keepAwake while keeping Allow + StateCharging",
           o.action == kMSBDChargeAllow && o.state == kMSBDChargeStateCharging && o.keepAwake == !wantPause, 1);
    wp.soc = 15;
    o = MSBDChargeDecide(wp);
    Expect("  ... below 20 % floor too (a 2 W port never holds a nearly empty battery awake to 0 %)",
           o.action == kMSBDChargeAllow && o.state == kMSBDChargeStateCharging && o.keepAwake == !wantPause, 1);
    wp.soc = 95;
    o = MSBDChargeDecide(wp);
    Expect("  ... coming down above the limit still keeps iPad awake",
           o.action == kMSBDChargeDown && o.state == kMSBDChargeStateComingDown && o.keepAwake == 1, 1);

    // ---- 1.8.9.8 (179): an under-powered hub or dock (an 18.5 iPad, 9 Dec): blips, the unstable mark, the cut to the floor, the quiet returns
    Expect("unstable-source state's number in the state word (the bar and Settings read it)", kMSBDChargeStateUnstable, 8);
    Expect("floor: 80 % -> 60, 85 -> 65, 95 -> 75, 70 -> 50 (never under 50), 52 -> 47 (5 under), 22 -> 20 (never under 20)",
           MSBDChargeUnstableFloor(80) == 60 && MSBDChargeUnstableFloor(85) == 65 && MSBDChargeUnstableFloor(95) == 75 && MSBDChargeUnstableFloor(70) == 50 &&
           MSBDChargeUnstableFloor(52) == 47 && MSBDChargeUnstableFloor(22) == 20, 1);
    {
        MSBDChargeIn u = { 80, 80, 1, 0, kMSBDChargeHold, 1, 0, 1 }; u.unstable = 1;   // (cutAllowed 0: a cut started 10 minutes ago, or a misread)
        o = MSBDChargeDecide(u);
        Expect("unstable source at the limit (80 %, on hold): the cut instead of the hold, kept awake, state unstable, whatever the cut-start rule says",
               o.action == kMSBDChargeDown && o.keepAwake && o.state == kMSBDChargeStateUnstable, 1);
        u.soc = 82; u.prev = kMSBDChargeDown; o = MSBDChargeDecide(u);
        Expect("  ... coming down at 82 %: on down, unstable", o.action == kMSBDChargeDown && o.state == kMSBDChargeStateUnstable, 1);
        u.soc = 70; o = MSBDChargeDecide(u);
        Expect("  ... 70 % under the cut (under the limit, over the floor): the cut goes on (no hold in the 75-80 band)", o.action == kMSBDChargeDown && o.state == kMSBDChargeStateUnstable, 1);
        u.soc = 61; o = MSBDChargeDecide(u); Expect("  ... 61 %: still on", o.action, kMSBDChargeDown);
        u.soc = 60; o = MSBDChargeDecide(u);
        Expect("  ... 60 % (the floor): let go, charging as iPadOS does, kept awake", o.action == kMSBDChargeAllow && o.state == kMSBDChargeStateCharging && o.keepAwake, 1);
        u.unstableLetGo = 1; u.prev = kMSBDChargeAllow; u.soc = 80; o = MSBDChargeDecide(u);
        Expect("  ... let go once: back at 80 % in that plug-in, the hold as before (no second cut)", o.action == kMSBDChargeHold && o.state == kMSBDChargeStateOnHold, 1);
        u.unstableLetGo = 0; u.prev = kMSBDChargeAllow; u.soc = 70; o = MSBDChargeDecide(u);
        Expect("  ... plugged in at 70 % on an unstable source: no cut started under the limit (charging as iPadOS does)", o.action == kMSBDChargeAllow && o.state == kMSBDChargeStateCharging, 1);
        u.soc = 80; u.prev = kMSBDChargeHold; u.comeDown = 0; o = MSBDChargeDecide(u);
        Expect("  ... coming down switched off: never the battery while plugged in (the hold as before)", o.action == kMSBDChargeHold && o.state == kMSBDChargeStateOnHold, 1);
        u.comeDown = 1; u.cutIgnored = 1; o = MSBDChargeDecide(u);
        Expect("  ... a cut that does not take with this adapter: held as before", o.action, kMSBDChargeHold);
        u.cutIgnored = 0; u.toFull = 1; o = MSBDChargeDecide(u);
        Expect("  ... Charge to Full Now: charging to full (asked for)", o.action == kMSBDChargeAllow && o.state == kMSBDChargeStateToFull, 1);
        u.toFull = 0; u.soc = 15; u.prev = kMSBDChargeDown; o = MSBDChargeDecide(u);
        Expect("  ... nearly empty (15 %): never cut", o.action, kMSBDChargeAllow);
        u.soc = 80; u.unstable = 0; u.prev = kMSBDChargeHold; o = MSBDChargeDecide(u);
        Expect("  ... a stable source at 80 %: the hold, as in 1.8.9.7", o.action == kMSBDChargeHold && o.state == kMSBDChargeStateOnHold, 1);
    }
    {
        MSBDChargeAdapter weak = { 10, (long long)0xFFFFFFFFE000400AULL, 0, 4242 }, feeding = { 3, 0, 0, 0 }, other = { 50, (long long)0xFFFFFFFFE0024005ULL, 0, 77 };
        MSBDChargeAdapter none = { 0, 0, 0, 0 };
        MSBDChargeBlips c; memset(&c, 0, sizeof c);
        Expect("blips: in with the hub's adapter: nothing", MSBDChargeBlipStep(&c, 1, 1, weak, 1000), kMSBDBlipNone);
        Expect("  ... during the cut it reads 3 W, kind 0 (iPad feeds the hub): in the grace, counted as in", MSBDChargeBlipStep(&c, 0, 1, feeding, 1001), kMSBDBlipAway);
        Expect("  ... 19 s on: still in the grace", MSBDChargeBlipStep(&c, 0, 1, feeding, 1020), kMSBDBlipAway);
        Expect("  ... the same adapter back 19.5 s after it went: a blip, counted", MSBDChargeBlipStep(&c, 1, 1, weak, 1020.5), kMSBDBlipBack);
        Expect("  ... count 1, away 19.5 s", c.count == 1 && c.away > 19.4 && c.away < 19.6, 1);
        MSBDChargeBlipStep(&c, 0, 1, feeding, 1100);
        Expect("  ... gone 20 s with nothing back: the cable out", MSBDChargeBlipStep(&c, 0, 1, none, 1120), kMSBDBlipOut);
        Expect("  ... and out from then on (no second out)", MSBDChargeBlipStep(&c, 0, 0, none, 1130), kMSBDBlipNone);
        Expect("  ... back after 40 s: no blip (a new plug-in)", MSBDChargeBlipStep(&c, 1, 0, weak, 1140) == kMSBDBlipNone && c.count == 1, 1);
        MSBDChargeBlipStep(&c, 0, 1, feeding, 1200);
        Expect("  ... another adapter in during the grace: the cable out (a real unplug and plug-in)", MSBDChargeBlipStep(&c, 1, 1, other, 1205), kMSBDBlipOut);
        Expect("  ... not counted", c.count, 1);
        MSBDChargeBlipStep(&c, 0, 0, none, 1300);
        Expect("  ... ours not up: out as always (no grace), but the same adapter back in 4 s is counted", MSBDChargeBlipStep(&c, 0, 0, none, 1302) == kMSBDBlipNone &&
               MSBDChargeBlipStep(&c, 1, 0, other, 1304) == kMSBDBlipBack && c.count == 2, 1);
        MSBDChargeBlipStep(&c, 0, 1, none, 1400);
        Expect("  ... back with no adapter figure yet (driver not settled): taken as the same", MSBDChargeBlipStep(&c, 1, 1, none, 1404), kMSBDBlipBack);
        // the 9 Dec cluster: 4 drops in 47 s from 12:26:52 during the cut (1.8.9.7 let go at the 4th), each away ~3-4 s
        MSBDChargeBlips d; memset(&d, 0, sizeof d);
        double t0 = 50000; int outs = 0, backs = 0, unstableAt = 0;
        MSBDChargeBlipStep(&d, 1, 1, weak, t0 - 60);
        double drops[4] = { 0, 14, 31, 47 };
        for (int i = 0; i < 4; i++) {
            for (double s = 0; s < 4; s += 1) { int r = MSBDChargeBlipStep(&d, 0, 1, feeding, t0 + drops[i] + s); outs += r == kMSBDBlipOut; }
            int r = MSBDChargeBlipStep(&d, 1, 1, weak, t0 + drops[i] + 4); backs += r == kMSBDBlipBack; outs += r == kMSBDBlipOut;
            if (!unstableAt && MSBDChargeSourceUnstable(&d, t0 + drops[i] + 4)) unstableAt = i + 1;
        }
        Expect("9 Dec replay (4 drops in 47 s during the cut): 4 blips, never the cable out (1.8.9.7 let go of the cut at the 4th)", backs == 4 && outs == 0, 1);
        Expect("  ... the source marked unstable at the 3rd (3 in 10 minutes), not at the 2nd", unstableAt, 3);
        Expect("  ... since the last blip 0 s; 10 minutes later still counted (the self-check skips it)", MSBDChargeSinceLastBlip(&d, t0 + 51) == 0 &&
               MSBDChargeSinceLastBlip(&d, t0 + 51 + 599) < 600, 1);
        MSBDChargeBlips e; memset(&e, 0, sizeof e);
        MSBDChargeBlipStep(&e, 1, 0, weak, 100); MSBDChargeBlipStep(&e, 0, 0, none, 200); MSBDChargeBlipStep(&e, 1, 0, weak, 205);
        MSBDChargeBlipStep(&e, 0, 0, none, 500); MSBDChargeBlipStep(&e, 1, 0, weak, 506);
        Expect("a person re-seating the cable twice in 10 minutes: 2 blips, not unstable", e.count == 2 && !MSBDChargeSourceUnstable(&e, 506), 1);
        // 400 (20 Dec): Smart Connector keyboard pass-through idle contract dips (away 0 s and ~1 s, same adapter back at once) keep the hold
        // through the grace without counting as power-source outages, while real >= 2 s hub collapses count even when AdapterDetails still holds
        // the stale 10 W PD reading on the first away look (12-13 Dec: 189 of 198 real collapses read 10 W, kind e000400a meanwhile).
        {
            MSBDChargeAdapter k23 = { 23, (long long)0xFFFFFFFFE0024005ULL, 0, 4242 }, k13 = { 13, (long long)0xFFFFFFFFE0024005ULL, 0, 4242 };
            MSBDChargeBlips kbd; memset(&kbd, 0, sizeof kbd); MSBDChargeBlipStep(&kbd, 1, 1, k23, 1000.0);
            int a0 = MSBDChargeBlipStep(&kbd, 0, 1, k13, 1060.0), b0 = MSBDChargeBlipStep(&kbd, 1, 1, k13, 1060.2);
            int a1 = MSBDChargeBlipStep(&kbd, 0, 1, k13, 1066.0), b1 = MSBDChargeBlipStep(&kbd, 1, 1, k13, 1067.1);
            int a2 = MSBDChargeBlipStep(&kbd, 0, 1, k13, 1079.0), b2 = MSBDChargeBlipStep(&kbd, 1, 1, k13, 1079.05);
            int a3 = MSBDChargeBlipStep(&kbd, 0, 1, k13, 1090.0), b3 = MSBDChargeBlipStep(&kbd, 1, 1, k23, 1091.99);
            Expect("400: 0 s / 1.1 s / 1.99 s pass-through cable-bit dips with the same adapter: graced while out, 0 blips counted, not unstable",
                   a0 == kMSBDBlipAway && b0 == kMSBDBlipNone && a1 == kMSBDBlipAway && b1 == kMSBDBlipNone &&
                   a2 == kMSBDBlipAway && b2 == kMSBDBlipNone && a3 == kMSBDBlipAway && b3 == kMSBDBlipNone &&
                   kbd.count == 0 && !MSBDChargeSourceUnstable(&kbd, 1092.0) && MSBDChargeSinceLastBlip(&kbd, 1092.0) < 0, 1);
            int asw = MSBDChargeBlipStep(&kbd, 0, 1, none, 1200.0), bsw = MSBDChargeBlipStep(&kbd, 1, 1, other, 1201.0);
            Expect("  ... another adapter plugged in within 1 s during the grace still ends the plug-in (kMSBDBlipOut)",
                   asw == kMSBDBlipAway && bsw == kMSBDBlipOut && kbd.count == 0, 1);
            MSBDChargeBlips hubStale; memset(&hubStale, 0, sizeof hubStale); MSBDChargeBlipStep(&hubStale, 1, 1, weak, 2000.0);
            int ha0 = MSBDChargeBlipStep(&hubStale, 0, 1, weak, 2010.0), hb0 = MSBDChargeBlipStep(&hubStale, 1, 1, weak, 2012.0);
            int ha1 = MSBDChargeBlipStep(&hubStale, 0, 1, weak, 2022.0), hb1 = MSBDChargeBlipStep(&hubStale, 1, 1, weak, 2025.5);
            int ha2 = MSBDChargeBlipStep(&hubStale, 0, 1, feeding, 2036.0), hb2 = MSBDChargeBlipStep(&hubStale, 1, 1, weak, 2039.5);
            Expect("  ... real 2.0-3.5 s collapsing-hub drops count even when AdapterDetails stayed stale (10 W, kind e000400a): unstable at the 3rd",
                   ha0 == kMSBDBlipAway && hb0 == kMSBDBlipBack && ha1 == kMSBDBlipAway && hb1 == kMSBDBlipBack &&
                   ha2 == kMSBDBlipAway && hb2 == kMSBDBlipBack && hubStale.count == 3 && MSBDChargeSourceUnstable(&hubStale, 2039.5), 1);
            double st = 0;
            int s0 = MSBDChargeUnstableSteadyStep(&st, 1, 0, 1, 1000.0);
            int s1 = MSBDChargeUnstableSteadyStep(&st, 1, 0, 1, 2799.9);
            int sCut = MSBDChargeUnstableSteadyStep(&st, 1, 1, 1, 2805.0);
            double afterCut = st;
            int s2 = MSBDChargeUnstableSteadyStep(&st, 1, 0, 1, 3000.0);
            int s3 = MSBDChargeUnstableSteadyStep(&st, 1, 0, 1, 4800.0);
            Expect("  ... 400 steady-adapter clear: only after 30 continuous minutes plugged in without our cut",
                   !MSBDChargeUnstableSteady(0, 1, 0, 5000.0) && !MSBDChargeUnstableSteady(1000.0, 0, 0, 3000.0) &&
                   !MSBDChargeUnstableSteady(1000.0, 1, 1, 3000.0) && !MSBDChargeUnstableSteady(1000.0, 1, 0, 2799.9) &&
                   MSBDChargeUnstableSteady(1000.0, 1, 0, 2800.0) &&
                   !s0 && !s1 && !sCut && afterCut == 0 && !s2 && s3, 1);
        }
        MSBDChargeBlips z; memset(&z, 0, sizeof z);
        Expect("  ... no blip yet: since-last-blip < 0 (the self-check is not skipped for it)", MSBDChargeSinceLastBlip(&z, 100) < 0 && !MSBDChargePulseSkipped(0, MSBDChargeSinceLastBlip(&z, 100), 0), 1);
        Expect("unstable mark kept: in with the same adapter", MSBDChargeUnstableKept(weak, 1000, 1, weak, 0, 2000), 1);
        Expect("  ... in with another adapter: gone", MSBDChargeUnstableKept(weak, 1000, 1, other, 0, 2000), 0);
        Expect("  ... out for 100 s (a hub latched off): kept; for 121 s: gone", MSBDChargeUnstableKept(weak, 1000, 0, none, 1900, 2000) == 1 &&
               MSBDChargeUnstableKept(weak, 1000, 0, none, 1879, 2000) == 0, 1);
        Expect("  ... a day after its last blip: gone", MSBDChargeUnstableKept(weak, 1000, 1, weak, 0, 1000 + 86401), 0);
        Expect("  ... in again with the same adapter, but out 125 s (no look meanwhile): gone; out 100 s: kept", MSBDChargeUnstableKept(weak, 1000, 1, weak, 1875, 2000) == 0 &&
               MSBDChargeUnstableKept(weak, 1000, 1, weak, 1900, 2000) == 1, 1);
        Expect("self-check skipped: reasons 0x80 (the adapter cannot cover the load; 9 Dec 0x80 and 0x2080)", MSBDChargePulseSkipped(0x80, -1, 0) &&
               MSBDChargePulseSkipped(0x2080, -1, 0), 1);
        Expect("  ... a blip 5 minutes ago; an unstable source", MSBDChargePulseSkipped(0, 300, 0) && MSBDChargePulseSkipped(0, -1, 1), 1);
        Expect("  ... not otherwise (a hold left in the driver: reasons 0x4000, no blip, or one 11 minutes ago)", MSBDChargePulseSkipped(MSBD_NCR_INHIBIT, -1, 0) == 0 &&
               MSBDChargePulseSkipped(0, 660, 0) == 0, 1);
        // SpringBoard's quiet returns (ChargeQuiet.x)
        MSBDChargeReplug r; memset(&r, 0, sizeof r);
        MSBDChargeReplugSeen(&r, 1, weak, 100);
        MSBDChargeReplugSeen(&r, 0, feeding, 102);
        Expect("quiet returns: the same adapter back 4.5 s after it went, Charge Limit on: quiet", MSBDChargeReplugQuiet(&r, 1, 0, weak, 106.5), 1);
        Expect("  ... its wake asks too: quiet, counted once", MSBDChargeReplugQuiet(&r, 1, 0, weak, 106.6) == 1 && r.quietAt[0] + r.quietAt[1] > 106 && r.quietAt[0] + r.quietAt[1] < 107, 1);
        MSBDChargeReplugSeen(&r, 1, weak, 106.6);
        Expect("  ... the Charge Limit off: as always", MSBDChargeReplugQuiet(&r, 0, 0, weak, 106.7), 0);
        Expect("  ... another adapter: as always", MSBDChargeReplugQuiet(&r, 1, 0, other, 106.7), 0);
        MSBDChargeReplugSeen(&r, 0, feeding, 200); MSBDChargeReplugSeen(&r, 1, weak, 240);
        Expect("  ... the same adapter back 40 s after it went (no storm): as always", MSBDChargeReplugQuiet(&r, 1, 0, weak, 240), 0);
        MSBDChargeReplugSeen(&r, 0, feeding, 300);
        Expect("  ... the same adapter back 5 s after it went: quiet", MSBDChargeReplugQuiet(&r, 1, 0, weak, 305), 1);
        MSBDChargeReplugSeen(&r, 1, weak, 305);
        MSBDChargeReplugSeen(&r, 0, feeding, 510);
        Expect("  ... two quiet returns 198 s apart are no storm: the same adapter back 100 s after it went chimes", MSBDChargeReplugQuiet(&r, 1, 0, weak, 610) == 0 && r.stormTill == 0, 1);
        MSBDChargeReplug q; memset(&q, 0, sizeof q);
        MSBDChargeReplugSeen(&q, 1, weak, 0); MSBDChargeReplugSeen(&q, 0, feeding, 10); MSBDChargeReplugQuiet(&q, 1, 0, weak, 14);
        MSBDChargeReplugSeen(&q, 1, weak, 14); MSBDChargeReplugSeen(&q, 0, feeding, 20); MSBDChargeReplugQuiet(&q, 1, 0, weak, 25);
        MSBDChargeReplugSeen(&q, 1, weak, 25);
        Expect("storm: after 2 quiet returns within 2 minutes, a return whose drop was missed is quiet too (9 minutes later)", MSBDChargeReplugQuiet(&q, 1, 0, weak, 565), 1);
        Expect("  ... and the storm goes on from it: another 8 minutes later, quiet", MSBDChargeReplugQuiet(&q, 1, 0, weak, 1065), 1);
        Expect("  ... another adapter during the storm: as always", MSBDChargeReplugQuiet(&q, 1, 0, other, 1070), 0);
        Expect("  ... not 11 minutes after the last one", MSBDChargeReplugQuiet(&q, 1, 0, weak, 1065 + 660), 0);
        MSBDChargeReplug k; memset(&k, 0, sizeof k);
        MSBDChargeReplugSeen(&k, 1, weak, 0); MSBDChargeReplugSeen(&k, 0, weak, 60);
        Expect("a return while the job says its cut is up (a job restarted mid-cut), an hour after the power went: quiet", MSBDChargeReplugQuiet(&k, 1, 1, weak, 3660), 1);
        Expect("  ... another adapter then: as always", MSBDChargeReplugQuiet(&k, 1, 1, other, 3660), 0);
    }
    // ---- 218b: the cable during the job's cut, seen when it changes (the battery service's own note: MSBDChargeServiceWatchOn, ...NoteLooks)
    {
        MSBDChargeAdapter usbc = { 13, (long long)0xFFFFFFFFE000400AULL, 0, 4242 }, kbd = { 3, 0, 0, 99 }, none = { 0, 0, 0, 0 }, feeding = { 3, 0, 0, 0 };
        Expect("watch: on while the cut is up", MSBDChargeServiceWatchOn(1, -1, 0), 1);
        Expect("  ... and in the 30 s after it ends (the SMC iPads settle), not from 30 s on", MSBDChargeServiceWatchOn(0, 0, 0) && MSBDChargeServiceWatchOn(0, 29.5, 0) &&
               !MSBDChargeServiceWatchOn(0, 30, 0), 1);
        Expect("  ... through a blip grace", MSBDChargeServiceWatchOn(0, -1, 1), 1);
        Expect("  ... off on hold, charging, off the cable (iPadOS's own note tells of an unplug then; nothing at rest)", MSBDChargeServiceWatchOn(0, -1, 0), 0);
        MSBDChargePowerSnap last; memset(&last, 0, sizeof last);
        last.valid = 1; last.raw = 0; last.ext = 0; last.adapter = usbc;   // (an SMC iPad under the cut: the cable read as out, the adapter kept)
        Expect("note: the fuel gauge's figures alone (the same adapter, cable and ExternalConnected): not looked at", MSBDChargeServiceNoteLooks(&last, 0, 0, usbc), 0);
        Expect("  ... the cable pulled: the keyboard's 3 W (orion) / no adapter (0 W) / the hub fed by iPad (3 W, kind 0): looked at",
               MSBDChargeServiceNoteLooks(&last, 0, 0, kbd) && MSBDChargeServiceNoteLooks(&last, 0, 0, none) && MSBDChargeServiceNoteLooks(&last, 0, 0, feeding), 1);
        Expect("  ... the adapter renegotiating (13 -> 15 W): looked at (the job's own rule takes it as the same adapter)",
               MSBDChargeServiceNoteLooks(&last, 0, 0, (MSBDChargeAdapter){ 15, usbc.familyCode, 0, 4242 }), 1);
        Expect("  ... ExternalConnected back (the cut let go): looked at", MSBDChargeServiceNoteLooks(&last, 0, 1, usbc), 1);
        last.raw = 1;   // (a PMU iPad under the cut: the cable still read)
        Expect("  ... a PMU iPad under the cut, the cable read as out (raw 1 -> 0): looked at", MSBDChargeServiceNoteLooks(&last, 0, 0, usbc), 1);
        last.valid = 0;
        Expect("  ... no look yet: looked at", MSBDChargeServiceNoteLooks(&last, 0, 0, usbc) && MSBDChargeServiceNoteLooks(NULL, 0, 0, usbc), 1);
        // Cut active + cable pulled (a 15.6.1 iPad on its keyboard, 12 Dec): the cut up since 1000 (adapter 13 W), the cable pulled at 1005, 5 s
        // after the job's minute. The cable as the job reads it (MSBDChargePlugged: the cut up, the adapter no longer the one at the cut), the grace
        // (MSBDChargeBlipStep), the job's look 21 s after the first that saw it away. Before 218b the first look after the pull is the next minute.
        double pull = 1005, outBefore = -1, outNow = -1;
        int rdIn = MSBDChargePlugged(0, 1, usbc, usbc), rdOut = MSBDChargePlugged(0, 1, usbc, kbd);
        Expect("cut active + cable pulled: under the cut the cable reads in with the cut's adapter, out with the keyboard's", rdIn == 1 && rdOut == 0, 1);
        MSBDChargeBlips a; memset(&a, 0, sizeof a); MSBDChargeBlipStep(&a, rdIn, 1, usbc, 1000);
        double before[] = { 1060, 1060 + MSBD_CHARGE_BLIP_GRACE + 1, 1120 };   // (the minute, the grace's look, the next minute)
        for (int i = 0; i < 3 && outBefore < 0; i++) if (MSBDChargeBlipStep(&a, rdOut, 1, kbd, before[i]) == kMSBDBlipOut) outBefore = before[i];
        MSBDChargeBlips n; memset(&n, 0, sizeof n); MSBDChargeBlipStep(&n, rdIn, 1, usbc, 1000);
        double now218b[] = { pull, pull + MSBD_CHARGE_BLIP_GRACE + 1, 1060 };   // (the battery service's note at the pull, the grace's look, the minute)
        int firstAway = MSBDChargeBlipStep(&n, rdOut, 1, kbd, now218b[0]);
        for (int i = 1; i < 3 && outNow < 0; i++) if (MSBDChargeBlipStep(&n, rdOut, 1, kbd, now218b[i]) == kMSBDBlipOut) outNow = now218b[i];
        Expect("  ... before 218b: out (the plug gone) 76 s after the pull (first seen at the next minute, then the grace)", (int)(outBefore - pull), 76);
        Expect("  ... 218b: seen away at the pull, out 21 s after it", firstAway == kMSBDBlipAway && (int)(outNow - pull) == 21, 1);
        // Cut active + hub blip: the charger out of a hub that stays on iPad for 3 s at 1200 (iPad feeds the hub: 3 W, kind 0), back at 1203
        MSBDChargeBlips h; memset(&h, 0, sizeof h); MSBDChargeBlipStep(&h, rdIn, 1, usbc, 1180);
        int rdFed = MSBDChargePlugged(0, 1, usbc, feeding);
        int away = MSBDChargeBlipStep(&h, rdFed, 1, feeding, 1200), back = MSBDChargeBlipStep(&h, rdIn, 1, usbc, 1203);
        int graceLook = MSBDChargeBlipStep(&h, rdIn, 1, usbc, 1200 + MSBD_CHARGE_BLIP_GRACE + 1);
        Expect("cut active + hub blip (3 s): seen away at its note, back 3 s on: a blip, counted, never out (the cut kept: the plug stays)",
               rdFed == 0 && away == kMSBDBlipAway && back == kMSBDBlipBack && h.count == 1 && h.away == 3 && graceLook == kMSBDBlipNone, 1);
        MSBDChargeBlips hb; memset(&hb, 0, sizeof hb); MSBDChargeBlipStep(&hb, rdIn, 1, usbc, 1180);
        Expect("  ... before 218b the same drop is not seen at all (no look from 1180 to 1240): nothing counted",
               MSBDChargeBlipStep(&hb, rdIn, 1, usbc, 1240) == kMSBDBlipNone && hb.count == 0, 1);
        MSBDChargeBlips l; memset(&l, 0, sizeof l); MSBDChargeBlipStep(&l, rdIn, 1, usbc, 1180);
        MSBDChargeBlipStep(&l, rdFed, 1, feeding, 1300);
        Expect("  ... a hub away 19 s during the cut: still a blip (the grace is kept as 1.8.9.8 has it)",
               MSBDChargeBlipStep(&l, rdIn, 1, usbc, 1319) == kMSBDBlipBack && l.count == 1, 1);
    }
    {
        // ---- 304: the cable under the cut from the SMC's AC-W (the M2 on 16.6 read the plug-in's adapter for 50 minutes after the unplug), and no
        // stay-awake on the battery
        MSBDChargeSmcTrust t0 = {0};
        MSBDChargeSmcTrustStep(&t0, 1, 0, 0, 0, 1, 100);
        Expect("304 trust: AC-W reads an adapter at a look that reads the cable in, no cut up or showing: it follows the cable", t0.trust == 1 && t0.strikes == 0, 1);
        MSBDChargeSmcTrust t1 = {0};
        MSBDChargeSmcTrustStep(&t1, 0, 1, 1, 1, -1, 100); MSBDChargeSmcTrustStep(&t1, 1, 1, 0, 0, -1, 120); MSBDChargeSmcTrustStep(&t1, 1, 0, 1, 0, -1, 140);
        MSBDChargeSmcTrustStep(&t1, 1, 0, 0, 0, -2, 160);
        Expect("  ... nothing learnt from none under a cut, with a cut showing, with the cable read out, or with no reading", t1.trust == 0 && t1.strikes == 0, 1);
        // 315 (310 F2.3): the cable read in -- never a cut's doing -- with an adapter teaches it whatever cut is up or shows (a job started during a cut)
        MSBDChargeSmcTrust t1b = {0}, t1c = {0};
        MSBDChargeSmcTrustStep(&t1b, 1, 0, 1, 0, 1, 100); MSBDChargeSmcTrustStep(&t1c, 1, 1, 0, 0, 2, 100);
        Expect("315 trust: an adapter with the cable read in counts with a cut showing (a job started again during one) or up (the 30 s after it)",
               t1b.trust == 1 && t1c.trust == 1, 1);
        // 315: one burst of looks (a plug-in, the adapter's figure a second later) counts once; one look keeps a trusted AC-W; the cable out starts over
        MSBDChargeSmcTrust t2 = {0};
        MSBDChargeSmcTrustStep(&t2, 1, 0, 0, 0, 1, 100);
        MSBDChargeSmcTrustStep(&t2, 1, 0, 0, 0, -1, 200);
        int afterOne = t2.trust;
        MSBDChargeSmcTrustStep(&t2, 1, 0, 0, 0, -1, 201); MSBDChargeSmcTrustStep(&t2, 1, 0, 0, 0, -1, 209);
        int burst = t2.trust, burstStrikes = t2.strikes;
        MSBDChargeSmcTrustStep(&t2, 0, 0, 0, 0, -2, 230);
        int outClears = t2.strikes;
        MSBDChargeSmcTrustStep(&t2, 1, 0, 0, 0, -1, 260);
        int afterReplug = t2.trust;
        MSBDChargeSmcTrustStep(&t2, 1, 0, 0, 0, 1, 270);
        int back = t2.trust, backStrikes = t2.strikes;
        MSBDChargeSmcTrustStep(&t2, 1, 0, 0, 0, -1, 300); MSBDChargeSmcTrustStep(&t2, 1, 0, 0, 0, -1, 310);
        int refuted = t2.trust;
        MSBDChargeSmcTrustStep(&t2, 1, 0, 0, 0, 1, 320);
        Expect("315 strikes: none with the cable in once keeps a trusted AC-W; looks within 10 s count once; the cable out starts the count over; an adapter "
               "clears it; twice in one plug-in 10 s apart: not used in this run, for good",
               afterOne == 1 && burst == 1 && burstStrikes == 1 && outClears == 0 && afterReplug == 1 && back == 1 && backStrikes == 0 && refuted == 2 && t2.trust == 2, 1);
        MSBDChargeSmcTrust k = {0};
        MSBDChargeSmcTrustStep(&k, 1, 0, 0, 0, -1, 100); int k1 = k.trust;
        MSBDChargeSmcTrustStep(&k, 1, 0, 0, 0, -1, 160);
        Expect("  ... an AC-W that reads none with the cable in from the start: never used (twice: not in this run)", k1 == 0 && k.trust == 2, 1);
        // 315: its word under the cut only once it read the adapter under a cut (DisableInflow up) in this run
        MSBDChargeSmcTrust s1 = {0};
        MSBDChargeSmcTrustStep(&s1, 1, 0, 0, 0, 1, 100);
        int saysBefore = MSBDChargeSmcSays(&s1, -1);
        MSBDChargeSmcCutLook(&s1, 0, 1); int notUnderCut = s1.cutSeen;
        MSBDChargeSmcCutLook(&s1, 1, -1); int noneUnderCut = s1.cutSeen;
        MSBDChargeSmcCutLook(&s1, 1, 1);
        Expect("315 says: nothing to go by until AC-W read an adapter under the job's cut (none under it, or an adapter without it, teaches nothing)",
               saysBefore == -1 && !notUnderCut && !noneUnderCut && s1.cutSeen, 1);
        MSBDChargeSmcTrust tr = { 1, 0, 1, 0 }, un = { 0, 0, 1, 0 }, bad = { 2, 0, 1, 0 };
        Expect("says: an adapter / none only where trusted, seen under a cut and read; else nothing to go by", MSBDChargeSmcSays(&tr, 2) == 1 && MSBDChargeSmcSays(&tr, -1) == 0 &&
               MSBDChargeSmcSays(&tr, -2) == -1 && MSBDChargeSmcSays(&un, -1) == -1 && MSBDChargeSmcSays(&bad, -1) == -1, 1);
        MSBDChargeSmcTrustStep(&tr, 1, 1, 0, 1, -1, 100);
        Expect("  ... the trust step under the cut with none read: nothing changed", tr.trust == 1 && tr.cutSeen == 1 && tr.strikes == 0, 1);
        Expect("cable under the cut: the SMC's no adapter is the cable out, though the battery service reads the plug-in's adapter",
               MSBDChargePluggedUnderCut(1, 0, 1, 0), 0);
        Expect("  ... an adapter or nothing to go by: as MSBDChargePlugged has it", MSBDChargePluggedUnderCut(1, 0, 1, 1) && MSBDChargePluggedUnderCut(1, 0, 1, -1) &&
               !MSBDChargePluggedUnderCut(0, 0, 1, 1), 1);
        Expect("  ... the cable read in, or no cut of ours: the SMC never takes it out", MSBDChargePluggedUnderCut(1, 1, 1, 0) && MSBDChargePluggedUnderCut(1, 1, 0, 0), 1);
        Expect("315 watch: the SMC looked at while the cut is up (its grace included: the cut stays up), only where trusted; not in a hold's grace",
               MSBDChargeSmcWatchOn(1, 1) && !MSBDChargeSmcWatchOn(1, 0) && !MSBDChargeSmcWatchOn(0, 1) && !MSBDChargeSmcWatchOn(2, 1), 1);
        // the guard does not look at the state: whatever keeps awake (coming down, unstable, the hold's check, charging toward the limit), on the
        // battery by the SMC, or by the cable bit with nothing of ours hiding it, keeps none -- but never in a blip grace (315, 310 F2.1)
        Expect("304 guard: on the battery -- the SMC's no adapter under the cut (its bits showing), or the cable and iPadOS out with nothing of ours up",
               MSBDChargeAwakeOnBattery(0, 0, 0, 1, 1, 0) && MSBDChargeAwakeOnBattery(-1, 0, 0, 0, 0, 0), 1);
        Expect("  ... kept: the cable in; under our cut (or the 30 s after it) with nothing from the SMC; a cut showing; ExternalConnected 1",
               MSBDChargeAwakeOnBattery(1, 1, 1, 0, 0, 0) || MSBDChargeAwakeOnBattery(-1, 0, 0, 1, 1, 0) || MSBDChargeAwakeOnBattery(-1, 0, 0, 0, 1, 0) ||
               MSBDChargeAwakeOnBattery(-1, 0, 1, 0, 0, 0) || MSBDChargeAwakeOnBattery(1, 0, 0, 1, 1, 0), 0);
        Expect("315 guard: kept through a blip grace, the SMC's no adapter too (the cut is kept there: both go at the grace's look, or stay for a blip); "
               "the SMC's none with the cable read in is no battery",
               MSBDChargeAwakeOnBattery(0, 0, 0, 1, 1, 1) || MSBDChargeAwakeOnBattery(-1, 0, 0, 0, 0, 1) || MSBDChargeAwakeOnBattery(0, 1, 1, 1, 0, 0), 0);
        // the 16 Dec case through the rules: the cut up, the battery service still the plug-in's adapter, AC-W -1 (trusted at the cut's start, read
        // under the cut at its first SMC look)
        MSBDChargeAdapter pd = { 15, (long long)0xFFFFFFFFE000400AULL, 0, 7 };
        MSBDChargeSmcTrust m2 = {0};
        MSBDChargeSmcTrustStep(&m2, 1, 0, 0, 0, 1, 100);   // (the look that raised the cut: the cable in, AC-W 1)
        MSBDChargeSmcCutLook(&m2, 1, 1);                    // (the SMC watch's first look under the cut: AC-W 1)
        MSBDChargeSmcTrustStep(&m2, 0, 1, 1, 1, -1, 200);  // (the cable pulled: AC-W -1 under the cut)
        int says = MSBDChargeSmcSays(&m2, -1), plugged = MSBDChargePlugged(0, 1, pd, pd);
        Expect("the M2 on 16 Dec: before 304 the cable stays in under the cut (same adapter read); with 304 out, and no stay-awake once the grace is over",
               plugged == 1 && !MSBDChargePluggedUnderCut(plugged, 0, 1, says) && MSBDChargeAwakeOnBattery(says, 0, 0, 1, 1, 0) &&
               !MSBDChargeAwakeOnBattery(says, 0, 0, 1, 1, 1), 1);
    }
    MSBDChargeFooterText(MSBDChargeStateWord(kMSBDChargeStateUnstable, 80, 1), 80, 1, 0, t, sizeof t);
    Expect("footer, unstable source: what iPad does and down to where (60 % for an 80 % limit), then the usual text",
           !strncmp(t, "The power source keeps dropping out while iPad uses it, so iPad uses its battery until it is down to 60%, then charges as usual.\n\nWhile iPad is plugged in, charging stops at 80%", 170), 1);
    Expect("  ... Charge to Full Now offered then", MSBDChargeOffersFullNow(MSBDChargeStateWord(kMSBDChargeStateUnstable, 80, 1), 80), 1);
    Expect("  ... no reason replaces or goes before its line", !MSBDChargeWhyReplaces(kMSBDChargeStateUnstable) && !MSBDChargeWhyBefore(kMSBDChargeStateUnstable), 1);
    printf("%d checks, %d failed\n", checks, fails);
    return fails ? 1 : 0;
}
