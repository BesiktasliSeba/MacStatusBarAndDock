// NotifGroupFeel.h -- how a tap on an app in the Lock Screen's notification strip (Group Notifications by App) moves the cards: plain C,
// Mac-tested by tools/test-notifgroupfeel.sh; used by macsettings/MacLockScreen.x (MLNotifTapMove).
// The list changed in 0 ms: an app's cards popped in, another app's replaced them in one frame, and closing them left a gap the user block
// below jumped over. Now a tap that opens an app's cards lets them come in with a spring (0.32 s, damping 0.88), each from 12 pt higher, at
// 0.97 of its size and nearly clear, the next 18 ms after the one above it (the first five); a tap on another app does the same, quicker
// and closer (0.26 s, 0.92, 8 pt, 0.985, 14 ms); a tap that closes them fades a picture of them out (0.24 s, no bounce, 8 pt up, 0.98) while
// the real cards go at once. The user block below the list moves in the same animation. Every other change of the list (the Lock Screen
// appearing, a wake, a notification arriving or cleared, the screen going off, the fail-open) stays instant, as before: nothing runs at rest.
// With Reduce Motion: no movement and no scale, only the fade (ReduceMotion.h's one short cross-fade, without the stagger).
#pragma once
#include <math.h>

#ifndef MSBD_FEEL_FB14_SHIPPED
#define MSBD_FEEL_FB14_SHIPPED 1   // (hold switch: 0 = every change of the list instant, as before)
#endif

enum { kMSBDNotifMoveNone = 0, kMSBDNotifMoveOpen = 1, kMSBDNotifMoveSwitch = 2, kMSBDNotifMoveClose = 3 };

#define kMSBDNotifAlphaFloor 0.02   // a card's start alpha: above the 0.01 under which MacLockScreen.x's list walk skips a view (the user block's place)
#define kMSBDNotifMaxCards   5      // the cards that move in (the ones below are off the screen or under the user block)

// kind: what the tap does to the list; duration / damping: the spring (ReduceMotion.h's cross-fade with Reduce Motion on); farScale / farDy:
// where a card comes in from (Open, Switch) or where the closing picture goes (Close); stagger: each card's start after the one above it.
typedef struct { int kind; double duration, damping, farScale, farDy, stagger; } MSBDNotifMove;

// shown: the tap came from the strip with the list in a window on the Lock Screen (anything else: no move); hadSel / hasSel: an app's cards
// shown before / after the tap; sameSel: the same app before and after.
static inline MSBDNotifMove MSBDNotifMoveFor(int shown, int hadSel, int hasSel, int sameSel, int reduceMotion) {
    MSBDNotifMove m = { kMSBDNotifMoveNone, 0.0, 1.0, 1.0, 0.0, 0.0 };
#if MSBD_FEEL_FB14_SHIPPED
    if (!shown) return m;
    if (!hadSel && hasSel) { m.kind = kMSBDNotifMoveOpen; m.duration = 0.32; m.damping = 0.88; m.farScale = 0.97; m.farDy = -12.0; m.stagger = 0.018; }
    else if (hadSel && hasSel && !sameSel) { m.kind = kMSBDNotifMoveSwitch; m.duration = 0.26; m.damping = 0.92; m.farScale = 0.985; m.farDy = -8.0; m.stagger = 0.014; }
    else if (hadSel && !hasSel) { m.kind = kMSBDNotifMoveClose; m.duration = 0.24; m.damping = 1.0; m.farScale = 0.98; m.farDy = -8.0; }
    else return m;
    if (reduceMotion) { m.farScale = 1.0; m.farDy = 0.0; m.stagger = 0.0; }
#else
    (void)shown; (void)hadSel; (void)hasSel; (void)sameSel; (void)reduceMotion;
#endif
    return m;
}

// The i-th card's start (0 = the top one): the stagger per card above it, none past the first five.
static inline double MSBDNotifCardDelay(MSBDNotifMove m, int i) {
    if (i <= 0 || !(m.stagger > 0.0)) return 0.0;
    if (i > kMSBDNotifMaxCards - 1) i = kMSBDNotifMaxCards - 1;
    return m.stagger * i;
}
