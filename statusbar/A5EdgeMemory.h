// A5EdgeMemory.h -- when Aerial 5's remembered frame of a window at a screen side is set to where the window is (MSBDLegacyEngines.x
// DMAerial5Watch), plain CoreGraphics so the Mac test (tools/test-a5edgememory.m) runs this very code.
//  - 385 (KT, 15.6.1, Aerial 5.1: "the Calculator window shakes a couple of times when I switch to it"; measured on iPadOS 15.6.1 with the RC's debug
//    build): a window at the left side stands 6 pt past the screen's edge on purpose (the Mac shape's invisible margin, x -6), but Aerial
//    remembered it at x 0 (_landscapeFrame {{0, 30}, {606, 733.5}} while the window was at {{-6, 30}, ...}). Every raise -- of it or of another
//    window -- ran a block Aerial queues, which slid the window to its remembered x 0 in an animation (three position writes, 303 instead of 297),
//    and the watcher put it back at x -6 without one 100-300 ms later ("Aerial's pull back onto the screen: put back", twice per switch on
//    iPadOS 17.5): a 6 pt jump right and back on every switch. With Aerial's memory written to x -6 (the a5state trigger) the same switches, both ways,
//    moved it by nothing.
//  - So a window whose frame is where we put it (want), past a side of the screen by no more than the margin, has Aerial's memory set to that
//    frame, and a window Aerial pulled back is put back with its memory too (DMAerial5SyncState: plain ivar writes, as the opening hold and the
//    fit pass do).
#ifndef MSBD_A5_EDGE_MEMORY_H
#define MSBD_A5_EDGE_MEMORY_H
#include <CoreGraphics/CoreGraphics.h>
#include <math.h>

// want: where we put the window; frame: where it is (the auto-hiding bar's shift taken out); screen: the screen's size; margin: the Mac shape's
// side margin (6 pt). YES: the frame is want (to half a point) and want reaches past the left or right side by more than nothing and no more
// than the margin.
static inline int MSBDA5EdgeKeepsMemory(CGRect want, CGRect frame, CGSize screen, CGFloat margin) {
    if (want.size.width < 150.0 || want.size.height < 150.0 || margin <= 0.0) return 0;
    if (fabs(frame.origin.x - want.origin.x) > 0.5 || fabs(frame.origin.y - want.origin.y) > 0.5 || fabs(frame.size.width - want.size.width) > 0.5 || fabs(frame.size.height - want.size.height) > 0.5) return 0;
    CGFloat left = -want.origin.x, right = want.origin.x + want.size.width - screen.width;
    return (left > 0.01 && left <= margin + 0.5) || (right > 0.01 && right <= margin + 0.5);
}

#endif
