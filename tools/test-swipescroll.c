// test-swipescroll.c: a trackpad's two-finger scroll down over the Home Screen beside a window of ours is not the swipe down that opens the App
// Library (dock/SwipeDownRule.h, KT 1.8.2), as UIKit moves the Home Screen search view's pan (UIKitCore 17.6.1, read): a finger's pan holds its
// touches (-numberOfTouches: one at least while it moves, two for two fingers); a scroll's pan holds none -- -_scrollingChangedWithEvent: moves it
// by the scroll's deltas, for a trackpad's two-finger scroll and a mouse wheel alike, and never adds a touch.
// 1.8.9.6: while Fix View to First Page holds the Home Screen, a pointer's scroll down opens nothing either,
// with no window of ours too; a finger's swipe down still opens the App Library.
#include <stdio.h>
#include "../dock/SwipeDownRule.h"

static int fails = 0;
static void expect(int ok, const char *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what); if (!ok) fails++; }

typedef struct { const char *what; unsigned long touches; int askable; int scroll; int window; int fixed; int library; } Case;

int main(void) {
    // (askable: UIKit's own scroll event can be asked of the pan, -_activeEventOfType: 10; scroll: one is there)
    expect(DMPanIsPointerScroll(0, 1, 1), "a pan UIKit's scroll event drives is a pointer's scroll (a trackpad's two fingers, a mouse wheel)");
    expect(!DMPanIsPointerScroll(1, 1, 0) && !DMPanIsPointerScroll(2, 1, 0) && !DMPanIsPointerScroll(5, 1, 0), "  ... one finger, two fingers, a whole hand: never a pointer's scroll");
    expect(!DMPanIsPointerScroll(0, 1, 0), "  ... a finger's pan asked after the finger lifted (its begin waited for another recognizer): no touch left, no scroll event, a finger's (code review 1.8.2, 13)");
    expect(DMPanIsPointerScroll(0, 0, 0) && !DMPanIsPointerScroll(1, 0, 0), "  ... where the scroll event can't be asked: a pan with no touch, as before");
    // (fixed: Fix View to First Page holds the Home Screen, MacStatusBar's answer -- 1.8.9.6)
    const Case cases[] = {
        { "a two-finger scroll down beside a window of ours: no App Library (1.8.2)",                         0, 1, 1, 1, 0, 0 },
        { "  ... where the scroll event can't be asked, by its touches: the same",                                0, 0, 0, 1, 0, 0 },
        { "a two-finger scroll down with no window of ours on screen: the App Library, as before",                0, 1, 1, 0, 0, 1 },
        { "a finger's swipe down beside a window of ours: the App Library, as before",                            1, 1, 0, 1, 0, 1 },
        { "a quick flick beside a window, its pan asked after the finger lifted: the App Library (review, 13)",   0, 1, 0, 1, 0, 1 },
        { "a finger's swipe down with no window: the App Library, as before",                                     1, 1, 0, 0, 0, 1 },
        { "two fingers on the screen beside a window (a touch pan, not a scroll): as before",                     2, 1, 0, 1, 0, 1 },
        { "two fingers on the screen with no window: as before",                                                  2, 1, 0, 0, 0, 1 },
        { "a mouse wheel or two-finger scroll down while Fix View holds page 1, no window: no App Library", 0, 1, 1, 0, 1, 0 },
        { "  ... where the scroll event can't be asked, by its touches: the same",                                0, 0, 0, 0, 1, 0 },
        { "  ... with a window of ours on screen as well: nothing, as before",                                    0, 1, 1, 1, 1, 0 },
        { "a finger's swipe down while Fix View holds page 1: the App Library, as before",                   1, 1, 0, 0, 1, 1 },
        { "  ... a quick flick asked after the finger lifted (no touch, no scroll event): the App Library",       0, 1, 0, 0, 1, 1 },
        { "  ... two fingers on the screen (a touch pan): the App Library",                                       2, 1, 0, 0, 1, 1 },
        { "  ... a finger's beside a window too: the App Library",                                                1, 1, 0, 1, 1, 1 },
        { "a pointer's scroll down while Fix View does not hold it (off, jiggle mode, ...): as before",        0, 1, 1, 0, 0, 1 },
    };
    for (unsigned i = 0; i < sizeof cases / sizeof cases[0]; i++)
        expect(DMSwipeDownTakesPan(cases[i].touches, cases[i].askable, cases[i].scroll, cases[i].window, cases[i].fixed) == cases[i].library, cases[i].what);
    // (any window or Fix View flag that is not 0 counts: the rule reads them as C truth values, as Dock.x hands it BOOLs)
    expect(!DMSwipeDownTakesPan(0, 1, 1, 2, 0) && DMSwipeDownTakesPan(0, 1, 1, 0, 0), "  ... the window's flag as a truth value");
    expect(!DMSwipeDownTakesPan(0, 1, 1, 0, 2) && DMSwipeDownTakesPan(1, 1, 0, 0, 2), "  ... Fix View's flag as a truth value");
    // (every combination: a finger's pan is always the swipe down; a pointer's scroll is it only with neither a window nor Fix View's page 1)
    int all = 1;
    for (unsigned long t = 0; t <= 2; t++) for (int a = 0; a <= 1; a++) for (int e = 0; e <= 1; e++) for (int w = 0; w <= 1; w++) for (int f = 0; f <= 1; f++) {
        int pointer = DMPanIsPointerScroll(t, a, e);
        if (DMSwipeDownTakesPan(t, a, e, w, f) != (pointer ? !(w || f) : 1)) all = 0;
    }
    expect(all, "  ... all 48 combinations of touches, askable, scroll event, window and Fix View");
    printf(fails ? "test-swipescroll.c: %d FAILED\n" : "test-swipescroll.c: all pass\n", fails);
    return fails ? 1 : 0;
}
