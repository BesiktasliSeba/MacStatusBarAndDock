// test-dropcascade.c -- Mac test of common/DropCascade.h (1.9.0, brief 261): the cascading folder menu of a drag resting on a folder -- when it opens,
// where its columns go, which row is lit, when a column opens or the menu closes, where a release drops; the switch's value (261b: on unless switched
// off). Run by test-dropcascade.sh.
#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include "../common/DropCascade.h"
static int fails = 0;
static void Is(const char *what, int ok) { if (ok) printf("PASS  %s\n", what); else { fails++; printf("FAIL  %s\n", what); } }
static MSBDNCRect R(double x, double y, double w, double h) { MSBDNCRect r = {x, y, w, h}; return r; }
static int Inside(MSBDNCRect in, MSBDNCRect out) { return in.x >= out.x - 1e-9 && in.y >= out.y - 1e-9 && in.x + in.w <= out.x + out.w + 1e-9 && in.y + in.h <= out.y + out.h + 1e-9; }
static int Overlap(MSBDNCRect a, MSBDNCRect b) { return a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h; }
static const double W = 220, PAD = 6, RH = 30;
// an 11-inch iPad in landscape (1194 pt): the desktop under the bar and above the Dock; a folder icon in the right-hand column (KT's reference)
static MSBDNCRect area(void) { return R(0, 24, 1194, 734); }
static MSBDNCRect icon(void) { return R(1100, 60, 84, 96); }
static double RowMid(const MSBDNC *s, int k, int r) { return MSBDNCRowTop(&s->col[k], r) + RH / 2; }
static double ColMid(const MSBDNC *s, int k) { return s->col[k].frame.x + s->col[k].frame.w / 2; }
static MSBDNC Opened(int rows) {
    MSBDNC s; MSBDNCArm(&s, icon(), area(), 10.0);
    MSBDNCMove(&s, 1140, 100, 10.0);
    MSBDNCOpenFirst(&s, W, MSBDNCColHeight(PAD, RH, rows), PAD, RH, rows, 0, NULL);
    return s;
}
// The timer as DMNCSchedule / DMNCTimerFired run it while the drag rests still from t0 to t1: set for MSBDNCDue (a due of 0 still waits the
// timer's 1 ms minimum), each firing one MSBDNCTick. Counts the firings (acts[]: what each did); stops where the caller would open a column.
static int Ticks(MSBDNC *s, double t0, double t1, int listReady, int *acts) {
    int n = 0; double t = t0;
    while (n < 1000000) {
        double due = MSBDNCDue(s, t, listReady);
        if (due < 0.0) break;
        t += due < 0.001 ? 0.001 : due;
        if (t > t1) break;
        n++;
        int k = -1, r = -1, a = MSBDNCTick(s, t, listReady, 1.0 / 60.0, &k, &r);
        if (acts) acts[a]++;
        if (a == MSBD_NC_DO_CLOSE) MSBDNCReset(s);
        if (a == MSBD_NC_DO_OPEN_FIRST || a == MSBD_NC_DO_OPEN_CHILD) break;
    }
    return n;
}
static int CmpDesc(const void *a, const void *b) { double x = *(const double *)a, y = *(const double *)b; return x < y ? 1 : x > y ? -1 : 0; }
int main(void) {
    // ---- the switch (261b: on unless switched off) ----
    Is("never set: on (new installs and updates alike)", MSBDNCSwitchFrom(MSBD_NC_PREF_NONE, 0) == 1);
    Is("  ... switched off in Settings (a bool): off", MSBDNCSwitchFrom(MSBD_NC_PREF_BOOL, 0) == 0);
    Is("  ... switched on in Settings: on", MSBDNCSwitchFrom(MSBD_NC_PREF_BOOL, 1) == 1);
    Is("  ... the crash guard's 0 (a number): off", MSBDNCSwitchFrom(MSBD_NC_PREF_NUMBER, 0) == 0);
    Is("  ... a stored 1: on", MSBDNCSwitchFrom(MSBD_NC_PREF_NUMBER, 1) == 1);
    Is("  ... something that is no switch value (a text): the default, on", MSBDNCSwitchFrom(MSBD_NC_PREF_OTHER, 0) == 1);
#if !MSBD_DROP_CASCADE_SHIPPED
    printf("held: the hold switch is off (every site behaves as 1.8.9.13)\n");
    return 0;
#else
    int k = -1, r = -1;
    // ---- opening ----
    {
        MSBDNC s; MSBDNCReset(&s);
        Is("at rest: idle, no tick wanted (nothing runs)", s.state == MSBD_NC_IDLE && MSBDNCDue(&s, 5.0, 1) < 0);
        Is("  ... a release drops by today's rules", MSBDNCTarget(&s, 500, 300, &k, &r) == MSBD_NC_DROP_NOT_OURS);
        MSBDNCArm(&s, icon(), area(), 10.0);
        MSBDNCMove(&s, 1140, 100, 10.0);
        Is("resting on the folder arms it: the next tick 0.6 s later", s.state == MSBD_NC_ARMED && fabs(MSBDNCDue(&s, 10.0, 1) - 0.6) < 1e-9);
        Is("  ... nothing opens at 0.59 s", MSBDNCTick(&s, 10.59, 1, 0, &k, &r) == MSBD_NC_DO_NOTHING);
        Is("  ... the menu opens at 0.6 s", MSBDNCTick(&s, 10.6, 1, 0, &k, &r) == MSBD_NC_DO_OPEN_FIRST);
        Is("  ... not before the listing is there (it opens when it arrives)", MSBDNCTick(&s, 11.0, 0, 0, &k, &r) == MSBD_NC_DO_NOTHING);
        MSBDNCMove(&s, 900, 100, 10.3);
        Is("  ... off the folder before the delay: not opened", MSBDNCTick(&s, 10.7, 1, 0, &k, &r) == MSBD_NC_DO_NOTHING);
        Is("a release on the folder while armed drops into it (today's drop)", MSBDNCTarget(&s, 1140, 100, &k, &r) == MSBD_NC_DROP_ANCHOR);
    }
    // ---- where the columns go ----
    {
        MSBDNC s = Opened(6);
        MSBDNCRect c0 = s.col[0].frame;
        Is("column 0: left of a folder in the right half, 8 pt away", s.dir == -1 && fabs(c0.x + c0.w - (1100 - 8)) < 1e-9);
        Is("  ... top level with the icon", fabs(c0.y - 60) < 1e-9);
        Is("  ... never over the icon (the finger / pointer on it)", !Overlap(c0, icon()));
        Is("  ... inside the desktop area", Inside(c0, area()));
        MSBDNC t; MSBDNCArm(&t, R(10, 60, 84, 96), area(), 0); MSBDNCOpenFirst(&t, W, MSBDNCColHeight(PAD, RH, 6), PAD, RH, 6, 0, NULL);
        Is("column 0: right of a folder in the left half", t.dir == 1 && fabs(t.col[0].frame.x - (94 + 8)) < 1e-9 && !Overlap(t.col[0].frame, R(10, 60, 84, 96)));
        MSBDNC u; MSBDNCArm(&u, R(1100, 650, 84, 96), area(), 0); MSBDNCOpenFirst(&u, W, MSBDNCColHeight(PAD, RH, 12), PAD, RH, 12, 0, NULL);
        Is("a folder low on the screen: the column moves up into the area (bottom at the area's)", fabs(u.col[0].frame.y + u.col[0].frame.h - (24 + 734)) < 1e-9 && Inside(u.col[0].frame, area()));
        MSBDNC v; MSBDNCArm(&v, R(1100, 60, 84, 96), area(), 0); MSBDNCOpenFirst(&v, W, MSBDNCColHeight(PAD, RH, 400), PAD, RH, 400, 0, NULL);
        Is("a column taller than the area: as tall as the area, and it scrolls", fabs(v.col[0].frame.h - 734) < 1e-9 && MSBDNCScrolls(&v.col[0]));
        // a 9.7-inch iPad in portrait: 768 wide; a folder at the right edge, a column wider than the room on its left is not
        MSBDNC p; MSBDNCRect ap = R(0, 24, 768, 940);
        MSBDNCArm(&p, R(680, 60, 84, 96), ap, 0); MSBDNCOpenFirst(&p, W, MSBDNCColHeight(PAD, RH, 4), PAD, RH, 4, 0, NULL);
        Is("portrait (768 pt): column 0 left of the folder, inside", p.dir == -1 && Inside(p.col[0].frame, ap) && !Overlap(p.col[0].frame, R(680, 60, 84, 96)));
        // the Downloads stack in a bottom Dock: the anchor is below the area
        MSBDNC dk; MSBDNCArm(&dk, R(1010, 770, 60, 60), area(), 0); MSBDNCOpenFirst(&dk, W, MSBDNCColHeight(PAD, RH, 5), PAD, RH, 5, 0, NULL);
        Is("the Downloads stack (Dock at the bottom): the column stands above the Dock, beside the stack, not over it", Inside(dk.col[0].frame, area()) && !Overlap(dk.col[0].frame, R(1010, 770, 60, 60)));
    }
    {
        MSBDNC s = Opened(6);
        MSBDNCOpenChild(&s, 0, 3, W, MSBDNCColHeight(PAD, RH, 5), PAD, RH, 5, 0, NULL);
        Is("column 1: on the same side (left), 4 pt from column 0", s.dir == -1 && fabs(s.col[1].frame.x + W - (s.col[0].frame.x - 4)) < 1e-9);
        Is("  ... its first row level with the row it opened from", fabs(MSBDNCRowTop(&s.col[1], 0) - MSBDNCRowTop(&s.col[0], 3)) < 1e-9);
        Is("  ... column 0 notes the row (the open path)", s.col[0].openRow == 3 && s.depth == 2);
        // three more levels: the left edge is reached and the side flips
        MSBDNCOpenChild(&s, 1, 0, W, MSBDNCColHeight(PAD, RH, 5), PAD, RH, 5, 0, NULL);
        MSBDNCOpenChild(&s, 2, 0, W, MSBDNCColHeight(PAD, RH, 5), PAD, RH, 5, 0, NULL);
        MSBDNCOpenChild(&s, 3, 0, W, MSBDNCColHeight(PAD, RH, 5), PAD, RH, 5, 0, NULL);
        Is("at the screen's left edge the columns flip to the right (as macOS submenus), still inside", s.dir == 1 && Inside(s.col[4].frame, area()));
        int ok = 1; for (int j = 0; j < s.depth; j++) ok = ok && Inside(s.col[j].frame, area());
        Is("  ... every column inside the area", ok);
        Is("  ... the flipped column does not cover the column it opened from", !Overlap(s.col[4].frame, s.col[3].frame));
        MSBDNCOpenChild(&s, 1, 2, W, MSBDNCColHeight(PAD, RH, 2), PAD, RH, 2, 0, NULL);
        Is("another row of column 1 opens: the deeper columns close first", s.depth == 3 && s.col[1].openRow == 2 && s.col[2].openRow == -1);
        MSBDNC m = Opened(3);
        int opened = 1; for (int j = 0; j < 12; j++) opened += MSBDNCOpenChild(&m, m.depth - 1, 0, 150, MSBDNCColHeight(PAD, RH, 3), PAD, RH, 3, 0, NULL);
        Is("never more than 8 columns", m.depth == MSBD_NC_MAXCOLS && opened == MSBD_NC_MAXCOLS);
    }
    // ---- hovering ----
    {
        MSBDNC s = Opened(6);
        double t = 11.0;
        MSBDNCMove(&s, ColMid(&s, 0), RowMid(&s, 0, 2), t);
        Is("a subfolder row under the point is lit", s.hotCol == 0 && s.hotRow == 2 && MSBDNCRowLook(&s, 0, 2) == 2);
        Is("  ... its column opens 0.25 s later", MSBDNCTick(&s, t + 0.24, 1, 0, &k, &r) == MSBD_NC_DO_NOTHING && MSBDNCTick(&s, t + 0.25, 1, 0, &k, &r) == MSBD_NC_DO_OPEN_CHILD && k == 0 && r == 2);
        MSBDNCMove(&s, ColMid(&s, 0), RowMid(&s, 0, 3), t + 0.1);
        MSBDNCMove(&s, ColMid(&s, 0), RowMid(&s, 0, 4), t + 0.2);
        MSBDNCMove(&s, ColMid(&s, 0), RowMid(&s, 0, 5), t + 0.3);
        Is("a quick pass over rows (under 0.25 s each) opens nothing", MSBDNCTick(&s, t + 0.45, 1, 0, &k, &r) == MSBD_NC_DO_NOTHING);
        Is("  ... the last row opens when the point rests there", MSBDNCTick(&s, t + 0.55, 1, 0, &k, &r) == MSBD_NC_DO_OPEN_CHILD && r == 5);
        MSBDNCOpenChild(&s, 0, 5, W, MSBDNCColHeight(PAD, RH, 4), PAD, RH, 4, 0, NULL);
        MSBDNCMove(&s, ColMid(&s, 1), RowMid(&s, 1, 1), t + 1.0);
        Is("in column 1: its row lit, the path row in column 0 muted", MSBDNCRowLook(&s, 1, 1) == 2 && MSBDNCRowLook(&s, 0, 5) == 1 && MSBDNCRowLook(&s, 0, 4) == 0);
        Is("a column's padding: no row lit, nothing pending, the path kept", (MSBDNCMove(&s, ColMid(&s, 1), s.col[1].frame.y + 2, t + 1.1), s.hotCol == -1 && s.pendCol == -1 && s.depth == 2 && s.col[0].openRow == 5));
        MSBDNCMove(&s, 1140, 100, t + 1.2);
        Is("back on the folder icon: the columns stay, no row lit", s.depth == 2 && s.hotCol == -1 && s.inCol == -2 && s.leaveAt == 0.0);
    }
    // ---- the diagonal move toward an open column ----
    {
        MSBDNC s = Opened(8);
        double t = 20.0;
        MSBDNCMove(&s, ColMid(&s, 0), RowMid(&s, 0, 1), t);
        MSBDNCTick(&s, t + 0.3, 1, 0, &k, &r);
        MSBDNCOpenChild(&s, 0, 1, W, MSBDNCColHeight(PAD, RH, 6), PAD, RH, 6, 0, NULL);
        double ex = s.col[0].frame.x + 30;   // (heading left and down toward column 1, over row 2 of column 0)
        MSBDNCMove(&s, ColMid(&s, 0) - 20, RowMid(&s, 0, 1), t + 0.35);
        MSBDNCMove(&s, ex, RowMid(&s, 0, 2), t + 0.45);
        Is("crossing another row toward the open column keeps the open row lit", s.hotCol == 0 && s.hotRow == 1 && s.pendCol == -1);
        Is("  ... and its column stays (nothing pending)", MSBDNCTick(&s, t + 0.75, 1, 0, &k, &r) != MSBD_NC_DO_OPEN_CHILD && s.depth == 2);
        MSBDNC u = Opened(8);
        MSBDNCMove(&u, ColMid(&u, 0), RowMid(&u, 0, 1), t);
        MSBDNCOpenChild(&u, 0, 1, W, MSBDNCColHeight(PAD, RH, 6), PAD, RH, 6, 0, NULL);
        MSBDNCMove(&u, ColMid(&u, 0) - 20, RowMid(&u, 0, 1), t + 0.35);
        MSBDNCMove(&u, u.col[0].frame.x + u.col[0].frame.w - 10, RowMid(&u, 0, 5), t + 0.45);   // (away from column 1: down and right)
        Is("moving away from the open column: the row under the point is lit at once", u.hotRow == 5 && u.pendRow == 5);
        MSBDNC w = Opened(8);
        MSBDNCMove(&w, ColMid(&w, 0), RowMid(&w, 0, 1), t);
        MSBDNCOpenChild(&w, 0, 1, W, MSBDNCColHeight(PAD, RH, 6), PAD, RH, 6, 0, NULL);
        MSBDNCMove(&w, ColMid(&w, 0) - 20, RowMid(&w, 0, 1), t + 0.35);
        MSBDNCMove(&w, w.col[0].frame.x + 30, RowMid(&w, 0, 2), t + 0.45);
        Is("a diagonal move that stops short: after 0.6 s the row under the point is lit", (MSBDNCTick(&w, t + 0.35 + 0.61, 1, 0, &k, &r), w.hotRow == 2));
    }
    // ---- leaving and coming back ----
    {
        MSBDNC s = Opened(6);
        double t = 30.0;
        MSBDNCMove(&s, 1090, 100, t);
        Is("the gap between the icon and the menu is still the menu", s.leaveAt == 0.0);
        MSBDNCMove(&s, 400, 600, t + 0.1);
        Is("away from everything: the menu closes after 0.35 s", MSBDNCTick(&s, t + 0.44, 1, 0, &k, &r) == MSBD_NC_DO_NOTHING && MSBDNCTick(&s, t + 0.45, 1, 0, &k, &r) == MSBD_NC_DO_CLOSE);
        MSBDNC u = Opened(6);
        MSBDNCMove(&u, 400, 600, t);
        MSBDNCMove(&u, ColMid(&u, 0), RowMid(&u, 0, 0), t + 0.2);
        Is("  ... coming back in time keeps it open", MSBDNCTick(&u, t + 0.5, 1, 0, &k, &r) != MSBD_NC_DO_CLOSE && u.leaveAt == 0.0);
        Is("  ... the leave tick is wanted while away, none when back", (MSBDNCMove(&u, 400, 600, t + 0.6), fabs(MSBDNCDue(&u, t + 0.6, 1) - 0.35) < 1e-9));
        MSBDNC v = Opened(6);
        MSBDNCMove(&v, v.col[0].frame.x - 10, RowMid(&v, 0, 2), t);
        Is("16 pt beside a column is still the menu (a finger's wobble)", v.leaveAt == 0.0);
    }
    // ---- release ----
    {
        MSBDNC s = Opened(6);
        static const unsigned char kinds[6] = { MSBD_NC_ROW_FOLDER, MSBD_NC_ROW_OFF, MSBD_NC_ROW_FOLDER, MSBD_NC_ROW_FOLDER, MSBD_NC_ROW_FOLDER, MSBD_NC_ROW_FOLDER };
        s.col[0].kind = kinds;
        double t = 40.0;
        MSBDNCMove(&s, ColMid(&s, 0), RowMid(&s, 0, 2), t);
        Is("release on a lit subfolder row: into that folder", MSBDNCTarget(&s, ColMid(&s, 0), RowMid(&s, 0, 2), &k, &r) == MSBD_NC_DROP_ROW && k == 0 && r == 2);
        MSBDNCMove(&s, ColMid(&s, 0), RowMid(&s, 0, 1), t + 0.1);
        Is("the dragged folder itself: dimmed, never lit, and a release there is refused", MSBDNCRowLook(&s, 0, 1) == -1 && s.hotCol == -1 && MSBDNCTarget(&s, ColMid(&s, 0), RowMid(&s, 0, 1), &k, &r) == MSBD_NC_DROP_REFUSED);
        Is("  ... and it never opens a column", MSBDNCTick(&s, t + 1.0, 1, 0, &k, &r) != MSBD_NC_DO_OPEN_CHILD);
        MSBDNCMove(&s, ColMid(&s, 0), s.col[0].frame.y + 2, t + 0.2);
        Is("release on a column's padding: into that column's folder", MSBDNCTarget(&s, ColMid(&s, 0), s.col[0].frame.y + 2, &k, &r) == MSBD_NC_DROP_COLUMN && k == 0);
        Is("release on the folder icon: into it, as today", MSBDNCTarget(&s, 1140, 100, &k, &r) == MSBD_NC_DROP_ANCHOR);
        Is("release in the gap or away: today's rules for that point (not the menu's)", MSBDNCTarget(&s, 1094, 100, &k, &r) == MSBD_NC_DROP_NOT_OURS && MSBDNCTarget(&s, 300, 500, &k, &r) == MSBD_NC_DROP_NOT_OURS);
        // a files column (the deepest): every point of it drops into its folder, the slot lit while the point is in it
        static const unsigned char fk[4] = { MSBD_NC_ROW_SLOT, MSBD_NC_ROW_FILE, MSBD_NC_ROW_FILE, MSBD_NC_ROW_MORE };
        MSBDNCMove(&s, ColMid(&s, 0), RowMid(&s, 0, 3), t + 0.3);
        MSBDNCOpenChild(&s, 0, 3, W, MSBDNCColHeight(PAD, RH, 4), PAD, RH, 4, 1, fk);
        MSBDNCMove(&s, ColMid(&s, 1), RowMid(&s, 1, 2), t + 0.5);
        Is("in the files column: the slot is lit, no row, the path row muted", MSBDNCSlotLit(&s, 1) && s.hotCol == -1 && MSBDNCRowLook(&s, 0, 3) == 1);
        Is("  ... a release on a file drops into the column's folder", MSBDNCTarget(&s, ColMid(&s, 1), RowMid(&s, 1, 2), &k, &r) == MSBD_NC_DROP_COLUMN && k == 1 && r == -1);
        Is("  ... nothing in it opens a column", MSBDNCTick(&s, t + 2.0, 1, 0, &k, &r) != MSBD_NC_DO_OPEN_CHILD);
        MSBDNCMove(&s, ColMid(&s, 0), RowMid(&s, 0, 0), t + 2.1);
        Is("leaving the files column unlights its slot", !MSBDNCSlotLit(&s, 1));
    }
    // ---- a long folder ----
    {
        MSBDNC s; MSBDNCArm(&s, icon(), area(), 0); MSBDNCMove(&s, 1140, 100, 0);
        MSBDNCOpenFirst(&s, W, MSBDNCColHeight(PAD, RH, 1000), PAD, RH, 1000, 0, NULL);
        MSBDNCCol *c = &s.col[0];
        double bottom = c->frame.y + c->frame.h - 5;
        MSBDNCMove(&s, ColMid(&s, 0), bottom, 1.0);
        Is("1,000 subfolders: resting on the bottom end scrolls it (a tick every frame)", MSBDNCDue(&s, 1.0, 1) > 0 && MSBDNCDue(&s, 1.0, 1) < 0.02 && MSBDNCTick(&s, 1.1, 1, 0.1, &k, &r) == MSBD_NC_DO_SCROLLED && c->scroll > 0);
        double before = c->scroll;
        for (int i = 0; i < 100000; i++) MSBDNCTick(&s, 2.0 + i * 0.016, 1, 0.016, &k, &r);
        Is("  ... never past its last row", fabs(c->scroll - (c->contentH - c->frame.h)) < 1e-6 && c->scroll > before);
        MSBDNCMove(&s, ColMid(&s, 0), c->frame.y + 5, 5000.0);
        Is("  ... the top end scrolls back", MSBDNCTick(&s, 5000.1, 1, 0.1, &k, &r) == MSBD_NC_DO_SCROLLED && c->scroll < c->contentH - c->frame.h);
        Is("  ... the scrolling ends are not rows", MSBDNCRowAt(c, c->frame.y + 5) == -1);
        double y = MSBDNCRowTop(c, 500) + RH / 2;
        if (y > c->frame.y + 30 && y < c->frame.y + c->frame.h - 30) Is("  ... a scrolled row is found where it is drawn", MSBDNCRowAt(c, y) == 500);
        else { c->scroll = 500 * RH - 200; Is("  ... a scrolled row is found where it is drawn", MSBDNCRowAt(c, MSBDNCRowTop(c, 500) + RH / 2) == 500); }
    }
    // ---- nothing runs once closed ----
    {
        MSBDNC s = Opened(4);
        MSBDNCReset(&s);
        Is("closed: idle again, no tick, no target", s.state == MSBD_NC_IDLE && MSBDNCDue(&s, 1.0, 1) < 0 && MSBDNCTarget(&s, 1140, 100, &k, &r) == MSBD_NC_DROP_NOT_OURS && MSBDNCMove(&s, 1, 1, 1) == 0);
        MSBDNC u = Opened(4);
        Is("open and resting on the folder: no tick wanted (zero while still)", (MSBDNCMove(&u, 1140, 100, 50.0), MSBDNCDue(&u, 50.0, 1) < 0));
    }
    // ---- 261c: no tick while a listing is awaited or the drag rests still (review 269 261-R1: a 1 kHz timer while a listing was slow) ----
    {
        int acts[8] = {0};
        MSBDNC s; MSBDNCArm(&s, icon(), area(), 10.0); MSBDNCMove(&s, 1140, 100, 10.0);
        Is("armed, the folder not listed yet: no tick wanted, also past the spring delay (its listing's arrival ticks)", MSBDNCDue(&s, 10.0, 0) < 0 && MSBDNCDue(&s, 10.7, 0) < 0);
        Is("  ... a listing 3 s slow: 0 timer firings while it is awaited (before 261c: one every 1 ms past 0.6 s, about 2,400)", Ticks(&s, 10.0, 13.0, 0, NULL) == 0 && s.state == MSBD_NC_ARMED);
        Is("  ... it lands at 13 s: due at once, the menu opens", MSBDNCDue(&s, 13.0, 1) == 0.0 && MSBDNCTick(&s, 13.0, 1, 0, &k, &r) == MSBD_NC_DO_OPEN_FIRST);
        MSBDNC f; MSBDNCArm(&f, icon(), area(), 10.0); MSBDNCMove(&f, 1140, 100, 10.0);
        Is("  ... listed before the delay ends: one firing, at 0.6 s, and it opens", Ticks(&f, 10.0, 13.0, 1, acts) == 1 && acts[MSBD_NC_DO_OPEN_FIRST] == 1);
        MSBDNC o; MSBDNCArm(&o, icon(), area(), 10.0); MSBDNCMove(&o, 900, 100, 10.1);
        Is("  ... off the folder while armed: no tick wanted (the caller disarms)", MSBDNCDue(&o, 10.2, 1) < 0);
    }
    {
        MSBDNC s = Opened(6);
        double t = 20.0;
        MSBDNCMove(&s, ColMid(&s, 0), RowMid(&s, 0, 2), t);
        Is("a subfolder row: its column due 0.25 s later", fabs(MSBDNCDue(&s, t, 1) - 0.25) < 1e-9 && MSBDNCTick(&s, t + 0.25, 1, 0, &k, &r) == MSBD_NC_DO_OPEN_CHILD && k == 0 && r == 2);
        MSBDNCWaitList(&s);   // (its folder is not listed yet: DMNCOpenChildNow asks for it and waits)
        Is("  ... its folder not listed yet: no tick wanted while it is awaited", s.pendWait == 1 && MSBDNCDue(&s, t + 0.3, 1) < 0);
        Is("  ... a listing 3 s slow: 0 timer firings (before 261c: about 3,000, each with a queue hop)", Ticks(&s, t + 0.25, t + 3.25, 1, NULL) == 0);
        Is("  ... and no tick asks again (no OPEN_CHILD while it is awaited)", MSBDNCTick(&s, t + 1.0, 1, 0, &k, &r) != MSBD_NC_DO_OPEN_CHILD);
        Is("  ... another folder's listing landing changes nothing", MSBDNCListed(&s, 0, 3) == 0 && s.pendWait == 1);
        Is("  ... its own lands: the column opens on the tick that follows at once", MSBDNCListed(&s, 0, 2) == 1 && s.pendWait == 0 && MSBDNCDue(&s, t + 3.3, 1) == 0.0
           && MSBDNCTick(&s, t + 3.3, 1, 0, &k, &r) == MSBD_NC_DO_OPEN_CHILD && k == 0 && r == 2);
        MSBDNCOpenChild(&s, 0, 2, W, MSBDNCColHeight(PAD, RH, 3), PAD, RH, 3, 0, NULL);
        Is("  ... opened: nothing pending, nothing awaited", s.pendCol == -1 && s.pendWait == 0 && s.depth == 2);
        Is("  ... a second landing of the same listing opens nothing", MSBDNCListed(&s, 0, 2) == 0);
        MSBDNC u = Opened(6);
        MSBDNCMove(&u, ColMid(&u, 0), RowMid(&u, 0, 2), t); MSBDNCTick(&u, t + 0.25, 1, 0, &k, &r); MSBDNCWaitList(&u);
        MSBDNCMove(&u, ColMid(&u, 0), RowMid(&u, 0, 4), t + 0.5);
        Is("while one is awaited the point rests on another row: that row's own delay runs (0.25 s), the old wait is gone", u.pendWait == 0 && u.pendRow == 4 && fabs(MSBDNCDue(&u, t + 0.5, 1) - 0.25) < 1e-9);
        Is("  ... the first row's listing landing late opens nothing", MSBDNCListed(&u, 0, 2) == 0);
        MSBDNC v = Opened(6);
        MSBDNCMove(&v, ColMid(&v, 0), RowMid(&v, 0, 2), t); MSBDNCTick(&v, t + 0.25, 1, 0, &k, &r); MSBDNCWaitList(&v);
        MSBDNCMove(&v, 400, 600, t + 1.0);
        int acts[8] = {0};
        Is("while one is awaited the drag leaves: the leave delay still runs (one firing, 0.35 s later: closed)", v.pendWait == 0 && fabs(MSBDNCDue(&v, t + 1.0, 1) - 0.35) < 1e-9
           && Ticks(&v, t + 1.0, t + 3.0, 1, acts) == 1 && acts[MSBD_NC_DO_CLOSE] == 1 && v.state == MSBD_NC_IDLE);
    }
    {
        MSBDNC s = Opened(8);
        double t = 30.0;
        MSBDNCMove(&s, ColMid(&s, 0), RowMid(&s, 0, 1), t); MSBDNCOpenChild(&s, 0, 1, W, MSBDNCColHeight(PAD, RH, 6), PAD, RH, 6, 0, NULL);
        MSBDNCMove(&s, ColMid(&s, 0), RowMid(&s, 0, 1), t + 0.4);
        Is("resting on the row whose column is open: no tick wanted (before 261c: one every 0.6 s)", s.hotRow == 1 && !s.triHeld && MSBDNCDue(&s, t + 0.4, 1) < 0 && Ticks(&s, t + 0.4, t + 10.0, 1, NULL) == 0);
        MSBDNCMove(&s, ColMid(&s, 1), RowMid(&s, 1, 2), t + 0.6);
        MSBDNCOpenChild(&s, 1, 2, W, MSBDNCColHeight(PAD, RH, 4), PAD, RH, 4, 1, NULL);
        MSBDNCMove(&s, ColMid(&s, 2), RowMid(&s, 2, 2), t + 0.8);
        Is("resting in a files column: no tick wanted", s.inCol == 2 && MSBDNCDue(&s, t + 0.8, 1) < 0);
        MSBDNC h = Opened(8);
        MSBDNCMove(&h, ColMid(&h, 0), RowMid(&h, 0, 1), t); MSBDNCOpenChild(&h, 0, 1, W, MSBDNCColHeight(PAD, RH, 6), PAD, RH, 6, 0, NULL);
        MSBDNCMove(&h, ColMid(&h, 0) - 20, RowMid(&h, 0, 1), t + 0.35);
        MSBDNCMove(&h, h.col[0].frame.x + 30, RowMid(&h, 0, 2), t + 0.45);
        int acts[8] = {0};
        Is("the triangle holds the open row over another row: one firing at its end (0.6 s after the open row)", h.triHeld == 1 && fabs(MSBDNCDue(&h, t + 0.45, 1) - 0.5) < 1e-9
           && Ticks(&h, t + 0.45, t + 0.96, 1, acts) == 1 && acts[MSBD_NC_DO_NOTHING] == 1 && !h.triHeld && h.hotRow == 2 && h.pendRow == 2);
        MSBDNC g; MSBDNCArm(&g, icon(), area(), 0); MSBDNCMove(&g, 1140, 100, 0);
        MSBDNCOpenFirst(&g, W, MSBDNCColHeight(PAD, RH, 1000), PAD, RH, 1000, 0, NULL);
        double y = MSBDNCRowTop(&g.col[0], 10) + RH / 2;
        MSBDNCMove(&g, ColMid(&g, 0), y, 1.0); MSBDNCOpenChild(&g, 0, 10, W, MSBDNCColHeight(PAD, RH, 3), PAD, RH, 3, 0, NULL); MSBDNCMove(&g, ColMid(&g, 0), y, 1.3);
        Is("a column of 1,000 rows, resting on a row inside it: no tick wanted (before 261c: 60 a second in a column that scrolls)", MSBDNCScrolls(&g.col[0]) && g.inCol == 0 && MSBDNCDue(&g, 1.3, 1) < 0);
        MSBDNCTruncate(&g, 0);
        MSBDNCMove(&g, ColMid(&g, 0), g.col[0].frame.y + g.col[0].frame.h - 5, 2.0);
        int n = Ticks(&g, 2.0, 1000.0, 1, NULL);
        Is("  ... resting on its bottom end: a tick a frame while it scrolls, none once at its end", n > 1000 && fabs(g.col[0].scroll - (g.col[0].contentH - g.col[0].frame.h)) < 1e-6 && MSBDNCDue(&g, 1000.0, 1) < 0);
    }
    // ---- 261c: the listing's bounds (review 269 261-R3) ----
    {
        Is("the bounds: rows <= items read, 8 newest files", MSBD_NC_ROWS_MAX <= MSBD_NC_LIST_MAX && MSBD_NC_LIST_MAX > 0 && MSBD_NC_FILES_SHOWN == 8);
        Is("the last row: none when all subfolders show", MSBDNCMoreRow(0, 0, 1000, 1000) == MSBD_NC_MORE_NONE && MSBDNCMoreRow(0, 0, 12, 12) == MSBD_NC_MORE_NONE);
        Is("  ... more subfolders than rows: 'N more folders' (a count: the folder was read in full)", MSBDNCMoreRow(0, 0, 1000, 3000) == MSBD_NC_MORE_COUNT);
        Is("  ... read only up to the cap: 'More items' (no count), in either column", MSBDNCMoreRow(0, 1, 1000, 4000) == MSBD_NC_MORE_ITEMS && MSBDNCMoreRow(1, 1, 0, 5000) == MSBD_NC_MORE_ITEMS);
        Is("  ... a files column: 'N more' after the 8 newest, none for 8 or fewer, 'Empty' for none", MSBDNCMoreRow(1, 0, 8, 20) == MSBD_NC_MORE_COUNT && MSBDNCMoreRow(1, 0, 5, 5) == MSBD_NC_MORE_NONE && MSBDNCMoreRow(1, 0, 0, 0) == MSBD_NC_MORE_EMPTY);
        static double all[10000]; double v[8]; int id[8], have = 0, worst = 0;
        unsigned int seed = 261u;
        for (int i = 0; i < 10000; i++) { seed = seed * 1103515245u + 12345u; all[i] = (double)(seed >> 8); MSBDNCKeepTop(v, id, &have, 8, all[i], i); if (have > 8) worst = 1; }
        qsort(all, 10000, sizeof all[0], CmpDesc);
        int same = have == 8; for (int i = 0; i < 8 && same; i++) same = v[i] == all[i];
        Is("the newest 8 of 10,000 kept in one pass are the 8 a full sort gives, newest first, never more than 8", same && !worst);
        double w[4]; int wid[4], wh = 0;
        MSBDNCKeepTop(w, wid, &wh, 4, 5.0, 1); MSBDNCKeepTop(w, wid, &wh, 4, 5.0, 2); MSBDNCKeepTop(w, wid, &wh, 4, 9.0, 3); MSBDNCKeepTop(w, wid, &wh, 4, 5.0, 4);
        Is("  ... equal values keep their order of arrival", wh == 4 && wid[0] == 3 && wid[1] == 1 && wid[2] == 2 && wid[3] == 4);
        Is("  ... a full list: an older one is not kept (-1), a newer one goes in and the oldest goes", MSBDNCKeepTop(w, wid, &wh, 4, 1.0, 5) == -1 && MSBDNCKeepTop(w, wid, &wh, 4, 7.0, 6) == 1 && wh == 4 && wid[1] == 6 && wid[3] == 2);
        double lens[40]; int li[40], lh = 0;
        for (int i = 0; i < 1000; i++) MSBDNCKeepTop(lens, li, &lh, 40, (double)((i * 37) % 101), i);
        Is("  ... the 40 longest of 1,000 names: the longest first", lh == 40 && lens[0] == 100.0 && lens[39] <= lens[0]);
    }
    printf("%s\n", fails ? "FAIL" : "PASS  all");
    return fails ? 1 : 0;
#endif
}
