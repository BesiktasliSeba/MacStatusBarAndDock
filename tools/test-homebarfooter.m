// Mac test of the Home Bar switch's Stage Manager footer (common/HomeBarFooter.h, 304b): when it shows, the group it goes on in Settings' main list
// (15-17: Apple's block with Bluetooth, where the switch sits), never past the row Settings fills in on its own queue, never over Apple's own text.
#import <Foundation/Foundation.h>
#include "../common/HomeBarFooter.h"
static int fails = 0;
static void check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) fails++; }
static NSArray<NSNumber *> *T(NSArray *a) { return a; }
int main(void) {
    @autoreleasepool {
        NSString *t = MSBDHomeBarFooterFor(16, YES, 2);
        check([t isEqualToString:@"With Stage Manager, iPadOS shows the home bar only for a window in full screen."], @"F1 iPadOS 16, Stage Manager iPad, a home bar: the footer");
        check(MSBDHomeBarFooterFor(16, YES, 0) != nil, @"F2 pill state not known yet (the row shows then): the footer too");
        check(MSBDHomeBarFooterFor(16, YES, 1) == nil, @"F3 no home bar (no row): no footer");
        check(MSBDHomeBarFooterFor(16, NO, 2) == nil, @"F4 an iPad without Stage Manager (iPad Air 4, mini 6 on 16): no footer");
        check(MSBDHomeBarFooterFor(15, YES, 2) == nil, @"F5 iPadOS 15 (no Stage Manager): no footer");
        check(MSBDHomeBarFooterFor(17, YES, 2) == nil && MSBDHomeBarFooterFor(18, YES, 2) == nil, @"F6 17 and 18: not measured yet, no footer");
        check([t rangeOfString:@"\u2014"].location == NSNotFound && [t rangeOfString:@"\u2013"].location == NSNotFound && [t canBeConvertedToEncoding:NSASCIIStringEncoding], @"F7 plain ASCII, no dashes");
        // the group: Apple's block on 16.6 as an M2 iPad Pro's list has it (group, Apple Account, group, Airplane, Wi-Fi, Bluetooth, SSH, Home Bar, VPN, group, ...)
        NSArray *m2 = T(@[@0, @-1, @0, @6, @2, @2, @6, @6, @2, @0, @2]);
        check(MSBDHomeBarFooterGroup(m2, 7) == 2, @"G1 the Home Bar row's block: the group row above Airplane Mode");
        check(MSBDHomeBarFooterGroup(T(@[@0, @-1, @6, @2, @6]), 4) == NSNotFound, @"G2 the row Settings fills in comes first: nothing found (never read past it)");
        check(MSBDHomeBarFooterGroup(T(@[@2, @2, @6]), 2) == NSNotFound, @"G3 no group row above: nothing");
        check(MSBDHomeBarFooterGroup(m2, NSNotFound) == NSNotFound && MSBDHomeBarFooterGroup(m2, 0) == NSNotFound && MSBDHomeBarFooterGroup(m2, 99) == NSNotFound, @"G4 no row / first row / past the end: nothing");
        check(MSBDHomeBarFooterGroup(T(@[@0, @6]), 1) == 0, @"G5 a group right above the row");
        check(MSBDHomeBarFooterMayPut(nil, t), @"P1 a group without a footer: ours goes on");
        check(MSBDHomeBarFooterMayPut(t, t), @"P2 ours already there: kept (a list built again)");
        check(!MSBDHomeBarFooterMayPut(@"Apple's own text", t), @"P3 Apple's own footer: never replaced");
        check(!MSBDHomeBarFooterMayPut(nil, nil) && !MSBDHomeBarFooterMayPut(nil, @""), @"P4 no footer of ours: nothing put");
    }
    printf("test-homebarfooter: %s (%d failed)\n", fails ? "FAILED" : "all pass", fails);
    return fails ? 1 : 0;
}
