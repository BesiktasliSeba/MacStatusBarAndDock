// test-screencompat.m: the window size for the three apps that lay out by the screen's size (appbridge/AppBridge.x, from MABCompatRefreshFromWindow
// to MABInstallScreenCompat, cut out by tools/test-screencompat.sh), played with stand-ins for the window, its scene, the screen and the timer on a
// virtual clock. It counts what wakes such an app while nobody touches it, and how late a new window size is known.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <stdio.h>
#include <stdint.h>

static int gWakes = 0, gInBounds = 0, gReadInBounds = 0;
static double gNow = 0;
static long gMajor = 16;
static NSMutableArray *gLater;
static CGRect gScene;   // (the scene's size as iPadOS has it)

@interface TSpace : NSObject
@property (readonly) CGRect bounds;
@end
@implementation TSpace
- (CGRect)bounds { if (gInBounds) gReadInBounds++; return gScene; }
@end
@interface UIWindowScene : NSObject
@property (readonly) TSpace *coordinateSpace;
@end
@implementation UIWindowScene
- (TSpace *)coordinateSpace { return [TSpace new]; }
@end
#define UIWindowLevelNormal 0.0
@interface UIView : NSObject
@property (nonatomic) CGRect frame, bounds;
@end
@implementation UIView
@end
@interface UIWindow : UIView
@property (nonatomic) BOOL hidden;
@property (nonatomic) double windowLevel;
@property (nonatomic, strong) UIWindowScene *windowScene;
@end
@implementation UIWindow
- (void)setFrame:(CGRect)f { [super setFrame:f]; }
- (void)setBounds:(CGRect)b { [super setBounds:b]; }
@end
static UIWindow *gWindow;
@interface UIApplication : NSObject
@property (readonly) NSArray *windows;
+ (UIApplication *)sharedApplication;
@end
@implementation UIApplication
+ (UIApplication *)sharedApplication { static UIApplication *a; if (!a) a = [self new]; return a; }
- (NSArray *)windows { return gWindow ? @[gWindow] : @[]; }
@end
@interface UIScreen : NSObject
@property (readonly) CGRect bounds;
@end
@implementation UIScreen
- (CGRect)bounds { return CGRectMake(0, 0, 1194, 834); }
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
@interface TInfo : NSObject
@property (readonly) NSOperatingSystemVersion operatingSystemVersion;
+ (TInfo *)processInfo;
@end
@implementation TInfo
+ (TInfo *)processInfo { return [TInfo new]; }
- (NSOperatingSystemVersion)operatingSystemVersion { return (NSOperatingSystemVersion){ gMajor, 0, 0 }; }
@end

static CGRect (*gOrigScreenBounds)(id, SEL);
static UIScreen *gMainScreen;
static volatile CGFloat gCompatW = 0, gCompatH = 0;
static uintptr_t gAppTextStart = 1;
static BOOL gFromApp = YES;
static void MABComputeAppImageRanges(void) { }
static BOOL MABIsAppCode(void *caller) { return gFromApp; }
#define NSTimer TTimer
#define NSRunLoop TLoop
#define NSProcessInfo TInfo
#undef dispatch_async
#define dispatch_async(q, ...) [gLater addObject:[(__VA_ARGS__) copy]]
#include COMPAT_INC

static void turn(void) { NSArray *l = [gLater copy]; [gLater removeAllObjects]; for (void (^b)(void) in l) b(); }
static void run(double to) {
    while (gNow < to - 1e-9) {
        gNow += 0.25; turn();
        if (gTimer && gTimer.next <= gNow + 1e-9) { gTimer.next += gTimer.every; gWakes++; gTimer.block(gTimer); }
    }
}
static CGSize ask(void) { gInBounds++; CGRect r = [gMainScreen bounds]; gInBounds--; return r.size; }
static BOOL is(double w, double h) { CGSize s = ask(); return s.width == w && s.height == h; }
static void post(NSString *name) { [[NSNotificationCenter defaultCenter] postNotificationName:name object:nil]; }
static int bad = 0;
static void row(int ok, const char *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what); if (!ok) bad = 1; }

int main(int argc, char **argv) {
    @autoreleasepool {
        gMajor = argc > 1 ? atol(argv[1]) : 16;
        int slow = argc > 2 ? atoi(argv[2]) : 1;   // (1: the net is 5 s there)
        gLater = [NSMutableArray array];
        gScene = CGRectMake(0, 0, 1194, 834);
        gWindow = [UIWindow new]; gWindow.windowScene = [UIWindowScene new]; gWindow.frame = gScene;
        gMainScreen = [UIScreen new];
        MABInstallScreenCompat();
        char s[200];
        run(60);
        snprintf(s, sizeof s, "iPadOS %ld: the app in front for a minute, nobody touches it: %d wakes (at most %d)", gMajor, gWakes, slow ? 12 : 120);
        row(gWakes <= (slow ? 12 : 120), s);
        row(is(1194, 834), "in Full Screen the app reads the real screen");
        gScene = CGRectMake(0, 0, 500, 700); gWindow.frame = gScene;
        row(is(500, 700), "the window gets smaller: its size is there with the setter, before the app lays out");
        gScene = CGRectMake(0, 0, 600, 700); turn();
        row(is(600, 700), "  ... and a scene that finishes its change just after it, on the next turn");
        gScene = CGRectMake(0, 0, 700, 650); gWindow.bounds = gScene; row(is(700, 650), "the other setter tells it as well");
        gFromApp = NO; row(is(1194, 834), "UIKit's own question gets the real screen"); gFromApp = YES;
        UIWindow *other = [UIWindow new]; other.windowLevel = 2000; other.windowScene = gWindow.windowScene;
        gScene = CGRectMake(0, 0, 400, 400); turn(); other.frame = gScene; row(gLater.count == 0, "a window of another level (keyboard, alert) brings no look");
        run(60 + (slow ? 5.5 : 1)); row(is(400, 400), "a size no setter told: the net finds it");
        post(@"back"); gWakes = 0; run(130); row(gWakes == 0, "in the background: no wake");
        gScene = CGRectMake(0, 0, 1194, 834); post(@"active"); row(is(1194, 834), "active again: read at once");
        row(gReadInBounds == 0, "the scene is never read inside the screen's bounds call");
        return bad;
    }
}
