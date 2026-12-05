// NativeTurn.h -- how a native windows' container is turned inside ITS OWN layer window (1.8.9.5, GitHub #22: Pin Window turned Finder's and the
// Trash's windows sideways on iPadOS 16).
// Plain C, so the Mac test (tools/test-nativeturn.c) runs this very code; statusbar/NativeWindow.h feeds it.
// Why: Finder, the Trash, TextEdit and Activity Monitor live in a container (a "rotator") inside a layer window of SpringBoard's orientation-window
// class. On iPadOS 16 such a window keeps the shape it had when it was made or last shown while the screen turns: the native windows' layer, made
// in landscape, stayed 1024 x 768 in portrait; the pinned windows' layer, made hidden, stayed 768 x 1024 in landscape (iPadOS 16.7.7, 4 Dec).
// So the two layers can lie differently on the screen at the same moment, and each container must undo the lie of the window it is IN. The
// pinned layer's container was given the other layer's turn and size: wherever the two lay differently, a pinned window was drawn a quarter or
// half turn off. The lie is measured, not assumed: where the window's (0,0) and (100,0) are on the screen (UIKit's own conversion, as DMMenuHost).
#ifndef MSBD_NATIVE_TURN_H
#define MSBD_NATIVE_TURN_H
#include <math.h>

typedef struct {
    double angle;   // the container's rotation (radians, CGAffineTransformMakeRotation's sign): undoes the window's lie
    double bw, bh;  // the container's bounds size: the screen's shape when turned, the window's own when not
    double cx, cy;  // its centre in the window's own space: the window's true centre, so the turned container fills it exactly
} MSBDNativeRotator;

// winW/winH: the layer window's bounds size. scrW/scrH: the screen's bounds size (the interface orientation's). (ox, oy) and (xx, xy): the
// window's points (0,0) and (100,0) converted to the screen's coordinate space. Anything not finite, or a window not on the screen (the two
// points closer than 50 pt), leaves the container unturned in the window's own shape -- the old reading for a window UIKit has not placed.
static inline MSBDNativeRotator MSBDNativeRotatorFor(double winW, double winH, double scrW, double scrH, double ox, double oy, double xx, double xy) {
    MSBDNativeRotator r = { 0.0, winW, winH, winW / 2.0, winH / 2.0 };
    double dx = xx - ox, dy = xy - oy;
    if (!isfinite(dx) || !isfinite(dy) || !isfinite(scrW) || !isfinite(scrH) || hypot(dx, dy) <= 50.0) return r;
    double q = round(atan2(dy, dx) / M_PI_2);
    if (fabs(q) < 0.5) return r;
    r.angle = -q * M_PI_2;
    r.bw = scrW; r.bh = scrH;
    return r;
}

// Where a point (px, py) of the container lands on the screen, through the container's turn about its centre and the window's measured lie
// (the window's x-axis is (xx-ox, xy-oy)/100 on the screen; its y-axis that turned a quarter clockwise, as UIKit's spaces are). For the tests and
// the debug log: the container is right when its (0,0) lands on the screen's (0,0) and its (bw, bh) on (scrW, scrH).
static inline void MSBDNativeRotatorToScreen(const MSBDNativeRotator *r, double ox, double oy, double xx, double xy, double px, double py, double *sx, double *sy) {
    double c = cos(r->angle), s = sin(r->angle);
    double lx = px - r->bw / 2.0, ly = py - r->bh / 2.0;
    double wx = r->cx + lx * c - ly * s, wy = r->cy + lx * s + ly * c;   // the point in the window's own space
    double ux = (xx - ox) / 100.0, uy = (xy - oy) / 100.0;               // the window's x-axis on the screen
    *sx = ox + wx * ux - wy * uy;
    *sy = oy + wx * uy + wy * ux;
}
#endif
