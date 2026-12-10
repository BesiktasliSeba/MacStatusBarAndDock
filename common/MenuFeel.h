// MenuFeel.h -- how the menu bar's menus open and how a picked row answers: plain C, Mac-tested by tools/test-menufeel.sh; used by
// statusbar/MSBDMenuBar.x (every menu of the bar -- the Apple menu, the titles', the status items', Finder's File and View -- and their rows).
// A menu faded in over 0.10 s when its title was tapped or the pointer moved onto another title, so a menu came after the finger or the
// pointer; a Mac's menu is there at once, so is ours now. A picked row closed its menu with no answer; a Mac's selected item blinks first:
// off for 60 ms, on for 60 ms, then the menu closes and the command runs (as before, once the menu is gone). Only rows of the bar's menus
// that close their menu blink (Control Center's page and a row that keeps its menu open are as they were); not with Reduce Motion, nor when
// the keyboard picked the row.
#pragma once

#ifndef MSBD_FEEL_FB01_SHIPPED
#define MSBD_FEEL_FB01_SHIPPED 1   // (hold switch: 0 = the 0.10 s fade in and no blink, as before)
#endif

#define kMSBDMenuBlinkOff 0.06     // the picked row unlit
#define kMSBDMenuBlinkOn  0.06     // then lit again, before the menu closes

enum { kMSBDRowLookOwn = 0, kMSBDRowLookOff = 1, kMSBDRowLookOn = 2 };   // a row's look: its own (pointer over, finger down), or forced by the blink

// The fade a menu of the bar opens with: none (held: 0.10 s).
static inline double MSBDMenuOpenFade(void) { return MSBD_FEEL_FB01_SHIPPED ? 0.0 : 0.10; }

// Whether a picked row blinks before its menu closes: a row a finger or a click fired (not the keyboard, not an assistive feature's own
// call), of the bar's menus (Control Center's page closes its own way), in the menu still up, with Reduce Motion off.
static inline int MSBDMenuBlinks(int firedRow, int barMenu, int inOpenMenu, int reduceMotion) {
    return MSBD_FEEL_FB01_SHIPPED && firedRow && barMenu && inOpenMenu && !reduceMotion;
}

// The picked row's look t seconds after the pick: unlit, then lit; after the blink it stays lit (the menu fades out with it, as a Mac's).
static inline int MSBDMenuBlinkLook(double t) {
    if (!(t >= 0.0)) return kMSBDRowLookOff;
    return t < kMSBDMenuBlinkOff ? kMSBDRowLookOff : kMSBDRowLookOn;
}

// A row's look: its own, or the blink's.
static inline int MSBDRowLit(int enabled, int hovering, int highlighted, int blink) {
    if (!enabled) return 0;
    if (blink == kMSBDRowLookOff) return 0;
    if (blink == kMSBDRowLookOn) return 1;
    return hovering || highlighted;
}

// ---- from one open menu to the next (1.8.9.8, 167) ----
// With a menu open the pointer moving onto another title opens that title's menu (1.8.9.7). The titles' touch areas overlap (a title's reaches
// 8 pt past its text, the Apple logo's 12 pt), and the switch took the first OTHER title under the pointer: in the overlap the new menu's own
// check found the old title again, and the two menus swapped back and forth with every pointer event while it crossed (an iPadOS 18.5 iPad Pro, 120 Hz
// capture: Apple, Clock, Apple, Clock within 28 ms). The open title now keeps the pointer while it is on its own area; elsewhere the title whose
// middle is nearest wins. a: n titles' areas (x0 y0 x1 y1, the bar's points); cur: the open title's index, or -1. Returns the title to switch
// to, or -1: stay.
typedef struct { double x0, y0, x1, y1; } MSBDTitleArea;
static inline int MSBDTitleAreaHas(MSBDTitleArea a, double x, double y) { return x >= a.x0 && x < a.x1 && y >= a.y0 && y < a.y1; }
static inline int MSBDMenuHoverPick(double x, double y, const MSBDTitleArea *a, int n, int cur) {
    if (cur >= 0 && cur < n && MSBDTitleAreaHas(a[cur], x, y)) return -1;
    int best = -1; double bestD = 0.0;
    for (int i = 0; i < n; i++) {
        if (i == cur || !MSBDTitleAreaHas(a[i], x, y)) continue;
        double d = x - (a[i].x0 + a[i].x1) / 2.0; if (d < 0) d = -d;
        if (best < 0 || d < bestD) { best = i; bestD = d; }
    }
    return best;
}

// How a menu gives way to the next. 1.8.9.7: at once (the old menu gone and the new one there in the same frame, the title's highlight
// jumping), which KT found abrupt (9 Dec). The new menu still comes at once (as a Mac's); the one going away fades out under it, and the
// highlight slides from the old title to the new one. Debug builds: /tmp/msb-menuswitch "<style> [ms]" picks another (KT's A/B).
enum {
    kMSBDMenuSwitchInstant = 0,     // as 1.8.9.7
    kMSBDMenuSwitchFadeUnder = 1,   // the old menu fades out under the new one (there at once); the highlight slides
    kMSBDMenuSwitchCrossfade = 2,   // the old menu fades out and the new one fades in, together; the highlight slides
    kMSBDMenuSwitchFadeOnly = 3,    // the old menu fades out under the new one; the highlight jumps (as a Mac's)
    kMSBDMenuSwitchStyles = 4
};
#ifndef MSBD_MENU_SWITCH_STYLE
#define MSBD_MENU_SWITCH_STYLE kMSBDMenuSwitchFadeUnder   // (KT's pick from the A/B sets this one line)
#endif
#define kMSBDMenuSwitchMs 80        // how long the old menu takes to go and the highlight to slide
#define kMSBDMenuSwitchMaxMs 250    // (a debug value past this is clamped)
typedef struct { double oldFade, newFade, slide; } MSBDMenuSwitchTimes;   // seconds; 0 = none
// The times of one switch: style and ms (out of range: the shipped style, the clamp), Reduce Motion: nothing moves, as 1.8.9.7.
static inline MSBDMenuSwitchTimes MSBDMenuSwitchFor(int style, int ms, int reduceMotion) {
    MSBDMenuSwitchTimes t = { 0.0, 0.0, 0.0 };
    if (style < 0 || style >= kMSBDMenuSwitchStyles) style = MSBD_MENU_SWITCH_STYLE;
    if (ms < 0) ms = kMSBDMenuSwitchMs;
    if (ms > kMSBDMenuSwitchMaxMs) ms = kMSBDMenuSwitchMaxMs;
    if (reduceMotion || style == kMSBDMenuSwitchInstant || ms == 0) return t;
    double s = ms / 1000.0;
    t.oldFade = s;
    if (style == kMSBDMenuSwitchCrossfade) t.newFade = s;
    if (style != kMSBDMenuSwitchFadeOnly) t.slide = s;
    return t;
}
