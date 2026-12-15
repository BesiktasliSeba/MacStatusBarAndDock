// test-dockturn.c -- Mac test of statusbar/DockTurnRule.h (264b, KT 14 Dec, M2 iPadOS 16.6): an app opening or closing leaves the Dock where it
// is unless the screen really turns. SpringBoard's transaction sent the Dock away whenever its active orientation and the device's disagreed
// (portrait after a respring, the device in landscape), though the layouts stayed in the screen's orientation. 264c (review 268): the Stage Manager
// engine only (B3), never into a full-screen layout (B2), never an assertion with a completion (B1). Run by test-dockturn.sh.
#include <stdio.h>
#include "../statusbar/DockTurnRule.h"
static int fails = 0, checks = 0;
static void Int(const char *what, int got, int want) { checks++; if (got == want) printf("PASS  %s\n", what); else { fails++; printf("FAIL  %s (got %d, want %d)\n", what, got, want); } }
int main(void) {
    // the Stage Manager engine on (264c B3: the only engine the fix arms with; MilkyWay4 / Zetsu / Aerial pass 0, as "no engine" below)
    Int("engine: Home -> app, layouts 1 -> 1, screen 1 (the M2 after a respring, the device in landscape): the Dock stays", MSBDDockTurnLeavesDock(1, 1, 1, 1, 0), 1);
    Int("engine: app -> Home in landscape, layouts 3 -> 3, screen 3: the Dock stays", MSBDDockTurnLeavesDock(1, 3, 3, 3, 0), 1);
    Int("engine: the other landscape, 4 -> 4, screen 4: the Dock stays", MSBDDockTurnLeavesDock(1, 4, 4, 4, 0), 1);
    Int("engine: upside down, 2 -> 2, screen 2: the Dock stays", MSBDDockTurnLeavesDock(1, 2, 2, 2, 0), 1);
    Int("engine: the layout turns (1 -> 3): SpringBoard decides (the Dock goes for the turn)", MSBDDockTurnLeavesDock(1, 1, 3, 1, 0), 0);
    Int("engine: the layout turns the other way (3 -> 1, screen 3): SpringBoard decides", MSBDDockTurnLeavesDock(1, 3, 1, 3, 0), 0);
    Int("engine: layouts 3 -> 3 but the screen is in 1 (it turns to the layout): SpringBoard decides", MSBDDockTurnLeavesDock(1, 3, 3, 1, 0), 0);
    Int("engine: landscape 3 -> 4 (half a turn): SpringBoard decides", MSBDDockTurnLeavesDock(1, 3, 4, 3, 0), 0);
    Int("engine: the previous layout not readable (0): SpringBoard decides", MSBDDockTurnLeavesDock(1, 0, 1, 1, 0), 0);
    Int("engine: the new layout not readable (0): SpringBoard decides", MSBDDockTurnLeavesDock(1, 1, 0, 1, 0), 0);
    Int("engine: the screen's orientation not readable (0): SpringBoard decides", MSBDDockTurnLeavesDock(1, 1, 1, 0, 0), 0);
    Int("engine: an orientation out of range (5, face up): SpringBoard decides", MSBDDockTurnLeavesDock(1, 5, 5, 5, 0), 0);
    Int("engine: a negative value (unreadable getter): SpringBoard decides", MSBDDockTurnLeavesDock(1, -1, -1, -1, 0), 0);
    // no engine of ours, or MilkyWay4 / Zetsu / Aerial (264c B3): Apple's Dock, as before
    Int("no engine: layouts 1 -> 1, screen 1: SpringBoard decides (Apple's Stage Manager hides the Dock in an app anyway)", MSBDDockTurnLeavesDock(0, 1, 1, 1, 0), 0);
    Int("no engine: a turn: SpringBoard decides", MSBDDockTurnLeavesDock(0, 1, 3, 1, 0), 0);
    // which assertion made during such a transition is the transaction's own Dock-away one
    Int("in the transition: progress 0, the transaction's reason: left without the Dock", MSBDDockTurnIsTransitionAway(1, 0.0, 1, 0), 1);
    Int("in the transition: progress 0, another reason: SpringBoard's", MSBDDockTurnIsTransitionAway(1, 0.0, 0, 0), 0);
    Int("in the transition: a Dock brought in (progress 1), the transaction's reason: SpringBoard's", MSBDDockTurnIsTransitionAway(1, 1.0, 1, 0), 0);
    Int("in the transition: half way (progress 0.5): SpringBoard's", MSBDDockTurnIsTransitionAway(1, 0.5, 1, 0), 0);
    Int("outside such a transition: SpringBoard's", MSBDDockTurnIsTransitionAway(0, 0.0, 1, 0), 0);
    // 264c B2: a full-screen window in the new layout keeps SpringBoard's Dock-away (the Dock leaves with the zoom; the in-app rule keeps it away)
    Int("B2: layouts 1 -> 1, screen 1, the new layout holds a full-screen window: SpringBoard decides", MSBDDockTurnLeavesDock(1, 1, 1, 1, 1), 0);
    Int("B2: landscape 3 -> 3, screen 3, to a full-screen window (the green light): SpringBoard decides", MSBDDockTurnLeavesDock(1, 3, 3, 3, 1), 0);
    Int("B2: no engine and full screen: SpringBoard decides", MSBDDockTurnLeavesDock(0, 1, 1, 1, 1), 0);
    // 264c B1: an assertion handed a completion is SpringBoard's (nothing may wait on a Dock controller that is not there)
    Int("B1: progress 0, the transaction's reason, WITH a completion: SpringBoard's own", MSBDDockTurnIsTransitionAway(1, 0.0, 1, 1), 0);
    Int("B1: progress 0, the transaction's reason, no completion (16.6's call): without the Dock", MSBDDockTurnIsTransitionAway(1, 0.0, 1, 0), 1);
    int bad = 0;
    for (int e = 0; e < 2; e++) for (long f = -1; f <= 5; f++) for (long t = -1; t <= 5; t++) for (long a = -1; a <= 5; a++) for (int fs = 0; fs < 2; fs++)
        if (MSBDDockTurnLeavesDock(e, f, t, a, fs) && !(e && !fs && f == t && t == a && f >= 1 && f <= 4)) bad++;
    for (int in = 0; in < 2; in++) for (int r = 0; r < 2; r++) for (int c = 0; c < 2; c++) for (int p = 0; p < 3; p++)
        if (MSBDDockTurnIsTransitionAway(in, p * 0.5, r, c) && !(in && r && !c && p == 0)) bad++;
    Int("every combination: the Dock is left only with the SM engine, no full screen after, one orientation throughout; only a completion-less Dock-away of the transaction's own", bad, 0);
    printf("%s  test-dockturn: %d checks, %d failed\n", fails ? "FAIL" : "PASS", checks, fails);
    return fails ? 1 : 0;
}
