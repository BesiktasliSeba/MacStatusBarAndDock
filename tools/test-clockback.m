// test-clockback.m -- Mac test of the bar's clock given back after two bars were on one screen (statusbar/MSBDBarLook.x, "one clock while two status
// bars crossfade"): the functions as built, cut out by test-clockback.sh into clockback-gen.h, run with stand-ins for UIKit. A Slide Over window has
// a bar of its own, so the big bar's time, date and Search icon are hidden while it stands there. A layout of the big bar meanwhile counts no time
// (dm_layoutLogoBody: tw is 0 for a label that does not show) and moves the icons over its place. When the small window has gone the clock comes
// back, and the bar must be laid out again: until then the time was past the screen's edge or the battery over the Search icon (17.5.1).
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
static int fails = 0;
static void Expect(BOOL ok, NSString *what) { if (!ok) fails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); }

// ---- UIKit stand-ins (Core Animation's names given our own classes: the Mac's are loaded too) ----
#define CALayer CBLayer
#define CADisplayLink CBDisplayLink
@interface CALayer : NSObject @property (nonatomic) float opacity; - (CALayer *)presentationLayer; @end
@implementation CALayer - (CALayer *)presentationLayer { return nil; } @end
@interface UIScreen : NSObject + (UIScreen *)mainScreen; @end
@implementation UIScreen + (UIScreen *)mainScreen { static UIScreen *s; return s ?: (s = [UIScreen new]); } @end
@class UIWindow;
@interface UIView : NSObject
@property (nonatomic, weak) UIView *superview;
@property (nonatomic, strong) CALayer *layer;
@property (nonatomic) BOOL hidden;
@property (nonatomic) CGFloat alpha;
@property (nonatomic) CGRect bounds;
@property (nonatomic, strong) UIWindow *window;
@property (nonatomic) BOOL needsLayout;
- (void)setNeedsLayout;
@end
@interface UIWindow : UIView @property (nonatomic, strong) UIScreen *screen; @end
@implementation UIView
- (instancetype)init { if ((self = [super init])) { _layer = [CALayer new]; self.alpha = 1.0; } return self; }
- (void)setAlpha:(CGFloat)a { _alpha = a; _layer.opacity = (float)a; }
- (void)setNeedsLayout { _needsLayout = YES; }
@end
@implementation UIWindow @end
@interface CADisplayLink : NSObject
@property (nonatomic, strong) id target; @property (nonatomic) SEL sel; @property (nonatomic) BOOL ended;
+ (CADisplayLink *)displayLinkWithTarget:(id)t selector:(SEL)s;
- (void)addToRunLoop:(NSRunLoop *)r forMode:(NSRunLoopMode)m;
- (void)invalidate;
@end
static CADisplayLink *gLink = nil;
@implementation CADisplayLink
+ (CADisplayLink *)displayLinkWithTarget:(id)t selector:(SEL)s { CADisplayLink *l = [CADisplayLink new]; l.target = t; l.sel = s; gLink = l; return l; }
- (void)addToRunLoop:(NSRunLoop *)r forMode:(NSRunLoopMode)m {}
- (void)invalidate { _ended = YES; if (gLink == self) gLink = nil; }
@end
static CFTimeInterval gNow = 100.0;
static CFTimeInterval CACurrentMediaTime(void) { return gNow; }

// ---- what the cut functions use ----
static const void *kDateProxyKey = &kDateProxyKey, *kSpotIconKey = &kSpotIconKey, *kSpotButtonKey = &kSpotButtonKey, *kClockSuppressedKey = &kClockSuppressedKey;
static const void *kTimeKey = &kTimeKey;
static NSHashTable *gCopies = nil;
static void DMLog(NSString *s) {}
static UIView *DMLeadingContainer(UIView *fg) { return fg; }
static UIView *DMFirstStringView(UIView *c) { return objc_getAssociatedObject(c, kTimeKey); }
#define MSBD_MENU_BAR_SHARED static
#include "clockback-gen.h"

// ---- a bar: its layout as dm_layoutLogoBody places the clock (test-clockback.sh checks the line this follows) ----
static const double kBarW = 1024, kTimeW = 40, kDateW = 73, kGap = 15;
static NSMutableDictionary *gPlaces, *gLayouts;   // (by copy: where the date starts, how many layouts)
static NSValue *K(UIView *fg) { return [NSValue valueWithNonretainedObject:fg]; }
static void Layout(UIView *fg) {
    fg.needsLayout = NO;
    double tw = DMLabelShown(DMFirstStringView(fg)) ? kTimeW : 0.0;
    gPlaces[K(fg)] = @(kBarW - (tw + kDateW + (tw > 0 ? kGap : 0)));
    gLayouts[K(fg)] = @([gLayouts[K(fg)] intValue] + 1);
}
static UIView *Bar(UIScreen *sc) {
    UIView *fg = [UIView new]; fg.bounds = CGRectMake(0, 0, kBarW, 24);
    fg.window = [UIWindow new]; fg.window.screen = sc;
    UIView *time = [UIView new]; time.bounds = CGRectMake(0, 0, kTimeW, 18); time.superview = fg;
    objc_setAssociatedObject(fg, kTimeKey, time, OBJC_ASSOCIATION_RETAIN);
    const void *keys[] = { kDateProxyKey, kSpotIconKey, kSpotButtonKey };
    for (int i = 0; i < 3; i++) objc_setAssociatedObject(fg, keys[i], [UIView new], OBJC_ASSOCIATION_RETAIN);
    [gCopies addObject:fg]; Layout(fg);
    return fg;
}
static void Turn(void) {   // one frame: the display link, then the run loop's layout pass
    gNow += 1.0 / 60;
    if (gLink) { id t = gLink.target; [(DMClockBalancer *)t frame:gLink]; }
    for (UIView *fg in gCopies.allObjects) if (fg.needsLayout && fg.window) Layout(fg);
}
static void Tick(void) { DMStartClockBalanceIfNeeded(); Turn(); }   // (the 0.25 s watcher)
static void Run(double s) { for (double e = gNow + s; gNow < e;) { Tick(); for (int i = 0; i < 14; i++) Turn(); } }
static BOOL ClockShown(UIView *fg) { return DMFirstStringView(fg).alpha > 0.5 && ((UIView *)objc_getAssociatedObject(fg, kDateProxyKey)).alpha > 0.5 && ((UIView *)objc_getAssociatedObject(fg, kSpotIconKey)).alpha > 0.5; }
static const double kRight = 1024 - 40 - 73 - 15;   // (the date's place with the time beside it)
static double At(UIView *fg) { return [gPlaces[K(fg)] doubleValue]; }
static void Fresh(void) { DMClockBalanceRestore(); gCopies = [NSHashTable hashTableWithOptions:NSHashTableWeakMemory | NSPointerFunctionsObjectPointerPersonality]; gPlaces = [NSMutableDictionary dictionary]; gLayouts = [NSMutableDictionary dictionary]; }

int main(void) { @autoreleasepool {
    UIScreen *iPad = [UIScreen mainScreen];
    for (int how = 0; how < 3; how++) {   // the small window goes: 0 at once (the watcher sees it), 1 while the link runs (it fades out), 2 with no layout meanwhile
        Fresh();
        UIView *small = Bar(iPad), *big = Bar(iPad);
        big.alpha = 0.9;   // (dimmed behind it: the small window's bar draws the clock)
        Run(2.0);
        NSString *n = how == 0 ? @"put away at once" : how == 1 ? @"faded out" : @"no layout meanwhile";
        Expect(!ClockShown(big) && ClockShown(small), [NSString stringWithFormat:@"%@: while the small window stands its bar draws the clock, the big one none", n]);
        if (how != 2) { [big setNeedsLayout]; Turn(); Expect(At(big) > kRight + 1, [NSString stringWithFormat:@"%@: a new minute meanwhile lays the big bar out without the time (its place is %.0f)", n, At(big)]); }
        if (how != 2) { [big setNeedsLayout]; Turn(); }   // (the front app changes before the small window has gone)
        big.alpha = 1.0;
        if (how == 1) for (double a = 0.9; a > 0; a -= 0.1) { small.alpha = a; Tick(); }
        small.window = nil; [gCopies removeObject:small];
        Run(0.5);
        Expect(ClockShown(big), [NSString stringWithFormat:@"%@: the big bar's clock is back", n]);
        Expect(fabs(At(big) - kRight) < 0.5, [NSString stringWithFormat:@"%@: and the bar is laid out with the time: the date at %.0f (right %.0f)", n, At(big), kRight]);
        int before = [gLayouts[K(big)] intValue]; Run(5.0);
        Expect([gLayouts[K(big)] intValue] == before, [NSString stringWithFormat:@"%@: at rest the bar is not laid out again (%d more in 5 s)", n, [gLayouts[K(big)] intValue] - before]);
    }
    {   // two bars that stay (Split View): balanced once, no layout asked again and again
        Fresh();
        UIView *a = Bar(iPad), *b = Bar(iPad); (void)b;
        Run(1.0); int n0 = [gLayouts[K(a)] intValue] + [gLayouts[K(b)] intValue]; Run(10.0);
        int n1 = [gLayouts[K(a)] intValue] + [gLayouts[K(b)] intValue];
        Expect(n1 == n0, [NSString stringWithFormat:@"two bars that stay: no layout of theirs asked at rest (%d in 10 s)", n1 - n0]);
        Expect(ClockShown(a) != ClockShown(b), @"two bars that stay: one draws the clock");
    }
    {   // the clock goes from one bar to the other (an app opens over another): the one that gets it back is laid out with it
        Fresh();
        UIView *a = Bar(iPad), *b = Bar(iPad); b.alpha = 0.3; Run(0.1);
        [b setNeedsLayout]; Turn(); b.alpha = 1.0; a.alpha = 0.5; Run(0.1);
        Expect(ClockShown(b) && fabs(At(b) - kRight) < 0.5, [NSString stringWithFormat:@"the clock goes to the other bar: that one is laid out with the time (the date at %.0f)", At(b)]);
    }
    {   // the iPad and a TV: one bar each, both keep their clock, no layout asked
        Fresh();
        UIView *a = Bar(iPad), *t = Bar([UIScreen new]); int n0 = [gLayouts[K(a)] intValue] + [gLayouts[K(t)] intValue]; Run(2.0);
        Expect(ClockShown(a) && ClockShown(t) && [gLayouts[K(a)] intValue] + [gLayouts[K(t)] intValue] == n0, @"one bar on each display: both keep their clock, nothing laid out");
    }
    printf(fails ? "%d check(s) failed\n" : "all checks pass\n", fails);
    return fails > 97 ? 97 : fails;
} }
