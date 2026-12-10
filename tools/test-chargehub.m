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

// ---- SpringBoard: the chime (ChargeQuiet.x CQQuiet), the bar's battery
static const int kSB = 50;
static int gSBExt = -1, gChimes, gQuieted, gGlyph = -1, gGlyphChanges;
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
        } else { printf("unknown scenario %s\n", s); return 2; }
        if (getenv("HUB_LOG")) printf("---- the job's log\n%s", [[NSString stringWithContentsOfFile:@kLogFile encoding:NSUTF8StringEncoding error:nil] ?: @"" UTF8String]);
    }
    return SimDone();
}
