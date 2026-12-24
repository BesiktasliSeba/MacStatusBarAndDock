// test-chargehub.m -- the Charge Limit on an under-powered USB-C hub or dock (1.8.9.8, 179): the 18.5 iPad on 9 Dec, a weaker charger behind a hub
// (tools/chargejob-sim.h SimHubStep: whenever iPad draws from it, its power collapses for ~4.5 s of every ~6.5 s). What KT saw with 1.8.9.7:
// iPadOS's charging chime and the battery's bolt again and again (~200 chimes in 80 minutes), after the job took one drop of the hub during its
// cut for the cable coming out. The job (chargehelper/main.m) runs as it is; SpringBoard's side is played with the rules that
// statusbar/ChargeQuiet.x and our bar (statusbar/MSBDSystemMenus.m) take from common/: a chime is iPadOS's ExternalConnected going 0 -> 1 that
// ChargeQuiet does not skip; the bar's battery shows the plug while the job holds or cuts (MSBDBattHoldPlug), else iPadOS's power (through
// MSBDBattPowerTake where it exists). Scenarios (one per run): replay, storm, charging, unplug, other, stable, fiddle.
// Built against an earlier release's job and headers (no MSBD_CHARGE_BLIP_GRACE: test-chargehub.sh --baseline <tree>), the same scenarios print
// their counts with no checks (the 1.8.9.7 baseline).
#include "chargejob-sim.h"
#include "../common/BatteryMenu.h"

#ifdef MSBD_CHARGE_BLIP_GRACE
#define HUB_FIX 1
#else
#define HUB_FIX 0
#endif
#ifdef MSBD_CHARGE_SERVICE_NOTE   // (218b: the job takes the battery service's own notes while its cut is up)
#define SVC_FIX 1
#else
#define SVC_FIX 0
#endif

// ---- SpringBoard: the chime (ChargeQuiet.x CQQuiet), the bar's battery
static const int kSB = 50;
static int gSBExt = -1, gChimes, gQuieted, gGlyph = -1, gGlyphChanges;
static double gPlugGoneAt;   // (218b) when the bar's battery last lost the plug (0: not yet)
static double gSBCutEndAt; static MSBDChargeAdapter gSBAdapterAtEnd;
#if HUB_FIX
static MSBDChargeReplug gSBReplug;
static MSBDBattPowerDeb gSBDeb = MSBD_BATT_POWER_DEB_INIT;
#endif
static int SBLimitOn(uint64_t w) { return ((w >> 17) & 1) && MSBDChargeLimitOn(MSBDChargeWordLimit(w)); }
static int SBQuiet(MSBDChargeAdapter now, uint64_t w) {
    double since = gSBCutEndAt > 0 ? gSimNow - gSBCutEndAt : -1;
    if (since >= 0 && since <= MSBD_CHARGE_QUIET_SECONDS) return MSBDChargeQuietAfterCut(since, gSBAdapterAtEnd, now);
#if HUB_FIX
    if (!SBLimitOn(w)) return 0;
    int st = MSBDChargeWordState(w);
    int cutUp = MSBDChargeWordPlugged(w) && (st == kMSBDChargeStateComingDown || st == kMSBDChargeStateUnstable);
    return MSBDChargeReplugQuiet(&gSBReplug, 1, cutUp, now, gSimNow);
#else
    (void)w; return 0;
#endif
}
static void SBLook(void) {
    NSDictionary *p = SimBatteryProps();
    int ext = [p[@"ExternalConnected"] boolValue];
    MSBDChargeAdapter a = AdapterNow(p);
    uint64_t w = SimWord();
    if (gSBExt == 0 && ext == 1) { if (SBQuiet(a, w)) gQuieted++; else gChimes++; }
#if HUB_FIX
    if (SBLimitOn(w)) MSBDChargeReplugSeen(&gSBReplug, ext, a, gSimNow);
#endif
    gSBExt = ext;
    int g = ext;   // (0 the battery, 1 the bolt, 2 the plug)
    if (MSBDBattHoldPlug(w)) g = 2;
#if HUB_FIX
    else if (MSBDBattPowerSteadyOn(w)) { MSBDBattPowerTake(&gSBDeb, ext, gSimNow, NULL); g = gSBDeb.shown; }
#endif
    if (gGlyph >= 0 && g != gGlyph) gGlyphChanges++;
    if (gGlyph == 2 && g != 2 && gPlugGoneAt <= 0) gPlugGoneAt = gSimNow;
    gGlyph = g;
}
static void SBStart(void) {
    SimProcStart(kSB, "SpringBoard");
    int was = gSimPid; gSimPid = kSB; int tok = 0;
    notify_register_dispatch(MSBD_CHARGE_CUT_ENDING, &tok, NULL, ^(int t) { gSBCutEndAt = gSimNow; gSBAdapterAtEnd = AdapterNow(SimBatteryProps()); });
    gSimPid = was;
    SBLook();
}

// ---- time: the hub every 0.5 s, iPadOS's power note at each change and every 5 s, the job's minute
static double gNextTick, gNextPS;
static void JobTick(void) {
    if (!SimProcAlive(gSimJobPid)) return;
    int was = gSimPid; gSimPid = gSimJobPid; Evaluate(nil); if (!ChargeWanted()) EndIdle(@"tick"); if (SimProcAlive(gSimJobPid)) FreshCopyIfIdle(@"tick"); gSimPid = was;
}
static void Note(void) { SimPowerSourceChanged(); gNextPS = gSimNow + 5; SBLook(); }
static void Run(double seconds) {
    double end = gSimNow + seconds;
    while (gSimNow < end - 1e-6) {
        SimAdvance(0.5);
        int changed = SimHubStep();
        if (changed || gSimNow >= gNextPS - 1e-6) { SimPowerSourceChanged(); gNextPS = gSimNow + 5; }
        if (gSimNow >= gNextTick - 1e-6) { gNextTick = gSimNow + 60; JobTick(); }
        SBLook();
    }
}
static void Start(void) { SBStart(); SimStartJob(700); gNextTick = gSimNow + 60; gNextPS = gSimNow + 5; SBLook(); }
static int LogCount(const char *s) {
    NSString *log = [NSString stringWithContentsOfFile:@kLogFile encoding:NSUTF8StringEncoding error:nil];
    return log ? (int)[log componentsSeparatedByString:@(s)].count - 1 : 0;
}
// A stretch measured: chimes, chimes skipped, the bar's battery changes, the job's self-checks and let-gos in it
typedef struct { int chimes, quieted, glyphs, selfChecks, allowed, noNewCut; } Window;
static Window Mark(void) { return (Window){ gChimes, gQuieted, gGlyphChanges, LogCount("self-check: not charging"), LogCount("charging allowed"), LogCount("no new cut until") }; }
static Window Since(Window m) {
    Window n = Mark();
    return (Window){ n.chimes - m.chimes, n.quieted - m.quieted, n.glyphs - m.glyphs, n.selfChecks - m.selfChecks, n.allowed - m.allowed, n.noNewCut - m.noNewCut };
}
static void Say(const char *what, Window w) {
    printf("COUNT  %s: %d chimes (%d skipped), %d battery-glyph changes, %d self-checks, %d \"charging allowed\", %d \"no new cut\"; battery %d %%, state %d\n",
           what, w.chimes, w.quieted, w.glyphs, w.selfChecks, w.allowed, w.noNewCut, (int)(B.soc + 0.5), SimPublishedState());
}

// The 18.5 iPad (SMC, iPadOS's charge limit for the hold) behind the hub with the weak charger of 9 Dec: 10 W, kind e000400a; ~1 A of load
static void HubA12Z(double soc) {
    SimA12ZSoc(); B.watts = 10; B.family = (long long)0xFFFFFFFFE000400AULL; B.desc = ""; B.soc = soc; B.loadMA = 1000; B.chargeMA = 1500;
    gSimHub = 1;
}
static void Drop(void) { SimHubDrop(); Note(); }

// ---- 218b: the notes as the iPads give them (RunReal; the scenarios above post iPadOS's power note at every change of the hub and every 5 s).
// iPadOS's power note (the job's IOPSNotificationCreateRunLoopSource: its time remaining, AC <-> battery) only when iPadOS's own view changes: on
// power <-> on battery (ExternalConnected) or the level -- never for the adapter or the cable alone, which is all an unplug changes during the
// job's cut (9 Dec, an 18.5 iPad: 9 drops of its hub during the cut, each in the power log; the 1.8.9.7 job, which looked at every note that
// changed what it reads, saw 1). The battery service's own note (the job's watch, if it has one) at every change of what the service says and
// every 5 s (the fuel gauge). The job's minute, its later looks when due, the bar after each step.
static int gRealExt = -1, gRealSoc = -1, gRealPSNotes, gRealTicks, gAwaysSeen;
static NSDictionary *gRealSaid; static double gRealGauge, gLastAwaySeen;
static void RealNotes(void) {
    NSDictionary *p = SimBatteryProps();
    int ext = [p[@"ExternalConnected"] boolValue], soc = [p[@"CurrentCapacity"] intValue];
    if (gRealExt >= 0 && (ext != gRealExt || soc != gRealSoc)) { gRealPSNotes++; SimPowerSourceChanged(); }
    gRealExt = ext; gRealSoc = soc;
    NSDictionary *said = @{ @"a": p[@"AdapterDetails"] ?: @{}, @"r": p[@"AppleRawExternalConnected"] ?: @0, @"e": p[@"ExternalConnected"] ?: @0,
                            @"c": p[@"IsCharging"] ?: @0, @"s": p[@"CurrentCapacity"] ?: @0 };
    if (![said isEqual:gRealSaid] || gSimNow >= gRealGauge - 1e-6) { gRealSaid = said; gRealGauge = gSimNow + 5; SimServiceNote(); }
}
static void AwaySeen(void) {   // (an away the job saw: its blip watch started one; 1.8.9.8 on)
#if HUB_FIX
    if (gBlips.awaySince > 0 && gBlips.awaySince != gLastAwaySeen) { gLastAwaySeen = gBlips.awaySince; gAwaysSeen++; }
#endif
}
static void RunReal(double seconds) {
    double end = gSimNow + seconds;
    while (gSimNow < end - 1e-6) {
        SimAdvance(0.5);
        SimHubStep();
        RealNotes();
        if (gSimNow >= gNextTick - 1e-6) { gNextTick = gSimNow + 60; gRealTicks++; JobTick(); }
        SimRunDue();
        SBLook(); AwaySeen();
    }
}
static void Now(void) { RealNotes(); SimRunDue(); SBLook(); AwaySeen(); }   // (a change made by the scenario: what iPadOS says of it, at once)
// 315: a new job process after the old one is gone: what the old one knew of the SMC is not the new one's (the job's globals are this test's,
// shared by its "processes"), and its later looks went with it
static void FreshJobStatics(void) {
    memset(&gSmcTrust, 0, sizeof gSmcTrust); gSmcPort = -2; gSmcOutSaid = gSmcDoubtSaid = gAwakeRefusedSaid = NO; gSmcWatchArmed = NO;
    memset(&gBlips, 0, sizeof gBlips);
    gUnstable = gUnstableLetGo = NO; gUnstableOutSince = gUnstableSteadySince = 0; memset(&gUnstableAdapter, 0, sizeof gUnstableAdapter);
    gCutStarted = gCutEndedOut = gOwnCutEnded = gStopAsked = 0; gCutMisread = NO; memset(&gCutAdapter, 0, sizeof gCutAdapter);
    [gSimAfterDue removeAllObjects]; [gSimAfterBlocks removeAllObjects];
}
// The four iPads as the job meets them (tools/chargejob-sim.h), at `soc`. The 15.6.1 one on its USB-C charger of 12 Dec (13 W, kind e000400a).
static int Device(const char *dev, double soc) {
    if (!strcmp(dev, "15.6.1")) { SimM1(); B.watts = 13; B.family = (long long)0xFFFFFFFFE000400AULL; }   // (SMC, powerd's ChargeInhibit)
    else if (!strcmp(dev, "18.5")) { SimA12ZSoc(); B.watts = 13; }                                       // (SMC, iPadOS's charge limit)
    else if (!strcmp(dev, "16.7.7")) SimIPad2();                                                         // (PMU)
    else if (!strcmp(dev, "17.5.1")) SimIPad17(0);                                                       // (PMU)
    else return 0;
    B.soc = soc; B.loadMA = 1000;
    return 1;
}

int main(int argc, char **argv) {
    const char *s = argc > 1 ? argv[1] : "";
    @autoreleasepool {
        printf("(%s)\n", HUB_FIX ? "1.8.9.8: the hub rules in" : "an earlier job, no hub rules: counts only");
        if (!strcmp(s, "replay")) {   // 9 Dec, 11:28-12:28: the cut coming down from above the limit, then 4 drops of the hub in 47 s (12:26:52-12:27:39)
            HubA12Z(86); SimSettings(80, 1);
            Start();
            int cutAtStart = SimHeldBy(700, "DisableInflow");
            Run(60);
            Window w0 = Mark();
            double t0 = gSimNow, drops[4] = { 0, 14, 31, 47 };
            for (int i = 0; i < 4; i++) { Run(t0 + drops[i] - gSimNow); Drop(); }
            Run(60);
            Window drop = Since(w0);
            Say("the 4 drops and the minute after", drop);
            Window w1 = Mark();
            Run(30 * 60);
            Window half = Since(w1);
            Say("the 30 minutes after", half);
#if HUB_FIX
            Expect("on the hub at 86 %: coming down (the cut up: iPad runs from its battery, the hub stays up)", cutAtStart);
            Expect("the 4 drops of the hub during the cut: 4 power blips, none taken for the cable coming out, the cut kept",
                   SimLogHas("power blip 4 ") && SimLogHas(": the cut kept") && !SimLogHas("the cable came out") && drop.allowed == 0 && drop.noNewCut == 0);
            Expect("  ... the source marked unstable at the 3rd (3 in 10 minutes): the cut goes on below the limit, published as unstable",
                   SimLogHas("the power source is unstable: 3 blips") && SimPublishedState() == kMSBDChargeStateUnstable && SimHeldBy(700, "DisableInflow"));
            Expect("  ... 0 chimes and 0 changes of the bar's battery (the plug throughout)", drop.chimes == 0 && drop.glyphs == 0 && gGlyph == 2);
            Expect("the next 30 minutes: 0 chimes, 0 battery-glyph changes, 0 self-checks, nothing let go", half.chimes == 0 && half.glyphs == 0 &&
                   half.selfChecks == 0 && half.allowed == 0 && SimPublishedState() == kMSBDChargeStateUnstable);
            int guard = 0;
            while (SimPublishedState() == kMSBDChargeStateUnstable && guard++ < 6 * 60) Run(60);
            int at = (int)(B.soc + 0.5), st = SimPublishedState();
            printf("(the floor: let go at %d %%, state %d, the cut %s)\n", at, st, SimHeldBy(700, "DisableInflow") ? "up" : "down");
            Expect("down to the floor (60 % for 80 %): the cut lets go there, once; iPadOS's own charging (the hub collapsing again: on power or not at this look)",
                   SimLogHas("the cut lets go, once") && at >= 59 && at <= 61 && (st == kMSBDChargeStateCharging || st == kMSBDChargeStateOff) && !SimHeldBy(700, "DisableInflow"));
            Window w2 = Mark();
            Run(30 * 60);
            Window after = Since(w2);
            Say("30 minutes charging on the hub after the floor", after);
            Expect("  ... 30 minutes charging on the collapsing hub after it: 0 chimes (each the same adapter back within 30 s, then a storm of them), "
                   "no self-check (the power short, blips), no second cut",
                   after.chimes == 0 && after.quieted > 100 && after.selfChecks == 0 && LogCount("the cut lets go, once") == 1);
            Expect("  ... the bar's battery: at most 2 changes (on power at the let-go, then on battery for good: the power flaps)", after.glyphs <= 2);
#else
            (void)cutAtStart;
#endif
        } else if (!strcmp(s, "storm")) {   // on hold at the limit on the hub: iPad draws from it, it collapses every ~6.5 s
            HubA12Z(80); SimSettings(80, 1);
            Start();
            int heldAtStart = SimPublishedState() == kMSBDChargeStateOnHold;
            Window w0 = Mark();
            Run(60);
            Window first = Since(w0);
            Say("the first minute on hold", first);
            Window w1 = Mark();
            Run(30 * 60);
            Window half = Since(w1);
            Say("the 30 minutes after", half);
#if HUB_FIX
            Expect("on hold at 80 % on the hub (iPadOS's charge limit; iPad runs from the hub)", heldAtStart);
            Expect("  ... the hub collapsing: 3 blips within 20 s mark it unstable, the cut instead of the hold (iPad off the hub: it stays up)",
                   SimLogHas("the power source is unstable: 3 blips") && SimPublishedState() == kMSBDChargeStateUnstable && SimHeldBy(700, "DisableInflow"));
            Expect("  ... the returns before that: no chime (the same adapter back 4.5 s after it went), the plug throughout",
                   first.chimes == 0 && first.quieted >= 2 && first.glyphs == 0);
            Expect("the next 30 minutes: 0 chimes, 0 battery-glyph changes, 0 self-checks, the cut kept", half.chimes == 0 && half.glyphs == 0 && half.selfChecks == 0 &&
                   half.allowed == 0 && SimHeldBy(700, "DisableInflow"));
#else
            (void)heldAtStart;
#endif
        } else if (!strcmp(s, "charging")) {   // 9 Dec 13:17-13:48: the job started again at 76 %, charging to the limit on the hub (it collapses every ~6.5 s)
            HubA12Z(76); SimSettings(80, 1);
            Start();
            Window w0 = Mark();
            Run(30 * 60);
            Window half = Since(w0);
            Say("30 minutes charging on the hub under the limit", half);
#if HUB_FIX
            Expect("charging under the limit on the collapsing hub: marked unstable, no cut under the limit (it charges as iPadOS does)",
                   SimLogHas("the power source is unstable: 3 blips") && !SimHeldBy(700, "DisableInflow") && !SimLogHas("coming down"));
            Expect("  ... 30 minutes: 0 chimes (the same adapter back within 30 s, then a storm), no self-check (9 Dec: 0x80 / 0x2080 pulses)",
                   half.chimes == 0 && half.quieted > 200 && half.selfChecks == 0);
            Expect("  ... the bar's battery: at most 2 changes (the first drop shows, then it holds)", half.glyphs <= 2);
#endif
        } else if (!strcmp(s, "unplug")) {   // the cable pulled out during the unstable source's cut, plugged in again 11 minutes later
            HubA12Z(80); SimSettings(80, 1);
            Start();
            Run(60);
            B.cable = 0; Note();
            Run(10);
            int keptIn = SimHeldBy(700, "DisableInflow") && MSBDChargeWordPlugged(SimWord());
            Run(15);
            int outAfter = !SimHeldBy(700, "DisableInflow") && !MSBDChargeWordPlugged(SimWord());
            Run(180);
            int markGone = SimLogHas("no longer marked unstable (the cable out for 2 minutes)");
            Run(8 * 60);
            Window w = Mark();
            B.cable = 1; Note(); Run(3);
            Window plug = Since(w);
            Say("plugged in again after 11 minutes", plug);
#if HUB_FIX
            Expect("unplugged during the cut: in for the grace (10 s on: the cut kept, published plugged in)", keptIn);
            Expect("  ... 25 s on: out (no adapter for 20 s): the cut let go, published unplugged", outAfter && SimLogHas("the cable came out (no adapter for 20 s"));
            Expect("  ... the mark gone 2 minutes on", markGone);
            Expect("plugged in again 11 minutes later: iPadOS's chime as always (a plug-in)", plug.chimes == 1);
#else
            (void)keptIn; (void)outAfter; (void)markGone;
#endif
        } else if (!strcmp(s, "other")) {   // the cable moved to a good 30 W charger (no hub) during the unstable source's cut
            HubA12Z(80); SimSettings(80, 1);
            Start();
            Run(60);
            B.cable = 0; Note(); Run(2);
            B.cable = 1; B.watts = 30; B.family = (long long)0xFFFFFFFFE0024005ULL; B.desc = "usb-c 30w"; gSimHub = 0; Note();
            Run(10);
            int keptIn = SimHeldBy(700, "DisableInflow");
            Run(20);
            Say("moved to another charger (from the start)", Since((Window){0}));
#if HUB_FIX
            Expect("moved to another charger during the cut: the cut kept through the grace (under the cut the 18.5 iPad reads another adapter as out)", keptIn);
            Expect("  ... then the cable out, the cut let go, the mark gone (another adapter), on hold at the limit on the new one (iPadOS's charge limit)",
                   SimLogHas("the cable came out") && !SimHeldBy(700, "DisableInflow") && SimLogHas("no longer marked unstable (another adapter)") &&
                   SimPublishedState() == kMSBDChargeStateOnHold && MSBDChargeWordPlugged(SimWord()) && SimSocLive() == 1);
#else
            (void)keptIn;
#endif
        } else if (!strcmp(s, "stable")) {   // a good charger, no hub: coming down from 85 % to the hold, as in 1.8.9.7
            SimA12ZSoc(); B.watts = 30; B.soc = 85; B.loadMA = 1000; SimSettings(80, 1);
            Start();
            Window w0 = Mark();
            int down = SimPublishedState() == kMSBDChargeStateComingDown;
            int guard = 0;
            while (SimPublishedState() == kMSBDChargeStateComingDown && guard++ < 3 * 60) Run(60);
            Run(30 * 60);
            Window all = Since(w0);
            Say("85 % to the hold, then 30 minutes", all);
#if HUB_FIX
            Expect("a good charger: coming down from 85 %, on hold at 80 %, no blip, no mark, the hold kept 30 minutes", down &&
                   SimPublishedState() == kMSBDChargeStateOnHold && (int)(B.soc + 0.5) == 80 && !SimLogHas("power blip") && !SimLogHas("unstable"));
            Expect("  ... the cut's end quiet (the same adapter back within 20 s of the note), no other chime, the battery: the plug throughout",
                   all.chimes == 0 && all.quieted == 1 && all.glyphs == 0 && all.selfChecks == 0);
#else
            (void)down;
#endif
        } else if (!strcmp(s, "fiddle")) {   // on hold, a person re-seats the cable twice 3 minutes apart, then once more after 12 minutes (out 40 s)
            SimA12ZSoc(); B.watts = 30; B.soc = 80; SimSettings(80, 1);
            Start();
            Window w = Mark();
            B.cable = 0; Note(); Run(3); B.cable = 1; Note(); Run(180);
            B.cable = 0; Note(); Run(3); B.cable = 1; Note(); Run(60);
            Window two = Since(w);
            Say("re-seated twice", two);
            int twoBlips = SimLogHas("power blip 2 "), twoUnst = SimLogHas("unstable"), twoState = SimPublishedState(), twoSeq = gSimSocSeq;
            Run(12 * 60);
            Window w2 = Mark();
            B.cable = 0; Note(); Run(40); B.cable = 1; Note(); Run(30);
            Window late = Since(w2);
            Say("out 40 s, 12 minutes later", late);
#if HUB_FIX
            Expect("re-seated twice: 2 blips, not unstable, the same hold (no new plug-in: the same policy), the plug throughout, no chime",
                   twoBlips && !twoUnst && twoState == kMSBDChargeStateOnHold && twoSeq == 1 && two.glyphs == 0 && two.chimes == 0 && two.quieted == 2);
            Expect("  ... out 40 s, 12 minutes later: a plug-in, iPadOS's chime as always", late.chimes == 1);
#else
            (void)twoBlips; (void)twoUnst; (void)twoState; (void)twoSeq;
#endif
        } else if (!strcmp(s, "cutunplug") || !strcmp(s, "nowatch")) {
            // 218b: the cable pulled out during the job's cut (coming down from 95 %), `phase` s after the job's minute; the bar's plug timed from
            // the pull. cutunplug <15.6.1|16.7.7|17.5.1|18.5> <kbd|bare> <phase>: kbd -- the iPad on its Magic Keyboard (the adapter then reads the
            // keyboard's 3 W, "orion"), bare -- no adapter (0 W). nowatch: the battery service's note cannot be had (as before 218b, logged).
            const char *dev = argc > 2 ? argv[2] : "15.6.1";
            int kbd = argc > 3 && !strcmp(argv[3], "kbd");
            double phase = argc > 4 ? atof(argv[4]) : 30;
            if (!Device(dev, 95)) { printf("unknown iPad %s\n", dev); return 2; }
            gSimUnpluggedAdapter = kbd;
            if (!strcmp(s, "nowatch")) gSimSvcRefused = 1;
            SimSettings(80, 1);
            Start();
            int cutAtStart = SimPublishedState() == kMSBDChargeStateComingDown && SimHeldBy(700, "DisableInflow");
            RunReal(60);
            int reads0 = gSimFullReads, ticks0 = gRealTicks, ps0 = gRealPSNotes, svc0 = gSimSvcNotes;
            RunReal(10 * 60);
            int reads = gSimFullReads - reads0, ticks = gRealTicks - ticks0, ps = gRealPSNotes - ps0, svc = gSimSvcNotes - svc0;
            double at = gNextTick - 60 + phase;   // (to `phase` s after the job's minute)
            if (at < gSimNow + 0.25) at += 60;
            RunReal(at - gSimNow);
            int plugShown = gGlyph == 2 && SimPublishedState() == kMSBDChargeStateComingDown;
            Window w = Mark();
            double pulled = gSimNow; gPlugGoneAt = 0;
            B.cable = 0; Now();
            RunReal(120);
            double took = gPlugGoneAt > 0 ? gPlugGoneAt - pulled : -1;
            Window out = Since(w);
            printf("TIME  iPadOS %s%s, the cable pulled %.0f s after the job's minute during its cut: the bar's plug gone %.1f s after the pull\n",
                   dev, kbd ? " on its keyboard" : "", phase, took);
            int notes1 = gSimSvcNotes;
            RunReal(30 * 60);
            int restNotes = gSimSvcNotes - notes1;
#if SVC_FIX
            Expect("coming down from 95 % (the cut up), the bar's plug", cutAtStart && plugShown);
            if (!gSimSvcRefused) {
                Expect("  ... 10 minutes of the cut: the battery service's notes come (the fuel gauge, every 5 s), and bring no look of their own "
                       "(the battery read whole only at the job's minutes and iPadOS's notes)", svc >= 100 && reads <= ticks + ps);
                Expect("the cable pulled during the cut: the bar's plug gone 20-22 s after the pull (the blip grace, from the unplug itself)", took >= 20 && took <= 22);
                Expect("  ... seen away at the pull by the battery service's note (iPadOS's own note says nothing then)", SimLogHas("seen away by: the battery service"));
            } else {
                Expect("the battery service's note refused: said once, and the unplug is seen at the job's next look as before (plug gone at most 92 s on)",
                       SimLogHas("the battery service's notes cannot be had") && took >= 20 && took <= 92);
            }
            Expect("  ... out: the cut let go, published unplugged, no chime", SimLogHas("the cable came out (no adapter for 20 s from") &&
                   !SimHeldBy(700, "DisableInflow") && !MSBDChargeWordPlugged(SimWord()) && out.chimes == 0);
            Expect("  ... nothing at rest: the watch off within 2 minutes of the pull, no battery-service note to the job in the 30 minutes after", !gSimSvcArmed && restNotes == 0);
#else
            (void)cutAtStart; (void)plugShown; (void)reads; (void)ticks; (void)ps; (void)svc; (void)out; (void)restNotes;
#endif
        } else if (!strcmp(s, "cutblip")) {
            // 218b: during the job's cut (coming down from 95 %), the charger pulled from a hub that stays on iPad, for 3 s, twice 5 minutes
            // apart (iPad feeds the hub meanwhile: the adapter reads 3 W, kind 0): blips, not unplugs. cutblip <15.6.1|16.7.7|17.5.1|18.5>
            const char *dev = argc > 2 ? argv[2] : "15.6.1";
            if (!Device(dev, 95)) { printf("unknown iPad %s\n", dev); return 2; }
            gSimHub = 1; gSimHubAway = 3;   // (a hub with a good charger: it drops only when its charger goes)
            SimSettings(80, 1);
            Start();
            RunReal(90);
            Window w = Mark(); int seen0 = gAwaysSeen;
            SimHubDrop(); Now(); RunReal(5 * 60);
            SimHubDrop(); Now(); RunReal(5 * 60);
            Window two = Since(w);
            int seen = gAwaysSeen - seen0;
            printf("COUNT  iPadOS %s, 2 drops of the hub during the cut: %d seen by the job, %d chimes, %d battery-glyph changes, %d \"charging allowed\"; state %d\n",
                   dev, seen, two.chimes, two.glyphs, two.allowed, SimPublishedState());
#if SVC_FIX
            Expect("2 drops of the hub (3 s each) during the cut: both seen by the battery service's note, 2 blips, the cut kept, never the cable out",
                   seen == 2 && SimLogHas("power blip 2 ") && SimLogHas("seen away by: the battery service)") && SimLogHas(": the cut kept") &&
                   !SimLogHas("the cable came out") && SimHeldBy(700, "DisableInflow") && SimPublishedState() == kMSBDChargeStateComingDown);
            Expect("  ... the bar's plug throughout (0 changes), no chime, nothing let go, not marked unstable (2 in 10 minutes)",
                   two.glyphs == 0 && gGlyph == 2 && two.chimes == 0 && two.allowed == 0 && !SimLogHas("unstable"));
#else
            (void)two;
#endif
        } else if (!strcmp(s, "p4")) {
            // 218b: 9 Dec, an 18.5 iPad, 11:28-12:27 (the 179 report's P4): the cut held from 100 % on the weak charger behind the hub, 9 drops of
            // the hub (5 isolated, then 4 within 47 s from 12:26:52), each 3.5 s; the 1.8.9.7 job saw 1 (at 12:27:39), with notes as the iPads give them
            HubA12Z(100); SimSettings(80, 1); B.loadMA = 1500; gSimHubAway = 3.5;
            Start();
            RunReal(30);
            Window w = Mark(); int seen0 = gAwaysSeen;
            double t0 = gSimNow, drops[9] = { 187, 401, 1213, 2062, 3169, 3524, 3538, 3555, 3571 };
            for (int i = 0; i < 9; i++) { RunReal(t0 + drops[i] - gSimNow); SimHubDrop(); Now(); }
            RunReal(10);
            Window p4 = Since(w);
            int seen = gAwaysSeen - seen0;
            printf("COUNT  P4 replay: %d of 9 drops seen by the job; %d chimes, %d battery-glyph changes, %d \"charging allowed\", %d \"no new cut\"; battery %d %%, state %d\n",
                   seen, p4.chimes, p4.glyphs, p4.allowed, p4.noNewCut, (int)(B.soc + 0.5), SimPublishedState());
#if SVC_FIX
            Expect("9 Dec P4 with the iPads' notes: all 9 drops seen during the cut (the 1.8.9.7 job saw 1), 9 blips, never the cable out",
                   seen == 9 && SimLogHas("power blip 9 ") && !SimLogHas("the cable came out"));
            Expect("  ... the source marked unstable within the 12:26 cluster: the cut goes on (down to the floor)", SimLogHas("the power source is unstable: 3 blips") &&
                   SimPublishedState() == kMSBDChargeStateUnstable && SimHeldBy(700, "DisableInflow"));
            Expect("  ... 0 chimes, 0 battery-glyph changes, nothing let go", p4.chimes == 0 && p4.glyphs == 0 && p4.allowed == 0 && p4.noNewCut == 0);
#else
            (void)p4;
#endif
        } else if (!strcmp(s, "holdunplug")) {
            // 218b: the cable pulled out while on hold at the limit (iPadOS reads it as on power: its note comes at the unplug), as before 218b
            const char *dev = argc > 2 ? argv[2] : "15.6.1";
            if (!Device(dev, 80)) { printf("unknown iPad %s\n", dev); return 2; }
            SimSettings(80, 1);
            Start();
            RunReal(90);
            int held = SimPublishedState() == kMSBDChargeStateOnHold && gGlyph == 2, armsOnHold = gSimSvcArms;
            double pulled = gSimNow; gPlugGoneAt = 0;
            B.cable = 0; Now();
            RunReal(120);
            double took = gPlugGoneAt > 0 ? gPlugGoneAt - pulled : -1;
            printf("TIME  iPadOS %s, the cable pulled while on hold: the bar's plug gone %.1f s after the pull\n", dev, took);
            int notes1 = gSimSvcNotes;
            RunReal(30 * 60);
#if SVC_FIX
            Expect("on hold at 80 % (the plug), the battery service's watch off (iPadOS's note tells of an unplug then)", held && armsOnHold == 0);
            Expect("the cable pulled while on hold: the bar's plug gone 20-22 s after the pull (the grace, from iPadOS's note at the pull)", took >= 20 && took <= 22);
            Expect("  ... nothing at rest after it: the watch off, no battery-service note in 30 minutes", !gSimSvcArmed && gSimSvcNotes == notes1);
#ifdef MSBD_CHARGE_SMC_LOOK
            Expect("  ... no \"the SMC reads no adapter ... under our cut\" line: no cut was up, no SMC read (315, 310 F2.2)", !SimLogHas("the SMC reads no adapter"));
#endif
#else
            (void)held; (void)armsOnHold; (void)notes1;
#endif
        } else if (!strcmp(s, "m2cut") || !strcmp(s, "m2replug")) {
            // 304: the M2 on 16.6, 16 Dec 22:49-23:39: coming down from the top on its 15 W PD charger, the cable pulled during the cut; its battery
            // service went on reading the plug-in's adapter (SimM2: gSimCutKeepsAdapter), the cable and iPadOS's power read 0 as under any cut, and
            // the 1.9.0 job kept the cut, both powerd holds (the stay-awake too) and the bar's plug for 50 minutes on the battery. The SMC's AC-W
            // follows the cable (smcDiagnose). m2cut <phase>: the cable pulled `phase` s after the job's minute. m2replug: then plugged in again
            // 2 minutes after the unplug, pulled again during the next cut.
            double phase = argc > 2 ? atof(argv[2]) : 30;
            SimM2(); B.soc = 95; SimSettings(80, 1);
            Start();
            int cutAtStart = SimPublishedState() == kMSBDChargeStateComingDown && SimHeldBy(700, "DisableInflow") && SimHeldBy(700, "PreventUserIdleSystemSleep");
            RunReal(6 * 60);
            double at = gNextTick - 60 + phase;
            if (at < gSimNow + 0.25) at += 60;
            RunReal(at - gSimNow);
            int plugShown = gGlyph == 2 && SimPublishedState() == kMSBDChargeStateComingDown;
            Window w = Mark();
            double pulled = gSimNow, awakeGone = -1, cutGone = -1; gPlugGoneAt = 0;
            int cutNoAwake = 0;   // (315: looks where the job held the cut but not the stay-awake)
            B.cable = 0; Now();
            while (gSimNow - pulled < 120 - 1e-6) {
                RunReal(0.5);
                if (awakeGone < 0 && !SimHeldBy(700, "PreventUserIdleSystemSleep")) awakeGone = gSimNow - pulled;
                if (cutGone < 0 && !SimHeldBy(700, "DisableInflow")) cutGone = gSimNow - pulled;
                if (SimHeldBy(700, "DisableInflow") && !SimHeldBy(700, "PreventUserIdleSystemSleep")) cutNoAwake++;
            }
            double took = gPlugGoneAt > 0 ? gPlugGoneAt - pulled : -1;
            Window out = Since(w);
            printf("TIME  the M2 (16.6), the cable pulled %.0f s after the job's minute during its cut: the bar's plug gone %.1f s, the stay-awake %.1f s after the pull\n",
                   phase, took, awakeGone);
            Expect("the M2 coming down from 95 % (the cut and the stay-awake up), the bar's plug", cutAtStart && plugShown);
            Expect("the cable pulled during the cut, the battery service still reading the plug-in's adapter: the bar's plug gone 20-32 s after the pull "
                   "(the SMC's AC-W looked at every 10 s while the cut is up, then the blip grace)", took >= 20 && took <= 32);
            Expect("  ... logged: the SMC reads no adapter while the battery service reads the plug-in's, then the cable came out",
                   SimLogHas("the SMC reads no adapter") && SimLogHas("the cable came out (no adapter for 20 s from"));
            Expect("  ... out: the cut and every powerd hold of the job let go (DisableInflow, ChargeInhibit, the stay-awake), CHTE 0, published unplugged, no chime",
                   !SimHeldBy(700, "DisableInflow") && !SimHeldBy(700, "ChargeInhibit") && !SimHeldBy(700, "PreventUserIdleSystemSleep") && gSimChte == 0 &&
                   !MSBDChargeWordPlugged(SimWord()) && out.chimes == 0);
            // (315, 310 F2.1: 304 let go of the stay-awake at the first look that saw the SMC's no adapter, 20 s before the cut: an iPad with its
            //  screen off could go to sleep with the cut up, and asleep nothing of the job runs to let go of it -- the grace's look is on the
            //  uptime clock, which stops in sleep -- nor sees a plug-in the cut hides)
            printf("(the cut gone %.1f s, the stay-awake %.1f s after the pull; %d half-seconds with the cut and no stay-awake)\n", cutGone, awakeGone, cutNoAwake);
            Expect("  ... the stay-awake as long as the cut, never the cut alone (asleep, nothing would let go of it); both gone with the grace, 20-32 s after the pull",
                   cutNoAwake == 0 && awakeGone >= 20 && awakeGone <= 32 && cutGone >= 0 && awakeGone >= cutGone);
            if (!strcmp(s, "m2cut")) {
                int reads1 = gSimAcwReads, notes1 = gSimSvcNotes;
                RunReal(30 * 60);
                Expect("  ... nothing at rest after it: the SMC not looked at, no battery-service note to the job in the 30 minutes after",
                       gSimAcwReads == reads1 && gSimSvcNotes == notes1);
            } else {
                // (315, 310 F2.3: "lag": AC-W reads no adapter for the first 2 s of the plug-in -- the adapter settling -- while the cable reads in,
                //  and the job looks twice in them: at the plug-in (5 W first) and at the adapter's own figure a second later (a USB-C PD charger
                //  settling). 304 took that for "twice in a row" and stopped using the SMC for the run.)
                int lag = argc > 3 && !strcmp(argv[3], "lag");
                B.cable = 1;
                if (lag) {
                    long long w = B.watts;
                    gSimAcwStuck = -1; B.watts = 5; Now(); SimAdvance(1); B.watts = w; SimPowerSourceChanged(); SimAdvance(1); gSimAcwStuck = -9;
                    printf("(the plug-in's settling looks: the SMC %s)\n", gSmcTrust.trust == 2 ? "no longer used in this run" : "still used");
                } else Now();
                RunReal(120);
                int st = SimPublishedState();
                printf("(plugged in again 2 minutes after the unplug: state %d, battery %d %%)\n", st, (int)(B.soc + 0.5));
                Expect("plugged in again 2 minutes later (the same charger): the normal logic again -- published plugged, held (a new cut waits for its 30 minutes) "
                       "or coming down, never \"read as out but is in\" (the unplug was real)", MSBDChargeWordPlugged(SimWord()) &&
                       (st == kMSBDChargeStateOnHold || st == kMSBDChargeStateComingDown) && !SimLogHas("no new cut until it comes out"));
                int guard = 0;
                while (!SimHeldBy(700, "DisableInflow") && guard++ < 40) RunReal(60);
                int reads2 = gSimAcwReads;
                RunReal(60);
                Expect("  ... coming down again once a new cut may start (the cut and the stay-awake up), the SMC looked at again during it",
                       SimPublishedState() == kMSBDChargeStateComingDown && SimHeldBy(700, "DisableInflow") && SimHeldBy(700, "PreventUserIdleSystemSleep") &&
                       gSimAcwReads > reads2);
                double pulled2 = gSimNow; gPlugGoneAt = 0;
                B.cable = 0; Now(); RunReal(120);
                double took2 = gPlugGoneAt > 0 ? gPlugGoneAt - pulled2 : -1;
                printf("TIME  pulled again during the second cut: the bar's plug gone %.1f s after the pull\n", took2);
                Expect("  ... pulled again during that cut: out again 20-32 s after the pull, nothing of the job held, published unplugged",
                       took2 >= 20 && took2 <= 32 && !SimHeldBy(700, "DisableInflow") && !SimHeldBy(700, "PreventUserIdleSystemSleep") && !MSBDChargeWordPlugged(SimWord()));
            }
        } else if (!strcmp(s, "m2firstsecond")) {
            // 18 Dec, 2 of 2 re-plugs: above the limit on the battery, the limit changed there (so a new cut may start at once), then plugged in:
            // the cut goes up in the plug-in's own second, when the battery service has the charger's watts, kind and name but no ID yet
            // ("adapter when the cut goes up: 20 W, kind ffffffffe000400a, ID 0"); ID 28687 a second later was "another adapter", and 26 s after
            // the plug-in "the cable came out" was logged with the cable in, the cut let go and the iPad held for 30 minutes.
            SimM2(); B.watts = 20; B.soc = 89; B.cable = 0; SimSettings(90, 1);
            Start(); RunReal(90);
            SimSettingsWrite(@MSBD_CHARGE_LIMIT_KEY, @85, 1); RunReal(30);
            Expect("on the battery at 89 % with the limit now 85 %: nothing held", !SimHeldBy(700, "DisableInflow") && !SimHeldBy(700, "ChargeInhibit"));
            gSimAdapterID = 0; B.cable = 1; Now();
            Expect("plugged in: the cut up in the plug-in's first second, the adapter's ID not read yet", SimHeldBy(700, "DisableInflow") && SimLogHas(", ID 0;"));
            SimAdvance(1); gSimAdapterID = 28687; Now();
            RunReal(5 * 60);
            printf("(5 minutes on: state %d, battery %d %%)\n", SimPublishedState(), (int)(B.soc + 0.5));
            Expect("  ... the ID read a second later: the same charger, the cable not taken for out, coming down all along",
                   !SimLogHas("the cable came out") && SimPublishedState() == kMSBDChargeStateComingDown && SimHeldBy(700, "DisableInflow") && MSBDChargeWordPlugged(SimWord()));
            double pulled = gSimNow; gPlugGoneAt = 0;
            B.cable = 0; Now(); RunReal(120);
            double took = gPlugGoneAt > 0 ? gPlugGoneAt - pulled : -1;
            printf("TIME  pulled during that cut: the bar's plug gone %.1f s after the pull\n", took);
            Expect("  ... pulled during that cut: out 20-32 s after the pull, nothing held, published unplugged",
                   took >= 20 && took <= 32 && SimLogHas("the cable came out") && !SimHeldBy(700, "DisableInflow") && !MSBDChargeWordPlugged(SimWord()));
        } else if (!strcmp(s, "m2hold")) {
            // 304: the M2 on hold at its limit, the hold moved to CHTE (powerd's ChargeInhibit does not reach its charger: 275), the cable pulled
            SimM2(); B.soc = 80; SimSettings(80, 1);
            Start();
            RunReal(10 * 60);
            int st0 = SimPublishedState(), held = st0 == kMSBDChargeStateOnHold && gSimChte == 1 && gGlyph == 2;
            double pulled = gSimNow; gPlugGoneAt = 0;
            B.cable = 0; Now();
            RunReal(120);
            double took = gPlugGoneAt > 0 ? gPlugGoneAt - pulled : -1;
            printf("TIME  the M2 on hold (state %d, CHTE %d, battery %d %%), the cable pulled: the bar's plug gone %.1f s after the pull\n", st0, gSimChte, (int)(B.soc + 0.5), took);
            Expect("the M2 on hold at its limit, the hold on CHTE, the bar's plug", held);
            Expect("the cable pulled while on hold: the plug gone 20-22 s after the pull (the cable reads out: no cut hides it)", took >= 20 && took <= 22);
            Expect("  ... out: CHTE written back to 0, no hold, cut or stay-awake of the job with powerd, published unplugged", gSimChte == 0 &&
                   !SimHeldBy(700, "ChargeInhibit") && !SimHeldBy(700, "DisableInflow") && !SimHeldBy(700, "PreventUserIdleSystemSleep") && !MSBDChargeWordPlugged(SimWord()));
            Expect("  ... no \"the SMC reads no adapter ... under our cut\" line: no cut was up (315, 310 F2.2)", !SimLogHas("the SMC reads no adapter"));
        } else if (!strcmp(s, "m2restart")) {
            // 315 (310 F2.3): the job started again during a cut (a package upgrade: --stop, the job gone, --reset, a new job), the cut's bits
            // still showing at the new job's first look (the M2 16 Dec 20:34:40-20:35:00), the cable read in, AC-W 1, and the new job's cut up at
            // that look. 304 learnt the SMC's word only at a look with no cut showing, and never under a cut: not used for that whole come-down.
            SimM2(); B.soc = 95; SimSettings(80, 1); gSimCutBitLinger = 25;
            Start();
            RunReal(3 * 60);
            int firstCut = SimHeldBy(700, "DisableInflow");
            SimCommand(901, "--stop"); SimKill(700); SimCommand(902, "--reset");
            FreshJobStatics();   // (the new process knows nothing of the last one's)
            int showing = CutShown(SimBatteryProps()) != 0;
            SimStartJob(701); gNextTick = gSimNow + 60; Now();
            int cutAgain = SimHeldBy(701, "DisableInflow") && SimHeldBy(701, "PreventUserIdleSystemSleep");
            RunReal(3 * 60);
            double pulled = gSimNow; gPlugGoneAt = 0;
            B.cable = 0; Now(); RunReal(120);
            double took = gPlugGoneAt > 0 ? gPlugGoneAt - pulled : -1;
            printf("TIME  the M2 (16.6) after a reinstall during the cut (the cut showing at the new job's start: %d): the bar's plug gone %.1f s after the pull\n", showing, took);
            Expect("coming down, then a reinstall during the cut: the cut's bits still show at the new job's first look, and it raises its cut at once",
                   firstCut && showing && cutAgain);
            Expect("  ... the cable pulled during the new job's cut: seen by the SMC (out 20-32 s after the pull), nothing of the job held, published unplugged",
                   took >= 20 && took <= 32 && !SimHeldBy(701, "DisableInflow") && !SimHeldBy(701, "PreventUserIdleSystemSleep") && !MSBDChargeWordPlugged(SimWord()));
        } else if (!strcmp(s, "acwcuthides")) {
            // 315: an SMC iPad whose AC-W reads no adapter while the job's cut is up, the cable in (the port not powering it then) and whose battery
            // service updates under the cut (the 15.6.1 and 18.5 iPads: 218b, 179). Only the M2's AC-W under the cut is known (1, 275).
            // 304 would take the cut's own "none" for the cable out: every cut let go after the grace. The SMC's word is used under the cut only
            // where AC-W read an adapter under one; the cable as the battery service reads it otherwise.
            SimM1(); B.watts = 13; B.family = (long long)0xFFFFFFFFE000400AULL; B.soc = 95; B.loadMA = 1000; gSimAcwHere = 1; gSimAcwCutHides = 1; SimSettings(80, 1);
            Start();
            RunReal(15 * 60);
            Expect("AC-W reads no adapter under the cut with the cable in: the cut goes on (coming down, the cut and the stay-awake up, the plug), never \"the cable came out\"",
                   SimPublishedState() == kMSBDChargeStateComingDown && SimHeldBy(700, "DisableInflow") && SimHeldBy(700, "PreventUserIdleSystemSleep") &&
                   gGlyph == 2 && !SimLogHas("the cable came out") && !SimLogHas("the SMC reads no adapter"));
            double pulled = gSimNow; gPlugGoneAt = 0;
            B.cable = 0; Now(); RunReal(120);
            double took = gPlugGoneAt > 0 ? gPlugGoneAt - pulled : -1;
            printf("TIME  the 15.6.1 iPad, AC-W none under the cut: the cable pulled during the cut, the bar's plug gone %.1f s after the pull\n", took);
            Expect("  ... a real pull during that cut: out as before 304, from the battery service (20-32 s), nothing of the job held",
                   took >= 20 && took <= 32 && !SimHeldBy(700, "DisableInflow") && !SimHeldBy(700, "PreventUserIdleSystemSleep") && !MSBDChargeWordPlugged(SimWord()));
        } else if (!strcmp(s, "m2keylies")) {
            // 304: an SMC whose AC-W does not follow the cable (reads no adapter with the cable in): never used -- no cut ends with the cable in
            SimM2(); gSimAcwStuck = -1; B.soc = 95; SimSettings(80, 1);
            Start();
            RunReal(15 * 60);
            Expect("AC-W reads no adapter with the cable read in: not used -- coming down goes on (the cut and the stay-awake up, the plug), nothing let go",
                   SimPublishedState() == kMSBDChargeStateComingDown && SimHeldBy(700, "DisableInflow") && SimHeldBy(700, "PreventUserIdleSystemSleep") &&
                   gGlyph == 2 && !SimLogHas("the cable came out") && !SimLogHas("charging allowed"));
            Expect("  ... logged once: the SMC's AC-W does not follow the cable here", SimLogHas("the SMC's AC-W reads no adapter with the cable in"));
        } else { printf("unknown scenario %s\n", s); return 2; }
        if (getenv("HUB_LOG")) printf("---- the job's log\n%s", [[NSString stringWithContentsOfFile:@kLogFile encoding:NSUTF8StringEncoding error:nil] ?: @"" UTF8String]);
    }
    return SimDone();
}
