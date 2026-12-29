// test-chargefresh.m -- after cfprefsd started over, the Charge Limit's job reads its settings through a fresh process of its own at every look
// (test-chargeprefsd.m): for the rest of the job's life, before 1.8.9.3. Now the job starts over as a fresh process itself once that changes
// nothing (chargehelper/main.m FreshCopyIfIdle): nothing of ours held, the cable out, no start loop, at most every 10 minutes; the fresh job
// (--fresh-copy) lets go of nothing and counts no start. tools/chargejob-sim.h runs the job; its exec is played as one that failed (the job goes
// on as before and says so), so what is checked is when the job asks for it. Scenarios (one per run): unplugged, holding, cut, plugged,
// unchanged, startloop, freshstart, freshstart-soc.
#include "chargejob-sim.h"

static void Looks(int minutes) { SimMinutes(minutes); }
static int Starts(void) { return (int)[[NSDictionary dictionaryWithContentsOfFile:@kStateFile][@"starts"] count]; }
static void Restart(void) { SimPrefsdRestart(0); Looks(1); }   // (killall cfprefsd; the job's next look finds its copy old)

int main(int argc, char **argv) {
    const char *s = argc > 1 ? argv[1] : "";
    @autoreleasepool {
        if (!strcmp(s, "unplugged")) {   // the copy old, then the cable out with nothing held: the job asks to start over, once per 10 minutes
            SimM1(); SimSettings(80, 1); B.soc = 60;
            SimStartJob(500);
            Restart();
            Expect("cfprefsd started over: the job reads by a fresh process (it says so)", SimLogHas("cfprefsd started over since the job began"));
            Looks(3);
            Expect("  ... charging on the cable, nothing held: no fresh start while the cable is in", gSimFreshStarts == 0);
            B.cable = 0; SimPowerSourceChanged();
            Looks(1);
            Expect("the cable out, nothing held: the job asks to start over as a fresh process", gSimFreshStarts == 1 && SimLogHas("the job starts over as a fresh process"));
            Expect("  ... (played as failing: the job goes on, and says so)", SimLogHas("starting over failed"));
            int reads = gSimSettingsReads;
            Looks(30);
            printf("  (30 minutes on, the exec played as failing: %d fresh processes for the settings -- what the copy old for good cost before, each\n"
                   "   minute; a real start-over makes it 0 from here)\n", gSimSettingsReads - reads);
            Expect("  ... asked again only after 10 minutes", gSimFreshStarts >= 2 && gSimFreshStarts <= 4);
        } else if (!strcmp(s, "holding")) {   // on hold at the limit on the cable: never (its hold would go with the process)
            SimM1(); SimSettings(80, 1); B.soc = 80;
            SimStartJob(500);
            Restart();
            Looks(30);
            Expect("on hold at 80 % on the cable, the copy old: no fresh start in 30 minutes", gSimFreshStarts == 0 && SimOursHeld() > 0);
        } else if (!strcmp(s, "cut")) {   // coming down under our adapter cut on an SMC iPad: the cable reads out, the cut is ours: never
            SimA12Z(); SimSettings(80, 1); B.soc = 95;
            SimStartJob(500);
            Expect("plugged in at 95 % with an 80 % limit (SMC): coming down under the cut, the cable reading out", SimPublishedState() == kMSBDChargeStateComingDown &&
                   ![SimBatteryProps()[@"AppleRawExternalConnected"] boolValue]);
            Restart();
            Looks(10);
            Expect("  ... the copy old: no fresh start while the cut is up", gSimFreshStarts == 0 && SimOursHeld() > 0);
        } else if (!strcmp(s, "plugged")) {   // a Run on Power Adapter hold, the cable in: never
            SimA12Z(); SimSettings(0, 1); gSimPrefs[@MSBD_CHARGE_ADAPTER_KEY] = @YES; B.soc = 55;
            SimStartJob(500);
            Restart();
            Looks(20);
            Expect("Run on Power Adapter on the cable, the copy old: no fresh start", gSimFreshStarts == 0);
        } else if (!strcmp(s, "unchanged")) {   // no cfprefsd restart: never
            SimM1(); SimSettings(80, 1); B.soc = 60;
            SimStartJob(500);
            Looks(3);
            B.cable = 0; SimPowerSourceChanged();
            Looks(30);
            Expect("no cfprefsd restart, the cable out: no fresh start (the copy is live)", gSimFreshStarts == 0);
        } else if (!strcmp(s, "startloop")) {   // idle for a start loop: never (a fresh start would end the idle run)
            SimM1(); SimSettings(80, 1); B.soc = 60;
            gState = [NSMutableDictionary dictionary];
            NSMutableArray *st = [NSMutableArray array]; for (int i = 0; i < 5; i++) [st addObject:@(gSimNow - 60 * (i + 1))];
            mkdir(kStateDir, 0755); [@{ @"starts": st } writeToFile:@kStateFile atomically:YES];
            SimStartJob(500);
            Expect("five starts in 10 minutes: idle, for an hour", SimLogHas("holding nothing for an hour"));
            Restart();
            B.cable = 0; SimPowerSourceChanged();
            Looks(30);
            Expect("  ... the copy old, the cable out: no fresh start", gSimFreshStarts == 0);
        } else if (!strcmp(s, "looprest")) {   // (1.9.5) the idle run ends after an hour: the limit is held again without a restart
            SimM1(); SimSettings(80, 1); B.soc = 80;
            NSMutableArray *st = [NSMutableArray array]; for (int i = 0; i < 5; i++) [st addObject:@(gSimNow - 60 * (i + 1))];
            mkdir(kStateDir, 0755); [@{ @"starts": st } writeToFile:@kStateFile atomically:YES];
            SimStartJob(500);
            Looks(58);
            Expect("five starts in 10 minutes, at the limit on the cable: nothing held for the hour", SimOursHeld() == 0 && SimPublishedState() == kMSBDChargeStateStopped);
            Looks(4);
            Expect("  ... after the hour the same job is back at work: charged past the limit meanwhile, it comes down", SimOursHeld() > 0 && SimPublishedState() == kMSBDChargeStateComingDown && SimLogHas("back at work"));
            for (int i = 0; i < 100 && SimPublishedState() == kMSBDChargeStateComingDown; i++) Looks(10);
            Expect("  ... and holds at 80 % again", SimOursHeld() > 0 && SimPublishedState() == kMSBDChargeStateOnHold && B.soc <= 82 && B.soc >= 78);
        } else if (!strcmp(s, "installs")) {   // (1.9.5) six installs in ten minutes: --reset by the package before each start of the job
            SimM1(); SimSettings(80, 1); B.soc = 80;
            for (int i = 0; i < 6; i++) { SimStartJob(500 + i); Looks(1); SimKill(500 + i); SimCommand(900 + i, "--reset"); SimAdvance(30); }
            SimStartJob(600); Looks(3);
            Expect("six installs in ten minutes are no start loop: held at 80 %", SimOursHeld() > 0 && !SimLogHas("holding nothing"));
        } else if (!strcmp(s, "crashloop")) {   // a job that ends again and again by itself (launchd starts it anew): idle at the fifth start, as before
            SimM1(); SimSettings(80, 1); B.soc = 80;
            int at = 0;
            for (int i = 1; i <= 8 && !at; i++) { SimStartJob(500 + i); Looks(1); if (SimLogHas("holding nothing")) at = i; SimKill(500 + i); SimAdvance(10); }
            Expect("a job that crashes a minute after each start: idle at its fifth start, as before", at == 5);
        } else if (!strcmp(s, "freshstart")) {   // the fresh job: lets go of nothing, counts no start, runs as the job
            SimM1(); SimSettings(80, 1); B.soc = 60; B.cable = 0;
            SimStartJob(500);
            int starts = Starts();
            Expect("the job's first start is counted", starts == 1);
            SimKill(500);
            gSimJobPid = 500; SimProcStart(500, "msbdcharge");
            int was = gSimPid; gSimPid = 500;
            char *av[] = { "msbdcharge", "--fresh-copy", NULL };
            msbdcharge_main(2, av);
            gSimPid = was;
            Expect("the fresh start: not counted as a start", Starts() == starts);
            Expect("  ... says so, and runs as the job (publishes its state)", SimLogHas("started over as a fresh process") && SimWord() != 0);
            B.soc = 80; B.cable = 1; SimPowerSourceChanged(); Looks(2);
            Expect("  ... and holds at the limit as the job does", SimOursHeld() > 0 && SimPublishedState() == kMSBDChargeStateOnHold);
        } else if (!strcmp(s, "freshstart-soc")) {   // (1.9.5.3.1) the fresh job on iPadOS 18, its cable out: the hold an ordinary start chooses there (iPadOS's own charge limit), not powerd's ChargeInhibit, which that charger ignores (charged to 100 %)
            SimA12ZSoc(); SimSettings(80, 1); B.soc = 60; B.cable = 0;
            SimStartJob(500);
            Expect("an ordinary start, the cable out: iPadOS's own charge limit is chosen", gSoc == 1 && SimLogHas("SMC charger"));
            SimKill(500);
            gBattery = 0; gPMU = NO; gSoc = 0; gSmcHold = 0;   // (what the exec leaves empty: a new process)
            [[NSFileManager defaultManager] removeItemAtPath:@kLogFile error:nil];
            gSimJobPid = 500; SimProcStart(500, "msbdcharge");
            int was = gSimPid; gSimPid = 500;
            char *av[] = { "msbdcharge", "--fresh-copy", NULL };
            msbdcharge_main(2, av);
            gSimPid = was;
            Expect("the fresh start, the cable out: it found the battery before it chose", SimLogHas("started over as a fresh process") && !SimLogHas("started (no charger") && gSoc == 1);
            B.soc = 80; B.cable = 1; SimPowerSourceChanged(); Looks(2);
            Expect("  ... at 80 % on the cable: held by iPadOS's own charge limit, not by ChargeInhibit", SimSocLive() == 1 && !SimHeldBy(500, "ChargeInhibit") && SimPublishedState() == kMSBDChargeStateOnHold);
            Looks(60);
            Expect("  ... an hour on: still about 80 %, not 100 %", B.soc <= 82);
        } else { printf("unknown scenario %s\n", s); return 2; }
    }
    return SimDone();
}
