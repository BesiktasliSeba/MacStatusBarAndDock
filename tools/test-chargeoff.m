// test-chargeoff.m -- Mac test of "limit off => never inhibited" across PMU and SMC battery services (tools/chargejob-sim.h runs chargehelper/main.m).
// Verifies that when Charge Limit and Run on Power Adapter are off (at startup, switched off live, after a slow or crashed powerd restart, with
// dead-owner assertions left in powerd, on raw-mAh PMU chargers, or when safe mode / the off marker disables the tweak), charging is never left
// inhibited or adapter-cut, and powerd is never restarted while the screen is on.
#include "chargejob-sim.h"

static void LeaveDeadAssert(int pid, const char *proc, const char *type, const char *name) {
    SimProcStart(pid, "msbdcharge");
    SimStaleRecord(pid, proc);
    SimAddAssertion(pid, type, name);
    SimKill(pid);
}

static void WriteText(const char *path, const char *s) {
    FILE *f = fopen(path, "w");
    if (f) { fputs(s, f); fclose(f); }
}

static int LogOccurrences(const char *needle) {
    NSString *log = [NSString stringWithContentsOfFile:@kLogFile encoding:NSUTF8StringEncoding error:nil] ?: @"";
    return (int)[[log componentsSeparatedByString:@(needle)] count] - 1;
}

int main(int argc, char **argv) {
    const char *s = argc > 1 ? argv[1] : "";
    @autoreleasepool {
        if (!strcmp(s, "pmu-mah-17")) {
            SimIPad2(); gSimMaxCapacity = 6500; B.soc = 17;
            SimSettings(80, 1);
            SimStartJob(500);
            Expect("raw-mAh PMU at 17 % (1105 / 6500 mAh) with 80 % limit: charges, no cut and no hold",
                   SimCharging() && B.allowInflow && !B.pci && SimPublishedState() == kMSBDChargeStateCharging && SimOursHeld() == 1);
            gSimDesignOnly = 1; B.soc = 17; SimPowerSourceChanged();
            Expect("  ... DesignCapacity fallback when MaxCapacity is absent also scales 1105 / 6500 to 17 %",
                   SimCharging() && B.allowInflow && !B.pci && SimPublishedState() == kMSBDChargeStateCharging);
            gSimDesignOnly = 0; B.soc = 80; SimMinutes(1);
            Expect("  ... at 80 % (5200 / 6500 mAh): held with PredictiveChargingInhibit",
                   B.pci == 1 && !SimCharging() && SimPublishedState() == kMSBDChargeStateOnHold);
            SimSettingsWrite(@MSBD_CHARGE_LIMIT_KEY, nil, 1);
            Expect("  ... limit switched off: PredictiveChargingInhibit cleared at once, charging resumes, job ends",
                   B.pci == 0 && SimCharging() && SimOursHeld() == 0 && gSimJobEnded == 1 && SimWord() == 0);
        } else if (!strcmp(s, "off-leftover-hold")) {
            SimM1(); SimScreenOff(1); B.soc = 17; gSimPowerdSlow = 6;
            SimSettings(80, 1);
            LeaveDeadAssert(410, "dasd", "ChargeInhibit", "MacStatusBar&Dock Charge Limit (on hold)");
            SimStartJob(500);
            Expect("at 17 % with screen off and dead job's hold: blocked while limit is 80 %", !SimCharging() && gSimPowerdRestarts == 0);
            SimSettingsWrite(@MSBD_CHARGE_LIMIT_KEY, nil, 1);
            Expect("limit switched off with screen off and slow powerd (6 s): dead job's hold cleared at once, charging resumes, job ends",
                   gSimPowerdRestarts == 1 && SimOursHeld() == 0 && B.allowCharge && SimCharging() && gSimJobEnded == 1);
        } else if (!strcmp(s, "off-leftover-cut")) {
            SimIPad2(); SimScreenOff(1); B.soc = 17; gSimPowerdSlow = 6;
            SimSettings(80, 1);
            LeaveDeadAssert(411, "backboardd", "DisableInflow", "MacStatusBar&Dock Charge Limit (coming down to the limit)");
            SimStartJob(500);
            Expect("at 17 % with screen off and dead job's adapter cut: inflow cut while limit is 80 %", !B.allowInflow && !SimCharging());
            SimSettingsWrite(@MSBD_CHARGE_LIMIT_KEY, nil, 1);
            Expect("limit switched off with screen off and slow powerd (6 s): dead job's cut cleared at once, inflow back, charging resumes, job ends",
                   gSimPowerdRestarts == 1 && SimOursHeld() == 0 && B.allowInflow && SimCharging() && gSimJobEnded == 1);
        } else if (!strcmp(s, "off-leftover-screenon")) {
            SimM1(); SimScreenOff(0); B.soc = 17; gSimPowerdSlow = 6;
            SimProcStart(55, "SpringBoard");
            SimProcStart(66, "runningboardd");
            uint32_t sb = 0, rb = 0;
            {
                int was = gSimPid;
                gSimPid = 55; sb = SimAddAssertion(55, "SystemIsActive", "BacklightServices.backlightActiveOn");
                gSimPid = 66; rb = SimAddAssertion(66, "SystemIsActive", "FBSystemApp-PreventIdleSleep");
                gSimPid = was;
            }
            SimSettings(80, 1);
            LeaveDeadAssert(410, "dasd", "ChargeInhibit", "MacStatusBar&Dock Charge Limit (on hold)");
            IOPMSchedulePowerEvent((__bridge CFDateRef)[NSDate dateWithTimeIntervalSince1970:gSimNow + 3600], CFSTR("com.apple.alarm"), CFSTR("wake"));
            SimStartJob(500);
            SimSettingsWrite(@MSBD_CHARGE_LIMIT_KEY, nil, 1);
            Expect("limit switched off with screen on and live SystemIsActive: powerd not restarted, job stays armed",
                   gSimPowerdRestarts == 0 && gSimJobEnded == 0);
            { int was = gSimPid; gSimPid = 55; IOPMAssertionRelease(sb); gSimPid = 66; IOPMAssertionRelease(rb); gSimPid = was; }
            SimMinutes(2);
            Expect("  ... screen still on even without SystemIsActive: powerd never restarted with screen on, job stays armed",
                   gSimPowerdRestarts == 0 && gSimJobEnded == 0 && SimLogHas("not cleared yet (the screen is on)"));
            SimScreenOff(1);
            SimMinutes(1);
            Expect("  ... once screen blanks: leftover cleared, wakes kept, charging resumes, job ends",
                   gSimPowerdRestarts == 1 && SimOursHeld() == 0 && B.allowCharge && SimCharging() && gSimWakes.count == 1 && gSimJobEnded == 1);
        } else if (!strcmp(s, "off-leftover-liveawake")) {
            SimM1(); SimScreenOff(1); B.soc = 17;
            SimSettings(80, 1);
            LeaveDeadAssert(412, "dasd", "ChargeInhibit", "MacStatusBar&Dock Charge Limit (on hold)");
            SimProcStart(900, "nsurlsessiond");
            uint32_t dl = SimAddAssertion(900, "PreventUserIdleSystemSleep", "com.apple.nsurlsessiond.download");
            SimStartJob(500);
            SimSettingsWrite(@MSBD_CHARGE_LIMIT_KEY, nil, 1);
            Expect("limit switched off during live download: job stays alive (does not abandon leftover) and keeps download awake",
                   gSimJobEnded == 0 && gSimPowerdRestarts == 0 && SimHeldBy(900, "PreventUserIdleSystemSleep"));
            { int was = gSimPid; gSimPid = 900; IOPMAssertionRelease(dl); gSimPid = was; }
            SimMinutes(2);
            Expect("  ... once download finishes: leftover cleared, charging resumes, job ends",
                   gSimPowerdRestarts == 1 && SimLeftovers() == 0 && SimCharging() && gSimJobEnded == 1);
        } else if (!strcmp(s, "off-start-leftover")) {
            SimM1(); SimScreenOff(0); B.soc = 17; gSimPowerdSlow = 6;
            SimSettings(0, 1);
            LeaveDeadAssert(413, "dasd", "ChargeInhibit", "MacStatusBar&Dock Charge Limit (on hold)");
            SimStartJob(500);
            Expect("started with limit off while dead job's hold is in powerd: stays to clear rather than exiting early",
                   gSimJobEnded == 0 && SimProcAlive(500));
            SimMinutes(2);
            Expect("  ... while screen is on: waits for screen-off rather than restarting powerd",
                   gSimPowerdRestarts == 0 && gSimJobEnded == 0);
            SimScreenOff(1);
            SimMinutes(1);
            Expect("  ... once screen blanks: leftover cleared even with slow powerd, charging resumes, job ends",
                   gSimPowerdRestarts == 1 && SimOursHeld() == 0 && SimCharging() && gSimJobEnded == 1);
        } else if (!strcmp(s, "off-start-cut-and-95")) {
            SimIPad2(); B.soc = 17; gSimPowerdSlow = 6; SimPowerdRestart(); B.allowInflow = 0;
            SimSettings(0, 1); SimSetGate();
            char *argv[] = { "msbdcharge", NULL };
            gSimJobPid = 500; SimProcStart(500, "msbdcharge");
            { int was = gSimPid; gSimPid = 500; int rc = msbdcharge_main(1, argv); gSimPid = was; Expect("start with limit off, slow powerd and unowned cut exits 0", rc == 0); }
            Expect("  ... unowned adapter cut pulsed clear once powerd answers before exit, charging at 17 %", B.allowInflow == 1 && SimCharging());
            SimM1(); B.soc = 95; gSimPowerdSlow = 0; B.allowCharge = 0;
            SimSettings(0, 1); SimSetGate();
            gSimJobPid = 501; SimProcStart(501, "msbdcharge");
            { int was = gSimPid; gSimPid = 501; int rc = msbdcharge_main(1, argv); gSimPid = was; Expect("start with limit off and 0x4000 hold at 95 % exits 0", rc == 0); }
            Expect("  ... 0x4000 hold at 95 % pulsed clear before exit, charging to 100 %", B.allowCharge == 1 && SimCharging());
        } else if (!strcmp(s, "off-powerd-crash-hold")) {
            SimM1(); B.soc = 80; SimSettings(80, 1); gSimPowerdSlow = 6;
            SimStartJob(500);
            Expect("holding at 80 %", SimHeldBy(500, "ChargeInhibit") && !B.allowCharge && !SimCharging());
            B.soc = 74; SimMinutes(1);   // hold ends once so gWhyClock.oursEndedAt becomes non-zero
            SimMinutes(4);               // > 3 minutes pass after that earlier hold
            B.soc = 80; SimMinutes(1);   // back on hold
            SimPowerdRestart();
            Expect("  ... powerd restarted (slow 6 s): driver still has allowCharge 0 while powerd is not answering yet", !B.allowCharge && !SimPowerdUp());
            SimSettingsWrite(@MSBD_CHARGE_LIMIT_KEY, nil, 1);
            Expect("  ... limit switched off right after slow powerd restart: ChargeInhibit pulsed clear once powerd answers, charging resumes, job ends",
                   B.allowCharge == 1 && SimCharging() && gSimJobEnded == 1);
        } else if (!strcmp(s, "off-powerd-crash-cut")) {
            SimIPad2(); B.soc = 92; SimSettings(80, 1); gSimPowerdSlow = 6;
            SimStartJob(500);
            Expect("coming down from 92 %: adapter cut active", SimHeldBy(500, "DisableInflow") && !B.allowInflow && !SimCharging());
            SimPowerdRestart();
            Expect("  ... powerd restarted (slow 6 s): driver still has allowInflow 0 while powerd is not answering yet", !B.allowInflow && !SimPowerdUp());
            SimSettingsWrite(@MSBD_CHARGE_LIMIT_KEY, nil, 1);
            Expect("  ... limit switched off right after slow powerd restart: DisableInflow pulsed clear once powerd answers, charging resumes, job ends",
                   B.allowInflow == 1 && SimCharging() && gSimJobEnded == 1);
        } else if (!strcmp(s, "off-cut-repulse-window")) {
            SimIPad2(); B.soc = 92; SimSettings(80, 1);
            SimStartJob(500);
            SimProcStart(800, "otherd");
            uint32_t extCut = 0;
            { int was = gSimPid; gSimPid = 800; extCut = SimAddAssertion(800, "DisableInflow", "external.inflow.cut"); gSimPid = was; }
            WriteText(kSafeModeFile, "1");
            notify_post(MSBD_GATE_STATE);
            SimAdvance(35); SimPowerSourceChanged();
            SimAdvance(5); B.soc = 91; SimPowerSourceChanged();
            SimAdvance(5); B.soc = 90; SimPowerSourceChanged();
            Expect("persistent adapter cut 30..59 s after our cut ended: pulsed once, not on every power callback",
                   LogOccurrences("self-check: an adapter cut nobody holds was showing: raised and let go") == 1);
            { int was = gSimPid; gSimPid = 800; IOPMAssertionRelease(extCut); gSimPid = was; }
            SimPowerSourceChanged();
            Expect("  ... once external cut clears: gCutPulsed resets cleanly and charging resumes",
                   B.allowInflow == 1 && SimCharging() && !gCutPulsed);
            unlink(kSafeModeFile);
        } else if (!strcmp(s, "off-pmu-pci-stuck")) {
            SimIPad2(); B.soc = 60; SimSettings(80, 1);
            SimStartJob(500);
            B.pci = 1;   // unowned PMU hold written externally while job thinks gPCIOn == NO
            Expect("unowned PMU hold stops charging at 60 %", !SimCharging());
            SimPowerSourceChanged();
            Expect("  ... Evaluate sees ChargingOverride 2 / bit 15 while allowing charge and clears PredictiveChargingInhibit",
                   B.pci == 0 && SimCharging());
        } else if (!strcmp(s, "safemode-and-offmarker")) {
            SimIPad2(); B.soc = 80; SimSettings(80, 1);
            SimStartJob(500);
            Expect("holding at 80 % with stale gate 2 in notifyd", B.pci == 1 && !SimCharging() && SimPublishedState() == kMSBDChargeStateOnHold);
            WriteText(kSafeModeFile, "1");
            notify_post(MSBD_GATE_STATE);
            Expect("  ... safe mode file present: gate overridden, hold released at once, state stopped",
                   B.pci == 0 && SimCharging() && SimPublishedState() == kMSBDChargeStateStopped);
            unlink(kSafeModeFile);
            notify_post(MSBD_GATE_STATE);
            Expect("  ... safe mode cleared: back on hold at 80 %", B.pci == 1 && !SimCharging() && SimPublishedState() == kMSBDChargeStateOnHold);
            WriteText(kOffMarkerFile, "Choicy");
            notify_post(MSBD_GATE_STATE);
            Expect("  ... off marker present: gate overridden, hold released at once, state stopped",
                   B.pci == 0 && SimCharging() && SimPublishedState() == kMSBDChargeStateStopped);
            unlink(kOffMarkerFile);
        } else {
            printf("unknown scenario %s\n", s);
            return 2;
        }
    }
    return SimDone();
}
