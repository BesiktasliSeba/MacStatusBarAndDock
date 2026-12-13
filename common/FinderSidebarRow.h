// FinderSidebarRow.h -- Finder's sidebar row: where a row's icon and name go (220, 1.8.9.11). Plain C11 (CoreGraphics
// types only): Mac unit + sanitizer + render tested by tools/test-findersidebarrow.sh; used by the sidebar's cell
// (common/FinderSideCell.h, DMFinderSideCell).
//
// Why: the rows used UITableViewCell's own imageView / textLabel layout, and UIKit lays the two kinds of icon out
// differently: an SF symbol (Home, Jailbreak, Trash, iCleaner, the Favorites) is centred in a symbol slot (icon centre at
// the margin + 12 pt, the name at the margin + 39 pt), a bitmap -- a drive's picture (iPad, a connected drive) -- sits at
// the margin at its own width (centre at the margin + 9, the name at the margin + 33). The drive rows were 3 pt left with
// their names 6 pt left of every other row (measured in UIKit itself: tools/test-findersidebarrow.sh part 3).
//
// The rule, as a Mac's Finder sidebar: ONE icon slot for every row, whatever the icon is (a symbol, a drive's picture),
// each icon centred in it, and ONE leading edge for every name. The slot is 20 pt wide (a Mac's sidebar icon frame at the
// Medium size); its centre and the names' edge are where the symbol rows already were (20 / 47 pt from the row's
// leading edge: the Favorites do not move). An icon wider than the slot or taller than the row is scaled down to fit,
// aspect kept. Centring is geometric on the icon's own canvas: SF symbols carry their optical margins in their image, and
// the drive pictures are drawn centred in their square canvas (common/DriveIconDraw.h), so the canvas centre is the
// optical centre. Positions snap to the screen's pixel grid (common/PixelGrid.h rules: layout time only, each value
// rounded to 1/scale). Right-to-left: the same row mirrored.
#ifndef MSBD_FINDER_SIDEBAR_ROW_H
#define MSBD_FINDER_SIDEBAR_ROW_H
#include <CoreGraphics/CoreGraphics.h>
#include <stdbool.h>
#include <math.h>
#include "PixelGrid.h"

#define MSBD_SIDE_SLOT_X 10.0      // the icon slot's leading edge (pt from the row's leading edge)
#define MSBD_SIDE_SLOT_W 20.0      // the icon slot's width: the icon's centre is MSBD_SIDE_SLOT_X + MSBD_SIDE_SLOT_W / 2
#define MSBD_SIDE_ICON_MAX_H 20.0  // no icon taller than this (a 30 pt row keeps 5 pt above and below)
#define MSBD_SIDE_NAME_X 47.0      // every row's name starts here
#define MSBD_SIDE_NAME_TRAIL 8.0   // room kept after the name (before the row's end or its Eject button)

typedef struct { CGRect icon; CGRect name; } MSBDSideRowFrames;

static inline CGFloat MSBDSideIconCentreX(void) { return MSBD_SIDE_SLOT_X + MSBD_SIDE_SLOT_W * 0.5; }

// The icon's drawn size in the slot: its own size, scaled down (aspect kept) to fit MSBD_SIDE_SLOT_W x
// min(MSBD_SIDE_ICON_MAX_H, the row's height). No icon (or a size that is not a real size): 0 x 0.
static inline CGSize MSBDSideIconFit(CGSize glyph, CGFloat rowH) {
    if (!(glyph.width > 0.0) || !(glyph.height > 0.0) || !isfinite(glyph.width) || !isfinite(glyph.height)) return CGSizeMake(0.0, 0.0);
    CGFloat maxH = MSBD_SIDE_ICON_MAX_H;
    if (isfinite(rowH) && rowH > 0.0 && rowH < maxH) maxH = rowH;
    CGFloat k = 1.0;
    if (glyph.width * k > MSBD_SIDE_SLOT_W) k = MSBD_SIDE_SLOT_W / glyph.width;
    if (glyph.height * k > maxH) k = maxH / glyph.height;
    return CGSizeMake(glyph.width * k, glyph.height * k);
}

// A row of rowW x rowH points (the cell's content: it ends before an Eject button) with an icon of glyph's size.
// rtl: the row is laid out right to left. scale: the screen's scale (PixelGrid.h checks it).
static inline MSBDSideRowFrames MSBDSideRowLayout(CGFloat rowW, CGFloat rowH, CGSize glyph, bool rtl, CGFloat scale) {
    MSBDSideRowFrames f;
    if (!isfinite(rowW) || rowW < 0.0) rowW = 0.0;
    if (!isfinite(rowH) || rowH < 0.0) rowH = 0.0;
    CGSize g = MSBDSideIconFit(glyph, rowH);
    CGFloat ix = MSBDPixelRound(MSBDSideIconCentreX() - g.width * 0.5, scale);
    CGFloat iy = MSBDPixelRound((rowH - g.height) * 0.5, scale);
    CGFloat nameW = rowW - MSBD_SIDE_NAME_X - MSBD_SIDE_NAME_TRAIL;
    if (nameW < 0.0) nameW = 0.0;
    f.icon = CGRectMake(ix, iy, g.width, g.height);
    f.name = CGRectMake(MSBD_SIDE_NAME_X, 0.0, nameW, rowH);
    if (rtl) {   // (mirrored: the slot and the name's edge measured from the row's right end)
        f.icon.origin.x = MSBDPixelRound(rowW - MSBDSideIconCentreX() - g.width * 0.5, scale);
        f.name.origin.x = rowW - MSBD_SIDE_NAME_X - nameW;
    }
    return f;
}

#endif
