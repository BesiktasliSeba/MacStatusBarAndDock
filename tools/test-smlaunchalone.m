// Mac test of statusbar/SMLaunchAlone.h (tools/test-smlaunchalone.sh).
#import <Foundation/Foundation.h>
#include "../statusbar/SMLaunchAlone.h"
static int pass = 0, fail = 0;
static void ck(BOOL ok, NSString *what) { if (ok) pass++; else { fail++; printf("FAIL  %s\n", what.UTF8String); } }
int main(void) {
    @autoreleasepool {
        NSString *icon = @"SBUIApplicationIconLaunchEventLabel";
        // the 16.6 repro: Settings in role 1, Clock in role 2, nothing on screen, the tap was Settings'
        ck(DMSMLaunchAloneIndex(icon, YES, @[@"com.apple.Preferences", @"com.apple.mobiletimer"], @[@1, @2], @"com.apple.Preferences") == 0, @"Settings alone (role 1)");
        ck(DMSMLaunchAloneIndex(icon, YES, @[@"com.apple.mobiletimer", @"com.apple.Preferences"], @[@1, @2], @"com.apple.Preferences") == 1, @"Settings alone when it is role 2");
        ck(DMSMLaunchAloneIndex(icon, YES, @[@"a", @"b", @"c"], @[@1, @2, @5], @"c") == 2, @"third window's app");
        // two windows of the launched app and one other: the lowest role of the launched app's
        ck(DMSMLaunchAloneIndex(icon, YES, @[@"a", @"b", @"a"], @[@5, @2, @1], @"a") == 2, @"lowest role of the app's windows");
        // not rewritten
        ck(DMSMLaunchAloneIndex(icon, NO, @[@"a", @"b"], @[@1, @2], @"a") == -1, @"a desktop on screen: the join decides");
        ck(DMSMLaunchAloneIndex(@"DismissSwitcherNoninteractive", YES, @[@"a", @"b"], @[@1, @2], @"a") == -1, @"App Switcher card: the stage asked for");
        ck(DMSMLaunchAloneIndex(@"FinalFluidSwitcherGestureAction", YES, @[@"a", @"b"], @[@1, @2], @"a") == -1, @"switcher gesture: the stage asked for");
        ck(DMSMLaunchAloneIndex(nil, YES, @[@"a", @"b"], @[@1, @2], @"a") == -1, @"no label");
        ck(DMSMLaunchAloneIndex(icon, YES, @[@"a"], @[@1], @"a") == -1, @"already alone");
        ck(DMSMLaunchAloneIndex(icon, YES, @[@"a", @"a"], @[@1, @2], @"a") == -1, @"only the app's own windows");
        ck(DMSMLaunchAloneIndex(icon, YES, @[@"a", @"b"], @[@1, @2], nil) == -1, @"no Home Screen tap known");
        ck(DMSMLaunchAloneIndex(icon, YES, @[@"a", @"b"], @[@1, @2], @"") == -1, @"empty tap app");
        ck(DMSMLaunchAloneIndex(icon, YES, @[@"a", @"b"], @[@1, @2], @"c") == -1, @"the tapped app is not in the stage asked for");
        ck(DMSMLaunchAloneIndex(icon, YES, @[@"a", @"b"], @[@1], @"a") == -1, @"mismatched lists");
        ck(DMSMLaunchAloneIndex(icon, YES, @[], @[], @"a") == -1, @"nothing asked");
        // the Mac Switcher's current desktop, a launch from the Home Screen (DMMSWFromHomeAway): the windows that stay away, minimized
        NSIndexSet *(^S)(NSArray<NSNumber *> *) = ^NSIndexSet *(NSArray<NSNumber *> *a) { NSMutableIndexSet *m = [NSMutableIndexSet indexSet]; for (NSNumber *n in a) [m addIndex:n.unsignedIntegerValue]; return m; };
        // the 16.6 repro: Desktop 1 = Settings + Clock, neither on screen nor minimized (SpringBoard started again, the desktop not brought back)
        ck([DMMSWFromHomeAway(YES, YES, 2, 0) isEqualToIndexSet:S(@[@1])], @"Settings comes forward alone, Clock stays away");
        ck([DMMSWFromHomeAway(YES, YES, 2, 1) isEqualToIndexSet:S(@[@0])], @"the second window opens, the first stays away");
        ck([DMMSWFromHomeAway(YES, YES, 2, -1) isEqualToIndexSet:S(@[@0, @1])], @"an app that is none of the desktop's windows: both stay away");
        ck([DMMSWFromHomeAway(YES, YES, 4, 2) isEqualToIndexSet:S(@[@0, @1, @3])], @"four windows, the third opens");
        ck(DMMSWFromHomeAway(YES, YES, 1, 0).count == 0, @"its own window alone: nothing stays away");
        ck(DMMSWFromHomeAway(YES, YES, 0, -1).count == 0, @"an empty desktop");
        // not from the Home Screen (the desktop is on screen), or the app's own other desktop comes: every window joins, as before
        ck(DMMSWFromHomeAway(NO, YES, 2, 0).count == 0, @"a desktop on screen: its windows join");
        ck(DMMSWFromHomeAway(NO, YES, 3, -1).count == 0, @"a desktop on screen, a new app: its windows join");
        ck(DMMSWFromHomeAway(YES, NO, 3, 1).count == 0, @"the app's own other desktop comes whole");
        ck(DMMSWFromHomeAway(NO, NO, 3, 1).count == 0, @"neither");
        printf("test-smlaunchalone: %d passed, %d failed\n", pass, fail);
        return fail ? 1 : 0;
    }
}
