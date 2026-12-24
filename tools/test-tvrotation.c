// test-tvrotation.c: common/TVRotation.h. "new" = the rule; "today" = the code as it is, handed a display that stands upright.
#include <string.h>
#include "TVRotation.h"
#include "PointerCross.h"
static int bad, today;
static int near_(double a, double b) { return fabs(a - b) < 1e-6; }
static void row(const char *n, int ok) { printf("%s  %s\n", ok ? "PASS" : "FAIL", n); if (!ok) bad++; }
static void desk(int t, double w, double h, int c, double *dw, double *dh) {
    if (!today) { MSBDTVTurnedDesk(t, w, h, c, dw, dh); return; }
    MSBDTVTurned(t, w, h, &w, &h); *dw = MSBDTVPoints(w, c); *dh = h / MSBDTVScale(w, *dw);
}
static void motion(int t, double w, double h, double *mw, double *mh) {
    if (!today) { MSBDTVTurnedMotion(t, w, h, mw, mh); return; }
    double g; MSBDTVTurned(t, w, h, &w, &h); g = MSBDTVPointerGain(w); *mw = w / g; *mh = h / g;
}
static int title(int i, int t, double w, double h, char *o, int n) {
    if (!today) return MSBDTVTurnedTitle(i, t, w, h, o, n);
    MSBDTVTurned(t, w, h, &w, &h); return MSBDTVSizeTitle(i, w, h, o, n);
}
int main(int argc, char **argv) {
    today = argc > 1 && !strcmp(argv[1], "today");
    double w, h; char s[64];
    int ok = 1;
    desk(1, 3840, 2160, 2560, &w, &h); ok = near_(w, 1440) && near_(h, 2560);
    desk(3, 3840, 2160, 1280, &w, &h); ok = ok && near_(w, 720) && near_(h, 1280);
    row("4K upright: a stored size is the long side (1440 x 2560, 720 x 1280)", ok);
    desk(1, 3840, 2160, 0, &w, &h); row("4K upright, nothing chosen: 1440 x 2560", near_(w, 1440) && near_(h, 2560));
    ok = title(0, 1, 3840, 2160, s, 64) && !strcmp(s, "Larger Text (720 x 1280)"); ok = ok && title(2, 1, 3840, 2160, s, 64) && !strcmp(s, "More Space (1440 x 2560)");
    row("the size's words upright", ok);
    motion(1, 2560, 1440, &w, &h); row("the pointer is as fast upright (2560 x 1440)", near_(w, 720) && near_(h, 1280));
    if (today) return bad;
    desk(1, 1920, 1080, 1920, &w, &h); row("1080p upright keeps its size 1920", near_(w, 1080) && near_(h, 1920));

    ok = 1;
    int c[] = { 0, 1280, 1920, 2560, 999 };
    for (int i = 0; i < 5; i++) for (int t = 0; t < 4; t += 2) { desk(t, 3840, 2160, c[i], &w, &h); ok = ok && near_(w, MSBDTVPoints(3840, c[i])) && near_(h, 2160 / MSBDTVScale(3840, w)); }
    for (int i = 0; i < 3; i++) { char o[64]; ok = ok && title(i, 0, 3840, 2160, s, 64) && MSBDTVSizeTitle(i, 3840, 2160, o, 64) && !strcmp(s, o); }
    row("lying down: sizes and words as today", ok);
    row("1080p does not offer 2560 upright either", !title(2, 1, 1920, 1080, s, 64));
    row("a damaged stored turn is Standard", MSBDTVTurnOf(-1) == 0 && MSBDTVTurnOf(4) == 0 && MSBDTVTurnOf(90) == 0 && MSBDTVTurnOf(3) == 3 && MSBDTVTurnOf(1) == 1);

    // corners: where the desktop's top left and top right lie on the panel
    double want[4][4] = { { 0, 0, 3840, 0 }, { 3840, 0, 3840, 2160 }, { 3840, 2160, 0, 2160 }, { 0, 2160, 0, 0 } };
    ok = 1; int back = 1, mat = 1;
    for (int t = 0; t < 4; t++) {
        desk(t, 3840, 2160, 1920, &w, &h);
        MSBDTVPt a = MSBDTVToPanel(t, 3840, 2160, 2, (MSBDTVPt){ 0, 0 }), b = MSBDTVToPanel(t, 3840, 2160, 2, (MSBDTVPt){ w, 0 });
        ok = ok && near_(a.x, want[t][0]) && near_(a.y, want[t][1]) && near_(b.x, want[t][2]) && near_(b.y, want[t][3]);
        MSBDTVMatrix m = MSBDTVTurnMatrix(t, 2);
        for (int i = 0; i < 50; i++) {
            MSBDTVPt p = { fmod(i * 97.3, w), fmod(i * 61.7, h) }, q = MSBDTVToPanel(t, 3840, 2160, 2, p), r = MSBDTVFromPanel(t, 3840, 2160, 2, q);
            back = back && near_(r.x, p.x) && near_(r.y, p.y) && q.x >= 0 && q.x <= 3840 && q.y >= 0 && q.y <= 2160;
            double x = p.x - w / 2, y = p.y - h / 2;
            mat = mat && near_(m.a * x + m.c * y + 1920, q.x) && near_(m.b * x + m.d * y + 1080, q.y);
        }
    }
    row("4 turns: the desktop's top edge on the panel", ok);
    row("4 turns: there and back is the same point, never off the panel", back);
    row("4 turns: the layer's transform puts every point at the same place", mat);

    // the arrangement: an 11-inch iPad and the upright 4K display on each side; straight over the shared edge and back
    ok = 1; int undone = 1;
    for (int t = 1; t < 4; t += 2) for (int side = 0; side < 4; side++) {
        MSBDCrossPlan p = { .padW = 1194, .padH = 834, .side = side, .along = 0.5, .padCorner = 18 };
        motion(t, 3840, 2160, &p.tvW, &p.tvH);
        double dx = side == MSBDCrossLeft ? -20 : side == MSBDCrossRight ? 20 : 0, dy = side == MSBDCrossAbove ? -20 : side == MSBDCrossBelow ? 20 : 0;
        MSBDCrossPoint at = { MSBDCrossPad, dx < 0 ? 5 : dx > 0 ? 1189 : 597, dy < 0 ? 5 : dy > 0 ? 829 : 417 }, n = MSBDCrossStep(&p, at, dx, dy, false);
        ok = ok && n.on == MSBDCrossTV && near_(p.tvW, 1080) && near_(p.tvH, 1920);
        ok = ok && (side == MSBDCrossAbove ? near_(n.x, 540) && near_(n.y, 1905) : side == MSBDCrossBelow ? near_(n.x, 540) && near_(n.y, 15) : side == MSBDCrossLeft ? near_(n.x, 1065) && near_(n.y, 960) : near_(n.x, 15) && near_(n.y, 960));
        MSBDCrossPoint r = MSBDCrossStep(&p, n, -dx, -dy, false);
        undone = undone && r.on == MSBDCrossPad && near_(r.x, at.x) && near_(r.y, at.y);
    }
    row("upright on each of the four sides: over at the matching place", ok);
    row("... and the same way back", undone);
    // upright above the iPad it is narrower than the iPad: at the iPad's far left the top edge stays shut
    MSBDCrossPlan p = { .padW = 1194, .padH = 834, .side = MSBDCrossAbove, .along = 0.5 }; motion(1, 3840, 2160, &p.tvW, &p.tvH);
    row("above, beside the narrow display: the edge is shut", MSBDCrossStep(&p, (MSBDCrossPoint){ MSBDCrossPad, 20, 5 }, 0, -20, false).on == MSBDCrossPad);
    row("the pointer is inside the display after a turn", ({ MSBDCrossPoint q = MSBDCrossReplan(&p, (MSBDCrossPoint){ MSBDCrossTV, 1900, 300 }); q.on == MSBDCrossTV && q.x <= 1080 && near_(q.y, 300); }));

    // a window's place when its desktop is turned: 1280 x 720 points at 640, 360 on 2560 x 1440 keep their points on 1440 x 2560
    if (1) {
        double x = 0.25, y = 0.25, w = 0.5, h = 0.5; int did = MSBDTVFrameTurned(&x, &y, &w, &h, 2560, 1440, 2560);
        row("a turned desktop: a window keeps its size in points and its middle", did && near_(w * 1440, 1280) && near_(h * 2560, 720) && near_(x + w / 2, 0.5) && near_(y + h / 2, 0.5));
        did = MSBDTVFrameTurned(&x, &y, &w, &h, 1440, 2560, 1440);
        row("... and turned back it is where it was", did && near_(x, 0.25) && near_(y, 0.25) && near_(w, 0.5) && near_(h, 0.5));
        x = 0.5; y = 0.0; w = 0.5; h = 0.9; MSBDTVFrameTurned(&x, &y, &w, &h, 2560, 1440, 2560);
        row("... at an edge all of it stays on the desktop", x >= 0 && y >= 0 && x + w <= 1.000001 && y + h <= 1.000001 && w > 0.8 && h > 0.5 - 0.0001);
        x = y = 0.1; w = h = 0.4;
        row("... another size of the same desktop is not a turn", !MSBDTVFrameTurned(&x, &y, &w, &h, 1920, 2560, 1440) && near_(w, 0.4) && !MSBDTVFrameTurned(&x, &y, &w, &h, 1000, 1000, 1000));
    }
    row("a release build has Rotation for an extended display on iPadOS 16 to 18, and none for iPadOS 15 or a mirrored display", MSBD_TV_ROTATION == 0 && MSBD_TV_TURN == 1);
    // iPadOS 16 to 18: what SpringBoard is told, and the transform of a root layer (about its own middle) that lays it on the panel. Every corner of the
    // upright picture has to land where the panel shows it, on a 4K, a 1080p, an ultrawide panel and one whose picture is inset
    ok = 1; int size = 1, whole = 1; const double P[4][4] = { { 0, 0, 3840, 2160 }, { 0, 0, 1920, 1080 }, { 0, 0, 3440, 1440 }, { 96, 54, 3648, 2052 } };
    for (int i = 0; i < 4; i++) for (int t = 0; t < 4; t++) {
        double x = P[i][0], y = P[i][1], pw = P[i][2], ph = P[i][3]; w = pw; h = ph; MSBDTVSwapped(t, &x, &y, &w, &h);
        size &= t & 1 ? w == ph && h == pw && x == P[i][1] && y == P[i][0] : w == pw && h == ph && x == P[i][0] && y == P[i][1];
        MSBDTVMatrix m = MSBDTVRootMatrix(t, x, y, w, h);
        for (int c4 = 0; c4 < 4; c4++) {
            MSBDTVPt at = { c4 & 1 ? w : 0, c4 & 2 ? h : 0 }, want = MSBDTVToPanel(t, pw, ph, 1, at); double rx = at.x - w / 2, ry = at.y - h / 2;
            double qx = x + w / 2 + m.a * rx + m.c * ry + m.tx, qy = y + h / 2 + m.b * rx + m.d * ry + m.ty;
            ok &= near_(qx, P[i][0] + want.x) && near_(qy, P[i][1] + want.y);
        }
        whole &= near_(fabs(m.a * m.d - m.b * m.c), 1);
    }
    row("an extended display that stands: width and height exchanged, lying down and upside down as they are", size);
    row("... its picture fills the panel in all four turns, inset ones too", ok); row("... and is neither stretched nor made smaller", whole);
    { MSBDTVMatrix m = MSBDTVRootMatrix(1, 0, 0, 2160, 3840), n = MSBDTVRootMatrix(0, 0, 0, 3840, 2160);
      row("... 90 degrees on a 4K TV is the transform seen right on the iPad (0 1 -1 0 840 -840), Standard is none", near_(m.a, 0) && near_(m.b, 1) && near_(m.c, -1) && near_(m.d, 0) && near_(m.tx, 840) && near_(m.ty, -840)
          && near_(n.a, 1) && near_(n.b, 0) && near_(n.d, 1) && near_(n.tx, 0) && near_(n.ty, 0)); }
    ok = MSBDTVRoomLies(1, 1080, 1920, 1920, 1080) && MSBDTVRoomLies(3, 1032, 1872, 1872, 1032);
    row("the room iPadOS makes for windows on an upright display lies: known as its own, exchanged", ok);
    ok = !MSBDTVRoomLies(0, 1920, 1080, 1920, 1080) && !MSBDTVRoomLies(2, 1920, 1080, 1920, 1080) && !MSBDTVRoomLies(1, 1080, 1920, 1080, 1920) && !MSBDTVRoomLies(1, 1080, 1920, 1194, 834) && !MSBDTVRoomLies(3, 1080, 1920, 1920, 1000) && !MSBDTVRoomLies(1, 1920, 1080, 1080, 1920);
    row("... a lying display's, one that stands already and the iPad's are left alone", ok);
    ok = 1;
    for (int t = 0; t < 4; t++) for (int d = 0; d < 4; d++) {   // (the hand's motion on the panel is the way a point of the picture goes there)
        MSBDTVPt a = { 500, 600 }, v = { d == 0 ? 7 : d == 1 ? -7 : 2, d == 2 ? 5 : d == 3 ? -5 : 1 }, b = { a.x + v.x, a.y + v.y }, pa = MSBDTVToPanel(t, 3840, 2160, 1, a), pb = MSBDTVToPanel(t, 3840, 2160, 1, b), q = MSBDTVMotionToPanel(t, v), back = MSBDTVMotionFromPanel(t, q);
        ok &= near_(q.x, pb.x - pa.x) && near_(q.y, pb.y - pa.y) && near_(back.x, v.x) && near_(back.y, v.y);
    }
    row("the hand's motion, turned for the panel in all four turns and directions, and back", ok);
    row("the page: the turn on trial while the question can stand, then the kept one", MSBDTVTurnShown(0, 1, 1, 5) == 1 && MSBDTVTurnShown(2, 1, 0, 5) == 0 && MSBDTVTurnShown(0, 0, 1, 5) == 0 && MSBDTVTurnShown(3, 1, 1, 19) == 3 && MSBDTVTurnShown(3, 1, 1, -60) == 3);
    row("no answer: back after 15 s, not before", MSBDTVTurnNow(0, 1, 0, 14.9, 1) == 1 && MSBDTVTurnNow(0, 1, 0, 15, 1) == 0 && MSBDTVTurnNow(2, 1, 0, 60, 1) == 2);
    row("Keep holds, Go Back goes back at once", MSBDTVTurnNow(0, 1, 1, 60, 1) == 1 && MSBDTVTurnNow(0, 1, -1, 1, 1) == 0);
    row("pulled out while the question stood: as it was", MSBDTVTurnNow(0, 3, 0, 2, 0) == 0);
    int ring = 1; const long up[4] = { 1, 4, 2, 3 };
    for (int o = 0; o < 4; o++) for (int q = 0; q < 4; q++) { long m = MSBDTVMirrorStands(up[o], q); ring &= m == up[(o + q) % 4] && MSBDTVMirrorStands(m, 4 - q) == up[o]; }
    row("a mirrored copy: each turn is a quarter further, and back again", ring && MSBDTVMirrorStands(1, 2) == 2 && MSBDTVMirrorStands(4, 2) == 3);
    row("a mirrored copy: Standard and an unknown way are passed on as they are", MSBDTVMirrorStands(3, 0) == 3 && MSBDTVMirrorStands(0, 1) == 0 && MSBDTVMirrorStands(7, 3) == 7);
    row("a clock that says nothing: as it was", MSBDTVTurnNow(0, 1, 0, NAN, 1) == 0);
    return bad;
}
