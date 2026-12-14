// test-runonadapter.m -- Run on Power Adapter (KT, 6 Nov: "run fully on the charger, without relying on the battery"; plans/battery-charging.md):
// while plugged in, the battery is held where it was when the cable went in -- the adapter powers iPad -- with the Charge Limit's own hold and
// checks, never above the limit when one is set, never under 50 % (251; 20 % before), off unless switched on (tools/chargejob-sim.h runs the job).
// Scenarios (one per run): the ten of test-runonadapter.sh's list before 251; 251: low5 (plugged in at 5 %), dead (power back after
// a dead battery, on a hub that drops every few minutes), bandblip (a drop while charging back to the level), fullnowblip (a drop during Charge to
// Full Now), monthlyblip (the same during the monthly full charge's hour), quickreplug (a real unplug of 30 s, another adapter within the
// grace).
#include "chargejob-sim.h"

#define kAdapterKey @"chargeRunOnAdapter"   // (common/ChargeLimit.h MSBD_CHARGE_ADAPTER_KEY)
static int gAwakeOnHold, gMinSoc = 101, gMaxSoc;
static void Watch(int minutes) {
    for (int i = 0; i < minutes; i++) {
        SimMinutes(1);
        int soc = (int)(B.soc + 0.5);
        if (soc < gMinSoc) gMinSoc = soc;
        if (soc > gMaxSoc) gMaxSoc = soc;
        if (SimPublishedState() == kMSBDChargeStateOnHold && SimHeldBy(gSimJobPid, "PreventUserIdleSystemSleep")) gAwakeOnHold++;
    }
}
static void RunOnAdapter(BOOL on) { gSimPrefs[kAdapterKey] = @(on); notify_post(MSBD_CHARGE_PREFS_CHANGED); }
// 251: one drop of the power source (a hub that loses its own power for 2-7 s): the cable in, iPad reads it as out and itself feeding the hub; iPadOS's
// power note at the drop and at the return (the job's looks; nothing of ours up: no grace, the cable read out at the first)
static void Drop(double seconds) {
    gSimSourceAway = 1; SimPowerSourceChanged(); SimAdvance(seconds); gSimSourceAway = 0; SimPowerSourceChanged(); SimRunDue();
}
static int LogCount(const char *s) {
    NSString *log = [NSString stringWithContentsOfFile:@kLogFile encoding:NSUTF8StringEncoding error:nil];
    return log ? (int)[log componentsSeparatedByString:@(s)].count - 1 : 0;
}
static int Soc(void) { return (int)(B.soc + 0.5); }

int main(int argc, char **argv) {
    const char *s = argc > 1 ? argv[1] : "";
    @autoreleasepool {
        if (!strcmp(s, "hold55")) {   // the M1 plugged in at 55 %, no Charge Limit
            SimM1(); SimSettings(0, 1); gSimPrefs[kAdapterKey] = @YES; B.soc = 55;
            SimStartJob(500);
            Watch(180);
            Expect("plugged in at 55 %: held there for 3 hours (powerd's ChargeInhibit), the adapter powering iPad", SimHeldBy(500, "ChargeInhibit") &&
                   SimPublishedState() == kMSBDChargeStateOnHold && gMinSoc == 55 && gMaxSoc == 55 && SimAmperage() == 0);
            Expect("  ... the state word's level is 55 (\"Charging On Hold at 55%\" in the menu)", MSBDChargeWordLimit(SimWord()) == 55);
            Expect("  ... not kept awake while on hold, no cut", gAwakeOnHold == 0 && !SimHeldBy(500, "DisableInflow"));
        } else if (!strcmp(s, "load")) {   // more load than the adapter carries: the battery helps out, charged back at 5 % under the level
            SimM1(); SimSettings(0, 1); gSimPrefs[kAdapterKey] = @YES; B.soc = 55;
            SimStartJob(500);
            Watch(5);
            gSimShortMA = 900;   // (under the hold the battery gives what the adapter cannot)
            for (int i = 0; i < 400 && SimPublishedState() != kMSBDChargeStateCharging; i++) Watch(1);
            Expect("drawn down under the hold by a load the adapter cannot carry: charging again at 50 % (5 % under), the hold not given up",
                   SimPublishedState() == kMSBDChargeStateCharging && gMinSoc >= 49 && !SimLogHas("does not take"));
            gSimShortMA = 0;
            Watch(30);
            Expect("  ... charged back to 55 % and held there again", SimPublishedState() == kMSBDChargeStateOnHold && (int)(B.soc + 0.5) >= 55 && (int)(B.soc + 0.5) <= 56);
        } else if (!strcmp(s, "limit")) {   // with an 80 % Charge Limit, plugged in at 95 %: the limit's coming down first, then held at 80
            SimM1(); SimSettings(80, 1); gSimPrefs[kAdapterKey] = @YES; B.soc = 95; B.loadMA = 1500;
            SimStartJob(500);
            Expect("above the Charge Limit: coming down to it (the limit's own rule)", SimHeldBy(500, "DisableInflow"));
            Watch(120);
            Expect("  ... then held at 80 %, not at the 95 % it was plugged in at", SimHeldBy(500, "ChargeInhibit") && SimPublishedState() == kMSBDChargeStateOnHold &&
                   (int)(B.soc + 0.5) == 80);
        } else if (!strcmp(s, "low")) {   // plugged in at 12 %: never held that low
            SimM1(); SimSettings(0, 1); gSimPrefs[kAdapterKey] = @YES; B.soc = 12;
            SimStartJob(500);
            Expect("at 12 %: charging (never held under the 50 % floor)", SimPublishedState() == kMSBDChargeStateCharging && SimCharging() &&
                   MSBDChargeWordLimit(SimWord()) == 50);
            Watch(150);
            Expect("  ... held at 50 % (251: was 20 %)", SimPublishedState() == kMSBDChargeStateOnHold && Soc() >= 50 && Soc() <= 51);
        } else if (!strcmp(s, "low5")) {   // 251: the 18.5 iPad (iPadOS's charge limit), an 80 % limit, plugged in at 5 % after its battery ran flat
            SimA12ZSoc(); SimSettings(80, 1); gSimPrefs[kAdapterKey] = @YES; B.soc = 5; B.loadMA = 1000;
            SimStartJob(500);
            Expect("plugged in at 5 %: charging, toward 50 % (the state word's level: \"Charging to 50%\"), kept awake to see it get there",
                   SimPublishedState() == kMSBDChargeStateCharging && SimCharging() && MSBDChargeWordLimit(SimWord()) == 50 && SimHeldBy(500, "PreventUserIdleSystemSleep"));
            Expect("  ... the log says it charges to 50 % first (not \"held at 20 %\")", SimLogHas("the battery at 5 % while plugged in: charged to 50 % first") &&
                   !SimLogHas("held at 20 %"));
            gMinSoc = 101; gMaxSoc = 0; Watch(45);
            Expect("  ... not held at 20 % on the way (charging on past it)", gMaxSoc > 21 && SimCharging() && SimPublishedState() == kMSBDChargeStateCharging);
            Watch(150);
            Expect("  ... held at 50 % with iPadOS's charge limit, the adapter powering iPad", SimPublishedState() == kMSBDChargeStateOnHold && Soc() >= 50 && Soc() <= 51 &&
                   SimSocLevel() == 50 && !SimCharging());
            gMinSoc = 101; gMaxSoc = 0; Watch(180);
            Expect("  ... and stays there (3 hours: not charged on to the 80 % limit, not let down)", gMinSoc >= 50 && gMaxSoc <= 51 && SimPublishedState() == kMSBDChargeStateOnHold);
            B.cable = 0; SimPowerSourceChanged(); Watch(1);
            Expect("  ... the power gone again: half a battery to run on (was 20 %)", Soc() >= 49 && SimOursHeld() == 0);
        } else if (!strcmp(s, "dead")) {   // 251: the power back after a dead battery, the hub dropping for 2-7 s every 4 minutes (KT, 13-14 Dec: 189 drops overnight)
            SimA12ZSoc(); SimSettings(80, 1); gSimPrefs[kAdapterKey] = @YES; B.soc = 0; B.loadMA = 1000; B.cable = 1;
            SimAdvance(240);   // (iPad starts on the adapter: iPadOS's own charging while it boots, no job yet)
            SimSocReboot(); SimStartJob(500);
            Expect("the iPad started again on power after a dead battery: the job charges (nothing held at ~1 %)", SimPublishedState() == kMSBDChargeStateCharging &&
                   SimCharging() && MSBDChargeWordLimit(SimWord()) == 50 && !SimHeldBy(500, "ChargeInhibit") && !SimHeldBy(500, "DisableInflow") && SimSocLevel() < 0);
            double durs[] = { 2, 3, 7, 4, 3, 5, 6, 2 };
            int drops = 0, wrong = 0;
            for (int i = 0; i < 60; i++) {   // (4 hours)
                Watch(4);
                Drop(durs[i % 8]); drops++;
                if (MSBDChargeWordLimit(SimWord()) != 50 && MSBDChargeWordLimit(SimWord()) != 100) wrong++;   // (the level the job works to after each drop)
            }
            Expect("  ... 60 drops of the hub (2-7 s) on the way up and on hold: the level stays 50 % (not taken anew at a drop's level)", drops == 60 && wrong == 0);
            Expect("  ... one plug-in: the level taken once (one \"Run on Power Adapter:\" line), the drops counted as blips",
                   LogCount("Run on Power Adapter:") == 1 && SimLogHas("power blip"));
            Expect("  ... held at 50 %, not at 20 % and not at a lower level after a drop", SimPublishedState() == kMSBDChargeStateOnHold && Soc() >= 47 && Soc() <= 51 &&
                   SimSocLevel() == 50);
        } else if (!strcmp(s, "bandblip")) {   // 251: held at 77 %, drawn 5 % under it by a load, a drop while charging back: back to 77 %, not to the drop's level
            SimM1(); SimSettings(0, 1); gSimPrefs[kAdapterKey] = @YES; B.soc = 77;
            SimStartJob(500);
            Watch(5);
            Expect("plugged in at 77 %: held there", SimPublishedState() == kMSBDChargeStateOnHold && Soc() == 77);
            gSimShortMA = 900;
            for (int i = 0; i < 400 && SimPublishedState() != kMSBDChargeStateCharging; i++) Watch(1);
            gSimShortMA = 0;
            Expect("  ... drawn down to 72 % under the hold: charging back", SimPublishedState() == kMSBDChargeStateCharging && Soc() <= 72);
            Watch(2); int at = Soc();
            Drop(4);
            Expect("  ... a 4 s drop of the source at 72-73 % while charging back (nothing of ours up): the level is still 77", MSBDChargeWordLimit(SimWord()) == 77 && at < 77);
            Watch(40);
            Expect("  ... charged back to 77 % and held there (not held at the drop's level)", SimPublishedState() == kMSBDChargeStateOnHold && Soc() >= 77 && Soc() <= 78 &&
                   LogCount("Run on Power Adapter:") == 1);
        } else if (!strcmp(s, "fullnowblip")) {   // 251: Charge to Full Now on a source that drops for 4 s: it goes on (until the cable really comes out)
            SimM1(); SimSettings(80, 1); B.soc = 80;
            SimStartJob(500);
            Watch(5);
            notify_post(MSBD_CHARGE_FULL_NOW); SimRunDue(); Watch(1);
            Expect("an 80 % limit, on hold, Charge to Full Now: charging to 100 %", SimPublishedState() == kMSBDChargeStateToFull && SimCharging());
            Watch(3); Drop(4); Watch(1);
            Expect("  ... a 4 s drop of the source: Charge to Full Now goes on", SimPublishedState() == kMSBDChargeStateToFull && SimCharging() &&
                   !SimLogHas("Charge to Full Now ended"));
            B.cable = 0; SimPowerSourceChanged(); Watch(1);
            Expect("  ... the cable out for a minute: Charge to Full Now ended", SimLogHas("Charge to Full Now ended (cable out)"));
            B.cable = 1; SimPowerSourceChanged(); Watch(2);
            Expect("  ... plugged in again: the limit as before (on hold or coming down)", SimPublishedState() == kMSBDChargeStateOnHold || SimPublishedState() == kMSBDChargeStateComingDown);
        } else if (!strcmp(s, "monthlyblip")) {   // 251: the monthly full charge's hour at 100 % on a source that drops for 3 s every 4 minutes (the Charge Limit alone)
            SimM1(); SimSettings(80, 1); B.soc = 80; B.loadMA = 1500;
            SimStartJob(500);
            Watch(5);
            gSimNow += 31 * 86400; Watch(1);
            Expect("an 80 % limit, a month on the adapter: the monthly full charge", SimPublishedState() == kMSBDChargeStateMonthlyFull);
            for (int i = 0; i < 80 && Soc() < 100; i++) Watch(1);
            int fullAt = Soc();
            for (int i = 0; i < 25 && !SimLogHas("monthly full charge: done"); i++) { Watch(4); Drop(3); }
            Expect("  ... at 100 %, a 3 s drop every 4 minutes: the hour at full still counts (done within ~100 minutes), not started over at each drop",
                   fullAt == 100 && SimLogHas("monthly full charge: done"));
            Watch(60);
            Expect("  ... then back down (the drops mark the source unstable: the battery used toward the 60 % floor, 1.8.9.8), not kept at 100 %", Soc() < 100 &&
                   (SimPublishedState() == kMSBDChargeStateComingDown || SimPublishedState() == kMSBDChargeStateOnHold || SimPublishedState() == kMSBDChargeStateUnstable));
        } else if (!strcmp(s, "quickreplug")) {   // 251: the grace keeps a blip, not a real unplug: 30 s out at a lower level, then another adapter within 3 s
            SimM1(); SimSettings(0, 1); gSimPrefs[kAdapterKey] = @YES; B.soc = 60;
            SimStartJob(500);
            Watch(5);
            Expect("held at 60 %", SimPublishedState() == kMSBDChargeStateOnHold && Soc() == 60);
            B.cable = 0; SimPowerSourceChanged(); B.soc = 55; SimAdvance(30); B.cable = 1; SimPowerSourceChanged(); SimRunDue(); Watch(10);   // (no look in the 30 s)
            Expect("  ... unplugged for 30 s (longer than the 20 s grace), back at 55 %: a new plug-in, held at 55 %", SimPublishedState() == kMSBDChargeStateOnHold &&
                   Soc() == 55 && MSBDChargeWordLimit(SimWord()) == 55);
            B.cable = 0; SimPowerSourceChanged(); B.soc = 52; SimAdvance(3);
            B.watts = 30; B.family = (long long)0xFFFFFFFFE0024006ULL; B.desc = "usb-c 30w"; B.cable = 1; SimPowerSourceChanged(); SimRunDue(); Watch(10);
            Expect("  ... another adapter in within 3 s at 52 %: a new plug-in, held at 52 %", SimPublishedState() == kMSBDChargeStateOnHold && Soc() == 52 &&
                   MSBDChargeWordLimit(SimWord()) == 52);
        } else if (!strcmp(s, "replug")) {   // each plug-in holds its own level (above the 50 % floor: 251)
            SimM1(); SimSettings(0, 1); gSimPrefs[kAdapterKey] = @YES; B.soc = 75;
            SimStartJob(500);
            Watch(10);
            B.cable = 0; SimPowerSourceChanged(); B.loadMA = 1500; Watch(30);
            Expect("unplugged: nothing held", SimOursHeld() == 0 && SimPublishedState() == kMSBDChargeStateOff);
            int at = (int)(B.soc + 0.5);
            B.cable = 1; B.loadMA = 150; SimPowerSourceChanged(); Watch(30);
            Expect("plugged in again lower: held at the new level", SimPublishedState() == kMSBDChargeStateOnHold && (int)(B.soc + 0.5) == at && at < 75 && at > 50);
        } else if (!strcmp(s, "a12z")) {   // the A12Z, whose charger does not keep the hold on 18.5: given up, iPadOS's own charging
            SimA12Z(); SimSettings(0, 1); gSimPrefs[kAdapterKey] = @YES; B.soc = 60;
            SimStartJob(500);
            Watch(30);
            Expect("on the A12Z the hold lets charge in: given up (\"can't pause charging\"), nothing held, no cut", SimPublishedState() == 7 && SimOursHeld() == 0);
        } else if (!strcmp(s, "off")) {   // off unless switched on: no Charge Limit, no Run on Power Adapter, nothing held
            SimM1(); SimSettings(0, 1); B.soc = 55;
            SimStartJob(500);
            Watch(30);
            Expect("Run on Power Adapter not set: iPadOS's own charging, nothing held", SimOursHeld() == 0 && SimCharging() && SimPublishedState() == kMSBDChargeStateOff);
        } else if (!strcmp(s, "switchon")) {   // switched on while charging at 70 %: held where it is then
            SimM1(); SimSettings(0, 1); B.soc = 70;
            SimStartJob(500);
            Watch(2);
            Expect("nothing set at the start: the job ended at once, nothing held", SimOursHeld() == 0 && SimPublishedState() == 0);
            RunOnAdapter(YES);
            SimStartJob(501);   // (the root helper starts the job when the setting is made: sshtoggled ChargeJobKick)
            int at = (int)(B.soc + 0.5);
            Watch(30);
            Expect("switched on while charging: held at the level it had then", SimPublishedState() == kMSBDChargeStateOnHold && (int)(B.soc + 0.5) == at);
            RunOnAdapter(NO);
            Watch(5);
            Expect("  ... switched off: nothing held, charging, and the job ended by itself", SimOursHeld() == 0 && SimCharging() && gSimJobEnded);
        } else if (!strcmp(s, "monthly")) {   // an 80 % Charge Limit, plugged in at 60 % for a month: the monthly full charge, then back down to the limit
            SimM1(); SimSettings(80, 1); gSimPrefs[kAdapterKey] = @YES; B.soc = 60; B.loadMA = 1500;
            SimStartJob(500);
            Watch(10);
            Expect("held at 60 % (where it was plugged in, under the 80 % limit)", SimPublishedState() == kMSBDChargeStateOnHold && (int)(B.soc + 0.5) == 60);
            gSimNow += 31 * 86400;   // (a month on the adapter, held: the battery as it was)
            Watch(1);
            Expect("a month later: the monthly full charge, and the state word says it comes back to 80 % (Settings: \"then back to 80%\")",
                   SimPublishedState() == kMSBDChargeStateMonthlyFull && MSBDChargeWordLimit(SimWord()) == 80);
            gMaxSoc = 0; Watch(300);
            Expect("  ... charged to 100 %, then down to the 80 % limit and held there (the footer's \"up to 80%\")", gMaxSoc == 100 &&
                   SimPublishedState() == kMSBDChargeStateOnHold && (int)(B.soc + 0.5) >= 79 && (int)(B.soc + 0.5) <= 80 && MSBDChargeWordLimit(SimWord()) == 80);
        } else if (!strcmp(s, "pmu")) {   // the iPad 2: its hold is the inhibit key, which the prerm's --stop clears
            SimIPad2(); SimSettings(0, 1); gSimPrefs[kAdapterKey] = @YES; B.soc = 60;
            SimStartJob(500);
            Watch(60);
            Expect("the iPad 2 held at 60 % with PredictiveChargingInhibit", B.pci && SimPublishedState() == kMSBDChargeStateOnHold && (int)(B.soc + 0.5) == 60);
            SimCommand(601, "--stop"); SimKill(500); SimCommand(602, "--reset");
            Expect("  ... the package stops the job: the key cleared, charging", !B.pci && SimCharging());
        } else { printf("unknown scenario %s\n", s); return 2; }
    }
    return SimDone();
}
