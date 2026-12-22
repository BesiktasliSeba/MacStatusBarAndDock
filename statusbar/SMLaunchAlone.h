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
// The Mac Switcher's desktops, two or more (MacSwitcherSM.h DMMSWSMJoin): a launch joins the CURRENT desktop's windows -- every window recorded
// there that is not minimized. With nothing on screen (the launch starts from the Home Screen) none of them is on screen either: they went with a
// Home SpringBoard made as it builds it, or SpringBoard started again and the desktop was not brought back (no Home Screen within 20 min of the
// start: the iPad left locked). Joined, they came back with the app -- Settings opened from the Dock at the empty Home Screen brought back the
// window it had shared its stage with (iPadOS 16.6, 21 Dec: "Settings comes forward on Desktop 1 (1 window(s) with it)"), where with one desktop
// the launch join's own "from the Home Screen: alone" held (DMSMJoinDesktop). From the Home Screen the app opens alone here too, and the
// desktop's other windows stay away as minimized windows: back from the Dock or with their own app, as after a Home press.
// fromHome: the launch starts from the Home Screen (nothing on screen); onCurrent: it opens on the iPad's current desktop (the app's own other
// desktop comes whole, Go to the App's Desktop); count: the current desktop's windows that are not minimized; mine: the index among them of the
// window that opens (it comes forward), -1 when it is none of them.
// The indexes of the windows that stay away, to be marked minimized (empty: every window joins, as before).
static inline NSIndexSet *DMMSWFromHomeAway(BOOL fromHome, BOOL onCurrent, NSUInteger count, NSInteger mine) {
    NSMutableIndexSet *away = [NSMutableIndexSet indexSet];
    if (!fromHome || !onCurrent) return away;
    for (NSUInteger i = 0; i < count; i++) if ((NSInteger)i != mine) [away addIndex:i];
    return away;
}
#endif
