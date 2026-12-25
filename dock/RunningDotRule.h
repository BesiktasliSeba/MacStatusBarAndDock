// RunningDotRule.h: which running app gets the Dock's running dot (KT, 1.7.8.1; dock/RunningIndicator.m). Plain C, so tools/test-runningdot.c runs
// the same rule.
//
// iPadOS starts apps the user has not opened: dasd's prewarm (ActivePrewarm=1 in the process's environment; 17.5, 2 Nov: Calendar at 11:57 with no
// one at the iPad), a background launch asked of FrontBoard (18.5, 1-2 Nov: calaccessd opens Calendar suspended with UIFetchContentInBackgroundAction
// after each iCloud calendar sync, every ~36 min -- "Bootstrapping app<com.apple.mobilecal> with intent background"), Background App Refresh, a push,
// a location event. SpringBoard lists all of them in -runningApplications, and the dot showed under the app's icon although nothing of it had been
// on screen (KT, A12Z: "the calendar keeps launching in background and i see an open app indicator underneath"). iPadOS's own Dock has no dots, so
// what a dot says is ours: as on a Mac, an app the user has open -- not a process iPadOS keeps in the background.
//
// The rule. A running app has its dot when its process has been on screen (SpringBoard's process state says foreground) since that process started,
// or when the user has a window of it that is not on screen now (on another Mac Switcher desktop, or minimized -- also one our restore brings back
// minimized after a respring, invisible from its first frame: their apps kept their dot before, and a window there is open). The process is told
// apart by its pid: a process iPadOS starts again in the background after the one the user had open ended (a respring, memory) starts without a
// dot. Apps with a window on screen and our own apps (Activity Monitor) are not decided here -- RunningIndicator.m adds them as before, running or
// not. Without SpringBoard's process state in the known shape, every running app has its dot (as before 1.7.8.1).
#pragma once
#include "../common/IdlePulse.h"   // (RunningIndicator.m's dot poll backs off between changes: the same rule as the status bar's timers)
#define kMSBDRunningDotIdleInterval 2.0   // seconds between two looks at the dots while nothing changes (0.75 s after a change or event)

// The pid to remember as "seen on screen" for an app after this look: its process's pid while that process is on screen now or was seen before;
// 0 (nothing remembered) when it is not running, or it is another process than the one seen.
static inline int MSBDDotSeenPid(int running, int pid, int onScreenNow, int seenPid) {
    if (!running || pid <= 0) return 0;
    if (onScreenNow) return pid;
    return seenPid == pid ? pid : 0;
}
// Whether a running app has the dot. stateKnown: SpringBoard's process state was read (pid, foreground) -- without it, every running app has it.
// seenPid: what MSBDDotSeenPid gave for this look. windowAway: a window of it on another desktop, or minimized.
static inline int MSBDDotShown(int running, int stateKnown, int pid, int seenPid, int windowAway) {
    if (!running) return 0;
    if (!stateKnown) return 1;
    if (pid > 0 && seenPid == pid) return 1;
    return windowAway ? 1 : 0;
}
// An app that our quit is ending (264, KT 14 Dec, M2 16.6: "dots don't disappear fast and properly when i closed the app from the red button"):
// the red light on its last window, Force Quit, Activity Monitor's Quit -- MacStatusBar's DMForceQuitBundle, which ends the app 0.45 s after the
// click (its window's close first) as the App Switcher's swipe-up ends it. The dot waited for the 0.75 s poll after the process had gone: 0.6-1.7 s
// after the click on the M2 (0.6-1.15 s for Notes, Calendar and Settings in a window, 1.3-1.7 s for Settings in Apple's compatibility window).
// As on a Mac, where the dot goes with the Quit, it goes at the click: from the quit until the process the quit ends has gone, at most
// kMSBDQuitDotHoldS -- an app still running after that (a quit that did not end it) has its dot back with the next look. quitOpen: a quit of the
// app by us is open (not opened again since); sinceQuit: seconds since that quit; quitPid: the process it ends (0 none known, -1 starting);
// pidNow: the app's process now (0 none). A later process of it (the app opened again) keeps its dot.
#define kMSBDQuitDotHoldS 3.0
static inline int MSBDQuitHidesDot(int quitOpen, double sinceQuit, int quitPid, int pidNow) {
    if (!quitOpen || sinceQuit < 0.0 || sinceQuit >= kMSBDQuitDotHoldS) return 0;
    if (pidNow <= 0) return 1;
    return quitPid <= 0 || quitPid == pidNow;
}

// Where the dot goes under its picture on iPadOS 15/16 (RunningIndicator.m RIUpdate, the picture from iconImageFrame and the Dock's content scale):
// pictureBottom, pictureH, d (the dot's size) and limit in the icon view's space (pt) -> the dot's top. The dot sits a share of the picture below it
// (macOS), and no lower than the limit: the bottom of the room it is seen in. 264 (KT 14 Dec, M2 iPadOS 16.6 with native Stage Manager: "the active app
// dots in the dock aren't well positioned"): the limit was always the icon view's bottom, and in landscape the Dock draws its pictures at 0.85 of the 60 pt
// view -- the picture ends at 55.5 pt, the dot was put at 55.5 pt, on the picture's edge, with 10.5 pt of the platter empty below it (portrait 0.745:
// 3.2 pt under the picture). The limit is now the Dock's platter -- or the first view that clips, the icon view itself included, and the icon view's
// bottom for a side Dock --, as the 17+ path (the drawn picture) already does. No room below the picture inside the limit: at the limit, as 1.2.4 did (before17); 17+ (this
// path only when the drawn picture was not found) keeps the dot under the picture then (the 18.7.2 tester: a view as tall as its picture).
static inline double MSBDDotTop1516(double pictureBottom, double pictureH, double d, double limit, int before17) {
    double g = pictureH * 0.09; if (g < 3.0) g = 3.0;
    g = (double)(long)(g + 0.5);   // (round(MAX(3.0, h * 0.09)), the gap the Dock has used since 1.2.4)
    double y = pictureBottom + g;
    double lowest = limit - d - 0.5;
    if (y > lowest && lowest > 0.0 && (lowest >= pictureBottom || before17)) y = lowest;
    return y;
}
