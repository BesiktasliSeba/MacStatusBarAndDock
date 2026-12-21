// test-chargekbd.m -- 400 (20 Dec): a steady laptop USB-C PD charger plugged into the Magic Keyboard's USB-C pass-through port (Smart Connector
// kind ffffffffe0024005, 23 W at 9 V while charging / 13 W at 5 V while held at 80 % by iPadOS's charge limit) briefly pulses
// AppleRawExternalConnected 0 -> 1 for 0 s or ~1 s while powerlog ExternalConnected stays 1 and AdapterDetails keeps 13 W, kind ffffffffe0024005.
// 1.8.9.8's MSBDChargeBlipStep counted every >= 0 s away as a power-source blip, so three 0 s pulses in 19 s (12:08:07, 12:08:13, 12:08:26)
// marked the steady charger unstable and cut inflow to drain the battery toward 60 %.
// Meanwhile, on a real collapsing USB-C hub (12-13 Dec: 198 drops of 2-8 s on a weak 10 W 5 V hub), 189 of 198 drops still reported stale 10 W,
// kind ffffffffe000400a on the first away callback before updating to 3 W, kind 0 -- so ignoring described adapters on away looks breaks 1.8.9.8.
// Also checks that a transiently unstable source never leaves the user without the 80 % limit for the rest of a plug-in, and clears its unstable
// mark once steady on the adapter (without our cut) for 30 minutes, while never clearing it prematurely during the cut or on a collapsing hub.
#include "chargejob-sim.h"
#include "../common/BatteryMenu.h"

static int Soc(void) { return (int)(B.soc + 0.5); }
static int LogCount(const char *s) {
    NSString *log = [NSString stringWithContentsOfFile:@kLogFile encoding:NSUTF8StringEncoding error:nil];
    return log ? (int)[log componentsSeparatedByString:@(s)].count - 1 : 0;
}

// One pass-through cable-bit dip: AppleRawExternalConnected reads 0 for `secs` (ExternalConnected stays 1 when keepExt is set, as powerlog showed
// on 20 Dec), AdapterDetails reads `awayW` (same kind, or a transient step kind), then AppleRawExternalConnected is 1 again at `inW`.
static void KbdDip(double secs, long long awayW, long long awayKind, long long inW, long long inKind, int keepExt) {
    long long savedKind = B.family;
    gSimReadAway = 1; gSimReadAwayKeepExt = keepExt; B.watts = awayW; B.family = awayKind;
    SimPowerSourceChanged();
    if (secs > 0) SimAdvance(secs);
    gSimReadAway = 0; gSimReadAwayKeepExt = 0; B.watts = inW; B.family = inKind ? inKind : savedKind;
    SimPowerSourceChanged();
    SimRunDue();
}

// A real collapsing-hub drop of `secs`: when `staleAway` is 1, the first away callback still reads stale 10 W, kind e000400a (as 189/198 real
// drops did on 12-13 Dec); when 0, it reads 3 W, kind 0 (iPad feeding the hub, 9 Dec).
static void RealHubDrop(double secs, int staleAway) {
    if (staleAway) { gSimReadAway = 1; gSimReadAwayKeepExt = 0; }
    else gSimSourceAway = 1;
    SimPowerSourceChanged();
    SimAdvance(secs);
    gSimReadAway = 0; gSimSourceAway = 0;
    SimPowerSourceChanged();
    SimRunDue();
}

int main(int argc, char **argv) {
    const char *s = argc > 1 ? argv[1] : "";
    const long long kSmartKind = (long long)0xFFFFFFFFE0024005ULL;
    const long long kStepKind  = (long long)0xFFFFFFFFE0004007ULL;
    const long long kHubKind   = (long long)0xFFFFFFFFE000400AULL;
    @autoreleasepool {
        if (!strcmp(s, "kbd-hold")) {
            // Replay of 18-20 Dec on an 18.5 iPad with iPadOS's charge limit at 80 %:
            //   1) 23 W -> 13 W step-down on hold entry with a 0 s transient (18 Dec 06:33:25, kind e0004007 meanwhile)
            //   2) three 0 s dips within 19 s at 13 W (20 Dec 12:08:07, 12:08:13, 12:08:26)
            //   3) three afternoon dips including a 1.1 s straddle ("away 1 s", 20 Dec 14:57:21, 15:36:48, 15:47:48)
            //   4) 3 hours continuous hold afterwards: steady 80 %, 0 cuts, SOC policy never removed, battery menu line honest.
            SimA12ZSoc(); SimSettings(80, 1);
            B.soc = 80; B.watts = 23; B.family = kSmartKind; B.desc = "pd charger";
            B.loadMA = 910; B.chargeMA = 3000;
            gSimAcwHere = 1;
            SimStartJob(700);
            SimMinutes(1);
            int seq0 = gSimSocSeq;
            Expect("on hold at 80 % on the keyboard pass-through charger (iPadOS's charge limit live)",
                   SimPublishedState() == kMSBDChargeStateOnHold && Soc() == 80 && SimSocLive() == 1 && seq0 == 1);

            // 18 Dec 06:33:25: 0 s step-down 23 W -> 13 W
            KbdDip(0.05, 13, kStepKind, 13, kSmartKind, 1);
            SimAdvance(10); SimRunDue();
            // 20 Dec 12:08:07, 12:08:13 (+6 s), 12:08:26 (+13 s): three 0 s dips in 19 s at 13 W
            KbdDip(0.10, 13, kSmartKind, 13, kSmartKind, 1);
            SimAdvance(6); SimRunDue();
            KbdDip(0.08, 13, kSmartKind, 13, kSmartKind, 1);
            SimAdvance(13); SimRunDue();
            KbdDip(0.12, 13, kSmartKind, 13, kSmartKind, 1);
            SimMinutes(1); SimRunDue();
            // Afternoon cluster with a 1.1 s straddle ("away 1 s") and ExternalConnected also dipping 0 briefly
            KbdDip(0.20, 13, kSmartKind, 13, kSmartKind, 0);
            SimAdvance(120); SimRunDue();
            KbdDip(1.10, 13, kSmartKind, 13, kSmartKind, 0);
            SimAdvance(120); SimRunDue();
            KbdDip(0.35, 13, kSmartKind, 13, kSmartKind, 1);
            SimMinutes(1); SimRunDue();

            char menuLine[96] = "";
            int hasLine = MSBDBattMenuLine(SimWord(), Soc(), MSBDChargeWordWhy(SimWord()), MSBDChargeWordWatts(SimWord()), menuLine, sizeof menuLine);
            printf("COUNT  after 7 pass-through dips (incl. 3 in 19 s and 1.1 s): %d power blips, battery %d %%, state %d, cut %s, menu \"%s\"\n",
                   LogCount("power blip "), Soc(), SimPublishedState(), SimHeldBy(700, "DisableInflow") ? "up" : "down", menuLine);
            Expect("7 pass-through dips (0 s and 1.1 s): 0 power blips counted, not marked unstable, no DisableInflow cut, same SOC policy kept",
                   LogCount("power blip ") == 0 && !SimLogHas("the power source is unstable") && !SimHeldBy(700, "DisableInflow") &&
                   SimPublishedState() == kMSBDChargeStateOnHold && SimSocLive() == 1 && gSimSocSeq == seq0);
            Expect("  ... menu bar battery line stays honest (\"Charging On Hold at 80%\", plug glyph on)",
                   hasLine && !strcmp(menuLine, "Charging On Hold at 80%") && MSBDBattHoldPlug(SimWord()) == 1);

            int minSoc = 100, maxSoc = 0, cutSeen = 0;
            for (int i = 0; i < 180; i++) {
                SimMinutes(1); SimRunDue();
                if (Soc() < minSoc) minSoc = Soc();
                if (Soc() > maxSoc) maxSoc = Soc();
                if (SimHeldBy(700, "DisableInflow")) cutSeen = 1;
            }
            Expect("  ... 3 hours on: battery held at 80 % throughout (never run down, 0 cuts, limit never dropped)",
                   minSoc >= 80 && maxSoc <= 80 && !cutSeen && SimPublishedState() == kMSBDChargeStateOnHold && SimSocLive() == 1 && gSimSocSeq == seq0);
        } else if (!strcmp(s, "hub-stale-away")) {
            // 12-13 Dec real collapsing USB-C hub: away 3.5 s each, AdapterDetails still reading stale 10 W, kind e000400a on the away callback.
            // Must mark unstable at the 3rd drop, cut down to 60 %, let go once at 60 %, then when the source stabilizes charge back to 80 %,
            // HOLD at 80 % (limit never lost for the rest of the plug-in!), and clear the unstable mark after 30 steady minutes on the adapter.
            SimA12ZSoc(); SimSettings(80, 1);
            B.soc = 80; B.watts = 10; B.family = kHubKind; B.desc = "";
            B.loadMA = 1000; B.chargeMA = 2500;
            SimStartJob(700);
            SimMinutes(1);
            for (int i = 0; i < 3; i++) { RealHubDrop(3.5, 1); SimAdvance(8); SimRunDue(); }
            Expect("real 3.5 s hub drops with stale 10 W, kind e000400a away reading: all 3 counted, marked unstable, DisableInflow raised",
                   LogCount("power blip ") == 3 && SimLogHas("read as 10 W, kind ffffffffe000400a meanwhile") &&
                   SimLogHas("the power source is unstable: 3 blips") && SimPublishedState() == kMSBDChargeStateUnstable &&
                   SimHeldBy(700, "DisableInflow"));

            // During the cut down to 60 % (~1.7 hours with 0 blips because iPad draws nothing), unstable MUST NOT clear mid-cut.
            int guard = 0;
            while (SimPublishedState() == kMSBDChargeStateUnstable && guard++ < 300) { SimMinutes(1); SimRunDue(); }
            int floorSoc = Soc(), floorState = SimPublishedState();
            Expect("  ... reaches the 60 % floor without clearing mid-cut, lets go once, charges toward 80 % (kept awake)",
                   floorSoc >= 59 && floorSoc <= 61 && floorState == kMSBDChargeStateCharging && !SimHeldBy(700, "DisableInflow") &&
                   SimHeldBy(700, "PreventUserIdleSystemSleep") && SimLogHas("the cut lets go, once") &&
                   !SimLogHas("no longer marked unstable"));

            // Now the charger recovers (0 further drops): verify it charges back to 80 % and HOLDS at 80 % (never charges past the limit to 100 %!).
            for (int i = 0; i < 90; i++) { SimMinutes(1); SimRunDue(); }
            char holdLine[96] = "";
            MSBDBattMenuLine(SimWord(), Soc(), MSBDChargeWordWhy(SimWord()), MSBDChargeWordWatts(SimWord()), holdLine, sizeof holdLine);
            printf("COUNT  90 min after floor on recovered source: battery %d %%, state %d, socLive %d, menu \"%s\"\n",
                   Soc(), SimPublishedState(), SimSocLive(), holdLine);
            Expect("  ... recovered charger never loses the 80 % limit: stops and holds at 80 % (never charges on to 100 %), no second cut",
                   Soc() >= 80 && Soc() <= 81 && SimPublishedState() == kMSBDChargeStateOnHold && SimSocLive() == 1 &&
                   !SimHeldBy(700, "DisableInflow") && !strcmp(holdLine, "Charging On Hold at 80%"));
            Expect("  ... after >= 30 steady minutes on the adapter (0 blips without our cut), the unstable mark clears cleanly",
                   SimLogHas("the power source is no longer marked unstable (steady on the adapter for 30 minutes)") && !gUnstable && !gUnstableLetGo);
        } else if (!strcmp(s, "hub-drops")) {
            // 9 Dec continually collapsing hub (4.5 s away reading 3 W, kind 0 every 6.5 s whenever iPad draws from it):
            // cuts to 60 %, lets go once, and because the hub keeps collapsing after 60 %, gUnstable & gUnstableLetGo stay set (no second cut loop).
            SimA12ZSoc(); SimSettings(80, 1);
            B.soc = 80; B.watts = 10; B.family = kHubKind; B.desc = "";
            B.loadMA = 1000; B.chargeMA = 1500;
            gSimHub = 1;
            SimStartJob(700);
            for (int i = 0; i < 60; i++) {
                SimAdvance(0.5);
                if (SimHubStep()) SimPowerSourceChanged();
                SimRunDue();
            }
            Expect("collapsing 5 V hub (4.5 s drops, 3 W kind 0): marked unstable within 30 s, cut raised",
                   SimLogHas("the power source is unstable: 3 blips") && SimPublishedState() == kMSBDChargeStateUnstable &&
                   SimHeldBy(700, "DisableInflow"));
            int guard = 0;
            while (SimPublishedState() == kMSBDChargeStateUnstable && guard++ < 300) {
                for (int k = 0; k < 120; k++) {
                    SimAdvance(0.5);
                    if (SimHubStep()) SimPowerSourceChanged();
                    SimRunDue();
                }
                int was = gSimPid; gSimPid = gSimJobPid; Evaluate(nil); gSimPid = was;
            }
            int at = Soc();
            // Run 40 more minutes on the continually collapsing hub after the floor: must NOT clear unstable or start a second cut.
            for (int m = 0; m < 40; m++) {
                for (int k = 0; k < 120; k++) {
                    SimAdvance(0.5);
                    if (SimHubStep()) SimPowerSourceChanged();
                    SimRunDue();
                }
                int was = gSimPid; gSimPid = gSimJobPid; Evaluate(nil); gSimPid = was;
            }
            Expect("  ... down to 60 %, lets go once, and while the hub keeps collapsing unstable stays set (no second cut)",
                   at >= 59 && at <= 61 && LogCount("the cut lets go, once") == 1 && LogCount("the power source is unstable: 3 blips") == 1 &&
                   gUnstable && gUnstableLetGo && !SimLogHas("no longer marked unstable"));
        } else if (!strcmp(s, "transient-under-limit")) {
            // 3 real 3.5 s cable bumps while charging at 62 % (marks unstable), then 45 minutes of rock-steady charging up to 80 %:
            // unstable clears at 30 minutes of steady charging, so reaching 80 % holds at 80 % instead of draining 80 % -> 60 %.
            SimA12ZSoc(); SimSettings(80, 1);
            B.soc = 62; B.watts = 23; B.family = kSmartKind; B.desc = "pd charger";
            B.loadMA = 800; B.chargeMA = 2200;
            SimStartJob(700);
            SimMinutes(1);
            for (int i = 0; i < 3; i++) { RealHubDrop(3.5, 0); SimAdvance(10); SimRunDue(); }
            int markedBelow = gUnstable && !SimHeldBy(700, "DisableInflow");
            int cutEver = 0;
            for (int i = 0; i < 60; i++) {
                SimMinutes(1); SimRunDue();
                if (SimHeldBy(700, "DisableInflow")) cutEver = 1;
            }
            printf("COUNT  after 3 bumps at 62 %% + 60 min steady charging: battery %d %%, state %d, cutEver %d, gUnstable %d\n",
                   Soc(), SimPublishedState(), cutEver, (int)gUnstable);
            Expect("3 real drops at 62 % mark unstable without cutting under the limit", markedBelow);
            Expect("  ... 30+ min of steady blip-free charging clears unstable before 80 %, holding at 80 % with 0 cuts",
                   !cutEver && !gUnstable && Soc() == 80 && SimPublishedState() == kMSBDChargeStateOnHold && SimSocLive() == 1 &&
                   SimLogHas("the power source is no longer marked unstable (steady on the adapter for 30 minutes)"));
        } else {
            fprintf(stderr, "unknown scenario %s\n", s);
            return 2;
        }
    }
    return SimDone();
}
