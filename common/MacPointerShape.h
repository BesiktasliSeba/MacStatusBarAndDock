// common/MacPointerShape.h -- the Mac pointer's arrow for the iPadOS 15 desktop on an external display (statusbar/Ext15Desktop.m, whose cursor is a
// picture drawn by SpringBoard). The same drawing as MPCursorPath of statusbar/macpointer/MacPointer.x, the iPad's own pointer (tools/test-ext15scale.sh
// compares the two).
// In points at Pointer Size 1, the tip at (0, 0): the classic macOS shape, black with a white edge, a short tail and a soft shadow without an offset.
#ifndef MSBD_MAC_POINTER_SHAPE_H
#define MSBD_MAC_POINTER_SHAPE_H
#include <CoreGraphics/CoreGraphics.h>
#define MSBD_PTR_WIDTH          12.4
#define MSBD_PTR_HEIGHT         19.6
#define MSBD_PTR_EDGE           1.25    // the white edge
#define MSBD_PTR_SHADOW_RADIUS  1.6
#define MSBD_PTR_SHADOW_ALPHA   0.35
static inline CGMutablePathRef MSBDMacPointerPathCreate(void) {
    static const CGFloat x[7] = { 0, 0, 4.1, 6.9, 9.6, 6.9, 12.4 }, y[7] = { 0, 17.2, 13.3, 19.6, 18.4, 12.3, 12.3 };
    CGMutablePathRef p = CGPathCreateMutable();
    CGPathMoveToPoint(p, NULL, x[0], y[0]);
    for (int i = 1; i < 7; i++) CGPathAddLineToPoint(p, NULL, x[i], y[i]);
    CGPathCloseSubpath(p);
    return p;
}
#endif
