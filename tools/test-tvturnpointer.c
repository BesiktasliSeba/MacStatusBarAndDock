// test-tvturnpointer.c: common/TVTurnPointer.h against a small model of iPadOS's pointer: it lays the motion on the panel as the panel stands in the
// ground, says the place in the turned desktop's own points, takes a put a few events late and says that place once more without a motion.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include "TVTurnPointer.h"
static int bad;
#define ROW(ok, ...) do { int ok_ = (ok); printf("%s  ", ok_ ? "PASS" : "FAIL"); printf(__VA_ARGS__); printf("\n"); bad += !ok_; } while (0)

typedef struct { int on; double x, y; } Place;   // (the display: its panel's points; the iPad: as held)
typedef struct { MSBDTurn s; Place real; MSBDCrossPoint hand; MSBDCrossPoint q[16]; int late[16]; int n, delay, echo, lose, dead; double t, worst, app; int crossings, puts, fails, jumps; double lo[2], hi[2]; } Sim;   // (lo, hi: how far iPadOS's pointer goes on the display, upright; dead: way 1's program does not turn any more)
static double W(const Sim *m) { double w, h; MSBDTVTurned(m->s.plan.turn, m->s.plan.cross.tvW, m->s.plan.cross.tvH, &w, &h); return w; }
static double H(const Sim *m) { double w, h; MSBDTVTurned(m->s.plan.turn, m->s.plan.cross.tvW, m->s.plan.cross.tvH, &w, &h); return h; }
static void put(Sim *m, MSBDCrossPoint p) {
    if (p.on == MSBDCrossTV) { p.x = MSBDCrossClamp(p.x, m->lo[0], m->hi[0]); p.y = MSBDCrossClamp(p.y, m->lo[1], m->hi[1]); }
    m->real.on = p.on; m->real.x = p.x; m->real.y = p.y;
    if (p.on == MSBDCrossTV) { MSBDTVPt u = { p.x, p.y }, q = MSBDTVToPanel(m->s.plan.turn, W(m), H(m), 1, u); m->real.x = q.x; m->real.y = q.y; }
}
static MSBDCrossPoint said(const Sim *m) {
    MSBDCrossPoint p = { m->real.on, m->real.x, m->real.y };
    if (p.on == MSBDCrossTV) { MSBDTVPt q = { p.x, p.y }, u = MSBDTVFromPanel(m->s.plan.turn, W(m), H(m), 1, q); p.x = u.x; p.y = u.y; }
    return p;
}
static void tell(Sim *m, double dx, double dy) {
    MSBDCrossPoint p = said(m); int did = MSBDTurnEvent(&m->s, p.on, p.x, p.y, dx, dy, m->t);
    MSBDCrossPoint seen = did & MSBDTurnPlace ? m->s.at : p;
    if (seen.on == MSBDCrossTV && (seen.x > m->hi[0] + 0.6 || seen.y > m->hi[1] + 0.6 || seen.x < m->lo[0] - 0.6 || seen.y < m->lo[1] - 0.6)) m->jumps++;   // (the arrow drawn where iPadOS's pointer cannot be)
    if (dx != 0 || dy != 0) m->app = hypot(p.x - m->hand.x, p.y - m->hand.y);
    if (!(did & (MSBDTurnCrossed | MSBDTurnFailed)) && !m->s.going && seen.on == m->hand.on) m->worst = fmax(m->worst, hypot(seen.x - m->hand.x, seen.y - m->hand.y));
    m->crossings += (did & MSBDTurnCrossed) != 0; m->fails += (did & MSBDTurnFailed) != 0;
    if (did & MSBDTurnPut) { m->puts++; if (m->lose > 0) { m->lose--; return; } if (m->n < 16) { m->q[m->n] = m->s.at; m->late[m->n++] = m->delay; } }
}
static void arrive(Sim *m) {
    int k = 0; for (int i = 0; i < m->n; i++) { if (m->late[i]-- <= 0) { put(m, m->q[i]); if (m->echo) tell(m, 0, 0); } else { m->q[k] = m->q[i]; m->late[k++] = m->late[i]; } }
    m->n = k;
}
static void move(Sim *m, double dx, double dy) {   // (one event of the hand)
    m->t += 0.008; arrive(m);
    m->hand = MSBDCrossStep(&m->s.plan.cross, m->hand, dx, dy, 0);
    MSBDTVPt d = { dx, dy };
    if (m->real.on == MSBDCrossTV) {
        MSBDTVPt q = m->s.plan.way && !m->dead && MSBDTurnHandNow(&m->s) ? MSBDTVMotionToPanel(m->s.plan.turn, d) : d;
        m->real.x = MSBDCrossClamp(m->real.x + q.x, 0, W(m) - 0.01); m->real.y = MSBDCrossClamp(m->real.y + q.y, 0, H(m) - 0.01); put(m, said(m));
    } else { m->real.x = MSBDCrossClamp(m->real.x + dx, 0, m->s.plan.cross.padW - 0.01); m->real.y = MSBDCrossClamp(m->real.y + dy, 0, m->s.plan.cross.padH - 0.01); }
    tell(m, dx, dy);
}
static void rest(Sim *m) { for (int i = 0; i < 4; i++) { m->t += 0.008; arrive(m); } }
static Sim start(int turn, int way, int side, int on, double x, double y) {
    Sim m; memset(&m, 0, sizeof m);
    MSBDTurnPlan p = { 1, turn, way, 0, { 1194, 834, MSBDTVUpright(turn) ? 1080 : 1920, MSBDTVUpright(turn) ? 1920 : 1080, side, 0.5, 0, 0, 1, -100 } };
    MSBDTurnSetPlan(&m.s, p); m.echo = 1; m.hi[0] = p.cross.tvW; m.hi[1] = p.cross.tvH;
    MSBDCrossPoint at = { on, x, y }; m.hand = at; put(&m, at); tell(&m, 0, 0);
    return m;
}
static double off(const Sim *m) { MSBDCrossPoint p = said(m); return p.on != m->hand.on ? 9999 : hypot(p.x - m->hand.x, p.y - m->hand.y); }

int main(void) {
    static const double D[4][2] = { { 1, 0 }, { 0, 1 }, { -1, 0 }, { 0, -1 } }; static const char *N[4] = { "right", "down", "left", "up" };
    for (int way = 0; way < 2; way++) for (int turn = 1; turn < 4; turn++) {
        int ok = 1; char w[128] = "";
        for (int d = 0; d < 4; d++) { Sim m = start(turn, way, MSBDCrossAbove, MSBDCrossTV, 500, 600); for (int i = 0; i < 40; i++) move(&m, 7 * D[d][0], 7 * D[d][1]); rest(&m);
            MSBDCrossPoint p = said(&m); if (hypot(p.x - 500 - 280 * D[d][0], p.y - 600 - 280 * D[d][1]) > 0.6) { ok = 0; snprintf(w, sizeof w, ", %s went to %.0f, %.0f", N[d], p.x, p.y); } }
        ROW(ok, "way %d, %d degrees: right, down, left and up go where the hand goes%s", way, turn * 90, w);
    }
    for (int way = 0; way < 2; way++) for (int turn = 1; turn < 4; turn++) for (int late = 0; late < 3; late++) {   // (a long hand-drawn way with every put 0, 1 or 2 events late)
        Sim m = start(turn, way, MSBDCrossLeft, MSBDCrossTV, 500, 600); m.delay = late; srand(7); double vx = 0, vy = 0;
        for (int i = 0; i < 3000; i++) { vx = vx * 0.9 + (rand() % 9 - 4); vy = vy * 0.9 + (rand() % 9 - 4); double x = m.hand.x + vx, y = m.hand.y + vy;
            if (x < 20 || x > m.s.plan.cross.tvW - 20) vx = -vx; if (y < 20 || y > m.s.plan.cross.tvH - 20) vy = -vy; move(&m, round(vx), round(vy)); }
        rest(&m); ROW(m.worst < 1.1 && off(&m) < 1.1, "way %d, %d degrees, puts %d events late: the arrow is never more than %.2f points from the hand over 3000 events", way, turn * 90, late, m.worst);
    }
    { Sim a = start(1, 0, MSBDCrossAbove, MSBDCrossTV, 500, 600), b = start(1, 1, MSBDCrossAbove, MSBDCrossTV, 500, 600); for (int i = 0; i < 20; i++) { move(&a, 10, 0); move(&b, 10, 0); }
      ROW(a.app > 5 && b.app < 0.6, "what the app under a drag is told at the event itself: way 0 is %.1f points off for a motion of 10, way 1 is %.1f", a.app, b.app); }
    for (int way = 0; way < 2; way++) for (int turn = 1; turn < 4; turn++) {   // (the three edges without a neighbour, and along them)
        int ok = 1;
        for (int d = 0; d < 3; d++) { Sim m = start(turn, way, MSBDCrossAbove, MSBDCrossTV, 500, 600); static const int E[3] = { 0, 2, 3 }; double ex = D[E[d]][0], ey = D[E[d]][1];
            for (int i = 0; i < 400; i++) move(&m, 9 * ex, 9 * ey); double x = m.hand.x, y = m.hand.y; rest(&m); ok &= off(&m) < 1.1 && m.crossings == 0;
            for (int i = 0; i < 20; i++) move(&m, 5 * fabs(ey) + 3 * ex, 5 * fabs(ex) + 3 * ey); rest(&m);
            MSBDCrossPoint p = said(&m); ok &= fabs(p.x - x - 100 * fabs(ey)) < 1.1 && fabs(p.y - y - 100 * fabs(ex)) < 1.1 && m.crossings == 0; }
        ROW(ok, "way %d, %d degrees: stops at the picture's own edges and slides along them", way, turn * 90);
    }
    for (int way = 0; way < 2; way++) for (int side = 0; side < 4; side++) {   // (over the shared edge and back, on all four sides)
        int ok = 1; double e = 0;
        for (int turn = 1; turn < 4; turn++) for (int late = 0; late < 3; late++) {
            Sim m = start(turn, way, side, MSBDCrossPad, 600, 400); m.delay = late; static const int G[4] = { 3, 2, 1, 0 }; double gx = D[G[side]][0], gy = D[G[side]][1]; int n = 0;
            while (m.hand.on == MSBDCrossPad && n < 400) { move(&m, 6 * gx, 6 * gy); n++; }
            for (int i = 0; i < 10; i++) move(&m, 6 * gx, 6 * gy); rest(&m); ok &= m.crossings == 1 && said(&m).on == MSBDCrossTV; e = fmax(e, off(&m));
            for (int i = 0; i < 40; i++) move(&m, -6 * gx, -6 * gy); rest(&m); ok &= m.crossings == 2 && said(&m).on == MSBDCrossPad; e = fmax(e, off(&m)); }
        ROW(ok && e < 12.6, "way %d, the display %s: over the edge and back at the place the arrangement says, %.1f points off at most", way, MSBDCrossSideTitle(side), e);
    }
    { Sim m = start(1, 0, MSBDCrossAbove, MSBDCrossPad, 600, 3); m.lose = 2; for (int i = 0; i < 6; i++) move(&m, 0, -3); rest(&m); ROW(said(&m).on == MSBDCrossTV && m.fails == 0, "a put that is lost at the crossing is said again with the next motion"); }
    { Sim m = start(1, 0, MSBDCrossAbove, MSBDCrossPad, 600, 3); m.lose = 1000; for (int i = 0; i < 20; i++) move(&m, 0, -3); m.t += 1; move(&m, 4, 3); move(&m, 4, 3); ROW(m.fails >= 1 && m.s.at.on == MSBDCrossPad && !m.s.going, "a crossing iPadOS never makes: the pointer goes on where it is"); }
    { Sim m = start(1, 0, MSBDCrossAbove, MSBDCrossTV, 500, 600); move(&m, 5, 0); rest(&m); int puts = m.puts; MSBDCrossPoint g = { MSBDCrossTV, 560, 640 };
      put(&m, g); tell(&m, 0, 0); int held = m.puts == puts; MSBDCrossPoint k = { MSBDCrossTV, 580, 650 }; put(&m, k); tell(&m, 0, 0); m.hand = k; move(&m, 10, 0); rest(&m);
      ROW(held && m.puts == puts + 1 && off(&m) < 0.6, "a glide's steps are iPadOS's own: no put against them, and the hand goes on from there"); }
    { Sim m = start(1, 0, MSBDCrossAbove, MSBDCrossTV, 500, 600); m.delay = 2; for (int i = 0; i < 6; i++) move(&m, 20, 0); tell(&m, 0, 0); ROW(fabs(m.s.at.x - 620) < 0.1, "the button pressed in the middle of a fast motion: the arrow stays where the hand is (%.0f)", m.s.at.x); }
    { Sim m = start(2, 1, MSBDCrossAbove, MSBDCrossTV, 500, 600); int a = MSBDTurnHandNow(&m.s); m.s.plan.way = 0; int b = MSBDTurnHandNow(&m.s); m.s.plan.way = 1; m.s.at.on = MSBDCrossPad; ROW(a == 2 && b == 0 && MSBDTurnHandNow(&m.s) == 0, "the hand's motion is turned only on the turned display, and only on way 1"); }
    { int ok = 1; for (int side = 0; side < 4; side++) for (int turn = 1; turn < 4; turn++) for (int pt = 0; pt < 4; pt++) for (int o = -1500; o <= 1500; o += 750) {
          MSBDTurnPlan p = { 1, turn, turn & 1, pt, { 1194, 834, 1440, 2560, side, 0, 18, 0, 1, o } }, q = MSBDTurnPlanOf(MSBDTurnPlanWord(&p), MSBDTurnPadWord(&p));
          ok &= q.on && q.turn == turn && q.way == (turn & 1) && q.padTurn == pt && q.cross.side == side && q.cross.offset == o && q.cross.placed && q.cross.tvW == 1440 && q.cross.tvH == 2560 && q.cross.padW == 1194 && q.cross.padH == 834 && q.cross.padCorner == 18; }
      MSBDTurnPlan none = { 0 }, st = { 1, 0, 0, 0, { 1194, 834, 1920, 1080, 0, 0, 0, 0, 1, 0 } }; ok &= MSBDTurnPlanWord(&none) == 0 && MSBDTurnPlanWord(&st) == 0 && !MSBDTurnPlanOf(0, 0).on && !MSBDTurnPlanOf(MSBDTurnPlanWord(&(MSBDTurnPlan){ 1, 1, 0, 0, { 1194, 834, 1080, 1920, 0, 0, 0, 0, 1, 0 } }), 0).on;
      ROW(ok, "the plan comes over whole, offsets to the left too; Standard says nothing"); }
    { int ok = 1; for (int pt = 0; pt < 4; pt++) { MSBDTurnPlan p = { 1, 1, 0, pt, { pt & 1 ? 1194 : 834, pt & 1 ? 834 : 1194, 1080, 1920, 0, 0, 0, 0, 1, 0 } }; MSBDTVPt u = { 100, 250 }, h = MSBDTurnHeld(&p, u.x, u.y), b = MSBDTurnUpright(&p, h.x, h.y);
          static const double X[4][2] = { { 100, 250 }, { 250, 734 }, { 734, 944 }, { 944, 100 } }; ok &= fabs(h.x - X[pt][0]) < 0.01 && fabs(h.y - X[pt][1]) < 0.01 && fabs(b.x - 100) < 0.01 && fabs(b.y - 250) < 0.01; }
      ROW(ok, "the iPad held all four ways: a place there and back"); }
    for (int way = 0; way < 2; way++) for (int cut = 0; cut < 2; cut++) {   // (a TV iPadOS draws smaller: its pointer stops before the panel's edges, on all sides or at the far ends only)
        int ok = 1, jumps = 0; char w[96] = "";
        for (int turn = 1; turn < 4; turn++) for (int side = 0; side < 4; side++) for (int d = 0; d < 4; d++) {
            static const int G[4] = { 3, 2, 1, 0 }; Sim m = start(turn, way, side, MSBDCrossTV, 500, 600); const MSBDCrossPlan *p = &m.s.plan.cross;
            m.lo[0] = cut ? 0 : 0.05 * p->tvW; m.lo[1] = cut ? 0 : 0.05 * p->tvH; m.hi[0] = p->tvW * (cut ? 0.9 : 0.95); m.hi[1] = p->tvH * (cut ? 0.9 : 0.95);
            int back = (G[side] + 2) % 4; double dx = 9 * D[d][0], dy = 9 * D[d][1];
            for (int i = 0; i < 260 && m.crossings == 0; i++) { move(&m, dx, dy); if (said(&m).on == MSBDCrossTV) m.hand = said(&m); } rest(&m);
            int want = d == back; if ((m.crossings == 1) != want || (want && said(&m).on != MSBDCrossPad)) { ok = 0; snprintf(w, sizeof w, " (%d degrees, display %s, %s: %d crossings)", turn * 90, MSBDCrossSideTitle(side), N[d], m.crossings); }
            jumps = m.jumps > jumps ? m.jumps : jumps; if (!want) { int j = m.jumps; for (int i = 0; i < 50; i++) move(&m, dx, dy); ok &= m.jumps == j; } }
        ROW(ok && jumps <= (way ? 3 : 8), "way %d, a TV that ends %s: its real edge is learned after %d events, the arrow stays there, and the way over stays open%s", way, cut ? "earlier at the far sides" : "earlier all round", jumps, w);
    }
    { Sim m = start(1, 1, MSBDCrossAbove, MSBDCrossTV, 500, 600); m.s.hi[0] = 900; for (int i = 0; i < 60; i++) move(&m, 9, 0); rest(&m); ROW(off(&m) < 0.6 && m.s.hi[0] == 1080, "an edge learned wrongly is forgotten when the pointer goes past it"); }
    { int ok = 1; double e = 0; for (int turn = 1; turn < 4; turn++) { Sim m = start(turn, 1, MSBDCrossAbove, MSBDCrossTV, 500, 600); for (int i = 0; i < 10; i++) move(&m, 6, 2);
          m.dead = 1; move(&m, 6, 2); move(&m, 6, 2); m.hand = said(&m); MSBDTurnSetWay(&m.s, 0); m.worst = 0;   // (two events until it is known)
          for (int i = 0; i < 40; i++) move(&m, 6, 2); rest(&m); ok &= off(&m) < 0.6 && m.worst < 1.1; e = fmax(e, m.worst); m.dead = 0; MSBDTurnSetWay(&m.s, 1); for (int i = 0; i < 40; i++) move(&m, -6, 1); rest(&m); ok &= off(&m) < 0.6; }
      ROW(ok, "way 1's program killed in the middle of a drag, and back: the pointer goes on with the hand from where it is (%.1f points off at most)", e); }
    { MSBDTurnSure h = { 0 }; int first = MSBDTurnSureNow(&h, 0, 0), a = MSBDTurnSureNow(&h, 1, 0), here = h.here; for (int i = 0; i < 29; i++) MSBDTurnSureNow(&h, 0, 0); int still = h.here; int gone = MSBDTurnSureNow(&h, 0, 0) && !h.here, again = MSBDTurnSureNow(&h, 1, 0) && h.here;
      MSBDTurnSureNow(&h, 1, MSBDTurnFailed); MSBDTurnSureNow(&h, 1, MSBDTurnFailed); int two = h.here; int three = MSBDTurnSureNow(&h, 1, MSBDTurnFailed) && !h.here, stays = !MSBDTurnSureNow(&h, 1, 0) && !h.here, landed = MSBDTurnSureNow(&h, 1, MSBDTurnLanded) && h.here;
      ROW(!first && a && here && still && gone && again && two && three && stays && landed, "iPadOS is told of the display out of reach only while our part has the pointer in hand: not before its first event, not when it knows no display, not after three crossings never made"); }
    { MSBDTurnOwn o = { 0 }; MSBDTVPt q = { 3, -3 }; MSBDTurnOwnSent(&o, 5, q); MSBDTurnOwnSent(&o, 6, q); int a = MSBDTurnOwnIs(&o, 5), b = 1, c = MSBDTurnOwnIs(&o, 6); for (int i = 0; i < 40; i++) b &= MSBDTurnOwnIs(&o, 5);
      for (int i = 0; i < 40; i++) MSBDTurnOwnSent(&o, 100 + (uint64_t)i, q); ROW(a && b && c && !MSBDTurnOwnIs(&o, 100) && MSBDTurnOwnIs(&o, 139) && !MSBDTurnOwnIs(&o, 0), "way 1's own events are known by their time, changed on the way or not, however often another program gives them back"); }
    { MSBDTurnOwn o = { 0 }; int turn, all = 1, hand = 0; for (turn = 1; turn < 4; turn++) { MSBDTVPt d = { 7, 2 }; int n = 0; memset(&o, 0, sizeof o); for (uint64_t t = 1; n < 100 && !MSBDTurnOwnRound(&o, d); n++) { d = MSBDTVMotionBeside(turn, d); MSBDTurnOwnSent(&o, t++, d); } all &= n == MSBD_TURN_ROUND; }
      memset(&o, 0, sizeof o); for (int i = 0; i < 20000; i++) { MSBDTVPt d = { rand() % 5 - 2, rand() % 5 - 2 }; hand |= MSBDTurnOwnRound(&o, d); MSBDTurnOwnSent(&o, 1 + (uint64_t)i, MSBDTVMotionBeside(1, d)); }   // (a slow hand: many small motions are alike)
      ROW(all && !hand, "what comes back with another time, as if the hand had moved so, ends it after %d rounds; 20000 small motions of a hand do not", MSBD_TURN_ROUND); }
    ROW(MSBDTurnUseIsMouse(1, 2) && MSBDTurnUseIsMouse(1, 1) && !MSBDTurnUseIsMouse(1, 6) && !MSBDTurnUseIsMouse(13, 2) && !MSBDTurnUseIsMouse(-1, 2), "a mouse is what is a mouse or a pointer first: no keyboard, no touch");
    { MSBDTurnOwn o = { 0 }; int ends = 0, n = 0; uint64_t t = 1; for (int i = 0; i < 5000; i++) { MSBDTVPt q = { 1, 1 }; MSBDTurnOwnSent(&o, t, q); if (!MSBDTurnOwnIs(&o, t)) ends = 1; t++; } ends |= MSBDTurnOwnGone(&o);
      for (; n < 5000 && !MSBDTurnOwnGone(&o); n++) { MSBDTVPt q = { 1, 1 }; MSBDTurnOwnSent(&o, t++, q); }   // (they come back with another time and changed: each looks like a new one)
      ROW(!ends && n > 60 && n < 70, "an event that would go round without end is stopped after %d", n); }
    { MSBDTurnJob j = { 0 }; int a = 0, b = 0; for (int i = 0; i < 10; i++) a += MSBDTurnJobMay(&j, 100 + i) != 0; for (int i = 0; i < 10; i++) b += MSBDTurnJobMay(&j, 170 + i) != 0; MSBDTurnJobNoMore(&j, 300); int c = MSBDTurnJobMay(&j, 301);
      ROW(a == 4 && b == 4 && !c, "the program is started again %d times a minute at most, not at all once it said that it cannot do it", a); }
    // both parts of a motion in the same picture: a mouse of 125, 500 or 1000 motions a second, displays of 24 to 120 pictures; iPadOS starts them up to 0.06 ms
    // early or late, the mouse's own motion is there 0.06 ms after the program let it go, the other part 0.2 ms; pointeruid hears of a picture 9 ms later
    { int apart = 0, before = 0, n = 0, waits = 0; double most = 0; char w[80] = "";
      for (int with = 0; with < 2; with++) for (int f = 0; f < 5; f++) for (int h = 0; h < 3; h++) { static const double F[5] = { 16.683e6, 20e6, 8.333e6, 41.708e6, 16.667e6 }, H[3] = { 8e6, 2e6, 1e6 };
          MSBDTurnBeat b = { 0 }; uint64_t word = 0, said[4] = { 0 }; double due[4] = { 0 }, t = 5e12 + f * 1e9, first = t + 1e6, fire = first, start = t, idle = 0; int k = 0, any = 0, here = 0; unsigned r = 7;
          double late = 0; for (int i = 0; i < 12000; i++) {
              r = r * 1103515245u + 12345u; t += H[h] * (0.9 + 0.2 * ((r >> 16) & 1023) / 1023); double at = t > idle ? t : idle;
              for (int q = 0; q < 4; q++) if (due[q] > 0 && due[q] <= at) { word = said[q]; due[q] = 0; }
              double wait = with ? (double)MSBDTurnWait(word, (uint64_t)at) : 0, a1 = at + wait + 6e4, a2 = at + wait + 2e5; idle = a2;
              while (fire + late < a1) { if (any) { uint64_t s = MSBDTurnBeatAt(&b, (uint64_t)(fire + late)); if (s) { said[here] = s; due[here] = fire + late + 9e6; here = (here + 1) & 3; } } any = 0; fire = first + ++k * F[f]; r = r * 1103515245u + 12345u; late = 6e4 * (((r >> 16) & 1023) / 511.5 - 1); }
              any = 1; if (t - start < 2e8) continue;   // (the first pictures: learning)
              if (!with) { before += fire + late < a2; continue; }
              n++; waits += wait > 0; if (wait > most) most = wait; if (fire + late < a2) { apart++; if (!w[0]) snprintf(w, sizeof w, " (first: %.1f ms a picture, %.0f motions)", F[f] / 1e6, 1e9 / H[h]); } } }
      ROW(apart == 0 && before > 0 && most <= 5.51e5 && waits < n / 10, "both parts of a motion in the same picture: %d of %d apart%s (%d without the waiting); %d wait, %.2f ms at most", apart, n, w, before, waits, most / 1e6); }
    { MSBDTurnBeat b = { 0 }; uint64_t t = (1ull << 38) - 40000000, p = 16683000; int words = 0; for (int i = 0; i < 10; i++) words += MSBDTurnBeatAt(&b, t += p) != 0; double e = b.every;
      int click = MSBDTurnBeatAt(&b, t + 5000000) != 0 || MSBDTurnBeatAt(&b, t + p) != 0; t += p; uint64_t w = MSBDTurnBeatAt(&b, t += p); int slow = 1; for (int i = 0; i < 6; i++) slow &= MSBDTurnBeatAt(&b, t += 2 * p) != 0;
      int pause = MSBDTurnBeatAt(&b, t += 900000000) == 0; uint64_t x = MSBDTurnBeatAt(&b, t += p); MSBDTurnBeat s = { 0 }; uint64_t u = 1000000000; for (int i = 0; i < 4; i++) MSBDTurnBeatAt(&s, u += 2 * p); for (int i = 0; i < 3; i++) MSBDTurnBeatAt(&s, u += p);
      ROW(words == 7 && !click && w && slow && pause && x && fabs(e - p) < 2000 && fabs(b.every - p) < 2000 && fabs(s.every - p) < 2000, "when pictures start: known after three, a click or a pause in between changes nothing, every second one or a faster beat is understood"); 
      uint64_t k = MSBDTurnBeatAt(&b, t += p); ROW(MSBDTurnWait(k, t + p - 100000) == 100000 + MSBD_TURN_AFTER && MSBDTurnWait(k, t + p / 2) == 0 && MSBDTurnWait(k, t + 2 * p + 50000) >= 90000 && MSBDTurnWait(k, t + 7 * p - 100000) == 0 && MSBDTurnWait(0, t) == 0,
          "a motion waits only right before and at the start of a picture, and not on old news"); }
    // (678: the iPad is turned while the pointer is on the display -- as MPTurn.h's MPTurnPlanRead does it: the plan with way 0, then the way)
    for (int way = 0; way < 2; way++) for (int turn = 1; turn < 4; turn++) {
        Sim m = start(turn, way, MSBDCrossAbove, MSBDCrossTV, 500, 600); for (int i = 0; i < 5; i++) move(&m, 7, 0); rest(&m); m.s.hi[0] -= 12;
        MSBDTurnPlan p = m.s.plan; p.way = 0; p.padTurn = 1; p.cross.padW = 834; p.cross.padH = 1194; p.cross.side = MSBDCrossLeft; double hi = m.s.hi[0]; MSBDTurnSetPlan(&m.s, p); int between = m.s.known; MSBDTurnSetWay(&m.s, way);
        int hand = MSBDTurnHandNow(&m.s); for (int i = 0; i < 20; i++) move(&m, 0, 7); rest(&m); MSBDCrossPoint q = said(&m);
        ROW(between && hand == (way ? turn : 0) && m.s.hi[0] == hi && m.s.plan.padTurn == 1 && q.on == MSBDCrossTV && hypot(q.x - 535, q.y - 740) < 0.6, "way %d, %d degrees: the iPad is turned meanwhile: the next motion goes where the hand goes (%.0f, %.0f), the display's edge stays known", way, turn * 90, q.x, q.y);
    }
    { Sim m = start(1, 1, MSBDCrossAbove, MSBDCrossTV, 500, 600); MSBDTurnPlan p = m.s.plan; p.way = 0; p.turn = 2; p.cross.tvW = 1920; p.cross.tvH = 1080; MSBDTurnSetPlan(&m.s, p); int a = m.s.known;
      Sim n = start(1, 1, MSBDCrossAbove, MSBDCrossPad, 500, 600); p = n.s.plan; p.way = 0; p.padTurn = 1; MSBDTurnSetPlan(&n.s, p); ROW(!a && !n.s.known, "the display itself is turned, or the pointer is on the iPad: the next event says where it is, as before"); }
    printf("%d row(s) failed\n", bad);
    return bad;
}
