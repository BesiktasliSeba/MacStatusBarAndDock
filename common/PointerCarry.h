// PointerCarry.h -- iPadOS 15, Extend to External Display (1.9.4, 459): iPadOS's own pointer program (pointeruid) carries the pointer on the external
// display as well. It gets every event of the pointer's first, on a thread with nothing else to do, with the motion iPadOS made of the finger's (its
// speed curve in it). So one place decides, at the event itself, which display the pointer is on (PointerCross.h) and moves the arrow there; SpringBoard
// only shows that layer on the display, draws the arrow's picture and does what lies under it. Nothing of this is in backboardd: the real pointer is put to
// the iPad's middle and held still by iPadOS's own calls while the pointer is on the display, and iPadOS lets go of it by itself when pointeruid ends.
//
// This file is the part without iPadOS in it: the words the two programs say to each other (Darwin notification states, 64 bits each) and the
// pointer's life from event to event. Pure C: tools/test-pointercross.sh runs these very functions on the Mac.
#pragma once
#include <stdint.h>
#include "PointerCross.h"

#define MSBD_CARRY_PLAN  "com.besiktasliseba.macpointer.tvplan"    // SpringBoard: the display, where it stands, what is shut (posted after the two below)
#define MSBD_CARRY_PAD   "com.besiktasliseba.macpointer.tvpad"     // SpringBoard: the iPad's size as it is held, the layer with the arrow's picture
#define MSBD_CARRY_ASK   "com.besiktasliseba.macpointer.tvask"     // SpringBoard: put the pointer there (the desktop built again, a finger on the iPad, a lock)
#define MSBD_CARRY_PLACE "com.besiktasliseba.macpointer.tvplace"   // pointeruid: where the pointer is
#define MSBD_CARRY_PUT   "com.besiktasliseba.macpointer.tvput"     // pointeruid: put iPadOS's pointer there, in the iPad's upright space (it may hold it, SpringBoard may move it)
#define MSBD_CARRY_LAYER "com.besiktasliseba.macpointer.tvlayer"   // pointeruid: its layer for the display (0: it is about to try), and its pid (a word outlives the program that said it)
#define MSBD_CARRY_FALLS 2   // pointeruid ended this often in a row with our part in it (MSBDCarryFallsNow): SpringBoard asks it no more, and it starts without that part
#define MSBD_CARRY_APART 120.0   // (s) ends closer together than this belong together, whatever they were
#define MSBD_CARRY_HOST  "com.besiktasliseba.macpointer.tvhost"    // SpringBoard: its pid (without it nobody would bring the pointer back)

// The ends in a row, with this one. The one before it counts when it was a crash (its report is there by now) or a moment ago. Every end since SpringBoard
// started counted up to 1.9.5: an update that starts pointeruid again, and iPadOS ending it for memory days later, took the pointer off the display.
static inline int MSBDCarryFallsNow(int falls, double lastAt, double now, int lastCrashed) {
    return 1 + (falls > 0 && (lastCrashed || now - lastAt < MSBD_CARRY_APART) ? falls : 0);
}

typedef struct {
    int on;                // a desktop is on the display and the way to it is open at all (not locked, not dark)
    MSBDCrossPlan cross;   // the two displays (PointerCross.h)
    int turn;              // quarter turns of the interface against the iPad's upright space: 0 upright, 1 home side right, 2 upside down, 3 home side left
    int gain;              // pixels of the display for one point of motion (MSBDTVPointerGain)
    int shutPad, shutTV;   // one of our menus is open on that display: the pointer stays on it
    int heldCrosses;       // 1: a held button makes no difference (Apple's rule); 0: the pointer stays on its display until the button is up
} MSBDCarryPlan;

static inline uint64_t MSBDCarryBits(double v, int bits, int at) { double m = (double)((1ull << bits) - 1); return (uint64_t)(v < 0 ? 0 : v > m ? m : v + 0.5) << at; }
static inline uint32_t MSBDCarryField(uint64_t w, int bits, int at) { return (uint32_t)((w >> at) & ((1ull << bits) - 1)); }
static inline uint64_t MSBDCarryPlanWord(const MSBDCarryPlan *p) {
    if (!p->on) return 0;
    return 1 | MSBDCarryBits(p->cross.tvW, 13, 1) | MSBDCarryBits(p->cross.tvH, 13, 14) | MSBDCarryBits(p->cross.side, 2, 27) | MSBDCarryBits(p->cross.along * 100, 7, 29)
         | MSBDCarryBits(p->turn, 2, 36) | MSBDCarryBits(p->gain, 3, 38) | MSBDCarryBits(p->shutPad, 1, 41) | MSBDCarryBits(p->shutTV, 1, 42)
         | MSBDCarryBits(p->heldCrosses, 1, 43) | MSBDCarryBits(p->cross.slack, 7, 44);
}
static inline uint64_t MSBDCarryPadWord(const MSBDCarryPlan *p, uint32_t art) {
    return (uint64_t)art | MSBDCarryBits(p->cross.padW, 12, 32) | MSBDCarryBits(p->cross.padH, 12, 44) | MSBDCarryBits(p->cross.padCorner, 6, 56);
}
// Both words back to a plan. Off when a size or the arrow's layer is missing: SpringBoard says the layer once it shows ours on the display, and before that
// the pointer would go where nobody sees it.
static inline MSBDCarryPlan MSBDCarryPlanOf(uint64_t plan, uint64_t pad) {
    MSBDCarryPlan p = { 0 };
    p.cross.tvW = MSBDCarryField(plan, 13, 1); p.cross.tvH = MSBDCarryField(plan, 13, 14); p.cross.side = (int)MSBDCarryField(plan, 2, 27);
    p.cross.along = MSBDCarryField(plan, 7, 29) / 100.0; p.turn = (int)MSBDCarryField(plan, 2, 36); p.gain = (int)MSBDCarryField(plan, 3, 38);
    p.shutPad = (int)MSBDCarryField(plan, 1, 41); p.shutTV = (int)MSBDCarryField(plan, 1, 42); p.heldCrosses = (int)MSBDCarryField(plan, 1, 43);
    p.cross.slack = MSBDCarryField(plan, 7, 44);
    p.cross.padW = MSBDCarryField(pad, 12, 32); p.cross.padH = MSBDCarryField(pad, 12, 44); p.cross.padCorner = MSBDCarryField(pad, 6, 56);
    p.on = (plan & 1) && (uint32_t)pad != 0 && p.cross.tvW > 0 && p.cross.tvH > 0 && p.cross.padW > 0 && p.cross.padH > 0 && p.gain > 0;
    return p;
}
// A place: 1/16 of a point is finer than a pixel of any display. `count` makes the same place said twice two words; `heard`: the count of SpringBoard's last
// wish that is in it already (a place said before that wish is old news to the one who wished).
static inline uint64_t MSBDCarryPlaceWord(MSBDCrossPoint at, unsigned count, unsigned heard) {
    return 1 | (uint64_t)(at.on == MSBDCrossTV) << 1 | MSBDCarryBits(at.x * 16, 16, 2) | MSBDCarryBits(at.y * 16, 16, 18) | (uint64_t)(count & 0xffff) << 34 | (uint64_t)(heard & 0xff) << 50;
}
static inline MSBDCrossPoint MSBDCarryPlaceOf(uint64_t w) {
    MSBDCrossPoint p = { (w >> 1) & 1 ? MSBDCrossTV : MSBDCrossPad, MSBDCarryField(w, 16, 2) / 16.0, MSBDCarryField(w, 16, 18) / 16.0 };
    return p;
}
static inline unsigned MSBDCarryCountOf(uint64_t w) { return MSBDCarryField(w, 16, 34); }
static inline unsigned MSBDCarryHeardOf(uint64_t w) { return MSBDCarryField(w, 8, 50); }
static inline uint64_t MSBDCarryLayerWord(uint32_t layer, int pid) { return (uint64_t)layer | (uint64_t)((uint32_t)pid & 0x7fffffff) << 32; }
static inline uint32_t MSBDCarryLayerOf(uint64_t w) { return (uint32_t)w; }
static inline int MSBDCarryPidOf(uint64_t w) { return (int)(w >> 32); }

// The iPad's upright space (the place of iPadOS's pointer is in it) and its interface as it is held (our rule is in it, and so is the motion in iPadOS's
// events: up is up for the hand however the iPad is held. Measured on 15.6.1 with the iPad on its side.)
static inline void MSBDCarryHeld(const MSBDCarryPlan *p, double x, double y, double *hx, double *hy) {   // (a place: upright -> as held)
    double w = p->cross.padW, h = p->cross.padH;
    switch (p->turn & 3) {
        case 1: *hx = y; *hy = h - x; break;
        case 2: *hx = w - x; *hy = h - y; break;
        case 3: *hx = w - y; *hy = x; break;
        default: *hx = x; *hy = y;
    }
}
static inline void MSBDCarryUpright(const MSBDCarryPlan *p, double hx, double hy, double *x, double *y) {   // (and back)
    double w = p->cross.padW, h = p->cross.padH;
    switch (p->turn & 3) {
        case 1: *x = h - hy; *y = hx; break;
        case 2: *x = w - hx; *y = h - hy; break;
        case 3: *x = hy; *y = w - hx; break;
        default: *x = hx; *y = hy;
    }
}
// Which of the four it is, from what one point to the right in the upright space becomes in the interface (SpringBoard asks UIKit for that).
static inline int MSBDCarryTurnOf(double rightX, double rightY) { return rightX > 0.5 ? 0 : rightY < -0.5 ? 1 : rightX < -0.5 ? 2 : 3; }

// ---- the pointer's life ----
typedef struct {
    MSBDCarryPlan plan;
    MSBDCrossPoint at;                  // where the pointer is
    int known;                          // (at least one event seen since the plan came)
    int landing; double landOff;        // back on the iPad, iPadOS's pointer is still on its way there; how far behind the hand it came in, for the log
    int parking;                        // on the display, iPadOS's pointer is still on its way to the iPad's middle, where it is held
    double since;                       // (when that began)
    double putX, putY;                  // where iPadOS's pointer is wanted (MSBDCarryPut), as held
    double hidX, hidY;                  // where it stands while it is out of sight, as held
    double vx, vy, last;                // its speed, points a second as held; the time of the last motion
    int fingers;
    int gliding; double wayX, wayY, rate, from, done;   // the glide after the finger lifts: its whole way, when it began, the share done
} MSBDCarry;
enum { MSBDCarryMoved = 1, MSBDCarryToTV = 2, MSBDCarryToPad = 4, MSBDCarryPut = 8, MSBDCarryLanded = 16, MSBDCarryGlides = 32, MSBDCarryHold = 64 };

static inline int MSBDCarryShut(const MSBDCarry *c, int down) {
    return (c->at.on == MSBDCrossTV ? c->plan.shutTV : c->plan.shutPad) || (down && !c->plan.heldCrosses);
}
static inline int MSBDCarryGo(MSBDCarry *c, MSBDCrossPoint to, double t) {   // (to another place; what that is for those who act on it)
    int was = c->at.on, did = 0;
    if (to.on == MSBDCrossPad) { c->putX = to.x; c->putY = to.y; } else { c->putX = c->plan.cross.padW / 2; c->putY = c->plan.cross.padH / 2; }
    if (to.on != was) {
        did = to.on == MSBDCrossTV ? MSBDCarryToTV | MSBDCarryPut : MSBDCarryToPad | MSBDCarryPut;
        c->landing = to.on == MSBDCrossPad; c->parking = to.on == MSBDCrossTV; c->since = t;
    } else if (to.x == c->at.x && to.y == c->at.y) return 0;
    c->at = to;
    return did | MSBDCarryMoved;
}
// Between two events, 2, 5, 10 and 25 ms after a crossing. iPadOS takes no put while it holds its pointer, and the hold ends a moment after we let go: a
// put that came too early is lost, so it is said again. In the end the crossing is over in any case: a hand that stopped right there sees its pointer.
static inline int MSBDCarryWait(MSBDCarry *c, double t) {
    if (!c->plan.on || (!c->landing && !c->parking)) return 0;
    if (t - c->since < 0.02) return MSBDCarryPut;
    if (c->landing) { c->landing = 0; return MSBDCarryLanded; }
    c->parking = 0; return MSBDCarryHold;
}
// A new plan. The pointer stays where it is; without a desktop on the display it is the iPad's. One that was still landing there has landed with it:
// nobody looks after it any more, and it would stay out of sight.
static inline int MSBDCarrySetPlan(MSBDCarry *c, MSBDCarryPlan p) {
    int was = c->at.on, lands = was == MSBDCrossPad && c->landing, turned = p.turn != c->plan.turn || p.cross.padW != c->plan.cross.padW || p.cross.padH != c->plan.cross.padH;
    c->plan = p;
    if (!p.on) {
        MSBDCrossPoint pad = { MSBDCrossPad, 0, 0 };
        c->at = pad; c->known = c->landing = c->parking = c->gliding = 0; c->vx = c->vy = c->last = 0;
        return was == MSBDCrossTV ? MSBDCarryToPad | MSBDCarryLanded : lands ? MSBDCarryLanded : 0;   // (let go, and shown where iPadOS has it)
    }
    c->at = MSBDCrossReplan(&p.cross, c->at);
    if (turned && was == MSBDCrossPad) { c->known = c->landing = 0; return lands ? MSBDCarryLanded : 0; }   // (the iPad turned: where the pointer is now, its next event says)
    return was == MSBDCrossTV ? MSBDCarryMoved : 0;
}
// SpringBoard wants the pointer at a place.
static inline int MSBDCarryAsk(MSBDCarry *c, MSBDCrossPoint to, double t) {
    if (!c->plan.on) return 0;
    c->gliding = 0; c->vx = c->vy = 0; c->known = 1;
    return MSBDCarryGo(c, MSBDCrossShown(&c->plan.cross, to), t) | (to.on == MSBDCrossPad ? MSBDCarryPut : 0);
}
// One event of iPadOS's pointer: its place after it (x, y; the iPad's upright space) and the motion in it (mx, my; as the iPad is held); when; is a button down; how
// many fingers are on the trackpad (0: a mouse); the glide's rate for its speed curve (MSBDGlideRate, or pointeruid's own number).
static inline int MSBDCarryEvent(MSBDCarry *c, double x, double y, double mx, double my, double t, int down, int fingers, double rate) {
    if (!c->plan.on) return 0;
    const MSBDCrossPlan *p = &c->plan.cross;
    double rx, ry; MSBDCarryHeld(&c->plan, x, y, &rx, &ry);
    int did = 0, moves = mx != 0 || my != 0, lifted = fingers < c->fingers, put = fingers > c->fingers;
    c->fingers = fingers;
    if (put) { c->gliding = 0; c->vx = c->vy = c->last = 0; }   // (a finger comes down: it stands, as Apple's does)
    if (c->gliding && !moves) return 0;                         // (the events our own puts make)
    c->gliding = 0;
    if (!c->known) { c->known = 1; if (c->at.on == MSBDCrossPad) { c->at.x = rx; c->at.y = ry; moves = 0; } }
    if (moves) {
        if (c->last > 0 && t > c->last) { c->vx = MSBDGlideSpeed(c->vx, mx, t - c->last); c->vy = MSBDGlideSpeed(c->vy, my, t - c->last); }
        c->last = t;
    }
    int shut = MSBDCarryShut(c, down);
    if (c->at.on == MSBDCrossTV) {
        // iPadOS's pointer goes to the iPad's middle first and is held there: held at the edge it left by, every push on the display would be one against that edge.
        if (c->parking) {
            int there = hypot(rx - p->padW / 2, ry - p->padH / 2) < (p->padW < p->padH ? p->padW : p->padH) / 4;
            if (there || t - c->since > 0.05) { c->parking = 0; did |= MSBDCarryHold; } else did |= MSBDCarryPut;
        }
        c->hidX = rx; c->hidY = ry;
        if (moves) did |= MSBDCarryGo(c, MSBDCrossStep(p, c->at, mx, my, shut), t);
    } else if (c->landing) {
        if (moves) did |= MSBDCarryGo(c, MSBDCrossStep(p, c->at, mx, my, shut), t);
        if (c->at.on == MSBDCrossPad) {
            // Did the put arrive? Then its place is ours from here on, a millisecond's motion behind the hand at most. Nearer to where it would be without
            // the put: it was lost (MSBDCarryWait), so once more.
            c->hidX = MSBDCrossClamp(c->hidX + mx, 0, p->padW); c->hidY = MSBDCrossClamp(c->hidY + my, 0, p->padH);
            double off = hypot(rx - c->at.x, ry - c->at.y);
            if (off < 2 || off < hypot(rx - c->hidX, ry - c->hidY) || t - c->since > 0.05) {
                c->landOff = off; MSBDCrossPoint real = { MSBDCrossPad, rx, ry }; c->landing = 0; c->at = real; did |= MSBDCarryLanded;
            } else did |= MSBDCarryPut;
        }
    } else did |= MSBDCarryGo(c, moves ? MSBDCrossFollow(p, c->at, rx, ry, mx, my, shut) : (MSBDCrossPoint){ MSBDCrossPad, rx, ry }, t);
    // The finger lifts: the glide. On the iPad it is iPadOS's own, unless its way goes over the border.
    if (lifted && !down && MSBDGlides(c->vx, c->vy) && t - c->last < 0.1) {
        double v = hypot(c->vx, c->vy), way = MSBDGlideWay(v, rate);
        double wx = way * c->vx / v, wy = way * c->vy / v;
        if (c->at.on == MSBDCrossTV || c->landing || MSBDCrossStep(p, c->at, wx, wy, shut).on == MSBDCrossTV) {
            c->gliding = 1; c->wayX = wx; c->wayY = wy; c->rate = rate; c->from = t; c->done = 0;
            did |= MSBDCarryGlides;
        }
    }
    if (lifted) c->vx = c->vy = 0;
    return did;
}
// The glide's next step, at each picture. 0 and not gliding any more: it is over.
static inline int MSBDCarryGlide(MSBDCarry *c, double t) {
    if (!c->gliding || !c->plan.on) { c->gliding = 0; return 0; }
    double share = MSBDGlideDone(c->rate, (t - c->from) * 1000), left = hypot(c->wayX, c->wayY) * (1 - share);
    if (left < 0.25) { share = 1; c->gliding = 0; }
    double sx = c->wayX * (share - c->done), sy = c->wayY * (share - c->done); c->done = share;
    int did = MSBDCarryGo(c, MSBDCrossStep(&c->plan.cross, c->at, sx, sy, MSBDCarryShut(c, 0)), t);
    if (did && c->at.on == MSBDCrossPad) did |= MSBDCarryPut;   // (iPadOS's own pointer glides by our puts; it is seen as soon as they reach it)
    if (c->landing && (!c->gliding || t - c->since > 0.02)) { c->landing = 0; did |= MSBDCarryLanded; }
    return did;
}
// Where the arrow's tip shows on the display, in its pixels: never past the last one, where nothing of it would be left to see.
static inline void MSBDCarryPixel(const MSBDCarryPlan *p, MSBDCrossPoint at, double *px, double *py) {
    MSBDCrossPoint s = MSBDCrossShown(&p->cross, at);
    *px = MSBDCrossClamp(s.x * p->gain, 0, p->cross.tvW * p->gain - 1); *py = MSBDCrossClamp(s.y * p->gain, 0, p->cross.tvH * p->gain - 1);
}
