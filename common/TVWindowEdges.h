// TVWindowEdges.h -- a window of the iPadOS 15 desktop on an external display dragged by its edges and corners, as a Mac's window (statusbar/
// Ext15Desktop.m XBoxDragBegin / XBoxDragMove): which sides a press takes, the frame a drag gives, and where the window ends when it is let go. All in
// the desktop's own space (the display's pixels); k: its pixels for one point. Sides are WindowSnap.h's bits: 1 left, 2 right, 4 top, 8 bottom.
// Plain C on CoreGraphics, no state: the Mac test (tools/test-ext15edges.sh) runs these very functions.
#ifndef MSBD_TV_WINDOW_EDGES_H
#define MSBD_TV_WINDOW_EDGES_H
#include <CoreGraphics/CoreGraphics.h>
#include <math.h>

#define kMSBDTVEdgeOut    4.0    // points: an edge is taken from this far outside the window ...
#define kMSBDTVEdgeIn     3.0    // ... to this far inside it
#define kMSBDTVEdgeCorner 14.0   // along an edge, this near its end: the corner, both sides
#define kMSBDTVEdgeRound  8.0    // and this far into the corner itself: the window's corners are round, the point a person aims at lies inside

// The sides a press at p takes; 0: none (the window's inside, or beside it).
static inline unsigned MSBDTVEdgeSides(CGRect f, CGPoint p, CGFloat k) {
    CGFloat l = p.x - CGRectGetMinX(f), r = CGRectGetMaxX(f) - p.x, t = p.y - CGRectGetMinY(f), b = CGRectGetMaxY(f) - p.y;
    CGFloat out = -kMSBDTVEdgeOut * k, in = kMSBDTVEdgeIn * k, corner = kMSBDTVEdgeCorner * k, into = kMSBDTVEdgeRound * k;
    if (l < out || r < out || t < out || b < out) return 0;
    unsigned h = l <= r ? 1 : 2, v = t <= b ? 4 : 8;   // (the nearer side of each axis)
    CGFloat dh = fmin(l, r), dv = fmin(t, b);
    if (dh <= into && dv <= into) return h | v;
    if (dh <= in) return h | (dv <= corner ? v : 0);
    if (dv <= in) return v | (dh <= corner ? h : 0);
    return 0;
}
// The frame after a drag of those sides by d: the other sides stand still, the window never gets smaller than min, and its top never goes above top (the
// menu bar's line).
static inline CGRect MSBDTVEdgeDragged(CGRect f, unsigned sides, CGPoint d, CGSize min, CGFloat top) {
    CGFloat l = CGRectGetMinX(f), r = CGRectGetMaxX(f), t = CGRectGetMinY(f), b = CGRectGetMaxY(f);
    if (sides & 1) l = fmin(l + d.x, r - min.width); else if (sides & 2) r = fmax(r + d.x, l + min.width);
    if (sides & 4) t = fmin(fmax(top, t + d.y), b - min.height); else if (sides & 8) b = fmax(b + d.y, t + min.height);
    return CGRectMake(l, t, r - l, b - t);
}
// Let go at f, its size gone to whole video pixels (size): the side that was not dragged stands still. Only a side dragged to the desktop's own edge
// (area; within near) stays there, and the other one gives way by those few points.
static inline CGPoint MSBDTVEdgeLands(CGRect f, CGSize size, unsigned sides, CGRect area, CGFloat near) {
    CGPoint at = f.origin;
    if (sides & 1 ? CGRectGetMinX(f) > CGRectGetMinX(area) + near : (sides & 2) && fabs(CGRectGetMaxX(f) - CGRectGetMaxX(area)) <= near) at.x = CGRectGetMaxX(f) - size.width;
    if (sides & 4 ? CGRectGetMinY(f) > CGRectGetMinY(area) + near : (sides & 8) && fabs(CGRectGetMaxY(f) - CGRectGetMaxY(area)) <= near) at.y = CGRectGetMaxY(f) - size.height;
    return at;
}
#endif
