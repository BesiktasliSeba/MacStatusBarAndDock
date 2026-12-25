// MSBDTilePlace.h -- Settings > Windows & Multitasking > Drag Windows to Screen Edges to Tile (FB05 part B): a window dragged by its title bar and let go
// at a side of the screen, in a corner or in the menu bar takes the half, the quarter or the whole of the desktop. For every place that drags a window; where
// the place is and how the window gets there is the caller's (the Window menu's own frames). Nothing is shown before the let go. Main thread only.
#pragma once
#import <UIKit/UIKit.h>
#include "../common/TileZoneRule.h"

#define MSBD_TILE_API __attribute__((visibility("hidden")))

MSBD_TILE_API BOOL MSBDTileOn(void);   // the switch (off unless switched on): off, a drag asks nothing more
// Let go at a point of a desktop (its corner at 0, 0): the Window menu's name of the place that means, or nil: an ordinary drop. The menu bar's own
// switch is read here (desk.menuBar need not be set).
MSBD_TILE_API NSString *MSBDTileNameAt(CGPoint point, MSBDTileDesk desk);

// ---- the windows of Aerial, Zetsu and MilkyWay4, and our own (MSBDWindowState.x) ----
// At every state of a window's drag by its title bar, after the window has been moved and after the Recent Windows Strip was asked. at: the point on the
// screen, or NAN: read from the recognizer; before: the window's frame when the drag began, as its engine has it, or CGRectNull: the place kept for it.
// YES: let go at an edge, the window goes into its place, or, dragged out of a tile, gets its size from before the tile back: the drag's end is done,
// the caller leaves its snap and its records alone.
MSBD_TILE_API BOOL MSBDTileDrag(UIView *win, UIGestureRecognizer *g, UIGestureRecognizerState state, CGPoint at, CGRect before);
MSBD_TILE_API extern BOOL gMSBDTileLanding;   // (a window goes into its tile right now: its move is the spring of a thing put in its place, MotionSprings.h)
#define MSBD_TILE_NOWHERE CGPointMake(NAN, NAN)
