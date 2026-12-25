// test-chargesmchold.m -- 275 (1.9.0): the Charge Limit holds on an iPad whose charger ignores powerd's ChargeInhibit but obeys its SMC's own
// charge inhibit (CHTE), and a job started again -- a package upgrade, a respring's restart, a crash -- goes on with the come-down and the hold.
// What happened (the M2, 16.6, 14 Dec): limit 80 % with coming down. 21:47 the job's hold (powerd's ChargeInhibit) at 82 % let 1.8 A in, was
// given up ("does not take here") and remembered for the adapter; 23:47 a package reinstall started the job again at 97 % (cut up, coming down),
// the remembered give-up applied ("tried again ... under 95 %: no cut"), and the iPad charged to 100 % with the come-down dropped. Measured on the
// M2 15 Dec: powerd's ChargeInhibit never reaches its SMC (CHTE / CH0B stay 0, 1.67-1.80 A in for 4 minutes); the cut (CHIE) takes in 30 s.
// Now: where the hold's check gives powerd's hold up on an SMC iPad with CHTE, the hold moves to CHTE (checked again), remembered for the iPadOS
// build so that a new start holds with it at once; CHTE is written back to 0 at every let-go, --stop, SIGTERM, the idle end, the next start and
// --reset. tools/chargejob-sim.h runs the job (SimM2: the M2 as measured).
// Scenarios (one per run): m2-holds, chte-ignored, chte-absent, m1-untouched, killed-then-reset, unplug-lets-go, limit-off-ends,
// unknown-not-moved, took-then-lapses, sigterm, limit-off-write-fails, status; and in two
// processes each (a job started again is a new process, the state file kept): m2-timeline, m2-upgrade, m2-crash (-first, then -next).
#include "chargejob-sim.h"
#include <sys/wait.h>

static int Soc(void) { return (int)(B.soc + 0.5); }
static int LogCount(const char *s) {
    NSString *log = [NSString stringWithContentsOfFile:@kLogFile encoding:NSUTF8StringEncoding error:nil];
    return log ? (int)[log componentsSeparatedByString:@(s)].count - 1 : 0;
}
static NSDictionary *StateDict(NSString *k) { id r = [NSDictionary dictionaryWithContentsOfFile:@kStateFile][k]; return [r isKindOfClass:[NSDictionary class]] ? r : nil; }
static BOOL ChteHolds(void) { return gSimChte == 1 && SimPublishedState() == kMSBDChargeStateOnHold && SimAmperage() <= 0; }
// minutes until the level is at most `level` (or `max` minutes), the job looking each minute; the highest level it was "on hold" at
static int gMaxOnHold;
static void Until(int level, int max) {
    for (int i = 0; i < max && Soc() > level; i++) SimMinutes(1);
}
static void Watch(int minutes) {
    for (int i = 0; i < minutes; i++) { SimMinutes(1); if (SimPublishedState() == kMSBDChargeStateOnHold && Soc() > gMaxOnHold) gMaxOnHold = Soc(); }
}
// the package's prerm and postinst around a reinstall: --stop, the job gone (launchctl unload), --reset, the job started again (a new pid)
static void Reinstall(int newPid) {
    SimCommand(901, "--stop");
    SimKill(gSimJobPid);
    SimCommand(902, "--reset");
    SimStartJob(newPid);
}

int main(int argc, char **argv) {
    const char *s = argc > 1 ? argv[1] : "";
    @autoreleasepool {
        if (!strcmp(s, "m2-holds")) {   // the M2 plugged in at 97 %: comes down with the cut, then holds at 80 % with CHTE
            SimM2(); SimSettings(80, 1); B.soc = 97;
            SimStartJob(500);
            SimMinutes(1);
            Expect("plugged in at 97 %: coming down at once (the cut)", SimHeldBy(500, "DisableInflow") && SimPublishedState() == kMSBDChargeStateComingDown);
            Until(80, 600);
            Watch(15);
            Expect("at the limit: powerd's hold let charge in, the hold moved to the SMC's charge inhibit (CHTE = 1)",
                   SimLogHas("the SMC's own charge inhibit (CHTE) instead") && gSimChte == 1 && !SimHeldBy(500, "ChargeInhibit"));
            Expect("  ... not given up: no \"does not take here\", nothing remembered as not taking", !SimLogHas("does not take here") && !StateDict(@"holdIgnored"));
            Watch(6 * 60);
            Expect("  ... held for 6 hours at most 2 % over the limit, no charge going in", ChteHolds() && gMaxOnHold <= 82);
            Expect("  ... the move remembered for this iPadOS build", [StateDict(@"smcHold")[@"key"] hasSuffix:@"|20G75"] && SimLogHas("remembered for this iPadOS build"));
            Expect("  ... CHTE marked in the state file while it is 1", [[NSDictionary dictionaryWithContentsOfFile:@kStateFile][@"chteSet"] boolValue]);
            B.soc = 80; gSimChte = 0; Watch(2);   // (the SMC dropped it: a reset of its own)
            Expect("  ... CHTE read 0 by itself: written again at the next look", gSimChte == 1 && SimLogHas("reads 0, not 1: written again"));
        } else if (!strcmp(s, "m2-timeline-first")) {   // KT's 14 Dec, 21:47: the hold at 82 % with the limit just set
            SimM2(); SimSettings(80, 1); B.soc = 82;
            SimStartJob(500);
            Watch(6);
            Expect("21:47: on hold at 82 %, powerd's hold lets charge in: moved to CHTE (not given up, remembered for the iPadOS build)",
                   SimLogHas("CHTE) instead") && !SimLogHas("does not take here") && StateDict(@"smcHold") && !StateDict(@"holdIgnored"));
            SimCommand(901, "--stop"); SimKill(500); SimCommand(902, "--reset");
            Expect("  ... the package stops it later: CHTE 0", gSimChte == 0);
        } else if (!strcmp(s, "m2-timeline-next")) {   // 23:47: the package reinstalled, the job started again at 97 % (the cut was up)
            gSimNow += 2 * 3600; SimM2(); SimSettings(80, 1); B.soc = 97;   // (the second process: later on the clock)
            SimStartJob(501);
            SimMinutes(1);
            Expect("23:47 started again at 97 %: the cut is back within a minute, coming down (no \"tried again ... no cut\")",
                   SimHeldBy(501, "DisableInflow") && SimPublishedState() == kMSBDChargeStateComingDown && !SimLogHas("tried again in this plug-in"));
            Until(80, 600);
            Watch(30);
            Expect("  ... down to 80 % and held there with CHTE at once (no ChargeInhibit raised, no new check of powerd's hold)",
                   ChteHolds() && Soc() <= 81 && !SimHeldBy(501, "ChargeInhibit") && LogCount("CHTE) instead") == 1);   // (the one of the first process)
        } else if (!strcmp(s, "m2-upgrade-first")) {   // the first process: held with CHTE, then the package's prerm stops it
            SimM2(); SimSettings(80, 1); B.soc = 80;
            SimStartJob(500);
            Watch(10);
            Expect("held with CHTE at 80 %", ChteHolds());
            SimCommand(901, "--stop");
            Expect("--stop: CHTE written back to 0 before the job is stopped", gSimChte == 0 && SimLogHas("letting go of everything"));
            SimKill(500);
            SimCommand(902, "--reset");
            Expect("--reset after it: CHTE 0, no mark left", gSimChte == 0 && ![[NSDictionary dictionaryWithContentsOfFile:@kStateFile][@"chteSet"] boolValue]);
        } else if (!strcmp(s, "m2-upgrade-next")) {   // the upgraded job (a second process, the state file kept): holds with CHTE at once
            gSimNow += 3600; SimM2(); SimSettings(80, 1); B.soc = 80;
            SimStartJob(510);
            SimMinutes(1);
            Expect("the new job: \"the hold is the SMC's own charge inhibit\" at its start, CHTE 1 within a minute, no ChargeInhibit",
                   SimLogHas("started (SMC charger, running): the hold is the SMC's own charge inhibit") && gSimChte == 1 && !SimHeldBy(510, "ChargeInhibit"));
            Watch(120);
            Expect("  ... held 2 hours, no new check of powerd's hold", ChteHolds() && LogCount("CHTE) instead") == 1);   // (the one of the first process)
        } else if (!strcmp(s, "m2-crash-first")) {   // held with CHTE, then coming down at 90 %, and the job killed (a crash, jetsam: no SIGTERM)
            SimM2(); SimSettings(80, 1); B.soc = 80;
            SimStartJob(500);
            Watch(10);
            B.soc = 90; SimMinutes(2);
            Expect("at 90 %: coming down with the cut, CHTE let go", SimHeldBy(500, "DisableInflow") && gSimChte == 0);
            B.soc = 80; Watch(5);
            Expect("  ... at 80 % held with CHTE again", ChteHolds());
            SimKill(500);
            Expect("killed: CHTE stays 1 (it outlives the job), marked in the state file", gSimChte == 1 && [[NSDictionary dictionaryWithContentsOfFile:@kStateFile][@"chteSet"] boolValue]);
        } else if (!strcmp(s, "m2-crash-next")) {   // launchd starts it again: CHTE (left at 1) written back at the start, then held again at once
            gSimNow += 3600; SimM2(); gSimChte = 1; SimSettings(80, 1); B.soc = 70;
            SimStartJob(520);
            Expect("started again at 70 %: the CHTE left by the killed job written back at the start", gSimChte == 0 && SimLogHas("(CHTE) at 1 (ours): written back to 0"));
            SimMinutes(1);
            Expect("  ... charging to the limit", SimAmperage() > 0 && SimPublishedState() == kMSBDChargeStateCharging);
            for (int i = 0; i < 120 && Soc() < 80; i++) SimMinutes(1);
            Watch(15);
            Expect("  ... held at 80 % with CHTE at once", ChteHolds() && Soc() <= 81 && !SimHeldBy(520, "ChargeInhibit"));
        } else if (!strcmp(s, "chte-ignored")) {   // CHTE there but not obeyed: given up as before, remembered for CHTE, written back to 0
            SimM2(); gSimChteObeyed = 0; SimSettings(80, 1); B.soc = 80;
            SimStartJob(500);
            Watch(20);
            Expect("moved to CHTE, which lets charge in too: given up (\"can't pause charging\"), CHTE back to 0",
                   SimLogHas("CHTE) instead") && SimLogHas("does not take here") && SimPublishedState() == kMSBDChargeStateCantHold && gSimChte == 0);
            Expect("  ... remembered as not taking with the CHTE hold's key (powerd's hold's give-up never stands for it)",
                   [StateDict(@"holdIgnored")[@"key"] rangeOfString:@"|chte|"].location != NSNotFound);
        } else if (!strcmp(s, "chte-absent")) {   // an SMC iPad with no CHTE: as before (given up, nothing written)
            SimM2(); gSimChteHere = 0; SimSettings(80, 1); B.soc = 80;
            SimStartJob(500);
            Watch(10);
            Expect("no CHTE: given up and remembered as before, no SMC write", SimLogHas("does not take here") && !SimLogHas("CHTE) instead") &&
                   SimPublishedState() == kMSBDChargeStateCantHold && gSimChteWrites == 0 && StateDict(@"holdIgnored"));
        } else if (!strcmp(s, "m1-untouched")) {   // an SMC iPad on 15.6.1 (simulated): powerd's hold takes; CHTE (if its SMC has one) never written
            SimM1(); gSimChteHere = 1; SimSettings(80, 1); B.soc = 80;
            SimStartJob(500);
            Watch(60);
            Expect("an SMC iPad on 15.6.1 held with powerd's ChargeInhibit for an hour, CHTE never written", SimHeldBy(500, "ChargeInhibit") &&
                   SimPublishedState() == kMSBDChargeStateOnHold && gSimChteWrites == 0);
        } else if (!strcmp(s, "killed-then-reset")) {   // the job killed (no SIGTERM) while CHTE is 1, then the package removed (--reset)
            SimM2(); SimSettings(80, 1); B.soc = 80;
            SimStartJob(500);
            Watch(10);
            SimKill(500);
            Expect("killed while holding: CHTE stays 1 (it outlives the job)", gSimChte == 1);
            SimCommand(902, "--reset");
            Expect("--reset: CHTE written back to 0, said in the log", gSimChte == 0 && SimLogHas("the SMC's charge inhibit (CHTE) at 1 (ours): written back to 0"));
        } else if (!strcmp(s, "unplug-lets-go")) {   // the cable out while held with CHTE: written back to 0 (a later plug-in under the limit charges)
            SimM2(); SimSettings(80, 1); B.soc = 80;
            SimStartJob(500);
            Watch(10);
            B.cable = 0; SimPowerSourceChanged(); SimMinutes(2);
            Expect("unplugged: CHTE 0", gSimChte == 0);
            B.soc = 60; B.cable = 1; SimPowerSourceChanged(); SimMinutes(1);
            Expect("plugged in at 60 %: charging", SimAmperage() > 0 && gSimChte == 0);
        } else if (!strcmp(s, "limit-off-ends")) {   // the Charge Limit switched off while held with CHTE: written back, the job ends
            SimM2(); SimSettings(80, 1); B.soc = 80;
            SimStartJob(500);
            Watch(10);
            SimSettings(0, 1);
            int was = gSimPid; gSimPid = 500; Evaluate(@"settings"); if (!ChargeWanted()) EndIdle(@"settings"); gSimPid = was;
            SimMinutes(2);
            Expect("limit off: CHTE 0 and the job ended", gSimChte == 0 && gSimJobEnded);
        } else if (!strcmp(s, "unknown-not-moved")) {   // no current reading and no IsCharging: a hold that cannot be checked is never moved
            SimM2(); gSimNoAmperage = 1; gSimNoIsCharging = 1; SimSettings(80, 1); B.soc = 80;
            SimStartJob(500);
            Watch(10);
            Expect("no readings: given up for the plug-in (\"cannot be checked here\"), not moved to CHTE, nothing written",
                   SimLogHas("cannot be checked here") && !SimLogHas("CHTE) instead") && gSimChteWrites == 0);
        } else if (!strcmp(s, "took-then-lapses")) {   // powerd's hold took in this plug-in, then lets charge in again and again: not moved
            SimM2(); B.holdObeyed = 1; SimSettings(80, 1); B.soc = 80;
            SimStartJob(500);
            Watch(10);
            Expect("powerd's hold takes (this charger obeys it)", SimHeldBy(500, "ChargeInhibit") && SimAmperage() <= 0);
            B.holdObeyed = 0; Watch(10);
            Expect("  ... then lets charge in: given up for this plug-in as before, not moved to CHTE", SimLogHas("not remembered (it took earlier in this plug-in)") &&
                   !SimLogHas("CHTE) instead") && gSimChteWrites == 0);
        } else if (!strcmp(s, "sigterm")) {   // launchctl unload's SIGTERM while CHTE holds: written back (Terminate ends the process: run in a child)
            SimM2(); SimSettings(80, 1); B.soc = 80;
            SimStartJob(500);
            Watch(10);
            Expect("held with CHTE, marked", ChteHolds() && [[NSDictionary dictionaryWithContentsOfFile:@kStateFile][@"chteSet"] boolValue]);
            fflush(stdout);
            pid_t c = fork();
            if (c == 0) { gSimPid = 500; Terminate(SIGTERM); _exit(9); }
            int st = 0; wait4(c, &st, 0, NULL);   // (not waitpid: chargejob-sim.h plays it for launchctl)
            Expect("SIGTERM: CHTE written back (the mark gone from the state file), \"stopped (signal 15)\"", WIFEXITED(st) && WEXITSTATUS(st) == 0 &&
                   ![[NSDictionary dictionaryWithContentsOfFile:@kStateFile][@"chteSet"] boolValue] && SimLogHas("stopped (signal 15)"));
        } else if (!strcmp(s, "limit-off-write-fails")) {   // the limit off while the write-back fails: the job does not end with CHTE at 1
            SimM2(); SimSettings(80, 1); B.soc = 80;
            SimStartJob(500);
            Watch(10);
            gSimChteFailWrite = 1; SimSettings(0, 1);
            int was = gSimPid; gSimPid = 500; Evaluate(@"settings"); if (!ChargeWanted()) EndIdle(@"settings"); gSimPid = was;
            SimMinutes(2);
            Expect("limit off, CHTE cannot be written back yet: the job goes on (it would leave charging off)", gSimChte == 1 && !gSimJobEnded &&
                   SimLogHas("writing it back to 0 failed"));
            gSimChteFailWrite = 0; SimMinutes(2);
            Expect("  ... written back at a later look, then the job ends", gSimChte == 0 && gSimJobEnded);
        } else if (!strcmp(s, "start-off-write-fails-first") || !strcmp(s, "start-on-write-fails-first")) {   // the job killed while CHTE holds
            SimM2(); SimSettings(80, 1); B.soc = 80;
            SimStartJob(500);
            Watch(10);
            SimKill(500);
            Expect("killed while holding: CHTE stays 1, marked", gSimChte == 1 && [[NSDictionary dictionaryWithContentsOfFile:@kStateFile][@"chteSet"] boolValue]);
        } else if (!strcmp(s, "start-off-write-fails-next")) {   // 660: started again with the limit off, and the SMC does not take the write at once
            gSimNow += 60; SimM2(); gSimChte = 1; SimSettings(0, 1); B.soc = 60;
            gSimChteFailWrite = 1;
            SimStartJob(520);
            Expect("started with the limit off, CHTE not written back yet: the job stays (it ended at once, and the iPad charged no more)", gSimChte == 1 && !gSimJobEnded && !SimLogHas("(CHTE) at 1 (ours): written back to 0"));
            SimMinutes(2);
            Expect("  ... and tries at every look", gSimChte == 1 && !gSimJobEnded && LogCount("writing it back to 0 failed") >= 1);
            gSimChteFailWrite = 0; SimMinutes(2);
            Expect("  ... written back, no mark left, then the job ends", gSimChte == 0 && gSimJobEnded && ![[NSDictionary dictionaryWithContentsOfFile:@kStateFile][@"chteSet"] boolValue]);
            Expect("  ... the iPad charges", SimAmperage() > 0);
        } else if (!strcmp(s, "start-on-write-fails-next")) {   // ... and with the limit on, the level under it
            gSimNow += 60; SimM2(); gSimChte = 1; SimSettings(80, 1); B.soc = 60;
            gSimChteFailWrite = 1;
            SimStartJob(520);
            gSimChteFailWrite = 0; SimMinutes(2);
            Expect("started with the limit on at 60 %, the write not taken at once: written back at the next look, the iPad charges (the job took charging for allowed and never tried again)",
                   gSimChte == 0 && SimAmperage() > 0 && !gSimJobEnded);
            for (int i = 0; i < 180 && Soc() < 80; i++) SimMinutes(1);
            Watch(15);
            Expect("  ... and is held at 80 % with CHTE as ever", ChteHolds() && Soc() <= 81);
        } else if (!strcmp(s, "start-off-clean")) {   // nothing left behind: with the limit off the job ends at its start, as before
            SimM2(); SimSettings(0, 1); B.soc = 60;
            SimStartJob(500);
            Expect("nothing set, nothing left: the job ends at its start, nothing written", !SimLogHas("started (") && gSimChteWrites == 0 && SimWord() == 0);
        } else if (!strcmp(s, "status")) {   // --status says what CHTE is and whether the hold moved to it
            SimM2(); SimSettings(80, 1); B.soc = 80;
            SimStartJob(500);
            Watch(10);
            fflush(stdout);
            char path[] = "/tmp/chgsmc-status-XXXXXX"; int fd = mkstemp(path), saved = dup(1);
            dup2(fd, 1); SimCommand(903, "--status"); fflush(stdout); dup2(saved, 1); close(saved); close(fd);
            NSString *out = [NSString stringWithContentsOfFile:@(path) encoding:NSUTF8StringEncoding error:nil]; unlink(path);
            Expect("--status: \"the SMC's charge inhibit (CHTE): 1 (charging inhibited) (set by the job); the hold moved to it: ... (applies\"",
                   [out rangeOfString:@"the SMC's charge inhibit (CHTE): 1 (charging inhibited) (set by the job); the hold moved to it: "].location != NSNotFound &&
                   [out rangeOfString:@"(applies: the job holds with it)"].location != NSNotFound);
        } else { fprintf(stderr, "unknown scenario %s\n", s); return 2; }
    }
    return SimDone();
}
