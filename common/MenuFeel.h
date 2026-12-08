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
