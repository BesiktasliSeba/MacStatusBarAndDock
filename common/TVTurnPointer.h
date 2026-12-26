// TVTurnPointer.h -- the pointer while an extended display stands turned (TVRotation.h), iPadOS 16 to 18. iPadOS lays the hand's motion on the display's
// panel as the panel stands in the ground: on a turned one, right moves the arrow up. Everything here is worked out in the desktop's own upright points
// and in the iPad's as it is held; pointeruid (statusbar/macpointer/MPTurn.h) is the only one that asks and the only one that puts the pointer. Two ways:
//   1  a small program (tvpointerhelper/main.c) sends, beside each motion of a mouse or trackpad, what is missing to the turned one; iPadOS adds the two up
//      before it moves its pointer, so its own pointer is right by itself;
//   0  while that program does not run (not started yet, ended, given up): iPadOS moves its pointer its own way, and after each event it is put where the
//      hand wants it. Apps hear of the unturned place first then, and a swipe does not glide.
// On both, which display the pointer is on is PointerCross.h's rule: iPadOS is told of a display out of the iPad's reach, as it would cross over at the
// panel's edges and not at the picture's -- but only once pointeruid's part has shown that it has the pointer in hand (MSBD_TURN_HERE). Nothing of this
// runs, and no word is set, while no extended display is turned.
//
// Pure C, no state of its own: tools/test-tvturnpointer.sh runs these very functions on the Mac.
#pragma once
#include <math.h>
#include <stdint.h>
#include "PointerCross.h"
#include "TVRotation.h"

#ifndef MSBD_TURN_PLAN   // (the Mac tests have names of their own)
#define MSBD_TURN_PLAN "com.besiktasliseba.macpointer.turnplan"   // SpringBoard: the turned display, where it stands (posted after the next one)
#define MSBD_TURN_PAD  "com.besiktasliseba.macpointer.turnpad"    // SpringBoard: the iPad as it is held
#define MSBD_TURN_HAND "com.besiktasliseba.macpointer.turnhand"   // pointeruid: the turn while the pointer is on the turned display, 0 elsewhere (way 1's program listens)
#define MSBD_TURN_HOST "com.besiktasliseba.macpointer.turnhost"   // SpringBoard: its pid (a word outlives the program that said it: without it no display is turned)
#define MSBD_TURN_HERE "com.besiktasliseba.macpointer.turnhere"   // pointeruid: its pid once its part has taken an event of the pointer's, 0 when it cannot
#define MSBD_TURN_RUN  "com.besiktasliseba.macpointer.turnrun"    // SpringBoard: its pid while way 1's program is wanted, else 0 (the root helper starts and ends it)
#define MSBD_TURN_BEAT "com.besiktasliseba.macpointer.turnbeat"   // pointeruid: when iPadOS last moved the pointer for a picture of the turned display, and how often it does
#define MSBD_TURN_LIVE "com.besiktasliseba.macpointer.turnlive"   // way 1's program: its pid while it turns the motion; 0 by the root helper when it has ended
#endif

typedef struct {
    int on;
    int turn;              // the display's quarter turns (1 to 3)
    int way;               // 0 or 1, above
    int padTurn;           // quarter turns of the iPad's interface against its upright space, as PointerCarry.h has them
    MSBDCrossPlan cross;   // tvW, tvH: the desktop in points, upright; padW, padH: the iPad as it is held
} MSBDTurnPlan;

static inline uint64_t MSBDTurnBits(double v, int bits, int at) { double m = (double)((1ull << bits) - 1); return (uint64_t)(v < 0 ? 0 : v > m ? m : v + 0.5) << at; }
static inline double MSBDTurnField(uint64_t w, int bits, int at) { return (double)((w >> at) & ((1ull << bits) - 1)); }
#define MSBD_TURN_OFFSET 16384   // (the offset may be to the left or above: said as offset + this)
static inline uint64_t MSBDTurnPlanWord(const MSBDTurnPlan *p) {
    if (!p->on || !p->turn) return 0;
    return 1 | MSBDTurnBits(p->cross.tvW, 13, 1) | MSBDTurnBits(p->cross.tvH, 13, 14) | MSBDTurnBits(p->cross.side, 2, 27) | MSBDTurnBits(p->turn, 2, 29)
         | MSBDTurnBits(p->way, 1, 31) | MSBDTurnBits(p->padTurn, 2, 32) | MSBDTurnBits(p->cross.offset + MSBD_TURN_OFFSET, 15, 34);
}
static inline uint64_t MSBDTurnPadWord(const MSBDTurnPlan *p) { return MSBDTurnBits(p->cross.padW, 12, 0) | MSBDTurnBits(p->cross.padH, 12, 12) | MSBDTurnBits(p->cross.padCorner, 6, 24); }
static inline MSBDTurnPlan MSBDTurnPlanOf(uint64_t w, uint64_t pad) {
    MSBDTurnPlan p = { 0 };
    p.cross.tvW = MSBDTurnField(w, 13, 1); p.cross.tvH = MSBDTurnField(w, 13, 14); p.cross.side = (int)MSBDTurnField(w, 2, 27);
    p.turn = (int)MSBDTurnField(w, 2, 29); p.way = (int)MSBDTurnField(w, 1, 31); p.padTurn = (int)MSBDTurnField(w, 2, 32);
    p.cross.placed = 1; p.cross.offset = MSBDTurnField(w, 15, 34) - MSBD_TURN_OFFSET;
    p.cross.padW = MSBDTurnField(pad, 12, 0); p.cross.padH = MSBDTurnField(pad, 12, 12); p.cross.padCorner = MSBDTurnField(pad, 6, 24);
    p.on = (w & 1) && p.turn && p.cross.tvW >= 1 && p.cross.tvH >= 1 && p.cross.padW >= 1 && p.cross.padH >= 1;
    return p;
}

// The iPad's own upright points (its events have their place in them) and as it is held.
static inline MSBDTVPt MSBDTurnHeld(const MSBDTurnPlan *p, double x, double y) {
    double w = p->cross.padW, h = p->cross.padH; MSBDTVPt q = { x, y };
    if (p->padTurn == 1) { q.x = y; q.y = h - x; } else if (p->padTurn == 2) { q.x = w - x; q.y = h - y; } else if (p->padTurn == 3) { q.x = w - y; q.y = x; }
    return q;
}
static inline MSBDTVPt MSBDTurnUpright(const MSBDTurnPlan *p, double hx, double hy) {
    double w = p->cross.padW, h = p->cross.padH; MSBDTVPt q = { hx, hy };
    if (p->padTurn == 1) { q.x = h - hy; q.y = hx; } else if (p->padTurn == 2) { q.x = w - hx; q.y = h - hy; } else if (p->padTurn == 3) { q.x = hy; q.y = w - hx; }
    return q;
}

// ---- from event to event ----
#define MSBD_TURN_SEEN 8
#define MSBD_TURN_GO_SECONDS 0.1   // a crossing iPadOS has not made by then did not happen: the pointer goes on where it is
typedef struct {
    MSBDTurnPlan plan;
    MSBDCrossPoint at;                                     // where the hand has the pointer: upright points of its display, the iPad's as held
    int known;                                             // at least one event since the plan came
    int going; double since;                               // put on the other display, iPadOS still speaks of the old one
    MSBDTVPt seen[MSBD_TURN_SEEN]; unsigned count;         // way 0: the places iPadOS may still speak of (its own unturned ones, our last puts)
    double lo[2], hi[2];                                   // how far iPadOS's pointer goes on the turned display (x, y; learned: MSBDTurnShort)
    double shortAt[2]; int shortUp[2]; MSBDTVPt last;      // where it stopped short the last time, at which end; way 1: its last place
} MSBDTurn;
enum { MSBDTurnPut = 1,       // put iPadOS's pointer to `at`
       MSBDTurnPlace = 2,     // this event's place is `at` for the one who draws the arrow, whatever iPadOS wrote in it
       MSBDTurnCrossed = 4, MSBDTurnLanded = 8, MSBDTurnFailed = 16 };

static inline void MSBDTurnNote(MSBDTurn *s, double x, double y) { MSBDTVPt p = { x, y }; s->seen[s->count++ % MSBD_TURN_SEEN] = p; }
static inline int MSBDTurnKnows(const MSBDTurn *s, double x, double y) {
    for (unsigned i = 0; i < MSBD_TURN_SEEN && i < s->count; i++) if (fabs(s->seen[i].x - x) < 0.6 && fabs(s->seen[i].y - y) < 0.6) return 1;
    return 0;
}
// How far iPadOS's pointer goes on the turned display: all of it, unless iPadOS keeps it off an outer strip (a TV drawn smaller than its panel). Then its
// edge is where it stops: `got` on this axis though more was asked, twice at the same place and near that end. A pointer seen past it: all of it again.
static inline void MSBDTurnReachAll(MSBDTurn *s) {
    s->lo[0] = s->lo[1] = 0; s->hi[0] = s->plan.cross.tvW; s->hi[1] = s->plan.cross.tvH; s->shortAt[0] = s->shortAt[1] = -1e9; s->shortUp[0] = s->shortUp[1] = 0;
}
static inline void MSBDTurnShort(MSBDTurn *s, int axis, double got, int up) {
    double size = axis ? s->plan.cross.tvH : s->plan.cross.tvW;
    if (up ? got < 0.8 * size || got > size - 1.5 : got > 0.2 * size || got < 1.5) return;
    if (fabs(got - s->shortAt[axis]) < 0.05 && s->shortUp[axis] == up) (up ? s->hi : s->lo)[axis] = got;
    s->shortAt[axis] = got; s->shortUp[axis] = up;
}
static inline void MSBDTurnPast(MSBDTurn *s, double x, double y) {
    double v[2] = { x, y }, size[2] = { s->plan.cross.tvW, s->plan.cross.tvH };
    for (int i = 0; i < 2; i++) { if (v[i] > s->hi[i] + 1) s->hi[i] = size[i]; if (v[i] < s->lo[i] - 1) s->lo[i] = 0; }
}
// A place to put the pointer: inside its display (a display's last point is past it for iPadOS).
static inline MSBDCrossPoint MSBDTurnInside(const MSBDTurn *s, MSBDCrossPoint at) {
    int tv = at.on == MSBDCrossTV; const MSBDCrossPlan *p = &s->plan.cross;
    at.x = MSBDCrossClamp(at.x, tv ? s->lo[0] : 0, tv ? fmin(s->hi[0], p->tvW - 0.5) : p->padW - 0.5);
    at.y = MSBDCrossClamp(at.y, tv ? s->lo[1] : 0, tv ? fmin(s->hi[1], p->tvH - 0.5) : p->padH - 0.5);
    return at;
}
// The next point (MSBDCrossStep): from where iPadOS's pointer cannot go further, the motion goes on from the display's own edge.
static inline MSBDCrossPoint MSBDTurnStep(const MSBDTurn *s, MSBDCrossPoint at, double dx, double dy) {
    const MSBDCrossPlan *p = &s->plan.cross; int tv = at.on == MSBDCrossTV;
    if (tv) {
        if (dx > 0 && at.x > s->hi[0] - 1.5) at.x += p->tvW - s->hi[0]; else if (dx < 0 && at.x < s->lo[0] + 1.5) at.x -= s->lo[0];
        if (dy > 0 && at.y > s->hi[1] - 1.5) at.y += p->tvH - s->hi[1]; else if (dy < 0 && at.y < s->lo[1] + 1.5) at.y -= s->lo[1];
    }
    MSBDCrossPoint n = MSBDCrossStep(p, at, dx, dy, 0);
    if (n.on == MSBDCrossTV) { n.x = MSBDCrossClamp(n.x, s->lo[0], s->hi[0]); n.y = MSBDCrossClamp(n.y, s->lo[1], s->hi[1]); }
    return n;
}
static inline void MSBDTurnForget(MSBDTurn *s) { s->known = s->going = 0; s->count = 0; }
// Another plan: the display turned, another size, the iPad held another way. Where the pointer is then, the next event says.
// Only the iPad turned with the pointer at rest or moving on the display: nothing changed for it there (678: forgotten, the motion was no longer turned until
// the pointer's next word, and the arrow shot off sideways).
static inline void MSBDTurnSetPlan(MSBDTurn *s, MSBDTurnPlan p) {
    int stays = s->known && !s->going && s->at.on == MSBDCrossTV && s->plan.on && p.on && p.turn == s->plan.turn
        && p.cross.tvW == s->plan.cross.tvW && p.cross.tvH == s->plan.cross.tvH;
    s->plan = p;
    if (stays) return;   // (a plan comes with way 0; which way it goes is said after it, MSBDTurnSetWay)
    MSBDTurnForget(s); MSBDTurnReachAll(s);
}
// Way 1's program came or went, in the middle of a drag too: the pointer goes on from where it is.
static inline void MSBDTurnSetWay(MSBDTurn *s, int way) {
    if (s->plan.way == way) return;
    s->plan.way = way; s->count = 0; if (s->known && s->at.on == MSBDCrossTV) MSBDTurnNote(s, s->at.x, s->at.y);
}
// iPadOS's own pointer (the iPad; the turned display on way 1): right where iPadOS has it, except at an edge, where iPadOS stops it and the motion goes on.
static inline MSBDCrossPoint MSBDTurnFollow(MSBDTurn *s, MSBDCrossPoint real, double dx, double dy) {
    const MSBDCrossPlan *p = &s->plan.cross; MSBDCrossPoint at = s->at; int tv = real.on == MSBDCrossTV;
    if (tv) {
        MSBDTurnPast(s, real.x, real.y);
        if (fabs(dx) >= 1 && fabs(real.x - s->last.x) < 0.05) MSBDTurnShort(s, 0, real.x, dx > 0);
        if (fabs(dy) >= 1 && fabs(real.y - s->last.y) < 0.05) MSBDTurnShort(s, 1, real.y, dy > 0);
    }
    double x0 = tv ? s->lo[0] : 0, x1 = tv ? s->hi[0] : p->padW, y0 = tv ? s->lo[1] : 0, y1 = tv ? s->hi[1] : p->padH, r = !tv && p->padCorner > 1.5 ? p->padCorner : 1.5;
    int ex = real.x < x0 + 1.5 || real.x > x1 - 1.5, ey = real.y < y0 + 1.5 || real.y > y1 - 1.5;
    int corner = (real.x < x0 + r || real.x > x1 - r) && (real.y < y0 + r || real.y > y1 - r);
    if (!ex && !ey && !corner) return real;
    if (hypot(at.x + dx - real.x, at.y + dy - real.y) > hypot(dx, dy) + 2) return real;   // (iPadOS brought it here by itself, a glide or a put: its next motion counts)
    MSBDCrossPoint n = MSBDTurnStep(s, at, dx, dy);
    if (n.on == real.on) { if (!ex) n.x = real.x; if (!ey) n.y = real.y; }                // (along the edge iPadOS's own place holds)
    return n;
}
// One event: iPadOS has the pointer on display `on` at x, y (upright there, as held on the iPad) after the hand moved it by dx, dy (right is right for the
// hand; 0, 0: a button, a wheel, a put, a glide). t: seconds.
static inline int MSBDTurnEvent(MSBDTurn *s, int on, double x, double y, double dx, double dy, double t) {
    const MSBDTurnPlan *p = &s->plan;
    if (!p->on) return 0;
    MSBDCrossPoint real = { on, x, y };
    int moved = dx != 0 || dy != 0, did = 0;
    if (!s->known) { s->known = 1; s->at = real; s->last.x = x; s->last.y = y; MSBDTurnNote(s, x, y); return 0; }
    if (s->going) {
        if (on == s->at.on) { s->going = 0; did = MSBDTurnLanded; if (on == MSBDCrossPad || p->way) { s->at = real; return did; } }
        else if (t - s->since > MSBD_TURN_GO_SECONDS) { s->going = 0; s->at = real; return MSBDTurnFailed; }
        else {   // (the hand goes on meanwhile: the same put with its latest place)
            if (moved) { s->at = MSBDTurnInside(s, MSBDCrossStep(&p->cross, s->at, dx, dy, 1)); if (s->at.on == MSBDCrossTV) MSBDTurnNote(s, s->at.x, s->at.y); return MSBDTurnPut; }
            return 0;
        }
    }
    if (on != s->at.on) { s->at = real; s->count = 0; MSBDTurnNote(s, x, y); return did; }   // (someone else brought it over)
    MSBDCrossPoint n;
    if (on == MSBDCrossTV && !p->way) {
        if (!moved) {   // (a glide or another program's put holds; what we know of is late news)
            if (MSBDTurnKnows(s, x, y)) return did | MSBDTurnPlace;
            MSBDTurnPast(s, x, y);
            if (fabs(s->at.x - x) > 0.6 && fabs(s->at.y - y) < 0.6) MSBDTurnShort(s, 0, x, s->at.x > x);   // (our own put, stopped short of its place)
            if (fabs(s->at.y - y) > 0.6 && fabs(s->at.x - x) < 0.6) MSBDTurnShort(s, 1, y, s->at.y > y);
            s->at = real; return did;
        }
        MSBDTurnNote(s, x, y);
        n = MSBDTurnStep(s, s->at, dx, dy);
        did |= MSBDTurnPut | MSBDTurnPlace;
    } else { n = moved ? MSBDTurnFollow(s, real, dx, dy) : real; s->last.x = x; s->last.y = y; }
    if (n.on != on) {
        s->going = 1; s->since = t; s->count = 0; s->at = MSBDTurnInside(s, n);
        if (s->at.on == MSBDCrossTV) MSBDTurnNote(s, s->at.x, s->at.y);
        return MSBDTurnPut | MSBDTurnCrossed;
    }
    s->at = n;
    if (did & MSBDTurnPut) { s->at = MSBDTurnInside(s, n); MSBDTurnNote(s, s->at.x, s->at.y); }
    return did;
}
// The turn way 1's program lays on the motion now: the pointer's display from the moment we send it there, not from the first event that comes back.
static inline int MSBDTurnHandNow(const MSBDTurn *s) { return s->plan.on && s->plan.way && s->known && s->at.on == MSBDCrossTV ? s->plan.turn : 0; }

// Whether pointeruid's part has the pointer in hand: from the first event whose display it knows. Not when it knows none for a while, or when three
// crossings in a row were never made. While it has not, iPadOS keeps its own way over: a quarter turn wrong, but the pointer is never held on one display.
typedef struct { int here, lost, fails; } MSBDTurnSure;
static inline int MSBDTurnSureNow(MSBDTurnSure *h, int known, int did) {   // (1: `here` changed)
    int was = h->here;
    if (!known) { if (++h->lost >= 30) h->here = 0; return h->here != was; }
    h->lost = 0;
    if (did & MSBDTurnFailed) h->fails++; else if (did & MSBDTurnLanded) h->fails = 0;
    h->here = h->fails < 3;
    return h->here != was;
}

// ---- way 1's program ----
// The mouse's own event always goes on as it is; what the program sends beside it comes by here too and has to be left alone. Its own are known by
// their time, whatever iPadOS made of them on the way: one time is answered once, however often another program gives such an event back. It never sends more
// than it was given: when its own no longer come back, or come back as new ones (each would be turned again, larger every time), it ends (way 0 goes on).
#define MSBD_TURN_OWN 16
#define MSBD_TURN_OUT 64
#define MSBD_TURN_ROUND 4
typedef struct { uint64_t own[MSBD_TURN_OWN]; unsigned n, back; MSBDTVPt last; int round; } MSBDTurnOwn;
static inline void MSBDTurnOwnSent(MSBDTurnOwn *o, uint64_t t, MSBDTVPt what) { o->own[o->n++ % MSBD_TURN_OWN] = t; o->last = what; }
static inline int MSBDTurnOwnIs(MSBDTurnOwn *o, uint64_t t) {
    for (unsigned i = 0; i < MSBD_TURN_OWN && i < o->n; i++) if (t && o->own[i] == t) { o->back = o->n; return 1; }
    return 0;
}
static inline int MSBDTurnOwnGone(const MSBDTurnOwn *o) { return o->n - o->back > MSBD_TURN_OUT; }
static inline int MSBDTurnOwnRound(MSBDTurnOwn *o, MSBDTVPt d) {   // (a motion with a new time that is just what was sent last, and the next one again: no hand does that)
    o->round = (d.x != 0 || d.y != 0) && fabs(d.x - o->last.x) < 0.01 && fabs(d.y - o->last.y) < 0.01 ? o->round + 1 : 0;
    return o->round >= MSBD_TURN_ROUND;
}
// Which mice the program has: what is a mouse or a pointer first (its primary usage), so that no keyboard ever comes by. iPadOS takes every device that has one
// among its uses, a keyboard with a touchpad in the same device too; with such a one connected the program ends, and way 0 has all of them.
#define MSBD_TURN_RC_OTHER 7   // (its exit code then: not started again until SpringBoard asks anew)
static inline int MSBDTurnUseIsMouse(long page, long use) { return page == 1 && (use == 2 || use == 1); }
// Both parts of a motion have to be in the same picture. iPadOS adds up what has come and moves the pointer once a picture; the mouse's own motion and what is
// sent beside it come about 0.1 ms after one another, and when a picture starts in between, the arrow is off by that motion until the next one (16.6, measured:
// 3 pictures of 110). pointeruid sees by the events when pictures start; the program lets a motion that would fall on a start wait past it. Times in ns.
#define MSBD_TURN_BEFORE 400000u
#define MSBD_TURN_AFTER  150000u
typedef struct { uint64_t last; double was, every; } MSBDTurnBeat;
static inline uint64_t MSBDTurnBeatAt(MSBDTurnBeat *b, uint64_t at) {   // (one picture's event, made at `at`; the word for the program, 0 = nothing new)
    double d = b->last && at > b->last ? (double)(at - b->last) : 0, was = b->was; b->last = at; b->was = d;
    if (d < 3e6 || d > 5e7) { b->was = 0; return 0; }   // (a pause; a click, which iPadOS hands on at once)
    double n = b->every > 0 ? floor(d / b->every + 0.5) : 0;
    if (n >= 1 && fabs(d - n * b->every) < 0.03 * b->every) b->every += (d / n - b->every) / 16;
    else { if (was > 0 && fabs(d - was) < 0.03 * was) b->every = (d + was) / 2; return 0; }   // (twice the same: that is how often)
    return (at & ((1ull << 38) - 1)) << 26 | (uint64_t)(b->every + 0.5);
}
static inline uint64_t MSBDTurnWait(uint64_t word, uint64_t now) {   // (how long a motion that is here now has to wait)
    uint64_t every = word & ((1ull << 26) - 1), since = (now - (word >> 26)) & ((1ull << 38) - 1);
    if (!every || since > 6 * every) return 0;   // (nothing known, or too long ago to tell)
    uint64_t gone = since % every, left = every - gone;
    return left < MSBD_TURN_BEFORE ? left + MSBD_TURN_AFTER : gone < MSBD_TURN_AFTER ? MSBD_TURN_AFTER - gone : 0;
}
// The root helper starts it again when it ended by itself, a few times a minute at most.
#define MSBD_TURN_JOB_TRIES 4
#define MSBD_TURN_JOB_SPAN 60.0
typedef struct { int n; double first; } MSBDTurnJob;
static inline int MSBDTurnJobMay(MSBDTurnJob *j, double now) { if (!j->n || now - j->first > MSBD_TURN_JOB_SPAN) { j->n = 0; j->first = now; } return j->n < MSBD_TURN_JOB_TRIES ? ++j->n : 0; }
static inline void MSBDTurnJobNoMore(MSBDTurnJob *j, double now) { j->n = MSBD_TURN_JOB_TRIES; j->first = now; }
