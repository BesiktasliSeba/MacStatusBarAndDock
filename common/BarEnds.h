// BarEnds.h -- the menu bar's two ends never meet (1.8.8.1; the owner, 21 Nov: "Currently what happens with the app menus in status bar when ipad is
// turned to portrait, on smaller iPads especially? They don't clash with the right side right?"). Plain C, so the Mac test (tools/test-barends.sh)
// runs these very numbers. Every x is in leading coordinates (from the bar's leading edge: the left in English, the right in a right-to-left
// language; StatusBar.x DMBarRTL).
//  - The left end: the Apple logo, the traffic lights, then the menu titles (the app's name, File, Edit, the app's own menus, then ours: Go,
//    Window, Display, Audio). They end a title gap before the right end. Since 1.8.9.5 that is their only bound, in landscape and portrait alike:
//    the left half's cap (the middle less 24 pt, D62) is gone (the owner, 4 Dec, Safari on the 11" in landscape: "Its landscape too, so how does
//    it not fit?"). This rule is what keeps the two ends apart, as it has since 1.8.8.1.
//  - The right end: the status icons (iPadOS's, and ours left of them: Wi-Fi, VPN, mute, SSH), the Spotlight and Control Center icons and the
//    clock (the date, then the time). It is laid out first; the titles take the room it leaves.
//  - Room short (a narrow bar in portrait, many status icons): the date goes first, and only when the titles need its room (as a Mac's menu
//    extras give way to an app's menus), then the app's own titles from the end, ours last (AppMenus.h's room kept for ours, as before). The
//    time stays.
// The Live Activities' pills (LiveActivities.h: left of our icons, never before 12 pt past the bar's middle, MSBDLARoom) are part of the right end
// where they show (MSBDBarEndWithPills): with the left half's cap gone, nothing else would keep the titles off them.
#ifndef MSBD_BAR_ENDS_H
#define MSBD_BAR_ENDS_H
#include <float.h>

// Where the right end starts, from one layout of it: iconsEnd -- where the status icons have to end (the Spotlight or the Control Center icon,
// or the clock with neither) --; trailLead -- where iPadOS's status icons start (none: DBL_MAX) --; regionLead -- iPadOS's items in its other
// regions in the bar's right half (none: DBL_MAX) --; ours -- the room our icons take left of those. shift: the same layout with the clock that
// much shorter (+, the date gone) or longer (-, the date back): the status icons and everything from them to the clock move with it, the other
// regions' items stay where iPadOS put them, our icons stay left of whichever starts first. shift 0: the layout's own.
static inline double MSBDBarEndLead(double iconsEnd, double trailLead, double regionLead, double ours, double shift) {
    double icons = trailLead < DBL_MAX ? trailLead + shift : DBL_MAX;
    if (regionLead < icons) icons = regionLead;
    if (icons < DBL_MAX) icons -= ours;
    double e = iconsEnd + shift;
    return icons < e ? icons : e;
}

// The right end with the Live Activities' pills (pillsLead: where the first of them starts; none: DBL_MAX). They count where this layout put them
// in either date state: the date's turn would move them, and change how many fit (MSBDLARoom grows with the date gone), so the titles judged by
// where they would go could make the date come and go at every layout. So while they show the titles end a title gap before them, and the date
// keeps its place (they are left of it, MSBDBarDateShows).
static inline double MSBDBarEndWithPills(double lead, double pillsLead) { return pillsLead < lead ? pillsLead : lead; }

// The end of the menu titles' room: a title gap before the right end without the date (leadNoDate), and never past barEnd (the bar's trailing
// edge, the width; 0 on the Lock Screen: every title hides).
static inline double MSBDBarTitlesEnd(double barEnd, double leadNoDate, double gap) {
    double e = leadNoDate - gap;
    return e < barEnd ? e : barEnd;
}

// Whether the date shows: the titles, laid out in the room the right end leaves without the date (they end at titlesEnd), and a title gap still
// fit before the right end with the date (leadWithDate). shown: the date in this layout; half a point either way, so titles that end right at the
// edge do not switch the date at every layout. timeShown: the date only goes while the time shows (the clock stays).
static inline int MSBDBarDateShows(int timeShown, int shown, double titlesEnd, double leadWithDate, double gap) {
    if (!timeShown) return 1;
    double need = titlesEnd + gap;
    return shown ? need <= leadWithDate + 0.5 : need <= leadWithDate - 0.5;
}

#endif
