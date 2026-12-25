// test-openanswer.m -- an open request that becomes a window (Open Apps as Windows) is answered once the opened app runs. The real functions of
// statusbar/MSBDStageManager.x (cut out by test-openanswer.sh into oa-real.inc) against iPadOS's side as read on 15.6.1 and 18.5: with our "no error"
// FBSystemService hands the requester the app's first process (FBProcessManager processesForBundleIdentifier:), and none is a NO for the requester.
#import <Foundation/Foundation.h>
#import <objc/message.h>
#include "SBLaunchRule.h"

static int gFails;
static void Check(BOOL ok, NSString *what) { if (!ok) gFails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); }
static void DMLog(NSString *s) { (void)s; }
static double Now(void) { return NSProcessInfo.processInfo.systemUptime; }
static void Spin(double s) { [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:s]]; }

static NSMutableSet<NSString *> *gRunning; static BOOL gNoLookup, gNilForNone;   // (gNilForNone: no process is nil there, not an empty list)
@interface FBProcessManager : NSObject
@end
@implementation FBProcessManager
+ (instancetype)sharedInstance { static FBProcessManager *m; static dispatch_once_t o; dispatch_once(&o, ^{ m = [self new]; }); return m; }
- (BOOL)respondsToSelector:(SEL)s { return gNoLookup && s == @selector(processesForBundleIdentifier:) ? NO : [super respondsToSelector:s]; }
- (NSArray *)processesForBundleIdentifier:(NSString *)b { return [gRunning containsObject:b] ? @[b] : gNilForNone ? nil : @[]; }
@end

static BOOL gEnding;   // (the app was quit a moment ago: its process is still there, and ends)
static BOOL MSBDMemoryLaunchWaits(NSString *b) { (void)b; return gEnding; }
#include "oa-real.inc"
#if !OA_NEW
static BOOL DMAnswerOpenOnceRunning(id block, NSString *bundleID) { (void)bundleID; return DMCallCompletion(block); }   // (the code before: answered at once)
#endif

// One request: iPadOS's block, which looks the app's process up as it is answered. The app starts `after` seconds later (< 0: never).
static int gAnswers; static BOOL gYes; static double gAt;
static BOOL Open(NSString *app, double after) {
    gAnswers = 0; gYes = NO; double t0 = Now();
    void (^answer)(NSError *) = ^(NSError *e) { gAnswers++; gAt = Now() - t0; gYes = !e && [[FBProcessManager.sharedInstance processesForBundleIdentifier:app] firstObject] != nil; };
    BOOL taken = DMAnswerOpenOnceRunning(answer, app);
    if (after >= 0) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(after * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [gRunning addObject:app]; });
    return taken;
}

int main(void) {
    @autoreleasepool {
        gRunning = [NSMutableSet setWithObject:@"runs"];
        BOOL t = Open(@"runs", -1);
        Check(t && gAnswers == 1 && gYes, @"an app that runs: answered at once, YES");
        t = Open(@"cold", 0.35);
        Check(t, @"an app not started yet: the request is taken");
        Spin(0.8);
        Check(gAnswers == 1 && gYes, @"  ... answered once, YES: the requester is told the app opened");
        Check(gAt >= 0.3 && gAt < 0.7, [NSString stringWithFormat:@"  ... as soon as it runs (%.2f s; it started after 0.35 s)", gAt]);
        gEnding = YES; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ gEnding = NO; });
        t = Open(@"runs", -1); BOOL dying = gAnswers > 0; Spin(0.8);
        Check(t && !dying && gAnswers == 1 && gYes && gAt >= 0.3 && gAt < 0.7, [NSString stringWithFormat:@"an app whose quit still ends: not answered for the process that goes, once after it (%.2f s)", gAt]);
        t = Open(@"held", -1);
        Spin(2.0);
        BOOL early = gAnswers > 0;
        Spin(1.8);
        Check(t && !early && gAnswers == 1 && !gYes && gAt < 3.7, [NSString stringWithFormat:@"an app that does not start (Fit's question up): answered once all the same, after about 3 s (%.1f s)", gAt]);
        gNilForNone = YES;
        t = Open(@"nilcold", 0.35);
        BOOL atOnce = gAnswers > 0; Spin(0.8);
        Check(t && !atOnce && gAnswers == 1 && gYes && gAt >= 0.3 && gAt < 0.7, [NSString stringWithFormat:@"nil for an app not started yet: that is \"not running yet\" -- answered once it runs, YES (%.2f s)", gAt]);
        t = Open(@"nilheld", -1); Spin(2.0); early = gAnswers > 0; Spin(1.8);
        Check(t && !early && gAnswers == 1 && gAt < 3.7, [NSString stringWithFormat:@"  ... and one that never starts: answered all the same, after about 3 s (%.1f s)", gAt]);
        gNilForNone = NO;
        __block int odd = 0;
        t = DMAnswerOpenOnceRunning(^(id a, id b) { odd++; }, @"cold2"); Spin(0.2);
        Check(!t && !odd, @"a block of an unknown shape: not taken, never called (SpringBoard's own open goes on)");
        Check(DMAnswerOpenOnceRunning(nil, @"cold2") && !DMAnswerOpenOnceRunning(@"no block", @"cold2"), @"no block: taken; something else than a block: not");
        gNoLookup = YES;
        t = Open(@"cold3", -1);
        Check(t && gAnswers == 1, @"an iPadOS whose processes cannot be asked: answered at once, as before");
        printf("%d failed\n", gFails);
    }
    return gFails;
}
