// test-ext15banner.m -- the pause of a banner under the cursor of the iPadOS 15 display's desktop (691), for test-ext15banner.sh: the real functions of
// statusbar/Ext15Desktop.m on stand-ins.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#include <objc/message.h>
#define XL(...) (void)[NSString stringWithFormat:__VA_ARGS__]
@interface UIView : NSObject @property (nonatomic, weak) UIView *superview; @property (nonatomic, strong) NSMutableArray *subviews; @property (nonatomic) CGRect bounds, frame; @property (nonatomic) CGPoint center; @property (nonatomic) CGAffineTransform transform; @property (nonatomic) BOOL userInteractionEnabled; @property (nonatomic, strong) id backgroundColor; @end
static UIView *gHit;   // (what lies under the cursor)
@implementation UIView
- (instancetype)init { if ((self = [super init])) _subviews = [NSMutableArray array]; return self; }
- (instancetype)initWithFrame:(CGRect)f { return [self init]; }
- (void)removeFromSuperview { [self.superview.subviews removeObjectIdenticalTo:self]; self.superview = nil; }
- (void)addSubview:(UIView *)v { [v removeFromSuperview]; [self.subviews addObject:v]; v.superview = self; }
- (UIView *)hitTest:(CGPoint)p withEvent:(id)e { return gHit; }
- (CGPoint)convertPoint:(CGPoint)p toView:(UIView *)v { return p; }
@end
@interface MSBExt15PassThroughView : UIView @end @implementation MSBExt15PassThroughView @end
@interface UIColor : NSObject @property (class, readonly) id clearColor; @end @implementation UIColor + (id)clearColor { return nil; } @end
// iPadOS's own banner destination: _startDismissTimer does nothing while a timer is set, fired or not.
@interface Timer : NSObject @end @implementation Timer - (void)invalidate {} @end
@interface Destination : NSObject @property (nonatomic, strong) Timer *dismissTimer; @property (nonatomic) int started; - (void)_startDismissTimer; @end
@implementation Destination - (void)_startDismissTimer { if (!self.dismissTimer) { self.dismissTimer = [Timer new]; self.started++; } } @end
static id XCall(id o, NSString *s) { return ((id (*)(id, SEL))objc_msgSend)(o, NSSelectorFromString(s)); }
static UIView *gTVRoot, *gBannerHolder, *gBannerHomeParent, *gBannerView, *gClose; static __weak id gBannerDestination; static BOOL gBannerHoverPaused, gBannerDismissHeld;
static CGFloat XTVScale(void) { return 2; } static UIView *XBannerContentView(void) { return gBannerView; } static void MSBExt15BannerHover(UIView *v) { gClose = v; }
static BOOL XBannerOnTV(void) { return gBannerHolder.superview && gBannerHolder.subviews.count; }
static void XBannerLeft(NSString *why);
#include "cut.inc"
static int bad; static void ok(NSString *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w.UTF8String); if (!y) bad = 1; }
static void fired(void) { if (gBannerHoverPaused) gBannerDismissHeld = YES; }   // (as the hook on its dismissal: held while the pause is on)
int main(void) { @autoreleasepool {
    gTVRoot = [UIView new]; UIView *home = [UIView new], *shown = [UIView new]; gBannerView = [UIView new]; [home addSubview:gBannerView]; [gBannerView addSubview:shown];
    Destination *d = [Destination new]; gBannerDestination = d; [d _startDismissTimer];
    XBannerViewTo(YES, @"a banner comes"); ok(@"the banner is on the display", XBannerOnTV());
    gHit = shown; XBannerHover(CGPointZero); fired(); ok(@"its time runs out under the cursor: it stays, with its Close button", gBannerDismissHeld && gClose == shown && d.started == 1);
    gHit = nil; XBannerHover(CGPointZero); ok(@"the cursor leaves it: its time runs again", d.started == 2 && !gBannerHoverPaused && !gBannerDismissHeld && !gClose);
    gHit = shown; XBannerHover(CGPointZero); fired(); XBannerViewTo(NO, @"the display was unplugged");
    ok(@"unplugged with the cursor on it: back on the iPad, and its time runs again (691)", gBannerView.superview == home && d.started == 3 && !gClose);
    ok(@"  ... nothing of the pause is left for the next banner", !gBannerHoverPaused && !gBannerDismissHeld);
    XBannerViewTo(YES, @"a banner comes"); gHit = shown; XBannerHover(CGPointZero); XBannerLeft(@"the pointer leaves the display"); ok(@"the pointer goes home before its time ran out: its own timer goes on, no second one", d.started == 3 && !gBannerHoverPaused && !gClose);
    XBannerLeft(@"again"); ok(@"  ... said twice: nothing more", d.started == 3);
    return bad; } }
