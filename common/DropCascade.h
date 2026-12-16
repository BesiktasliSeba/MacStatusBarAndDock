// common/DropCascade.h -- Drop into Nested Folders (1.9.0, brief 261; design page F261-drop-into-nested-folders.md):
// the model of the cascading folder menu that opens while a drag rests on a folder (a desktop folder or drive, the Dock's Downloads stack). Plain C:
// where its columns go, which row is lit, when a column opens or the menu closes, and where a release drops. The views and the listing are
// statusbar/DropCascade.h's (a section of statusbar/MSBDNativeWindowFinder.m); Mac test tools/test-dropcascade.sh (test-dropcascade.c).
#ifndef MSBD_DROP_CASCADE_H
#define MSBD_DROP_CASCADE_H
#include <math.h>
#include <string.h>

#define MSBD_DROP_CASCADE_SHIPPED 1   // (hold switch: 0 = every site behaves as 1.8.9.13 -- resting on a folder opens it in a Finder window)
#define MSBD_DROP_CASCADE_KEY "nestedFolderDrop"   // Settings > Desktop > Drop into Nested Folders
#define MSBD_DROP_CASCADE_DEFAULT 1   // the switch when never set: ON (KT 14 Dec ~22:50, brief 261b), for new installs and updates alike (not frozen off)
// What the switch is from its stored value (DMNCSwitchOn): never set, or something that is no switch value -> the default (on); a bool or a number
// -> its truth (Settings writes a bool; the crash guard's step 1b writes its <off> 0, which reads as off).
enum { MSBD_NC_PREF_NONE = 0, MSBD_NC_PREF_BOOL = 1, MSBD_NC_PREF_NUMBER = 2, MSBD_NC_PREF_OTHER = 3 };
static inline int MSBDNCSwitchFrom(int stored, int truth) {
    return (stored == MSBD_NC_PREF_BOOL || stored == MSBD_NC_PREF_NUMBER) ? truth != 0 : MSBD_DROP_CASCADE_DEFAULT;
}

static const double kMSBDNCSpringDelay = 0.6;    // resting on the folder until its menu opens (macOS's spring-loading delay, about half a second)
static const double kMSBDNCSubDelay = 0.25;      // resting on a subfolder row until its column opens
static const double kMSBDNCLeaveDelay = 0.35;    // away from the folder and every column until the menu closes
static const double kMSBDNCTriangleMax = 0.6;    // a diagonal move toward an open column keeps its row this long at most
static const double kMSBDNCSlop = 16.0;          // around the folder and the columns: still "on the menu" (the gaps between them)
static const double kMSBDNCIconGap = 8.0;        // the first column from the folder icon
static const double kMSBDNCColGap = 4.0;         // a column from the one it opened from
static const double kMSBDNCScrollZone = 20.0;    // a column's top or bottom end that scrolls it when it is taller than the room
static const double kMSBDNCScrollSpeed = 12.0;   // rows a second
#define MSBD_NC_MAXCOLS 8
// The listing is bounded (261c; review 269 261-R3): a folder is read up to MSBD_NC_LIST_MAX items (files and folders: about 0.5 s on the slowest
// iPad); a bigger one shows what was read with "More items" last. A column shows MSBD_NC_ROWS_MAX subfolders at most (Finder's name order: the
// first ones), "N more folders" after; a folder without subfolders its MSBD_NC_FILES_SHOWN newest files, "N more" after.
#define MSBD_NC_LIST_MAX 5000
#define MSBD_NC_ROWS_MAX 1000
#define MSBD_NC_FILES_SHOWN 8

enum { MSBD_NC_IDLE = 0, MSBD_NC_ARMED = 1, MSBD_NC_OPEN = 2 };
enum { MSBD_NC_ROW_FOLDER = 0, MSBD_NC_ROW_OFF = 1, MSBD_NC_ROW_FILE = 2, MSBD_NC_ROW_MORE = 3, MSBD_NC_ROW_SLOT = 4 };
// what a point is on (MSBDNCHit)
enum { MSBD_NC_HIT_OUT = -1, MSBD_NC_HIT_NEAR = 0, MSBD_NC_HIT_COL = 1, MSBD_NC_HIT_ANCHOR = 2 };
// what a release does (MSBDNCTarget)
enum { MSBD_NC_DROP_NOT_OURS = 0, MSBD_NC_DROP_ANCHOR = 1, MSBD_NC_DROP_COLUMN = 2, MSBD_NC_DROP_ROW = 3, MSBD_NC_DROP_REFUSED = 4 };
// what a tick asks for (MSBDNCTick)
enum { MSBD_NC_DO_NOTHING = 0, MSBD_NC_DO_OPEN_FIRST = 1, MSBD_NC_DO_OPEN_CHILD = 2, MSBD_NC_DO_CLOSE = 3, MSBD_NC_DO_SCROLLED = 4 };

typedef struct { double x, y, w, h; } MSBDNCRect;

typedef struct {
    MSBDNCRect frame;            // on the screen
    double pad, rowH;            // padding above and below the rows, one row's height
    int rows;                    // rows (a files column: the slot is row 0)
    int files;                   // a files column: nothing in it opens a column, all of it drops into its folder
    double scroll, contentH;     // points scrolled; the rows' whole height with the padding
    const unsigned char *kind;   // each row's MSBD_NC_ROW_* (the caller's memory; NULL: every row a folder)
    int openRow;                 // the row whose column is the next one (-1: none)
} MSBDNCCol;

typedef struct {
    int state;
    double armAt;
    MSBDNCRect anchor, area;     // the folder icon, the usable desktop area (screen points)
    int dir;                     // the side the columns grow to: -1 left, +1 right
    int depth;                   // columns open
    MSBDNCCol col[MSBD_NC_MAXCOLS];
    int hotCol, hotRow;          // the lit row (-1: none)
    int pendCol, pendRow; double pendAt;   // the row waiting to open its column
    int pendWait;                // its delay is over but its folder is still being listed: no tick for it, the listing's arrival opens it (261c)
    double leaveAt;              // when the point went away from everything (0: it is on the menu)
    int triOn, triCol; double triX, triY, triAt;   // the triangle toward an open column: its tip (the last point on the open row), since when
    int triHeld;                 // the open row stays lit while the point is over another row inside the triangle (only then its end needs a tick)
    int inCol;                   // the column the point is in (-1: none, -2: the folder icon)
    double lastX, lastY, lastT;
} MSBDNC;

static inline int MSBDNCIn(MSBDNCRect r, double x, double y, double out) {
    return x >= r.x - out && x <= r.x + r.w + out && y >= r.y - out && y <= r.y + r.h + out;
}
static inline void MSBDNCReset(MSBDNC *s) {
    memset(s, 0, sizeof *s);
    s->state = MSBD_NC_IDLE; s->hotCol = s->hotRow = s->pendCol = s->pendRow = -1; s->inCol = -1; s->dir = -1;
    for (int k = 0; k < MSBD_NC_MAXCOLS; k++) s->col[k].openRow = -1;
}
static inline int MSBDNCKind(const MSBDNCCol *c, int r) {
    if (r < 0 || r >= c->rows) return -1;
    if (c->files) return r == 0 ? MSBD_NC_ROW_SLOT : (c->kind ? c->kind[r] : MSBD_NC_ROW_FILE);
    return c->kind ? c->kind[r] : MSBD_NC_ROW_FOLDER;
}
static inline int MSBDNCScrolls(const MSBDNCCol *c) { return !c->files && c->contentH > c->frame.h + 0.5; }   // (a files column never scrolls: 8 files at most)
// The row of column c under a point inside its frame (-1: the padding, or a scrolling end of a column that scrolls).
static inline int MSBDNCRowAt(const MSBDNCCol *c, double y) {
    if (MSBDNCScrolls(c)) {
        if (y < c->frame.y + kMSBDNCScrollZone && c->scroll > 0.0) return -1;
        if (y > c->frame.y + c->frame.h - kMSBDNCScrollZone && c->scroll < c->contentH - c->frame.h - 0.5) return -1;
    }
    double v = y - c->frame.y - c->pad + c->scroll;
    if (v < 0.0 || c->rowH <= 0.0) return -1;
    int r = (int)floor(v / c->rowH);
    return r < c->rows ? r : -1;
}
// What a point is on: a column (*col, *row; row -1: its padding or a scrolling end), the folder icon, near them (the gaps), or away.
static inline int MSBDNCHit(const MSBDNC *s, double x, double y, int *col, int *row) {
    if (col) *col = -1;
    if (row) *row = -1;
    if (s->state != MSBD_NC_OPEN) return MSBDNCIn(s->anchor, x, y, 0.0) ? MSBD_NC_HIT_ANCHOR : MSBD_NC_HIT_OUT;
    for (int k = s->depth - 1; k >= 0; k--) {   // (the newest column is in front where two overlap)
        if (!MSBDNCIn(s->col[k].frame, x, y, 0.0)) continue;
        if (col) *col = k;
        if (row) *row = MSBDNCRowAt(&s->col[k], y);
        return MSBD_NC_HIT_COL;
    }
    if (MSBDNCIn(s->anchor, x, y, 0.0)) return MSBD_NC_HIT_ANCHOR;
    if (MSBDNCIn(s->anchor, x, y, kMSBDNCSlop)) return MSBD_NC_HIT_NEAR;
    for (int k = 0; k < s->depth; k++) if (MSBDNCIn(s->col[k].frame, x, y, kMSBDNCSlop)) return MSBD_NC_HIT_NEAR;
    // (the corridor between the icon and the first column: the finger crosses it on its way over)
    if (s->depth > 0) {
        MSBDNCRect a = s->anchor, c = s->col[0].frame;
        double x0 = fmin(a.x + a.w, c.x + c.w), x1 = fmax(a.x, c.x);   // (the facing edges)
        double gx0 = fmin(x0, x1), gx1 = fmax(x0, x1);
        double gy0 = fmax(a.y, c.y) - kMSBDNCSlop, gy1 = fmin(a.y + a.h, c.y + c.h) + kMSBDNCSlop;
        if (x >= gx0 - kMSBDNCSlop && x <= gx1 + kMSBDNCSlop && y >= gy0 && y <= gy1) return MSBD_NC_HIT_NEAR;
    }
    return MSBD_NC_HIT_OUT;
}
static inline double MSBDNCClamp(double v, double lo, double hi) { return hi < lo ? lo : v < lo ? lo : v > hi ? hi : v; }
// The first column: beside the folder icon on the side with more room (flipped when it does not fit there), top level with the icon, inside the area.
static inline MSBDNCRect MSBDNCPlaceFirst(MSBDNCRect anchor, MSBDNCRect area, double w, double h, int *dir) {
    double roomL = anchor.x - area.x - kMSBDNCIconGap, roomR = area.x + area.w - (anchor.x + anchor.w) - kMSBDNCIconGap;
    int d = roomL >= roomR ? -1 : 1;
    if (d < 0 && roomL < w && roomR >= w) d = 1;
    else if (d > 0 && roomR < w && roomL >= w) d = -1;
    if (dir) *dir = d;
    MSBDNCRect r; r.w = w; r.h = fmin(h, area.h);
    r.x = d < 0 ? anchor.x - kMSBDNCIconGap - w : anchor.x + anchor.w + kMSBDNCIconGap;
    r.x = MSBDNCClamp(r.x, area.x, area.x + area.w - w);
    r.y = MSBDNCClamp(anchor.y, area.y, area.y + area.h - r.h);
    return r;
}
// A column opened from a row (its top on the screen rowY): on the side the columns grow to, its first row level with that row; at the area's edge
// the side flips (for this column and the ones after it), as macOS's submenus do.
static inline MSBDNCRect MSBDNCPlaceChild(MSBDNCRect parent, double rowY, double pad, MSBDNCRect area, double w, double h, int *dir) {
    int d = dir && *dir > 0 ? 1 : -1;
    double left = parent.x - kMSBDNCColGap - w, right = parent.x + parent.w + kMSBDNCColGap;
    int fitsL = left >= area.x - 0.5, fitsR = right + w <= area.x + area.w + 0.5;
    if (d < 0 && !fitsL && fitsR) d = 1;
    else if (d > 0 && !fitsR && fitsL) d = -1;
    if (dir) *dir = d;
    MSBDNCRect r; r.w = w; r.h = fmin(h, area.h);
    r.x = MSBDNCClamp(d < 0 ? left : right, area.x, area.x + area.w - w);
    r.y = MSBDNCClamp(rowY - pad, area.y, area.y + area.h - r.h);
    return r;
}
// A column's frame and rows (the caller lists the folder and measures the names).
static inline void MSBDNCSetCol(MSBDNCCol *c, MSBDNCRect frame, double pad, double rowH, int rows, int files, const unsigned char *kind) {
    c->frame = frame; c->pad = pad; c->rowH = rowH; c->rows = rows; c->files = files; c->kind = kind;
    c->contentH = pad * 2.0 + rowH * rows; c->scroll = 0.0; c->openRow = -1;
}
// The column height a column of `rows` rows asks for.
static inline double MSBDNCColHeight(double pad, double rowH, int rows) { return pad * 2.0 + rowH * (rows > 0 ? rows : 1); }

// ---- the drag ----
// The drag rests on a folder icon (the switch is on): armed; the menu opens kMSBDNCSpringDelay later (MSBDNCTick).
static inline void MSBDNCArm(MSBDNC *s, MSBDNCRect anchor, MSBDNCRect area, double t) {
    MSBDNCReset(s);
    s->state = MSBD_NC_ARMED; s->armAt = t; s->anchor = anchor; s->area = area; s->inCol = -2;
}
// Column 0 shown (the listing is there and the delay is over).
static inline void MSBDNCOpenFirst(MSBDNC *s, double w, double h, double pad, double rowH, int rows, int files, const unsigned char *kind) {
    MSBDNCRect f = MSBDNCPlaceFirst(s->anchor, s->area, w, h, &s->dir);
    MSBDNCSetCol(&s->col[0], f, pad, rowH, rows, files, kind);
    s->state = MSBD_NC_OPEN; s->depth = 1; s->leaveAt = 0.0;
}
// The top of row r of column k on the screen (scrolled).
static inline double MSBDNCRowTop(const MSBDNCCol *c, int r) { return c->frame.y + c->pad + r * c->rowH - c->scroll; }
// Column k + 1 shown for row r of column k (deeper columns closed first).
static inline int MSBDNCOpenChild(MSBDNC *s, int k, int r, double w, double h, double pad, double rowH, int rows, int files, const unsigned char *kind) {
    if (s->state != MSBD_NC_OPEN || k < 0 || k >= s->depth || k + 1 >= MSBD_NC_MAXCOLS) return 0;
    for (int j = k + 1; j < MSBD_NC_MAXCOLS; j++) s->col[j].openRow = -1;
    s->depth = k + 1;
    MSBDNCRect f = MSBDNCPlaceChild(s->col[k].frame, MSBDNCRowTop(&s->col[k], r), pad, s->area, w, h, &s->dir);
    MSBDNCSetCol(&s->col[k + 1], f, pad, rowH, rows, files, kind);
    s->col[k].openRow = r;
    s->depth = k + 2;
    if (s->pendCol == k && s->pendRow == r) { s->pendCol = s->pendRow = -1; s->pendWait = 0; }
    s->triOn = 0; s->triHeld = 0;
    return 1;
}
// Columns after column k closed (a row of column k without a column of its own is chosen).
static inline void MSBDNCTruncate(MSBDNC *s, int k) {
    if (k + 1 >= s->depth) return;
    for (int j = k; j < MSBD_NC_MAXCOLS; j++) s->col[j].openRow = -1;
    s->depth = k + 1;
    if (s->hotCol > k) s->hotCol = s->hotRow = -1;
    s->triOn = 0; s->triHeld = 0;
}
// Is (x, y) inside the triangle from the tip (the last point on column k's open row) to the near edge of column k + 1?
static inline int MSBDNCInTriangle(const MSBDNC *s, int k, double x, double y) {
    if (!s->triOn || s->triCol != k || k + 1 >= s->depth) return 0;
    MSBDNCRect c = s->col[k + 1].frame;
    double ex = c.x + c.w / 2.0 < s->triX ? c.x + c.w : c.x;   // (the child's edge that faces the tip)
    double ax = s->triX, ay = s->triY, bx = ex, by = c.y - 8.0, cx = ex, cy = c.y + c.h + 8.0;
    double d1 = (x - bx) * (ay - by) - (ax - bx) * (y - by);
    double d2 = (x - cx) * (by - cy) - (bx - cx) * (y - cy);
    double d3 = (x - ax) * (cy - ay) - (cx - ax) * (y - ay);
    int neg = d1 < 0 || d2 < 0 || d3 < 0, pos = d1 > 0 || d2 > 0 || d3 > 0;
    return !(neg && pos);
}
// A move of the drag. Returns 1 when the lit row, the column the point is in or the leaving state changed (the views look again).
static inline int MSBDNCMove(MSBDNC *s, double x, double y, double t) {
    int was = s->hotCol * 1000 + s->hotRow, wasIn = s->inCol; double wasLeave = s->leaveAt;
    int wasPend = s->pendCol * 1000 + s->pendRow;
    s->lastX = x; s->lastY = y; s->lastT = t;
    if (s->state == MSBD_NC_IDLE) return 0;
    int col = -1, row = -1, hit = MSBDNCHit(s, x, y, &col, &row);
    if (s->state == MSBD_NC_ARMED) {   // (only the icon counts while armed: off it, the caller disarms)
        s->inCol = hit == MSBD_NC_HIT_ANCHOR ? -2 : -1;
        return s->inCol != wasIn;
    }
    s->triHeld = 0;
    if (hit == MSBD_NC_HIT_OUT) {
        if (s->leaveAt <= 0.0) s->leaveAt = t;
        s->hotCol = s->hotRow = -1; s->pendCol = s->pendRow = -1; s->inCol = -1; s->triOn = 0;
    } else s->leaveAt = 0.0;
    if (hit == MSBD_NC_HIT_ANCHOR) { s->inCol = -2; s->hotCol = s->hotRow = -1; s->pendCol = s->pendRow = -1; s->triOn = 0; }
    else if (hit == MSBD_NC_HIT_NEAR) { /* (the gaps: everything stays as it is) */ }
    else if (hit == MSBD_NC_HIT_COL) {
        s->inCol = col;
        MSBDNCCol *c = &s->col[col];
        int kind = MSBDNCKind(c, row);
        int open = c->openRow;
        if (row >= 0 && row == open) { s->triOn = 1; s->triCol = col; s->triX = x; s->triY = y; s->triAt = t; }
        if (open >= 0 && row != open && MSBDNCInTriangle(s, col, x, y) && t - s->triAt <= kMSBDNCTriangleMax) {
            s->hotCol = col; s->hotRow = open; s->pendCol = s->pendRow = -1;   // (on its way to the open column: that row stays)
            s->triHeld = 1;
        } else {
            if (row != open) s->triOn = 0;
            if (c->files || row < 0 || kind != MSBD_NC_ROW_FOLDER) {
                s->hotCol = s->hotRow = -1; s->pendCol = s->pendRow = -1;
                if (row >= 0 && kind == MSBD_NC_ROW_OFF) { /* (the dragged folder itself: not lit, nothing opens) */ }
            } else {
                if (s->hotCol != col || s->hotRow != row) { s->hotCol = col; s->hotRow = row; }
                if (row != open) { if (s->pendCol != col || s->pendRow != row) { s->pendCol = col; s->pendRow = row; s->pendAt = t; } }
                else s->pendCol = s->pendRow = -1;
            }
        }
    }
    if (s->pendCol * 1000 + s->pendRow != wasPend) s->pendWait = 0;   // (another row pending, or none: no listing awaited for it yet)
    return was != s->hotCol * 1000 + s->hotRow || wasIn != s->inCol || (wasLeave > 0.0) != (s->leaveAt > 0.0);
}
// The pending row's delay is over and its folder is not listed yet (the caller has asked for the listing): no tick for it until the listing is
// there (MSBDNCListed). Nothing polls meanwhile (review 269 261-R1: a 1 kHz timer and a queue hop per tick while a listing was slow).
static inline void MSBDNCWaitList(MSBDNC *s) { if (s->state == MSBD_NC_OPEN && s->pendCol >= 0) s->pendWait = 1; }
// The listing of row r of column k arrived: 1 when that row still waits for it (its column opens on the next tick, at once), 0 otherwise.
static inline int MSBDNCListed(MSBDNC *s, int k, int r) {
    if (s->state != MSBD_NC_OPEN || !s->pendWait || s->pendCol != k || s->pendRow != r) return 0;
    s->pendWait = 0;
    return 1;
}
// A column's scrolling end under the point: -1 up, +1 down, 0 none.
static inline int MSBDNCScrollDir(const MSBDNCCol *c, double y) {
    if (!MSBDNCScrolls(c)) return 0;
    if (y < c->frame.y + kMSBDNCScrollZone && c->scroll > 0.0) return -1;
    if (y > c->frame.y + c->frame.h - kMSBDNCScrollZone && c->scroll < c->contentH - c->frame.h - 0.5) return 1;
    return 0;
}
// When the model wants its next tick (seconds from t; < 0: none -- nothing runs). Each term is one MSBDNCTick acts on when it is due, so a tick never
// comes for nothing: the menu opening (once the first column's listing is there: listReady; its arrival ticks), a row's column opening (not while
// its listing is awaited), the menus closing, the triangle's end (only while it holds the open row over another), a scrolling end under the point
// (every frame while it scrolls, none once it is at the end). A drag resting still on the menus wants none (zero while still).
static inline double MSBDNCDue(const MSBDNC *s, double t, int listReady) {
    double due = -1.0;
    #define MSBD_NC_SOONER(v) do { double _v = (v); if (_v < 0.0) _v = 0.0; if (due < 0.0 || _v < due) due = _v; } while (0)
    if (s->state == MSBD_NC_ARMED && s->inCol == -2 && listReady) MSBD_NC_SOONER(s->armAt + kMSBDNCSpringDelay - t);
    if (s->state == MSBD_NC_OPEN) {
        if (s->pendCol >= 0 && !s->pendWait && s->hotCol == s->pendCol && s->hotRow == s->pendRow) MSBD_NC_SOONER(s->pendAt + kMSBDNCSubDelay - t);
        if (s->leaveAt > 0.0) MSBD_NC_SOONER(s->leaveAt + kMSBDNCLeaveDelay - t);
        if (s->triHeld) MSBD_NC_SOONER(s->triAt + kMSBDNCTriangleMax - t);
        if (s->inCol >= 0 && MSBDNCScrollDir(&s->col[s->inCol], s->lastY)) MSBD_NC_SOONER(1.0 / 60.0);
    }
    #undef MSBD_NC_SOONER
    return due;
}
// The timed part: the menu opens, a column opens, the menu closes, a column scrolls. *k, *r: the row whose column opens (MSBD_NC_DO_OPEN_CHILD).
// listReady: the first column's listing is there (MSBD_NC_DO_OPEN_FIRST waits for it). dt: since the last tick (scrolling).
static inline int MSBDNCTick(MSBDNC *s, double t, int listReady, double dt, int *k, int *r) {
    if (k) *k = -1;
    if (r) *r = -1;
    if (s->state == MSBD_NC_ARMED) return s->inCol == -2 && listReady && t - s->armAt >= kMSBDNCSpringDelay - 1e-9 ? MSBD_NC_DO_OPEN_FIRST : MSBD_NC_DO_NOTHING;
    if (s->state != MSBD_NC_OPEN) return MSBD_NC_DO_NOTHING;
    if (s->leaveAt > 0.0 && t - s->leaveAt >= kMSBDNCLeaveDelay - 1e-9) return MSBD_NC_DO_CLOSE;
    if (s->triHeld && t - s->triAt >= kMSBDNCTriangleMax - 1e-9) {   // (the diagonal move stopped short: the row under the point now)
        s->triOn = 0; s->triHeld = 0;
        MSBDNCMove(s, s->lastX, s->lastY, t);
    }
    if (s->pendCol >= 0 && !s->pendWait && t - s->pendAt >= kMSBDNCSubDelay - 1e-9 && s->hotCol == s->pendCol && s->hotRow == s->pendRow) {
        if (k) *k = s->pendCol;
        if (r) *r = s->pendRow;
        return MSBD_NC_DO_OPEN_CHILD;
    }
    if (s->inCol >= 0 && dt > 0.0) {
        MSBDNCCol *c = &s->col[s->inCol];
        int d = MSBDNCScrollDir(c, s->lastY);
        if (d) {
            double maxS = c->contentH - c->frame.h;
            c->scroll = MSBDNCClamp(c->scroll + d * kMSBDNCScrollSpeed * c->rowH * dt, 0.0, maxS);
            return MSBD_NC_DO_SCROLLED;
        }
    }
    return MSBD_NC_DO_NOTHING;
}
// A release at (x, y): what it drops into. *k / *r: the column (and row) whose folder takes it.
static inline int MSBDNCTarget(const MSBDNC *s, double x, double y, int *k, int *r) {
    if (k) *k = -1;
    if (r) *r = -1;
    if (s->state == MSBD_NC_IDLE) return MSBD_NC_DROP_NOT_OURS;
    int col = -1, row = -1, hit = MSBDNCHit(s, x, y, &col, &row);
    if (hit == MSBD_NC_HIT_ANCHOR) return MSBD_NC_DROP_ANCHOR;
    if (hit != MSBD_NC_HIT_COL) return MSBD_NC_DROP_NOT_OURS;
    const MSBDNCCol *c = &s->col[col];
    if (k) *k = col;
    if (c->files) return MSBD_NC_DROP_COLUMN;
    if (s->hotCol == col && s->hotRow >= 0) row = s->hotRow;   // (the lit row is the one it goes into: the triangle may keep it lit under another)
    int kind = MSBDNCKind(c, row);
    if (row < 0 || kind == MSBD_NC_ROW_FILE || kind == MSBD_NC_ROW_MORE) return MSBD_NC_DROP_COLUMN;
    if (kind == MSBD_NC_ROW_OFF) return MSBD_NC_DROP_REFUSED;
    if (r) *r = row;
    return MSBD_NC_DROP_ROW;
}
// How a row looks: 2 = lit (accent blue, white text), 1 = on the open path (a muted fill), 0 = plain, -1 = dimmed.
static inline int MSBDNCRowLook(const MSBDNC *s, int k, int r) {
    if (k < 0 || k >= s->depth) return 0;
    int kind = MSBDNCKind(&s->col[k], r);
    if (kind == MSBD_NC_ROW_OFF) return -1;
    if (s->hotCol == k && s->hotRow == r) return 2;
    if (s->col[k].openRow == r && k + 1 < s->depth) return 1;
    return 0;
}
// The files column's slot: lit while the point is in that column.
static inline int MSBDNCSlotLit(const MSBDNC *s, int k) { return k >= 0 && k < s->depth && s->col[k].files && s->inCol == k; }

// ---- the listing's bounds (261c) ----
// A column's last row (MSBD_NC_ROW_MORE) and what it says: none; "N more" (total - shown, of a folder read in full: "N more folders" in a column
// of subfolders); "More items" (the folder was read only up to MSBD_NC_LIST_MAX items: no count, and a files column shows no files then -- the
// newest of a part are not the folder's newest); "Empty" (a files column of an empty folder).
enum { MSBD_NC_MORE_NONE = 0, MSBD_NC_MORE_COUNT = 1, MSBD_NC_MORE_ITEMS = 2, MSBD_NC_MORE_EMPTY = 3 };
static inline int MSBDNCMoreRow(int files, int readInPart, unsigned long shown, unsigned long total) {
    if (readInPart) return MSBD_NC_MORE_ITEMS;
    if (total > shown) return MSBD_NC_MORE_COUNT;
    return files && !total ? MSBD_NC_MORE_EMPTY : MSBD_NC_MORE_NONE;
}
// The n largest values seen so far, largest first, kept in one pass by a fixed-size insert (no list of them all, no sort): the newest files of a
// folder while it is read (v = the date), the longest names of a column for its width (v = the length). v[] and id[] hold *have entries, n at
// most; equal values keep their order of arrival. Returns where x went (the caller mirrors its own list there), or -1: not among the n largest.
static inline int MSBDNCKeepTop(double *v, int *id, int *have, int n, double x, int xid) {
    if (n <= 0 || *have < 0) return -1;
    int i = *have < n ? *have : n;
    while (i > 0 && v[i - 1] < x) i--;
    if (i >= n) return -1;
    for (int j = (*have < n ? *have : n - 1); j > i; j--) { v[j] = v[j - 1]; id[j] = id[j - 1]; }
    v[i] = x; id[i] = xid;
    if (*have < n) (*have)++;
    return i;
}
#endif
