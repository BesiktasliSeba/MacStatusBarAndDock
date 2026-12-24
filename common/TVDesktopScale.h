// TVDesktopScale.h: how much room the iPadOS 15 desktop on an external display has (Settings > Displays, the Display menu there:
// Larger Text ... More Space). The desktop is laid out in points; a choice is its width in points, and every part of it, the menu bar, the Dock,
// the menus, the windows and the apps in them, is that size. One rule for SpringBoard (statusbar/Ext15Desktop.m) and Settings. Plain C, no state:
// tools/test-ext15scale.sh runs these very functions on the Mac.
#ifndef MSBD_TV_DESKTOP_SCALE_H
#define MSBD_TV_DESKTOP_SCALE_H
#include <math.h>
#include <stdio.h>

#define MSBD_TV_SIZES_KEY   "ext15Points"        // { a display's identifier: the width in points chosen for it }
#define MSBD_TV_DISPLAY_KEY "ext15Display"       // { id, w, h, points, turn }: the display the desktop was last built for (SpringBoard writes it, Settings reads it)
#define MSBD_TV_MODES_KEY   "ext15Modes"         // { id, rates, hz, canHDR, hdr }: what that display offers at its size and has now (SpringBoard writes it, Settings reads it)
#define MSBD_TV_MODE_KEY    "ext15ModeChoice"    // { a display's identifier: { hz, hdr } }: Refresh Rate and High Dynamic Range kept for it
// Refresh Rate and High Dynamic Range on iPadOS 15: in debug builds only, until an iPad with iPadOS 15 has shown them right on a real display. A release
// build has no rows for them, no way to ask for them, and does not read what a debug build kept: the display's mode is the resolution rules' alone.
#ifndef MSBD_TV_MODES
#if DEBUG
#define MSBD_TV_MODES 1
#else
#define MSBD_TV_MODES 0
#endif
#endif
#define MSBD_TV_FRAMES_POINTS_KEY "ext15FramePoints"   // { bundle: the desktop's width in points when the app's window frame (ext15Frames) was kept }

#define MSBD_TV_SIZE_COUNT 3
static inline int MSBDTVSizeAt(int i) { static const int w[MSBD_TV_SIZE_COUNT] = { 1280, 1920, 2560 }; return i >= 0 && i < MSBD_TV_SIZE_COUNT ? w[i] : 0; }
// Is a width offered on a display that many pixels wide? Never more points than pixels (text smaller than the display can draw).
static inline int MSBDTVSizeOffered(double px, int points) {
    for (int i = 0; i < MSBD_TV_SIZE_COUNT; i++) if (MSBDTVSizeAt(i) == points) return px >= points - 0.5;
    return 0;
}
// The words of size i on a display of w x h pixels (the Display menu's row and Settings' value): the smallest and the largest one it offers by what
// they do. 0: that display does not offer it.
static inline int MSBDTVSizeTitle(int i, double w, double h, char *out, int n) {
    int points = MSBDTVSizeAt(i), first = -1, last = -1;
    if (!(h >= 1) || !MSBDTVSizeOffered(w, points)) return 0;
    for (int j = 0; j < MSBD_TV_SIZE_COUNT; j++) if (MSBDTVSizeOffered(w, MSBDTVSizeAt(j))) { if (first < 0) first = j; last = j; }
    snprintf(out, (size_t)n, "%s%d x %.0f%s", i == first ? "Larger Text (" : i == last ? "More Space (" : "", points, round(points * h / w), i == first || i == last ? ")" : "");
    return 1;
}
// The width without a choice: 2560 points on every display with that many pixels or more (a 4K TV: the size a Mac's desktop has there),
// else one point a pixel (1920 on a 1080p display).
static inline double MSBDTVDefaultPoints(double px) { return px >= 2560 ? 2560 : px >= 1 ? px : 0; }
// The width in points of a desktop on a display `px` pixels wide; chosen: the stored choice, 0 = none. A choice that display does not offer
// (made on another one, or a damaged value) counts as none.
static inline double MSBDTVPoints(double px, int chosen) { return MSBDTVSizeOffered(px, chosen) ? chosen : MSBDTVDefaultPoints(px); }
// The display's pixels for one point of the desktop (1 on a 2560 x 1440 display with 2560 points, 1.5 on a 4K one, 2 for Larger Text there).
static inline double MSBDTVScale(double px, double points) { return points >= 1 && px >= 1 ? px / points : 1; }
// The scale things are drawn at for that: whole, never less than the display shows (1.33 and 1.5 are drawn at 2 and made smaller, as macOS does).
static inline double MSBDTVDrawScale(double scale) { double d = ceil(scale - 0.01); return d < 1 ? 1 : d > 3 ? 3 : d; }
// An app that can only be full screen (games) keeps the size it always had there, whatever the desktop's: every pixel of the display, its own
// controls big enough for a TV.
static inline double MSBDTVFullAppScale(double px) { return px > 2000 ? 2 : 1; }
// How many pixels the pointer moves on the display for one point of motion: the display's, not the desktop's, so it crosses a TV as fast at every size.
static inline double MSBDTVPointerGain(double px) { return px > 2000 ? 2 : 1; }

// A scene's size in points whose frame ends on whole pixels: width a multiple of 16, height of 4 (video frames, Ext15Desktop.m XSnapSceneSize), and
// three times that where a point is a third of something (1280 or 2560 points on 3840 are fine, 1920 on 2560 is not).
static inline double MSBDTVSnap(double v, double step, double scale) {
    double px = step * scale;
    if (fabs(px - round(px)) > 0.001) step *= 3;
    return round(v / step) * step;
}

// A window's place kept at one desktop size, used at another: fractions of the desktop in x, y, w, h, the widths in points then (0: kept by a
// version that did not say: the size it had then) and now, and the size a new window has (fractions). As on a Mac the window keeps its size in
// points, so it takes less of a desktop with more room -- but never less than a new window has, unless it was smaller already --, its middle
// stays where it was, and all of it stays on the desktop. 1: changed.
static inline int MSBDTVFrameConvert(double *x, double *y, double *w, double *h, double from, double to, double px, double newW, double newH) {
    if (from < 1) from = px / MSBDTVFullAppScale(px);
    if (from < 1 || to < 1 || fabs(from - to) < 1) return 0;
    double r = from / to, cx = *x + *w / 2, cy = *y + *h / 2;
    double nw = fmax(*w * r, fmin(*w, newW)), nh = fmax(*h * r, fmin(*h, newH));
    nw = fmin(nw, 0.98); nh = fmin(nh, 0.92);
    *x = fmax(0, fmin(1 - nw, cx - nw / 2)); *y = fmax(0, fmin(1 - nh, cy - nh / 2)); *w = nw; *h = nh;
    return 1;
}
// ... and none of it under the Dock: top and end of the desktop's free height, fractions. A window that is taller than that gets all of it.
static inline void MSBDTVFrameAboveDock(double *y, double *h, double top, double end) {
    if (!(end > top) || *y + *h <= end) return;
    *h = fmin(*h, end - top); *y = fmax(top, end - *h);
}
#endif
