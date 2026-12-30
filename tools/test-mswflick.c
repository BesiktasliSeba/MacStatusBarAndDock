// test-mswflick.c: Swipe Up to Quit's rule (statusbar/MSWFlick.h): which finger gestures on a thumbnail quit the app, which stay the drag, and
// when the trackpad's two-finger swipe quits; and where a window dragged onto the strip lands (a desktop's tile and its name: MSBDMSWDropOnDesk).
#include <stdio.h>
#include "../statusbar/MSWFlick.h"
#ifdef kMSBDMSWScrollBackWay
#define QUITS(dx, dy, top, vy, h) MSBDMSWScrollQuits(dx, dy, top, vy, h)
#else   // (the rule before it knew the highest place)
#define QUITS(dx, dy, top, vy, h) MSBDMSWScrollQuits(dx, dy, vy, h)
#endif
static int fails = 0, n = 0;
static void check(const char *what, int got, int want) { n++; if (got != want) { fails++; printf("FAIL  %s: got %d, want %d\n", what, got, want); } else printf("PASS  %s\n", what); }
static MSBDMSWFlick F(double held, double dur, double vx, double vy, double dx, double dy, int desk, int ptr) {
    MSBDMSWFlick f = { held, dur, vx, vy, dx, dy, desk, ptr }; return f;
}
int main(void) {
    check("a quick flick straight up quits", MSBDMSWFlickQuits(F(0.05, 0.22, 40, -1800, 10, -220, 0, 0)), 1);
    check("a flick a little to the side quits", MSBDMSWFlickQuits(F(0.08, 0.30, 900, -1500, 120, -200, 0, 0)), 1);
    check("a hold first, then the same flick: the drag", MSBDMSWFlickQuits(F(0.40, 0.70, 0, -1800, 0, -220, 0, 0)), 0);
    check("held just past the limit: the drag", MSBDMSWFlickQuits(F(0.26, 0.50, 0, -1800, 0, -220, 0, 0)), 0);
    check("a fast flick ending on a desktop: the move", MSBDMSWFlickQuits(F(0.05, 0.25, 0, -2400, 0, -500, 1, 0)), 0);
    check("a slow drag up let go in empty space: back to its place", MSBDMSWFlickQuits(F(0.10, 0.90, 0, -300, 0, -260, 0, 0)), 0);
    check("fast but too long a gesture: the drag", MSBDMSWFlickQuits(F(0.05, 0.80, 0, -1500, 0, -400, 0, 0)), 0);
    check("fast up but hardly moved: nothing", MSBDMSWFlickQuits(F(0.05, 0.15, 0, -1200, 0, -30, 0, 0)), 0);
    check("a flick mostly sideways: the drag", MSBDMSWFlickQuits(F(0.05, 0.25, 1600, -1000, 250, -120, 0, 0)), 0);
    check("a flick down: the drag", MSBDMSWFlickQuits(F(0.05, 0.25, 0, 1800, 0, 220, 0, 0)), 0);
    check("the pointer's click-drag flicked up: never a quit", MSBDMSWFlickQuits(F(0.05, 0.25, 0, -1800, 0, -220, 0, 1)), 0);
    check("no touch-down time (held unknown): the drag", MSBDMSWFlickQuits(F(-1, 0.25, 0, -1800, 0, -220, 0, 0)), 0);
    // 1.8.7.2: a flick is a move only when let go on a desktop's (or "+"'s) drop target; anywhere else up in the strip's band it quits
    check("a fast flick let go on a desktop's name: the move, never a quit",
          MSBDMSWFlickQuits(F(0.05, 0.25, 0, -2400, 0, -500, MSBDMSWDropOnDesk(350, 88, 300, 12, 400, 76), 0)), 0);
    check("a fast flick let go right of the last desktop, off every target (the A12Z's right-hand window): quits",
          MSBDMSWFlickQuits(F(0.04, 0.42, 249, -2074, 0, -356, MSBDMSWDropOnDesk(1010, 40, 300, 12, 400, 76) || MSBDMSWDropOnDesk(1010, 40, 430, 12, 530, 76), 0)), 1);
    // a window dragged onto the strip (row 4c): Desktop 1's tile at x 300-400, y 12-76; Desktop 2's at x 430-530
    check("the names end 3 + 18 pt under the tile", MSBDMSWNamesMaxY(76) == 97, 1);
    check("drop on the tile: that desktop", MSBDMSWDropOnDesk(350, 40, 300, 12, 400, 76), 1);
    check("drop on the desktop's name under its tile: that desktop (was: back to its place)", MSBDMSWDropOnDesk(350, 88, 300, 12, 400, 76), 1);
    check("drop on the name's last line: that desktop", MSBDMSWDropOnDesk(350, 97, 300, 12, 400, 76), 1);
    check("drop below the names: no desktop", MSBDMSWDropOnDesk(350, 99, 300, 12, 400, 76), 0);
    check("drop on the name's left end, within 6 pt of the tile: that desktop", MSBDMSWDropOnDesk(295, 88, 300, 12, 400, 76), 1);
    check("drop on the name's far end, past 6 pt of the tile: no desktop", MSBDMSWDropOnDesk(408, 88, 300, 12, 400, 76), 0);
    check("drop 6 pt right of the tile: that desktop (as before)", MSBDMSWDropOnDesk(406, 40, 300, 12, 400, 76), 1);
    check("drop 6 pt above the tile: that desktop (as before)", MSBDMSWDropOnDesk(350, 6, 300, 12, 400, 76), 1);
    check("drop 7 pt above the tile: no desktop (as before)", MSBDMSWDropOnDesk(350, 5, 300, 12, 400, 76), 0);
    check("drop in the gap between two desktops: no desktop (as before)", MSBDMSWDropOnDesk(415, 40, 300, 12, 400, 76) || MSBDMSWDropOnDesk(415, 40, 430, 12, 530, 76), 0);
    check("drop under the gap, between two names: no desktop", MSBDMSWDropOnDesk(415, 88, 300, 12, 400, 76) || MSBDMSWDropOnDesk(415, 88, 430, 12, 530, 76), 0);
    check("drop on Desktop 2's name: Desktop 2, not Desktop 1", MSBDMSWDropOnDesk(480, 88, 430, 12, 530, 76) && !MSBDMSWDropOnDesk(480, 88, 300, 12, 400, 76), 1);
    check("a small tile (names taller than the reach): its name still counts", MSBDMSWDropOnDesk(20, 50, 10, 12, 40, 30), 1);
    check("trackpad: carried up past 30% of a 300 pt thumbnail quits", QUITS(5, -100, -100, -50, 300), 1);
    check("trackpad: carried up past 30% but on its way back down at the lift springs back", QUITS(0, -100, -140, 400, 300), 0);
    check("trackpad: ... also from far up", QUITS(0, -200, -230, 900, 300), 0);
    check("trackpad: fingers that twitch as they lift, up at its highest place: it quits", QUITS(0, -150, -156, 400, 300), 1);
    check("trackpad: ... settled 15 pt lower: it quits", QUITS(0, -120, -135, 260, 300), 1);
    check("trackpad: come back a long way and let go at rest, still past 30%: it quits", QUITS(0, -100, -260, 0, 300), 1);
    check("trackpad: carried up past 30% and let go at rest quits", QUITS(0, -100, -100, 0, 300), 1);
    check("trackpad: carried up 70 pt of a 300 pt thumbnail springs back", QUITS(0, -70, -70, -100, 300), 0);
    check("trackpad: small thumbnail needs at least 80 pt", QUITS(0, -60, -60, -100, 100), 0);
    check("trackpad: a quick two-finger flick up quits", QUITS(0, -40, -40, -900, 300), 1);
    check("trackpad: a flick that barely moved springs back", QUITS(0, -10, -10, -1200, 300), 0);
    check("trackpad: mostly sideways springs back", QUITS(200, -120, -120, -400, 300), 0);
    check("trackpad: down springs back", QUITS(0, 150, 0, 600, 300), 0);
    printf("test-mswflick: %d pass, %d fail\n", n - fails, fails);
    return fails ? 1 : 0;
}
