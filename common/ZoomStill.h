// ZoomStill.h -- FB06 part A (the version after 1.8.9.9): the green light's zoom geometry for every engine, plain C (Mac test tools/test-zoomstill.c,
// run by tools/test-zoomstill.sh). Green on a window: the window's picture, cut out of a still of the screen, grows at ONE scale for both sides
// until its content area fills the screen -- centred across, its top at the screen's top, the title bar sliding off the top --, so text and icons
// are never stretched. This is Aerial's zoom since 1.7.8 (DMAerialToFullScreen), moved here unchanged and now used by MilkyWay4's and Zetsu's
// greens as well, which grew the still with two scales (sx != sy: a window narrower than the screen's shape came out squeezed sideways or
// stretched). The way back: the full-screen picture shrinks into the window at one scale covering the window's content area (aspect-fill), its
// top at the content area's top, cropped by the window's frame where it overflows, never squeezed (it took the window's frame with two scales).
// Design: FB06 part A, the green light's zoom (one hold for the whole item, Rule B).
#pragma once
#include <CoreGraphics/CoreGraphics.h>
#include <math.h>

#ifndef MSBD_FB06_SHIPPED   // (hold switch, ONE for the item: 0 = 1.8.9.9 -- MilkyWay4 / Zetsu grow a two-scale still after a fixed 0.12 s and fade
#define MSBD_FB06_SHIPPED 1 //  at least 0.36 s after the app is in front, every green waits on 50 ms ticks, the way back squeezes the full-screen
#endif                      //  picture into the window, our own windows' minimize ends in a pop. Genie (FB06 part B) takes this same hold when built.)

// The frame a window's zoom view grows to (screen coordinates). from: the window as drawn; bar: how far below its top its content area starts
// (the content area goes to its bottom, full width); screen: the screen's size. One scale s for both sides, the least that makes the content area
// cover the screen; centred across, the content area's top at the screen's top. *scale: s. CGRectNull: nothing sensible to grow.
static inline CGRect MSBDZoomGrownFrame(CGRect from, CGFloat bar, CGSize screen, CGFloat *scale) {
    CGFloat ch = from.size.height - bar;
    if (!(from.size.width >= 1.0) || !(ch >= 1.0) || !(bar >= 0.0) || !(screen.width >= 1.0) || !(screen.height >= 1.0)) return CGRectNull;
    CGFloat s = fmax(screen.width / from.size.width, screen.height / ch);
    CGFloat sx = s, sy = s;   // (ONE scale for both sides: the window keeps its shape)
    if (scale) *scale = s;
    return CGRectMake((screen.width - from.size.width * sx) / 2.0, -bar * sy, from.size.width * sx, from.size.height * sy);
}
// The still's transform inside that zoom view: the still is screen-sized, its anchor at its top-left, placed at minus the window's origin (so the
// window's own part shows); grown by s about that anchor, the same part fills the grown view (s times larger).
static inline CGAffineTransform MSBDZoomStillTransform(CGRect from, CGFloat s) {
    return CGAffineTransformMake(s, 0, 0, s, from.origin.x * (1.0 - s), from.origin.y * (1.0 - s));
}
// The way back: where the full-screen picture (size full) sits inside the window it shrinks into (window size win, its content area starting bar
// below its top), in the window's own coordinates: one scale s covering the content area (aspect-fill), its top at the content area's top, centred
// across; what overflows is cropped by the window's frame. *scale: s. CGRectNull: nothing sensible.
static inline CGRect MSBDZoomBackFrame(CGSize full, CGSize win, CGFloat bar, CGFloat *scale) {
    CGFloat ch = win.height - bar;
    if (!(full.width >= 1.0) || !(full.height >= 1.0) || !(win.width >= 1.0) || !(ch >= 1.0) || !(bar >= 0.0)) return CGRectNull;
    CGFloat s = fmax(win.width / full.width, ch / full.height);
    CGFloat sx = s, sy = s;   // (ONE scale: the picture keeps the screen's shape)
    if (scale) *scale = s;
    return CGRectMake((win.width - full.width * sx) / 2.0, bar, full.width * sx, full.height * sy);
}
// How far below a window's top its content area starts, from what the engine's views say: a reading out of range (none, negative, more than half
// the window) counts as no bar, and the zoom grows the whole window (as a window without a title bar).
static inline CGFloat MSBDZoomBarFrom(CGFloat measured, CGFloat windowHeight) {
    return (measured > 0.0 && measured <= windowHeight / 2.0) ? measured : 0.0;
}
