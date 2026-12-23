// test-ext15desks.m: the rules of the external display's own desktops (common/TVDesks.h, common/TVWindowRecords.h), run by test-ext15desks.sh.
#import <Foundation/Foundation.h>
#import "TVDesks.h"
#import "TVWindowRecords.h"
static int bad;
#define T(c, what) do { if (c) printf("PASS  %s\n", what); else { printf("FAIL  %s\n", what); bad++; } } while (0)
int main(void) { @autoreleasepool {
    MSBDTVDesks one = MSBDTVDesksMake(1, 0), four = MSBDTVDesksMake(4, 2);
    T(MSBDTVDesksMake(0, 3).count == 1 && MSBDTVDesksMake(-2, -2).now == 0 && MSBDTVDesksMake(99, 99).count == kMSBDTVDesksMax && MSBDTVDesksMake(99, 99).now == kMSBDTVDesksMax - 1, "one to eight desktops, one of them shown");
    T(MSBDTVDeskBeside(four, -1) == 1 && MSBDTVDeskBeside(four, 1) == 3 && MSBDTVDeskBeside(four, 0) == -1 && MSBDTVDeskBeside(one, 1) == -1 && MSBDTVDeskBeside(one, -1) == -1 && MSBDTVDeskBeside(MSBDTVDesksMake(4, 3), 1) == -1, "beside: none past the outer ones");
    T(!MSBDTVDeskCanGo(four, 0) && MSBDTVDeskCanGo(four, 3) && !MSBDTVDeskCanGo(four, 4) && MSBDTVDesksWithout(four, 0).count == 4 && MSBDTVDesksWithout(one, 0).count == 1, "Desktop 1 stays");
    // four desktops, a window on each: after one is removed no window is lost, each is on the desktop to the left or on its own, moved up
    BOOL ok = YES;
    for (int gone = 1; gone < 4; gone++) for (int now = 0; now < 4; now++) {
        MSBDTVDesks d = MSBDTVDesksWithout(MSBDTVDesksMake(4, now), gone);
        if (d.count != 3 || d.now != (now >= gone ? now - 1 : now)) ok = NO;
        for (int w = 0; w < 4; w++) { int to = MSBDTVDeskAfter(w, gone); if (to < 0 || to >= d.count || to != (w < gone ? w : w - 1)) ok = NO; if (w == now && to != d.now) ok = NO; }
    }
    T(ok, "removed: its windows on the left one, the shown windows stay shown");
    T(MSBDTVDeskPull(0.4, YES, YES) == 0.4 && MSBDTVDeskPull(-0.4, YES, YES) == -0.4 && MSBDTVDeskPull(1, NO, YES) == 1, "a swipe: one to one where there is a desktop");
    T(MSBDTVDeskPull(0.4, YES, NO) < 0.2 && MSBDTVDeskPull(0.4, YES, NO) > 0.05 && MSBDTVDeskPull(-9, NO, YES) > -0.25 && MSBDTVDeskPull(9, YES, YES) < 1.25 && MSBDTVDeskPull(NAN, YES, YES) == 0, "... less and less where there is none, and past it");
    ok = YES; for (double x = -3; x < 3; x += 0.01) if (MSBDTVDeskPull(x + 0.01, NO, YES) < MSBDTVDeskPull(x, NO, YES)) ok = NO;
    T(ok, "... never backwards");
    // a window moved by its box's transform: an app's fills its box, one of ours is a part of a holder as large as the display
    CGSize R = CGSizeMake(3840, 2160); double k = 2.4; CGRect goal = CGRectMake(700, 500, 480, 300), in = CGRectMake(120, 60, 640, 400); CGPoint mid = CGPointMake(R.width / 2, R.height / 2);
    MSBDTVOnto app = MSBDTVBoxOnto(CGRectMake(0, 0, 960, 600), CGSizeMake(960, 600), CGPointMake(2000, 1000), goal);
    T(app.s == 0.5 && app.tx == 940 - 2000 && app.ty == 650 - 1000, "an app's window: its box is the window");
    CGSize holder = CGSizeMake(R.width / k, R.height / k); MSBDTVOnto o = MSBDTVBoxOnto(in, holder, mid, goal);
    double left = mid.x + o.tx + o.s * (in.origin.x - holder.width / 2), top = mid.y + o.ty + o.s * (in.origin.y - holder.height / 2);
    T(fabs(o.s - 0.75) < 1e-9 && fabs(left - goal.origin.x) < 1e-6 && fabs(top - goal.origin.y) < 1e-6 && fabs(o.s * in.size.width - goal.size.width) < 1e-6 && fabs(o.s * in.size.height - goal.size.height) < 1e-6, "one of ours: the window itself lands on its tile, not its holder");
    CGRect home = MSBDTVBoxHome(in, holder, mid, k); MSBDTVOnto rest = MSBDTVBoxOnto(in, holder, mid, home);
    T(fabs(home.origin.x - 288) < 1e-6 && fabs(home.origin.y - 144) < 1e-6 && fabs(home.size.width - 1536) < 1e-6 && fabs(rest.s - k) < 1e-9 && fabs(rest.tx) < 1e-6 && fabs(rest.ty) < 1e-6, "... and goes back to where it stood");
    // stored
    NSDictionary *s = MSBDTVDesksStored(nil, @"A", four), *t = MSBDTVDesksStored(s, @"B", MSBDTVDesksMake(2, 1));
    MSBDTVDesks a = MSBDTVDesksRead(t, @"A"), b = MSBDTVDesksRead(t, @"B"), c = MSBDTVDesksRead(t, @"C");
    T(a.count == 4 && a.now == 2 && b.count == 2 && b.now == 1 && c.count == 1 && c.now == 0, "each display has its own");
    T(MSBDTVDesksStored(s, @"A", one) == nil && [MSBDTVDesksStored(t, @"A", one) count] == 1 && MSBDTVDesksStored(nil, @"A", one) == nil, "one desktop leaves nothing stored");
    T(MSBDTVDesksRead(@[ @1 ], @"A").count == 1 && MSBDTVDesksRead(@{ @"A": @5 }, @"A").count == 1 && MSBDTVDesksRead(@{ @"A": @{ @"count": @"x", @"now": @7 } }, @"A").now == 0 && MSBDTVDesksRead(@{ @"A": @{ @"count": @-3 } }, @"A").count == 1
        && MSBDTVDesksRead(@{ @"A": @{ @"count": @3, @"now": @9 } }, @"A").now == 2, "a stored entry that is none");
    NSDictionary *many = nil; for (int i = 0; i < 40; i++) many = MSBDTVDesksStored(many, [NSString stringWithFormat:@"D%02d", i], four);
    T(many.count == kMSBDTVDesksDisplays && MSBDTVDesksRead(many, @"D39").count == 4, "not without end");
    // a window's desktop in the records
    NSDictionary *r = MSBDTVRecord(@"x.y", CGRectMake(0.1, 0.1, 0.4, 0.4), 2560, NO, NO, NO);
    T(MSBDTVRecordOnDesk(r, 0) == r && MSBDTVRecordDesk(r) == 0 && MSBDTVRecordDesk(MSBDTVRecordOnDesk(r, 3)) == 3 && MSBDTVRecordDesk(@{ @"desk": @"2" }) == 0 && MSBDTVRecordDesk(@{ @"desk": @-4 }) == 0, "a window's desktop is written, the first one is not");
    NSArray *read = MSBDTVRecordsRead(@[ MSBDTVRecordOnDesk(r, 2), MSBDTVRecord(@"x.z", CGRectNull, 0, YES, NO, YES) ]);
    T(read.count == 2 && MSBDTVRecordDesk(read[0]) == 2 && MSBDTVRecordDesk(read[1]) == 0 && [read[0] isEqual:MSBDTVRecordOnDesk(r, 2)], "... and comes back after a respring");
    T(MSBDTVDeskIn(5, 2) == 1 && MSBDTVDeskIn(-1, 2) == 0 && MSBDTVDeskIn(1, 2) == 1, "... on a desktop that is there");
    } return bad ? 1 : 0; }
