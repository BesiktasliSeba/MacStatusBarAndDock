// test-tilezone.c -- 572: common/TileZoneRule.h, which place a window let go at an edge is given. Built and run by tools/test-tilezone.sh,
// which also builds it against broken copies of the header (each has to fail here).
#include <stdio.h>
#include <string.h>
#include "TileZoneRule.h"
static int checks, failed;
static void is(int got, int want, const char *what) {
    checks++;
    if (got != want) { failed++; printf("FAIL %s: %s, wanted %s\n", what, MSBDTileName(got) ? MSBDTileName(got) : "none", MSBDTileName(want) ? MSBDTileName(want) : "none"); }
}
static void yes(bool ok, const char *what) { checks++; if (!ok) { failed++; printf("FAIL %s\n", what); } }
// The desktops: the 12.9-inch iPad and the 11-inch one with the Dock below, the small one at the large menu bar, the 11-inch one upright, a TV.
static const MSBDTileDesk desks[] = {
    { 1366, 1024, 24, 939.5, 24, true, true, false, false },
    { 1194, 834, 24, 761.8, 24, true, true, false, false },
    { 1024, 768, 37, 700, 37, true, true, false, false },
    { 834, 1194, 24, 1120, 24, true, true, false, false },
    { 1920, 1080, 30, 990, 30, false, true, false, false },
};
int main(void) {
    for (unsigned i = 0; i < sizeof desks / sizeof *desks; i++) {
        MSBDTileDesk d = desks[i];
        double w = d.width, mid = (d.top + d.bottom) / 2, quarter = fmax(80, (d.bottom - d.top) / 4);
        for (int f = 0; f < 2; f++) {
            d.finger = f; double r = f ? 12 : 2;
            is(MSBDTileZoneAt(0, mid, &d), kMSBDTileLeft, "the left edge's middle is the left half");
            is(MSBDTileZoneAt(r, mid, &d), kMSBDTileLeft, "as far as the edge reaches");
            is(MSBDTileZoneAt(r + 1, mid, &d), kMSBDTileNone, "one point further is none");
            is(MSBDTileZoneAt(-5, mid, &d), kMSBDTileLeft, "past the edge counts as at it");
            is(MSBDTileZoneAt(w - 1, mid, &d), kMSBDTileRight, "the right edge's middle is the right half");
            is(MSBDTileZoneAt(w - r - 1, mid, &d), kMSBDTileNone, "the right edge reaches as far as the left");
            is(MSBDTileZoneAt(0, d.top + quarter - 2, &d), kMSBDTileTopLeft, "the top quarter of the left edge");
            is(MSBDTileZoneAt(0, d.top + quarter + 2, &d), kMSBDTileLeft, "below it, the half");
            is(MSBDTileZoneAt(w, d.top + quarter - 2, &d), kMSBDTileTopRight, "the top quarter of the right edge");
            is(MSBDTileZoneAt(0, d.bottom - quarter + 2, &d), kMSBDTileBottomLeft, "the bottom quarter of the left edge");
            is(MSBDTileZoneAt(w, d.height, &d), kMSBDTileBottomRight, "the screen's bottom right corner");
            is(MSBDTileZoneAt(1, 3, &d), kMSBDTileTopLeft, "the corner of the menu bar is the corner, not Fill");
            for (double x = w * 0.1; x < w * 0.95; x += w * 0.2) {
                is(MSBDTileZoneAt(x, d.height, &d), kMSBDTileNone, "the bottom edge is never a zone");
                is(MSBDTileZoneAt(x, d.bottom, &d), kMSBDTileNone, "nor the Dock's line");
                is(MSBDTileZoneAt(x, d.bar - 1, &d), kMSBDTileFill, "in the menu bar: Fill");
                is(MSBDTileZoneAt(x, d.bar + 1, &d), kMSBDTileNone, "under it: none");
                is(MSBDTileZoneAt(x, mid, &d), kMSBDTileNone, "the open desktop: none");
            }
            MSBDTileDesk o = d; o.menuBar = false;
            is(MSBDTileZoneAt(w / 2, 3, &o), kMSBDTileNone, "its switch off, the menu bar is none");
            is(MSBDTileZoneAt(0, mid, &o), kMSBDTileLeft, "... and the edges are as before");
            o = d; o.bar = 0; o.top = 0;
            is(MSBDTileZoneAt(w / 2, r, &o), kMSBDTileFill, "a bar that hides itself: the top edge fills");
            is(MSBDTileZoneAt(w / 2, r + 2, &o), kMSBDTileNone, "... only the edge");
            o = d; o.noLeft = true;
            is(MSBDTileZoneAt(0, mid, &o), kMSBDTileNone, "somebody else's left side");
            is(MSBDTileZoneAt(0, d.bottom - 5, &o), kMSBDTileNone, "... with its corners");
            is(MSBDTileZoneAt(w, mid, &o), kMSBDTileRight, "... the other side stays");
            o = d; o.noRight = true;
            is(MSBDTileZoneAt(w, mid, &o), kMSBDTileNone, "somebody else's right side");
            is(MSBDTileZoneAt(0, mid, &o), kMSBDTileLeft, "... the other side stays, too");
        }
    }
    MSBDTileDesk d = desks[0];
    is(MSBDTileZoneAt(NAN, 10, &d), kMSBDTileNone, "no point, no zone");
    is(MSBDTileZoneAt(0, INFINITY, &d), kMSBDTileNone, "no point, no zone (2)");
    is(MSBDTileZoneAt(0, 300, NULL), kMSBDTileNone, "no screen, no zone");
    { MSBDTileDesk z = { 0 }; is(MSBDTileZoneAt(0, 0, &z), kMSBDTileNone, "an empty screen, no zone"); }
    { MSBDTileDesk t = d; t.top = 400; t.bottom = 600; is(MSBDTileZoneAt(0, 470, &t), kMSBDTileTopLeft, "a low desktop: a corner is never under 80 pt"); is(MSBDTileZoneAt(0, 500, &t), kMSBDTileLeft, "... with a half between"); }

    // the names are the Window menu's, each once
    yes(!MSBDTileName(kMSBDTileNone) && !MSBDTileName(-1) && !MSBDTileName(kMSBDTileCount), "none has no name");
    for (int a = 1; a < kMSBDTileCount; a++) for (int b = a + 1; b < kMSBDTileCount; b++) yes(strcmp(MSBDTileName(a), MSBDTileName(b)) != 0, "every zone its own name");
    yes(!strcmp(MSBDTileName(kMSBDTileBottomLeft), "bottomleft") && !strcmp(MSBDTileName(kMSBDTileFill), "fill"), "the names");

    // dragged away: the grip keeps its share of the bar
    double x = 0;
    MSBDTileAway(0, 600, 300, 400, &x); yes(fabs(x - 100) < 1e-9, "held in the middle: the middle stays under the point");
    MSBDTileAway(600, 594, 610, 400, &x); yes(x <= 610 && x + 400 >= 610 && x > 600, "held at its left end: still there");
    MSBDTileAway(0, 600, 590, 400, &x); yes(x <= 590 && x + 400 >= 590, "held at its right end: the point stays on the bar");
    MSBDTileAway(0, 600, 900, 400, &x); yes(fabs(x - 500) < 1e-9, "past its end: the end");
    printf("%d checks, %d failed\n", checks, failed);
    return failed ? 1 : 0;
}
