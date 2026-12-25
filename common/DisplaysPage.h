// DisplaysPage.h -- Settings > Displays (1.9.5): what the page shows and where, as plain C, so tools/test-displayspage.sh can ask the rules on the Mac:
// which rows go into which group and what they are called there (the rows themselves are common/DisplayRows.h's table, shared with the Display
// Settings window), the places of the iPad and its display in the picture, and the side a display was dragged to.
#pragma once
#include <math.h>
#include <string.h>
#include "DisplayRows.h"
#include "PointerCross.h"

// ---- the groups ----
enum { kMSBDPageGroupBar = 0, kMSBDPageGroupDock, kMSBDPageGroupDesktop, MSBD_PAGE_GROUP_COUNT };
typedef struct { const char *rowId, *title; int group; } MSBDPageRow;   // (under a header that says Dock, "Dock Size" is just "Size")
static const MSBDPageRow kMSBDPageRows[] = {
    { "MENU_BAR_SIZE", "Size", kMSBDPageGroupBar },
    { "AUTO_HIDE_MENU_BAR", "Automatically Hide and Show", kMSBDPageGroupBar },
    { "DOCK_SIZE", "Size", kMSBDPageGroupDock },
    { "MAGNIFICATION", "Magnification", kMSBDPageGroupDock },
    { "MAGNIFICATION_AMOUNT", "Magnification Size", kMSBDPageGroupDock },
    { "AUTO_HIDE_DOCK", "Automatically Hide and Show", kMSBDPageGroupDock },
    { "SHOW_TRASH", "Show Trash", kMSBDPageGroupDock },
    { "WINDOW_SIZE", "Window Size", kMSBDPageGroupDesktop },
    { "NEW_WINDOWS_FILL", "New Windows Fill the Display", kMSBDPageGroupDesktop },
    { "DESKTOP_ICONS", "Desktop Icons and Finder Windows", kMSBDPageGroupDesktop },
};
#define MSBD_PAGE_ROW_COUNT ((int)(sizeof(kMSBDPageRows) / sizeof(kMSBDPageRows[0])))
static inline const char *MSBDPageGroupTitle(int g) {
    return g == kMSBDPageGroupBar ? "Menu Bar" : g == kMSBDPageGroupDock ? "Dock" : "Desktop and Windows";
}
// The words under a group: what its rows do not say themselves. NULL: none.
static inline const char *MSBDPageGroupFooter(int g) {
    return g == kMSBDPageGroupBar ? "A new size applies the next time this display connects."
         : g == kMSBDPageGroupDock ? "The Trash is on for displays unless you switch it off here, even when it is off on the iPad."
         : "Window Size is for new windows. Apps in App Window Sizes open at their own size. Desktop icons and sticky notes need Show Desktop Icons on the iPad too.";
}
// The words belong to one row of the group: without it they are not shown.
static inline const char *MSBDPageGroupFooterRow(int g) { return g == kMSBDPageGroupBar ? "MENU_BAR_SIZE" : g == kMSBDPageGroupDock ? "SHOW_TRASH" : "WINDOW_SIZE"; }
// The words for the rows that are there: with Zetsu the last group has the desktop icons and no Window Size (its windows stay on the iPad).
#define MSBD_PAGE_TEXT_ICONS "Desktop icons and sticky notes need Show Desktop Icons on the iPad too."
static inline const char *MSBDPageGroupFooterWith(int g, int hasFooterRow, int hasIcons) {
    return hasFooterRow ? MSBDPageGroupFooter(g) : g == kMSBDPageGroupDesktop && hasIcons ? MSBD_PAGE_TEXT_ICONS : NULL;
}
// A table row that this list does not know (one added to the table later) still shows: at the end, under its own title.
static inline const MSBDPageRow *MSBDPageRowFor(const char *rowId) {
    for (int i = 0; rowId && i < MSBD_PAGE_ROW_COUNT; i++) if (strcmp(kMSBDPageRows[i].rowId, rowId) == 0) return &kMSBDPageRows[i];
    return NULL;
}

// ---- the picture ----
typedef struct { double x, y, w, h; } MSBDPageRect;
// The iPad and one display in a picture of that size: `side` where the display stands, seen from the iPad. aspects: width by height. Both keep their
// shapes, the display is the larger one, the pair stands in the middle, with `gap` between them and room of `label` under each for its name. The
// display alone when there is no iPad to draw is not a case; the iPad alone: displayAspect 0.
static inline void MSBDPagePlaces(double W, double H, double padAspect, double displayAspect, int side, double gap, double label, MSBDPageRect *pad, MSBDPageRect *display) {
    MSBDPageRect none = { 0, 0, 0, 0 };
    if (!(padAspect > 0)) padAspect = 4.0 / 3;
    double top = 18, freeH = fmax(20, H - 2 * top), freeW = fmax(40, W - 40);
    if (!(displayAspect > 0)) {
        double h = fmin(freeH - label, 130), w = h * padAspect;
        if (w > freeW) { w = freeW; h = w / padAspect; }
        *pad = (MSBDPageRect){ (W - w) / 2, (H - h - label) / 2, w, h };
        if (display) *display = none;
        return;
    }
    const double ratio = 0.62;   // (the iPad's height by the display's)
    if (side == MSBDCrossAbove || side == MSBDCrossBelow) {   // (one over the other: each name under its own picture)
        double dh = (freeH - 2 * label - gap) / (1 + ratio), dw = dh * displayAspect;
        if (dw > freeW) { dw = freeW; dh = dw / displayAspect; }
        double ph = dh * ratio, pw = ph * padAspect, all = dh + ph + 2 * label + gap, y = (H - all) / 2;
        bool above = side == MSBDCrossAbove;
        *display = (MSBDPageRect){ (W - dw) / 2, above ? y : y + ph + label + gap, dw, dh };
        *pad = (MSBDPageRect){ (W - pw) / 2, above ? y + dh + label + gap : y, pw, ph };
        return;
    }
    double dh = fmin(freeH - label, 165), dw = dh * displayAspect, ph = dh * ratio, pw = ph * padAspect;
    double all = dw + pw + gap;
    if (all > freeW) { double k = freeW / all; dh *= k; dw *= k; ph *= k; pw *= k; gap *= k; all = freeW; }
    double y = (H - dh - label) / 2, x = (W - all) / 2;
    bool left = side == MSBDCrossLeft;
    *display = (MSBDPageRect){ left ? x : x + pw + gap, y, dw, dh };
    *pad = (MSBDPageRect){ left ? x + dw + gap : x, y + (dh - ph) / 2, pw, ph };
}
// The side of the iPad a display was let go at: its middle from the iPad's, in the iPad's own proportions, so the corner between two sides is the
// iPad's corner. On the iPad itself (hardly moved off it) the side stays as it was.
static inline int MSBDPageSideOf(MSBDPageRect pad, double cx, double cy, int was) {
    double dx = (cx - (pad.x + pad.w / 2)) / fmax(1, pad.w / 2), dy = (cy - (pad.y + pad.h / 2)) / fmax(1, pad.h / 2);
    if (fabs(dx) < 0.6 && fabs(dy) < 0.6) return was;
    if (fabs(dx) >= fabs(dy)) return dx < 0 ? MSBDCrossLeft : MSBDCrossRight;
    return dy < 0 ? MSBDCrossAbove : MSBDCrossBelow;
}
// The letters in a size's tile: larger where fewer points fit (the width chosen by the widest offered; 17 down to 9.5 points for twice the room).
static inline double MSBDPageTileFont(double points, double widest) {
    if (!(points > 0) || !(widest > 0)) return 12;
    double f = 9.5 * widest / points;
    return f > 17 ? 17 : f < 9.5 ? 9.5 : f;
}
// A choice's slider: whole steps, the nearest one.
static inline int MSBDPageStep(double v, int choices) { int i = (int)floor(v + 0.5); return i < 0 ? 0 : i >= choices ? choices - 1 : i; }

// ---- its words ----
#define MSBD_PAGE_TEXT_DRAG      "Drag the display to the side of the iPad where it stands. The pointer goes over at that edge. If it doesn't, hold it against the iPad's top edge for a moment. Tap a display to see its settings."
#define MSBD_PAGE_TEXT_TAP       "Tap a display to see its settings. iPadOS keeps the arrangement in Display & Brightness."
#define MSBD_PAGE_TEXT_IPAD      "Brightness, appearance and text size of the iPad are in Display & Brightness."
#define MSBD_PAGE_TEXT_CONNECT   "Connect a display or use AirPlay."
#define MSBD_PAGE_TEXT_EXTENDED  "Extended Display is a second desktop with its own menu bar, Dock and windows. It is experimental and needs a mouse or trackpad."
#define MSBD_PAGE_TEXT_HDR       "High Dynamic Range can make the colors of the desktop look paler."
#define MSBD_PAGE_TEXT_ENGINE    "Extended Display needs the Aerial or Zetsu window engine."
#define MSBD_PAGE_TEXT_FOLLOWS   "This display then follows the settings of the iPad."
#define MSBD_PAGE_TEXT_KEPT      "The settings stay with each display and come back when you connect it."
#define MSBD_PAGE_TEXT_ADVANCED  "Sharpest uses every pixel of the display. 1080p can make video smoother. The iPad asks if you want to keep the new resolution."
#define MSBD_PAGE_TEXT_SWITCH    "With Display Settings off, every display uses the settings of the iPad."
