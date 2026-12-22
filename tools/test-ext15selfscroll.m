// test-ext15selfscroll.m: scrolling a view that is no scroll view on an external display of iPadOS 15 (appbridge/AppBridge.x, cut out by the script into one-ss.inc).
// UIKit's classes are small stand-ins that keep its rules: a recognizer's targets lie in _targets, each with _target and _action. The page is one as Gecko's:
// it asks the recognizer it is called with for its state, the way since it was last asked, the place, and the time of the event.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>
static NSString *said;
#define MABLog(...) (said = (__VA_ARGS__))
#define NSStringFromCGPoint(p) [NSString stringWithFormat:@"%.0f,%.0f", (p).x, (p).y]
typedef long UIGestureRecognizerState; enum { UIGestureRecognizerStateBegan = 1, UIGestureRecognizerStateChanged = 2, UIGestureRecognizerStateEnded = 3 };
typedef struct { CGFloat top, left, bottom, right; } UIEdgeInsets;
@class UIWindow, UIGestureRecognizer;
@interface Scene : NSObject @property (nonatomic, strong) id coordinateSpace; @end
@implementation Scene @end
@interface UIView : NSObject
@property (nonatomic, weak) UIView *superview; @property (nonatomic, strong) NSArray<UIGestureRecognizer *> *gestureRecognizers; @property (nonatomic, weak) UIWindow *window;
@property (nonatomic) CGRect bounds; @property (nonatomic) BOOL hidden; @property (nonatomic) CGFloat alpha, k; @property (nonatomic) CGPoint origin;   // (k: how much larger the window draws it)
- (CGPoint)convertPoint:(CGPoint)p fromView:(UIView *)v; - (CGPoint)convertPoint:(CGPoint)p toView:(UIView *)v;
@end
@implementation UIView
- (instancetype)init { if ((self = [super init])) { _alpha = 1; _k = 1; } return self; }
- (CGPoint)convertPoint:(CGPoint)p fromView:(UIView *)v { return CGPointMake((p.x - self.origin.x) / self.k, (p.y - self.origin.y) / self.k); }
- (CGPoint)convertPoint:(CGPoint)p toView:(UIView *)v { return CGPointMake(p.x * self.k + self.origin.x, p.y * self.k + self.origin.y); }
@end
@interface UIWindow : UIView @property (nonatomic, strong) Scene *windowScene; @end
@implementation UIWindow
- (instancetype)init { if ((self = [super init])) _windowScene = [Scene new]; return self; }
- (CGPoint)convertPoint:(CGPoint)p fromCoordinateSpace:(id)c { return p; }
@end
@interface UIScrollView : UIView @property (nonatomic) BOOL scrollEnabled, pagingEnabled; @property (nonatomic) UIEdgeInsets adjustedContentInset; @property (nonatomic) CGSize contentSize; @property (nonatomic) CGPoint contentOffset; @end
@implementation UIScrollView
- (instancetype)init { if ((self = [super init])) _scrollEnabled = YES; return self; }
- (void)setContentOffset:(CGPoint)o animated:(BOOL)a { self.contentOffset = o; }
- (void)flashScrollIndicators {}
@end
@interface UIGestureRecognizerTarget : NSObject { @public __weak id _target; SEL _action; } @end
@implementation UIGestureRecognizerTarget @end
@interface UIGestureRecognizer : NSObject { NSMutableArray *_targets; }
@property (nonatomic) BOOL enabled; @property (nonatomic, weak) UIView *view; @property (nonatomic) UIGestureRecognizerState state;
@end
@implementation UIGestureRecognizer
- (instancetype)initWithTarget:(id)t action:(SEL)a { if ((self = [super init])) { _enabled = YES; _targets = [NSMutableArray array]; if (t) { UIGestureRecognizerTarget *x = [UIGestureRecognizerTarget new]; x->_target = t; x->_action = a; [_targets addObject:x]; } } return self; }
@end
@interface UIPanGestureRecognizer : UIGestureRecognizer @property (nonatomic) long allowedScrollTypesMask; @end
@implementation UIPanGestureRecognizer
- (CGPoint)translationInView:(UIView *)v { return CGPointZero; }
- (void)setTranslation:(CGPoint)p inView:(UIView *)v {}
- (CGPoint)velocityInView:(UIView *)v { return CGPointZero; }
- (CGPoint)locationInView:(UIView *)v { return CGPointZero; }
- (NSUInteger)numberOfTouches { return 1; }
@end
@interface EngineScroll : UIPanGestureRecognizer - (NSTimeInterval)scrollTimestamp; @end
@implementation EngineScroll - (NSTimeInterval)scrollTimestamp { return 0; } @end
@interface Page : UIView @property (nonatomic, strong) NSMutableArray<NSString *> *told; @property (nonatomic) CGPoint sum, at; @property (nonatomic) BOOL late, bad; @property (nonatomic, strong) id asked; @end
@implementation Page
- (instancetype)init { if ((self = [super init])) _told = [NSMutableArray array]; return self; }
- (void)handleScroll:(EngineScroll *)g {
    if (self.bad) @throw [NSException exceptionWithName:@"Bad" reason:nil userInfo:nil];
    CGPoint d = [g translationInView:self]; self.asked = g;
    if (g.state == UIGestureRecognizerStateBegan) { CGPoint l = [g locationInView:self]; self.at = CGPointMake(l.x - d.x, l.y - d.y); }
    if ([NSProcessInfo processInfo].systemUptime - g.scrollTimestamp > 1) self.late = YES;
    self.sum = CGPointMake(self.sum.x + d.x, self.sum.y + d.y);
    [self.told addObject:[NSString stringWithFormat:@"%ld %.2f,%.2f", g.state, d.x, d.y]];
    [g setTranslation:CGPointZero inView:self];
}
@end
static UIWindow *win; static UIView *under;
static UIWindow *MABWindowAtScenePoint(CGPoint p, UIView **hit) { *hit = under; return under ? win : nil; }
#include "one-ss.inc"
static int fails;
static void ok(BOOL c, NSString *what) { printf("%s  %s\n", c ? "PASS" : "FAIL", what.UTF8String); if (!c) fails++; }
static uint64_t word(int x, int y, int ax, int ay, int phase, int n) { return (uint64_t)x | (uint64_t)y << 13 | (uint64_t)(ax & 0x3FFF) << 26 | (uint64_t)(ay & 0x3FFF) << 40 | (uint64_t)phase << 54 | (uint64_t)n << 56; }
static BOOL told(Page *p, NSArray *a) { BOOL y = [p.told isEqualToArray:a]; if (!y) printf("      told: %s\n", [p.told componentsJoinedByString:@" | "].UTF8String); [p.told removeAllObjects]; return y; }
int main(void) { @autoreleasepool {
    win = [UIWindow new]; Page *page = [Page new]; page.window = win; page.superview = win;
    EngineScroll *g = [[EngineScroll alloc] initWithTarget:page action:@selector(handleScroll:)]; g.allowedScrollTypesMask = 3; g.view = page;
    UIPanGestureRecognizer *finger = [[UIPanGestureRecognizer alloc] initWithTarget:page action:@selector(handleScroll:)]; finger.view = page;   // (one for fingers only)
    page.gestureRecognizers = @[[[UIGestureRecognizer alloc] initWithTarget:nil action:NULL], finger, g]; under = page;
    // one stroke
    MABTVScroll(word(100, 200, 0, 0, 1, 1)); ok(page.told.count == 0, @"a stroke that has not moved yet says nothing");
    MABTVScroll(word(100, 200, 0, -40, 0, 1)); MABTVScroll(word(100, 200, 8, -120, 0, 1)); MABTVScroll(word(100, 200, 8, -120, 2, 1));
    ok(told(page, @[@"1 0.00,-10.00", @"2 2.00,-20.00", @"3 0.00,0.00"]), @"a view with a recognizer for scrolls gets the stroke: began, changed, ended, each step once");
    ok(CGPointEqualToPoint(page.at, CGPointMake(100, 200)), @"it scrolls what is under the pointer");
    ok(!page.late, @"each step carries the time it comes at");
    ok(page.asked != g && [page.asked isKindOfClass:[EngineScroll class]] && g.state == 0, @"it hears a stand-in of the recognizer's own class; its own one is left alone");
    ok([said containsString:@"the view's own EngineScroll"], @"the log names it");
    // the next stroke, and one that begins before the last one ended
    MABTVScroll(word(10, 20, 4, 4, 0, 2)); MABTVScroll(word(50, 60, 0, 8, 0, 3)); MABTVScroll(word(50, 60, 0, 8, 2, 3)); MABTVScroll(word(50, 60, 0, 8, 2, 3));
    ok(told(page, @[@"1 1.00,1.00", @"3 0.00,0.00", @"1 0.00,2.00", @"3 0.00,0.00"]) && CGPointEqualToPoint(page.at, CGPointMake(50, 60)), @"a new stroke ends the one before it first, and an end is said once");
    // counters that wrap
    MABTVScroll(word(1, 1, 0, 8190, 0, 4)); MABTVScroll(word(1, 1, 0, 8194, 0, 4)); MABTVScroll(word(1, 1, 0, 8194, 2, 4));
    ok(told(page, @[@"1 0.00,2047.50", @"2 0.00,1.00", @"3 0.00,0.00"]), @"the way goes on where the counter wraps");
    // drawn at another size
    page.k = 2; page.origin = CGPointMake(30, 40); MABTVScroll(word(130, 240, 0, 80, 0, 5)); MABTVScroll(word(130, 240, 0, 80, 2, 5));
    ok(told(page, @[@"1 0.00,10.00", @"3 0.00,0.00"]) && CGPointEqualToPoint(page.at, CGPointMake(50, 100)), @"way and place are the view's own where it is drawn larger"); page.k = 1; page.origin = CGPointZero;
    // who does not get it
    g.enabled = NO; MABTVScroll(word(1, 1, 0, 40, 0, 6)); MABTVScroll(word(1, 1, 0, 40, 2, 6)); ok(page.told.count == 0 && [said containsString:@"no scroll view"], @"a recognizer that is off hears nothing"); g.enabled = YES;
    g.allowedScrollTypesMask = 0; MABTVScroll(word(1, 1, 0, 40, 0, 7)); MABTVScroll(word(1, 1, 0, 40, 2, 7)); ok(page.told.count == 0, @"nor one that is for fingers only"); g.allowedScrollTypesMask = 3;
    UIScrollView *sv = [UIScrollView new]; sv.window = win; sv.superview = win; sv.bounds = CGRectMake(0, 0, 100, 100); sv.contentSize = CGSizeMake(100, 1000); sv.gestureRecognizers = @[g]; page.superview = sv;
    MABTVScroll(word(1, 1, 0, -40, 0, 8)); MABTVScroll(word(1, 1, 0, -40, 2, 8)); ok(page.told.count == 0 && sv.contentOffset.y == 10, @"a scroll view around it that can move moves, as before, and only it");
    page.superview = win; MABTVScroll(word(1, 1, 0, 40, 0, 13)); under = sv; MABTVScroll(word(1, 1, 0, -40, 0, 14));
    ok(told(page, @[@"1 0.00,10.00", @"3 0.00,0.00"]) && sv.contentOffset.y == 20, @"a new stroke over a scroll view ends the page's stroke that was still open, as it begins"); MABTVScroll(word(1, 1, 0, -40, 2, 14));
    under = sv; sv.contentSize = CGSizeMake(100, 50); MABTVScroll(word(1, 1, 0, -40, 0, 9)); MABTVScroll(word(1, 1, 0, -40, 2, 9)); ok(page.told.count == 0, @"a scroll view with nothing to scroll is not told by this way"); under = page; page.superview = win;
    // the page goes in the middle, or throws
    MABTVScroll(word(1, 1, 0, 40, 0, 10)); page.window = nil; MABTVScroll(word(1, 1, 0, 80, 0, 10)); MABTVScroll(word(1, 1, 0, 80, 2, 10)); page.window = win;
    ok(told(page, @[@"1 0.00,10.00"]), @"a page that is gone from its window hears no more");
    page.bad = YES; MABTVScroll(word(1, 1, 0, 40, 0, 11)); MABTVScroll(word(1, 1, 0, 80, 2, 11)); page.bad = NO; MABTVScroll(word(1, 1, 0, 40, 0, 12)); MABTVScroll(word(1, 1, 0, 40, 2, 12));
    ok(told(page, @[@"1 0.00,10.00", @"3 0.00,0.00"]), @"one that throws ends that stroke only");
    printf("%s\n", fails ? "SOME FAILED" : "ALL PASSED");
    return fails ? 1 : 0;
} }
