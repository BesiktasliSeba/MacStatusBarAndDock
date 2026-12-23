// DockHomeBarRule.h -- where the home bar sits when the Home Bar switch is on and our Dock is on screen: a working home bar under the Dock,
// placed in the Dock's Gap to Screen Edge. Plain C on CoreGraphics, no host API calls, so the Mac test (tools/test-dockhomebar.sh) runs this very
// code. Screen points, y down from the top edge.
// Geometry: the Dock's lower edge is dockBottomGap points above the screen's bottom edge (dock/Dock.x: the platter's bottom is bounds.maxY - gap
// - height; stored 0 to 40 pt, default 6, Settings slider 0 to 24). With room between them the bar is centred in that gap, horizontally and
// vertically: measured iPad pill height kMSBDDockHomeBarHeight (5.5 pt, overrideable per OS via barHeight) with kMSBDDockHomeBarBreath (3 pt)
// clear above and below it, kMSBDDockHomeBarRoom (11.5 pt) in all. Callers snap the returned origin to 1/scale via common/PixelGrid.h at layout
// time (a 5.5 pt bar in an integer gap produces quarter-point y values that would otherwise sit on half-pixels at 2x).
// Small gap (dockBottomGap under the bar's height + breathing room, 11.5 pt for the default 5.5 pt pill), two candidates:
//  - Floor Gap (MSBDDockHomeBarFloorGap, recommended): the Dock keeps at least the room the bar needs while the switch is on. Its gap becomes
//    room (11.5 pt for 5.5 pt pill) and the bar is centred in it: 3 pt clear above and below. The bar's frame is the same for every gap at or
//    below room, so the Dock moves up and the bar stays put.
//  - Overlap (MSBDDockHomeBarOverlap): the Dock keeps the gap setting. The bar keeps 3 pt clear of the screen's bottom edge (its bottom 3 pt
//    above that edge, its top 8.5 pt above it for a 5.5 pt pill); the Dock's lower edge comes down over it. overlap reports the part of the bar
//    over the Dock: the whole 5.5 pt bar at a gap of 3 pt or less, 2.5 pt at the default gap 6, none from 8.5 pt up (8.5 to 11.5 pt still leaves
//    less than 3 pt of breathing room above the bar).
// A Dock at a side (Left or Right in landscape on the main display) is not at the bottom: the bar rests where iPadOS draws its own bottom bar,
// its top 13 pt above the screen's bottom edge (measured across iPadOS 15, 16 and 18: 821 on an 834 pt screen, 1011 on a 1024 pt screen, 1181 on
// an 1194 pt screen), and the gap setting stays the Dock's own distance from its side edge, not floored. Portrait (MSBDDockSideFor) always places
// the Dock at the bottom. An external display's Dock (otherDisplay) has no bar of ours: its Home would act on the iPad's screen, not on that display.
// Switch off, Home-button device with no home bar (deviceHasHomeBar = false), our Dock part off, or a state that keeps iPadOS's own bar (a
// full-screen window or app, the Lock Screen): no bar of ours is placed (CGRectNull), leaving iPadOS's own bar and macsettings/HomeBar.x's show
// or hide as today and never flooring the Dock gap: a Dock that comes up over a full-screen app would otherwise cut iPadOS's own bar in half.
// The bar's real width (and optional height; 0 uses 5.5 pt) is passed in; nonsensical or off-screen dimensions fail closed to CGRectNull.
// Used by dock/DockHomeBar.m, which holds SpringBoard's own bar view (SBHomeGrabberView) in the Dock.
#ifndef MSBD_DOCK_HOME_BAR_RULE_H
#define MSBD_DOCK_HOME_BAR_RULE_H
#include <CoreGraphics/CoreGraphics.h>
#include <math.h>
#include <stdbool.h>
#include <string.h>
#include "DockSide.h"

#define kMSBDDockHomeBarHeight 5.5
#define kMSBDDockHomeBarBreath 3.0
#define kMSBDDockHomeBarRoom (kMSBDDockHomeBarHeight + 2.0 * kMSBDDockHomeBarBreath)   // 11.5
#define kMSBDDockHomeBarStockTop 13.0
#define kMSBDDockHomeBarGapDefault 6.0
#define kMSBDDockHomeBarGapMax 40.0

enum { MSBDDockHomeBarFloorGap = 0, MSBDDockHomeBarOverlap = 1 };

typedef struct {
    bool homeBarOn;         // showHomeBar, read live
    bool deviceHasHomeBar;  // false on Home-button devices with no pill (pill state == 1): never place a bar or floor the Dock
    bool ourDockOn;         // our Dock part is on and has the Dock laid out
    bool ipadOwnBar;        // iPadOS's own bar is in use here (full-screen window or app, Lock Screen): leave it as today
    bool otherDisplay;      // an external display's Dock: no bar of ours there
    int dockPosition;       // stored dockPosition: MSBDDockBottom, MSBDDockLeft or MSBDDockRight
    double dockBottomGap;   // Gap to Screen Edge setting, points (clamped like dock/Dock.x)
    CGSize screen;          // screen points in the current orientation
    double barWidth;        // the home bar view's width in points (must fit within screen.width)
    double barHeight;       // the home bar view's height in points (0 uses default kMSBDDockHomeBarHeight 5.5)
    int smallGap;           // MSBDDockHomeBarFloorGap or MSBDDockHomeBarOverlap
} MSBDDockHomeBarFacts;

typedef struct {
    CGRect bar;             // CGRectNull: this rule places no bar
    double dockGap;         // the gap the Dock is placed with (floored under Floor Gap, always in [0, 40])
    double overlap;         // points of the bar over the Dock's lower edge (Overlap, small gap), else 0
} MSBDDockHomeBarPlace;

// The stored gap as dock/Dock.x clamps it: 0 to 40 pt, default 6 for a value that is not a number; clears -0.0.
static inline double MSBDDockHomeBarClampGap(double stored) {
    if (!isfinite(stored)) return kMSBDDockHomeBarGapDefault;
    if (stored <= 0.0) return 0.0;
    if (stored > kMSBDDockHomeBarGapMax) return kMSBDDockHomeBarGapMax;
    return stored;
}

// Effective pill height: 0.0 selects the measured default (5.5 pt); negative or non-finite returns 0.0 (invalid).
static inline double MSBDDockHomeBarResolveHeight(double barHeight) {
    if (!isfinite(barHeight) || barHeight < 0.0) return 0.0;
    return barHeight == 0.0 ? kMSBDDockHomeBarHeight : barHeight;
}

// Minimum bottom gap needed for a pill of barHeight with breathing room above and below (0.0 if barHeight is invalid).
static inline double MSBDDockHomeBarRoomFor(double barHeight) {
    double h = MSBDDockHomeBarResolveHeight(barHeight);
    return h > 0.0 ? h + 2.0 * kMSBDDockHomeBarBreath : 0.0;
}

static inline MSBDDockHomeBarPlace MSBDDockHomeBarPlacement(MSBDDockHomeBarFacts f) {
    MSBDDockHomeBarPlace none = { CGRectNull, MSBDDockHomeBarClampGap(f.dockBottomGap), 0.0 };
    if (!isfinite(f.screen.width) || !isfinite(f.screen.height) || !(f.screen.width > 0.0) || !(f.screen.height > 0.0)) return none;
    if (!f.homeBarOn || !f.deviceHasHomeBar || !f.ourDockOn || f.ipadOwnBar || f.otherDisplay) return none;
    if (!isfinite(f.barWidth) || !(f.barWidth > 0.0) || f.barWidth > f.screen.width) return none;
    double h = MSBDDockHomeBarResolveHeight(f.barHeight);
    if (!(h > 0.0)) return none;
    int side = MSBDDockSideFor(f.dockPosition, f.screen.width, f.screen.height);
    double w = f.barWidth, bottom = f.screen.height;
    double x = (f.screen.width - w) / 2.0;
    if (side != MSBDDockBottom) {   // (the Dock stands at a side: the bottom bar rests at iPadOS's own place)
        if (bottom < kMSBDDockHomeBarStockTop || h > kMSBDDockHomeBarStockTop) return none;
        MSBDDockHomeBarPlace p = { CGRectMake(x, bottom - kMSBDDockHomeBarStockTop, w, h), none.dockGap, 0.0 };
        return p;
    }
    double room = h + 2.0 * kMSBDDockHomeBarBreath;
    if (room > kMSBDDockHomeBarGapMax || bottom < room) return none;
    int policy = f.smallGap == MSBDDockHomeBarOverlap ? MSBDDockHomeBarOverlap : MSBDDockHomeBarFloorGap;
    double gap = none.dockGap;
    if (policy == MSBDDockHomeBarFloorGap && gap < room) gap = room;
    if (bottom < gap) return none;
    double top = bottom - gap / 2.0 - h / 2.0;                 // centred between the Dock's lower edge and the screen edge
    double cap = bottom - h - kMSBDDockHomeBarBreath;          // never closer than the breathing room to the screen's bottom edge
    if (top > cap) top = cap;
    if (top < 0.0 || top + h > bottom) return none;
    CGRect bar = CGRectMake(x, top, w, h);
    double overlap = 0.0, dockBottom = bottom - gap;
    if (top < dockBottom) {
        double low = fmin(top + h, dockBottom);
        if (low > top) overlap = low - top;
    }
    MSBDDockHomeBarPlace p = { bar, gap, overlap };
    return p;
}

// The frame of SpringBoard's bar view for a bar at `bar` (same coordinates). SpringBoard's view is as wide as the screen (its width decides the bar's)
// and draws the bar in its middle, edgeSpacing above its own lower edge (-[SBHomeGrabberView grabberFrameForBounds:]): its top is the bar's top, so it
// never lies over the Dock. CGRectNull for nonsense.
static inline CGRect MSBDDockHomeBarViewFrame(CGRect bar, double width, double edgeSpacing) {
    if (CGRectIsNull(bar) || !isfinite(width) || !(width > 0.0) || !isfinite(edgeSpacing) || edgeSpacing < 0.0 || edgeSpacing > kMSBDDockHomeBarGapMax) return CGRectNull;
    if (!isfinite(bar.origin.y) || !isfinite(bar.origin.x) || !(bar.size.height > 0.0)) return CGRectNull;
    return CGRectMake(bar.origin.x + bar.size.width / 2.0 - width / 2.0, bar.origin.y, width, bar.size.height + edgeSpacing);
}

// What the pointer may take of SpringBoard's click area. That area is larger than the bar and reaches up over the Dock's icons: a click on the lower part of an
// icon would open the app and go Home too. Only the strip between the Dock's lower edge and the screen's bottom edge is the bar's (top and bottom in the
// area's own coordinates). CGRectZero: nothing.
static inline CGRect MSBDDockHomeBarHitIn(CGRect hit, double top, double bottom) {
    if (CGRectIsNull(hit) || !isfinite(hit.origin.x) || !isfinite(hit.origin.y) || !isfinite(hit.size.width) || !isfinite(hit.size.height)) return CGRectZero;
    if (!isfinite(top) || !isfinite(bottom) || !(bottom > top)) return CGRectZero;
    double y0 = fmax(CGRectGetMinY(hit), top), y1 = fmin(CGRectGetMaxY(hit), bottom);
    return y1 > y0 && hit.size.width > 0.0 ? CGRectMake(CGRectGetMinX(hit), y0, CGRectGetWidth(hit), y1 - y0) : CGRectZero;
}
// The same cut where SpringBoard keeps the area itself and asks only for its margins around the bar (iPadOS 18): bar is the bar as SpringBoard says it, top
// and bottom its margins (below 0: outwards), and they come back so that the area ends at the strip. The cut has to be in the answer: an area that is
// changed afterwards is a change SpringBoard lays the bar out for again, which sets its own area again, and so on without end (22 Dec: SpringBoard stood
// still). Nothing of the strip left: an area without height.
static inline void MSBDDockHomeBarMargins(CGRect bar, double stripTop, double stripBottom, double *top, double *bottom) {
    double y0 = CGRectGetMinY(bar) + *top, y1 = CGRectGetMaxY(bar) - *bottom;
    bool some = !CGRectIsNull(bar) && isfinite(y0) && isfinite(y1) && isfinite(stripTop) && isfinite(stripBottom) && fmin(y1, stripBottom) > fmax(y0, stripTop);
    if (!some) { *top = 0.0; *bottom = CGRectIsNull(bar) || !isfinite(bar.size.height) ? 0.0 : bar.size.height; return; }
    if (y0 < stripTop) *top = stripTop - CGRectGetMinY(bar);
    if (y1 > stripBottom) *bottom = CGRectGetMaxY(bar) - stripBottom;
}
// How often SpringBoard may ask for the area within one turn of the main thread (a layout asks a few times). More than this is a layout that does not
// settle: from then on the bar has no area at all, always the same answer, and the turn ends.
#define kMSBDDockHomeBarAsksMax 400
static inline bool MSBDDockHomeBarMayAnswer(int *asked, bool *stopped) {
    if (!*stopped && ++*asked > kMSBDDockHomeBarAsksMax) *stopped = true;
    return !*stopped;
}
static inline bool MSBDDockHomeBarHitsAt(double y, double top, double bottom) { return isfinite(y) && isfinite(top) && isfinite(bottom) && y >= top && y <= bottom; }

// Whether SpringBoard's pill view is a home bar of iPadOS's own, by the classes of the views it is in, from the inside out. The whole way out is looked at
// first for the bar under our Dock: iPadOS 18 has a home affordance view between a bar and its pill, 15 to 17 have none. (A window's corner has such a pill
// too: ResizeGrabber.)
#define kMSBDDockHomeBarClass "MSBDDockHomeGrabber"
static inline bool MSBDHomePillIsPads(const char *const *in, int count) {
    for (int i = 0; i < count; i++) if (in[i] && !strcmp(in[i], kMSBDDockHomeBarClass)) return false;
    for (int i = 0; i < count; i++) {
        if (!in[i]) continue;
        if (strstr(in[i], "HomeGrabber") || strstr(in[i], "HomeAffordance")) return true;
        if (strstr(in[i], "ResizeGrabber")) return false;
    }
    return false;
}
// Ours comes and goes as iPadOS's goes and comes. More than 6 times in 10 s without a step between Home, the App Switcher and an app is no user's doing:
// true, and ours stays away until such a step. since and changes: the caller's, both 0 at the start and after a step.
static inline bool MSBDDockHomeBarRestless(double now, double *since, int *changes) {
    if (!*changes || now - *since > 10.0 || now < *since) { *since = now; *changes = 0; }
    return ++*changes > 6;
}

// Whether a bar of iPadOS's own is on this screen's bottom edge: its frame on the screen, and how much of it shows (the product of its views' alphas).
// Not a bar on its way out with its window (moved up from the edge), nor Slide Over's small one.
static inline bool MSBDDockHomeBarIsPadBar(CGRect bar, double alpha, CGSize screen) {
    if (CGRectIsNull(bar) || !(alpha >= 0.05) || !(screen.width > 0.0) || !(screen.height > 0.0)) return false;
    if (!(bar.size.width >= screen.width * 0.2) || !(bar.size.height > 0.0) || bar.size.height > kMSBDDockHomeBarStockTop) return false;
    return CGRectGetMaxY(bar) <= screen.height + 1.0 && CGRectGetMinY(bar) >= screen.height - 2.0 * kMSBDDockHomeBarStockTop;
}
#endif
