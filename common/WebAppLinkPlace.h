// WebAppLinkPlace.h -- 291f (1.9.0 Web Apps): where a Web Apps link's place stands, and what Settings' pages do with it. Plain C, no state:
// the state lives in the Web Apps page's code (statusbar/macstatusbarprefs/MSBWebAppsController.m); the rule is tested on the Mac
// (tools/test-webapplinkplace.sh).
//
// A link's place: Add Web App's sheet filled in (WEB_APPS/ADD-), Add to Dock's (WEB_APPS/DOCK-), or one web app's page (WEB_APPS/APP-<id>). With
// Web Apps' own row in Settings' main list (291e ADD 1), Settings may put up the Web Apps page more than once for one link, and look at it again:
//  - the main list's row request checks its page again a moment later (StatusBarSettingsRow.x OpenPage) and took the app's page the link had
//    pushed for a page "left open": it popped back to the list (the candidate rows: `row 6: back to the page from MSBWebAppsController >
//    MSBWebAppDetailController`, the Web Apps list shown, 15.6.1 and 17.5.1);
//  - SpringBoard sends a Settings link a second time once Settings' window is there, and Settings' own navigation can put up a new Web Apps page
//    for it: the place was used up by the first page, so the new one showed only the list (Add to Dock's sheet never seen).
// So: a place waits until a page shows it (no time limit, as before). Once shown, for kMSBDWebAppLinkAgain seconds, what the page shows is kept
// (no pop back to the list), and a NEW page for that link shows it again; never the page that showed it (its Back to the list stays there). The
// person's own step on it -- the sheet's Add or Cancel, Back to the list -- ends it (the page code clears the place then).
#ifndef MSBD_WEBAPPLINKPLACE_H
#define MSBD_WEBAPPLINKPLACE_H

#define kMSBDWebAppLinkAgain 10.0

enum { MSBDWebAppLinkNone = 0, MSBDWebAppLinkWaits = 1, MSBDWebAppLinkShown = 2 };
// The place's state now: none, waiting for a page, or shown less than kMSBDWebAppLinkAgain s ago.
static inline int MSBDWebAppLinkState(int place, int shown, double shownAt, double now) {
    if (!place) return MSBDWebAppLinkNone;
    if (!shown) return MSBDWebAppLinkWaits;
    return (now >= shownAt && now - shownAt < kMSBDWebAppLinkAgain) ? MSBDWebAppLinkShown : MSBDWebAppLinkNone;
}
// May a Web Apps page that is on screen and settled show the place now? (thisPageShowedIt: this very page showed it already)
static inline int MSBDWebAppLinkTakes(int state, int thisPageShowedIt) {
    return state == MSBDWebAppLinkWaits || (state == MSBDWebAppLinkShown && !thisPageShowedIt);
}

// 291g (S7): where no row request takes a link that comes again -- the Status Bar page's own Web Apps row, Settings' list without ours --
// Settings follows it itself: its navigation goes back to the page of the link's first part, the Web Apps page, which popped the app's page
// the link had pushed, and that page took its own reappearance for the person's Back to the list (the candidate rows' S7, 17.5.1, 2 of 2:
// `the place is done (Back to the list)` 26-31 ms after the link). So the same link is noted when it reaches Settings' URL handler, before
// Settings follows it (sameLinkAt): a page that comes back on screen less than kMSBDWebAppLinkCameBack s later, while its place is shown, came
// back by Settings' step -- the place stays and that page shows it again. Later, it is the person's Back, as before.
#define kMSBDWebAppLinkCameBack 2.0
static inline int MSBDWebAppLinkSettingsBack(int state, double shownAt, double sameLinkAt, double now) {
    return state == MSBDWebAppLinkShown && sameLinkAt >= shownAt && now >= sameLinkAt && now - sameLinkAt < kMSBDWebAppLinkCameBack;
}

// 291h (ADD 1, a warm Settings): Settings' URL handler takes down what is presented each time a link comes (15.6.1 and 18.5 -[PSURLManager
// processURL:...]) -- the sheet a page showed for the link's first copy goes when SpringBoard sends the second --, and it hands a page it shows
// already only the rest of the link when the link's first parts name the pages it shows (the S6b row on 15.6.1: no sheet on a warm Settings). The same
// link reaching a page again (Settings handing it the rest, or the row request finding it shown): the page that showed the place shows it again
// only when what it showed is no longer up (the sheet gone, the app's page no longer over it); the person never takes a sheet down without its
// Add or Cancel, which end the place. A page that did not show it asks the rule above.
static inline int MSBDWebAppLinkShowAgain(int state, int thisPageShowedIt, int stillUp) {
    return state != MSBDWebAppLinkNone && thisPageShowedIt && !stillUp;
}

// 315 (review 310 F1.1.3): the same link as the last one, again -- SpringBoard's own second copy of that pick (statusbar/MSBDCoreInit.x
// DMOpenSettingsLinkAs sends a Settings link at most twice, the second once Settings is in front, at most ~4.5 s after the first) or a new pick of
// the same item? While its place is kept: the copy, for kMSBDWebAppLinkAgain s, as before. Once the person ended it (the sheet's Cancel or Add,
// Back to the list): a copy only while the second copy has not come yet and within kMSBDWebAppLinkSecondCopy s of the first; else a new pick.
// Until 315 any same link within 10 s was dropped: Cancel, then Add to Dock... again, showed the list only. copiesSeen: copies of it so far (1:
// the first only); sinceFirst: s since the first.
#define kMSBDWebAppLinkSecondCopy 6.0
static inline int MSBDWebAppLinkIsCopy(int placeKept, int copiesSeen, double sinceFirst) {
    if (sinceFirst < 0 || sinceFirst >= kMSBDWebAppLinkAgain) return 0;
    if (placeKept) return 1;
    return copiesSeen < 2 && sinceFirst < kMSBDWebAppLinkSecondCopy;
}

enum { MSBDWebAppRowBackToPage = 0, MSBDWebAppRowTakePlace = 1, MSBDWebAppRowKeep = 2 };
// What the main list's row request does when it finds the Web Apps page shown already: back to the page (one of its lists put away, as a tap
// on the row shows it: no link place), back to the page and the place shown there (a place waits), or nothing (the place was just shown).
static inline int MSBDWebAppRowAct(int state) {
    return state == MSBDWebAppLinkShown ? MSBDWebAppRowKeep : state == MSBDWebAppLinkWaits ? MSBDWebAppRowTakePlace : MSBDWebAppRowBackToPage;
}

#endif
