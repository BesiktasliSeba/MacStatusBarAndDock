// test-ext15webpointer.m: the pointer over a web page on an external display of iPadOS 15 (appbridge/AppBridge.x, cut out by the script into one-wp.inc).
// UIKit's and WebKit's classes are small stand-ins. The recognizer keeps the rule of WebKit's own WKMouseGestureRecognizer (iPadOS 15): it takes a touch
// only when that very touch entered as a hover before, and it forgets it when the pointer leaves or when it starts over.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
#import <objc/message.h>
#define MABLog(...) ((void)sizeof((__VA_ARGS__)))
#define UITouchTypeIndirectPointer 3
@class UIView, UIWindow;
@interface UIEvent : NSObject @end
@implementation UIEvent @end
@interface UIHoverEvent : UIEvent - (id)_init; @end
@implementation UIHoverEvent - (id)_init { return [super init]; } @end
@interface UITouch : NSObject
@property (nonatomic, strong) UIWindow *window; @property (nonatomic, strong) UIView *view; @property (nonatomic) long phase, type; @property (nonatomic) BOOL pointer; @property (nonatomic) CGPoint at; @property (nonatomic) NSTimeInterval timestamp;
@end
@implementation UITouch
- (void)_setType:(long)t { self.type = t; }
- (void)_setIsPointerTouch:(BOOL)p { self.pointer = p; }
- (void)_setLocationInWindow:(CGPoint)p resetPrevious:(BOOL)r { self.at = p; }
@end
@interface UIGestureRecognizer : NSObject @property (nonatomic) BOOL enabled; @end
@implementation UIGestureRecognizer - (instancetype)init { if ((self = [super init])) _enabled = YES; return self; } @end
@interface WKMouseGestureRecognizer : UIGestureRecognizer
@property (nonatomic, strong) UITouch *cur; @property (nonatomic, strong) UIEvent *hover; @property (nonatomic, strong) NSMutableArray<NSString *> *told;
@end
@implementation WKMouseGestureRecognizer
- (instancetype)init { if ((self = [super init])) _told = [NSMutableArray array]; return self; }
- (UITouch *)mouseTouch { return self.cur; }
- (BOOL)takes:(UITouch *)t { return t && t == self.cur; }   // (WebKit: _shouldReceiveTouch:forEvent:recognizerView:)
- (void)startOver { self.cur = nil; self.hover = nil; }     // (WebKit: reset)
- (void)note:(NSString *)w touch:(UITouch *)t { [self.told addObject:[NSString stringWithFormat:@"%@ %.0f,%.0f phase %ld type %ld%@", w, t.at.x, t.at.y, t.phase, t.type, t.pointer ? @" pointer" : @""]]; }
- (void)_hoverEntered:(NSSet *)ts withEvent:(UIEvent *)e {
    [self note:@"in" touch:ts.anyObject];
    if (self.hover == nil && ts.count == 1 && [e isKindOfClass:NSClassFromString(@"UIHoverEvent")]) { self.hover = e; self.cur = ts.anyObject; }
}
- (void)_hoverMoved:(NSSet *)ts withEvent:(UIEvent *)e { if (e == self.hover && [ts containsObject:self.cur]) [self note:@"move" touch:ts.anyObject]; else [self.told addObject:@"a move it does not know"]; }
- (void)_hoverExited:(NSSet *)ts withEvent:(UIEvent *)e { if (e == self.hover) { [self note:@"out" touch:ts.anyObject]; [self startOver]; } else [self.told addObject:@"an exit it does not know"]; }
@end
@interface UIView : NSObject @property (nonatomic, weak) UIView *superview; @property (nonatomic, strong) NSArray<UIGestureRecognizer *> *gestureRecognizers; @end
@implementation UIView @end
@interface UIWindow : UIView @end
@implementation UIWindow @end
static UITouch *gMABTVTouch; static void MABHoverLeave(void); static void MABHoverAt(UIWindow *w, UIView *hit, CGPoint wp);
#include "one-wp.inc"
static int fails;
static void ok(BOOL c, NSString *what) { printf("%s  %s\n", c ? "PASS" : "FAIL", what.UTF8String); if (!c) fails++; }
static BOOL last(WKMouseGestureRecognizer *g, NSString *s) { return [g.told.lastObject hasPrefix:s]; }
static UITouch *press(UIWindow *w, UIView *v, CGPoint p) { MABHoverAt(w, v, p); gMABTVTouch = gMABHoverTouch ?: [UITouch new]; return gMABTVTouch; }   // (as MABSendTVTouchRaw picks the touch; the script checks its line)
static void release_(void) { gMABTVTouch = nil; if (gMABHoverGone) MABHoverLeave(); }
int main(void) { @autoreleasepool {
    UIWindow *w = [UIWindow new], *w2 = [UIWindow new];
    UIView *page = [UIView new], *inner = [UIView new], *plain = [UIView new], *page2 = [UIView new];
    WKMouseGestureRecognizer *g = [WKMouseGestureRecognizer new], *g2 = [WKMouseGestureRecognizer new];
    page.superview = w; page.gestureRecognizers = @[[UIGestureRecognizer new], g]; inner.superview = page; plain.superview = w; page2.superview = w; page2.gestureRecognizers = @[g2];
    // over the page, then a press
    MABHoverAt(w, inner, CGPointMake(10, 20));
    ok(g.told.count == 1 && [g.told[0] isEqualToString:@"in 10,20 phase 5 type 3 pointer"], @"the pointer comes over a page: its recognizer hears that a pointer's touch entered, where it is");
    MABHoverAt(w, inner, CGPointMake(30, 40));
    ok(last(g, @"move 30,40 phase 6"), @"it moves on: the same touch moves");
    UITouch *a = press(w, inner, CGPointMake(31, 40));
    ok([g takes:a], @"a press on the page is made in the touch that hovers: WebKit takes it for the pointer's");
    NSUInteger n = g.told.count; MABHoverAt(w, inner, CGPointMake(50, 40));
    ok(g.told.count == n, @"nothing of a hover is told while the button is down");
    release_(); UITouch *b = press(w, inner, CGPointMake(31, 40));
    ok(b == a && [g takes:b], @"the next press comes in the same touch");
    // out of the window with the button down
    MABHoverLeave();
    ok([g takes:b] && !last(g, @"out"), @"the pointer leaves the window with the button down: the press goes on");
    release_();
    ok(last(g, @"out -1000,-1000 phase 7") && g.mouseTouch == nil, @"and when the button comes up the page hears that the pointer is gone, beside the page");
    // a press out of nowhere
    UITouch *c = press(w, inner, CGPointMake(5, 5));
    ok([g takes:c], @"a press without a move before it enters first"); release_();
    // WebKit starts over by itself
    [g startOver]; UITouch *d = press(w, inner, CGPointMake(6, 6));
    ok(d != c && [g takes:d], @"the recognizer started over: a new touch enters before the press"); release_();
    // another page, then none
    MABHoverAt(w, page2, CGPointMake(7, 7));
    ok(last(g, @"out") && g.mouseTouch == nil && last(g2, @"in 7,7"), @"from one page to another: the first hears it is gone, the second that it is there");
    UITouch *e = press(w, plain, CGPointMake(8, 8));
    ok(e != nil && last(g2, @"out") && ![g takes:e] && ![g2 takes:e], @"a press on something else is a touch of its own, and the page is left"); release_();
    MABHoverAt(w, plain, CGPointMake(9, 9)); ok(gMABHoverTouch == nil, @"over anything that is no page there is no hover");
    // another window of the app
    MABHoverAt(w, page2, CGPointMake(1, 1)); UITouch *f = gMABHoverTouch; page2.superview = w2; MABHoverAt(w2, page2, CGPointMake(2, 2));
    ok(gMABHoverTouch && gMABHoverTouch != f && gMABHoverTouch.window == w2 && [g2 takes:gMABHoverTouch], @"the page in another window: a new touch, of that window"); MABHoverLeave();
    // a page that wants touches
    g.enabled = NO; NSUInteger k = g.told.count; UITouch *h = press(w, inner, CGPointMake(3, 3));
    ok(g.told.count == k && ![g takes:h], @"a page whose mouse recognizer is off (it asked for touches) is told nothing"); release_(); g.enabled = YES;
    // a recognizer that does not take our touch
    g.hover = [UIHoverEvent new]; UITouch *i = press(w, inner, CGPointMake(4, 4));
    ok(![g takes:i] && gMABHoverTouch == nil && i != nil, @"a recognizer that is busy with another pointer keeps it: the press is a touch of its own"); release_();
    // the display's traits
    ok(!MABTVTraitsStale(NO, 0, 1) && !MABTVTraitsStale(YES, 2, 2) && MABTVTraitsStale(YES, 0, 1) && MABTVTraitsStale(YES, 1, 2) && !MABTVTraitsStale(YES, 1, 0),
       @"scale: an override is made again when it hides the screen's scale or holds another one; none, or the right one, stays");
    printf("%s\n", fails ? "SOME FAILED" : "ALL PASSED");
    return fails ? 1 : 0;
} }
