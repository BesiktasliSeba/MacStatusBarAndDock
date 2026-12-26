// test-tvdragjump.m: the pointer on an external display after a drag (statusbar/Ext15Desktop.m, the way without pointeruid). The shield's real hoverWork: and press:phase:,
// cut out of the source by tools/test-tvdragjump.sh, get the events of a drag; the unseen pointer's place is that of iPadOS. At the end the arrow must be where the hand took it.
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/message.h>
typedef NS_ENUM(NSInteger, UIGestureRecognizerState) { UIGestureRecognizerStatePossible, UIGestureRecognizerStateBegan, UIGestureRecognizerStateChanged, UIGestureRecognizerStateEnded, UIGestureRecognizerStateCancelled, UIGestureRecognizerStateFailed };
static NSString *NSStringFromCGPoint(CGPoint p) { return [NSString stringWithFormat:@"{%.1f, %.1f}", p.x, p.y]; }
@interface UIScreen : NSObject @property (readonly) id coordinateSpace; @property (readonly) CGRect bounds; + (instancetype)mainScreen; @end
@implementation UIScreen + (instancetype)mainScreen { static UIScreen *s; return s ?: (s = [self new]); } - (id)coordinateSpace { return self; } - (CGRect)bounds { return CGRectMake(0, 0, 1194, 834); } @end
@interface XSpot : NSObject @property CGPoint at; @property UIGestureRecognizerState state; - (CGPoint)locationInView:(id)v; @end   // (a hover or a touch)
@implementation XSpot - (CGPoint)locationInView:(id)v { return _at; } @end
#define UIHoverGestureRecognizer XSpot
#define UITouch XSpot
@interface XRoot : NSObject @property (readonly) CGRect bounds; @end
@implementation XRoot - (CGRect)bounds { return CGRectMake(0, 0, 3840, 2160); } @end
@interface XWin : NSObject @property (readonly) id screen; @end
@implementation XWin - (id)screen { return nil; } @end
static XRoot *gTVRoot; static XWin *gTVWindow; static id gTVCursor;
static void XScrollDrop(void) {}   // (test-tvscrollpress)
static BOOL gStayCarried, gOnTV = YES, gCarryAway, gPressCancelled; static CGPoint gTVCursorPos; static int gHoverTrace; static CFTimeInterval gEnteredAt, gShieldHeardAt;
static int gVisitEvents, gVisitWarps, gVisitBridged, gVisitNotSent, gVisitHard, gPSWarps, gPSWarpDrops, gClicks; static CGPoint gBox, gBoxFrom;
static double gClock = 1000;
#define CACurrentMediaTime() gClock
#define XLINE(...) do { (void)(__VA_ARGS__); } while (0)
static CGFloat XPointerGain(void) { return 2; }
static CGFloat XTVScale(void) { return 2; }
static BOOL XMenuOpenOn(id s) { return NO; }
static void XCarryRead(void) {}
static NSString *XWindowHeldApp(void) { return nil; }
static void MSBExt15MoveToIPad(NSString *b) {}
static CGPoint XInterfaceToGlobal(CGPoint p) { return p; }
static CGPoint gPad;   // iPadOS's own pointer, unseen
static BOOL gWarpSent;
static void XWarpGlobal(CGPoint p) { gPad = p; gWarpSent = YES; }
static void XCursorPointerMoved(CGPoint p) { gTVCursorPos = CGPointMake(MAX(0, MIN(3840, p.x)), MAX(0, MIN(2160, p.y))); }
static void XCursorShaken(CGPoint p) {}
static void XLeaveTV(double f) { gOnTV = NO; }
static void XDragBegin(BOOL scroll) { gBoxFrom = gBox; }
static void XDragMove(CGPoint by, BOOL end) { gBox = CGPointMake(gBoxFrom.x + by.x * 2, gBoxFrom.y + by.y * 2); }
static BOOL XPressAtOnce(void) { return NO; }
static void XCursorClick(void) { gClicks++; }
#include "pure.inc"
@interface Shield : NSObject @end
@implementation Shield
- (CGPoint)convertPoint:(CGPoint)p toCoordinateSpace:(id)s { return p; }
#include "methods.inc"
@end
static Shield *gS;
static void hover(CGPoint at, UIGestureRecognizerState st) { XSpot *s = [XSpot new]; s.at = at; s.state = st; [gS hoverWork:s]; }
static void press(CGPoint at, int phase) { XSpot *s = [XSpot new]; s.at = at; [gS press:s phase:phase]; }
static int bad;
// How iPadOS may tell of a drag's end. The last hover before the button goes down is where it goes down.
enum { HoverAfter, HoverBeforeLift, HoverOld, HoverBetween, Kinds };
static const char *kSaid[] = { "the hover starts again after the lift", "one hover event comes before the lift is told", "the hover starts again at its place from before the drag", "hover events come during the drag too" };
static void run(int kind, CGPoint step, int steps, BOOL ends) {
    gOnTV = YES; gShieldHaveLast = NO; gWarpAt = 0; gWarpSent = NO; gPress = (XPress){NO, NO, NO}; gClock += 10; gPad = CGPointMake(500, 400); gTVCursorPos = CGPointMake(1000, 700); gBox = CGPointZero; gEnteredAt = gClock - 5;
    CGPoint want = gTVCursorPos;
    void (^move)(CGPoint) = ^(CGPoint d) { gPad.x += d.x; gPad.y += d.y; gClock += 1 / 63.0; };
    hover(gPad, UIGestureRecognizerStateBegan);
    for (int i = 0; i < 5; i++) { move(CGPointMake(2, 1)); hover(gPad, UIGestureRecognizerStateChanged); want.x += 4; want.y += 2; }
    CGPoint down = gPad; press(gPad, 0); if (ends) hover(CGPointMake(0, 834), UIGestureRecognizerStateEnded);
    for (int i = 0; i < steps; i++) { move(step); want.x += step.x * 2; want.y += step.y * 2; if (kind == HoverBetween) hover(gPad, UIGestureRecognizerStateChanged); press(gPad, 1); }
    double off = hypot(gTVCursorPos.x - want.x, gTVCursorPos.y - want.y), box = hypot(gBox.x - steps * step.x * 2, gBox.y - steps * step.y * 2);
    if (kind == HoverBeforeLift) hover(gPad, UIGestureRecognizerStateChanged);
    press(gPad, 2);
    if (kind == HoverOld) hover(down, UIGestureRecognizerStateBegan); else hover(gPad, ends ? UIGestureRecognizerStateBegan : UIGestureRecognizerStateChanged);
    hover(gPad, UIGestureRecognizerStateChanged);
    double after = hypot(gTVCursorPos.x - want.x, gTVCursorPos.y - want.y);
    for (int i = 0; i < 5; i++) { move(CGPointMake(-3, 2)); hover(gPad, UIGestureRecognizerStateChanged); want.x -= 6; want.y += 4; }
    double end = hypot(gTVCursorPos.x - want.x, gTVCursorPos.y - want.y);
    BOOL ok = off < 0.5 && box < 0.5 && after < 0.5 && end < 0.5 && !gPress.down && gOnTV;
    bad += !ok;
    printf("%s  %s%s, drag of %.0f: arrow off by %.0f while held, %.0f after the lift, %.0f after more motion; window off by %.0f\n", ok ? "PASS" : "FAIL", kSaid[kind], ends ? " (it ended at the press)" : "",
           hypot(step.x, step.y) * steps, off, after, end, box);
}
int main(void) { @autoreleasepool {
    gS = [Shield new]; gTVRoot = [XRoot new]; gTVWindow = [XWin new]; gTVCursor = @1;
    for (int k = 0; k < Kinds; k++) for (int e = 0; e < 2; e++) { if (k == HoverBetween && e) continue; run(k, CGPointMake(8, 3), 20, e); }
    // a press without motion is a click, and its place stays
    gOnTV = YES; gShieldHaveLast = NO; gPad = CGPointMake(500, 400); gTVCursorPos = CGPointMake(1000, 700); gClicks = 0; gClock += 10;
    hover(gPad, UIGestureRecognizerStateBegan); press(gPad, 0); press(gPad, 2); hover(gPad, UIGestureRecognizerStateBegan); gPad.x += 5; hover(gPad, UIGestureRecognizerStateChanged);
    BOOL ok = gClicks == 1 && fabs(gTVCursorPos.x - 1010) < 0.5; bad += !ok; printf("%s  a click stays a click, and the motion after it counts once\n", ok ? "PASS" : "FAIL");
    // a drag that crosses the iPad's middle warp: the pointer is put back near the edge, and the drag goes on
    gOnTV = YES; gShieldHaveLast = NO; gWarpAt = 0; gWarpSent = NO; gPad = CGPointMake(900, 400); gTVCursorPos = CGPointMake(1000, 700); gClock += 10; double wantX = 1000; int warps = 0;
    hover(gPad, UIGestureRecognizerStateBegan); press(gPad, 0);
    for (int i = 0; i < 60; i++) { gPad.x += 8; wantX += 16; gClock += 1 / 63.0; press(gPad, 1); if (gWarpSent) { warps++; gWarpSent = NO; } }
    hover(gPad, UIGestureRecognizerStateChanged); press(gPad, 2); hover(gPad, UIGestureRecognizerStateBegan); hover(gPad, UIGestureRecognizerStateChanged);
    ok = warps > 0 && fabs(gTVCursorPos.x - wantX) < 0.5; bad += !ok; printf("%s  a long drag with %d recentre(s): arrow off by %.0f after the lift\n", ok ? "PASS" : "FAIL", warps, fabs(gTVCursorPos.x - wantX));
    return bad;
} }
