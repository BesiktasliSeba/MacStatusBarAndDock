// WindowMenuRule.h -- pure C11 rule for the Window menu when its bar has no app or window in front (1.8.9.3): with none, the menu
// is less crowded: it shows only the rows that apply in that state and leaves the rest out.
//
// Used by SpringBoard's Window menu (statusbar/StatusBar.x DMOpenWindowMenu through DMWindowMenuOnlyActing: every engine, every display's bar)
// and the Mac tests (tools/test-windowmenu.c, tools/test-windowmenu-sim.m). No Objective-C, no UIKit: -std=c11 -Wall -Wextra -Werror -Wpedantic.
//
// The references: a Window menu that lists a window's own rows only while a window is in front, and macOS Finder's with no
// window open, whose rows about a window have nothing to act on: hidden here instead of greyed. With an app or a window in front
// the menu is as it was, greyed rows included (a full-screen-only app's layouts, a swap with nothing to swap).
#ifndef MSBD_WINDOW_MENU_RULE_H
#define MSBD_WINDOW_MENU_RULE_H

// What each entry of the menu is (any other value is a row that does not act).
enum {
    kMSBDWinMenuSeparator = 0,
    kMSBDWinMenuRowActs   = 1,
    kMSBDWinMenuRowGreyed = 2
};

// 1 when the Window menu keeps to the rows that act: the bar it opens from names no app (the desktop in front on that display, Finder with no
// window there) and no window of ours (Finder, TextEdit) is the active one (that one's Window menu is its own: DMOpenNativeWindowMenu).
static inline int MSBDWinMenuOnlyActing(int barNamesApp, int ownWindowActive) {
    return (!barNamesApp && !ownWindowActive) ? 1 : 0;
}

// keep[i] for each of the n entries: 1 shown, 0 left out. Not onlyActing: every entry, as before. onlyActing: the rows that act, in their
// order, and a separator only where the menu had one between two of them (never first, last or two in a row). A menu with no row that acts
// keeps every entry (never an empty menu: as before, greyed). Returns the number of rows shown (separators not counted); 0, with nothing
// written, for no list, no output or no entries.
static inline int MSBDWinMenuKeep(const int *kinds, int n, int onlyActing, int *keep) {
    if (!kinds || !keep || n <= 0) return 0;
    int acts = 0, rows = 0;
    for (int i = 0; i < n; i++) {
        if (kinds[i] != kMSBDWinMenuSeparator) rows++;
        if (kinds[i] == kMSBDWinMenuRowActs) acts++;
    }
    if (!onlyActing || acts == 0) {
        for (int i = 0; i < n; i++) keep[i] = 1;
        return rows;
    }
    int shown = 0, pending = -1;
    for (int i = 0; i < n; i++) {
        keep[i] = 0;
        if (kinds[i] == kMSBDWinMenuSeparator) {
            if (shown) pending = i;   // (the last of a run, once a row is shown above it)
            continue;
        }
        if (kinds[i] != kMSBDWinMenuRowActs) continue;
        if (pending >= 0) { keep[pending] = 1; pending = -1; }
        keep[i] = 1;
        shown++;
    }
    return shown;
}

#endif
