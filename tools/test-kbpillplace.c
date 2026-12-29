// test-kbpillplace.c -- Mac test of when the Keyboard Button leaves the menu bar on iPadOS 15 and when it comes back (common/KeyboardPillRule.h,
// MSBDKeyboardPillInBar and MSBDKeyboardPillHeldX, asked by statusbar/MSBDWindowCore.x DMPlaceKeyboardPill at every look). Plain C.
// 1089: one look alone decided it, so every short change moved the whole keyboard window to the bottom of the screen and back: a bar flashing above
// the Dock. Each row is a rhythm of heights as a look reads them; a flight is one change of place. Compiled against a tree without the rule (or with
// -DONE_LOOK) it runs the decision of before, one look: the rows marked with a flight count for it must then fail.
#include <stdio.h>
#include <string.h>
#include "KeyboardPillRule.h"

typedef struct { double secs; double h; int menu; unsigned app; double x; } Seg;   // for secs: this height, menu open, app in front, room (0: none)
typedef struct { const char *name; double step; int times; int flights; int end; int before; Seg s[6]; } Row;
// step: seconds between two looks; times: how often the segments run; flights: allowed after the first look; end: 1 in the menu bar, 0 at the bottom;
// before: the flights the one-look decision gives
static const Row kRows[] = {
// ROWS-BEGIN (tools of the lab read the lines between these marks too: one row a line)
{ "a terminal's bar, always wide", 0.2, 5, 1, 0, 1, { { 4.0, 69, 0, 7, 740 } } },
{ "a terminal's wide bar with a gap of one look every 4 s", 0.2, 5, 1, 0, 10, { { 4.0, 69, 0, 7, 740 }, { 0.2, 0, 0, 7, 740 } } },
{ "wide and gone in turn at every look for 20 s", 0.2, 50, 1, 0, 100, { { 0.2, 69, 0, 7, 740 }, { 0.2, 0, 0, 7, 740 } } },
{ "the height goes to and fro over 100 pt", 0.2, 20, 1, 0, 1, { { 0.6, 69, 0, 7, 740 }, { 0.4, 124, 0, 7, 740 } } },
{ "over 100 pt and gone for a look", 0.2, 20, 1, 0, 40, { { 0.8, 124, 0, 7, 740 }, { 0.2, 0, 0, 7, 740 } } },
{ "iPadOS opens the bar for 3 s, 2 s without", 0.2, 4, 1, 0, 8, { { 3.0, 69, 0, 7, 740 }, { 2.0, 0, 0, 7, 740 } } },
{ "the same with looks a second apart (at rest)", 1.0, 4, 1, 0, 8, { { 3.0, 69, 0, 7, 740 }, { 2.0, 0, 0, 7, 740 } } },
{ "the same app, small for 4.6 s: still at the bottom", 0.2, 1, 1, 0, 2, { { 3.0, 69, 0, 7, 740 }, { 4.6, 0, 0, 7, 740 } } },
{ "the same app, small for 5.6 s: back in the menu bar", 0.2, 1, 2, 1, 2, { { 3.0, 69, 0, 7, 740 }, { 5.6, 0, 0, 7, 740 } } },
{ "another app after a wide bar: 0.4 s is too early", 0.2, 1, 1, 0, 2, { { 3.0, 69, 0, 7, 740 }, { 0.4, 0, 0, 8, 740 } } },
{ "another app after a wide bar: back within 0.8 s", 0.2, 1, 2, 1, 2, { { 3.0, 69, 0, 7, 740 }, { 0.8, 0, 0, 8, 740 } } },
{ "nobody in front after a wide bar: back within 0.8 s", 0.2, 1, 2, 1, 2, { { 3.0, 69, 0, 7, 740 }, { 0.8, 0, 0, 0, 740 } } },
{ "a full keyboard put away in the same app: back within 0.8 s", 0.2, 1, 2, 1, 2, { { 3.0, 370, 0, 7, 740 }, { 0.8, 0, 0, 7, 740 } } },
{ "the button's menu open at the bottom: it waits", 0.2, 1, 1, 0, 2, { { 3.0, 69, 0, 7, 740 }, { 1.0, 0, 0, 7, 740 }, { 9.0, 0, 1, 7, 740 }, { 4.6, 0, 0, 7, 740 } } },
{ "the menu closed for 5.6 s: back", 0.2, 1, 2, 1, 2, { { 3.0, 69, 0, 7, 740 }, { 1.0, 0, 0, 7, 740 }, { 9.0, 0, 1, 7, 740 }, { 5.6, 0, 0, 7, 740 } } },
{ "the button's menu open under the menu bar: nothing moves", 0.2, 1, 0, 1, 0, { { 2.0, 0, 0, 7, 740 }, { 5.0, 0, 1, 7, 740 }, { 2.0, 0, 0, 7, 740 } } },
{ "the small button alone, 20 s", 0.2, 1, 0, 1, 0, { { 20.0, 0, 0, 7, 740 } } },
{ "no room for one look every 3 s", 0.2, 6, 0, 1, 12, { { 3.0, 0, 0, 7, 740 }, { 0.2, 0, 0, 7, 0 }, { 0.4, 0, 0, 7, 720 } } },
{ "no room for two looks", 0.2, 6, 0, 1, 12, { { 3.0, 0, 0, 7, 740 }, { 0.4, 0, 0, 7, 0 }, { 0.4, 0, 0, 7, 720 } } },
{ "no room for good: to the bottom", 0.2, 1, 1, 0, 1, { { 3.0, 0, 0, 7, 740 }, { 1.0, 0, 0, 7, 0 } } },
{ "never any room: at the bottom from the first look", 0.2, 1, 1, 0, 1, { { 3.0, 0, 0, 7, 0 } } },
{ "Command-Tab: the old app's bar is still read for two looks with the new app in front", 0.2, 1, 2, 1, 2, { { 3.0, 69, 0, 7, 740 }, { 0.4, 69, 0, 8, 740 }, { 0.8, 0, 0, 8, 740 } } },
{ "the same, seen for one look only", 0.2, 1, 2, 1, 2, { { 3.0, 69, 0, 7, 740 }, { 0.2, 69, 0, 8, 740 }, { 0.8, 0, 0, 8, 740 } } },
{ "the new app has a wide bar of its own with gaps", 0.2, 3, 1, 0, 6, { { 3.0, 69, 0, 7, 740 }, { 3.0, 69, 0, 8, 740 }, { 2.0, 0, 0, 8, 740 } } },
{ "a wide bar grows over 100 pt for a look and closes, the same app", 0.2, 1, 1, 0, 2, { { 3.0, 69, 0, 7, 740 }, { 0.2, 124, 0, 7, 740 }, { 2.0, 0, 0, 7, 740 } } },
{ "a wide bar, then the full keyboard for 3 s, put away", 0.2, 1, 2, 1, 2, { { 3.0, 69, 0, 7, 740 }, { 3.0, 370, 0, 7, 740 }, { 0.8, 0, 0, 7, 740 } } },
{ "a bar with the app's own keys above it (119 pt), away for 2 s at a time", 0.2, 4, 1, 0, 8, { { 3.0, 119, 0, 7, 740 }, { 2.0, 0, 0, 7, 740 } } },
// ROWS-END
};

#if !defined(MSBD_KEYBOARD_PILL_PLACE_RULE) || defined(ONE_LOOK)
typedef struct { int unused; } Place;
static int look(Place *p, const Seg *s, double now) { (void)p; (void)now; return s->h < 1.0 && s->x > 0.0; }
#else
typedef MSBDKeyboardPillPlace Place;
static int look(Place *p, const Seg *s, double now) {
    double x = MSBDKeyboardPillHeldX(p, s->x, now);
    return MSBDKeyboardPillInBar(p, s->h, s->menu != 0, s->app, now) && x > 0.0;
}
#endif

int main(void) {
    int fails = 0, before = 0, n = (int)(sizeof(kRows) / sizeof(kRows[0]));
    for (int r = 0; r < n; r++) {
        const Row *w = &kRows[r];
        Place p, q; memset(&p, 0, sizeof p); memset(&q, 0, sizeof q); (void)q;
        int flights = 0, oneLook = 0, in = 1, was = 1;   // (at the start the button stands in the menu bar)
        long tick = 0;
        for (int t = 0; t < w->times; t++)
            for (int i = 0; i < 6 && w->s[i].secs > 0.0; i++) {
                long looks = (long)(w->s[i].secs / w->step + 0.5);
                for (long k = 0; k < looks; k++, tick++) {
                    int now = look(&p, &w->s[i], 1000.0 + (double)tick * w->step);
                    int then = w->s[i].h < 1.0 && w->s[i].x > 0.0;
                    if (now != in) flights++;
                    if (then != was) oneLook++;
                    in = now; was = then;
                }
            }
        int ok = flights == w->flights && in == w->end;
        if (oneLook != w->before) { printf("FAIL  the row \"%s\" itself: one look gives %d flights, the row says %d\n", w->name, oneLook, w->before); fails++; }
        printf("%s  %s: %d flights (want %d, one look: %d), at the end %s\n", ok ? "PASS" : "FAIL", w->name, flights, w->flights, oneLook, in ? "in the menu bar" : "at the bottom");
        if (!ok) fails++;
        before += oneLook;
    }
    printf("test-kbpillplace: %d rows, %d failed (one look: %d flights in all)\n", n, fails, before);
    return fails ? 1 : 0;
}
