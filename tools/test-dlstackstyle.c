// test-dlstackstyle.c -- Downloads Stack Style (Tweak / Mac): the plain-C rules of common/DownloadsStackStyle.h (see test-dlstackstyle.sh).
#include <stdio.h>
#include <math.h>
#include "DownloadsStackStyle.h"

static int fails, checks;
#define CK(cond, ...) do { checks++; if (!(cond)) { fails++; printf("FAIL  "); printf(__VA_ARGS__); printf("\n"); } } while (0)

int main(void) {
    // the stored choice as built: only "mac" is the Mac style; never set, empty, anything else = the tweak's own (the default)
    CK(MSBDDLStyleRule(NULL) == MSBD_DL_STYLE_TWEAK, "never set -> Tweak");
    CK(MSBDDLStyleRule("") == MSBD_DL_STYLE_TWEAK, "empty -> Tweak");
    CK(MSBDDLStyleRule("tweak") == MSBD_DL_STYLE_TWEAK, "tweak -> Tweak");
    CK(MSBDDLStyleRule("mac") == MSBD_DL_STYLE_MAC, "mac -> Mac");
    CK(MSBDDLStyleRule("Mac") == MSBD_DL_STYLE_TWEAK && MSBDDLStyleRule("macx") == MSBD_DL_STYLE_TWEAK, "only the exact value");
    // the style in effect: 1.8.9.5 switches Stack Style off (MSBD_DL_STYLE_SHIPPED 0): the tweak's own for EVERY stored value, a stored "mac"
    // (from a test or an earlier build) included; where it ships, the stored choice as built
    CK(MSBD_DL_STYLE_SHIPPED == 0, "1.8.9.5: Stack Style switched off (MSBD_DL_STYLE_SHIPPED 0)");
    {
        static const char *const stored[] = { NULL, "", "tweak", "mac", "Mac", "MAC", "macx", " mac", "mac ", "grid", "fan", "1", "0", "true" };
        for (unsigned i = 0; i < sizeof stored / sizeof stored[0]; i++) {
            int want = MSBD_DL_STYLE_SHIPPED ? MSBDDLStyleRule(stored[i]) : MSBD_DL_STYLE_TWEAK;
            CK(MSBDDLStyleFromPref(stored[i]) == want, "stored %s%s%s -> %s", stored[i] ? "\"" : "", stored[i] ? stored[i] : "never set", stored[i] ? "\"" : "",
               want == MSBD_DL_STYLE_MAC ? "Mac" : "Tweak");
            if (!MSBD_DL_STYLE_SHIPPED) CK(MSBDDLStyleFromPref(stored[i]) == MSBD_DL_STYLE_TWEAK, "not shipped: stored %s reads as Tweak", stored[i] ? stored[i] : "never set");
        }
    }

    // Automatic: a fan for 1..9 items from a bottom Dock; a grid for none, for more, and beside a side Dock
    CK(MSBDDLMacView(0, 0) == MSBD_DL_VIEW_GRID, "no items -> grid (No Items)");
    for (unsigned long n = 1; n <= 9; n++) CK(MSBDDLMacView(n, 0) == MSBD_DL_VIEW_FAN, "%lu items, bottom Dock -> fan", n);
    for (unsigned long n = 10; n <= 400; n += 13) CK(MSBDDLMacView(n, 0) == MSBD_DL_VIEW_GRID, "%lu items -> grid", n);
    for (unsigned long n = 0; n <= 12; n++) CK(MSBDDLMacView(n, 1) == MSBD_DL_VIEW_GRID, "%lu items, side Dock -> grid", n);

    // the fan's fit over the stack: room for its items and Open in Finder on top, 1..9 items
    CK(MSBDDLFanFit(10.0, MSBD_DL_FAN_STEP) == 0, "no room -> 0");
    CK(MSBDDLFanFit(MSBD_DL_FAN_STEP, MSBD_DL_FAN_STEP) == 1, "one step -> 1");
    CK(MSBDDLFanFit(MSBD_DL_FAN_STEP * 3.0, MSBD_DL_FAN_STEP) == 2, "three steps -> 2 items + the top");
    CK(MSBDDLFanFit(MSBD_DL_FAN_STEP * 10.0, MSBD_DL_FAN_STEP) == 9, "ten steps -> 9 + the top");
    CK(MSBDDLFanFit(5000.0, MSBD_DL_FAN_STEP) == MSBD_DL_FAN_MAX, "a tall screen -> at most 9");
    CK(MSBDDLFanFit(500.0, 0.0) <= 1, "no step -> not more than one");
    for (double room = 0; room < 2000; room += 7.5) {   // (what fits never needs more than the room: items + the top row)
        int n = MSBDDLFanFit(room, MSBD_DL_FAN_STEP);
        CK(n >= 0 && n <= MSBD_DL_FAN_MAX, "fit in range at %.1f", room);
        if (n >= 1 && room >= 2 * MSBD_DL_FAN_STEP) CK((n + 1) * MSBD_DL_FAN_STEP <= room + 1e-9, "fit %d rows + top in %.1f pt", n, room);
    }
    // the fan's places: each item a step above the last, bending right more as it rises, the newest lowest
    double lastX = -1, lastY = 1, lastBend = -1;
    for (int i = 0; i < 9; i++) {
        double dx = 0, dy = 0;
        MSBDDLFanSlot(i, MSBD_DL_FAN_STEP, MSBD_DL_FAN_CURVE, &dx, &dy);
        CK(dy < lastY && fabs((lastY == 1 ? -0.5 * MSBD_DL_FAN_STEP : lastY - MSBD_DL_FAN_STEP) - dy) < 1e-9, "item %d a step above", i);
        CK(dx >= lastX, "item %d not left of the one under it", i);
        if (i >= 2) CK(dx - lastX >= lastBend, "item %d bends more than the one under it", i);
        lastBend = i ? dx - lastX : 0; lastX = dx; lastY = dy;
    }
    { double dx = 0, dy = 0; MSBDDLFanSlot(-3, MSBD_DL_FAN_STEP, MSBD_DL_FAN_CURVE, &dx, &dy); CK(dx == 0 && dy == -0.5 * MSBD_DL_FAN_STEP, "a negative index is the lowest"); }
    { double dx = 0; MSBDDLFanSlot(8, MSBD_DL_FAN_STEP, MSBD_DL_FAN_CURVE, &dx, NULL); CK(dx >= 40.0 && dx <= 80.0, "nine items lean %.0f pt at the top (the mini's gentle curve)", dx); }
    // moved to stay on the screen
    CK(MSBDDLFanShift(100, 900, 1024, 8) == 0, "fits -> no shift");
    CK(MSBDDLFanShift(100, 1050, 1024, 8) == -34, "past the right edge -> moved left");
    CK(MSBDDLFanShift(-20, 600, 1024, 8) == 28, "past the left edge -> moved right");

    // the grid: 3 to 5 columns, a square-ish block; rows shown up to the limit
    CK(MSBDDLGridCols(0) == 3 && MSBDDLGridCols(1) == 3 && MSBDDLGridCols(9) == 3, "few items -> 3 columns");
    CK(MSBDDLGridCols(10) == 4 && MSBDDLGridCols(16) == 4, "10..16 -> 4 columns");
    CK(MSBDDLGridCols(17) == 5 && MSBDDLGridCols(400) == 5, "more -> 5 columns");
    CK(MSBDDLGridRowsShown(0, 3, 4) == 1, "none -> one row's room (No Items)");
    CK(MSBDDLGridRowsShown(7, 3, 4) == 3, "7 in 3 columns -> 3 rows");
    CK(MSBDDLGridRowsShown(40, 5, 4) == 4, "40 in 5 columns, 4 at most -> 4 (scrolls)");
    CK(MSBDDLGridRowsShown(40, 5, 0) == 1 && MSBDDLGridRowsShown(5, 0, 4) == 4, "odd limits stay sane");

    // the pile: at most three, the newest straight on top, the others turned opposite ways
    CK(MSBDDLPileCount(0) == 0 && MSBDDLPileCount(2) == 2 && MSBDDLPileCount(3) == 3 && MSBDDLPileCount(40) == 3, "pile count");
    CK(MSBDDLPileAngleDeg(0) == 0.0 && MSBDDLPileAngleDeg(1) < 0.0 && MSBDDLPileAngleDeg(2) > 0.0, "pile angles");
    CK(fabs(MSBDDLPileAngleDeg(1)) <= 10.0 && fabs(MSBDDLPileAngleDeg(2)) <= 10.0, "a little turned");

    // the search's pause: runs only if no key came after it
    CK(MSBDDLSearchPauseFires(5, 5) && !MSBDDLSearchPauseFires(5, 6) && !MSBDDLSearchPauseFires(5, 4), "pause rule");
    CK(MSBD_DL_SEARCH_PAUSE_MS >= 80 && MSBD_DL_SEARCH_PAUSE_MS <= 150, "pause %d ms (the mini's 80, the audit's 120)", MSBD_DL_SEARCH_PAUSE_MS);
    CK(MSBD_DL_ROW_POOL_MAX >= 60, "the pool keeps at least a search's 60 shown rows");

    printf("%s  %d/%d rule checks\n", fails ? "FAIL" : "PASS", checks - fails, checks);
    return fails ? 1 : 0;
}
