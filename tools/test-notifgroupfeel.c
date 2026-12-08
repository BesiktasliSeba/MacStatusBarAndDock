// test-notifgroupfeel.c -- Mac test of common/NotifGroupFeel.h (1.8.9.7): how a tap on an app in the Lock Screen's notification strip moves
// the cards. Run by test-notifgroupfeel.sh.
#include <stdio.h>
#include "../common/NotifGroupFeel.h"
static int fails = 0;
static void Is(const char *what, int ok) { if (ok) printf("PASS  %s\n", what); else { fails++; printf("FAIL  %s\n", what); } }
static int Near(double a, double b) { return fabs(a - b) < 1e-12; }
int main(void) {
    MSBDNotifMove m;
#if !MSBD_FEEL_FB14_SHIPPED
    m = MSBDNotifMoveFor(1, 0, 1, 0, 0); Is("held: a tap that opens an app's cards moves nothing", m.kind == kMSBDNotifMoveNone);
    m = MSBDNotifMoveFor(1, 1, 0, 0, 0); Is("held: nor one that closes them", m.kind == kMSBDNotifMoveNone);
    return fails ? 1 : 0;
#else
    m = MSBDNotifMoveFor(1, 0, 1, 0, 0);
    Is("open (no app's cards before, one app's after): a 0.32 s spring, damping 0.88", m.kind == kMSBDNotifMoveOpen && Near(m.duration, 0.32) && Near(m.damping, 0.88));
    Is("  ... each card from 12 pt higher at 0.97 of its size, 18 ms after the one above", Near(m.farDy, -12) && Near(m.farScale, 0.97) && Near(m.stagger, 0.018));
    m = MSBDNotifMoveFor(1, 1, 1, 0, 0);
    Is("switch (another app's cards): 0.26 s, damping 0.92", m.kind == kMSBDNotifMoveSwitch && Near(m.duration, 0.26) && Near(m.damping, 0.92));
    Is("  ... closer: 8 pt, 0.985, 14 ms", Near(m.farDy, -8) && Near(m.farScale, 0.985) && Near(m.stagger, 0.014));
    m = MSBDNotifMoveFor(1, 1, 0, 0, 0);
    Is("close (the shown app tapped again): 0.24 s with no bounce", m.kind == kMSBDNotifMoveClose && Near(m.duration, 0.24) && Near(m.damping, 1.0));
    Is("  ... the picture goes 8 pt up to 0.98, all at once", Near(m.farDy, -8) && Near(m.farScale, 0.98) && Near(m.stagger, 0));
    m = MSBDNotifMoveFor(1, 1, 1, 1, 0); Is("the same app before and after: nothing moves", m.kind == kMSBDNotifMoveNone);
    m = MSBDNotifMoveFor(1, 0, 0, 1, 0); Is("no app before or after: nothing moves", m.kind == kMSBDNotifMoveNone);
    m = MSBDNotifMoveFor(0, 0, 1, 0, 0); Is("the list not on the Lock Screen's face: an open moves nothing", m.kind == kMSBDNotifMoveNone);
    m = MSBDNotifMoveFor(0, 1, 0, 0, 0); Is("  ... nor a close", m.kind == kMSBDNotifMoveNone);
    m = MSBDNotifMoveFor(0, 1, 1, 0, 0); Is("  ... nor a switch", m.kind == kMSBDNotifMoveNone);
    for (int k = 0; k < 3; k++) {
        int had = k != 0, has = k != 2;
        MSBDNotifMove r = MSBDNotifMoveFor(1, had, has, 0, 1), n = MSBDNotifMoveFor(1, had, has, 0, 0);
        char w[120]; snprintf(w, sizeof w, "Reduce Motion (%s): the same move with no movement, no scale and no stagger", k == 0 ? "open" : k == 1 ? "switch" : "close");
        Is(w, r.kind == n.kind && Near(r.farDy, 0) && Near(r.farScale, 1) && Near(r.stagger, 0));
    }
    m = MSBDNotifMoveFor(1, 0, 1, 0, 0);
    Is("the top card starts at once", Near(MSBDNotifCardDelay(m, 0), 0));
    Is("the third 36 ms later", Near(MSBDNotifCardDelay(m, 2), 0.036));
    Is("the fifth 72 ms later, and none later than the fifth", Near(MSBDNotifCardDelay(m, 4), 0.072) && Near(MSBDNotifCardDelay(m, 9), 0.072));
    Is("a stray index below 0: at once", Near(MSBDNotifCardDelay(m, -3), 0));
    m = MSBDNotifMoveFor(1, 1, 0, 0, 0); Is("the close has no per-card start", Near(MSBDNotifCardDelay(m, 3), 0));
    m = MSBDNotifMoveFor(1, 0, 1, 0, 1); Is("Reduce Motion: every card at once", Near(MSBDNotifCardDelay(m, 3), 0));
    Is("a card's start alpha above the list walk's 0.01 cut (the user block's place counts it), still nearly clear", kMSBDNotifAlphaFloor > 0.01 && kMSBDNotifAlphaFloor <= 0.05);
    Is("five cards move at most", kMSBDNotifMaxCards == 5);
    return fails ? 1 : 0;
#endif
}
