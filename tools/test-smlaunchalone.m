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
        printf("test-smlaunchalone: %d passed, %d failed\n", pass, fail);
        return fail ? 1 : 0;
    }
}
