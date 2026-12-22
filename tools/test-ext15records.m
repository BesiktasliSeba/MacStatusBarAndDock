// test-ext15records.m -- see test-ext15records.sh: common/TVWindowRecords.h, run on the Mac.
#import <Foundation/Foundation.h>
#include <stdio.h>
#include "TVWindowRecords.h"
static int gFails;
static void check(BOOL ok, const char *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what); if (!ok) gFails++; }
static NSString *names(NSArray *l) { return [[l valueForKey:@"bundle"] componentsJoinedByString:@" "]; }
static int actives(NSArray *l) { int n = 0; for (NSDictionary *r in l) if (r[@"active"]) n++; return n; }
int main(void) { @autoreleasepool {
    CGRect f = CGRectMake(0.1, 0.2, 0.46, 0.5);
    NSDictionary *a = MSBDTVRecord(@"a", f, 2560, NO, NO, YES), *b = MSBDTVRecord(@"b", f, 2560, YES, NO, NO), *c = MSBDTVRecord(@"c", f, 2560, NO, YES, NO), *game = MSBDTVRecord(@"g", CGRectNull, 2560, NO, NO, NO);
    check(CGRectEqualToRect(MSBDTVRecordFrame(a), f) && [a[@"points"] intValue] == 2560, "a window's frame and the size it was for are kept");
    check([b[@"dock"] boolValue] && !b[@"full"] && [c[@"full"] boolValue] && !c[@"dock"] && a[@"active"] && !b[@"active"], "in the Dock, full screen, active: each said only where it is so");
    check(CGRectIsNull(MSBDTVRecordFrame(game)), "an app that only fills the display has no frame");
    check([MSBDTVRecord(@"a", CGRectMake(0.1000000001, 0.2, 0.46, 0.5), 2560, NO, NO, YES) isEqual:a], "a place that did not change gives the same entry (nothing is written)");
    check(![MSBDTVRecord(@"a", CGRectMake(0.101, 0.2, 0.46, 0.5), 2560, NO, NO, YES) isEqual:a], "a window that moved gives another one");
    // a rebuild while windows of the last one are still on their way
    NSDictionary *was = MSBDTVRecord(@"w", f, 1920, NO, NO, YES);
    NSArray *m = MSBDTVRecordsMerge(@[ was, b ], @[ c, b, a ]);
    check([names(m) isEqualToString:@"w c b a"], "those on their way stand behind the ones that are there, each once, in their order");
    check(actives(m) == 1 && MSBDTVRecordOf(m, @"a")[@"active"], "one active window: the one there now");
    check(actives(MSBDTVRecordsMerge(@[ was ], @[ b ])) == 1, "no active window there now: the earlier one stays it");
    check(MSBDTVRecordsMerge(nil, nil).count == 0 && [names(MSBDTVRecordsMerge(@[ a, b ], nil)) isEqualToString:@"a b"], "nothing there and nothing on its way; nothing there now");
    // what a respring reads
    NSArray *stored = [NSPropertyListSerialization propertyListWithData:[NSPropertyListSerialization dataWithPropertyList:@[ b, c, a ] format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil] options:0 format:nil error:nil];
    check([MSBDTVRecordsRead(stored) isEqual:@[ b, c, a ]], "the list comes back from the preferences as it was");
    check(MSBDTVRecordsRead(@"a").count == 0 && MSBDTVRecordsRead(nil).count == 0 && MSBDTVRecordsRead(@{ @"bundle": @"a" }).count == 0, "something else stored there: no windows");
    NSArray *odd = @[ @"x", @{}, @{ @"bundle": @"" }, @{ @"bundle": @7 }, @{ @"bundle": @"a", @"frame": @"{{1,1},{1,1}}", @"dock": @"yes" }, @{ @"bundle": @"b", @"frame": @[ @1, @2, @3 ] }, @{ @"bundle": @"c", @"frame": @[ @(NAN), @0, @1, @1 ], @"active": @YES }, @{ @"bundle": @"a", @"active": @YES } ];
    NSArray *r = MSBDTVRecordsRead(odd);
    check([names(r) isEqualToString:@"b c a"] && CGRectIsNull(MSBDTVRecordFrame(r[0])) && CGRectIsNull(MSBDTVRecordFrame(r[1])), "entries that are none are left out, a frame that is none is no frame, an app counts once (the one in front)");
    check(actives(r) == 1 && r[2][@"active"], "one active window at most");
    NSMutableArray *many = [NSMutableArray array]; for (int i = 0; i < 40; i++) [many addObject:MSBDTVRecord([NSString stringWithFormat:@"app%d", i], f, 2560, NO, NO, NO)];
    r = MSBDTVRecordsRead(many);
    check(r.count == kMSBDTVRecordsMax && [r.lastObject[@"bundle"] isEqual:@"app39"], "never more than twelve apps are opened: the ones in front");
    // the display connected again
    check(MSBDTVRecordReturns(YES, YES, NO, NO, NO, 600), "a window that went to the iPad goes back to the display");
    check(MSBDTVRecordReturns(YES, NO, YES, NO, NO, 600) && MSBDTVRecordReturns(YES, NO, NO, YES, NO, 600) && MSBDTVRecordReturns(YES, NO, NO, NO, YES, 600), "so does one in front there, one that waits for the unlock, one that went to the background with the display");
    check(!MSBDTVRecordReturns(YES, NO, NO, NO, NO, 600), "a window closed on the iPad meanwhile stays closed");
    check(!MSBDTVRecordReturns(NO, YES, YES, NO, NO, 600) && !MSBDTVRecordReturns(NO, NO, NO, NO, NO, 1), "an app that was quit is not started again");
    check(MSBDTVRecordReturns(YES, NO, NO, NO, NO, 2), "a display that let go for a moment gets all of them");
    // a size chosen and taken back
    CGRect at2560 = CGRectMake(0.5, 0.0208, 0.5, 0.4583), at1920 = CGRectMake(0.3333, 0.0278, 0.6667, 0.6111), moved = CGRectMake(0.1, 0.1, 0.6667, 0.6111);
    NSMutableDictionary *p = MSBDTVPlaces(nil, @"a", at2560, 2560);
    check(p.count == 1 && CGRectIsNull(MSBDTVRecordFrame(p[@1920])), "the first change of size: no place known there");
    p[@1920] = MSBDTVRecord(@"a", at1920, 1920, NO, NO, NO);
    NSDictionary *back = MSBDTVPlaces(p, @"a", at1920, 1920);
    check(CGRectEqualToRect(MSBDTVRecordFrame(back[@2560]), at2560), "a window that stood still gets its old place back");
    check(CGRectIsNull(MSBDTVRecordFrame(MSBDTVPlaces(p, @"a", moved, 1920)[@2560])), "one that was moved meanwhile does not");
    NSDictionary *again = MSBDTVPlaces(p, @"a", moved, 2560);
    check(again.count == 1 && CGRectEqualToRect(MSBDTVRecordFrame(again[@2560]), moved), "moved at the first size: its new place is the one that counts");
    check(p.count == 2, "the known places are not changed by a question");
    printf("%s\n", gFails ? "test-ext15records: FAILED" : "test-ext15records: all pass");
    return gFails ? 1 : 0;
} }
