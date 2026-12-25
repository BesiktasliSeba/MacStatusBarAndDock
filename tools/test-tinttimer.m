// test-tinttimer.m: MABStartTintReports itself (cut out of appbridge/AppBridge.x by tools/test-tinttimer.sh), played with stand-ins for the app, the
// timer, the run loop and notify on a virtual clock. It counts what wakes an app in front that nobody touches.
#import <Foundation/Foundation.h>
#include <stdio.h>

static int gState = 2, gWakes = 0, gReports = 0;   // (state 2 = Tint Resize Handles off)
static BOOL gActive = YES;
static double gNow = 0;
static void (^gHeard)(int) = nil;
static NSMutableArray *gLater;

typedef NS_ENUM(NSInteger, UIApplicationState) { UIApplicationStateActive, UIApplicationStateInactive, UIApplicationStateBackground };
@interface UIApplication : NSObject
+ (UIApplication *)sharedApplication;
@property (readonly) UIApplicationState applicationState;
@end
@implementation UIApplication
+ (UIApplication *)sharedApplication { static UIApplication *a; if (!a) a = [self new]; return a; }
- (UIApplicationState)applicationState { return gActive ? UIApplicationStateActive : UIApplicationStateInactive; }
@end
#define UIApplicationDidBecomeActiveNotification @"active"
#define UIApplicationWillResignActiveNotification @"resign"
#define UIApplicationDidEnterBackgroundNotification @"back"

@interface TTimer : NSObject
@property double tolerance, every, next;
@property (copy) void (^block)(id);
- (void)invalidate;
@end
static TTimer *gTimer;
@implementation TTimer
+ (TTimer *)timerWithTimeInterval:(double)s repeats:(BOOL)r block:(void (^)(TTimer *))b {
    TTimer *t = [TTimer new]; t.every = s; t.next = gNow + s; t.block = (void (^)(id))b; gTimer = t; return t;
}
- (void)invalidate { if (gTimer == self) gTimer = nil; }
@end
@interface TLoop : NSObject
+ (TLoop *)mainRunLoop;
- (void)addTimer:(id)t forMode:(id)m;
@end
@implementation TLoop
+ (TLoop *)mainRunLoop { return [TLoop new]; }
- (void)addTimer:(id)t forMode:(id)m { }
@end
@interface TBundle : NSObject
@property (readonly) NSString *bundleIdentifier;
+ (TBundle *)mainBundle;
@end
@implementation TBundle
+ (TBundle *)mainBundle { return [TBundle new]; }
- (NSString *)bundleIdentifier { return @"com.example.app"; }
@end

static void later(double s, void (^b)(void)) { [gLater addObject:@[@(gNow + s), [b copy]]]; }
static uint32_t t_check(const char *n, int *t) { *t = 7; return 0; }
static uint32_t t_get(int t, uint64_t *s) { *s = (uint64_t)gState; return 0; }
static __unused uint32_t t_disp(const char *n, int *t, dispatch_queue_t q, void (^b)(int)) { *t = 8; gHeard = [b copy]; return 0; }
static void MABPublishTint(void) { gReports++; }

#define notify_register_check t_check
#define notify_get_state t_get
#define notify_register_dispatch t_disp
#define NSTimer TTimer
#define NSRunLoop TLoop
#define NSBundle TBundle
#undef dispatch_async
#undef dispatch_after
#undef dispatch_time
#define dispatch_async(q, ...) (__VA_ARGS__)()
#define dispatch_after(w, q, ...) later((double)(w) / 1e9, __VA_ARGS__)
#define dispatch_time(a, d) (d)
#include TINT_INC

static void run(double to) {   // (every wake is counted: a fire of the timer or a delayed look)
    while (gNow < to - 1e-9) {
        gNow += 0.25;
        for (NSArray *l in [gLater copy]) if ([l[0] doubleValue] <= gNow + 1e-9) { [gLater removeObject:l]; gWakes++; ((void (^)(void))l[1])(); }
        if (gTimer && gTimer.next <= gNow + 1e-9) { gTimer.next += gTimer.every; gWakes++; gTimer.block(gTimer); }
    }
}
static void post(NSString *name) { [[NSNotificationCenter defaultCenter] postNotificationName:name object:nil]; }
static void flip(int state) { gState = state; if (gHeard) gHeard(8); }
static int bad = 0;
static void row(int ok, const char *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what); if (!ok) bad = 1; }

int main(void) {
    @autoreleasepool {
        gLater = [NSMutableArray array];
        MABStartTintReports();
        run(60);
        char s[200];
        snprintf(s, sizeof s, "switch off: an app in front for a minute wakes 0 times (woke %d times, %d reports)", gWakes, gReports);
        row(gWakes == 0 && gReports == 0, s);
        gReports = 0; flip(1); row(gReports == 1, "switched on: the report goes out at once");
        gWakes = 0; run(120); row(gWakes == 15, "  ... and every 4 s after it, as before");
        flip(2); gWakes = 0; run(180); row(gWakes == 0, "switched off again: no wake");
        gActive = NO; post(@"resign"); gReports = 0; flip(1); gWakes = 0; run(240);
        row(gWakes == 0 && gReports == 0, "switched on while the app is not active: nothing yet");
        gActive = YES; post(@"active"); row(gReports == 1, "  ... and at its next activation the report");
        gWakes = 0; run(300); row(gWakes == 15, "  ... with the timer");
        post(@"back"); gWakes = 0; run(360); row(gWakes == 0, "in the background: no wake");
        gState = 0; post(@"active"); gWakes = 0; run(420); row(gWakes == 15, "no word from SpringBoard yet: as with the switch on");
        return bad;
    }
}
