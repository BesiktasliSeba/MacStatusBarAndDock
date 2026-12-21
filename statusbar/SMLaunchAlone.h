// SMLaunchAlone.h -- the Stage Manager engine (iPadOS 16-18): which window of a stage SpringBoard asks for opens ALONE when an app is opened
// from its icon with nothing on screen (Mac test tools/test-smlaunchalone.sh).
// iPadOS 16.6 (21 Dec): an icon tap at the Home Screen made within ~0.1 s of a Home press (the Home transition still running) reaches
// SpringBoard's launch with the layout roles already set to the app's last stage -- the app in role 1 and every window that shared that stage in
// the others ("1 Settings, 2 Clock, 5-9 empty", label SBUIApplicationIconLaunchEventLabel) -- where a tap made later reaches it with no roles at
// all (the launch join's own "from the Home Screen: alone" then holds, DMSMJoinDesktop). With the windows minimized by that Home press there is
// no desktop to keep, so the transition was left as SpringBoard built it and the other app's window came back with the app. An icon launch
// with nothing on screen opens only the app tapped, as a launch from the Home Screen does; App Switcher cards, Command-Tab and the switcher
// gestures (other labels) still show the stage they ask for.
#ifndef MSBD_SM_LAUNCH_ALONE_H
#define MSBD_SM_LAUNCH_ALONE_H
#import <Foundation/Foundation.h>
// label: the request's event label; noDesktop: no desktop to keep (nothing on screen that is not minimized); askedBundles / askedRoles: the
// windows SpringBoard asked for (apps' bundle identifiers, their roles); launched: the app the icon tap opens (nil: not known).
// The index of the window that opens alone (the launched app's, lowest role first), or -1: leave the transition to the other rules.
static inline NSInteger DMSMLaunchAloneIndex(NSString *label, BOOL noDesktop, NSArray<NSString *> *askedBundles, NSArray<NSNumber *> *askedRoles, NSString *launched) {
    if (!noDesktop || ![label isKindOfClass:[NSString class]] || ![label isEqualToString:@"SBUIApplicationIconLaunchEventLabel"]) return -1;
    if (![launched isKindOfClass:[NSString class]] || !launched.length || askedBundles.count < 2 || askedRoles.count != askedBundles.count) return -1;
    NSInteger best = -1; BOOL other = NO;
    for (NSUInteger i = 0; i < askedBundles.count; i++) {
        if (![askedBundles[i] isEqualToString:launched]) { other = YES; continue; }
        if (best < 0 || [askedRoles[i] longLongValue] < [askedRoles[(NSUInteger)best] longLongValue]) best = (NSInteger)i;
    }
    return other ? best : -1;
}
#endif
