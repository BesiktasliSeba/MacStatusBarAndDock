// DisplayTurn.h -- the screen's interface orientation against the display's own space, in one place: a window's scene frame as its app reads it
// (1.7.7 item 2, StatusBar.x DMWindowFrameForApp / DMWindowFrameOnScreen) and the turn a still of the display needs (1.7.7 item 3, DMScreenStillView).
// Plain C on CoreGraphics, so the Mac test (tools/test-displayturn.c) runs this very code.
//  - The display's own space is portrait: w x h with w the short side (the M1: 834 x 1194). Interface orientation 1 is that space as it is, 2 turned
//    half round, 3 and 4 the two landscapes. On the screen (the interface's space) a point (x, y) of a landscape 3 screen is the display's (w - y, x),
//    of a landscape 4 screen (y, h - x), of 2 (w - x, h - y) -- iOS's fixed coordinate space (UIScreen fixedCoordinateSpace).
//  - A window's frame in a landscape scene's settings has its size turned to the scene (width = the window's height on the screen). Aerial 5 on
//    iPadOS 15 gives the window's place on the SCREEN with it; iOS's own apps read the frame in the display's space. MSBDFrameForApp turns it there
//    (landscapes only: the only ones it is used for), MSBDFrameOnScreen turns it back.
//  - A still: the render server draws the display as its panel lies (portrait up on the iPad 2, 16.7.7; landscape, interface orientation 3 up, on
//    the M1, 15.6.1). The picture turns by the interface's own turn from portrait, less the panel's; a quarter turn swaps its sides.
#pragma once
#include <CoreGraphics/CoreGraphics.h>
#include <math.h>

// The screen's terms -> the display's (landscape 3 and 4; any other orientation as it is). w, h: the display's short and long sides.
static inline CGRect MSBDFrameForApp(CGRect f, long o, CGFloat w, CGFloat h) {
    if (o == 3) return CGRectMake(w - f.origin.y - f.size.width, f.origin.x, f.size.width, f.size.height);
    if (o == 4) return CGRectMake(f.origin.y, h - f.origin.x - f.size.height, f.size.width, f.size.height);
    return f;
}
// The display's terms -> the screen's (MSBDFrameForApp turned back).
static inline CGRect MSBDFrameOnScreen(CGRect f, long o, CGFloat w, CGFloat h) {
    if (o == 3) return CGRectMake(f.origin.y, w - f.origin.x - f.size.width, f.size.width, f.size.height);
    if (o == 4) return CGRectMake(h - f.origin.y - f.size.height, f.origin.x, f.size.width, f.size.height);
    return f;
}
// ---- the terms a window engine's frame comes in (1.8.9.4) ----
// Aerial 5 works a window's scene frame out by converting the window's rect to SpringBoard's key window and then turning the size for a landscape
// scene. With the Home Screen in front the key window is the Home Screen's, in the interface's space: the place on the SCREEN with the turned
// size, the form MSBDFrameForApp takes. With a full-screen app in front the key window is the App Switcher's, which iPadOS 15 keeps in the
// display's own space (834 x 1194 on a landscape 11-inch iPad where the Home Screen's is 1194 x 834; read on the device, 1 Dec 2026): UIKit has turned
// place and size already, and the engine's turn of the size turns it back. That frame holds the place in the DISPLAY's terms and the window's
// size as on the screen: {{149, 125}, {931, 643}} where the Home Screen's form is {{125, 42}, {643, 931}}. Taken for the form above, its place
// was turned a second time ({{-222, 149}}) and the app got a 643 x 931 interface for a 931 x 643 window until the engine's next layout pass,
// 1 to 40 ms later: Photos and Music, split views, aborted in it (a window opened over a full-screen app: 4 of 4; over the Home Screen 0 of 22).
// The frame itself says which form it is: a landscape scene's frame holds the window's size turned, so one that fits the window as it is on the
// screen, and does not fit it turned, is in the display's terms. A window too near a square for that to tell keeps its form: its shape is the
// same both ways. StatusBar.x puts such a frame in the screen's terms where the engine's updates come in (DMWindowSettingsInScreenTerms).
// What fits: the engine's first frame is the window's app area (an app that starts: the window less its title strip and edges), or the whole
// window at the engine's opening scale (an app that already runs: {914.71, 647.96} for a 943 x 668 window, 97 %, the same device and day). The
// scale takes more than the title strip does from a wide window (41 points of a window as wide as a 12.9-inch screen), so the least a frame
// may be is counted from the scaled window, not from the window.
#define MSBD_WINDOW_FRAME_TERMS 1       // (tools/test-displayturn.c: this header knows both forms)
#define MSBD_WINDOW_CHROME_MAX 40.0     // (a window's app area is at most this much smaller than the window either way: its title strip and edges)
#define MSBD_WINDOW_OPEN_SCALE 0.97     // (the scale Aerial 5 opens a window at: its first frame for an app that already runs is the whole window at this scale)
static inline int MSBDSizeFitsWindow(CGFloat sw, CGFloat sh, CGSize window) {
    return sw <= window.width + 0.5 && sw >= window.width * MSBD_WINDOW_OPEN_SCALE - MSBD_WINDOW_CHROME_MAX
        && sh <= window.height + 0.5 && sh >= window.height * MSBD_WINDOW_OPEN_SCALE - MSBD_WINDOW_CHROME_MAX;
}
// f: a window's frame as it was sent; o: its scene's interface orientation; window: the window's own size on the screen.
static inline int MSBDWindowFrameInDisplayTerms(CGRect f, long o, CGSize window) {
    if (o != 3 && o != 4) return 0;   // (a portrait scene's size is not turned: one form)
    return MSBDSizeFitsWindow(f.size.width, f.size.height, window) && !MSBDSizeFitsWindow(f.size.height, f.size.width, window);
}
// Such a frame in the screen's terms with its size turned: the form every other frame of the window comes in (MSBDFrameForApp turns it once).
static inline CGRect MSBDWindowFrameFromDisplayTerms(CGRect f, long o, CGFloat w, CGFloat h) {
    return MSBDFrameOnScreen(CGRectMake(f.origin.x, f.origin.y, f.size.height, f.size.width), o, w, h);
}
// The turn a still of the display needs on a screen in interface orientation o (radians, UIKit's: positive is clockwise on the screen), for a
// panel of nativeW x nativeH points as the render server draws it.
static inline double MSBDStillAngle(long o, CGFloat nativeW, CGFloat nativeH) {
    double ui = o == 3 ? M_PI_2 : o == 4 ? -M_PI_2 : o == 2 ? M_PI : 0.0;
    return (nativeW > nativeH ? M_PI_2 : 0.0) - ui;
}
// A quarter turn (either way): the picture's sides swap.
static inline int MSBDStillQuarter(double angle) { return fabs(fabs(remainder(angle, M_PI)) - M_PI_2) < 0.01; }
