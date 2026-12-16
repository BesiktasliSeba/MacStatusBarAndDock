// LaunchName.h -- the menu bar names an app opened as a NEW window from the moment its launch is asked for (291c, KT's 1.9.0 blocker ADD 1:
// a web app opened from Settings' Open row showed "Settings" in the bar for 1.6 s on a cold start, Zetsu, iPadOS 18.5, 16 Dec 02:01). The launch
// request already names the app (an open request, a Dock or Home Screen icon, Spotlight, the Mac Switcher): the bar names it from then, not only
// once its window is up -- a cold start shows nothing of the app for 1-2 s, and the bar kept the app it was opened from. Every app the same way
// (a web app is an app). The engines whose windows are ours (Aerial, Zetsu, MilkyWay4: statusbar/MSBDLegacyEngines.x DMActiveApp, noted by
// statusbar/MSBDAppMenusHost.x DMWindowedLaunch); Stage Manager names the window SpringBoard shows (its own launch). Foundation only;
// tools/test-launchname.sh runs this very code on the Mac.
//
//  - The note: the app, the app the bar named when the launch was asked for (nil: none, the Home Screen), until when (kMSBDLaunchNameHold).
//    Never for the window restore after a respring (many apps at once: the bar names the restored front window), never for the app the bar names
//    already (MSBDLaunchNameShouldNote).
//  - Each time the bar's app is asked (MSBDLaunchNameStep, given the app the bar would name without the note):
//      the launched app is named anyway (its window is up and in front, or it opened full screen) -> the note goes, its job is done;
//      its window is there but still not in front kMSBDLaunchNameWindowGrace after it appeared -> the note goes: the engine's order stands
//        (a new window takes a moment to become the front one: Zetsu's came 0.7 s before the bar's front changed, 16 Dec 02:01:09.3 / 10.0 --
//        dropped at once, the bar went back to "Settings" for that moment);
//      another app than the one named at the launch -> the note goes: something else came forward meanwhile (a tap on another window, Cmd-Tab);
//      the hold is over (a start that never came up: an app that quit at once, a launch refused) -> the note goes, the bar names what is there;
//      else (the bar would still name the app the launch was asked from, the window not up yet) -> the launched app is named.
#pragma once
#import <Foundation/Foundation.h>

static const double kMSBDLaunchNameHold = 5.0;   // (s: a cold start's window on the slowest iPad we test, iPadOS 16.7.7 + Zetsu, comes within ~4 s; Zetsu's own rescue is at 6 s)
static const double kMSBDLaunchNameWindowGrace = 1.5;   // (s: its window up, not yet the front one)

typedef NS_ENUM(int, MSBDLaunchNameVerdict) {
    MSBDLaunchNameDrop = 0,      // the note goes: the bar names what it would without it
    MSBDLaunchNameKeep = 1,      // the launched app is the bar's app
};

static inline BOOL MSBDLaunchNameSame(NSString *a, NSString *b) { return [(a ?: @"") isEqualToString:(b ?: @"")]; }

// Whether a launch is noted: a new window's launch, not the restore's, of an app the bar does not name already.
static inline BOOL MSBDLaunchNameShouldNote(NSString *launched, NSString *barNow, BOOL restoring) {
    if (!launched.length || restoring) return NO;
    return !MSBDLaunchNameSame(launched, barNow);
}

// The verdict for the note (launched, barAtLaunch, until) at `now`, with `barWithout` the app the bar names without the note and
// `windowSince` when the launched app's window was first seen (0: none yet; the caller keeps it). *why (may be NULL): the reason a note goes,
// for the debug log.
static inline MSBDLaunchNameVerdict MSBDLaunchNameStep(NSString *launched, NSString *barAtLaunch, double until, double now,
                                                       NSString *barWithout, double windowSince, const char **why) {
    const char *w = NULL;
    MSBDLaunchNameVerdict v = MSBDLaunchNameDrop;
    if (!launched.length) w = "no launch noted";
    else if (MSBDLaunchNameSame(barWithout, launched)) w = "the app is the bar's app now";
    else if (windowSince > 0 && now - windowSince >= kMSBDLaunchNameWindowGrace) w = "its window is up, not in front";
    else if (!MSBDLaunchNameSame(barWithout, barAtLaunch)) w = "another app came forward";
    else if (now >= until) w = "its window did not come in time";
    else v = MSBDLaunchNameKeep;
    if (why) *why = w;
    return v;
}
