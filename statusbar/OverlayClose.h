// OverlayClose.h -- when Spotlight closes an open menu, dialog or question of ours (StatusBar.x's tick: "came up while a menu or question was
// open"), like a Mac's menus when Mission Control opens. Plain C, so the Mac test (tools/test-overlayclose.sh) runs this very rule.
// The tick reads "came up" as "is showing", two ticks in a row. An app picked in Spotlight that becomes Fit to Window's third window gets its side
// question at once, while that Spotlight is still going away (it reads as shown for its dismissal, ~0.45 s: two ticks), so the question closed by
// itself 0.45 s later -- the default arrangement, without a choice (1.8.1 item 11: Aerial, iPad 2 and M1). The side question notes a Spotlight
// already showing when it opened (DMShowSidePrompt) and that one does not close it: it stays up and waits for the answer, as from every other way
// of opening an app. Once that Spotlight has gone, a Spotlight brought up later closes it as before. Every other overlay notes nothing: a menu of the
// bar opened over Spotlight still goes, as before 1.8.1.
#ifndef MSBD_OVERLAY_CLOSE_H
#define MSBD_OVERLAY_CLOSE_H

// 1.8.9.9 (190-F6 fault 3): a menu of the bar (a title's or a status item's) closes when another app comes forward without a touch on the bar (a
// link, a shortcut, Siri, a notification, the app under it quitting, Command-Tab): the old app's menu stood open under the new app's name until a
// tap. As on a Mac, where a menu closes when its app stops being the active one. Only a bar menu on the iPad's own screen and only on a front change
// there (a TV's bar follows its own front, B69: its menus as before); dialogs and questions never (Fit's side question opens around a launch and
// decides by itself). A pick in the menu closes it first (as before), so there is nothing left to close then.
#ifndef MSBD_MENU_CLOSE_ON_FRONT   // (hold switch, ONE: 0 = 1.8.9.8, the menu stays)
#define MSBD_MENU_CLOSE_ON_FRONT 1
#endif
static inline int MSBDMenuClosesOnFront(int barMenuOpen, int onIPadScreen, int frontChanged) {
    return MSBD_MENU_CLOSE_ON_FRONT && barMenuOpen && onIPadScreen && frontChanged;
}

// shownNow: Spotlight is showing; shownWhenOpened: the side question noted it showing when it opened (and it has not gone since).
static inline int MSBDSpotlightCameUp(int shownNow, int shownWhenOpened) { return shownNow && !shownWhenOpened; }
// What the overlay keeps of that note on a tick: only for as long as that Spotlight stays.
static inline int MSBDSpotlightStillFromOpen(int shownNow, int shownWhenOpened) { return shownNow && shownWhenOpened; }
// The same for Notification Center (code review 1.8.1, 1): what was tapped there while unlocked goes to its window, the question for a third window comes while the Cover Sheet goes away (it
// reads as shown for its dismissal), and only a Cover Sheet pulled down later closes the question.
static inline int MSBDCoverSheetCameUp(int shownNow, int shownWhenOpened) { return MSBDSpotlightCameUp(shownNow, shownWhenOpened); }
static inline int MSBDCoverSheetStillFromOpen(int shownNow, int shownWhenOpened) { return MSBDSpotlightStillFromOpen(shownNow, shownWhenOpened); }

#endif
