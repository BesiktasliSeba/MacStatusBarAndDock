// LightLatch.h -- the traffic lights stay big after a finger's tap or a hold (348, KT 17 Dec: "if held and left, it stays big and zoomed like on
// current ipados"; 453, KT 22 Dec: "staying magnified with a tap like in latest ipados").
// Plain C, Mac-tested (tools/test-lightlatch.sh); statusbar/MSBDWindowChrome.x's "LightLatch.h" section draws it, for every set of lights (the
// windows' on every engine and the menu bar's for a full-screen app: they all go through DMLightGroupAttach).
//
// iPadOS 26 / 27's own window controls (the reference: Apple's WWDC25 session 208 and support page 125309): small at rest; a tap makes them bigger
// and they stay so; a tap on one of the big ones then acts; a press and hold makes them bigger still with the window layout menu. Ours:
//  - Tap to Enlarge (Settings > Windows & Multitasking > Traffic Lights, on unless switched off; with Magnify Traffic Lights): a finger's tap on the
//    small lights makes them big, its lift acts on nothing, and the next tap on a big light acts. A quick second tap where the first one was means the
//    light first tapped (kMSBDLightLatchTwice): the lights have only just moved out from under the finger. Off: a tap acts at once, as before;
//  - the pointer's click always acts at once, as on a Mac;
//  - a hold makes them big too (we have no layout menu to open there): a hold of kMSBDLightLatchHold (UIKit's own long press time, 0.5 s) on a light grows the set into the magnifier's pill (its look: common/LightMagnify.h),
//    by a finger or a trackpad's / mouse's click, with Magnify Traffic Lights on or off;
//  - its lift acts on nothing: the pill stays out ("latched"), every light big and its symbol shown;
//  - a tap or click on a big light then does what that light does; a lift away from the pill does nothing and puts it back;
//  - it goes back by itself (nothing acts) at: a touch or click anywhere else, kMSBDLightLatchIdle with nothing on it, the pointer leaving a pill it
//    made (or iPadOS hiding that pointer, as D48), another app in front, the screen off or locked, Guided Access, the crash guard's piece; at once
//    when the lights move, turn, hide or go (a window moved, the iPad rotated, the window closed or minimised).
// With Magnify Traffic Lights ON a finger's pill opens at touch down as before (slide and lift to pick); a lift on the light first touched after the
// hold time (Tap to Enlarge: after any time), without having slid to another, latches instead of acting; a slide to another light and a lift there still acts (a choice, not an
// accident). OFF: nothing of ours happens before the hold time (the light's own tap, as before); at the hold time the pill opens under the finger.
// Nothing here is stored: a respring starts with every set at rest.
#pragma once
#include "LightMagnify.h"

#ifndef MSBD_LIGHT_LATCH_SHIPPED
#define MSBD_LIGHT_LATCH_SHIPPED 1   // (Rule B's hold switch: 0 = every set of lights exactly as 1.9.0 -- no hold, no latch)
#endif

#define kMSBDLightLatchHold    0.5    // s: a hold (UIKit's UILongPressGestureRecognizer minimumPressDuration default, Apple's documentation)
#define kMSBDLightLatchSlop    10.0   // pt a hold may move before its time (UIKit's long press default allowableMovement): more is a drag, not a hold
#define kMSBDLightLatchIdle    5.0    // s with no touch and no pointer on a latched set: back to rest (iPadOS's own time is not published)
#define kMSBDLightLatchLook    0.2    // s between two looks while latched (nothing runs at rest: the looks stop with the latch)
#define kMSBDLightLatchMoved   0.5    // pt: the lights' place in the screen's fixed space moved this much -> back at once
#define kMSBDLightLatchTwice   0.35   // s after a tap made them big: a second touch that starts by then, kMSBDLightLatchSlop from the first, means the same light
#define kMSBDLightLatchHitPad  4.0    // pt round the latched pill where a touch still lands on it

enum { MSBDLatchIdle = 0, MSBDLatchPress, MSBDLatchLatched, MSBDLatchTap };   // the phase
enum { MSBDLatchByFinger = 1, MSBDLatchByPointer = 2 };
// What the views do: Nothing; Act (the picked light's action, the pill closes); Cancel (the pill closes, nothing acts: a lift away, as before);
// Latch (the pill stays, nothing acts); Keep (latched, as it is); End (back to rest, animated, nothing acts); EndNow (the same at once).
enum { MSBDLatchNothing = 0, MSBDLatchAct, MSBDLatchCancel, MSBDLatchLatch, MSBDLatchKeep, MSBDLatchEnd, MSBDLatchEndNow };

typedef struct {
    int phase;
    int by;          // a finger's or the pointer's (MSBDLatchBy...)
    int first;       // the light the press stood on first (its place in the pill), -1 none
    int strayed;     // the press picked another light, or none, at some point
    double downAt;   // when the press started (its touch down)
    double lastAt;   // a latched set's last sign of use (the latch, a touch on it, the pointer moving over it)
    int tapStays;    // this press is a finger's with Tap to Enlarge on: its lift latches after any time, a short tap too
    double latchedAt, atX, atY;   // when the set latched, and where the lift that did it was (the lights' own space)
    int again;       // the tap on the big lights is the quick second one at the first one's place: it means the light first tapped
} MSBDLightLatch;

// The hold is in the build and not on the crash guard's skip list.
static inline int MSBDLightLatchEnabled(int skipped) { return MSBD_LIGHT_LATCH_SHIPPED && !skipped; }

// Which press takes a touch on a set of lights: 1 the magnifier's (a finger with Magnify Traffic Lights on: the pill at touch down, as before);
// 2 the hold's (a pointer's click, or a finger with Magnify off: nothing before the hold time); 0 neither (the light's own tap or click, as before).
static inline int MSBDLightLatchPressFor(int enabled, int magnify, int pointer) {
    if (!pointer && magnify) return 1;
    return enabled ? 2 : 0;
}

// A press begins on light `first` (the pill's index under it). heldAlready: the hold's press, which begins only after the hold time (its touch down
// was that long ago).
static inline void MSBDLightLatchBegin(MSBDLightLatch *s, int by, int first, double now, int heldAlready) {
    s->phase = MSBDLatchPress; s->by = by; s->first = first; s->strayed = 0;
    s->downAt = heldAlready ? now - kMSBDLightLatchHold : now;
    s->lastAt = now;
    s->tapStays = 0; s->again = 0;
}
// Tap to Enlarge for the press just begun: the switch, and only a finger's (a pointer's click acts at once, as on a Mac).
static inline void MSBDLightLatchTapStays(MSBDLightLatch *s, int wanted) {
    s->tapStays = wanted && s->phase == MSBDLatchPress && s->by == MSBDLatchByFinger;
}
// The press moved: the light it picks now (-1: off the pill).
static inline void MSBDLightLatchMove(MSBDLightLatch *s, int pick) {
    if (s->phase == MSBDLatchPress && pick != s->first) s->strayed = 1;
}
// The press lifted at `pick` (-1 off the pill). Off the pill: Cancel. On the light first touched, never strayed, held long enough (Tap to Enlarge: any
// time): Latch. Else Act
// (a short tap, or a slide to another light: as before). The hold switch off or no press of ours: as before (Act / Cancel).
static inline int MSBDLightLatchLift(MSBDLightLatch *s, int enabled, int pick, double now) {
    int was = s->phase;
    s->phase = MSBDLatchIdle;
    if (pick < 0) return MSBDLatchCancel;
    if (!enabled || was != MSBDLatchPress) return MSBDLatchAct;
    if (!s->strayed && pick == s->first && (s->tapStays || now - s->downAt >= kMSBDLightLatchHold - 1e-9)) {
        s->phase = MSBDLatchLatched; s->lastAt = s->latchedAt = now;
        return MSBDLatchLatch;
    }
    return MSBDLatchAct;
}
// The press was cancelled (UIKit took the touch): the pill closes, nothing acts.
static inline int MSBDLightLatchCancelled(MSBDLightLatch *s) { s->phase = MSBDLatchIdle; return MSBDLatchCancel; }

// Is a set latched (or being tapped while latched)?
static inline int MSBDLightLatchIsOut(const MSBDLightLatch *s) { return s->phase == MSBDLatchLatched || s->phase == MSBDLatchTap; }

// The big lights at rest on whole pixels, so that every circle, the pill's edge and the symbols are as sharp as the display can show them (KT 22 Dec):
// each light an even number of pixels wide with its centre on a pixel's edge, the same step from light to light, the same room round them. L: a layout
// with every light the same size (no finger); s: pixels per point; ax, ay: how far the space's zero is along its own axes on the screen, in points.
static inline MSBDLightMag MSBDLightLatchSnap(MSBDLightMag L, double s, double ax, double ay) {
    if (!(s > 0) || L.n < 1 || !isfinite(ax) || !isfinite(ay)) return L;
    double size = 2.0 * round(L.size[0] * s / 2.0) / s, pad = round((L.cx[0] - L.size[0] / 2.0 - L.pillX) * s) / s;
    double step = L.n > 1 ? round((L.cx[1] - L.cx[0]) * s) / s : 0;
    double first = round((ax + L.pillX) * s) / s - ax + pad + size / 2.0;
    L.pillX = first - size / 2.0 - pad;
    L.pillY = round((ay + L.pillY) * s) / s - ay;
    L.cy = L.pillY + pad + size / 2.0;
    for (int i = 0; i < L.n; i++) { L.cx[i] = first + i * step; L.size[i] = size; }
    L.pillW = (L.n - 1) * step + size + 2.0 * pad;
    L.pillH = size + 2.0 * pad;
    return L;
}

// The latched pill's hit area (its rect, kMSBDLightLatchHitPad round it), in the lights' own space: a touch here is the pill's.
static inline int MSBDLightLatchOnPill(const MSBDLightMag *L, double px, double py) {
    if (!isfinite(px) || !isfinite(py) || !(L->pillW > 0) || !(L->pillH > 0)) return 0;
    return px >= L->pillX - kMSBDLightLatchHitPad && px <= L->pillX + L->pillW + kMSBDLightLatchHitPad
        && py >= L->pillY - kMSBDLightLatchHitPad && py <= L->pillY + L->pillH + kMSBDLightLatchHitPad;
}

// A touch SpringBoard saw begin (any type but a finger on the trackpad), while a set is latched: on its pill (onPill: UIKit gave it to the pill's
// view) it is the pill's tap -- Nothing here, its use noted; the pill's own press takes it (MSBDLightLatchTapBegan), so a touch that never reaches
// that press leaves no tap behind; anywhere else it puts the set back (End), and goes on to whatever it touched.
static inline int MSBDLightLatchTouch(MSBDLightLatch *s, int onPill, double now) {
    if (!MSBDLightLatchIsOut(s)) return MSBDLatchNothing;
    if (onPill) { s->lastAt = now; return MSBDLatchNothing; }
    s->phase = MSBDLatchIdle;
    return MSBDLatchEnd;
}
// The pill's own press began (a touch or click on it): the tap is on (its lift decides).
static inline void MSBDLightLatchTapBegan(MSBDLightLatch *s, double now) {
    if (MSBDLightLatchIsOut(s)) { s->phase = MSBDLatchTap; s->lastAt = now; }
}
// Where the lift that latched a tapped set was (px, py: the lights' own space).
static inline void MSBDLightLatchLiftedAt(MSBDLightLatch *s, double px, double py) { s->atX = px; s->atY = py; }
static inline int MSBDLightLatchNearFirst(const MSBDLightLatch *s, double px, double py) {
    return hypot(px - s->atX, py - s->atY) <= kMSBDLightLatchSlop;
}
// ... and a tap that began on the pill at (px, py): is it the quick second one at the first one's place?
static inline void MSBDLightLatchTapAt(MSBDLightLatch *s, double px, double py, double now) {
    s->again = s->phase == MSBDLatchTap && s->tapStays && s->first >= 0 && now - s->latchedAt <= kMSBDLightLatchTwice && MSBDLightLatchNearFirst(s, px, py);
}
// The light a tap on the big lights means at (px, py): the one drawn there (-1 none); for the quick second tap that has not slid away, the light first
// tapped -- the pill spreads to the right, so green's old place is yellow's now, and nobody has seen that yet.
static inline int MSBDLightLatchTapPick(const MSBDLightLatch *s, const MSBDLightMag *L, double px, double py) {
    if (s->again && s->first < L->n && MSBDLightLatchNearFirst(s, px, py)) return s->first;
    return MSBDLightMagPick(*L, px, py);
}
// The pill's press lifted at `pick` (MSBDLightMagPick on what is drawn; -1 off the pill) or was cancelled (pick -1): on a light it acts (Act), else
// the set goes back (End). Either way the latch is over.
static inline int MSBDLightLatchTapEnded(MSBDLightLatch *s, int pick) {
    if (!MSBDLightLatchIsOut(s)) return MSBDLatchNothing;
    s->phase = MSBDLatchIdle;
    return pick >= 0 ? MSBDLatchAct : MSBDLatchEnd;
}
// The pointer over a latched pill (UIKit's hover on the pill: 1 Began, 2 Changed, 3 Ended, 4 Cancelled; inside: over the pill's hit area). Over it:
// Keep (its use noted; the pill follows it). Leaving it (Ended, or a move outside): End for a pill the pointer made, nothing for a finger's. UIKit's
// cancel (4) is not a leave: it comes under a resting pointer (the Dock's and the lights' hold, common/DockHover.h).
static inline int MSBDLightLatchHover(MSBDLightLatch *s, long state, int inside, double now) {
    if (!MSBDLightLatchIsOut(s)) return MSBDLatchNothing;
    if ((state == 1 || state == 2) && inside) { s->lastAt = now; return MSBDLatchKeep; }
    if (state == 4) return MSBDLatchNothing;
    if (s->by == MSBDLatchByPointer && s->phase == MSBDLatchLatched) { s->phase = MSBDLatchIdle; return MSBDLatchEnd; }
    return MSBDLatchNothing;
}
// pointeruid said iPadOS hid the pointer (common/PointerFade.h, D48: nothing stays grown with no pointer on screen): a pill the pointer made goes back.
static inline int MSBDLightLatchFade(MSBDLightLatch *s, unsigned long long fade) {
    if (s->phase != MSBDLatchLatched || s->by != MSBDLatchByPointer || fade != MSBDPointerFadeHidden) return MSBDLatchNothing;
    s->phase = MSBDLatchIdle;
    return MSBDLatchEnd;
}
// A look while latched (every kMSBDLightLatchLook): visible (the lights and every view up to their window shown), samePlace (their rect in the
// screen's fixed space within kMSBDLightLatchMoved, the same interface orientation), sameFront (the app in front as at the latch), awake (the
// screen on and unlocked), enabled (the hold switch, the crash guard, not Guided Access), hovering (the pointer over the pill now).
// EndNow: the lights moved, turned, hid or went. End: anything else that ends it, or kMSBDLightLatchIdle with nothing on it. Keep: as it is.
static inline int MSBDLightLatchLook(MSBDLightLatch *s, double now, int visible, int samePlace, int sameFront, int awake, int enabled, int hovering) {
    if (!MSBDLightLatchIsOut(s)) return MSBDLatchNothing;
    if (!visible || !samePlace) { s->phase = MSBDLatchIdle; return MSBDLatchEndNow; }
    if (!enabled || !awake || !sameFront) { s->phase = MSBDLatchIdle; return MSBDLatchEnd; }
    if (s->phase == MSBDLatchTap || hovering) { s->lastAt = now; return MSBDLatchKeep; }
    if (now - s->lastAt >= kMSBDLightLatchIdle - 1e-9) { s->phase = MSBDLatchIdle; return MSBDLatchEnd; }
    return MSBDLatchKeep;
}
// Another set latched, or this one's pill taken away by its own code (a new press on it, the window rebuilt): back to rest, nothing acts.
static inline int MSBDLightLatchDrop(MSBDLightLatch *s) {
    if (!MSBDLightLatchIsOut(s) && s->phase != MSBDLatchPress) return MSBDLatchNothing;
    s->phase = MSBDLatchIdle;
    return MSBDLatchEnd;
}
// The place a latched set was made at, and the check of it (samePlace): rect in the screen's fixed space and the interface orientation.
static inline int MSBDLightLatchSamePlace(double x0, double y0, double w0, double h0, long o0, double x, double y, double w, double h, long o) {
    if (o != o0) return 0;
    double d = kMSBDLightLatchMoved;
    return fabs(x - x0) <= d && fabs(y - y0) <= d && fabs(w - w0) <= d && fabs(h - h0) <= d;
}
