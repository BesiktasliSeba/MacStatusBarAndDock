// test-dockhover2.m: the pointer goes from one display's Dock to another's while Magnify Icons is on. dm_hover:, dm_startLink, dm_stopLink, dm_tick: and
// DMDockHoverMovesTo are cut out of dock/Dock.x (test-dockhover.sh, HOVER_INC / MOVES_INC) and run on two stand-ins for a Dock; what is drawn is kept per
// Dock (dm_apply), the frame clock is turned by hand.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#include <math.h>
#import "../common/MotionFeel.h"
#import "../common/DockWave.h"
#define DMLog(...) do {} while (0)
typedef enum { UIGestureRecognizerStatePossible, UIGestureRecognizerStateBegan, UIGestureRecognizerStateChanged, UIGestureRecognizerStateEnded, UIGestureRecognizerStateCancelled } UIGestureRecognizerState;
@interface UIView : NSObject
@end
@implementation UIView
@end
@interface UIHoverGestureRecognizer : NSObject
@property (nonatomic) UIGestureRecognizerState state; @property (nonatomic) CGPoint at;
@end
@implementation UIHoverGestureRecognizer
- (CGPoint)locationInView:(id)v { (void)v; return _at; }
@end
typedef struct { float a, b, c; } CAFrameRateRange;
static CAFrameRateRange CAFrameRateRangeMake(float a, float b, float c) { return (CAFrameRateRange){ a, b, c }; }
@interface CADisplayLink : NSObject
@property (nonatomic, strong) id target; @property (nonatomic) SEL selector; @property (nonatomic) BOOL off; @property (nonatomic) CFTimeInterval timestamp, targetTimestamp; @property (nonatomic) CAFrameRateRange preferredFrameRateRange;
@end
static CADisplayLink *gRunning; static int gLinks;   // (the clock that runs, and how many were started and not ended)
@implementation CADisplayLink
+ (CADisplayLink *)displayLinkWithTarget:(id)t selector:(SEL)s { CADisplayLink *l = [self new]; l.target = t; l.selector = s; return l; }
- (void)addToRunLoop:(id)l forMode:(id)m { (void)l; (void)m; gRunning = self; gLinks++; }
- (void)invalidate { if (!_off) { _off = YES; gLinks--; if (gRunning == self) gRunning = nil; } }
@end
static NSString *const RunLoopModes = @"common";
#undef NSRunLoopCommonModes
#define NSRunLoopCommonModes RunLoopModes
static CADisplayLink *gLink; static NSArray *gIcons; static BOOL gHovering, gHoverHeld, gHoverEasedByTouch, gHoverMagOn; static CGFloat gInfluence, gFocusX, gSmoothX, gStatMaxJump; static long gStatFrames;
static CFTimeInterval gLastTimestamp;
static __weak UIView *gLinkPlatter, *gHoverTaken;
@interface SBFloatingDockPlatterView : UIView
@property (nonatomic) CGFloat drawn, drawnAt;
- (void)dm_hover:(UIHoverGestureRecognizer *)gesture;
- (void)dm_apply; - (void)dm_startLink; - (void)dm_stopLink; - (void)dm_tick:(CADisplayLink *)link;
@end
static void DMDockHoverTake(UIView *p) { gHoverMagOn = YES; gHoverTaken = p; }
static BOOL DMDockHoverHold(UIView *p, id g) { (void)p; (void)g; return NO; }
static void DMDockZoomHook(void) {}
static BOOL DMZoomStandHolds(void) { return NO; }
#include TAUS_INC
#include MOVES_INC
@implementation SBFloatingDockPlatterView
- (void)dm_apply { _drawn = gInfluence; _drawnAt = gSmoothX; }
#include HOVER_INC
@end
static int fails;
static void row(const char *what, BOOL ok) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what); if (!ok) fails++; }
static double now = 100.0;
static void turn(int n) { for (int i = 0; i < n && gRunning; i++) { CADisplayLink *l = gRunning; now += 1.0 / 120.0; l.timestamp = now; l.targetTimestamp = now + 1.0 / 120.0; [l.target dm_tick:l]; } }
static void hover(SBFloatingDockPlatterView *p, UIGestureRecognizerState s, CGFloat x) { UIHoverGestureRecognizer *g = [UIHoverGestureRecognizer new]; g.state = s; g.at = CGPointMake(x, 10); [p dm_hover:g]; }
int main(void) { @autoreleasepool {
    SBFloatingDockPlatterView *ipad = [SBFloatingDockPlatterView new], *tv = [SBFloatingDockPlatterView new];
    hover(ipad, UIGestureRecognizerStateBegan, 200); turn(600);
    row("one Dock: magnified under the pointer, the clock at rest", ipad.drawn == 1.0 && ipad.drawnAt == 200.0 && !gRunning && tv.drawn == 0.0);
    hover(ipad, UIGestureRecognizerStateEnded, 200); turn(600);
    row("the pointer leaves it: back at rest", ipad.drawn == 0.0 && !gRunning && gInfluence == 0.0);
    // the pointer goes over while the first Dock still eases out
    hover(ipad, UIGestureRecognizerStateBegan, 200); turn(600); hover(ipad, UIGestureRecognizerStateEnded, 200); turn(4);
    BOOL eases = ipad.drawn > 0.5;
    hover(tv, UIGestureRecognizerStateBegan, 700);
    row("to the other display's Dock while the first still eases out: the first one is at rest", eases && ipad.drawn == 0.0);
    turn(600);
    row("  ... the other one is magnified under the pointer, the first stays at rest", tv.drawn == 1.0 && tv.drawnAt == 700.0 && ipad.drawn == 0.0 && gLinks == 0);
    hover(tv, UIGestureRecognizerStateEnded, 700); turn(600);
    row("  ... and left: both at rest", tv.drawn == 0.0 && ipad.drawn == 0.0 && gLinks == 0);
    // the first one stood magnified (its clock at rest), and its end is told after the other's beginning
    hover(ipad, UIGestureRecognizerStateBegan, 200); turn(600);
    hover(tv, UIGestureRecognizerStateBegan, 650);
    row("from a Dock that stands magnified: it goes back to rest at once", ipad.drawn == 0.0);
    hover(ipad, UIGestureRecognizerStateEnded, 200); turn(600);
    row("  ... its own end, told late, does not end the other one's", tv.drawn == 1.0 && gHovering && ipad.drawn == 0.0 && gLinks == 0);
    hover(tv, UIGestureRecognizerStateChanged, 660); turn(600);
    row("  ... which follows the pointer on", tv.drawn == 1.0 && tv.drawnAt == 660.0 && ipad.drawn == 0.0);
    hover(tv, UIGestureRecognizerStateEnded, 660); turn(600);
    hover(ipad, UIGestureRecognizerStateBegan, 210); turn(600);
    row("back on the first: magnified again", ipad.drawn == 1.0 && ipad.drawnAt == 210.0 && tv.drawn == 0.0 && gLinks == 0);
} return fails ? 1 : 0; }
