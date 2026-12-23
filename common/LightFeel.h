// LightFeel.h -- 1.8.9.7: the traffic lights' feel (plain C, Mac-tested by tools/test-lightfeel.sh; used by statusbar/MSBDWindowCore.x -- the
// light group and the finger's magnifier -- and statusbar/MSBDSystemMenus.m, About This iPad's red light).
//  - The symbols (x, -, the arrows) fade in over 0.10 s when a finger goes down on a light or a pointer comes over the three, and out over 0.12 s,
//    as a Mac's do, where they used to pop in and out; a change of the active app, a new set or a refresh shows them as they are at once.
//  - The finger's magnifier follows the finger directly (no 0.14 s ease behind it at every move), and its pill's shadow path is made again only
//    when the pill's size has moved by half a point or more (it was made for every move, 120 times a second on a ProMotion iPad).
#pragma once
#include <math.h>

// Hold switch: 1 = the above; 0 = as in 1.8.9.6 (symbols shown and hidden at once, the magnifier's 0.14 s ease, its shadow made every move).
#ifndef MSBD_FEEL_FB11_SHIPPED
#define MSBD_FEEL_FB11_SHIPPED 1
#endif

#define kMSBDLightGlyphIn   0.10   // s: the symbols coming in
#define kMSBDLightGlyphOut  0.12   // s: and going
#define kMSBDLightShadowStep 0.5   // pt: the pill's size change that makes its shadow path again
// The dark dot in the red light of a window with changes that are not saved yet, as on a Mac (NSWindow's documentEdited): only where we know it for
// certain (our own text window). The symbols take its place while they show: DMLightGroup -apply finds it by its tag.
#define kMSBDLightEditedTag 331
#define kMSBDLightEditedDot 4.0    // pt, in a 12 pt light (a third, as a Mac's)

// How long the symbols take to reach their new state: `seen` = the group was shown before (its last state is known), `wasLit` that state,
// `lit` the new one. Lit or unlit since the last time: kMSBDLightGlyphIn / Out; the first time, or no change (a refresh): 0, at once.
static inline double MSBDLightGlyphFade(int seen, int wasLit, int lit) {
#if MSBD_FEEL_FB11_SHIPPED
    if (!seen || (wasLit != 0) == (lit != 0)) return 0.0;
    return lit ? kMSBDLightGlyphIn : kMSBDLightGlyphOut;
#else
    (void)seen; (void)wasLit; (void)lit;
    return 0.0;
#endif
}
// The pill's shadow path is to be made again for a pill w x h, the last one made for lastW x lastH (0 x 0: none yet for this pill).
static inline int MSBDLightShadowStale(double lastW, double lastH, double w, double h) {
#if MSBD_FEEL_FB11_SHIPPED
    if (!(lastW > 0) || !(lastH > 0) || !isfinite(w) || !isfinite(h)) return 1;
    return fabs(w - lastW) >= kMSBDLightShadowStep || fabs(h - lastH) >= kMSBDLightShadowStep;
#else
    (void)lastW; (void)lastH; (void)w; (void)h;
    return 1;
#endif
}
