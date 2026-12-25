// TileZoneRule.h -- 572 (FB05): a window dragged by its title bar to the screen's edge, to a corner or into the menu bar takes that place when it is let go.
// The rule only, in plain C: which place a point means. No UIKit, no clock; tools/test-tilezone.c runs it. The places themselves are the Window menu's
// (DMLayoutFrameInArea and each engine's own smallest window): this file only names one. Nothing is shown before the let go (KT, 24 Dec).
//
// Zones. A side of the screen: within 12 pt for a finger, 2 pt for a pointer (which stops at the edge). Its top or bottom quarter (at least 80 pt of
// the desktop's height) is the corner. The menu bar: Fill, as on a Mac; while the bar hides itself, the top 12 / 2 pt. The bottom edge is never one:
// the Dock and the Home gesture are there. A side that is somebody else's -- the Recent Windows Strip's, one that leads to another display -- is none.
#ifndef MSBD_TILE_ZONE_RULE_H
#define MSBD_TILE_ZONE_RULE_H
#include <math.h>
#include <stdbool.h>
#include <stddef.h>

#define kMSBDTileEdgeKey "tileByEdgeDrag"         // Drag Windows to Screen Edges to Tile: off unless switched on
#define kMSBDTileMenuBarKey "tileByMenuBarDrag"   // Drag Windows to Menu Bar to Fill Screen: on, and used only while the first one is on

#define kMSBDTileReachFinger 12.0
#define kMSBDTileReachPointer 2.0
#define kMSBDTileCornerLeast 80.0
#define kMSBDTileAwayBy 8.0      // a window dragged no further than this goes nowhere: not into a place at an edge it began beside, not out of its tile

typedef enum {
    kMSBDTileNone = 0, kMSBDTileLeft, kMSBDTileRight, kMSBDTileFill,
    kMSBDTileTopLeft, kMSBDTileTopRight, kMSBDTileBottomLeft, kMSBDTileBottomRight, kMSBDTileCount
} MSBDTileZone;

// The Window menu's name of a zone's place (NULL: none).
static inline const char *MSBDTileName(int zone) {
    static const char *const names[kMSBDTileCount] = { NULL, "left", "right", "fill", "topleft", "topright", "bottomleft", "bottomright" };
    return zone > kMSBDTileNone && zone < kMSBDTileCount ? names[zone] : NULL;
}

// One screen as a drag finds it: in its desktop's points, its corner at 0, 0.
typedef struct {
    double width, height;    // the screen
    double top, bottom;      // the desktop: from under the menu bar to where a window ends above the Dock
    double bar;              // the menu bar's height; 0 while it hides itself
    bool finger;             // a finger; else a pointer
    bool menuBar;            // the menu bar is a zone (its own switch)
    bool noLeft, noRight;    // that side is somebody else's
} MSBDTileDesk;

// The zone at a point.
static inline int MSBDTileZoneAt(double x, double y, const MSBDTileDesk *d) {
    if (!d || !isfinite(x) || !isfinite(y) || !(d->width > 1.0) || !(d->height > 1.0) || !(d->bottom > d->top)) return kMSBDTileNone;
    double reach = d->finger ? kMSBDTileReachFinger : kMSBDTileReachPointer;
    bool left = !d->noLeft && x <= reach, right = !d->noRight && x >= d->width - reach;
    if (left && right) return kMSBDTileNone;   // (no screen of ours: narrower than its two edges)
    if (left || right) {
        double corner = fmax(kMSBDTileCornerLeast, (d->bottom - d->top) / 4.0);
        if (y < d->top + corner) return left ? kMSBDTileTopLeft : kMSBDTileTopRight;
        if (y > d->bottom - corner) return left ? kMSBDTileBottomLeft : kMSBDTileBottomRight;
        return left ? kMSBDTileLeft : kMSBDTileRight;
    }
    if (d->menuBar && y <= (d->bar > 0.5 ? d->bar : reach)) return kMSBDTileFill;
    return kMSBDTileNone;
}

// A tiled window dragged away: its frame at the size from before the tile, the grip at the same share of the title bar's width and at the same height
// in the bar. window: its frame now; x: the point; size: the size from before.
static inline void MSBDTileAway(double winX, double winW, double x, double sizeW, double *newX) {
    double share = winW > 1.0 ? fmin(1.0, fmax(0.0, (x - winX) / winW)) : 0.5;
    if (newX) *newX = x - share * sizeW;
}
#endif
