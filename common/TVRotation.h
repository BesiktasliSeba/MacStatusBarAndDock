// TVRotation.h: an external display that stands upright (Settings > Displays > Rotation: Standard, 90, 180, 270 degrees). The display itself keeps
// sending its own w x h pixels; the desktop is laid out in the turned space and each of its root windows is turned back into the panel by one
// transform. One rule for SpringBoard and Settings. Plain C, no state: tools/test-tvrotation.sh runs these very functions on the Mac.
//
// The sizes keep their stored values (TVDesktopScale.h: 1280, 1920, 2560): the number is the desktop's LONG side, so a choice made lying down is the
// same size of text standing up. Everything that asks for "the display's pixels" for a scale or the pointer's speed asks for the long side too:
// turning a display changes neither.
#ifndef MSBD_TV_ROTATION_H
#define MSBD_TV_ROTATION_H
#include "TVDesktopScale.h"

// The build's lab switch for iPadOS 15's desktop and for a mirrored display: there Rotation is compiled into debug builds only, until an iPad has shown it
// right. A release build has no row for them, no way to ask for it, and builds every desktop with 0 turns.
#ifndef MSBD_TV_ROTATION
#if DEBUG
#define MSBD_TV_ROTATION 1
#else
#define MSBD_TV_ROTATION 0
#endif
#endif
// An extended display on iPadOS 16 to 18 (statusbar/TVTurn.h, statusbar/macpointer/MPTurn.h): in every build.
#ifndef MSBD_TV_TURN
#define MSBD_TV_TURN 1
#endif

#define MSBD_TV_TURNS_KEY "ext15Rotation"   // { a display's identifier: quarter turns, 0 to 3 }; missing or damaged = 0
#define MSBD_TV_MIRROR_TURN_KEY "mirrorTurn"   // (displays domain, part disp: the same for a display that mirrors the iPad, iPadOS 16 and later)
#define MSBD_TV_TURN_SECONDS 15             // without an answer the display goes back to how it was

// iPadOS 16 to 18 (statusbar/TVTurn.h): the display keeps its own desktop there, so each turn is that display's own setting (displays domain, part disp).
#define MSBD_TV_TURN_KEY "turn"             // kept: quarter turns; written only by the answer Keep, so a crash or a pulled cable leaves the old one
#define MSBD_TV_TURN_ASK_KEY "turnRequest"  // Settings asks SpringBoard for a turn; SpringBoard takes the key away again
#define MSBD_TV_TURN_TRY_KEY "turnTry"      // { turn, at }: on trial while the question stands, for the page's row; older than the question = nothing

typedef struct { double x, y; } MSBDTVPt;
typedef struct { double a, b, c, d, tx, ty; } MSBDTVMatrix;   // as CGAffineTransform: x' = a x + c y + tx, y' = b x + d y + ty

// `turn`: quarter turns clockwise of the picture on the panel. 1 = the desktop's top edge lies along the panel's right edge.
static inline int MSBDTVTurnOf(long stored) { return stored >= 1 && stored <= 3 ? (int)stored : 0; }
static inline int MSBDTVUpright(int turn) { return turn == 1 || turn == 3; }
static inline double MSBDTVLong(double w, double h) { return w > h ? w : h; }
// The turned space of a panel of w x h (pixels or points).
static inline void MSBDTVTurned(int turn, double w, double h, double *tw, double *th) { *tw = MSBDTVUpright(turn) ? h : w; *th = MSBDTVUpright(turn) ? w : h; }
// The desktop in points on a panel of w x h pixels; chosen: the stored size, 0 = none.
static inline void MSBDTVTurnedDesk(int turn, double w, double h, int chosen, double *dw, double *dh) {
    double s = MSBDTVScale(MSBDTVLong(w, h), MSBDTVPoints(MSBDTVLong(w, h), chosen));
    MSBDTVTurned(turn, w / s, h / s, dw, dh);
}
// A point of the desktop (points, scale s = pixels for one point) on the panel (pixels), and the way back (a screenshot, a hit from the panel).
static inline MSBDTVPt MSBDTVToPanel(int turn, double w, double h, double s, MSBDTVPt p) {
    double x = p.x * s, y = p.y * s;
    MSBDTVPt q = { x, y };
    if (turn == 1) { q.x = w - y; q.y = x; }
    else if (turn == 2) { q.x = w - x; q.y = h - y; }
    else if (turn == 3) { q.x = y; q.y = h - x; }
    return q;
}
static inline MSBDTVPt MSBDTVFromPanel(int turn, double w, double h, double s, MSBDTVPt q) {
    MSBDTVPt p = { q.x, q.y };
    if (turn == 1) { p.x = q.y; p.y = w - q.x; }
    else if (turn == 2) { p.x = w - q.x; p.y = h - q.y; }
    else if (turn == 3) { p.x = h - q.y; p.y = q.x; }
    p.x /= s; p.y /= s;
    return p;
}
// The same as one transform about the middle, for a root layer whose bounds are the turned desk and whose position is the panel's middle.
static inline MSBDTVMatrix MSBDTVTurnMatrix(int turn, double s) {
    MSBDTVMatrix m = { s, 0, 0, s, 0, 0 };
    if (turn == 1) { m.a = 0; m.b = s; m.c = -s; m.d = 0; }
    else if (turn == 2) { m.a = -s; m.d = -s; }
    else if (turn == 3) { m.a = 0; m.b = -s; m.c = s; m.d = 0; }
    return m;
}
// iPadOS 16 to 18: SpringBoard is told a display of the turned size (its rendering space r = x, y, w, h in pixels, inset when the display is overscanned),
// while the panel stays as it is. The root layer of each of its windows then gets this on top of its scale: turned about its middle, and the middle put
// where the panel's own rendering space has it. swapped: r as SpringBoard was told, so the panel's space is the same one with both axes exchanged.
static inline void MSBDTVSwapped(int turn, double *x, double *y, double *w, double *h) {
    if (!MSBDTVUpright(turn)) return;
    double t = *x; *x = *y; *y = t; t = *w; *w = *h; *h = t;
}
static inline MSBDTVMatrix MSBDTVRootMatrix(int turn, double x, double y, double w, double h) {
    MSBDTVMatrix m = MSBDTVTurnMatrix(turn, 1);
    double mx = x + w / 2, my = y + h / 2, px = x, py = y, pw = w, ph = h;
    MSBDTVSwapped(turn, &px, &py, &pw, &ph);
    m.tx = px + pw / 2 - mx; m.ty = py + ph / 2 - my;
    return m;
}
// iPadOS 16 to 18 take every display that is not the iPad's own for a lying one when they make room for windows: the longer side becomes the width. Is this room
// (w x h) that lying one of a display turned upright, whose desktop is dw x dh?
static inline int MSBDTVRoomLies(int turn, double dw, double dh, double w, double h) {
    double a = w - dh, b = h - dw; return MSBDTVUpright(turn) && dh > dw && w > h && a > -1 && a < 1 && b > -1 && b < 1;
}
// A motion of the hand in front of the turned display (right is the desktop's right) as the panel's own space has it, and back.
static inline MSBDTVPt MSBDTVMotionToPanel(int turn, MSBDTVPt d) {
    MSBDTVPt q = d;
    if (turn == 1) { q.x = -d.y; q.y = d.x; } else if (turn == 2) { q.x = -d.x; q.y = -d.y; } else if (turn == 3) { q.x = d.y; q.y = -d.x; }
    return q;
}
// What has to come beside the hand's own motion so that both together are the turned one.
static inline MSBDTVPt MSBDTVMotionBeside(int turn, MSBDTVPt d) { MSBDTVPt q = MSBDTVMotionToPanel(turn, d); q.x -= d.x; q.y -= d.y; return q; }
static inline MSBDTVPt MSBDTVMotionFromPanel(int turn, MSBDTVPt q) { return MSBDTVMotionToPanel(turn ? 4 - turn : 0, q); }
// What the page's row shows: the turn on trial while its question can still stand (a little longer: the two programs' clocks and one note), else the kept one.
static inline int MSBDTVTurnShown(int kept, int hasTry, int tried, double age) { return hasTry && age >= -2 && age < MSBD_TV_TURN_SECONDS + 3 ? tried : kept; }
// The display in points of the pointer's motion, for PointerCross.h's plan (tvW, tvH). The arrow lives in the turned space, so the motion itself is
// never turned: right is right for the one who looks at it.
static inline void MSBDTVTurnedMotion(int turn, double w, double h, double *mw, double *mh) {
    double g = MSBDTVPointerGain(MSBDTVLong(w, h));
    MSBDTVTurned(turn, w / g, h / g, mw, mh);
}
// The words of size i, standing or lying (as MSBDTVSizeTitle: 0 = not offered there).
static inline int MSBDTVTurnedTitle(int i, int turn, double w, double h, char *out, int n) {
    double l = MSBDTVLong(w, h), sh = w > h ? h : w; int points = MSBDTVSizeAt(i), first = -1, last = -1;
    if (!(sh >= 1) || !MSBDTVSizeOffered(l, points)) return 0;
    for (int j = 0; j < MSBD_TV_SIZE_COUNT; j++) if (MSBDTVSizeOffered(l, MSBDTVSizeAt(j))) { if (first < 0) first = j; last = j; }
    double other = round(points * sh / l), tw, th;
    MSBDTVTurned(turn, w > h ? points : other, w > h ? other : points, &tw, &th);
    snprintf(out, (size_t)n, "%s%.0f x %.0f%s", i == first ? "Larger Text (" : i == last ? "More Space (" : "", tw, th, i == first || i == last ? ")" : "");
    return 1;
}
// A window's place (fractions of the desktop) kept on this desktop before it was turned a quarter: its size in points and its middle stay, all of it on
// the desktop. was: the width in points then; dw, dh: the desktop now. 0: that was not this desktop lying the other way (MSBDTVFrameConvert's case).
static inline int MSBDTVFrameTurned(double *x, double *y, double *w, double *h, double was, double dw, double dh) {
    if (!(dw >= 1 && dh >= 1) || fabs(was - dh) >= 1 || fabs(dw - dh) < 1) return 0;
    double cx = *x + *w / 2, cy = *y + *h / 2, nw = fmin(*w * dh / dw, 0.98), nh = fmin(*h * dw / dh, 0.92);
    *x = fmax(0, fmin(1 - nw, cx - nw / 2)); *y = fmax(0, fmin(1 - nh, cy - nh / 2)); *w = nw; *h = nh;
    return 1;
}
// A mirrored display: iPadOS turns the copy by the way the iPad's interface stands (UIInterfaceOrientation: 1 up, 4, 2 and 3 a quarter further each) and
// fits it into the panel. The way to say so that the copy comes out `turn` quarters further; anything else than 1 to 4 is passed on as it is.
static inline long MSBDTVMirrorStands(long stands, int turn) {
    static const long ring[4] = { 1, 4, 2, 3 };
    for (int i = 0; i < 4; i++) if (ring[i] == stands) return ring[(i + turn) & 3];
    return stands;
}
// Which turn holds: `asked` was put on at 0 s, `was` before it; answer: 1 = Keep, -1 = Go Back, 0 = none yet. A display that was pulled out while the
// question stood counts as no answer.
static inline int MSBDTVTurnNow(int was, int asked, int answer, double secs, int connected) {
    if (answer > 0) return asked;
    return answer < 0 || !connected || !(secs < MSBD_TV_TURN_SECONDS) ? was : asked;
}
#endif
