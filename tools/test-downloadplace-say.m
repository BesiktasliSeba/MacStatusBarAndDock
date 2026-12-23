// test-downloadplace-say.m -- Save Downloads To (F64): the "stays in Downloads" messages, SpringBoard's own code (statusbar/MSBDDownloadPlace.m, cut out by
// test-downloadplace.sh into say.inc) on a clock of the test's own, with a screen that closes a dialog without telling anybody, as the real one does.
#import <Foundation/Foundation.h>
@interface UIView : NSObject
@end
@implementation UIView
@end
static double gNow;
static NSMutableArray<NSArray *> *gLater;   // @[ when, block ]
static void Later(int64_t ns, dispatch_block_t b) { [gLater addObject:@[@(gNow + (double)ns / NSEC_PER_SEC), [b copy]]]; }
#define dispatch_time(from, ns) ((int64_t)(ns))
#define dispatch_after(when, queue, ...) Later((when), (__VA_ARGS__))   // (a block may hold commas)
#define dispatch_async(queue, ...) Later(0, (__VA_ARGS__))
static UIView *gOver;                       // (what is open: our dialog or any menu)
static NSString *gBlocked;                  // (the Lock Screen, the App Switcher ...)
static dispatch_block_t gOK;
static NSMutableArray<NSString *> *gShown;
static int gOverCover, gOverMenu;
__attribute__((unused)) static UIView *MSBDCoreOverlayView(void) { return gOver; }
__attribute__((unused)) static NSString *MSBDCoreFinderICleanAfterBlocker(void) { return gBlocked ?: gOver ? @"a menu or panel" : nil; }
static void MSBDFinderLooseSheet(NSString *title, NSString *message, NSString *action, BOOL destructive, void (^then)(NSString *), void (^cancel)(void)) {
    (void)message; (void)action; (void)destructive; (void)cancel;
    if (gBlocked) gOverCover++;
    if (gOver) gOverMenu++;
    gOver = [UIView new];
    [gShown addObject:title];
    gOK = ^{ gOver = nil; if (then) Later((int64_t)(0.2 * NSEC_PER_SEC), ^{ then(nil); }); };
}
#include "say.inc"
static void Run(double seconds) {
    double end = gNow + seconds;
    for (;;) @autoreleasepool {
        NSArray *next = nil;
        for (NSArray *e in gLater) if ([e[0] doubleValue] <= end && (!next || [e[0] doubleValue] < [next[0] doubleValue])) next = e;
        if (!next) break;
        [gLater removeObjectIdenticalTo:next];
        gNow = MAX(gNow, [next[0] doubleValue]);
        ((dispatch_block_t)next[1])();
    }
    gNow = end;
}
static int fails;
static void Check(const char *what, BOOL ok) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what); if (!ok) fails = 1; }
static NSUInteger Shown(NSString *file) { NSUInteger n = 0; for (NSString *t in gShown) if ([t containsString:file]) n++; return n; }
int main(void) {
    @autoreleasepool {
        gLater = [NSMutableArray array]; gShown = [NSMutableArray array];
        DPSay(@"/d/a.zip", @"why"); Run(1);
        Check("a message is shown at once", Shown(@"a.zip") == 1 && gOver);
        Run(3600);
        Check("it stays open until it is answered, and is not shown twice", Shown(@"a.zip") == 1 && gOver);
        gOK(); Run(60);
        Check("after its OK: gone, and nothing runs any more", Shown(@"a.zip") == 1 && !gOver && !gLater.count);
        // an OK at any moment between two looks
        int twice = 0;
        for (int i = 0; i < 120; i++) { [gShown removeAllObjects]; DPSay(@"/d/t.zip", @"why"); Run(5 + i * 0.1); if (gOver) gOK(); Run(30); if (Shown(@"t.zip") != 1 || gOver) twice++; }
        Check("an OK at any moment: never shown a second time", !twice);
        DPSay(@"/d/b.zip", @"why"); Run(4);
        gOver = nil; gBlocked = @"locked or covered"; Run(8 * 3600);
        Check("closed by the lock, without an answer: nothing is shown over the Lock Screen", Shown(@"b.zip") == 1 && !gOverCover);
        gBlocked = nil; Run(12);
        Check("unlocked after 8 hours: the message is there again", Shown(@"b.zip") == 2 && gOver);
        gOK(); Run(60);
        Check("then its OK ends it", !gOver && !gLater.count);
        DPSay(@"/d/c.zip", @"why"); Run(1); gOver = nil; Run(1);
        DPSay(@"/d/d.zip", @"why"); Run(15);
        Check("another failed download after one that was closed: still said", gOver != nil);
        for (int i = 0; i < 4 && gOver; i++) { gOK(); Run(15); }
        Check("both are answered, one after the other", Shown(@"c.zip") >= 1 && Shown(@"d.zip") == 1 && !gOver && !gLater.count);
        gBlocked = @"locked or covered"; DPSay(@"/d/e.zip", @"why"); Run(3600);
        Check("a download that ends while locked: its name is not on the Lock Screen", !Shown(@"e.zip") && !gOverCover);
        gBlocked = nil; Run(12);
        Check("said after the unlock", Shown(@"e.zip") == 1 && gOver);
        gOK(); Run(60);
        UIView *menu = gOver = [UIView new]; DPSay(@"/d/f.zip", @"why"); Run(30);
        Check("a menu that is open is left alone", gOver == menu && !Shown(@"f.zip") && !gOverMenu);
        gOver = nil; Run(12);
        Check("said when it has closed", Shown(@"f.zip") == 1 && gOver);
        gOK(); Run(60);
        Check("at rest nothing is waiting", !gLater.count);
    }
    return fails;
}
