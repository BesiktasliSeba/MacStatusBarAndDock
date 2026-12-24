// DisplayPresentSay.h -- SpringBoard says whether an external display is there (Settings > Displays: its row and its page, common/DisplayPresent.h has
// the rule). From UIKit's own list of screens and its two notes, nothing else read: not under the Display Settings switch, whose code the crash guard
// can switch off, so that switch's own row stays within reach. With the stock status bar nothing of ours is on a display: no row. Included by
// MSBDDisplayRegistry.m.
#pragma once
#include "../common/DisplayPresent.h"

static MSBDDisplayPresence gDMDisplayPresence;
static int gDMDisplayPresentToken;
static void DMDisplayPresentPublish(NSString *why) {
    static int last = -1;
    int now = gDMDisplayPresence.there;
    if (now == last || !gDMDisplayPresentToken) return;
    last = now;
    notify_set_state(gDMDisplayPresentToken, (uint64_t)now);
    notify_post(MSBD_DISPLAY_CHANGED);
    DMLog([NSString stringWithFormat:@"[display] an external display is there: %d (%@)", now, why]);
}
static void DMDisplayPresentLook(NSString *why) {
    int external = 0;
    for (UIScreen *s in DMDispScreens()) if (s != [UIScreen mainScreen]) external++;
    double again = MSBDDisplayPresenceLook(&gDMDisplayPresence, external, CACurrentMediaTime());
    DMDisplayPresentPublish(why);
    if (again > 0) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((again + 0.05) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMDisplayPresentLook(@"none for 3 seconds"); });
}
static void DMDisplayPresentInit(BOOL stock) {
    if (notify_register_check(MSBD_DISPLAY_STATE, &gDMDisplayPresentToken) != NOTIFY_STATUS_OK) { gDMDisplayPresentToken = 0; return; }
    uint64_t said = 0; notify_get_state(gDMDisplayPresentToken, &said);
    if (stock) { DMDisplayPresentPublish(@"the stock status bar"); return; }
    gDMDisplayPresence = MSBDDisplayPresenceStart(said);
    for (NSString *n in @[UIScreenDidConnectNotification, UIScreenDidDisconnectNotification])
        [[NSNotificationCenter defaultCenter] addObserverForName:n object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *x) {
            DMDisplayPresentLook([n isEqualToString:UIScreenDidConnectNotification] ? @"a display connected" : @"a display went");
        }];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMDisplayPresentLook(@"SpringBoard started"); });
}
