// test-displayspage.c: the rules of Settings > Displays (common/DisplaysPage.h): every row of the display table has a place, the picture keeps both
// screens' shapes inside it at every width, the side a display is dropped at, the letters of a tile, a choice's steps, the words; and the resolution
// request of common/Ext15Engine.h. Built and run by tools/test-displayspage.sh.
#include <stdio.h>
#include "DisplaysPage.h"
#include "Ext15Engine.h"
static int checks, failed;
static void ok(int c, const char *what) { checks++; if (!c) failed++; printf("%s  %s\n", c ? "PASS" : "FAIL", what); }
static int inside(MSBDPageRect r, double W, double H, double label) { return r.x >= 0 && r.y >= 0 && r.x + r.w <= W + 0.01 && r.y + r.h + label <= H + 0.01; }
int main(void) {
    int all = 1, once = 1, needs = 1;
    for (int i = 0; i < MSBD_DISP_ROW_COUNT; i++) {
        const MSBDDispRow *r = MSBDDispRowAt(i);
        if (r->slot > MSBD_DISP_RELEASE || r->kind == kMSBDRowScale) continue;
        if (!MSBDPageRowFor(r->rowId)) { all = 0; printf("      no place: %s\n", r->rowId); }
    }
    for (int i = 0; i < MSBD_PAGE_ROW_COUNT; i++) {
        if (!MSBDDispRowById(kMSBDPageRows[i].rowId)) once = 0;
        for (int j = 0; j < i; j++) if (!strcmp(kMSBDPageRows[i].rowId, kMSBDPageRows[j].rowId)) once = 0;
    }
    ok(all, "every row of this release has a place on the page");
    ok(once, "each place is a row of the table, once");
    for (int g = 0; g < MSBD_PAGE_GROUP_COUNT; g++) { const MSBDPageRow *p = MSBDPageRowFor(MSBDPageGroupFooterRow(g)); if (!p || p->group != g) needs = 0; }
    ok(needs, "each group's words belong to a row of that group");
    ok(MSBDPageGroupFooterWith(2, 1, 1) == MSBDPageGroupFooter(2) && MSBDPageGroupFooterWith(2, 1, 0) == MSBDPageGroupFooter(2) && !MSBDPageGroupFooterWith(2, 0, 0) && !MSBDPageGroupFooterWith(0, 0, 1) && !MSBDPageGroupFooterWith(1, 0, 1), "a group's words come with their row");
    ok(MSBDPageGroupFooterWith(2, 0, 1) && !strstr(MSBDPageGroupFooterWith(2, 0, 1), "Window Size") && strstr(MSBDPageGroupFooter(2), MSBDPageGroupFooterWith(2, 0, 1)), "... with Zetsu, without Window Size, the desktop icons keep theirs, the same words");
    ok(!MSBDPageRowFor("SOMETHING_NEW") && !MSBDPageRowFor(NULL), "a row this page does not know has no place (it goes to the end, under its own title)");
    int fit = 1, shape = 1, apart = 1, larger = 1, order = 1;
    const double widths[] = { 290, 340, 420, 556, 700, 768 }, aspects[] = { 16.0 / 9, 16.0 / 10, 4.0 / 3, 21.0 / 9, 9.0 / 16 }, pads[] = { 4.0 / 3, 3.0 / 4, 1.43, 0.7 };
    for (int w = 0; w < 6; w++) for (int a = 0; a < 5; a++) for (int p = 0; p < 4; p++) for (int side = 0; side < 4; side++) {
        MSBDPageRect i, d; double W = widths[w], H = 276, label = 46;
        MSBDPagePlaces(W, H, pads[p], aspects[a], side, 18, label, &i, &d);
        if (!inside(i, W, H, label) || !inside(d, W, H, label)) { fit = 0; printf("      outside: width %.0f display %.2f iPad %.2f side %d\n", W, aspects[a], pads[p], side); }
        if (fabs(i.w / i.h - pads[p]) > 0.01 || fabs(d.w / d.h - aspects[a]) > 0.01) shape = 0;
        if (!(i.x + i.w <= d.x || d.x + d.w <= i.x || i.y + i.h + label <= d.y + 0.01 || d.y + d.h + label <= i.y + 0.01)) apart = 0;
        if (d.h <= i.h) larger = 0;
        double dx = d.x + d.w / 2 - i.x - i.w / 2, dy = d.y + d.h / 2 - i.y - i.h / 2;
        if (side == MSBDCrossLeft ? dx >= 0 : side == MSBDCrossRight ? dx <= 0 : side == MSBDCrossAbove ? dy >= 0 : dy <= 0) order = 0;
        if (MSBDPageSideOf(i, d.x + d.w / 2, d.y + d.h / 2, 99) != side) { order = 0; printf("      dropped where it stands: side %d read as %d\n", side, MSBDPageSideOf(i, d.x + d.w / 2, d.y + d.h / 2, 99)); }
    }
    ok(fit, "both screens and their names are inside the picture, at every width, shape and side");
    ok(shape, "... with their own shapes");
    ok(apart, "... beside each other, never over each other");
    ok(larger, "... the display the taller one");
    ok(order, "... on the side it is said to be; and let go right there the side stays");
    MSBDPageRect i, d = { 1, 1, 1, 1 };
    MSBDPagePlaces(700, 276, 4.0 / 3, 0, 0, 18, 46, &i, &d);
    ok(inside(i, 700, 276, 46) && d.w == 0 && fabs(i.x + i.w / 2 - 350) < 1, "no display: the iPad alone, in the middle");
    MSBDPageRect pad = { 100, 100, 80, 60 };
    ok(MSBDPageSideOf(pad, 145, 128, MSBDCrossLeft) == MSBDCrossLeft && MSBDPageSideOf(pad, 145, 128, MSBDCrossBelow) == MSBDCrossBelow, "let go on the iPad: the side it had");
    ok(MSBDPageSideOf(pad, 260, 140, 0) == MSBDCrossRight && MSBDPageSideOf(pad, 20, 110, 0) == MSBDCrossLeft && MSBDPageSideOf(pad, 150, 20, 3) == MSBDCrossAbove && MSBDPageSideOf(pad, 130, 260, 0) == MSBDCrossBelow, "let go right, left, above, below");
    ok(MSBDPageTileFont(2560, 2560) == 9.5 && MSBDPageTileFont(1280, 2560) == 17 && MSBDPageTileFont(1920, 2560) > 12 && MSBDPageTileFont(1920, 2560) < 13 && MSBDPageTileFont(0, 2560) == 12, "a tile's letters: large for few points, small for many");
    ok(MSBDPageStep(0.4, 3) == 0 && MSBDPageStep(0.6, 3) == 1 && MSBDPageStep(1.5, 3) == 2 && MSBDPageStep(9, 3) == 2 && MSBDPageStep(-1, 3) == 0, "a choice's slider takes the nearest step, never one outside");
    const char *texts[] = { MSBD_PAGE_TEXT_DRAG, MSBD_PAGE_TEXT_TAP, MSBD_PAGE_TEXT_IPAD, MSBD_PAGE_TEXT_CONNECT, MSBD_PAGE_TEXT_EXTENDED, MSBD_PAGE_TEXT_HDR, MSBD_PAGE_TEXT_ENGINE, MSBD_PAGE_TEXT_FOLLOWS, MSBD_PAGE_TEXT_KEPT, MSBD_PAGE_TEXT_ADVANCED, MSBD_PAGE_TEXT_SWITCH,
                            MSBDPageGroupFooter(0), MSBDPageGroupFooter(1), MSBDPageGroupFooter(2), MSBD_PAGE_TEXT_ICONS };
    int words = 1;
    for (int t = 0; t < (int)(sizeof texts / sizeof *texts); t++) if (!MSBDDispTextPublicOK(texts[t]) || texts[t][strlen(texts[t]) - 1] != '.') words = 0;
    ok(words, "the page's words: short plain sentences");
    // the resolution request
    unsigned long long now = 1800000000ULL, w = MSBDExt15AskWord(kMSBDExt15Res1080, now);
    ok(MSBDExt15AskRead(w, now) == kMSBDExt15Res1080 && MSBDExt15AskRead(MSBDExt15AskWord(kMSBDExt15ResFull, now), now + 3) == kMSBDExt15ResFull, "a resolution asked for is read, 1080p and full");
    ok(MSBDExt15AskRead(MSBDExt15AskWord(50, now), now) == 50 && MSBDExt15AskRead(MSBDExt15AskWord(120, now), now) == 120 && MSBDExt15AskRead(MSBDExt15AskWord(kMSBDExt15HDROn, now), now) == kMSBDExt15HDROn, "... a refresh rate by its number, High Dynamic Range");
    ok(MSBDExt15AskRead(MSBDExt15AskWord(kMSBDExt15Turn0, now), now) == kMSBDExt15Turn0 && MSBDExt15AskRead(MSBDExt15AskWord(kMSBDExt15Turn270, now), now) == kMSBDExt15Turn270 && !MSBDExt15RateOK(kMSBDExt15Turn270), "a rotation asked for is read, and is no rate");
    ok(!MSBDExt15AskRead(w, now + 11), "... one asked for long ago is not");
    ok(!MSBDExt15AskRead(w, now - 60) && !MSBDExt15AskRead(0, now) && !MSBDExt15AskRead(MSBDExt15AskWord(12, now), now), "... nor one from the future, nothing, or something else");
    printf("test-displayspage: %d checks, %d failed\n", checks, failed);
    return failed ? 1 : 0;
}
