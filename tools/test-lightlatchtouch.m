// test-lightlatchtouch.m -- a touch on the big traffic lights, played the way SpringBoard gets it (453). test-lightlatchtouch.sh cuts the press's
// question, the latched pill's own press and the look at SpringBoard's touches out of statusbar/MSBDWindowChrome.x into lightlatchtouch-gen.h;
// this file gives them stand-ins for UIKit. SpringBoard gets every touch twice: in the system gestures' window, which lies over everything, and in
// the window it is really for (Stage Manager's switcher, a banner); a touch for an app only the first way. Before 453 the first copy counted as a
// touch elsewhere: the lights went small and the second tap made them big again (iPadOS 16.7.7).
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <QuartzCore/QuartzCore.h>
#include "../common/LightMagnify.h"
#include "../common/LightLatch.h"
static int fails = 0;
static void Expect(BOOL ok, NSString *what) { if (!ok) fails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); }

// ---- UIKit's parts these methods read: every view knows the way from its own coordinates to its screen's (toScreen) -----------------------------------
@interface UIScreen : NSObject - (id)coordinateSpace; @end
@implementation UIScreen - (id)coordinateSpace { return self; } @end
@class UIWindow;
@interface UIView : NSObject
@property (nonatomic, strong) UIWindow *window;
@property (nonatomic) CGAffineTransform toScreen;
@property (nonatomic) CGRect bounds;
@property (nonatomic) BOOL userInteractionEnabled, hidden;
@property (nonatomic) CGFloat alpha;
@property (nonatomic, weak) UIView *superview;
@property (nonatomic, strong) NSMutableArray *subs, *presses;   // (what a view keeps alive: the views laid into it and its recognizers)
- (void)addSubview:(UIView *)v; - (void)removeFromSuperview; - (void)addGestureRecognizer:(id)g; - (void)removeGestureRecognizer:(id)g;
- (CGPoint)convertPoint:(CGPoint)p toCoordinateSpace:(id)s;
- (CGPoint)convertPoint:(CGPoint)p fromCoordinateSpace:(id)s;
- (CGRect)convertRect:(CGRect)r toView:(UIView *)v;
@end
@interface UIWindow : UIView @property (nonatomic, strong) UIScreen *screen; @end
@implementation UIView
- (instancetype)init { if ((self = [super init])) { _alpha = 1; _userInteractionEnabled = YES; _toScreen = CGAffineTransformIdentity; } return self; }
- (void)addSubview:(UIView *)v { if (!_subs) _subs = [NSMutableArray array]; [_subs addObject:v]; v.superview = self; }
- (void)removeFromSuperview { [self.superview.subs removeObjectIdenticalTo:self]; self.superview = nil; }
- (void)addGestureRecognizer:(id)g { if (!_presses) _presses = [NSMutableArray array]; [_presses addObject:g]; [g setValue:self forKey:@"view"]; }
- (void)removeGestureRecognizer:(id)g { [_presses removeObjectIdenticalTo:g]; }
- (CGPoint)convertPoint:(CGPoint)p toCoordinateSpace:(id)s { return CGPointApplyAffineTransform(p, self.toScreen); }
- (CGPoint)convertPoint:(CGPoint)p fromCoordinateSpace:(id)s { return CGPointApplyAffineTransform(p, CGAffineTransformInvert(self.toScreen)); }
- (CGRect)convertRect:(CGRect)r toView:(UIView *)v { return CGRectApplyAffineTransform(r, CGAffineTransformConcat(self.toScreen, CGAffineTransformInvert(v.toScreen))); }
@end
@implementation UIWindow - (UIWindow *)window { return self; } @end
@interface SBMainSwitcherWindow : UIWindow @end @implementation SBMainSwitcherWindow @end
@interface _UISystemGestureWindow : UIWindow @end @implementation _UISystemGestureWindow @end
@interface SBBannerWindow : UIWindow @end @implementation SBBannerWindow @end
typedef enum { UITouchPhaseBegan, UITouchPhaseMoved, UITouchPhaseStationary, UITouchPhaseEnded } UITouchPhase;
typedef enum { UITouchTypeDirect, UITouchTypeIndirect, UITouchTypePencil, UITouchTypeIndirectPointer } UITouchType;
@interface UITouch : NSObject
@property (nonatomic, strong) UIWindow *window;
@property (nonatomic) UITouchPhase phase;
@property (nonatomic) UITouchType type;
@property (nonatomic) CGPoint at;   // (on its screen)
- (CGPoint)locationInView:(UIView *)v;
@end
@implementation UITouch - (CGPoint)locationInView:(UIView *)v { return [(v ?: self.window) convertPoint:self.at fromCoordinateSpace:nil]; } @end
typedef enum { UIEventTypeTouches, UIEventTypeMotion } UIEventType;
@interface UIEvent : NSObject @property (nonatomic) UIEventType type; @property (nonatomic, strong) NSArray<UITouch *> *allTouches; @end   // (an array: the order is the test's)
@implementation UIEvent @end
typedef enum { UIGestureRecognizerStatePossible, UIGestureRecognizerStateBegan, UIGestureRecognizerStateChanged, UIGestureRecognizerStateEnded, UIGestureRecognizerStateCancelled, UIGestureRecognizerStateFailed } UIGestureRecognizerState;
@interface UIGestureRecognizer : NSObject @property (nonatomic, weak) UIView *view; @property (nonatomic) UIGestureRecognizerState state; @property (nonatomic, strong) UITouch *touch; - (CGPoint)locationInView:(UIView *)v; @end
@implementation UIGestureRecognizer - (CGPoint)locationInView:(UIView *)v { return [self.touch locationInView:v]; } @end
@interface UILongPressGestureRecognizer : UIGestureRecognizer @end @implementation UILongPressGestureRecognizer @end
@interface UIHoverGestureRecognizer : UIGestureRecognizer @end @implementation UIHoverGestureRecognizer @end

// ---- the rest of the tweak at that moment --------------------------------------------------------------------------------------------------------------
static BOOL gLightMagnify = YES, gGALightsInert = NO, gLightLatchLive = NO, gLightPtrLive = NO;
static NSMutableArray<NSString *> *gLog;
static void DMLog(NSString *s) { [gLog addObject:s]; }
static BOOL DMDesktopPointerTouch(UITouch *t, UIEvent *e) { (void)e; return t.type == UITouchTypeIndirectPointer; }
static void MSBDLightPtrMarkStandIn(void) {}
#define MSBDLightPtrMark(...) MSBDLightPtrMarkStandIn()
#define kDMLightPickQuiet (-2)
@interface DMLightMagnifier : NSObject { @public MSBDLightLatch _ll; }
@property (nonatomic, strong) UIView *container, *space, *outer;
@property (nonatomic, strong) NSArray<UIView *> *buttons;
@property (nonatomic, strong) UILongPressGestureRecognizer *press, *latchPress, *latchTap;
@property (nonatomic, strong) UIHoverGestureRecognizer *latchHover;
@property (nonatomic) MSBDLightMag drawn;
@property (nonatomic) NSInteger pick, acted;   // (acted: the big light that acted, -1 none)
@property (nonatomic) BOOL latchPressPointer;
@property (nonatomic, copy) NSString *ended;
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch;
- (BOOL)latchShouldReceive:(UIGestureRecognizer *)g touch:(UITouch *)touch;
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)g;
- (BOOL)latchOnPill:(UITouch *)touch;
- (BOOL)latchSeesOnPill:(UITouch *)touch;
- (void)latchTapped:(UILongPressGestureRecognizer *)g;
- (void)latchTouch:(UITouch *)t;
@end
static __weak DMLightMagnifier *gLightLatchSet;   // (weak, as built)
static void DMLightMagnifyTouchNote(UIEvent *e) { (void)e; }
#define MSBD_EXT15 1
static BOOL DM_EXT15 = NO; static UIView *gTVView;   // (the iPadOS 15 desktop on a display, and what is on it)
static BOOL MSBExt15IsTVView(UIView *v) { return v && v == gTVView; }
#include "lightlatchtouch-tv.h"
@implementation DMLightMagnifier
- (BOOL)latchEnabled { return YES; }
- (NSArray<NSNumber *> *)visibleLights { return @[@0, @1, @2]; }
- (void)applyLayout:(MSBDLightMag)L { (void)L; }
- (void)latchEnd:(NSString *)why now:(BOOL)now pick:(NSInteger)pick { MSBDLightLatchDrop(&_ll); self.ended = why; self.acted = pick; gLightLatchSet = nil; gLightLatchLive = NO; }   // (as built: over, and the picked light acts)
#include "lightlatchtouch-gen.h"
@end
#include "lightlatchtouch-fn.h"

// ---- SpringBoard: its screen and windows, three lights in a window's title bar, latched as the iPad's log had it -----------------------------------------
static UIScreen *gScreen, *gTV; static SBMainSwitcherWindow *gSwitcher; static _UISystemGestureWindow *gGestures; static SBBannerWindow *gBanner;
static DMLightMagnifier *gM; static BOOL gSmallActed, gSmallPress, gBannerOver;
static void Fresh(double turn) {   // the switcher's window turned a quarter against the interface (a menu bar over a full-screen app), or not
    gScreen = [UIScreen new]; gTV = [UIScreen new]; gLog = [NSMutableArray array]; gSmallActed = gSmallPress = gBannerOver = NO;
    CGAffineTransform q = turn ? CGAffineTransformMake(0, 1, -1, 0, 768, 0) : CGAffineTransformIdentity;
    gSwitcher = [SBMainSwitcherWindow new]; gSwitcher.screen = gScreen; gSwitcher.toScreen = q;
    gGestures = [_UISystemGestureWindow new]; gGestures.screen = gScreen;
    gBanner = [SBBannerWindow new]; gBanner.screen = gScreen;
    DMLightMagnifier *m = gM = [DMLightMagnifier new];
    CGAffineTransform c = CGAffineTransformConcat(CGAffineTransformMakeTranslation(134, 76), q);   // (the lights' container in the switcher)
    m.container = [UIView new]; m.container.window = gSwitcher; m.container.toScreen = c; m.container.bounds = CGRectMake(0, 0, 70, 24);
    m.space = [UIView new]; m.space.window = gSwitcher; m.space.toScreen = c; m.outer = [UIView new];
    NSMutableArray *b = [NSMutableArray array];
    for (int i = 0; i < 3; i++) { UIView *v = [UIView new]; v.window = gSwitcher; v.bounds = CGRectMake(0, 0, 20, 24); v.toScreen = CGAffineTransformConcat(CGAffineTransformMakeTranslation(7 + 20 * i, 0), c); [b addObject:v]; }
    m.buttons = b;
    m.drawn = MSBDLightMagLayout(3, 11.5, 5.7, 12.0, 0, 0, -132.5, -74.5, 632.5, 946.5);
    m.press = [UILongPressGestureRecognizer new]; m.press.view = m.container; m.latchPress = [UILongPressGestureRecognizer new]; m.latchPress.view = m.container;
    m.latchTap = [UILongPressGestureRecognizer new]; [gSwitcher addGestureRecognizer:m.latchTap]; m.latchHover = [UIHoverGestureRecognizer new]; [gSwitcher addGestureRecognizer:m.latchHover];
    [gSwitcher addSubview:m.space]; [gSwitcher addSubview:m.outer]; m.acted = -1; m.pick = -1;
    MSBDLightLatchBegin(&m->_ll, MSBDLatchByFinger, 1, CACurrentMediaTime() - 1.6, 1);
    m->_ll.phase = MSBDLatchLatched; m->_ll.lastAt = m->_ll.latchedAt = CACurrentMediaTime() - 1.2;
    gLightLatchSet = m; gLightLatchLive = YES;
}
static CGPoint Light(int k) { MSBDLightMag L = gM.drawn; return CGPointApplyAffineTransform(CGPointMake(L.cx[k], L.cy), gM.container.toScreen); }
static BOOL gTapHas;   // the pill's own press has the finger
// UIKit after our look at the event: a copy in the system gestures' window reaches no recognizer of ours; one in the switcher asks the presses of
// the view under it (Stage Manager's window finds only its own content: the small lights) and those of the window; a light's button has it otherwise.
static void Deliver(id self, SEL _cmd, UIEvent *e) {
    (void)self; (void)_cmd;
    for (UITouch *t in e.allTouches) {
        if (t.window != gSwitcher) continue;
        if (t.phase == UITouchPhaseBegan) {
            DMLightMagnifier *m = gM;
            BOOL small = CGRectContainsPoint(m.container.bounds, [t locationInView:m.container]);
            if (small && [m gestureRecognizer:m.press shouldReceiveTouch:t]) gSmallPress = YES;
            gTapHas = m.latchTap && gLightLatchLive && [m gestureRecognizer:m.latchTap shouldReceiveTouch:t];
            if (gTapHas) { m.latchTap.touch = t; m.latchTap.state = UIGestureRecognizerStateBegan; [m latchTapped:m.latchTap]; }
            else if (small && !gSmallPress) gSmallActed = YES;
        } else if (t.phase == UITouchPhaseEnded && gTapHas) { gM.latchTap.touch = t; gM.latchTap.state = UIGestureRecognizerStateEnded; [gM latchTapped:gM.latchTap]; }
    }
}
static UITouch *Copy(UIWindow *w, CGPoint p, UITouchPhase ph, UITouchType ty) { UITouch *t = [UITouch new]; t.window = w; t.at = p; t.phase = ph; t.type = ty; return t; }
static void Send(NSArray *touches) { UIEvent *e = [UIEvent new]; e.type = UIEventTypeTouches; e.allTouches = touches; DMLightMagnifySendEvent(nil, @selector(init), e); }
typedef enum { Apart, OneEvent, OneEventOther } How;   // the copies: an event each, the gestures' first; one event for both, in either order
static void Tap(CGPoint p, CGPoint lift, UIWindow *real, How how, UITouchType ty) {
    gTapHas = NO;
    for (int up = 0; up < 2; up++) {
        UITouch *a = Copy(gGestures, up ? lift : p, up ? UITouchPhaseEnded : UITouchPhaseBegan, ty), *b = real ? Copy(real, a.at, a.phase, ty) : nil;
        if (!b) Send(@[a]); else if (how == Apart) { Send(@[a]); Send(@[b]); } else Send(how == OneEvent ? @[a, b] : @[b, a]);
    }
}
static BOOL Clean(void) { return !gSmallActed && !gSmallPress; }
int main(void) { @autoreleasepool {
    o_DMLightMagnifySendEvent = Deliver;
    NSString *hows[3] = { @"an event for each copy", @"both copies in one event", @"both in one event, the switcher's first" };
    for (int h = 0; h < 3; h++) for (int k = 0; k < 3; k++) {
        Fresh(0); CGPoint p = Light(k); Tap(p, p, gSwitcher, (How)h, UITouchTypeDirect);
        Expect(gM.acted == k && Clean(), [NSString stringWithFormat:@"P1 the second tap on big light %d acts (%@): %@", k, hows[h], gM.ended]);
    }
    for (int k = 0; k < 3; k++) { Fresh(1); CGPoint p = Light(k); Tap(p, p, gSwitcher, Apart, UITouchTypeDirect);
        Expect(gM.acted == k && Clean(), [NSString stringWithFormat:@"P2 the same with the switcher's window turned a quarter, light %d", k]); }
    Fresh(0); Tap(Light(2), Light(2), gSwitcher, Apart, UITouchTypeIndirectPointer); Expect(gM.acted == 2 && Clean(), @"P3 the pointer's click on a big light acts");
    Fresh(0); Tap(Light(1), CGPointMake(Light(1).x, Light(1).y + 60), gSwitcher, Apart, UITouchTypeDirect);
    Expect(gM.acted == kDMLightPickQuiet && Clean() && !gLightLatchLive, @"P4 pressed on a big light and lifted away from them: nothing acts, back to rest");
    Fresh(0); Tap(CGPointMake(400, 500), CGPointMake(400, 500), nil, Apart, UITouchTypeDirect);
    Expect(gM.acted == kDMLightPickQuiet && !gLightLatchLive && [gM.ended containsString:@"_UISystemGestureWindow"], @"P5 a tap in the app (only the gestures' window has it): back to rest, nothing acts");
    Fresh(0); Tap(CGPointMake(400, 80), CGPointMake(400, 80), gSwitcher, Apart, UITouchTypeDirect); Expect(gM.acted == kDMLightPickQuiet && !gLightLatchLive && Clean(), @"P6 a tap on the title bar away from the lights: back to rest");
    for (int h = 0; h < 3; h++) { Fresh(0); Tap(Light(1), Light(1), gBanner, (How)h, UITouchTypeDirect);
        Expect(gM.acted == kDMLightPickQuiet && !gLightLatchLive && [gM.ended containsString:@"SBBannerWindow"], [NSString stringWithFormat:@"P7 a tap on a banner lying over the big lights is the banner's: back to rest, no light acts (%@)", hows[h]]); }
    Fresh(0); gGestures.screen = gTV; Tap(Light(1), Light(1), nil, Apart, UITouchTypeDirect); Expect(!gLightLatchLive && gM.acted == kDMLightPickQuiet, @"P8 a touch at the same place of another display is a touch elsewhere");
    Fresh(0); Send(@[Copy(nil, Light(1), UITouchPhaseBegan, UITouchTypeDirect)]); Expect(gLightLatchLive && !gM.ended, @"P9 a touch no window is told of yet ends nothing");
    Fresh(0); Send(@[Copy(gGestures, CGPointMake(400, 500), UITouchPhaseMoved, UITouchTypeDirect)]); Expect(gLightLatchLive, @"P10 a finger already down elsewhere that moves ends nothing");
    // the lights' view goes first (their window closed, or their app quit, before the next look): the set goes with it, its window stays
    __weak DMLightMagnifier *gone;
    @autoreleasepool { Fresh(0); gone = gM; gM = nil; }
    Expect(!gone && gSwitcher.subs.count == 0, @"P11 the lights go while they are big: nothing of the big ones stays drawn on the window");
    Expect(gSwitcher.presses.count == 0, @"P12 ... and no press of theirs stays there to take every touch in it");
    @autoreleasepool { gLog = [NSMutableArray array]; Send(@[Copy(gGestures, CGPointMake(400, 500), UITouchPhaseBegan, UITouchTypeDirect)]); }
    Expect(!gLightLatchLive, @"P13 ... and the look at every touch is off again");
    DMLightMagnifier *old; @autoreleasepool { Fresh(0); old = gM; Fresh(0); (void)old; old = nil; }
    Expect(gLightLatchLive && gLightLatchSet == gM, @"P14 a set that goes while another one is big leaves that one as it is");
    // the desktop on a display (iPadOS 15): a click of its cursor is a touch of the plain finger's type that we make ourselves
    for (int i = 0; i < 3; i++) {
        Fresh(0); DMLightMagnifier *m = gM; MSBDLightLatchDrop(&m->_ll); m.outer = nil; [gSwitcher removeGestureRecognizer:m.latchTap]; m.latchTap = nil; gLightLatchLive = NO; gLightLatchSet = nil;
        DM_EXT15 = YES; gTVView = i < 2 ? m.container : nil; gLightMagnify = i != 1;
        CGPoint p = [m.container convertPoint:CGPointMake(17, 12) toCoordinateSpace:nil];
        UITouch *t = Copy(gSwitcher, p, UITouchPhaseBegan, UITouchTypeDirect);
        BOOL hold = [m gestureRecognizer:m.latchPress shouldReceiveTouch:t]; Tap(p, p, gSwitcher, Apart, UITouchTypeDirect);
        if (i < 2) Expect(gSmallActed && !gSmallPress && !hold, i ? @"P15 the same with Magnify off: no hold there either" : @"P15 a click of the display's cursor on a light there is the light's own, at once: they do not get big first");
        else Expect(gSmallPress && !gSmallActed, @"P16 a finger on the iPad's own lights with that desktop up: as ever");
        DM_EXT15 = NO; gLightMagnify = YES;
    }
    // two hands (693): the pointer holds a light (its pill is out, not latched) and a finger comes down on the lights, or the other way round
    { Fresh(0); DMLightMagnifier *m = gM; CGPoint p = [m.container convertPoint:CGPointMake(17, 12) toCoordinateSpace:nil]; MSBDLightLatchDrop(&m->_ll); MSBDLightLatchBegin(&m->_ll, MSBDLatchByPointer, 1, CACurrentMediaTime(), 1); gLightLatchLive = NO;
      Expect(![m gestureRecognizer:m.press shouldReceiveTouch:Copy(gSwitcher, p, UITouchPhaseBegan, UITouchTypeDirect)], @"P17 a finger on the lights while the pointer holds them big: no second pill");
      Expect(![m gestureRecognizerShouldBegin:m.latchPress] && [m gestureRecognizerShouldBegin:m.press], @"P18 the pointer held over the lights a finger has made big: no second pill either");
      m.outer = nil; Expect([m gestureRecognizer:m.press shouldReceiveTouch:Copy(gSwitcher, p, UITouchPhaseBegan, UITouchTypeDirect)] && [m gestureRecognizerShouldBegin:m.latchPress], @"P18 ... with none out each of them may, as ever");
      Expect([m gestureRecognizer:m.press shouldReceiveTouch:Copy(gSwitcher, p, UITouchPhaseBegan, UITouchTypePencil)], @"P19 the Pencil makes them big as a finger does"); }
    Fresh(0); Tap(Light(2), Light(2), gSwitcher, Apart, UITouchTypePencil); Expect(gM.acted == 2 && Clean(), @"P19 ... and a big light acts for it");
    printf("test-lightlatchtouch: %s\n", fails ? "FAILED" : "all passed");
    return fails ? 1 : 0;
} }
