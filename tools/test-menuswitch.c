// test-menuswitch.c -- Mac test of 1.8.9.8's switch from one open menu to the next (167): common/MenuFeel.h MSBDMenuHoverPick and
// MSBDMenuSwitchFor, common/EditMenuRule.h MSBDEditFirstFrame. Run by test-menuswitch.sh.
#include <stdio.h>
#include <math.h>
#include "../common/MenuFeel.h"
#include "../common/EditMenuRule.h"
static int fails = 0;
static void Is(const char *what, int ok) { if (ok) printf("PASS  %s\n", what); else { fails++; printf("FAIL  %s\n", what); } }
static int Near(double a, double b) { return fabs(a - b) < 1e-9; }
int main(void) {
    // An iPadOS 18.5 iPad Pro's bar as captured (points): the Apple logo's area reaches 12 pt past it, a title's 8 pt past its text; they overlap.
    MSBDTitleArea bar[] = { { 0, 0, 52, 46 }, { 34, 0, 106, 46 }, { 98, 0, 142, 46 }, { 140, 0, 184, 46 }, { 182, 0, 262, 46 } };
    int n = 5;
    Is("the pointer on the open title's own area: stay", MSBDMenuHoverPick(20, 20, bar, n, 0) == -1);
    Is("  ... in the overlap with the next title, still on the open one's area: stay (before: the next one)", MSBDMenuHoverPick(45, 20, bar, n, 0) == -1);
    Is("  ... the same overlap seen from the next menu: stay there too (before: back to the first: the two swapped every event)", MSBDMenuHoverPick(45, 20, bar, n, 1) == -1);
    Is("past the open title's area, on the next: switch to it", MSBDMenuHoverPick(60, 20, bar, n, 0) == 1);
    Is("  ... and back the other way", MSBDMenuHoverPick(30, 20, bar, n, 1) == 0);
    {   // a scrub to the right and back: every event's pick fed into the next; each title opens once per pass, never back and forth
        int cur = 0, opened = 0, back = 0, last = 0;
        for (double x = 5; x <= 250; x += 1.0) { int k = MSBDMenuHoverPick(x, 20, bar, n, cur); if (k >= 0) { if (k < cur) back++; cur = k; opened++; } }
        last = cur;
        for (double x = 250; x >= 5; x -= 1.0) { int k = MSBDMenuHoverPick(x, 20, bar, n, cur); if (k >= 0) { if (k > cur) back++; cur = k; opened++; } }
        Is("a scrub right then left opens each title once per way: 4 + 4 switches, none back", opened == 8 && back == 0 && last == 4 && cur == 0);
        int flips = 0; cur = 0;
        for (int e = 0; e < 40; e++) { int k = MSBDMenuHoverPick(40 + (e % 3), 20, bar, n, cur); if (k >= 0) { cur = k; flips++; } }
        Is("a pointer resting in an overlap (small moves): no switch at all", flips == 0);
    }
    Is("two other titles under the pointer: the one whose middle is nearest", MSBDMenuHoverPick(141.5, 20, bar, n, 4) == 3 && MSBDMenuHoverPick(141.5, 20, bar, n, 0) == 3);
    Is("below the bar (in the menu): stay", MSBDMenuHoverPick(60, 80, bar, n, 0) == -1);
    Is("no open title known (a status item's menu): the title under the pointer", MSBDMenuHoverPick(60, 20, bar, n, -1) == 1);
    Is("a point that is not a number: stay", MSBDMenuHoverPick(NAN, 20, bar, n, 0) == -1 && MSBDMenuHoverPick(60, NAN, bar, n, 0) == -1);
    Is("no titles: stay", MSBDMenuHoverPick(60, 20, bar, 0, -1) == -1);

    MSBDMenuSwitchTimes t;
    t = MSBDMenuSwitchFor(kMSBDMenuSwitchInstant, 80, 0);
    Is("style 0 (1.8.9.7): at once, nothing moves", t.oldFade == 0 && t.newFade == 0 && t.slide == 0);
    t = MSBDMenuSwitchFor(kMSBDMenuSwitchFadeUnder, 80, 0);
    Is("style 1: the old menu fades out over 80 ms under the new one, which is there at once; the highlight slides 80 ms", Near(t.oldFade, 0.08) && t.newFade == 0 && Near(t.slide, 0.08));
    t = MSBDMenuSwitchFor(kMSBDMenuSwitchCrossfade, 70, 0);
    Is("style 2: both fade together, the highlight slides", Near(t.oldFade, 0.07) && Near(t.newFade, 0.07) && Near(t.slide, 0.07));
    t = MSBDMenuSwitchFor(kMSBDMenuSwitchFadeOnly, 90, 0);
    Is("style 3: the old fades out, the new is there at once, the highlight jumps", Near(t.oldFade, 0.09) && t.newFade == 0 && t.slide == 0);
    int st[] = { 0, 1, 2, 3 }, rmok = 1;
    for (int i = 0; i < 4; i++) { t = MSBDMenuSwitchFor(st[i], 80, 1); if (t.oldFade || t.newFade || t.slide) rmok = 0; }
    Is("Reduce Motion: at once in every style (no fade, no slide)", rmok);
    t = MSBDMenuSwitchFor(kMSBDMenuSwitchFadeUnder, 0, 0);
    Is("0 ms: at once", t.oldFade == 0 && t.newFade == 0 && t.slide == 0);
    t = MSBDMenuSwitchFor(kMSBDMenuSwitchFadeUnder, 5000, 0);
    Is("a debug value past 250 ms is clamped to 250", Near(t.oldFade, 0.25) && Near(t.slide, 0.25));
    t = MSBDMenuSwitchFor(kMSBDMenuSwitchFadeUnder, -3, 0);
    Is("a negative ms: the shipped 80", Near(t.oldFade, kMSBDMenuSwitchMs / 1000.0));
    MSBDMenuSwitchTimes sh = MSBDMenuSwitchFor(MSBD_MENU_SWITCH_STYLE, kMSBDMenuSwitchMs, 0);
    t = MSBDMenuSwitchFor(9, kMSBDMenuSwitchMs, 0);
    MSBDMenuSwitchTimes t2 = MSBDMenuSwitchFor(-1, kMSBDMenuSwitchMs, 0);
    Is("an unknown style: the shipped one", t.oldFade == sh.oldFade && t.newFade == sh.newFade && t.slide == sh.slide && t2.oldFade == sh.oldFade && t2.slide == sh.slide);
    Is("shipped: style 1 at 80 ms (the new menu at once, as F-B01's open)", MSBD_MENU_SWITCH_STYLE == kMSBDMenuSwitchFadeUnder && kMSBDMenuSwitchMs == 80 && sh.newFade == 0);
    Is("the switch's fade stays within 60-90 ms as shipped", kMSBDMenuSwitchMs >= 60 && kMSBDMenuSwitchMs <= 90);

    uint32_t m = 7;
    Is("Edit, the app answered in time: its answer", MSBDEditFirstFrame(true, kMSBDEditCopy, true, kMSBDEditAllMask, &m) && m == kMSBDEditCopy);
    Is("Edit, a busy app (no answer yet) answered before: its last answer, not every row enabled",
       MSBDEditFirstFrame(false, 0, true, kMSBDEditPaste | kMSBDEditFind, &m) && m == (kMSBDEditPaste | kMSBDEditFind));
    Is("  ... then the menu's effective rows are that answer (with the clipboard check)",
       MSBDEditEffectiveMask(true, m, false, false, true) == kMSBDEditFind && MSBDEditEffectiveMask(true, m, true, false, true) == (kMSBDEditPaste | kMSBDEditFind));
    Is("Edit, an app never heard from: not an answer, every row enabled as before",
       !MSBDEditFirstFrame(false, 0, false, 0, &m) && m == 0 && MSBDEditEffectiveMask(false, m, true, false, true) == kMSBDEditAllMask);
    Is("Edit, bits outside the rows are dropped", MSBDEditFirstFrame(false, 0, true, 0xffffffffu, &m) && m == kMSBDEditAllMask);
    return fails ? 1 : 0;
}
