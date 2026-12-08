// test-menufeel.c -- Mac test of common/MenuFeel.h (1.8.9.7): the menu bar's menus open at once; a picked row blinks before its menu closes.
// Run by test-menufeel.sh.
#include <stdio.h>
#include <math.h>
#include "../common/MenuFeel.h"
static int fails = 0;
static void Is(const char *what, int ok) { if (ok) printf("PASS  %s\n", what); else { fails++; printf("FAIL  %s\n", what); } }
int main(void) {
#if !MSBD_FEEL_FB01_SHIPPED
    Is("held: the menus fade in over 0.10 s", fabs(MSBDMenuOpenFade() - 0.10) < 1e-12);
    Is("held: no row blinks", !MSBDMenuBlinks(1, 1, 1, 0));
    return fails ? 1 : 0;
#else
    Is("a menu opens at once (no fade)", MSBDMenuOpenFade() == 0.0);
    Is("a row picked by a finger or a click in an open bar menu blinks", MSBDMenuBlinks(1, 1, 1, 0) == 1);
    Is("  ... not with Reduce Motion", !MSBDMenuBlinks(1, 1, 1, 1));
    Is("  ... not when no row was fired by a touch (the keyboard, an assistive feature, a row's own later call)", !MSBDMenuBlinks(0, 1, 1, 0));
    Is("  ... not on Control Center's page (it closes its own way)", !MSBDMenuBlinks(1, 0, 1, 0));
    Is("  ... not when the row is not in the open menu (closed meanwhile)", !MSBDMenuBlinks(1, 1, 0, 0));
    Is("the blink: off for 60 ms, then on for 60 ms, 120 ms in all", fabs(kMSBDMenuBlinkOff - 0.06) < 1e-12 && fabs(kMSBDMenuBlinkOn - 0.06) < 1e-12);
    Is("  ... unlit at once", MSBDMenuBlinkLook(0.0) == kMSBDRowLookOff);
    Is("  ... still unlit at 59 ms", MSBDMenuBlinkLook(0.059) == kMSBDRowLookOff);
    Is("  ... lit at 60 ms", MSBDMenuBlinkLook(0.060) == kMSBDRowLookOn);
    Is("  ... and lit from then on (the menu fades out with it lit)", MSBDMenuBlinkLook(0.2) == kMSBDRowLookOn && MSBDMenuBlinkLook(5.0) == kMSBDRowLookOn);
    Is("  ... a time that is not a number: unlit (never stuck lit at the start)", MSBDMenuBlinkLook(NAN) == kMSBDRowLookOff && MSBDMenuBlinkLook(-1) == kMSBDRowLookOff);
    Is("a row's own look: lit under the pointer", MSBDRowLit(1, 1, 0, kMSBDRowLookOwn) == 1);
    Is("  ... lit under a finger", MSBDRowLit(1, 0, 1, kMSBDRowLookOwn) == 1);
    Is("  ... unlit otherwise", MSBDRowLit(1, 0, 0, kMSBDRowLookOwn) == 0);
    Is("the blink's off beats the pointer still over the row", MSBDRowLit(1, 1, 1, kMSBDRowLookOff) == 0);
    Is("the blink's on beats a finger already lifted", MSBDRowLit(1, 0, 0, kMSBDRowLookOn) == 1);
    Is("a greyed-out row is never lit, blink or not", MSBDRowLit(0, 1, 1, kMSBDRowLookOn) == 0 && MSBDRowLit(0, 1, 1, kMSBDRowLookOwn) == 0);
    Is("the row's own look is the zero value (a new row is not forced)", kMSBDRowLookOwn == 0);
    return fails ? 1 : 0;
#endif
}
