// Mac test of the home bar under the Dock's placement geometry (common/DockHomeBarRule.h): gap sizes, both small-gap candidates, custom and
// default measured pill heights, live setting changes, orientations, side Dock, external displays, off/own-bar/Home-button states, and adversarial
// boundary inputs. Run by test-dockhomebar.sh.
#include <stdio.h>
#include <math.h>
#ifndef DOCKHOMEBAR_HEADER
#define DOCKHOMEBAR_HEADER "../common/DockHomeBarRule.h"
#endif
#include DOCKHOMEBAR_HEADER

static int fails = 0, checks = 0;
static int near(double a, double b) { return isfinite(a) && isfinite(b) && fabs(a - b) < 1e-9; }
static void Num(const char *what, double got, double want) {
    checks++;
    if (near(got, want)) printf("PASS  %s\n", what);
    else { fails++; printf("FAIL  %s (got %.6f, want %.6f)\n", what, got, want); }
}
static void Int(const char *what, int got, int want) {
    checks++;
    if (got == want) printf("PASS  %s\n", what);
    else { fails++; printf("FAIL  %s (got %d, want %d)\n", what, got, want); }
}
static void Frame(const char *what, CGRect got, double x, double y, double w, double h) {
    checks++;
    if (near(got.origin.x, x) && near(got.origin.y, y) && near(got.size.width, w) && near(got.size.height, h)) printf("PASS  %s\n", what);
    else { fails++; printf("FAIL  %s (got {%.3f, %.3f, %.3f, %.3f}, want {%.3f, %.3f, %.3f, %.3f})\n", what, got.origin.x, got.origin.y, got.size.width, got.size.height, x, y, w, h); }
}
static void OnScreen(const char *what, MSBDDockHomeBarPlace p, CGSize screen) {
    checks++;
    int ok = !CGRectIsNull(p.bar)
          && isfinite(p.bar.origin.x) && isfinite(p.bar.origin.y)
          && isfinite(p.bar.size.width) && isfinite(p.bar.size.height)
          && p.bar.origin.x >= -1e-9 && CGRectGetMaxX(p.bar) <= screen.width + 1e-9
          && p.bar.origin.y >= -1e-9 && CGRectGetMaxY(p.bar) <= screen.height + 1e-9
          && isfinite(p.dockGap) && p.dockGap >= -1e-9 && p.dockGap <= kMSBDDockHomeBarGapMax + 1e-9
          && isfinite(p.overlap) && p.overlap >= -1e-9 && p.overlap <= p.bar.size.height + 1e-9;
    if (ok) printf("PASS  %s\n", what);
    else { fails++; printf("FAIL  %s (rect {%.3f, %.3f, %.3f, %.3f} on %.1fx%.1f, gap %.3f, overlap %.3f)\n",
                           what, p.bar.origin.x, p.bar.origin.y, p.bar.size.width, p.bar.size.height, screen.width, screen.height, p.dockGap, p.overlap); }
}
static void Nothing(const char *what, MSBDDockHomeBarPlace p, double gap) {
    checks++;
    if (CGRectIsNull(p.bar) && near(p.dockGap, gap) && near(p.overlap, 0.0)) printf("PASS  %s\n", what);
    else { fails++; printf("FAIL  %s (bar null %d, dockGap %.3f want %.3f, overlap %.3f)\n", what, CGRectIsNull(p.bar), p.dockGap, gap, p.overlap); }
}
static MSBDDockHomeBarFacts F(double w, double h, int pos, double gap, int policy, double barW) {
    MSBDDockHomeBarFacts f;
    f.homeBarOn = true; f.deviceHasHomeBar = true; f.ourDockOn = true; f.ipadOwnBar = false; f.otherDisplay = false;
    f.dockPosition = pos; f.dockBottomGap = gap; f.screen = CGSizeMake(w, h);
    f.barWidth = barW; f.barHeight = 0.0; f.smallGap = policy;
    return f;
}
// iPadOS 18's bar and its click area, as read in SpringBoard: every layout works the area out from the bar's margins and keeps it; an area that is not the
// one kept is a change, and a change lays the bar out again. Returns how many layouts it takes until nothing is left to do (LAYOUTS_MAX: it never ends).
#define LAYOUTS_MAX 1000
typedef enum { CutNone, CutInTheMargins, CutAfterwards } Cut;
typedef struct { CGRect kept; int again; } Area;
static void Keep(Area *a, CGRect r) { if (!CGRectEqualToRect(r, a->kept)) { a->kept = r; a->again = 1; } }
static int Layouts(Cut cut, double stripTop, double stripBottom, Area *a) {
    const CGRect bar = CGRectMake(546.5, 0.0, 273.0, 5.5);
    int n = 0;
    a->again = 1;
    while (a->again && n < LAYOUTS_MAX) {
        a->again = 0; n++;
        double top = -37.2, bottom = -7.5;
        if (cut == CutInTheMargins) MSBDDockHomeBarMargins(bar, stripTop, stripBottom, &top, &bottom);
        Keep(a, CGRectMake(bar.origin.x - 40.0, bar.origin.y + top, bar.size.width + 80.0, bar.size.height - (top + bottom)));
        if (cut == CutAfterwards) Keep(a, MSBDDockHomeBarHitIn(a->kept, stripTop, stripBottom));
    }
    return n;
}

int main(void) {
    const double W12 = 345.0;   // measured pill width on 12.9-inch iPad
    const double W11 = 273.0;   // measured pill width on 11-inch iPad

    // 1. Measured constants and room helper
    Num("bar height 5.5 pt (measured iPad pill height)", kMSBDDockHomeBarHeight, 5.5);
    Num("breathing room 3 pt each side", kMSBDDockHomeBarBreath, 3.0);
    Num("room needed: 5.5 + 3 + 3 = 11.5 pt", kMSBDDockHomeBarRoom, 11.5);
    Num("stock top 13 pt above the bottom edge", kMSBDDockHomeBarStockTop, 13.0);
    Num("room helper default (0 -> 5.5): 11.5 pt", MSBDDockHomeBarRoomFor(0.0), 11.5);
    Num("room helper -0.0 -> default 11.5 pt", MSBDDockHomeBarRoomFor(-0.0), 11.5);
    Num("room helper custom 5.0 pt -> 11.0 pt", MSBDDockHomeBarRoomFor(5.0), 11.0);
    Num("room helper invalid negative -> 0", MSBDDockHomeBarRoomFor(-1.0), 0.0);
    Num("room helper invalid NaN -> 0", MSBDDockHomeBarRoomFor(NAN), 0.0);

    // 2. Stored gap clamping (0 to 40, default 6, -0.0 cleared)
    Num("gap 6 stays 6", MSBDDockHomeBarClampGap(6.0), 6.0);
    Num("gap 0 stays 0", MSBDDockHomeBarClampGap(0.0), 0.0);
    Num("gap -0.0 counts as 0", MSBDDockHomeBarClampGap(-0.0), 0.0);
    Int("  ... with no sign bit", signbit(MSBDDockHomeBarClampGap(-0.0)) ? 1 : 0, 0);
    Num("gap 24 stays 24", MSBDDockHomeBarClampGap(24.0), 24.0);
    Num("gap 40 stays 40", MSBDDockHomeBarClampGap(40.0), 40.0);
    Num("gap 41 clamps to 40", MSBDDockHomeBarClampGap(41.0), 40.0);
    Num("gap 1e9 clamps to 40", MSBDDockHomeBarClampGap(1e9), 40.0);
    Num("gap -5 clamps to 0", MSBDDockHomeBarClampGap(-5.0), 0.0);
    Num("gap -1e9 clamps to 0", MSBDDockHomeBarClampGap(-1e9), 0.0);
    Num("gap NaN falls back to the default 6", MSBDDockHomeBarClampGap(NAN), 6.0);
    Num("gap +Inf falls back to the default 6", MSBDDockHomeBarClampGap(INFINITY), 6.0);
    Num("gap -Inf falls back to the default 6", MSBDDockHomeBarClampGap(-INFINITY), 6.0);

    // 3. Landscape 1366 x 1024, Dock at bottom: centring and both small-gap candidates
    MSBDDockHomeBarPlace p;
    p = MSBDDockHomeBarPlacement(F(1366, 1024, MSBDDockBottom, 24.0, MSBDDockHomeBarFloorGap, W12));
    Num("gap 24 floor: Dock gap 24", p.dockGap, 24.0);
    Frame("  ... bar centred in the 24 pt gap (9.25 pt clear each side)", p.bar, 510.5, 1009.25, W12, 5.5);
    Num("  ... no overlap", p.overlap, 0.0);
    OnScreen("  ... strictly inside screen", p, CGSizeMake(1366, 1024));

    p = MSBDDockHomeBarPlacement(F(1366, 1024, MSBDDockBottom, 12.0, MSBDDockHomeBarFloorGap, W12));
    Num("gap 12 floor: Dock gap 12", p.dockGap, 12.0);
    Frame("  ... bar centred (3.25 pt clear each side)", p.bar, 510.5, 1015.25, W12, 5.5);
    Num("  ... no overlap", p.overlap, 0.0);

    p = MSBDDockHomeBarPlacement(F(1366, 1024, MSBDDockBottom, 11.5, MSBDDockHomeBarFloorGap, W12));
    Num("gap 11.5 floor: Dock gap 11.5", p.dockGap, 11.5);
    Frame("  ... bar at the 11.5 pt room (3 pt clear each side)", p.bar, 510.5, 1015.5, W12, 5.5);
    Num("  ... no overlap", p.overlap, 0.0);

    p = MSBDDockHomeBarPlacement(F(1366, 1024, MSBDDockBottom, 6.0, MSBDDockHomeBarFloorGap, W12));
    Num("gap 6 default floor: Dock gap floored to 11.5", p.dockGap, 11.5);
    Frame("  ... bar 3 pt clear of Dock and screen edge", p.bar, 510.5, 1015.5, W12, 5.5);
    Num("  ... no overlap", p.overlap, 0.0);

    p = MSBDDockHomeBarPlacement(F(1366, 1024, MSBDDockBottom, 0.0, MSBDDockHomeBarFloorGap, W12));
    Num("gap 0 floor: Dock gap floored to 11.5", p.dockGap, 11.5);
    Frame("  ... bar stays at y 1015.5, 3 pt clear below", p.bar, 510.5, 1015.5, W12, 5.5);
    Num("  ... no overlap", p.overlap, 0.0);

    p = MSBDDockHomeBarPlacement(F(1366, 1024, MSBDDockBottom, 6.0, MSBDDockHomeBarOverlap, W12));
    Num("gap 6 default overlap: Dock gap stays 6", p.dockGap, 6.0);
    Frame("  ... bar 3 pt clear of the screen edge", p.bar, 510.5, 1015.5, W12, 5.5);
    Num("  ... bar overlaps the Dock's lower edge by 2.5 pt (1018 - 1015.5)", p.overlap, 2.5);

    p = MSBDDockHomeBarPlacement(F(1366, 1024, MSBDDockBottom, 4.0, MSBDDockHomeBarOverlap, W12));
    Num("gap 4 overlap: Dock gap stays 4", p.dockGap, 4.0);
    Num("  ... overlap 4.5 pt", p.overlap, 4.5);

    p = MSBDDockHomeBarPlacement(F(1366, 1024, MSBDDockBottom, 3.0, MSBDDockHomeBarOverlap, W12));
    Num("gap 3 overlap: Dock gap stays 3", p.dockGap, 3.0);
    Frame("  ... bar still 3 pt clear of the screen edge", p.bar, 510.5, 1015.5, W12, 5.5);
    Num("  ... the whole 5.5 pt bar sits over the Dock", p.overlap, 5.5);

    p = MSBDDockHomeBarPlacement(F(1366, 1024, MSBDDockBottom, 0.0, MSBDDockHomeBarOverlap, W12));
    Num("gap 0 overlap: Dock gap stays 0", p.dockGap, 0.0);
    Num("  ... overlap stays the bar's height, 5.5 pt", p.overlap, 5.5);

    p = MSBDDockHomeBarPlacement(F(1366, 1024, MSBDDockBottom, 8.5, MSBDDockHomeBarOverlap, W12));
    Num("gap 8.5 overlap: Dock gap stays 8.5", p.dockGap, 8.5);
    Num("  ... bar touches the Dock's lower edge, overlap 0", p.overlap, 0.0);

    p = MSBDDockHomeBarPlacement(F(1366, 1024, MSBDDockBottom, 10.0, MSBDDockHomeBarOverlap, W12));
    Num("gap 10 overlap: Dock gap stays 10", p.dockGap, 10.0);
    Frame("  ... bar at y 1015.5, 1.5 pt clear under the Dock", p.bar, 510.5, 1015.5, W12, 5.5);
    Num("  ... no overlap", p.overlap, 0.0);

    int sameFloor = 1;
    for (int g = 0; g <= 11; g++) {
        p = MSBDDockHomeBarPlacement(F(1366, 1024, MSBDDockBottom, (double)g, MSBDDockHomeBarFloorGap, W12));
        if (!near(p.dockGap, 11.5) || !near(p.bar.origin.y, 1015.5) || !near(p.overlap, 0.0)) sameFloor = 0;
    }
    Int("Floor Gap 0 to 11: Dock gap 11.5, bar y 1015.5, no overlap every time", sameFloor, 1);

    int overlapRun = 1;
    for (int g = 0; g <= 8; g++) {
        p = MSBDDockHomeBarPlacement(F(1366, 1024, MSBDDockBottom, (double)g, MSBDDockHomeBarOverlap, W12));
        double want = g <= 3 ? 5.5 : 8.5 - (double)g;
        if (!near(p.overlap, want) || !near(p.dockGap, (double)g)) overlapRun = 0;
    }
    Int("Overlap 0 to 8: Dock gap unchanged, overlap 5.5 down to 0.5", overlapRun, 1);

    // 4. Live setting changes and custom measured barHeight
    MSBDDockHomeBarPlace a = MSBDDockHomeBarPlacement(F(1366, 1024, MSBDDockBottom, 6.0, MSBDDockHomeBarFloorGap, W12));
    MSBDDockHomeBarPlace b = MSBDDockHomeBarPlacement(F(1366, 1024, MSBDDockBottom, 24.0, MSBDDockHomeBarFloorGap, W12));
    MSBDDockHomeBarPlace c = MSBDDockHomeBarPlacement(F(1366, 1024, MSBDDockBottom, 4.0, MSBDDockHomeBarFloorGap, W12));
    MSBDDockHomeBarPlace d = MSBDDockHomeBarPlacement(F(1366, 1024, MSBDDockBottom, 6.0, MSBDDockHomeBarFloorGap, W12));
    Num("live change 6 -> 24: bar rises (1009.25)", b.bar.origin.y, 1009.25);
    Num("live change 24 -> 4: bar returns to 1015.5", c.bar.origin.y, 1015.5);
    Num("  ... and the first answer is unchanged when asked again", d.bar.origin.y, a.bar.origin.y);
    Num("  ... same Dock gap as the first", d.dockGap, a.dockGap);
    p = MSBDDockHomeBarPlacement(F(1366, 1024, MSBDDockBottom, 40.0, MSBDDockHomeBarFloorGap, W12));
    Num("gap clamped at 40: Dock gap 40", p.dockGap, 40.0);
    Frame("  ... bar centred at y 1001.25", p.bar, 510.5, 1001.25, W12, 5.5);

    MSBDDockHomeBarFacts fh = F(1366, 1024, MSBDDockBottom, 6.0, MSBDDockHomeBarFloorGap, W12); fh.barHeight = 5.0;
    p = MSBDDockHomeBarPlacement(fh);
    Num("custom barHeight 5.0 floor: Dock gap floored to 11.0", p.dockGap, 11.0);
    Frame("  ... bar frame at y 1016, h 5.0", p.bar, 510.5, 1016.0, W12, 5.0);
    fh.smallGap = MSBDDockHomeBarOverlap;
    p = MSBDDockHomeBarPlacement(fh);
    Num("custom barHeight 5.0 overlap at gap 6: overlap 2.0", p.overlap, 2.0);
    fh.barHeight = 6.0; fh.smallGap = MSBDDockHomeBarFloorGap;
    p = MSBDDockHomeBarPlacement(fh);
    Num("custom barHeight 6.0 floor: Dock gap floored to 12.0", p.dockGap, 12.0);
    Frame("  ... bar frame at y 1015, h 6.0", p.bar, 510.5, 1015.0, W12, 6.0);
    fh.smallGap = MSBDDockHomeBarOverlap;
    p = MSBDDockHomeBarPlacement(fh);
    Num("custom barHeight 6.0 overlap at gap 6: overlap 3.0", p.overlap, 3.0);

    // 5. Orientations: 12.9-inch, 11-inch, and 9.7-inch screens
    p = MSBDDockHomeBarPlacement(F(1024, 1366, MSBDDockBottom, 6.0, MSBDDockHomeBarFloorGap, W12));
    Num("portrait 1024 x 1366, gap 6 floor: Dock gap 11.5", p.dockGap, 11.5);
    Frame("  ... bar centred at x 339.5, y 1357.5", p.bar, 339.5, 1357.5, W12, 5.5);
    p = MSBDDockHomeBarPlacement(F(1024, 1366, MSBDDockBottom, 24.0, MSBDDockHomeBarFloorGap, W12));
    Frame("portrait 1024 x 1366, gap 24: bar centred at x 339.5, y 1351.25", p.bar, 339.5, 1351.25, W12, 5.5);
    p = MSBDDockHomeBarPlacement(F(834, 1194, MSBDDockBottom, 6.0, MSBDDockHomeBarFloorGap, W11));
    Frame("portrait 834 x 1194, gap 6 floor: bar centred at x 280.5, y 1185.5", p.bar, 280.5, 1185.5, W11, 5.5);
    p = MSBDDockHomeBarPlacement(F(1024, 768, MSBDDockBottom, 6.0, MSBDDockHomeBarFloorGap, W11));
    Frame("landscape 1024 x 768, gap 6 floor: bar centred at x 375.5, y 759.5", p.bar, 375.5, 759.5, W11, 5.5);
    p = MSBDDockHomeBarPlacement(F(1024, 1366, MSBDDockLeft, 6.0, MSBDDockHomeBarFloorGap, W12));
    Num("portrait with Left chosen: Dock is at the bottom, gap floored to 11.5", p.dockGap, 11.5);
    Frame("  ... bar under the Dock at x 339.5, y 1357.5", p.bar, 339.5, 1357.5, W12, 5.5);
    p = MSBDDockHomeBarPlacement(F(1024, 1366, MSBDDockRight, 6.0, MSBDDockHomeBarFloorGap, W12));
    Num("portrait with Right chosen: Dock is at the bottom, gap floored to 11.5", p.dockGap, 11.5);
    Frame("  ... bar under the Dock at x 339.5, y 1357.5", p.bar, 339.5, 1357.5, W12, 5.5);

    // 6. Side Dock (landscape on main screen): stock bottom place, side gap not floored
    p = MSBDDockHomeBarPlacement(F(1366, 1024, MSBDDockLeft, 6.0, MSBDDockHomeBarFloorGap, W12));
    Num("Left Dock landscape: Dock gap stays 6, not floored", p.dockGap, 6.0);
    Frame("  ... bar at stock place: y 1011 (13 pt from bottom)", p.bar, 510.5, 1011.0, W12, 5.5);
    Num("  ... no overlap", p.overlap, 0.0);
    p = MSBDDockHomeBarPlacement(F(1366, 1024, MSBDDockRight, 6.0, MSBDDockHomeBarFloorGap, W12));
    Num("Right Dock landscape: Dock gap stays 6", p.dockGap, 6.0);
    Frame("  ... bar at stock place: y 1011", p.bar, 510.5, 1011.0, W12, 5.5);
    p = MSBDDockHomeBarPlacement(F(1366, 1024, MSBDDockLeft, 0.0, MSBDDockHomeBarFloorGap, W12));
    Num("Left Dock, gap 0: stays 0 (side gap not floored)", p.dockGap, 0.0);
    Frame("  ... bar stays at stock place", p.bar, 510.5, 1011.0, W12, 5.5);
    p = MSBDDockHomeBarPlacement(F(1366, 1024, MSBDDockRight, 24.0, MSBDDockHomeBarFloorGap, W12));
    Num("Right Dock, gap 24: stays 24", p.dockGap, 24.0);
    Frame("  ... bar stays at stock place", p.bar, 510.5, 1011.0, W12, 5.5);
    p = MSBDDockHomeBarPlacement(F(1194, 834, MSBDDockLeft, 6.0, MSBDDockHomeBarFloorGap, W11));
    Frame("1194 x 834 landscape, Left Dock: bar y 821 (13 pt from bottom)", p.bar, 460.5, 821.0, W11, 5.5);
    p = MSBDDockHomeBarPlacement(F(1024, 1366, MSBDDockRight, 6.0, MSBDDockHomeBarOverlap, W12));
    Frame("portrait Right (Dock at bottom), gap 6 overlap: bar x 339.5, y 1357.5", p.bar, 339.5, 1357.5, W12, 5.5);
    MSBDDockHomeBarFacts fside = F(1366, 1024, MSBDDockLeft, 6.0, MSBDDockHomeBarFloorGap, W12); fside.barHeight = 13.0;
    OnScreen("side Dock boundary barHeight 13.0 fits to bottom edge", MSBDDockHomeBarPlacement(fside), CGSizeMake(1366, 1024));
    fside.barHeight = 13.5;
    Nothing("side Dock barHeight 13.5 exceeds stockTop (off bottom): refused", MSBDDockHomeBarPlacement(fside), 6.0);

    // 7. External display (TV): no bar of ours under its Dock (its Home would act on the iPad's screen), its gap as set
    MSBDDockHomeBarFacts ftv = F(1920, 1080, MSBDDockBottom, 6.0, MSBDDockHomeBarFloorGap, W12); ftv.otherDisplay = true;
    Nothing("external display, gap 6: no bar, its Dock's gap not floored", MSBDDockHomeBarPlacement(ftv), 6.0);
    ftv.dockPosition = MSBDDockLeft; ftv.dockBottomGap = 24.0;
    Nothing("  ... and with Left chosen on the iPad, gap 24", MSBDDockHomeBarPlacement(ftv), 24.0);

    // 8. Off / Home-button / Dock-off / own-bar states: no bar placed and Dock gap never floored
    MSBDDockHomeBarFacts f;
    f = F(1366, 1024, MSBDDockBottom, 6.0, MSBDDockHomeBarFloorGap, W12); f.homeBarOn = false;
    Nothing("Home Bar switch off: no bar, Dock gap unchanged", MSBDDockHomeBarPlacement(f), 6.0);
    f = F(1366, 1024, MSBDDockBottom, 6.0, MSBDDockHomeBarFloorGap, W12); f.deviceHasHomeBar = false;
    Nothing("Home-button device (deviceHasHomeBar false, even with switch on): no bar, Dock gap unchanged", MSBDDockHomeBarPlacement(f), 6.0);
    f = F(1366, 1024, MSBDDockBottom, 6.0, MSBDDockHomeBarFloorGap, W12); f.ourDockOn = false;
    Nothing("our Dock off: no bar, Dock gap unchanged", MSBDDockHomeBarPlacement(f), 6.0);
    f = F(1366, 1024, MSBDDockBottom, 6.0, MSBDDockHomeBarFloorGap, W12); f.ipadOwnBar = true;
    Nothing("iPadOS's own bar state (full-screen window/app, Lock Screen): no bar, Dock gap unchanged", MSBDDockHomeBarPlacement(f), 6.0);
    f = F(1366, 1024, MSBDDockLeft, 6.0, MSBDDockHomeBarFloorGap, W12); f.ipadOwnBar = true;
    Nothing("  ... and with the Dock at a side", MSBDDockHomeBarPlacement(f), 6.0);

    // 9. Adversarial and boundary inputs: fail closed, never off-screen, never NaN
    f = F(0, 1024, MSBDDockBottom, 6.0, MSBDDockHomeBarFloorGap, W12);
    Nothing("screen width 0: no bar", MSBDDockHomeBarPlacement(f), 6.0);
    f = F(1366, -1, MSBDDockBottom, 6.0, MSBDDockHomeBarFloorGap, W12);
    Nothing("screen height negative: no bar", MSBDDockHomeBarPlacement(f), 6.0);
    f = F(NAN, 1024, MSBDDockBottom, 6.0, MSBDDockHomeBarFloorGap, W12);
    Nothing("screen width NaN: no bar", MSBDDockHomeBarPlacement(f), 6.0);
    f = F(1366, INFINITY, MSBDDockBottom, 6.0, MSBDDockHomeBarFloorGap, W12);
    Nothing("screen height infinite: no bar", MSBDDockHomeBarPlacement(f), 6.0);
    f = F(1366, 6.0, MSBDDockBottom, 6.0, MSBDDockHomeBarFloorGap, W12);
    Nothing("screen height 6 < room 11.5 (bottom Floor Gap): no bar", MSBDDockHomeBarPlacement(f), 6.0);
    f = F(1366, 10.0, MSBDDockBottom, 6.0, MSBDDockHomeBarOverlap, W12);
    Nothing("screen height 10 < room 11.5 (bottom Overlap): no bar", MSBDDockHomeBarPlacement(f), 6.0);
    f = F(1366, 20.0, MSBDDockBottom, 24.0, MSBDDockHomeBarFloorGap, W12);
    Nothing("screen height 20 < gap 24 (dockBottom would be negative): no bar", MSBDDockHomeBarPlacement(f), 24.0);
    f = F(100, 10.0, MSBDDockLeft, 6.0, MSBDDockHomeBarFloorGap, 50.0);
    Nothing("screen height 10 < stockTop 13 (side Dock): no bar", MSBDDockHomeBarPlacement(f), 6.0);
    f = F(1366, 1024, MSBDDockBottom, 6.0, MSBDDockHomeBarFloorGap, 0.0);
    Nothing("bar width 0: no bar", MSBDDockHomeBarPlacement(f), 6.0);
    f = F(1366, 1024, MSBDDockBottom, 6.0, MSBDDockHomeBarFloorGap, -3.0);
    Nothing("bar width negative: no bar", MSBDDockHomeBarPlacement(f), 6.0);
    f = F(1366, 1024, MSBDDockBottom, 6.0, MSBDDockHomeBarFloorGap, NAN);
    Nothing("bar width NaN: no bar", MSBDDockHomeBarPlacement(f), 6.0);
    f = F(1366, 1024, MSBDDockBottom, 6.0, MSBDDockHomeBarFloorGap, INFINITY);
    Nothing("bar width infinite: no bar", MSBDDockHomeBarPlacement(f), 6.0);
    f = F(1366, 1024, MSBDDockBottom, 6.0, MSBDDockHomeBarFloorGap, 2000.0);
    Nothing("bar width > screen width (would go negative x): no bar", MSBDDockHomeBarPlacement(f), 6.0);
    f = F(1366, 1024, MSBDDockBottom, 6.0, MSBDDockHomeBarFloorGap, 1366.0);
    Frame("bar width == screen width (exact boundary): x 0", MSBDDockHomeBarPlacement(f).bar, 0.0, 1015.5, 1366.0, 5.5);
    f = F(1366, 1024, MSBDDockBottom, 6.0, MSBDDockHomeBarFloorGap, W12); f.barHeight = -2.0;
    Nothing("bar height negative: no bar", MSBDDockHomeBarPlacement(f), 6.0);
    f = F(1366, 1024, MSBDDockBottom, 6.0, MSBDDockHomeBarFloorGap, W12); f.barHeight = NAN;
    Nothing("bar height NaN: no bar", MSBDDockHomeBarPlacement(f), 6.0);
    f = F(1366, 1024, MSBDDockBottom, 6.0, MSBDDockHomeBarFloorGap, W12); f.barHeight = INFINITY;
    Nothing("bar height infinite: no bar", MSBDDockHomeBarPlacement(f), 6.0);
    f = F(1366, 1024, MSBDDockBottom, 6.0, MSBDDockHomeBarFloorGap, W12); f.barHeight = 35.0;
    Nothing("bar height 35 (room 41 > gap max 40): no bar", MSBDDockHomeBarPlacement(f), 6.0);
    f = F(1366, 1024, MSBDDockBottom, 6.0, 7, W12);
    Num("unknown small-gap policy behaves as Floor Gap", MSBDDockHomeBarPlacement(f).dockGap, 11.5);
    f = F(1366, 1024, 9, 6.0, MSBDDockHomeBarFloorGap, W12);
    Frame("unknown Dock position behaves as the bottom", MSBDDockHomeBarPlacement(f).bar, 510.5, 1015.5, W12, 5.5);
    f = F(1366, 1024, MSBDDockBottom, NAN, MSBDDockHomeBarFloorGap, W12);
    Num("gap NaN with Floor Gap: default 6 floored to 11.5", MSBDDockHomeBarPlacement(f).dockGap, 11.5);
    Frame("  ... bar at y 1015.5", MSBDDockHomeBarPlacement(f).bar, 510.5, 1015.5, W12, 5.5);

    // 10. Arbitrary widths centred without premature rounding (callers snap to 1/scale at layout time)
    p = MSBDDockHomeBarPlacement(F(1366, 1024, MSBDDockBottom, 24.0, MSBDDockHomeBarFloorGap, 100.0));
    Frame("width 100: centred at x 633", p.bar, 633.0, 1009.25, 100.0, 5.5);
    p = MSBDDockHomeBarPlacement(F(1366, 1024, MSBDDockBottom, 24.0, MSBDDockHomeBarFloorGap, 135.0));
    Frame("odd width 135: centred at x 615.5", p.bar, 615.5, 1009.25, 135.0, 5.5);

    // 11. SpringBoard's bar view around the bar: its bar is drawn in its middle, 7.5 pt above its lower edge (measured), its top is the bar's top
    p = MSBDDockHomeBarPlacement(F(834, 1194, MSBDDockBottom, 6.0, MSBDDockHomeBarFloorGap, W11));
    CGRect v = MSBDDockHomeBarViewFrame(p.bar, 834.0, 7.5);
    Frame("view frame, gap 6 floor: the screen's width, from the bar's top", v, 0.0, 1185.5, 834.0, 13.0);
    Num("  ... the bar it draws lands on the bar's own place", CGRectGetMaxY(v) - 7.5 - 5.5, p.bar.origin.y);
    Num("  ... in the middle", v.origin.x + (v.size.width - W11) / 2.0, p.bar.origin.x);
    Int("  ... and the view starts below the Dock's lower edge", v.origin.y >= 1194.0 - p.dockGap ? 1 : 0, 1);
    Int("view frame of no bar: none", CGRectIsNull(MSBDDockHomeBarViewFrame(CGRectNull, 834.0, 7.5)) ? 1 : 0, 1);
    Int("view frame with NaN spacing: none", CGRectIsNull(MSBDDockHomeBarViewFrame(p.bar, 834.0, NAN)) ? 1 : 0, 1);
    Int("view frame with spacing -1: none", CGRectIsNull(MSBDDockHomeBarViewFrame(p.bar, 834.0, -1.0)) ? 1 : 0, 1);
    Int("view frame with width 0: none", CGRectIsNull(MSBDDockHomeBarViewFrame(p.bar, 0.0, 7.5)) ? 1 : 0, 1);

    // 12. The click area: only the strip between the Dock's lower edge and the screen's edge, never the Dock's icons (in the bar view's coordinates: the bar at
    // y 0 to 5.5, the Dock's lower edge at -3, the screen's edge at 8.5)
    CGRect big = CGRectMake(240.5, -40.0, 353.0, 90.0);   // (an area that reaches 40 pt up over the icons)
    Frame("an area over the icons is cut at the Dock's lower edge and the screen's", MSBDDockHomeBarHitIn(big, -3.0, 8.5), 240.5, -3.0, 353.0, 11.5);
    Frame("an area inside the strip stays", MSBDDockHomeBarHitIn(CGRectMake(280.5, -1.0, 273.0, 7.0), -3.0, 8.5), 280.5, -1.0, 273.0, 7.0);
    Frame("an area wholly over the icons: nothing", MSBDDockHomeBarHitIn(CGRectMake(280.5, -40.0, 273.0, 30.0), -3.0, 8.5), 0, 0, 0, 0);
    Frame("no area: nothing", MSBDDockHomeBarHitIn(CGRectNull, -3.0, 8.5), 0, 0, 0, 0);
    Frame("a strip turned round: nothing", MSBDDockHomeBarHitIn(big, 8.5, -3.0), 0, 0, 0, 0);
    Int("a click on an icon's lower end (10 pt over the bar) is not the bar's", MSBDDockHomeBarHitsAt(-10.0, -3.0, 8.5) ? 1 : 0, 0);
    Int("a click just under the Dock's edge is the bar's", MSBDDockHomeBarHitsAt(-2.5, -3.0, 8.5) ? 1 : 0, 1);
    Int("a click at the screen's last row is the bar's", MSBDDockHomeBarHitsAt(8.0, -3.0, 8.5) ? 1 : 0, 1);
    Int("a click at NaN is not", MSBDDockHomeBarHitsAt(NAN, -3.0, 8.5) ? 1 : 0, 0);

    // 12b. iPadOS 18 keeps the area itself: cut in the margins it asks for, never afterwards
    Area area = { CGRectZero, 0 };
    Int("18: SpringBoard's own area settles in 2 layouts", Layouts(CutNone, -3.0, 8.5, &area), 2);
    area.kept = CGRectZero;
    Int("18: the area cut in the margins settles in 2 layouts", Layouts(CutInTheMargins, -3.0, 8.5, &area), 2);
    Frame("  ... and is the strip", area.kept, 506.5, -3.0, 353.0, 11.5);
    Int("  ... laid out again it has nothing left to do", Layouts(CutInTheMargins, -3.0, 8.5, &area), 1);
    Int("  ... another gap: 2 layouts", Layouts(CutInTheMargins, -10.25, 14.0, &area), 2);
    Frame("  ... and the new strip", area.kept, 506.5, -10.25, 353.0, 23.25);
    area.kept = CGRectZero;
    Int("18: an area cut afterwards never settles (22 Dec: SpringBoard stood still)", Layouts(CutAfterwards, -3.0, 8.5, &area), LAYOUTS_MAX);
    double mt = -37.2, mb = -7.5;
    MSBDDockHomeBarMargins(CGRectMake(0, 0, 273, 5.5), -CGFLOAT_MAX, CGFLOAT_MAX, &mt, &mb);
    Num("a side Dock: SpringBoard's own margins, top", mt, -37.2); Num("  ... bottom", mb, -7.5);
    mt = -37.2; mb = -7.5;
    MSBDDockHomeBarMargins(CGRectMake(0, 0, 273, 5.5), 0.0, 0.0, &mt, &mb);
    Num("no strip: an area without height", 5.5 - (mt + mb), 0.0);
    mt = NAN; mb = -7.5;
    MSBDDockHomeBarMargins(CGRectMake(0, 0, 273, 5.5), -3.0, 8.5, &mt, &mb);
    Num("margins that are no number: an area without height", 5.5 - (mt + mb), 0.0);
    int asked = 0, answers = 0; bool stopped = false;
    for (int i = 0; i < 5000; i++) if (MSBDDockHomeBarMayAnswer(&asked, &stopped)) answers++;
    Int("asked without end: the bar stops answering", answers, kMSBDDockHomeBarAsksMax);
    asked = 0;
    Int("  ... and stays silent in the next turn", MSBDDockHomeBarMayAnswer(&asked, &stopped) ? 1 : 0, 0);
    asked = 0; stopped = false; answers = 0;
    for (int turn = 0; turn < 50; turn++) { asked = 0; for (int i = 0; i < 40; i++) if (MSBDDockHomeBarMayAnswer(&asked, &stopped)) answers++; }
    Int("  ... 50 turns with 40 questions each are all answered", answers, 2000);

    // 13. iPadOS's own bar on the screen's bottom edge: then ours stays away
    const CGSize S11 = CGSizeMake(834, 1194), S11L = CGSizeMake(1194, 834);
    Int("iPadOS's bar at rest, portrait (y 1181)", MSBDDockHomeBarIsPadBar(CGRectMake(280.5, 1181, 273, 5.5), 1.0, S11) ? 1 : 0, 1);
    Int("  ... landscape (y 821)", MSBDDockHomeBarIsPadBar(CGRectMake(460.5, 821, 273, 5.5), 1.0, S11L) ? 1 : 0, 1);
    Int("  ... raised a little by iPadOS over a sheet (y 1172)", MSBDDockHomeBarIsPadBar(CGRectMake(280.5, 1172, 273, 5.5), 1.0, S11) ? 1 : 0, 1);
    Int("  ... faded away", MSBDDockHomeBarIsPadBar(CGRectMake(280.5, 1181, 273, 5.5), 0.0, S11) ? 1 : 0, 0);
    Int("on its way up with its app going Home (y 900)", MSBDDockHomeBarIsPadBar(CGRectMake(280.5, 900, 273, 5.5), 1.0, S11) ? 1 : 0, 0);
    Int("below the screen", MSBDDockHomeBarIsPadBar(CGRectMake(280.5, 1200, 273, 5.5), 1.0, S11) ? 1 : 0, 0);
    Int("Slide Over's small bar", MSBDDockHomeBarIsPadBar(CGRectMake(560, 1181, 120, 5.5), 1.0, S11) ? 1 : 0, 0);
    Int("no bar", MSBDDockHomeBarIsPadBar(CGRectNull, 1.0, S11) ? 1 : 0, 0);
    Int("alpha NaN", MSBDDockHomeBarIsPadBar(CGRectMake(280.5, 1181, 273, 5.5), NAN, S11) ? 1 : 0, 0);

    // 13b. Whose bar a pill is, by the views it is in from the inside out (the chains as dumped on each iPadOS)
#define PADS(...) (MSBDHomePillIsPads((const char *const[]){ __VA_ARGS__ }, (int)(sizeof((const char *const[]){ __VA_ARGS__ }) / sizeof(char *))) ? 1 : 0)
    Int("16: the pill of iPadOS's bar", PADS("SBHomeGrabberView", "SBHomeGrabberRotationView", "SBFTouchPassThroughView", "SBMainSwitcherWindow"), 1);
    Int("18: the pill of iPadOS's bar", PADS("UIView", "UIView", "SBFHomeAffordanceView", "SBHomeGrabberView", "SBHomeGrabberRotationView", "SBMainSwitcherWindow"), 1);
    Int("18: the Lock Screen's", PADS("UIView", "UIView", "SBFHomeAffordanceView", "CSHomeAffordanceView", "UIView", "CSCoverSheetViewBase", "SBCoverSheetWindow"), 1);
    Int("15 to 17: the pill of the bar under our Dock is not iPadOS's", PADS("MSBDDockHomeGrabber", "MSBDDockHomeBarView", "SBFloatingDockView", "SBFloatingDockWindow"), 0);
    Int("18: nor there, with the affordance view between them", PADS("UIView", "UIView", "SBFHomeAffordanceView", "MSBDDockHomeGrabber", "MSBDDockHomeBarView", "SBFloatingDockView", "SBFloatingDockWindow"), 0);
    Int("the corner of a window", PADS("SBResizeGrabberView", "UIView", "SBMainSwitcherWindow"), 0);
    Int("any other pill", PADS("UIView", "SBAlertItemWindow"), 0);
    Int("in nothing", MSBDHomePillIsPads(NULL, 0) ? 1 : 0, 0);

    // 13c. Coming and going without end: ours stays away after 6 changes in 10 s
    double since = 0.0; int changes = 0, at = 0;
    for (int i = 1; i <= 20 && !at; i++) if (MSBDDockHomeBarRestless(1000.0 + 0.6 * i, &since, &changes)) at = i;
    Int("a change every 0.6 s: enough at the 7th", at, 7);
    since = 0.0; changes = 0; at = 0;
    for (int i = 1; i <= 200 && !at; i++) if (MSBDDockHomeBarRestless(1000.0 + 2.0 * i, &since, &changes)) at = i;
    Int("a user who fills and shrinks a window every 2 s: never", at, 0);

    // 14. Statelessness across alternating calls
    int stateless = 1;
    for (int i = 0; i < 3; i++) {
        MSBDDockHomeBarPlace x = MSBDDockHomeBarPlacement(F(1366, 1024, MSBDDockBottom, 6.0, MSBDDockHomeBarOverlap, W12));
        MSBDDockHomeBarPlace y = MSBDDockHomeBarPlacement(F(1024, 1366, MSBDDockLeft, 24.0, MSBDDockHomeBarFloorGap, W12));
        if (!near(x.overlap, 2.5) || !near(y.bar.origin.x, 339.5) || !near(y.dockGap, 24.0)) stateless = 0;
    }
    Int("alternating calls keep no hidden state", stateless, 1);

    printf("test-dockhomebar: %d checks, %s (%d failed)\n", checks, fails ? "FAILED" : "all pass", fails);
    return fails ? 1 : 0;
}
