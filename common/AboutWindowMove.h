// AboutWindowMove.h -- About This iPad as a window of its own (174, 1.8.9.9; KT 8 Dec 2026: "moved around like a regular window but on that
// desktop only and can't be resized, the way the latest macOS does it"). Plain C: statusbar/MSBDSystemMenus.m (DMAboutOpenAsWindow) and the native
// windows' base (MSBDNativeWindowFinder.m, MSBDInputRouter.x, MSBDAppMenusHost.x) decide with these; the Mac test tools/test-aboutwindowmove.sh
// checks them.
//
// On the iPad's own screen About This iPad (Modern and Classic) is a native window (DMAboutWindow): it opens over the current windows as before,
// moves by its title area and its background, has no resize and no minimize, goes behind the app windows when one is touched, and belongs to the
// Mac Switcher desktop it opened on. 1.8.9.8's panel (the menu overlay) stays for the TV, and whenever the window can not or may not be used.
#pragma once
#include <string.h>

// The hold switch (Rule B, ONE): 0 = 1.8.9.8's panel everywhere; the native windows' four properties stay, unused.
#ifndef MSBD_ABOUT_WINDOW_SHIPPED
#define MSBD_ABOUT_WINDOW_SHIPPED 1
#endif
// The crash guard's piece (tools/crashmap-rules.txt "target aboutWindow piece"): on its skip list, the panel until Turn Back On.
#define MSBD_ABOUT_WINDOW_PIECE "aboutWindow"

// How About This iPad opens: 1 = as a window of its own, 0 = 1.8.9.8's panel; *why names the reason for the panel (NULL for the window).
// shipped: the hold; skipped: the crash guard's piece; otherDisplay: asked from another display's (a TV's) Apple menu; mayOpen: the native windows'
// code may run (the guard did not take Finder for it, DMNativeMayOpen); layer: the native windows' layer exists.
static inline int MSBDAboutAsWindow(int shipped, int skipped, int otherDisplay, int mayOpen, int layer, const char **why) {
    const char *w = NULL;
    if (!shipped) w = "held (MSBD_ABOUT_WINDOW_SHIPPED 0)";
    else if (skipped) w = "the crash guard skips the piece aboutWindow";
    else if (otherDisplay) w = "another display's Apple menu (native windows are the iPad screen's)";
    else if (!mayOpen) w = "the crash guard took Finder for the native windows' code";
    else if (!layer) w = "no native windows' layer";
    if (why) *why = w;
    return w == NULL;
}

// Apple menu > About This iPad with one already made: 0 = make one, 1 = bring the open one forward (as on a Mac: one window), 2 = close the open one
// and make one (it is away on another desktop, or the chosen style changed meanwhile).
static inline int MSBDAboutReopen(int haveOne, int onThisDesktop, int sameStyle) {
    if (!haveOne) return 0;
    return (onThisDesktop && sameStyle) ? 1 : 2;
}

// One of the Window menu's layouts (or the window keys', the window API's) for a native window: a window of a fixed size takes only "center",
// which moves it; every other layout would size it.
static inline int MSBDOwnWindowLayoutAllowed(int resizable, const char *name) {
    if (resizable) return 1;
    return name && strcmp(name, "center") == 0;
}

// A pan that starts at a touch on a window movable by its background moves it unless the touch is on something that takes the pan itself: a
// control (a button, the tab control), a text view (a link), or content that scrolls -- that last one not in the title area, which always moves.
static inline int MSBDOwnWindowBackgroundMoves(int inTitleArea, int onControl, int onTextView, int onScrollingContent) {
    if (onControl || onTextView) return 0;
    if (onScrollingContent && !inTitleArea) return 0;
    return 1;
}

// A hardware key while a native window is active: Esc goes to one of our menus or questions when one is open (it closes the menu, as on a Mac),
// never to the window under it -- About This iPad closes on Esc, and SpringBoard's two press hooks (the menus' and the native windows') run in the
// order they went in, which is not the same on every iPad. Space, Return, the arrows stay out of that window too (696: Return began a rename behind the
// menu); a Command shortcut is still the window's. And none of its keys, while a text field outside it has the typing: the Wi-Fi password, the search
// in the Downloads stack, a banner's reply (Command-V put the password into an open TextEdit file, Command-Delete Finder's selection into the Trash).
static inline int MSBDOwnWindowTakesKey(int menuOpen, int isEscape, int withCommand, int typingElsewhere) {
    return !typingElsewhere && !(menuOpen && (isEscape || !withCommand));
}
