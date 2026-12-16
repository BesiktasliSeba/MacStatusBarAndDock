// Mac test of the bar's name for an app opened as a new window (291c, common/LaunchName.h): the launch request names the app at once, until its
// window is up, something else comes forward, or the hold is over. Run by tools/test-launchname.sh (also against made-to-fail copies).
#import <Foundation/Foundation.h>
#ifdef LN_HEADER
#include LN_HEADER
#else
#include "../common/LaunchName.h"
#endif
static int fails = 0, checks = 0;
static void check(BOOL ok, NSString *what) { checks++; if (!ok) { fails++; printf("FAIL  %s\n", what.UTF8String); } else printf("PASS  %s\n", what.UTF8String); }
static MSBDLaunchNameVerdict V(NSString *l, NSString *atLaunch, double until, double now, NSString *without, double windowSince) {
    return MSBDLaunchNameStep(l, atLaunch, until, now, without, windowSince, NULL);
}
int main(void) {
    @autoreleasepool {
        NSString *web = @"local.webapp.a0083ee7c59a58c5", *prefs = @"com.apple.Preferences", *notes = @"com.apple.mobilenotes";
        double t0 = 100.0, until = t0 + kMSBDLaunchNameHold;
        // noting
        check(MSBDLaunchNameShouldNote(web, prefs, 0), @"a web app opened from Settings' Open row is noted (the bar named Settings)");
        check(MSBDLaunchNameShouldNote(web, nil, 0), @"an app opened from the Home Screen (no app in the bar) is noted");
        check(!MSBDLaunchNameShouldNote(web, prefs, YES), @"never the window restore after a respring");
        check(!MSBDLaunchNameShouldNote(web, web, NO), @"never the app the bar names already");
        check(!MSBDLaunchNameShouldNote(nil, prefs, 0) && !MSBDLaunchNameShouldNote(@"", prefs, 0), @"never without an app");
        // the cold start on iPadOS 18.5, 16 Dec 02:01: open request at t0, window up 1.57 s later
        check(V(web, prefs, until, t0 + 0.0, prefs, 0) == MSBDLaunchNameKeep, @"at the request: the web app is named, not Settings");
        check(V(web, prefs, until, t0 + 1.2, prefs, 0) == MSBDLaunchNameKeep, @"1.2 s in, no window yet: still the web app");
        check(V(web, prefs, until, t0 + 1.57, web, t0 + 0.87) == MSBDLaunchNameDrop, @"its window up and in front: the note goes (the window names it)");
        check(V(web, prefs, until, t0 + 1.5, prefs, t0 + 0.87) == MSBDLaunchNameKeep, @"its window up 0.6 s, not yet the front one (Zetsu: 0.7 s): still the web app, no flick back to Settings");
        check(V(web, nil, until, t0 + 0.5, nil, 0) == MSBDLaunchNameKeep, @"from the Home Screen: named while its window comes");
        // ways the note goes early
        check(V(web, prefs, until, t0 + 0.8, notes, 0) == MSBDLaunchNameDrop, @"another app came forward meanwhile (Notes tapped): Notes, not the launch");
        check(V(web, nil, until, t0 + 0.8, notes, 0) == MSBDLaunchNameDrop, @"from the Home Screen, then another app forward: that app");
        check(V(web, prefs, until, t0 + 3.0, prefs, t0 + 1.0) == MSBDLaunchNameDrop, @"its window up 2 s and still behind another: the engine's order stands");
        check(kMSBDLaunchNameWindowGrace >= 1.0 && kMSBDLaunchNameWindowGrace < kMSBDLaunchNameHold, @"the window's grace covers Zetsu's 0.7 s and is shorter than the hold");
        check(V(web, prefs, until, until, prefs, 0) == MSBDLaunchNameDrop, @"the hold over with no window (a start that never came): the bar names Settings again");
        check(V(web, prefs, until, until + 30.0, prefs, 0) == MSBDLaunchNameDrop, @"long after: dropped");
        check(V(nil, prefs, until, t0, prefs, 0) == MSBDLaunchNameDrop, @"no note: nothing named");
        // the hold itself
        check(kMSBDLaunchNameHold >= 3.0 && kMSBDLaunchNameHold <= 6.0, @"the hold covers a slow cold start (>= 3 s) and ends before Zetsu's 6 s rescue");
        // reasons for the log
        const char *why = NULL;
        MSBDLaunchNameStep(web, prefs, until, t0 + 0.8, notes, 0, &why);
        check(why && strstr(why, "another app"), @"the reason names the other app coming forward");
        why = "x"; MSBDLaunchNameStep(web, prefs, until, t0 + 0.1, prefs, 0, &why);
        check(why == NULL, @"no reason while it is kept");
    }
    printf("%d checks, %d failed\n", checks, fails);
    return fails ? 1 : 0;
}
