// test-kbpill.m -- Mac test of the Keyboard Button in Status Bar, run by test-kbpill.sh. Pure Foundation + QuartzCore + CoreGraphics (no
// Mac Catalyst UIKit dependency, so it runs identically across macOS versions and under ASan + UBSan). The real functions are cut out of
// statusbar/MSBDWindowCore.x (DMScreenToNative, DMPillFilter, DMPillBarNeighbours, DMPlaceKeyboardPillIn, DMKeyboardHostIsWholeScreen,
// DMMeasureKeyboardHosts, DMPlaceKeyboardPill: kbp.inc), statusbar/MSBDCoreInit.x (tidyKeyboardPill pref read: prefs.inc), and
// statusbar/macstatusbarprefs/MSBRootListController.m (Status Bar page filter: controller.inc). Each check prints FAIL on failure.
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <math.h>
#import <stdio.h>
#import <unistd.h>
#import <signal.h>
#include "../statusbar/KeyboardDock.h"
#include "../common/MenuBarSize.h"
#include "KeyboardPillRule.h"

#define kMSBDKeyboardPillKey @"tidyKeyboardPill"
#define kMSBDKeyboardPillGroupID @"KEYBOARD_PILL_GROUP"

// ---- minimal UIKit stand-ins backed by real QuartzCore CALayers ----
enum { UIViewAnimationOptionBeginFromCurrentState = 1 << 2 };
typedef NSUInteger UIViewAnimationOptions;
typedef enum { UIImageRenderingModeAutomatic = 0, UIImageRenderingModeAlwaysOriginal = 1, UIImageRenderingModeAlwaysTemplate = 2 } UIImageRenderingMode;
typedef enum { UIViewContentModeScaleToFill = 0, UIViewContentModeScaleAspectFit = 1 } UIViewContentMode;

static NSString *NSStringFromCGRect(CGRect r) {
    return [NSString stringWithFormat:@"{{%.1f, %.1f}, {%.1f, %.1f}}", r.origin.x, r.origin.y, r.size.width, r.size.height];
}
static NSString *NSStringFromCGAffineTransform(CGAffineTransform t) {
    return [NSString stringWithFormat:@"[%.3f, %.3f, %.3f, %.3f, %.1f, %.1f]", t.a, t.b, t.c, t.d, t.tx, t.ty];
}

@interface UIScreen : NSObject
@property (nonatomic) CGRect bounds;
@property (nonatomic, readonly) id coordinateSpace;
+ (UIScreen *)mainScreen;
@end
static UIScreen *gMainScreen;
@implementation UIScreen
+ (UIScreen *)mainScreen { return gMainScreen; }
- (id)coordinateSpace { return self; }
@end

@interface UIColor : NSObject
@property (nonatomic) CGFloat r, g, b, a;
+ (UIColor *)whiteColor;
+ (UIColor *)blackColor;
+ (UIColor *)clearColor;
+ (UIColor *)colorWithRed:(CGFloat)r green:(CGFloat)g blue:(CGFloat)b alpha:(CGFloat)a;
- (BOOL)getRed:(CGFloat *)r green:(CGFloat *)g blue:(CGFloat *)b alpha:(CGFloat *)a;
- (UIColor *)colorWithAlphaComponent:(CGFloat)alpha;
@end
@implementation UIColor
+ (UIColor *)colorWithRed:(CGFloat)r green:(CGFloat)g blue:(CGFloat)b alpha:(CGFloat)a {
    UIColor *c = [UIColor new]; c.r = r; c.g = g; c.b = b; c.a = a; return c;
}
+ (UIColor *)whiteColor { return [self colorWithRed:1 green:1 blue:1 alpha:1]; }
+ (UIColor *)blackColor { return [self colorWithRed:0 green:0 blue:0 alpha:1]; }
+ (UIColor *)clearColor { return [self colorWithRed:0 green:0 blue:0 alpha:0]; }
- (UIColor *)colorWithAlphaComponent:(CGFloat)alpha { return [UIColor colorWithRed:_r green:_g blue:_b alpha:alpha]; }
- (BOOL)getRed:(CGFloat *)r green:(CGFloat *)g blue:(CGFloat *)b alpha:(CGFloat *)a {
    if (r) *r = _r;
    if (g) *g = _g;
    if (b) *b = _b;
    if (a) *a = _a;
    return YES;
}
@end

@interface UIImageSymbolConfiguration : NSObject
+ (instancetype)configurationWithPointSize:(CGFloat)pt weight:(NSInteger)w;
@end
@implementation UIImageSymbolConfiguration
+ (instancetype)configurationWithPointSize:(CGFloat)pt weight:(NSInteger)w { (void)pt; (void)w; return [self new]; }
@end
enum { UIImageSymbolWeightMedium = 5, UIImageSymbolWeightSemibold = 6 };

@interface UIImage : NSObject
@property (nonatomic) CGSize size;
+ (UIImage *)systemImageNamed:(NSString *)name;
+ (UIImage *)systemImageNamed:(NSString *)name withConfiguration:(UIImageSymbolConfiguration *)cfg;
- (UIImage *)imageWithRenderingMode:(UIImageRenderingMode)mode;
@end
@implementation UIImage
+ (UIImage *)systemImageNamed:(NSString *)name {
    if (!name.length) return nil;
    UIImage *img = [UIImage new]; img.size = CGSizeMake(16.0, 14.0); return img;
}
+ (UIImage *)systemImageNamed:(NSString *)name withConfiguration:(UIImageSymbolConfiguration *)cfg {
    (void)cfg; return [self systemImageNamed:name];
}
- (UIImage *)imageWithRenderingMode:(UIImageRenderingMode)mode { (void)mode; return self; }
@end

@class UIWindow;
@interface UIView : NSObject
@property (nonatomic) CGRect frame, bounds;
@property (nonatomic) CGPoint center;
@property (nonatomic) CGAffineTransform transform;
@property (nonatomic) BOOL hidden, clipsToBounds, userInteractionEnabled;
@property (nonatomic) CGFloat alpha;
@property (nonatomic, strong) UIColor *tintColor, *backgroundColor;
@property (nonatomic, strong) CALayer *layer;
@property (nonatomic, weak) UIView *superview;
@property (nonatomic, strong) NSMutableArray<UIView *> *mutSubviews;
- (instancetype)initWithFrame:(CGRect)f;
- (UIWindow *)window;
- (NSArray<UIView *> *)subviews;
- (void)addSubview:(UIView *)v;
- (void)removeFromSuperview;
- (void)dm_layoutLogoBody;
- (CGPoint)convertPoint:(CGPoint)p toView:(UIView *)v;
- (CGPoint)convertPoint:(CGPoint)p fromView:(UIView *)v;
- (CGRect)convertRect:(CGRect)r toView:(UIView *)v;
- (CGRect)convertRect:(CGRect)r toCoordinateSpace:(id)space;
+ (void)animateWithDuration:(NSTimeInterval)d delay:(NSTimeInterval)dl options:(UIViewAnimationOptions)o animations:(void (^)(void))a completion:(void (^)(BOOL))c;
@end

@interface UIWindow : UIView
@property (nonatomic, strong) UIScreen *screen;
@property (nonatomic) CGFloat windowLevel;
@end

@implementation UIView
- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super init])) {
        _frame = f;
        _bounds = CGRectMake(0, 0, f.size.width, f.size.height);
        _center = CGPointMake(CGRectGetMidX(f), CGRectGetMidY(f));
        _transform = CGAffineTransformIdentity;
        _alpha = 1.0;
        _userInteractionEnabled = YES;
        _layer = [CALayer layer];
        _mutSubviews = [NSMutableArray array];
    }
    return self;
}
- (void)setFrame:(CGRect)f {
    _frame = f;
    _bounds = CGRectMake(0, 0, f.size.width, f.size.height);
    _center = CGPointMake(CGRectGetMidX(f), CGRectGetMidY(f));
}
- (UIWindow *)window {
    for (UIView *v = self; v; v = v.superview) if ([v isKindOfClass:[UIWindow class]]) return (UIWindow *)v;
    return nil;
}
- (NSArray<UIView *> *)subviews { return [_mutSubviews copy]; }
- (void)addSubview:(UIView *)v {
    if (v.superview) [v.superview.mutSubviews removeObject:v];
    v.superview = self;
    [_mutSubviews addObject:v];
}
- (void)removeFromSuperview {
    [self.superview.mutSubviews removeObject:self];
    self.superview = nil;
}
- (void)dm_layoutLogoBody {}
- (CGPoint) dm_screenOrigin {
    CGPoint p = CGPointZero;
    for (UIView *v = self; v && ![v isKindOfClass:[UIWindow class]]; v = v.superview) {
        p.x += v.frame.origin.x - v.bounds.origin.x;
        p.y += v.frame.origin.y - v.bounds.origin.y;
    }
    return p;
}
- (CGPoint)convertPoint:(CGPoint)p toView:(UIView *)v {
    CGPoint a = [self dm_screenOrigin], b = v ? [v dm_screenOrigin] : CGPointZero;
    return CGPointMake(p.x + a.x - b.x, p.y + a.y - b.y);
}
- (CGPoint)convertPoint:(CGPoint)p fromView:(UIView *)v {
    return v ? [v convertPoint:p toView:self] : p;
}
- (CGRect)convertRect:(CGRect)r toView:(UIView *)v {
    CGPoint o = [self convertPoint:r.origin toView:v];
    return CGRectMake(o.x, o.y, r.size.width, r.size.height);
}
- (CGRect)convertRect:(CGRect)r toCoordinateSpace:(id)space {
    (void)space;
    CGPoint o = [self convertPoint:r.origin toView:nil];
    return CGRectMake(o.x, o.y, r.size.width, r.size.height);
}
+ (void)animateWithDuration:(NSTimeInterval)d delay:(NSTimeInterval)dl options:(UIViewAnimationOptions)o animations:(void (^)(void))a completion:(void (^)(BOOL))c {
    (void)d; (void)dl; (void)o;
    if (a) a();
    if (c) c(YES);
}
@end

@implementation UIWindow
- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) _screen = gMainScreen;
    return self;
}
@end

@interface UIScrollView : UIView @end
@implementation UIScrollView @end
@interface UIImageView : UIView
@property (nonatomic, strong) UIImage *image;
@property (nonatomic) UIViewContentMode contentMode;
@end
@implementation UIImageView @end
@interface UILabel : UIView @end
@implementation UILabel @end
@interface UIControl : UIView @end
@implementation UIControl @end
@interface DMAXButton : UIControl @end
@implementation DMAXButton @end
@interface IthilOrbView : UIControl @end
@implementation IthilOrbView @end
@interface _UIStatusBarForegroundView : UIView @end
@implementation _UIStatusBarForegroundView @end
@interface UIStatusBarWindow : UIWindow @end
@implementation UIStatusBarWindow @end
@interface _UIScenePresentationView : UIView @end
@implementation _UIScenePresentationView @end
@interface _UIKeyboardLayerHostView : UIView @end
@implementation _UIKeyboardLayerHostView @end
@interface SBMedusaHostedKeyboardWindow : UIWindow @end
@implementation SBMedusaHostedKeyboardWindow @end
@interface SBTransientOverlayWindow : UIWindow @end
@implementation SBTransientOverlayWindow @end
@interface AerialKeyboardWindow : UIWindow @end
@implementation AerialKeyboardWindow @end
@interface AXPassthroughWindow : UIWindow @end
@implementation AXPassthroughWindow @end

@interface UIApplication : NSObject
@property (nonatomic) long statusBarOrientation;
+ (UIApplication *)sharedApplication;
@end
static UIApplication *gApp;
@implementation UIApplication
+ (UIApplication *)sharedApplication { return gApp; }
@end

@interface PSSpecifier : NSObject
@property (nonatomic, copy) NSString *identifier;
@property (nonatomic, strong) NSDictionary *props;
- (id)propertyForKey:(NSString *)k;
@end
@implementation PSSpecifier
- (id)propertyForKey:(NSString *)k { return _props[k]; }
@end

// ---- fake libnotify shared state so SpringBoard <-> MacAppBridge state handoff is tested in-process ----
static NSMutableDictionary<NSString *, NSNumber *> *gNotifyByName;
static NSMutableDictionary<NSNumber *, NSString *> *gNotifyNameByTok;
static int gNextNotifyTok = 0;   // starts at 0 on purpose: exercises valid token == 0 on iPadOS 15.6.1!
static uint32_t TNotifyRegCheck(const char *name, int *outTok) {
    if (!name || !outTok) return 1;
    NSString *k = [NSString stringWithUTF8String:name];
    int tok = gNextNotifyTok++;
    gNotifyNameByTok[@(tok)] = k;
    if (!gNotifyByName[k]) gNotifyByName[k] = @0ULL;
    *outTok = tok;
    return 0;
}
static uint32_t TNotifySetState(int tok, uint64_t state) {
    NSString *k = gNotifyNameByTok[@(tok)];
    if (!k) return 1;
    gNotifyByName[k] = @(state);
    return 0;
}
static uint32_t TNotifyGetState(int tok, uint64_t *outState) {
    NSString *k = gNotifyNameByTok[@(tok)];
    if (!k || !outState) return 1;
    *outState = [gNotifyByName[k] unsignedLongLongValue];
    return 0;
}
static uint32_t TNotifyPost(const char *name) { (void)name; return 0; }
static uint32_t TNotifyRegDispatch(const char *name, int *outTok, dispatch_queue_t q, void (^blk)(int)) {
    (void)q; (void)blk;
    return TNotifyRegCheck(name, outTok);
}
#define NOTIFY_STATUS_OK 0
#define notify_register_check(n, t) TNotifyRegCheck((n), (t))
#define notify_set_state(t, s) TNotifySetState((t), (s))
#define notify_get_state(t, s) TNotifyGetState((t), (s))
#define notify_post(n) TNotifyPost((n))
#define notify_register_dispatch(n, t, q, b) TNotifyRegDispatch((n), (t), (q), (b))

// ---- test state and SpringBoard stubs ----
static int passes = 0, fails = 0;
static void Check(BOOL ok, NSString *what) { if (ok) passes++; else { fails++; printf("FAIL  %s\n", what.UTF8String); } }
static BOOL Near(CGFloat a, CGFloat b) { return fabs(a - b) < 0.05; }
static BOOL SameTransform(CGAffineTransform a, CGAffineTransform b) {
    return Near(a.a, b.a) && Near(a.b, b.b) && Near(a.c, b.c) && Near(a.d, b.d) && Near(a.tx, b.tx) && Near(a.ty, b.ty);
}

static long gOSMajor = 15;
static long gRealOrientation = 3;
static BOOL gTestFlag = NO, gHardware = YES, gWindowWork = NO;
static CGFloat gRemoteReturn = 0.0;
static int gHWCalls = 0, gAllWinCalls = 0;
static NSMutableArray<UIWindow *> *gWindows;
static NSHashTable<UIView *> *gCopies;
static UIWindow *gStatusBarWin = nil;

static long TOSMajor(void) { return gOSMajor; }
static void DMLog(NSString *s) { (void)s; }
static BOOL DMTestFlag(const char *path) { (void)path; return gTestFlag; }
static BOOL DMHardwareKeyboardAttached(void) { gHWCalls++; return gHardware; }
static BOOL DMWindowWorkNeeded(void) { return gWindowWork; }
static long DMRealInterfaceOrientation(void) { return gRealOrientation; }
static int gDMBarSize = MSBDMenuBarSmall;
static double DMMenuBarHeight(void) { return MSBDMenuBarSizeHeight(gDMBarSize, 24.0); }
static NSArray<UIWindow *> *DMAllWindows(void) { gAllWinCalls++; return [gWindows copy]; }
static UIWindow *DMStatusBarWindow(void) { return gStatusBarWin; }
static CGFloat DMRemoteKeyboardHeight(void) { return gRemoteReturn; }
static void DMAerialKeyboardOut(NSString *why) { (void)why; }
static void DMFixKeyboardOrientation(BOOL barOnly) { (void)barOnly; }
static void DMMilkyWayKeyboardTurn(UIView *host) { (void)host; }
static id DMSBManager(const char *cls) { (void)cls; return nil; }

// ---- globals read/written by the real cut functions ----
static CGFloat gSoftKeyboardH = 0.0;
static BOOL gKbBarOnly = NO, gOwnBarUnderFloor = NO;
static BOOL gKbLogAgain = NO;
static BOOL gTidyKeyboardPill = NO;
static UIColor *gStatusTextColor = nil;
static BOOL gSSHActive = NO, gMuteIconShown = NO;
static CGFloat gStatusIconsLeft = 0.0;

#include "kbp.inc"
#include "bridge.inc"

// ---- the tidyKeyboardPill pref read (MSBDCoreInit.x DMLoadPrefs) ----
#define MSB_DOMAIN CFSTR("com.besiktasliseba.macstatusbar")
static BOOL gPrefSet = NO, gPrefBool = NO;
static CFPropertyListRef TPrefCopy(void) { return gPrefSet ? CFRetain(gPrefBool ? kCFBooleanTrue : kCFBooleanFalse) : NULL; }
#define CFPreferencesCopyValue(k, d, u, h) TPrefCopy()
static void TLoadTidy(void) {
#include "prefs.inc"
}
#undef CFPreferencesCopyValue

// ---- the Status Bar page's filter (MSBRootListController.m -specifiers) ----
static BOOL gRootPage = YES;
@interface TController : NSObject { @public NSArray *_specifiers; }
- (BOOL)msb_rootPage;
- (void)t_filter;
@end
@implementation TController
- (BOOL)msb_rootPage { return gRootPage; }
- (void)t_filter {
#include "controller.inc"
}
@end

static SBMedusaHostedKeyboardWindow *TMedusaWindow(UIScreen *scr) {
    CGSize s = scr.bounds.size;
    CGSize nat = CGSizeMake(MIN(s.width, s.height), MAX(s.width, s.height));
    SBMedusaHostedKeyboardWindow *w = [[SBMedusaHostedKeyboardWindow alloc] initWithFrame:CGRectMake(0, 0, nat.width, nat.height)];
    w.screen = scr;
    w.windowLevel = 1058.0;
    _UIScenePresentationView *p = [[_UIScenePresentationView alloc] initWithFrame:CGRectMake(0, 0, nat.width, nat.height)];
    [w addSubview:p];
    return w;
}
static CGPoint TScreenToNative(CGPoint s, long o, CGSize native) {
    switch (o) {
        case 3:  return CGPointMake(native.width - s.y, s.x);
        case 4:  return CGPointMake(s.y, native.height - s.x);
        case 2:  return CGPointMake(native.width - s.x, native.height - s.y);
        default: return s;
    }
}
static CGPoint TNativeToScreen(CGPoint n, long o, CGSize native) {
    switch (o) {
        case 3:  return CGPointMake(n.y, native.width - n.x);
        case 4:  return CGPointMake(native.height - n.y, n.x);
        case 2:  return CGPointMake(native.width - n.x, native.height - n.y);
        default: return n;
    }
}
// Where a screen-space stock point `s` (e.g. mic right edge W-67+25, H-38) lands on screen after `pillWindow` transform!
static CGPoint TMovedScreenPoint(UIView *w, BOOL screenSpace, CGPoint stockScreenPt, long o) {
    CGSize scr = gMainScreen.bounds.size;
    CGSize native = CGSizeMake(MIN(scr.width, scr.height), MAX(scr.width, scr.height));
    CGSize space = screenSpace ? scr : native;
    CGPoint C = CGPointMake(space.width / 2.0, space.height / 2.0);
    CGAffineTransform tf = screenSpace ? CATransform3DGetAffineTransform(w.layer.sublayerTransform) : w.transform;
    CGPoint p0 = screenSpace ? stockScreenPt : TScreenToNative(stockScreenPt, o, native);
    CGPoint p1 = CGPointMake(C.x + tf.a * (p0.x - C.x) + tf.c * (p0.y - C.y) + tf.tx,
                             C.y + tf.b * (p0.x - C.x) + tf.d * (p0.y - C.y) + tf.ty);
    return screenSpace ? p1 : TNativeToScreen(p1, o, native);
}
// Expected target with real bar spacing (8.0 * k between mic right ink [pill.x + 25.0 * scale] and right neighbour)
static CGPoint TTargetForRight(CGFloat rightLeft) {
    const CGFloat k = MSBDMenuBarSizeScale(gDMBarSize), scale = 0.52 * k;
    return CGPointMake(rightLeft - 8.0 * k - 25.0 * scale, MSBDMenuBarFixedSite(gDMBarSize, 24.0) / 2.0);
}
static CGAffineTransform TExpected(long o, BOOL screenSpace, CGPoint pill, CGPoint target, CGFloat scale) {
    CGSize scr = gMainScreen.bounds.size;
    CGSize native = CGSizeMake(MIN(scr.width, scr.height), MAX(scr.width, scr.height));
    CGSize space = screenSpace ? scr : native;
    CGPoint C = CGPointMake(space.width / 2.0, space.height / 2.0);
    CGPoint n0 = screenSpace ? pill : TScreenToNative(pill, o, native), nt = screenSpace ? target : TScreenToNative(target, o, native);
    return CGAffineTransformMake(scale, 0, 0, scale, nt.x - C.x - scale * (n0.x - C.x), nt.y - C.y - scale * (n0.y - C.y));
}
static BOOL TFilterRGB(CALayer *layer, float er, float eg, float eb) {
    if (layer.filters.count != 1) return NO;
    NSValue *val = [layer.filters.firstObject valueForKey:@"inputColorMatrix"];
    if (!val) return NO;
    DMColorMatrix m = {0};
    [val getValue:&m];
    return fabsf(m.m15 - er) < 0.01f && fabsf(m.m25 - eg) < 0.01f && fabsf(m.m35 - eb) < 0.01f;
}
static void TReset(void) {
    gOSMajor = 15;
    gMainScreen.bounds = CGRectMake(0, 0, 1024, 768);
    gApp.statusBarOrientation = 3; gRealOrientation = 3;
    gTidyKeyboardPill = YES; gStatusIconsLeft = 700.0; gDMBarSize = MSBDMenuBarSmall;
    gSSHActive = NO; gMuteIconShown = NO; gStatusTextColor = [UIColor blackColor];
    gTestFlag = NO; gHardware = YES; gWindowWork = NO; gRemoteReturn = 0.0;
    gHWCalls = 0; gAllWinCalls = 0;
    gSoftKeyboardH = 0.0; gKbBarOnly = NO; gOwnBarUnderFloor = NO;
    gPillMovedAt = -100.0;
#ifdef HAVE_PILL_MOVED_ANY
    gPillMovedAny = NO;
#endif
#ifdef HAVE_PILL_MENU_STATE
    gPillMenuOpen = NO; gPillMenuPid = 0; gPillLastPublishedPos = 0ULL;
#endif
    gStatusBarWin = nil;
    [gCopies removeAllObjects];
    [gWindows removeAllObjects];
    if (gNotifyByName) {
        for (NSString *k in [gNotifyByName allKeys]) gNotifyByName[k] = @0ULL;
    }
}

int main(void) {
    @autoreleasepool {
        gMainScreen = [UIScreen new];
        gApp = [UIApplication new];
        gWindows = [NSMutableArray array];
        gCopies = [NSHashTable weakObjectsHashTable];
        gNotifyByName = [NSMutableDictionary dictionary];
        gNotifyNameByTok = [NSMutableDictionary dictionary];
        const CGFloat scale = 0.52;
        Check(objc_getClass("CAFilter") != NULL, @"QuartzCore provides CAFilter for colorMatrix verification");

        // 0. pure KeyboardPillRule.h boundary checks
#ifdef MSBD_KEYBOARD_PILL_RULE_H
        Check(!MSBDKeyboardPillOS(-1) && !MSBDKeyboardPillOS(0) && !MSBDKeyboardPillOS(14) && MSBDKeyboardPillOS(15)
              && !MSBDKeyboardPillOS(16) && !MSBDKeyboardPillOS(17) && !MSBDKeyboardPillOS(18) && !MSBDKeyboardPillOS(19),
              @"KeyboardPillRule: MSBDKeyboardPillOS is true only for major == 15");
        Check(MSBDKeyboardPillOn(true, 15) && !MSBDKeyboardPillOn(false, 15)
              && !MSBDKeyboardPillOn(true, 14) && !MSBDKeyboardPillOn(true, 16) && !MSBDKeyboardPillOn(true, 17) && !MSBDKeyboardPillOn(true, 18),
              @"KeyboardPillRule: MSBDKeyboardPillOn gates stored switch on major == 15");
#endif
#ifdef MSBD_KEYBOARD_PILL_RULE_V2
        {
            // Pure-C Defect 2 rule: target X from real right neighbour and left titles end with 8*k bar spacing
            double tx = MSBDKeyboardPillTargetX(764.0, 303.5, 1.125);
            double s = 0.52 * 1.125;
            Check(Near(tx, 740.375) && Near(tx + 25.0 * s, 764.0 - 9.0),
                  @"KeyboardPillRule: MSBDKeyboardPillTargetX places mic right ink 8*k (9.0 pt) left of 764.0 neighbour");
            Check(MSBDKeyboardPillTargetX(764.0, 730.0, 1.125) == 0.0,
                  @"KeyboardPillRule: MSBDKeyboardPillTargetX returns 0 (do not move) when left menu titles leave < 8*k room");
            Check(MSBDKeyboardPillTargetX(80.0, 0.0, 1.0) == 0.0 && MSBDKeyboardPillTargetX(764.0, 0.0, 0.0) == 0.0,
                  @"KeyboardPillRule: MSBDKeyboardPillTargetX rejects unplaced right neighbour (<= 100) or non-positive scale");

            // Pure-C Defect 3 rules: pos pack/unpack, menu anchor, menu pack/unpack, and menu drop-down placement
            long uo = 0;
            double sx = -1, sy = -1;
            uint64_t pw = MSBDKeyboardPillPosPack(true, 3, 723.5, 30.0);
            Check(pw != 0 && MSBDKeyboardPillPosUnpack(pw, &uo, &sx, &sy) && uo == 3 && Near(sx, 723.5) && Near(sy, 30.0),
                  @"KeyboardPillRule: MSBDKeyboardPillPosPack/Unpack round-trips orientation and 0.25 pt screen coordinates");
            Check(MSBDKeyboardPillPosPack(false, 3, 723.5, 30.0) == 0 && !MSBDKeyboardPillPosUnpack(0, &uo, &sx, &sy) && !MSBDKeyboardPillPosUnpack(0x12345678ULL, &uo, &sx, &sy),
                  @"KeyboardPillRule: MSBDKeyboardPillPosUnpack rejects inactive or untagged words");
            double ax = 0, ay = 0;
            Check(MSBDKeyboardPillMenuAnchor(3, 723.5, 30.0, 0.0, 0.0, 1194.0, 834.0, &ax, &ay) && Near(ax, 723.5) && Near(ay, 30.0),
                  @"KeyboardPillRule: MSBDKeyboardPillMenuAnchor keeps upright screen coordinates when container matches landscape");
            Check(MSBDKeyboardPillMenuAnchor(3, 723.5, 30.0, 0.0, 0.0, 834.0, 1194.0, &ax, &ay) && Near(ax, 804.0) && Near(ay, 723.5),
                  @"KeyboardPillRule: MSBDKeyboardPillMenuAnchor maps landscape screen coordinates into portrait container when transposed");
            int pid = -1;
            uint64_t mw = MSBDKeyboardPillMenuPack(true, 4242);
            Check(mw != 0 && MSBDKeyboardPillMenuUnpack(mw, &pid) && pid == 4242,
                  @"KeyboardPillRule: MSBDKeyboardPillMenuPack/Unpack round-trips open state and client PID");
            Check(MSBDKeyboardPillMenuPack(false, 4242) == 0 && MSBDKeyboardPillMenuPack(true, 0) == 0 && !MSBDKeyboardPillMenuUnpack(0, &pid),
                  @"KeyboardPillRule: MSBDKeyboardPillMenuUnpack rejects closed or zero-PID state");
            double mx = 0, my = 0, af = 0;
            Check(MSBDKeyboardPillMenuPlace(250.0, 132.5, 723.4, 30.0, 0.0, 0.0, 1194.0, 834.0, &mx, &my, &af)
                  && Near(mx, 723.4 - 125.0) && Near(my, 36.0) && Near(af, 0.5),
                  @"KeyboardPillRule: MSBDKeyboardPillMenuPlace centers 250x132.5 menu 6 pt below barBottom=30 at x=723.4");
            Check(MSBDKeyboardPillMenuPlace(250.0, 132.5, 1160.0, 30.0, 0.0, 0.0, 1194.0, 834.0, &mx, &my, &af)
                  && Near(mx, 1194.0 - 8.0 - 250.0) && Near(my, 36.0) && af >= 0.08 && af <= 0.92,
                  @"KeyboardPillRule: MSBDKeyboardPillMenuPlace clamps menu inside right screen margin");
        }
#else
        Check(NO, @"382d KeyboardPillRule V2 functions (MSBDKeyboardPillTargetX, PosPack/Unpack, MenuPack/Unpack, MenuPlace) present");
#endif

        // 1. placement reads DMRealInterfaceOrientation(), not SpringBoard's stale statusBarOrientation, and places with exact 8*k spacing
        for (long side = 3; side <= 4; side++) {
            TReset(); gApp.statusBarOrientation = 1; gRealOrientation = side;
            SBMedusaHostedKeyboardWindow *w = TMedusaWindow(gMainScreen);
            DMPlaceKeyboardPillIn(w, NO, YES, 0.0);
            CGSize scr = gMainScreen.bounds.size;
            CGPoint pill = CGPointMake(scr.width - 67.0, scr.height - 38.0), target = TTargetForRight(gStatusIconsLeft);
            CGAffineTransform want = TExpected(side, NO, pill, target, scale);
            Check(SameTransform(w.transform, want), [NSString stringWithFormat:@"iPadOS 15, landscape side %ld with stale statusBarOrientation (1): placed for side %ld with 8*k spacing", side, side]);
            CGPoint micRight = TMovedScreenPoint(w, NO, CGPointMake(pill.x + 25.0, pill.y), side);
            Check(Near(micRight.x, gStatusIconsLeft - 8.0) && Near(micRight.y, target.y),
                  [NSString stringWithFormat:@"  ... side %ld: moved mic right ink lands exactly 8.0 pt left of status icons (got %.2f, want %.2f)", side, micRight.x, gStatusIconsLeft - 8.0]);
        }

        // 2. iPadOS 15 move + mask + filter + live rotation mask update + live light/dark tint update + detach restore
        {
            TReset();
            gMainScreen.bounds = CGRectMake(0, 0, 768, 1024);
            gApp.statusBarOrientation = 1; gRealOrientation = 1;
            gStatusTextColor = [UIColor whiteColor];
            SBMedusaHostedKeyboardWindow *w = TMedusaWindow(gMainScreen);
            DMPlaceKeyboardPillIn(w, NO, YES, 0.0);
            UIView *p = w.subviews.firstObject;
            CAShapeLayer *m1 = (CAShapeLayer *)p.layer.mask;
            CGRect bb1 = m1 && m1.path ? CGPathGetPathBoundingBox(m1.path) : CGRectZero;
            Check(m1 != nil && TFilterRGB(p.layer, 1.0f, 1.0f, 1.0f), @"iPadOS 15 portrait: moved with glyph mask and white color filter");
            Check(Near(CGRectGetWidth(bb1), 90.0) && Near(CGRectGetHeight(bb1), 32.0),
                  [NSString stringWithFormat:@"  ... portrait glyph mask bounding box horizontal (%@)", NSStringFromCGRect(bb1)]);

            // Rotate to landscape side 3 while pill stays moved: mask MUST regenerate for side 3
            gMainScreen.bounds = CGRectMake(0, 0, 1024, 768);
            gRealOrientation = 3;
            DMPlaceKeyboardPillIn(w, NO, YES, 0.0);
            CAShapeLayer *m3 = (CAShapeLayer *)p.layer.mask;
            CGRect bb3 = m3 && m3.path ? CGPathGetPathBoundingBox(m3.path) : CGRectZero;
            Check(m3 != nil && Near(CGRectGetMinX(bb3), 22.0) && Near(CGRectGetMinY(bb3), 902.0) && Near(CGRectGetWidth(bb3), 32.0) && Near(CGRectGetHeight(bb3), 90.0),
                  [NSString stringWithFormat:@"live rotation portrait -> landscape 3 while moved: glyph mask updated (%@)", NSStringFromCGRect(bb3)]);

            // Flip landscape side 3 -> side 4 while moved: mask MUST move to opposite edge in portrait space
            gRealOrientation = 4;
            DMPlaceKeyboardPillIn(w, NO, YES, 0.0);
            CAShapeLayer *m4 = (CAShapeLayer *)p.layer.mask;
            CGRect bb4 = m4 && m4.path ? CGPathGetPathBoundingBox(m4.path) : CGRectZero;
            Check(m4 != nil && !CGRectEqualToRect(bb3, bb4) && Near(CGRectGetWidth(bb4), 32.0) && Near(CGRectGetHeight(bb4), 90.0),
                  [NSString stringWithFormat:@"live rotation landscape 3 -> 4 while moved: glyph mask updated (%@)", NSStringFromCGRect(bb4)]);

            // Light/dark status bar switch while moved: filter color MUST update from white to black
            gStatusTextColor = [UIColor blackColor];
            DMPlaceKeyboardPillIn(w, NO, YES, 0.0);
            Check(TFilterRGB(p.layer, 0.0f, 0.0f, 0.0f), @"live dark -> light status bar switch while moved: colorMatrix tint updated to black");

            // Hardware keyboard detached: restores transform, mask, filter
            DMPlaceKeyboardPillIn(w, NO, NO, 0.0);
            Check(SameTransform(w.transform, CGAffineTransformIdentity) && p.layer.mask == nil && p.layer.filters == nil,
                  @"hardware keyboard detached: pill window restored to identity with no mask or filter");
        }

        // 3. iPadOS 16, 17 and 18: gate keeps pill untouched
        for (long major = 16; major <= 18; major++) {
            TReset(); gOSMajor = major;
            SBMedusaHostedKeyboardWindow *w = TMedusaWindow(gMainScreen);
            DMPlaceKeyboardPillIn(w, NO, YES, 0.0);
            UIView *p = w.subviews.firstObject;
            Check(SameTransform(w.transform, CGAffineTransformIdentity) && p.layer.mask == nil && p.layer.filters == nil,
                  [NSString stringWithFormat:@"iPadOS %ld: pill window untouched (switch not offered there)", major]);
        }

        // 4. not moved when input bar (69 pt) or full keyboard (420 pt) is up, window hidden, switch off, or icons not placed
        {
            TReset(); UIView *w = TMedusaWindow(gMainScreen); DMPlaceKeyboardPillIn(w, NO, YES, 69.0);
            Check(SameTransform(w.transform, CGAffineTransformIdentity), @"input bar (69 pt) up: pill untouched");
            TReset(); w = TMedusaWindow(gMainScreen); DMPlaceKeyboardPillIn(w, NO, YES, 420.0);
            Check(SameTransform(w.transform, CGAffineTransformIdentity), @"full on-screen keyboard (420 pt) up: pill untouched");
            TReset(); w = TMedusaWindow(gMainScreen); w.hidden = YES; DMPlaceKeyboardPillIn(w, NO, YES, 0.0);
            Check(SameTransform(w.transform, CGAffineTransformIdentity), @"hidden pill window: untouched");
            TReset(); gTidyKeyboardPill = NO; w = TMedusaWindow(gMainScreen); DMPlaceKeyboardPillIn(w, NO, YES, 0.0);
            Check(SameTransform(w.transform, CGAffineTransformIdentity), @"switch off: untouched");
            TReset(); gStatusIconsLeft = 50.0; w = TMedusaWindow(gMainScreen); DMPlaceKeyboardPillIn(w, NO, YES, 0.0);
            Check(SameTransform(w.transform, CGAffineTransformIdentity), @"status icons not placed yet: untouched");
        }

        // 5. Aerial keyboard window (screen space): sublayerTransform moves picture, window transform stays identity, mask follows real side
        {
            TReset(); gApp.statusBarOrientation = 1; gRealOrientation = 3;
            AerialKeyboardWindow *w = [[AerialKeyboardWindow alloc] initWithFrame:CGRectMake(0, 0, 1024, 768)];
            _UIScenePresentationView *p = [[_UIScenePresentationView alloc] initWithFrame:CGRectMake(0, 0, 768, 1024)];
            [w addSubview:p];
            DMPlaceKeyboardPillIn(w, YES, YES, 0.0);
            CGPoint pill = CGPointMake(1024.0 - 67.0, 768.0 - 38.0);
            CGAffineTransform want = TExpected(3, YES, pill, TTargetForRight(gStatusIconsLeft), scale);
            Check(SameTransform(w.transform, CGAffineTransformIdentity) && SameTransform(CATransform3DGetAffineTransform(w.layer.sublayerTransform), want),
                  @"Aerial keyboard window (screen space): sublayerTransform moves picture, window transform stays identity");
            CAShapeLayer *mask = (CAShapeLayer *)p.layer.mask;
            CGRect bb = mask && mask.path ? CGPathGetPathBoundingBox(mask.path) : CGRectZero;
            Check(mask && mask.path && Near(CGRectGetMinX(bb), 22.0) && Near(CGRectGetMinY(bb), 902.0) && Near(CGRectGetWidth(bb), 32.0) && Near(CGRectGetHeight(bb), 90.0),
                  [NSString stringWithFormat:@"  ... Aerial glyph mask laid out for side 3 (%@)", NSStringFromCGRect(bb)]);
        }

        // 6. External display isolation in DMMeasureKeyboardHosts: TV keyboard window must not overwrite or displace main-screen window
        {
            TReset();
            UIScreen *tvScreen = [UIScreen new]; tvScreen.bounds = CGRectMake(0, 0, 1920, 1080);
            SBMedusaHostedKeyboardWindow *mainMedusa = TMedusaWindow(gMainScreen);
            SBMedusaHostedKeyboardWindow *tvMedusa = TMedusaWindow(tvScreen);
            AerialKeyboardWindow *tvAerial = [[AerialKeyboardWindow alloc] initWithFrame:CGRectMake(0, 0, 1920, 1080)];
            tvAerial.screen = tvScreen;
            AXPassthroughWindow *tvMW = [[AXPassthroughWindow alloc] initWithFrame:CGRectMake(0, 0, 1920, 1080)];
            tvMW.screen = tvScreen;
            [tvMW addSubview:[[_UIKeyboardLayerHostView alloc] initWithFrame:CGRectMake(0, 0, 768, 1024)]];
            [gWindows addObjectsFromArray:@[mainMedusa, tvMedusa, tvAerial, tvMW]];
            UIWindow *m = nil, *a = nil; UIView *mw = nil;
            DMMeasureKeyboardHosts(NULL, NULL, &m, &a, &mw);
            Check(m == mainMedusa && a == nil && mw == nil,
                  @"DMMeasureKeyboardHosts: selects main-screen medusa and ignores external-display keyboard windows");
        }

        // 7. 0.2 s tick idle rest + zero HW check when switch off + screen-off > 5 s detach restore (end-to-end DMPlaceKeyboardPill)
        {
            TReset(); gTidyKeyboardPill = NO; gHardware = NO; gWindowWork = NO;
            DMPlaceKeyboardPill();
            Check(gAllWinCalls == 0 && gHWCalls == 0, @"switch off, no window: rests with zero window walks and zero hardware-keyboard checks");

            TReset(); gTidyKeyboardPill = YES; gHardware = NO; gWindowWork = NO;
            DMPlaceKeyboardPill();
            Check(gAllWinCalls == 0 && gHWCalls == 1 && gSoftKeyboardH == 0.0 && !gKbBarOnly && !gOwnBarUnderFloor,
                  @"switch on, no hardware keyboard, no window: rests with zero window walks and clears keyboard state");

            TReset();
            SBMedusaHostedKeyboardWindow *w = TMedusaWindow(gMainScreen);
            [gWindows addObject:w];
            DMPlaceKeyboardPill();
            Check(gAllWinCalls == 1 && !SameTransform(w.transform, CGAffineTransformIdentity),
                  @"switch on, hardware keyboard attached, no window: walks and moves main-screen pill");

            gPillMovedAt = CACurrentMediaTime() - 60.0;
            gHardware = NO; gWindowWork = NO; gAllWinCalls = 0;
            DMPlaceKeyboardPill();
            UIView *p = w.subviews.firstObject;
            Check(gAllWinCalls == 1 && SameTransform(w.transform, CGAffineTransformIdentity) && p.layer.mask == nil && p.layer.filters == nil,
                  @"screen-off > 5 s + keyboard detached while pill was moved: first wake tick restores pill window cleanly");

            gPillMovedAt = CACurrentMediaTime() - 6.0;
            gAllWinCalls = 0;
            DMPlaceKeyboardPill();
            Check(gAllWinCalls == 0, @"  ... and rests again once restored pill's 5 s tail has passed");

            TReset(); gHardware = NO; gWindowWork = YES;
            DMPlaceKeyboardPill();
            Check(gAllWinCalls == 1, @"window open, no hardware keyboard: tick measures for engine keyboards");

            TReset(); gHardware = NO; gWindowWork = NO; gTestFlag = YES;
            DMPlaceKeyboardPill();
            Check(gAllWinCalls == 1, @"debug flag /tmp/msb-kbcheck-always: measures every tick");
        }

        // 8. tidyKeyboardPill pref read (MSBDCoreInit.x DMLoadPrefs)
        {
            TReset();
            gPrefSet = NO; TLoadTidy();
            Check(gTidyKeyboardPill, @"iPadOS 15, switch never set: on by default");
            gPrefSet = YES; gPrefBool = NO; TLoadTidy();
            Check(!gTidyKeyboardPill, @"iPadOS 15, switch stored off: off");
            gPrefSet = YES; gPrefBool = YES; TLoadTidy();
            Check(gTidyKeyboardPill, @"iPadOS 15, switch stored on: on");
            for (long major = 16; major <= 18; major++) {
                gOSMajor = major;
                gPrefSet = NO; TLoadTidy();
                Check(!gTidyKeyboardPill, [NSString stringWithFormat:@"iPadOS %ld, never set: off (not offered there)", major]);
                gPrefSet = YES; gPrefBool = YES; TLoadTidy();
                Check(!gTidyKeyboardPill, [NSString stringWithFormat:@"iPadOS %ld, stored on from earlier build: off (nothing changes there)", major]);
            }
        }

        // 9. Status Bar page filter (MSBRootListController.m -specifiers)
        {
            PSSpecifier *grp = [PSSpecifier new]; grp.identifier = kMSBDKeyboardPillGroupID;
            PSSpecifier *row = [PSSpecifier new]; row.props = @{@"key": kMSBDKeyboardPillKey};
            PSSpecifier *other = [PSSpecifier new]; other.identifier = @"OTHER_ROW";
            TController *c = [TController new];
            TReset(); gRootPage = YES; gOSMajor = 15;
            c->_specifiers = [@[grp, row, other] mutableCopy]; [c t_filter];
            Check(c->_specifiers.count == 3, @"Status Bar page on iPadOS 15: Keyboard group and switch stay");
            for (long major = 16; major <= 18; major++) {
                gOSMajor = major;
                c->_specifiers = [@[grp, row, other] mutableCopy]; [c t_filter];
                Check(c->_specifiers.count == 1 && c->_specifiers.firstObject == other,
                      [NSString stringWithFormat:@"Status Bar page on iPadOS %ld: Keyboard group and switch leave, other rows stay", major]);
            }
            gRootPage = NO; c->_specifiers = [@[grp, row, other] mutableCopy]; [c t_filter];
            Check(c->_specifiers.count == 3, @"non-root Settings page: filter leaves its rows alone");
        }

        // 10. (382d Defect 1) Another app's wide Predictive / Shortcut bar (remoteH = 69 pt, ownH = 0 pt, e.g. Translate [EN | I | Okay | Yea]):
        //     end-to-end DMPlaceKeyboardPill MUST leave both Medusa and Aerial keyboard windows unmoved and unmasked (never hide the wide bar),
        //     and must cleanly un-move if a small pill (remoteH = 0) transitions to a wide bar (remoteH = 69) and back.
        {
            TReset();
            gMainScreen.bounds = CGRectMake(0, 0, 1194, 834);
            gDMBarSize = MSBDMenuBarMedium; gStatusIconsLeft = 798.5; gSSHActive = YES;
            SBMedusaHostedKeyboardWindow *med = TMedusaWindow(gMainScreen);
            AerialKeyboardWindow *aer = [[AerialKeyboardWindow alloc] initWithFrame:CGRectMake(0, 0, 1194, 834)];
            _UIScenePresentationView *ap = [[_UIScenePresentationView alloc] initWithFrame:CGRectMake(0, 0, 834, 1194)];
            [aer addSubview:ap];
            [gWindows addObjectsFromArray:@[med, aer]];

            // Wide Predictive bar open at start (remote 69, own keyboardH 0)
            gRemoteReturn = 69.0;
            DMPlaceKeyboardPill();
            UIView *mp = med.subviews.firstObject;
            Check(SameTransform(med.transform, CGAffineTransformIdentity) && mp.layer.mask == nil && mp.layer.filters == nil
                  && SameTransform(CATransform3DGetAffineTransform(aer.layer.sublayerTransform), CGAffineTransformIdentity) && ap.layer.mask == nil && ap.layer.filters == nil,
                  @"382d Defect 1: remote 69 pt Predictive bar (Translate) is left alone at the bottom (unmoved, no mask, no filter)");

            // Switch to Spotlight small pill (remote 0) -> moves into status bar
            gRemoteReturn = 0.0;
            DMPlaceKeyboardPill();
            Check(!SameTransform(med.transform, CGAffineTransformIdentity) && mp.layer.mask != nil
                  && !SameTransform(CATransform3DGetAffineTransform(aer.layer.sublayerTransform), CGAffineTransformIdentity) && ap.layer.mask != nil,
                  @"382d Defect 1: remote 0 pt small pill (Spotlight) moves into status bar");

            // Focus Translate wide Predictive bar again (remote 69) -> restores immediately, removing mask & filter
            gRemoteReturn = 69.0;
            DMPlaceKeyboardPill();
            Check(SameTransform(med.transform, CGAffineTransformIdentity) && mp.layer.mask == nil && mp.layer.filters == nil
                  && SameTransform(CATransform3DGetAffineTransform(aer.layer.sublayerTransform), CGAffineTransformIdentity) && ap.layer.mask == nil && ap.layer.filters == nil,
                  @"382d Defect 1: small pill -> wide Predictive bar (remote 69) unmasks and restores window to identity");
        }

        // 11. (382d Defect 2) Live status-bar neighbour frames in _UIStatusBarForegroundView:
        //     post-layout companion items (e.g. IthilOrbView at x=764..784 left of sshIcon at x=798.5..818.5, with invisible DMAXButton hit padding
        //     at 791.8..825.2 and wide UIView region containers) must be respected with exact 8*k spacing, and long left menu titles never overlapped.
        {
            TReset();
            gMainScreen.bounds = CGRectMake(0, 0, 1194, 834);
            gDMBarSize = MSBDMenuBarMedium;   // k = 1.125, scale = 0.585, 8*k = 9.0 pt
            gStatusIconsLeft = 798.5; gSSHActive = YES;

            UIStatusBarWindow *sbw = [[UIStatusBarWindow alloc] initWithFrame:CGRectMake(0, 0, 1194, 30)];
            sbw.windowLevel = 999.0;
            _UIStatusBarForegroundView *fg = [[_UIStatusBarForegroundView alloc] initWithFrame:CGRectMake(0, 0, 1194, 30)];
            [sbw addSubview:fg];
            // Wide plain UIView region containers (must be walked into, never taken as 374.5..948.5 items themselves)
            UIView *trailRegion = [[UIView alloc] initWithFrame:CGRectMake(374.5, 10.5, 574.0, 9.5)];
            [trailRegion addSubview:[[UIImageView alloc] initWithFrame:CGRectMake(853.5 - 374.5, 0, 14.0, 13.0)]];
            [fg addSubview:trailRegion];
            UIView *emptyRegion = [[UIView alloc] initWithFrame:CGRectMake(601.5, 9.5, 587.5, 10.5)];
            [fg addSubview:emptyRegion];
            // Left menu titles ending at 303.5 (with padded DMAXButton at 244.0..312.5)
            [fg addSubview:[[UILabel alloc] initWithFrame:CGRectMake(253.0, 8.0, 50.5, 16.5)]];
            [fg addSubview:[[DMAXButton alloc] initWithFrame:CGRectMake(244.0, 0.0, 68.5, 30.0)]];
            objc_setAssociatedObject(fg, @selector(dm_layoutLogoBody), @(303.5), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            // SSH icon at 798.5..818.5 + padded DMAXButton at 791.8..825.2
            [fg addSubview:[[UIImageView alloc] initWithFrame:CGRectMake(798.5, 8.0, 20.0, 15.0)]];
            [fg addSubview:[[DMAXButton alloc] initWithFrame:CGRectMake(791.8, 0.0, 33.4, 30.0)]];
            // Companion orb placed after dm_layoutLogoBody at 764.0..784.0
            IthilOrbView *orb = [[IthilOrbView alloc] initWithFrame:CGRectMake(764.0, 5.0, 20.0, 20.0)];
            [fg addSubview:orb];

            gStatusBarWin = sbw;
            [gCopies addObject:fg];
            SBMedusaHostedKeyboardWindow *med = TMedusaWindow(gMainScreen);
            [gWindows addObjectsFromArray:@[sbw, med]];

            DMPlaceKeyboardPill();
            CGPoint pill = CGPointMake(1194.0 - 67.0, 834.0 - 38.0);
            CGPoint micRight = TMovedScreenPoint(med, NO, CGPointMake(pill.x + 25.0, pill.y), 3);
            CGPoint kbLeft = TMovedScreenPoint(med, NO, CGPointMake(pill.x - 42.5, pill.y), 3);
            Check(Near(micRight.x, 764.0 - 9.0) && kbLeft.x >= 303.5 + 9.0,
                  [NSString stringWithFormat:@"382d Defect 2: with companion orb at 764..784, moved mic right ink lands at %.2f (want 755.0 = 764.0 - 8*k, zero overlap)", micRight.x]);

            // Hide companion orb -> neighbour becomes sshIcon (798.5), NOT sshButton's invisible 791.8 touch padding
            orb.hidden = YES;
            DMPlaceKeyboardPill();
            micRight = TMovedScreenPoint(med, NO, CGPointMake(pill.x + 25.0, pill.y), 3);
            Check(Near(micRight.x, 798.5 - 9.0),
                  [NSString stringWithFormat:@"382d Defect 2: with orb hidden, moved mic right ink lands at %.2f (want 789.5 = 798.5 - 8*k from sshIcon)", micRight.x]);

            // Crowded menu titles reaching 745.0 with orb at 764.0 -> insufficient room, pill stays unmoved rather than overlapping titles
            orb.hidden = NO;
            objc_setAssociatedObject(fg, @selector(dm_layoutLogoBody), @(745.0), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            DMPlaceKeyboardPill();
            Check(SameTransform(med.transform, CGAffineTransformIdentity) && ((UIView *)med.subviews.firstObject).layer.mask == nil,
                  @"382d Defect 2: when menu titles leave < 8*k room before right status items, pill stays unmoved at bottom (zero title overlap)");
        }

        // 12. (382d Defect 3) Moved pill menu open/close lifecycle & window-level guard:
        //     - moving a low-level SBMedusaHostedKeyboardWindow (< 999) raises it above UIStatusBarWindow (999) and restores its original level on unmove;
        //     - when the moved pill's context menu opens (kbpillmenu notify state active for live getpid()), pillWindow snaps to Identity (1.0x unscaled
        //       full-screen touch routing), clears DMPillFilter so the dark blur platter renders natively, installs an even-odd hole mask hiding only
        //       the bottom-right stock pill capsule while leaving the top-bar dropdown region unmasked, and restores cleanly when closed or dead-PID.
        {
            TReset();
            gMainScreen.bounds = CGRectMake(0, 0, 1194, 834);
            gDMBarSize = MSBDMenuBarMedium; gStatusIconsLeft = 798.5;
            UIStatusBarWindow *sbw = [[UIStatusBarWindow alloc] initWithFrame:CGRectMake(0, 0, 1194, 30)];
            sbw.windowLevel = 999.0;
            _UIStatusBarForegroundView *fg = [[_UIStatusBarForegroundView alloc] initWithFrame:CGRectMake(0, 0, 1194, 30)];
            [fg addSubview:[[UIImageView alloc] initWithFrame:CGRectMake(798.5, 8.0, 20.0, 15.0)]];
            [sbw addSubview:fg];
            gStatusBarWin = sbw;
            [gCopies addObject:fg];

            SBMedusaHostedKeyboardWindow *med = TMedusaWindow(gMainScreen);
            med.windowLevel = 20.0;   // simulate full-screen app hosted keyboard window below UIStatusBarWindow (999)
            [gWindows addObjectsFromArray:@[sbw, med]];

            DMPlaceKeyboardPill();
            Check(med.windowLevel > sbw.windowLevel && !SameTransform(med.transform, CGAffineTransformIdentity),
                  [NSString stringWithFormat:@"382d Defect 3: moved SBMedusaHostedKeyboardWindow raised above UIStatusBarWindow (%.1f > 999.0) so status bar never swallows taps", med.windowLevel]);

            // Simulate SpringBoard raising medusa from our 1001.0 to 1058.2 mid-move (SBTransientOverlayPresentWorkspaceTransaction):
            // next tick MUST preserve 1058.2 (never pull 1058.2 back down to 1001.0!).
            med.windowLevel = 1058.2;
            DMPlaceKeyboardPill();
            Check(Near(med.windowLevel, 1058.2),
                  [NSString stringWithFormat:@"382d Defect 3: SpringBoard raising medusa to 1058.2 mid-move is preserved (got %.1f, never pulled down to 1001.0)", med.windowLevel]);

            // Reset medusa back to 20.0, then test visible SBTransientOverlayWindow (1057.2) BEFORE SpringBoard raises medusa:
            // DMMeasureKeyboardHosts records gPillTransientFloor in its single window walk so medusa immediately rises above 1057.2.
            gTidyKeyboardPill = NO; DMPlaceKeyboardPill();
            med.windowLevel = 20.0; gTidyKeyboardPill = YES;
            SBTransientOverlayWindow *spotOverlay = [[SBTransientOverlayWindow alloc] initWithFrame:CGRectMake(0, 0, 1194, 834)];
            spotOverlay.windowLevel = 1057.2;
            [gWindows addObject:spotOverlay];
            DMPlaceKeyboardPill();
            Check(med.windowLevel > spotOverlay.windowLevel,
                  [NSString stringWithFormat:@"382d Defect 3: while SBTransientOverlayWindow (1057.2) is visible, moved medusa rises above it (%.1f > 1057.2)", med.windowLevel]);
            [gWindows removeObject:spotOverlay];
            DMPlaceKeyboardPill();

#ifdef MSBD_KEYBOARD_PILL_RULE_V2
            // Verify SpringBoard published kbpillpos for MacAppBridge (screen coordinates of moved keyboard glyph at bottom of 30 pt bar)
            uint64_t posWord = [gNotifyByName[@(kMSBDKeyboardPillPosNotify)] unsignedLongLongValue];
            long pubO = 0;
            double pubSX = 0, pubSY = 0;
            BOOL posOK = MSBDKeyboardPillPosUnpack(posWord, &pubO, &pubSX, &pubSY);
            Check(posOK && pubO == 3 && pubSX > 700.0 && pubSX < 800.0 && Near(pubSY, 30.0),
                  [NSString stringWithFormat:@"382d Defect 3: SpringBoard publishes kbpillpos (orient %ld, %.1f, %.1f) even when first notify token == 0", pubO, pubSX, pubSY]);

            // Simulate MacAppBridge opening the pill's context menu inside UIRemoteKeyboardWindow for our live PID
            gNotifyByName[@(kMSBDKeyboardPillMenuNotify)] = @(MSBDKeyboardPillMenuPack(true, (int)getpid()));
            DMPlaceKeyboardPill();
            UIView *mp = med.subviews.firstObject;
            CAShapeLayer *openMask = (CAShapeLayer *)mp.layer.mask;
            Check(SameTransform(med.transform, CGAffineTransformIdentity) && mp.layer.filters == nil
                  && openMask != nil && [openMask.fillRule isEqualToString:kCAFillRuleEvenOdd] && med.windowLevel >= 1045.0,
                  @"382d Defect 3: while pill menu is open, pillWindow snaps to 1.0x Identity with nil filter, even-odd stock-pill hole mask, and level >= 1045");

            // Close menu -> snaps right back to moved pill in status bar with glyph mask and colorMatrix filter
            gNotifyByName[@(kMSBDKeyboardPillMenuNotify)] = @0ULL;
            DMPlaceKeyboardPill();
            CAShapeLayer *closedMask = (CAShapeLayer *)mp.layer.mask;
            Check(!SameTransform(med.transform, CGAffineTransformIdentity) && mp.layer.filters.count == 1
                  && closedMask != nil && ![closedMask.fillRule isEqualToString:kCAFillRuleEvenOdd],
                  @"382d Defect 3: when pill menu closes, pillWindow returns to status bar with glyph mask and tint filter");

            // Stale / dead client PID in kbpillmenu must self-heal on tick (never latch open if app died mid-menu)
            gNotifyByName[@(kMSBDKeyboardPillMenuNotify)] = @(MSBDKeyboardPillMenuPack(true, 999999));
            DMPlaceKeyboardPill();
            Check(!SameTransform(med.transform, CGAffineTransformIdentity) && mp.layer.filters.count == 1,
                  @"382d Defect 3: dead client PID in kbpillmenu is cleared automatically (never strands menu state)");
#else
            Check(NO, @"382d Defect 3: pill menu open/close state handoff and unmasked 1.0x menu presentation");
#endif

            // Unmove restores original windowLevel (20.0) and clears kbpillpos
            gTidyKeyboardPill = NO;
            DMPlaceKeyboardPill();
            Check(Near(med.windowLevel, 20.0) && SameTransform(med.transform, CGAffineTransformIdentity),
                  [NSString stringWithFormat:@"382d Defect 3: turning switch off restores SBMedusaHostedKeyboardWindow original windowLevel 20.0 (got %.1f)", med.windowLevel]);
        }

        // 13. (382d Defect 3 app-side) MacAppBridge pill context menu arbiter & container lifecycle (cut from appbridge/AppBridge.x):
        //     relocates UIRemoteKeyboardWindow's context menu below the moved keyboard button, leaves normal app window menus untouched,
        //     publishes kbpillmenu open(pid) on layout, and clears kbpillmenu when the menu container leaves its window.
        {
#if defined(HAVE_MAB_PILL_MENU) && defined(MSBD_KEYBOARD_PILL_RULE_V2)
            TReset();
            gMABPillPosTok = -1; gMABPillMenuTok = -1; gMABPillMenuPublished = NO;
            gNotifyByName[@(kMSBDKeyboardPillPosNotify)] = @(MSBDKeyboardPillPosPack(true, 3, 723.5, 30.0));

            // Build dynamic UIRemoteKeyboardWindow + normal app UIWindow to verify strict keyboard-pill scoping
            Class rkwCls = objc_getClass("UIRemoteKeyboardWindow");
            if (!rkwCls) { rkwCls = objc_allocateClassPair([UIWindow class], "UIRemoteKeyboardWindow", 0); objc_registerClassPair(rkwCls); }
            UIWindow *rkw = [[rkwCls alloc] initWithFrame:CGRectMake(0, 0, 1194, 834)];
            UIView *kbContainer = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 1194, 834)];
            [rkw addSubview:kbContainer];

            UIWindow *appWin = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 1194, 834)];
            UIView *appContainer = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 1194, 834)];
            [appWin addSubview:appContainer];

            CGRect stockMenu = CGRectMake(930.0, 620.0, 250.0, 132.5);
            CGRect movedMenu = stockMenu;
            CGPoint movedAnchor = CGPointMake(0.5, 1.0);

            // Normal app context menu MUST NOT be relocated or publish kbpillmenu
            BOOL appTouched = MABPillAdjustMenu(appContainer, nil, &movedMenu, &movedAnchor);
            Check(!appTouched && CGRectEqualToRect(movedMenu, stockMenu) && [gNotifyByName[@(kMSBDKeyboardPillMenuNotify)] unsignedLongLongValue] == 0,
                  @"382d Defect 3 (MacAppBridge): normal app window context menu is left completely untouched");

            // UIRemoteKeyboardWindow context menu MUST relocate directly under moved button (x=723.5, barBottom=30.0) and publish open(getpid())
            BOOL kbTouched = MABPillAdjustMenu(kbContainer, nil, &movedMenu, &movedAnchor);
            int openPid = 0;
            BOOL menuOpen = MSBDKeyboardPillMenuUnpack([gNotifyByName[@(kMSBDKeyboardPillMenuNotify)] unsignedLongLongValue], &openPid);
            Check(kbTouched && Near(movedMenu.origin.x, 723.5 - 125.0) && Near(movedMenu.origin.y, 36.0)
                  && Near(movedAnchor.x, 0.5) && Near(movedAnchor.y, 0.0) && menuOpen && openPid == (int)getpid(),
                  @"382d Defect 3 (MacAppBridge): UIRemoteKeyboardWindow menu relocated to (598.5, 36.0) with top anchor and kbpillmenu open(pid)");

            // Container leaving window (dismissal) MUST clear kbpillmenu back to 0
            [kbContainer removeFromSuperview];
            MABPillContainerDidMove(kbContainer);
            Check([gNotifyByName[@(kMSBDKeyboardPillMenuNotify)] unsignedLongLongValue] == 0,
                  @"382d Defect 3 (MacAppBridge): menu container dismissal clears kbpillmenu back to 0");
#else
            Check(NO, @"382d Defect 3 (MacAppBridge): pill context menu arbiter and dismissal lifecycle present in appbridge/AppBridge.x");
#endif
        }

        printf("test-kbpill: %d passed, %d failed\n", passes, fails);
    }
    return fails ? 1 : 0;
}
