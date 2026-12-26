// test-memlive.m: Settings > Optimize Performance stays live (test-memlive.sh). The page's real methods and SpringBoard's real request and timer code, cut
// out, on a clock, timers and notes of this test's own: two processes, of which the page's can be put to sleep, or have a finger on its list.
#import <Foundation/Foundation.h>
#include <notify.h>
#include "MemoryMonitorModel.h"

static double gNow = 1000.0;   // (both clocks: they run on while Settings sleeps)
static BOOL gAsleep = NO, gFinger = NO;
static int gFails = 0;
static void Check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) gFails++; }

// ---- timers ----
@interface TTimer : NSObject
@property (nonatomic) double every, due, tolerance; @property (nonatomic, copy) void (^block)(TTimer *); @property (nonatomic) BOOL valid, common, page;
@end
static NSMutableArray<TTimer *> *gTimers;
static BOOL gInPage = NO;
@implementation TTimer
+ (instancetype)timerWithTimeInterval:(double)s repeats:(BOOL)r block:(void (^)(TTimer *))b { TTimer *t = [TTimer new]; t.every = s; t.block = b; t.valid = YES; t.page = gInPage; return t; }
+ (instancetype)scheduledTimerWithTimeInterval:(double)s repeats:(BOOL)r block:(void (^)(TTimer *))b { TTimer *t = [self timerWithTimeInterval:s repeats:r block:b]; t.due = gNow + s; [gTimers addObject:t]; return t; }
- (void)invalidate { self.valid = NO; [gTimers removeObject:self]; }
@end
@interface TRunLoop : NSObject
@end
@implementation TRunLoop
+ (instancetype)mainRunLoop { static TRunLoop *l; return l ?: (l = [TRunLoop new]); }
- (void)addTimer:(TTimer *)t forMode:(NSString *)m { t.common = [m isEqualToString:NSRunLoopCommonModes]; t.due = gNow + t.every; [gTimers addObject:t]; }
@end

// ---- notes: a name has one state; a post reaches everybody who registered, a sleeping page once, as it wakes ----
@interface TNote : NSObject
@property (nonatomic) NSString *name; @property (nonatomic, copy) notify_handler_t handler; @property (nonatomic) BOOL page, waiting; @property (nonatomic) int token;
@end
@implementation TNote
@end
static NSMutableArray<TNote *> *gNotes; static NSMutableDictionary<NSString *, NSNumber *> *gStates; static int gPosts = 0;
static uint32_t TCheck(const char *n, int *tok) { TNote *t = [TNote new]; t.name = @(n); t.token = (int)gNotes.count; t.page = gInPage; [gNotes addObject:t]; *tok = t.token; return NOTIFY_STATUS_OK; }
static uint32_t TDispatch(const char *n, int *tok, dispatch_queue_t q, notify_handler_t h) { TCheck(n, tok); gNotes[(NSUInteger)*tok].handler = h; return NOTIFY_STATUS_OK; }
static uint32_t TSet(int tok, uint64_t v) { gStates[gNotes[(NSUInteger)tok].name] = @(v); return NOTIFY_STATUS_OK; }
static uint32_t TGet(int tok, uint64_t *v) { *v = gStates[gNotes[(NSUInteger)tok].name].unsignedLongLongValue; return NOTIFY_STATUS_OK; }
static uint32_t TCancel(int tok) { gNotes[(NSUInteger)tok].handler = nil; return NOTIFY_STATUS_OK; }
static void Hear(TNote *t) { BOOL was = gInPage; gInPage = t.page; t.waiting = NO; if (t.handler) t.handler(t.token); gInPage = was; }
static uint32_t TPost(const char *n) {
    if (!strcmp(n, MSBD_MEM_REQ_NOTE)) gPosts++;
    for (TNote *t in [gNotes copy]) if (t.handler && [t.name isEqualToString:@(n)]) { if (t.page && gAsleep) t.waiting = YES; else Hear(t); }
    return NOTIFY_STATUS_OK;
}
#define notify_register_check TCheck
#define notify_register_dispatch TDispatch
#define notify_set_state TSet
#define notify_get_state TGet
#define notify_cancel TCancel
#define notify_post TPost
#define time(x) ((time_t)gNow)
#define CACurrentMediaTime() gNow

// ---- SpringBoard's side: the real DMMemMonLeaseActive and DMMemMonScheduleFollow ----
@interface UIView : NSObject
@property (nonatomic) id window;
@end
@implementation UIView
@end
static BOOL gMemSampling, gMemSampleAgain;   // (a look under way, one more right after it: 695)
static TTimer *gMemSampleTimer = nil; static NSTimeInterval gMemSampleInterval = 0.0; static UIView *gMemPanel = nil; static dispatch_source_t gMemPressureSource = nil;
static BOOL gMemMenuBarOn = NO, gMemWarnOn = NO, gMemAutoQuitOn = NO;
static BOOL MSBDIsInCtor(void) { return NO; }
static BOOL DMMemMonSkipped(void) { return NO; }
static void DMGateTimer(TTimer *t) { (void)t; }
static BOOL DMMemMonLeaseActive(void);
static void DMMemMonScheduleFollow(void);
static NSMutableArray<NSNumber *> *gSamples;   // (when each measurement went to the page)
static void DMMemMonTriggerSample(BOOL force) { if (force || DMMemMonLeaseActive()) { [gSamples addObject:@(gNow)]; TPost(MSBD_MEM_SNAP_NOTE); } DMMemMonScheduleFollow(); }
#include "memlive-sb.inc"

// ---- the page: its real methods ----
#define UIApplicationWillEnterForegroundNotification @"front"
@interface PSListController : NSObject { @public NSArray *_specifiers; }
@property (nonatomic) UIView *view;
- (void)viewWillAppear:(BOOL)a; - (void)viewWillDisappear:(BOOL)a; - (void)reloadSpecifiers;
@end
@implementation PSListController
- (void)viewWillAppear:(BOOL)a { } - (void)viewWillDisappear:(BOOL)a { } - (void)reloadSpecifiers { }
@end
@interface MSBOptimizePerformanceController : PSListController
@property (nonatomic) int changed;
@end
#include "memlive-page.inc"

static MSBOptimizePerformanceController *Open(void) {
    gInPage = YES; MSBOptimizePerformanceController *p = [MSBOptimizePerformanceController new];
    p.view = [UIView new]; [p viewWillAppear:YES]; p.view.window = @1; gInPage = NO; return p;
}
static void Leave(MSBOptimizePerformanceController *p) { gInPage = YES; [p viewWillDisappear:YES]; p.view.window = nil; gInPage = NO; }
static void Run(double s) {
    for (double end = gNow + s; gNow < end - 0.001;) {
        gNow += 0.1;
        for (TTimer *t in [gTimers copy]) {
            if (!t.valid || t.due > gNow + 0.001 || (t.page && (gAsleep || (gFinger && !t.common)))) continue;
            t.due = gNow + t.every; BOOL was = gInPage; gInPage = t.page; t.block(t); gInPage = was;
        }
    }
}
static void Wake(BOOL told) {
    gAsleep = NO;
    for (TNote *t in [gNotes copy]) if (t.waiting) Hear(t);
    if (told) { gInPage = YES; [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationWillEnterForegroundNotification object:nil]; gInPage = NO; }
}
static double Gap(double from) { double last = from, most = 0; for (NSNumber *n in gSamples) if (n.doubleValue > from) { most = MAX(most, n.doubleValue - last); last = n.doubleValue; } return MAX(most, gNow - last); }
static int Count(double from) { int c = 0; for (NSNumber *n in gSamples) c += n.doubleValue > from; return c; }

int main(void) {
    @autoreleasepool {
        gTimers = [NSMutableArray array]; gNotes = [NSMutableArray array]; gStates = [NSMutableDictionary dictionary]; gSamples = [NSMutableArray array];
        int tok; TDispatch(MSBD_MEM_REQ_NOTE, &tok, nil, ^(int t) { DMMemMonScheduleFollow(); if (DMMemMonLeaseActive()) DMMemMonTriggerSample(YES); });   // (as DMMemMonEnsureIPC, checked in the .sh)
        double at = gNow; int changed;
        MSBOptimizePerformanceController *p = Open();
        Check(gSamples.count == 1, @"opened: measured at once");
        gPosts = 0; at = gNow; Run(60.0);
        Check(Gap(at) < 2.5 && Count(at) <= 31, [NSString stringWithFormat:@"a minute in front: every 2 s, not oftener (%d, longest wait %.1f s)", Count(at), Gap(at)]);
        Check(gPosts == 0, [NSString stringWithFormat:@"  ... and no further post is needed (%d)", gPosts]);
        gAsleep = YES; Run(12.0); changed = p.changed; at = gNow;
        Check(Gap(gNow - 5.0) >= 5.0, @"another app in front for 12 s, Settings asleep: nothing is measured any more");
        Wake(YES);
        Check(Count(at - 0.05) >= 1 && p.changed > changed, @"back in Settings: the list changes at once");
        Run(20.0);
        Check(Gap(at) < 2.5, [NSString stringWithFormat:@"  ... and goes on (longest wait %.1f s)", Gap(at)]);
        gAsleep = YES; Run(12.0); at = gNow; Wake(NO); Run(20.0);
        Check(Gap(at) < 4.1, [NSString stringWithFormat:@"asleep, and not told of it: it finds its way back within 4 s (%.1f s)", Gap(at)]);
        at = gNow; gFinger = YES; Run(9.0); gFinger = NO; Run(20.0);
        Check(Gap(at) < 2.5, [NSString stringWithFormat:@"a finger on the list for 9 s: goes on (longest wait %.1f s)", Gap(at)]);
        MSBOptimizePerformanceController *q = Open(); Leave(p); at = gNow; changed = q.changed; Run(20.0);
        Check(Gap(at) < 4.1 && q.changed > changed, [NSString stringWithFormat:@"a second copy of the page opened before the first one goes: goes on (longest wait %.1f s)", Gap(at)]);
        [gMemSampleTimer invalidate]; gMemSampleTimer = nil; gMemSampleInterval = 0; at = gNow; Run(20.0);
        Check(Gap(at) < 6.1, [NSString stringWithFormat:@"SpringBoard's timer gone (a restart): asked for again (%.1f s)", Gap(at)]);
        Leave(q); Run(3.0); at = gNow; gPosts = 0; Run(60.0);
        Check(Count(at) == 0 && gPosts == 0 && !gMemSampleTimer, [NSString stringWithFormat:@"the page left: nothing is measured, no timer (%d)", Count(at)]);
    }
    printf("test-memlive: %d failed\n", gFails);
    return gFails > 98 ? 98 : gFails;
}
