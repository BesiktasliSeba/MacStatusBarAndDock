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
static CGSize gTSymbolSize = { 16.0, 14.0 };   // (382f: the bars as seen on the devices set the keyboard symbol's real size, 24 x 16)
@implementation UIImage
+ (UIImage *)systemImageNamed:(NSString *)name {
    if (!name.length) return nil;
    UIImage *img = [UIImage new]; img.size = gTSymbolSize; return img;
}
+ (UIImage *)systemImageNamed:(NSString *)name withConfiguration:(UIImageSymbolConfiguration *)cfg {
    (void)cfg; return [self systemImageNamed:name];
}
- (UIImage *)imageWithRenderingMode:(UIImageRenderingMode)mode { (void)mode; return self; }
@end

@interface UIFont : NSObject
@property (nonatomic) CGFloat pointSize;
+ (UIFont *)systemFontOfSize:(CGFloat)pt;
@end
@implementation UIFont
+ (UIFont *)systemFontOfSize:(CGFloat)pt { UIFont *f = [UIFont new]; f.pointSize = pt; return f; }
@end

@class UIWindow, UIWindowScene, UIEvent;
@interface UIView : NSObject
@property (nonatomic) CGRect frame, bounds;
@property (nonatomic) CGPoint center;
@property (nonatomic) CGAffineTransform transform;
@property (nonatomic) BOOL hidden, clipsToBounds, userInteractionEnabled;
@property (nonatomic) CGFloat alpha;
@property (nonatomic) NSInteger tag;
@property (nonatomic, copy) NSString *accessibilityIdentifier, *accessibilityLabel, *accessibilityHint;
@property (nonatomic, strong) UIColor *tintColor, *backgroundColor;
@property (nonatomic, strong) CALayer *layer;
@property (nonatomic, weak) UIView *superview;
@property (nonatomic, strong) NSMutableArray<UIView *> *mutSubviews;
- (instancetype)initWithFrame:(CGRect)f;
- (UIWindow *)window;
- (NSArray<UIView *> *)subviews;
- (void)addSubview:(UIView *)v;
- (void)bringSubviewToFront:(UIView *)v;
- (void)removeFromSuperview;
- (void)setNeedsLayout;
- (BOOL)isDescendantOfView:(UIView *)v;
- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event;
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event;
- (void)dm_layoutLogoBody;
- (CGPoint)convertPoint:(CGPoint)p toView:(UIView *)v;
- (CGPoint)convertPoint:(CGPoint)p fromView:(UIView *)v;
- (CGRect)convertRect:(CGRect)r toView:(UIView *)v;
- (CGRect)convertRect:(CGRect)r toCoordinateSpace:(id)space;
+ (void)animateWithDuration:(NSTimeInterval)d delay:(NSTimeInterval)dl options:(UIViewAnimationOptions)o animations:(void (^)(void))a completion:(void (^)(BOOL))c;
@end

@interface UISceneSession : NSObject
@property (nonatomic, copy) NSString *role, *persistentIdentifier;
@end
@implementation UISceneSession @end

@interface UIScene : NSObject
@property (nonatomic) NSInteger activationState;
@property (nonatomic, strong) UISceneSession *session;
@property (nonatomic, copy) NSString *_sceneIdentifier;
@end
@implementation UIScene @end

@interface UIWindowScene : UIScene
@property (nonatomic, strong) UIScreen *screen;
@property (nonatomic, strong) NSMutableArray<UIWindow *> *mutWindows;
- (NSArray<UIWindow *> *)windows;
- (NSArray<UIWindow *> *)_allWindows;
@end

@interface UIWindow : UIView
@property (nonatomic, strong) UIScreen *screen;
@property (nonatomic, weak) UIWindowScene *windowScene;
@property (nonatomic) CGFloat windowLevel;
@property (nonatomic, strong) id rootViewController;
@end

@implementation UIWindowScene
- (instancetype)init {
    if ((self = [super init])) {
        _screen = gMainScreen;
        _mutWindows = [NSMutableArray array];
        UISceneSession *ss = [UISceneSession new];
        ss.role = @"UIWindowSceneSessionRoleApplication";
        ss.persistentIdentifier = @"scene-main";
        self.session = ss;
        self._sceneIdentifier = @"sceneID:com.apple.Translate-default";
    }
    return self;
}
- (NSArray<UIWindow *> *)windows {
    NSMutableArray<UIWindow *> *pub = [NSMutableArray array];
    for (UIWindow *w in _mutWindows) {
        if (![NSStringFromClass([w class]) isEqualToString:@"UITextEffectsWindow"]) [pub addObject:w];
    }
    return pub;
}
- (NSArray<UIWindow *> *)_allWindows { return [_mutWindows copy]; }
@end

@interface TBackdropLayer : CALayer
@property (nonatomic, getter=isEnabled) BOOL enabled;
@end
@implementation TBackdropLayer
- (instancetype)init {
    if ((self = [super init])) _enabled = YES;
    return self;
}
@end
@interface UICABackdropLayer : TBackdropLayer @end
@implementation UICABackdropLayer @end

@implementation UIView
+ (Class)layerClass { return [CALayer class]; }
- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super init])) {
        _frame = f;
        _bounds = CGRectMake(0, 0, f.size.width, f.size.height);
        _center = CGPointMake(CGRectGetMidX(f), CGRectGetMidY(f));
        _transform = CGAffineTransformIdentity;
        _userInteractionEnabled = YES;
        _layer = [[[self class] layerClass] layer];
        _layer.opacity = 1.0f;
        _mutSubviews = [NSMutableArray array];
    }
    return self;
}
- (CGFloat)alpha {
    return (CGFloat)_layer.opacity;
}
- (void)setAlpha:(CGFloat)alpha {
    _layer.opacity = (float)alpha;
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
    if (v.superview) {
        [v.superview.mutSubviews removeObject:v];
        [v.layer removeFromSuperlayer];
    }
    v.superview = self;
    [_mutSubviews addObject:v];
    if (v.layer) [_layer addSublayer:v.layer];
}
- (void)bringSubviewToFront:(UIView *)v {
    if (v && [_mutSubviews containsObject:v]) {
        [_mutSubviews removeObject:v];
        [_mutSubviews addObject:v];
    }
}
- (void)removeFromSuperview {
    [self.superview.mutSubviews removeObject:self];
    [self.layer removeFromSuperlayer];
    self.superview = nil;
}
- (void)setNeedsLayout {}
- (BOOL)isDescendantOfView:(UIView *)v {
    for (UIView *cur = self; cur; cur = cur.superview) if (cur == v) return YES;
    return NO;
}
- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
    (void)event;
    return CGRectContainsPoint(self.bounds, point);
}
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    if (self.hidden || !self.userInteractionEnabled || self.alpha <= 0.01) return nil;
    if (![self pointInside:point withEvent:event]) return nil;
    for (UIView *sub in [_mutSubviews reverseObjectEnumerator]) {
        CGPoint sp = [self convertPoint:point toView:sub];
        UIView *hit = [sub hitTest:sp withEvent:event];
        if (hit) return hit;
    }
    return self;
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
@interface UICollectionView : UIScrollView @end
@implementation UICollectionView @end
@interface UIImageView : UIView
@property (nonatomic, strong) UIImage *image;
@property (nonatomic) UIViewContentMode contentMode;
@end
@implementation UIImageView @end
@interface UILabel : UIView @end
@implementation UILabel @end
enum { UIControlEventTouchUpInside = 1 << 6 };
typedef NSUInteger UIControlEvents;
enum { UIButtonTypeCustom = 0 };
typedef NSInteger UIButtonType;
@interface UIControl : UIView
@property (nonatomic, getter=isEnabled) BOOL enabled;
@property (nonatomic) int sentTouchUpInsideCount;
@property (nonatomic, weak) id targetObj;
@property (nonatomic) SEL actionSel;
- (void)addTarget:(id)target action:(SEL)action forControlEvents:(UIControlEvents)controlEvents;
- (void)sendActionsForControlEvents:(UIControlEvents)controlEvents;
@end
@implementation UIControl
- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) _enabled = YES;
    return self;
}
- (void)addTarget:(id)target action:(SEL)action forControlEvents:(UIControlEvents)controlEvents {
    if (controlEvents & UIControlEventTouchUpInside) { _targetObj = target; _actionSel = action; }
}
- (void)sendActionsForControlEvents:(UIControlEvents)controlEvents {
    if (controlEvents & UIControlEventTouchUpInside) {
        _sentTouchUpInsideCount++;
        if (_targetObj && _actionSel && [_targetObj respondsToSelector:_actionSel]) {
            ((void (*)(id, SEL, id))objc_msgSend)(_targetObj, _actionSel, self);
        }
    }
}
@end
@interface UIButton : UIControl
@property (nonatomic) BOOL pointerInteractionEnabled;
+ (instancetype)buttonWithType:(UIButtonType)buttonType;
@end
@implementation UIButton
+ (instancetype)buttonWithType:(UIButtonType)buttonType { (void)buttonType; return [[self alloc] initWithFrame:CGRectZero]; }
@end
@interface DMAXButton : UIButton @end
@implementation DMAXButton @end
@interface IthilOrbView : UIControl @end
@implementation IthilOrbView @end
@interface _UILumaTrackingBackdropView : UIView @end   // (382f: iPadOS 17 and 18's brightness probes in the status bar: they draw nothing)
@implementation _UILumaTrackingBackdropView @end
@interface _UIStatusBarForegroundView : UIView @end
@implementation _UIStatusBarForegroundView @end
@interface UIStatusBarWindow : UIWindow @end
@implementation UIStatusBarWindow @end
@interface UITextEffectsWindow : UIWindow @end
@implementation UITextEffectsWindow @end
@interface UIRemoteKeyboardWindow : UITextEffectsWindow
+ (instancetype)remoteKeyboardWindowForScreen:(UIScreen *)screen create:(BOOL)create;
@end
static UIRemoteKeyboardWindow *gTRemoteKBWin = nil;
@implementation UIRemoteKeyboardWindow
+ (instancetype)remoteKeyboardWindowForScreen:(UIScreen *)screen create:(BOOL)create {
    (void)create;
    return (gTRemoteKBWin && (!screen || !gTRemoteKBWin.screen || gTRemoteKBWin.screen == screen)) ? gTRemoteKBWin : nil;
}
@end
@interface UIInputSetContainerView : UIView @end
@implementation UIInputSetContainerView @end
@interface UIInputSetHostView : UIView @end
@implementation UIInputSetHostView @end
@interface UIKBInputBackdropView : UIView @end
@implementation UIKBInputBackdropView @end
@interface _UIKBCompatInputView : UIView @end
@implementation _UIKBCompatInputView @end
@interface _UIRemoteKeyboardPlaceholderView : UIView @end
@implementation _UIRemoteKeyboardPlaceholderView @end
@interface TUIInputAssistantHostView : UIView @end
@implementation TUIInputAssistantHostView @end
@interface _UIVisualEffectBackdropView : UIView @end
@implementation _UIVisualEffectBackdropView
+ (Class)layerClass { return [UICABackdropLayer class]; }
@end
@interface TUISystemInputAssistantView : UIView
@property (nonatomic, strong) UIView *centerView;
@end
@implementation TUISystemInputAssistantView @end
@interface TUICandidateView : UIView @end
@implementation TUICandidateView @end
@interface _UIButtonBarButton : UIControl @end
@implementation _UIButtonBarButton @end
@interface _UIScenePresentationView : UIView @end
@implementation _UIScenePresentationView @end
@interface _UIKeyboardLayerHostView : UIView @end
@implementation _UIKeyboardLayerHostView @end
@interface SBMedusaHostedKeyboardWindow : UIWindow @end
@implementation SBMedusaHostedKeyboardWindow @end
@interface SBSpotlightTransientOverlayViewController : NSObject @end @implementation SBSpotlightTransientOverlayViewController @end   // (Spotlight's; a call's or an alarm's is another one)
@interface SBTransientOverlayWindow : UIWindow @end
@implementation SBTransientOverlayWindow @end
@interface AerialKeyboardWindow : UIWindow @end
@implementation AerialKeyboardWindow @end
@interface AXPassthroughWindow : UIWindow @end
@implementation AXPassthroughWindow @end

static BOOL gTKBIsMinimized = YES, gTKBInHWMode = YES, gTKBShowingCandidates = NO;
@interface UIKeyboard : NSObject
+ (BOOL)isMinimized;
+ (BOOL)isInHardwareKeyboardMode;
@end
@implementation UIKeyboard
+ (BOOL)isMinimized { return gTKBIsMinimized; }
+ (BOOL)isInHardwareKeyboardMode { return gTKBInHWMode; }
@end
@interface UIKeyboardImpl : UIView
+ (instancetype)activeInstance;
- (BOOL)_isShowingCandidateUIWithAvailableCandidates;
@end
static UIKeyboardImpl *gTKBImpl;
@implementation UIKeyboardImpl
+ (instancetype)activeInstance { return gTKBImpl; }
- (BOOL)_isShowingCandidateUIWithAvailableCandidates { return gTKBShowingCandidates; }
@end

@interface UIApplication : NSObject
@property (nonatomic) long statusBarOrientation;
@property (nonatomic, strong) NSMutableArray<UIScene *> *mutScenes;
+ (UIApplication *)sharedApplication;
- (NSSet<UIScene *> *)connectedScenes;
@end
static UIApplication *gApp;
@implementation UIApplication
+ (UIApplication *)sharedApplication { return gApp; }
- (NSSet<UIScene *> *)connectedScenes { return [NSSet setWithArray:_mutScenes ?: @[]]; }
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
static BOOL gStockBar = NO;
static BOOL DMButtonPointerEffects(void) { return NO; }
static CGRect DMBarRect(UIView *fg, BOOL rtl, CGRect r) {   // (as StatusBar.x's: leading coordinates <-> the view's own, the same turn both ways)
    if (rtl) r.origin.x = fg.bounds.size.width - r.origin.x - r.size.width;
    return r;
}
static CGRect DMBarSnapRect(UIView *fg, BOOL rtl, CGRect r) { return DMBarRect(fg, rtl, r); }
static BOOL MABInSpringBoard(void) { return NO; }
static BOOL gTMABEligible = YES;
static BOOL MABAppProcess(void) { return gTMABEligible; }
static void DMPill16OpenMenuFromButton(UIButton *btn) { (void)btn; }
static void DMPill16TapMicFromButton(UIButton *btn) { (void)btn; }
__attribute__((unused)) static CGFloat DMEffectiveAlpha(UIView *v) {   // (as MSBDBarLook.x's, without an animation running)
    CGFloat a = 1.0;
    for (UIView *x = v; x; x = x.superview) a *= x.hidden ? 0.0 : x.alpha;
    return a;
}
static double gTClock = 1000.0;   // (the time both sides read: it moves only when a check moves it)
#define CACurrentMediaTime() (gTClock)
@interface SBApplication : NSObject
@property (nonatomic, copy) NSString *bundleIdentifier;
@end
@implementation SBApplication
@end
static NSString *gTFront = @"com.example.app";   // (the app in front: whose wide bar it was, 1089)
__attribute__((unused)) static SBApplication *DMActiveApp(void) { SBApplication *a = [SBApplication new]; a.bundleIdentifier = gTFront; return a; }

#include "kbp.inc"
#include "bridge.inc"
static BOOL MSBDBarIsPointerHelper(id v) __attribute__((unused));   // (the pointer's light in the bar: common/BarStatusIcon.h, test-barstatusicon.sh; none here)
static BOOL MSBDBarIsPointerHelper(id v) { (void)v; return NO; }
#include "bar16.inc"
#include "bridge16.inc"

#if defined(HAVE_MAB_PILL16) && defined(HAVE_BAR_PILL16)
#ifdef HAVE_PILL16_PUBLISH   // (after a layout, whichever way out it took, the bar looks at all its copies: -dm_layoutLogo)
#define DMPill16LayoutBar(...) do { (DMPill16LayoutBar)(__VA_ARGS__); DMPill16Publish(); } while (0)
static void TSwitch(BOOL on) { gPill16SwitchOn = on; DMPill16Publish(); }
static void TTick(void) { DMPill16Publish(); }
static BOOL TNamed(void) {
    bool on = false; uint64_t who = 0;
    return MSBDKeyboardPillSwitchUnpack([gNotifyByName[@(kMSBDKeyboardPillSwitchNotify)] unsignedLongLongValue], &on, &who) && who != 0;
}
#else   // (the code before the fix)
static void TSwitch(BOOL on) { DMPill16PublishSwitch(on, YES); }
static void TTick(void) { }
static BOOL TNamed(void) { return gPill16BarHasRoom; }
#endif
static void TSettle(void) { MABPill16Sync(); gTClock += 0.6; MABPill16Sync(); }   // (past the app's short wait for the bar)

// 14k. Exactly one button. Every way the bar's layout can go, with every bar iPadOS can have on screen at once.
enum { TOnScreen, TWindowHidden, TFadedOut, TNoWindow, TFadesLater, TEndsEarly };
// TFadesLater: laid out while shown, then faded out with no layout after it. TEndsEarly: laid out, then every layout ends before the button (no clock).
// icons: where the layout says the status icons start (0: 120 pt before the bar's end; -1: this bar has none).
typedef struct { int where; BOOL tv, locked, match, room; CGFloat width, icons; } TBarSpec;
typedef struct { const char *name; BOOL on, stock; int n; TBarSpec b[3]; } TBarRow;
static const TBarRow kTBarRows[] = {
    { "one bar, it names the app", YES, NO, 1, { { TOnScreen, NO, NO, YES, YES, 1024, 0 } } },
    { "one bar, no room left of the icons", YES, NO, 1, { { TOnScreen, NO, NO, YES, NO, 1024, 0 } } },
    { "one bar, it names another app", YES, NO, 1, { { TOnScreen, NO, NO, NO, YES, 1024, 0 } } },
    { "one bar, locked", YES, NO, 1, { { TOnScreen, NO, YES, YES, YES, 1024, 0 } } },
    { "one bar, its window hidden", YES, NO, 1, { { TWindowHidden, NO, NO, YES, YES, 1024, 0 } } },
    { "one bar, faded out by the app", YES, NO, 1, { { TFadedOut, NO, NO, YES, YES, 1024, 0 } } },
    { "one bar, faded out with no layout after it", YES, NO, 1, { { TFadesLater, NO, NO, YES, YES, 1024, 0 } } },
    { "one bar, its layout ends early (the clock went to the other half)", YES, NO, 1, { { TEndsEarly, NO, NO, YES, YES, 504, 0 } } },
    { "Split View, the halves changed places: the wide bar's layout ends early, no room in the other", YES, NO, 2, { { TOnScreen, NO, NO, YES, NO, 320, 0 }, { TEndsEarly, NO, NO, YES, YES, 504, 0 } } },
    { "one bar, in no window", YES, NO, 1, { { TNoWindow, NO, NO, YES, YES, 1024, 0 } } },
    { "no bar at all", YES, NO, 0, { { 0, NO, NO, NO, NO, 0, 0 } } },
    { "a TV's bar names the app, the iPad's another one", YES, NO, 2, { { TOnScreen, YES, NO, YES, YES, 1920, 0 }, { TOnScreen, NO, NO, NO, YES, 1024, 0 } } },
    { "a TV's bar beside the iPad's, which names the app", YES, NO, 2, { { TOnScreen, YES, NO, NO, YES, 1920, 0 }, { TOnScreen, NO, NO, YES, YES, 1024, 0 } } },
    { "Split View, a bar over each half: room in the wide one", YES, NO, 2, { { TOnScreen, NO, NO, YES, NO, 320, 0 }, { TOnScreen, NO, NO, YES, YES, 504, 0 } } },
    { "Split View swapped: the wide half first", YES, NO, 2, { { TOnScreen, NO, NO, YES, YES, 504, 0 }, { TOnScreen, NO, NO, YES, NO, 320, 0 } } },
    { "Split View, equal halves: room in both", YES, NO, 2, { { TOnScreen, NO, NO, YES, YES, 502, 0 }, { TOnScreen, NO, NO, YES, YES, 502, 0 } } },
    { "Split View, both bars name the other app", YES, NO, 2, { { TOnScreen, NO, NO, NO, YES, 320, 0 }, { TOnScreen, NO, NO, NO, YES, 504, 0 } } },
    { "Split View, only the narrow half's bar names the app, no room there", YES, NO, 2, { { TOnScreen, NO, NO, YES, NO, 320, 0 }, { TOnScreen, NO, NO, NO, YES, 504, 0 } } },
    { "Split View without room, and a whole bar nobody sees that has room", YES, NO, 3, { { TOnScreen, NO, NO, YES, NO, 320, 0 }, { TOnScreen, NO, NO, NO, YES, 504, 0 }, { TWindowHidden, NO, NO, YES, YES, 1024, 0 } } },
    { "Split View with room, and a faded whole bar that names the app", YES, NO, 3, { { TOnScreen, NO, NO, NO, YES, 320, 0 }, { TOnScreen, NO, NO, YES, YES, 504, 0 }, { TFadedOut, NO, NO, YES, YES, 1024, 0 } } },
    { "Split View in landscape: the typing half's bar has no status icons", YES, NO, 2, { { TOnScreen, NO, NO, YES, YES, 592, -1 }, { TEndsEarly, NO, NO, NO, YES, 592, 0 } } },
    { "Split View in landscape: the icons' start is another bar's, beyond this one's end", YES, NO, 3, { { TOnScreen, NO, NO, YES, YES, 592, 875 }, { TOnScreen, NO, NO, NO, YES, 592, 0 }, { TFadedOut, NO, NO, YES, YES, 1194, 0 } } },
    { "an app opening over another: two whole bars", YES, NO, 2, { { TOnScreen, NO, NO, YES, YES, 1024, 0 }, { TOnScreen, NO, NO, YES, YES, 1024, 0 } } },
    { "the switch off", NO, NO, 1, { { TOnScreen, NO, NO, YES, YES, 1024, 0 } } },
    { "the stock status bar", NO, YES, 1, { { TOnScreen, NO, NO, YES, YES, 1024, 0 } } },
};
enum { kTBarRowCount = sizeof(kTBarRows) / sizeof(kTBarRows[0]) };
static NSMutableArray<UIView *> *gTRowBars;
static void TRowBegin(const TBarRow *r) {
    [gCopies removeAllObjects];
    gTRowBars = [NSMutableArray array];
    for (int i = 0; i < r->n; i++) {
        const TBarSpec *s = &r->b[i];
        UIStatusBarWindow *w = [[UIStatusBarWindow alloc] initWithFrame:CGRectMake(0, 0, s->width, 30)];
        UIView *modern = [[UIView alloc] initWithFrame:CGRectMake(0, 0, s->width, 30)];
        _UIStatusBarForegroundView *bar = [[_UIStatusBarForegroundView alloc] initWithFrame:CGRectMake(0, 0, s->width, 30)];
        [bar addSubview:[[UIImageView alloc] initWithFrame:CGRectMake(s->width - 120.0, 8.0, 20.0, 15.0)]];
        [modern addSubview:bar];
        if (s->where != TNoWindow) { [w addSubview:modern]; [gWindows addObject:w]; }
        w.hidden = s->where == TWindowHidden;
        modern.alpha = s->where == TFadedOut ? 0.0 : 1.0;
        [gTRowBars addObject:modern];
        [gCopies addObject:bar];
    }
    gTidyKeyboardPill = r->on; gStockBar = r->stock;
    TSwitch(r->on && !r->stock);
}
static void TRowRound(const TBarRow *r, BOOL backwards, int round) {   // one pass of every bar, the watcher's tick, the app's look; 0.1 s
    for (int j = 0; j < r->n; j++) {
        int i = backwards ? r->n - 1 - j : j;
        const TBarSpec *s = &r->b[i];
        UIView *modern = gTRowBars[i], *bar = modern.subviews.firstObject;
        if (s->where == TFadesLater && round > 0) { modern.alpha = 0.0; continue; }
        if (s->where == TEndsEarly && round > 0) {   // (as -dm_layoutLogo and DMLayoutWithoutClock do it)
            ((UIView *)objc_getAssociatedObject(bar, kPill16KBIconKey)).tag = 0;
            for (NSValue *key in @[[NSValue valueWithPointer:kPill16KBIconKey], [NSValue valueWithPointer:kPill16KBButtonKey], [NSValue valueWithPointer:kPill16MicIconKey], [NSValue valueWithPointer:kPill16MicButtonKey]])
                ((UIView *)objc_getAssociatedObject(bar, key.pointerValue)).hidden = YES;
            TTick();
            continue;
        }
        DMPill16SyncState();
        DMPill16LayoutBar(bar, NO, s->locked, s->tv, 30.0, 15.0, 13.0, 1.0, s->icons < 0.0 ? 0.0 : s->icons > 0.0 ? s->icons : s->width - 120.0, s->room ? 60.0 : s->width - 130.0, s->match && gPill16Active);
    }
    TTick();
    MABPill16Sync();
    gTClock += 0.1;
}
static int TRowButtons(const TBarRow *r, UIView *appsOwn, NSString **what) {   // the buttons a person sees
    int n = appsOwn.layer.opacity > 0.5f ? 1 : 0;
    NSMutableString *o = [NSMutableString stringWithFormat:@"the app's own %@", n ? @"shown" : @"hidden"];
    for (int i = 0; i < r->n; i++) {
        UIView *kb = objc_getAssociatedObject(gTRowBars[i].subviews.firstObject, kPill16KBIconKey);
        BOOL seen = kb && kb.window && !kb.window.hidden && DMEffectiveAlpha(kb) > 0.5 && CGRectContainsRect(kb.superview.bounds, kb.frame);   // (beyond the bar's end nobody sees it)
        if (seen) n++;
        [o appendFormat:@", bar %d %@", i + 1, seen ? @"draws one" : @"none"];
    }
    if (what) *what = o;
    return n;
}
#endif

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
#ifdef MSBD_KEYBOARD_PILL_PLACE_RULE
    memset(&gPillPlace, 0, sizeof gPillPlace); gPillPlaceWidth = 0.0;
#endif
    gTFront = @"com.example.app";
#ifdef HAVE_PILL_MENU_STATE
    gPillMenuOpen = NO; gPillMenuPid = 0; gPillLastPublishedPos = 0ULL;
#endif
    gStatusBarWin = nil;
    gTRemoteKBWin = nil;
    gStockBar = NO;
    gTKBIsMinimized = YES; gTKBInHWMode = YES; gTKBShowingCandidates = NO;
    gTMABEligible = YES;
    gTSymbolSize = CGSizeMake(16.0, 14.0);
    [gApp.mutScenes removeAllObjects];
    [gCopies removeAllObjects];
    [gWindows removeAllObjects];
    if (gNotifyByName) {
        for (NSString *k in [gNotifyByName allKeys]) gNotifyByName[k] = @0ULL;
    }
#ifdef HAVE_BAR_PILL16
    gPill16SwitchTok = -1; gPill16StateTok = -1;
    gPill16LastPublishedSwitch = UINT64_MAX;
#ifdef HAVE_PILL16_PUBLISH
    gPill16SwitchOn = NO;
#else
    gPill16BarHasRoom = YES;
#endif
    gPill16Active = NO; gPill16HasMic = NO; gPill16Dictating = NO;
    gPill16Pid = 0; gPill16SceneHash = 0;
    DMPill16SetNotches(0, NULL, NULL);
#endif
#ifdef HAVE_MAB_PILL16
    gMABPill16SwitchTok = -1; gMABPill16StateTok = -1;
    gMABPill16LastPublished = 0ULL;
#endif
}

int main(void) {
    @autoreleasepool {
        gMainScreen = [UIScreen new];
        gApp = [UIApplication new];
        gApp.mutScenes = [NSMutableArray array];
        gTKBImpl = [[UIKeyboardImpl alloc] initWithFrame:CGRectZero];
        gWindows = [NSMutableArray array];
        gCopies = [NSHashTable weakObjectsHashTable];
        gNotifyByName = [NSMutableDictionary dictionary];
        gNotifyNameByTok = [NSMutableDictionary dictionary];
        const CGFloat scale = 0.52;
        Check(objc_getClass("CAFilter") != NULL, @"QuartzCore provides CAFilter for colorMatrix verification");

        // 0. pure KeyboardPillRule.h boundary checks (15-18 offered & ON by default, 15 window move, 16-18 app-side bridge)
#ifdef MSBD_KEYBOARD_PILL_RULE_V3
        Check(!MSBDKeyboardPillOS(-1) && !MSBDKeyboardPillOS(0) && !MSBDKeyboardPillOS(14)
              && MSBDKeyboardPillOS(15) && MSBDKeyboardPillOS(16) && MSBDKeyboardPillOS(17) && MSBDKeyboardPillOS(18) && !MSBDKeyboardPillOS(19),
              @"KeyboardPillRule: MSBDKeyboardPillOS is true across iPadOS 15-18 and false outside 15-18");
        Check(MSBDKeyboardPillWindowMoveOS(15) && !MSBDKeyboardPillWindowMoveOS(14)
              && !MSBDKeyboardPillWindowMoveOS(16) && !MSBDKeyboardPillWindowMoveOS(17) && !MSBDKeyboardPillWindowMoveOS(18),
              @"KeyboardPillRule: MSBDKeyboardPillWindowMoveOS restricts SpringBoard hosted-window move to iPadOS 15");
        Check(!MSBDKeyboardPillAppBridgeOS(14) && !MSBDKeyboardPillAppBridgeOS(15)
              && MSBDKeyboardPillAppBridgeOS(16) && MSBDKeyboardPillAppBridgeOS(17) && MSBDKeyboardPillAppBridgeOS(18) && !MSBDKeyboardPillAppBridgeOS(19),
              @"KeyboardPillRule: MSBDKeyboardPillAppBridgeOS enables app-side pill move on iPadOS 16-18");
        Check(MSBDKeyboardPillOn(true, 15) && MSBDKeyboardPillOn(true, 16) && MSBDKeyboardPillOn(true, 17) && MSBDKeyboardPillOn(true, 18)
              && !MSBDKeyboardPillOn(false, 15) && !MSBDKeyboardPillOn(false, 16) && !MSBDKeyboardPillOn(false, 17) && !MSBDKeyboardPillOn(false, 18)
              && !MSBDKeyboardPillOn(true, 14) && !MSBDKeyboardPillOn(true, 19),
              @"KeyboardPillRule: MSBDKeyboardPillOn honors stored switch across iPadOS 15-18");
#else
        Check(NO, @"KeyboardPillRule V3 functions (15-18 OS gates, 16+ state packing & bar layout) present");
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

        // 8. tidyKeyboardPill pref read (MSBDCoreInit.x DMLoadPrefs): ON by default across 15-18, stored OFF respected
        {
            TReset();
            for (long major = 15; major <= 18; major++) {
                gOSMajor = major;
                gPrefSet = NO; TLoadTidy();
                Check(gTidyKeyboardPill, [NSString stringWithFormat:@"iPadOS %ld, switch never set: on by default", major]);
                gPrefSet = YES; gPrefBool = NO; TLoadTidy();
                Check(!gTidyKeyboardPill, [NSString stringWithFormat:@"iPadOS %ld, switch stored off: off (respected)", major]);
                gPrefSet = YES; gPrefBool = YES; TLoadTidy();
                Check(gTidyKeyboardPill, [NSString stringWithFormat:@"iPadOS %ld, switch stored on: on", major]);
            }
            const long outOS1[2] = {14, 19};
            for (size_t mi = 0; mi < 2; mi++) {
                long major = outOS1[mi];
                gOSMajor = major;
                gPrefSet = NO; TLoadTidy();
                Check(!gTidyKeyboardPill, [NSString stringWithFormat:@"iPadOS %ld (unsupported): off", major]);
            }
        }

        // 9. Status Bar page filter (MSBRootListController.m -specifiers): row stays across 15-18, leaves outside 15-18
        {
            PSSpecifier *grp = [PSSpecifier new]; grp.identifier = kMSBDKeyboardPillGroupID;
            PSSpecifier *row = [PSSpecifier new]; row.props = @{@"key": kMSBDKeyboardPillKey};
            PSSpecifier *other = [PSSpecifier new]; other.identifier = @"OTHER_ROW";
            TController *c = [TController new];
            TReset(); gRootPage = YES;
            for (long major = 15; major <= 18; major++) {
                gOSMajor = major;
                c->_specifiers = [@[grp, row, other] mutableCopy]; [c t_filter];
                Check(c->_specifiers.count == 3,
                      [NSString stringWithFormat:@"Status Bar page on iPadOS %ld: Keyboard group and switch stay", major]);
            }
            const long outOS2[2] = {14, 19};
            for (size_t mi = 0; mi < 2; mi++) {
                long major = outOS2[mi];
                gOSMajor = major;
                c->_specifiers = [@[grp, row, other] mutableCopy]; [c t_filter];
                Check(c->_specifiers.count == 1 && c->_specifiers.firstObject == other,
                      [NSString stringWithFormat:@"Status Bar page on iPadOS %ld: Keyboard group and switch leave, other rows stay", major]);
            }
            gOSMajor = 14;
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

            // Switch to Spotlight small pill (remote 0) -> moves into status bar (after half a second without a bar, 1089)
            gRemoteReturn = 0.0; gTFront = @"com.example.other";
            DMPlaceKeyboardPill();
            gTClock += 0.6; DMPlaceKeyboardPill();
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

        // 10b. (1089) The button's place goes by a time, not by one look: rhythms through the whole tick, in Aerial's keyboard window. A terminal
        //      (Esc, Ctrl and the arrows in the bar) has it wide with gaps, iPadOS opens the small button for 3 s by itself, the menu titles leave
        //      no room for a look: the keyboard window flew down and up again each time, a bar flashing above the Dock.
        {
            TReset();
            gMainScreen.bounds = CGRectMake(0, 0, 1194, 834);
            gDMBarSize = MSBDMenuBarMedium; gStatusIconsLeft = 798.5; gTFront = @"com.example.terminal";
            AerialKeyboardWindow *aer = [[AerialKeyboardWindow alloc] initWithFrame:CGRectMake(0, 0, 1194, 834)];
            _UIScenePresentationView *ap = [[_UIScenePresentationView alloc] initWithFrame:CGRectMake(0, 0, 834, 1194)];
            [aer addSubview:ap];
            [gWindows addObject:aer];
            BOOL (^low)(void) = ^BOOL { return SameTransform(CATransform3DGetAffineTransform(aer.layer.sublayerTransform), CGAffineTransformIdentity); };
            void (^looks)(int, CGFloat) = ^(int n, CGFloat h) { for (int i = 0; i < n; i++) { gRemoteReturn = h; gTClock += 0.2; DMPlaceKeyboardPill(); } };
            looks(1, 0.0);
            Check(!low() && ap.layer.mask != nil, @"1089: the small button alone stands in the menu bar from the first look");

            [aer.layer removeAllAnimations];
            looks(1, 69.0);
            Check(low() && ap.layer.mask == nil && ap.layer.filters == nil, @"1089: a wide bar comes: the keyboard window is back in its place at that look, nothing cut out");
            Check([aer.layer animationForKey:@"msbd-pill-move"] == nil, @"1089: ... and stands there at once (no flight down from the menu bar)");

            int flights = 0; BOOL was = YES;
            for (int i = 0; i < 100; i++) { looks(1, i % 25 < 15 ? 69.0 : 0.0); if (low() != was) { flights++; was = low(); } }
            Check(flights == 0, [NSString stringWithFormat:@"1089: 20 s of a bar open for 3 s and away for 2 s: %d flights (want 0)", flights]);
            flights = 0; looks(1, 69.0); was = low();
            for (int i = 0; i < 100; i++) { looks(1, i % 2 ? 69.0 : 0.0); if (low() != was) { flights++; was = low(); } }
            Check(flights == 0, [NSString stringWithFormat:@"1089: 20 s of a bar there and gone at every look: %d flights (want 0)", flights]);

            looks(1, 69.0); looks(23, 0.0);
            Check(low(), @"1089: the same app, 4.6 s without a bar: still at the bottom");
            looks(5, 0.0);
            Check(!low(), @"1089: the same app, 5.6 s without a bar: in the menu bar again");
            looks(1, 69.0); gTFront = @"com.example.other"; looks(4, 0.0);
            Check(!low(), @"1089: another app in front after a wide bar: in the menu bar within 0.8 s");

            gNotifyByName[@(kMSBDKeyboardPillMenuNotify)] = @0ULL;
            gTFront = @"com.example.terminal"; looks(1, 69.0); looks(2, 0.0);
            gNotifyByName[@(kMSBDKeyboardPillMenuNotify)] = @(MSBDKeyboardPillMenuPack(true, (int)getpid()));
            looks(50, 0.0);
            Check(low(), @"1089: the button's menu is open at the bottom for 10 s: the button stays there with it");
            gNotifyByName[@(kMSBDKeyboardPillMenuNotify)] = @0ULL;
            looks(28, 0.0);
            Check(!low(), @"1089: ... and goes back once the menu has been closed for a while");

            CGFloat icons = gStatusIconsLeft;
            flights = 0; was = low();
            for (int i = 0; i < 30; i++) { gStatusIconsLeft = i % 10 == 5 ? 50.0 : icons; looks(1, 0.0); if (low() != was) { flights++; was = low(); } }
            Check(flights == 0, [NSString stringWithFormat:@"1089: no room in the menu bar for one look, three times: %d flights (want 0)", flights]);
            gStatusIconsLeft = 50.0; looks(5, 0.0);
            Check(low(), @"1089: no room for a second: at the bottom");
            gStatusIconsLeft = icons; looks(1, 0.0);
            Check(!low(), @"1089: room again: in the menu bar");

            // (1117, 7) the keyboard taken off, and attached again in an app whose titles leave no room: the button must not go up to its old place over them
            for (int inOld = 1; inOld >= 0; inOld--) {   // (taken off with the app that has room in front, or with the other one)
                gStatusIconsLeft = icons; looks(3, 0.0); BOOL up = !low();
                if (!inOld) gStatusIconsLeft = 50.0;
                gHardware = NO; looks(1, 0.0); BOOL off = low();
                gStatusIconsLeft = 50.0; looks(4, 0.0);
                gHardware = YES; int over = 0;
                for (int i = 0; i < 10; i++) { looks(1, 0.0); if (!low()) over++; }
                Check(up && off && over == 0, [NSString stringWithFormat:@"a keyboard attached again where the titles leave no room (taken off %s): %d looks over them (want 0)", inOld ? "in an app that has room" : "there", over]);
            }
            gStatusIconsLeft = icons; looks(1, 0.0);
            Check(!low(), @"... and room again: in the menu bar");

            looks(1, 69.0); looks(1, 0.0);
            gTidyKeyboardPill = NO; looks(1, 0.0); gTidyKeyboardPill = YES; looks(1, 0.0);
            Check(!low(), @"1089: the switch turned off and on again: in the menu bar at once, no wait left over");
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
            gTClock += 0.6; DMPlaceKeyboardPill();   // (no room for good, not for one look: 1089)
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
            Check(med.windowLevel < spotOverlay.windowLevel, [NSString stringWithFormat:@"701: a call, an alarm or a question of Shortcuts (1057.2): the moved keyboard pill stays under it (%.1f)", med.windowLevel]);
            [gWindows removeObject:spotOverlay];
            spotOverlay.rootViewController = [SBSpotlightTransientOverlayViewController new];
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

            // (1089) The button is at the bottom (no place told): its menu stays where iPadOS opens it, but SpringBoard hears of it and leaves the button there
            gNotifyByName[@(kMSBDKeyboardPillPosNotify)] = @0ULL;
            [rkw addSubview:kbContainer];
            movedMenu = stockMenu;
            BOOL lowTouched = MABPillAdjustMenu(kbContainer, nil, &movedMenu, &movedAnchor);
            int lowPid = 0;
            BOOL lowOpen = MSBDKeyboardPillMenuUnpack([gNotifyByName[@(kMSBDKeyboardPillMenuNotify)] unsignedLongLongValue], &lowPid);
            Check(!lowTouched && CGRectEqualToRect(movedMenu, stockMenu) && lowOpen && lowPid == (int)getpid(),
                  @"1089 (MacAppBridge): the menu of the button at the bottom is not moved, and SpringBoard is told that it is open");
            [kbContainer removeFromSuperview];
            MABPillContainerDidMove(kbContainer);
            Check([gNotifyByName[@(kMSBDKeyboardPillMenuNotify)] unsignedLongLongValue] == 0, @"1089 (MacAppBridge): ... and that it has closed");
#else
            Check(NO, @"382d Defect 3 (MacAppBridge): pill context menu arbiter and dismissal lifecycle present in appbridge/AppBridge.x");
#endif
        }

        // 14. iPadOS 16-18 idle rest in DMPlaceKeyboardPill + end-to-end app-side & SpringBoard status-bar move:
        //     - 0 Hz idle on 16-18 even with gTidyKeyboardPill=YES and HWKB attached;
        //     - HWKB and minimized SWKB move into status bar across 16, 17, 18;
        //     - GH #28 strict zero-layout-change guarantee (frame, bounds, hidden, alpha, and child UICollectionView geometry 100% untouched;
        //       Pinyin active candidate UI restores layer.opacity = 1.0f without status-bar flicker, then re-fades on commit);
        //     - Full on-screen SWKB left 100% untouched;
        //     - Custom inputAccessoryView (_UIKBCompatInputView) left visible and interactive while assistant bar hit-testing passes through;
        //     - Status-bar neighbour spacing (8*k), 5-pass layout idempotency (0.000 pt drift), cramped title fallback (the bar shows none: the app un-fades its own),
        //       cross-app notify ownership safety, and dead-PID self-heal.
        {
            for (long major = 16; major <= 18; major++) {
                TReset(); gOSMajor = major; gTidyKeyboardPill = YES; gHardware = YES; gWindowWork = NO;
                DMPlaceKeyboardPill();
                Check(gAllWinCalls == 0 && gHWCalls == 0,
                      [NSString stringWithFormat:@"iPadOS %ld: DMPlaceKeyboardPill rests with 0 window walks and 0 HWKB checks when no engine window is open", major]);
            }

#if defined(MSBD_KEYBOARD_PILL_RULE_V3) && defined(HAVE_MAB_PILL16) && defined(HAVE_BAR_PILL16)
            // Pure-C V3 rule checks
            {
#ifdef HAVE_PILL16_PUBLISH
                bool sw = false;
                uint64_t who = 0, big = MSBDKeyboardPill16Who(0xFFFFFF, 0x3FFFFFu), one = MSBDKeyboardPill16Who(4321, 77u);
                Check(MSBDKeyboardPillSwitchUnpack(MSBDKeyboardPillSwitchPack(true, big), &sw, &who) && sw && who == big
                      && MSBDKeyboardPillSwitchUnpack(MSBDKeyboardPillSwitchPack(true, one), &sw, &who) && sw && who == one
                      && one != MSBDKeyboardPill16Who(4321, 78u) && one != MSBDKeyboardPill16Who(4322, 77u),
                      @"KeyboardPillRule: the bar's word names one app's one window (largest pid and scene hash too)");
                Check(MSBDKeyboardPillSwitchUnpack(MSBDKeyboardPillSwitchPack(true, 0), &sw, &who) && sw && who == 0
                      && MSBDKeyboardPill16Who(0, 77u) == 0 && MSBDKeyboardPill16Who(-5, 77u) == 0 && MSBDKeyboardPill16Who(0x1000000, 77u) == 0,
                      @"KeyboardPillRule: the switch on, nobody named; a process id that is none names nobody");
                Check(!MSBDKeyboardPillSwitchUnpack(MSBDKeyboardPillSwitchPack(false, one), &sw, &who) && !sw && who == 0
                      && !MSBDKeyboardPillSwitchUnpack(0x4B36ULL << 48 | 3ULL, &sw, &who),
                      @"KeyboardPillRule: the switch off names nobody (safe mode / stock bar / switch off), and another word is not this one");
                double miss = 0.0;
                Check(MSBDKeyboardPill16OursOrSoon(true, false, 10.0, &miss) && MSBDKeyboardPill16OursOrSoon(true, false, 10.4, &miss)
                      && !MSBDKeyboardPill16OursOrSoon(true, false, 10.6, &miss) && !MSBDKeyboardPill16OursOrSoon(true, false, 99.0, &miss)
                      && MSBDKeyboardPill16OursOrSoon(true, true, 99.1, &miss) && miss == 0.0 && MSBDKeyboardPill16OursOrSoon(true, true, 200.0, &miss)
                      && MSBDKeyboardPill16OursOrSoon(true, false, 200.1, &miss) && !MSBDKeyboardPill16OursOrSoon(true, false, 200.7, &miss)
                      && !MSBDKeyboardPill16OursOrSoon(false, true, 201.0, &miss) && miss == 0.0,
                      @"KeyboardPillRule: the app waits half a second for the bar, from the moment ours went missing, then gives its own back");
#endif

                int upid = 0; uint32_t ush = 0; bool umic = false, udict = false;
                uint32_t sh = MSBDKeyboardPill16SceneHash("sceneID:com.apple.Translate-default");
                uint64_t w16 = MSBDKeyboardPill16Pack(true, 12345, sh, true, false);
                Check(sh != 0 && MSBDKeyboardPill16Unpack(w16, &upid, &ush, &umic, &udict)
                      && upid == 12345 && ush == sh && umic && !udict,
                      @"KeyboardPillRule: MSBDKeyboardPill16Pack/Unpack round-trips pid, 22-bit sceneHash, hasMic, dictating");
                Check(MSBDKeyboardPill16Pack(false, 12345, sh, true, false) == 0ULL && !MSBDKeyboardPill16Unpack(0ULL, &upid, &ush, &umic, &udict),
                      @"KeyboardPillRule: MSBDKeyboardPill16Unpack rejects inactive or untagged words");

                uint64_t actAsk = MSBDKeyboardPillActWord(MSBDKeyboardPillActAskMenu, 0);
                uint64_t actLeaf = MSBDKeyboardPillActWord(MSBDKeyboardPillActPerformLeaf, 7);
                uint64_t actMic = MSBDKeyboardPillActWord(MSBDKeyboardPillActTapMic, 0);
                Check(MSBDKeyboardPillActKind(actAsk) == MSBDKeyboardPillActAskMenu
                      && MSBDKeyboardPillActKind(actLeaf) == MSBDKeyboardPillActPerformLeaf && MSBDKeyboardPillActArg(actLeaf) == 7u
                      && MSBDKeyboardPillActKind(actMic) == MSBDKeyboardPillActTapMic,
                      @"KeyboardPillRule: MSBDKeyboardPillActWord round-trips AskMenu, PerformLeaf(idx), and TapMic");

                double kbx = 0, micx = 0;
                Check(MSBDKeyboardPill16BarLayout(764.0, 303.5, 1.0, 22.0, 14.0, true, &kbx, &micx)
                      && Near(micx + 14.0, 764.0 - 8.0) && Near(kbx + 22.0, micx - 8.0),
                      @"KeyboardPillRule: MSBDKeyboardPill16BarLayout places kb and mic with exact 8*k gaps");
                Check(MSBDKeyboardPill16BarLayout(764.0, 303.5, 1.0, 22.0, 14.0, false, &kbx, &micx)
                      && Near(kbx + 22.0, 764.0 - 8.0),
                      @"KeyboardPillRule: MSBDKeyboardPill16BarLayout places kb alone 8*k left of neighbour when Dictation is off");
                Check(!MSBDKeyboardPill16BarLayout(764.0, 730.0, 1.0, 22.0, 14.0, true, &kbx, &micx),
                      @"KeyboardPillRule: MSBDKeyboardPill16BarLayout returns false when menu titles leave < 8*k room");
#ifdef kMSBDKeyboardPill16MaxViews
                {   // 382f: beside the icons. Only a drawn view in the buttons' own place moves them (1024 pt bar, k 1.25: gap 10, keyboard 24, mic 16)
                    double vx = 0, vm = 0;
                    double farLo[1] = { 504.0 }, farHi[1] = { 520.0 };
                    Check(MSBDKeyboardPill16BarLayoutClear(642.0, 322.0, 1.25, 24.0, 16.0, false, 0, NULL, NULL, 1, farLo, farHi, &vx, &vm) && Near(vx, 608.0),
                          [NSString stringWithFormat:@"KeyboardPillRule 382f: a view at the bar's middle (504..520) leaves the keyboard icon one gap left of the icons' start 642 (got %.1f, want 608.0)", vx]);
                    Check(MSBDKeyboardPill16BarLayoutClear(642.0, 322.0, 1.25, 24.0, 16.0, true, 0, NULL, NULL, 1, farLo, farHi, &vx, &vm) && Near(vm, 616.0) && Near(vx, 582.0),
                          [NSString stringWithFormat:@"KeyboardPillRule 382f: with the dictation button the mic is one gap left of the icons, the keyboard one gap left of the mic (got kb %.1f mic %.1f, want 582.0 / 616.0)", vx, vm]);
                    double inLo[1] = { 600.0 }, inHi[1] = { 620.0 };
                    Check(MSBDKeyboardPill16BarLayoutClear(642.0, 322.0, 1.25, 24.0, 16.0, false, 0, NULL, NULL, 1, inLo, inHi, &vx, &vm) && Near(vx, 566.0),
                          [NSString stringWithFormat:@"KeyboardPillRule 382f: a drawn view in the buttons' place (600..620) moves the keyboard icon one gap left of it (got %.1f, want 566.0)", vx]);
                    double edgeLo[1] = { 580.0 }, edgeHi[1] = { 598.0 };
                    Check(MSBDKeyboardPill16BarLayoutClear(642.0, 322.0, 1.25, 24.0, 16.0, false, 0, NULL, NULL, 1, edgeLo, edgeHi, &vx, &vm) && Near(vx, 608.0),
                          [NSString stringWithFormat:@"KeyboardPillRule 382f: a view that ends one gap before the keyboard icon is not in its place (got %.1f, want 608.0)", vx]);
                    double chainLo[2] = { 600.0, 560.0 }, chainHi[2] = { 620.0, 575.0 };
                    Check(MSBDKeyboardPill16BarLayoutClear(642.0, 322.0, 1.25, 24.0, 16.0, false, 0, NULL, NULL, 2, chainLo, chainHi, &vx, &vm) && Near(vx, 526.0),
                          [NSString stringWithFormat:@"KeyboardPillRule 382f: two views in a row in the buttons' place: left of both (got %.1f, want 526.0)", vx]);
                    double zLo[1] = { 456.0 }, zHi[1] = { 568.0 };
                    Check(MSBDKeyboardPill16BarLayoutClear(642.0, 302.0, 1.25, 24.0, 16.0, false, 1, zLo, zHi, 1, farLo, farHi, &vx, &vm) && Near(vx, 608.0),
                          [NSString stringWithFormat:@"KeyboardPillRule 382f: full screen with room between the dots' zone (456..568) and the icons: between them, beside the icons (got %.1f, want 608.0)", vx]);
                    double pLo[1] = { 596.0 }, pHi[1] = { 620.0 };
                    Check(MSBDKeyboardPill16BarLayoutClear(642.0, 302.0, 1.25, 24.0, 16.0, false, 1, zLo, zHi, 1, pLo, pHi, &vx, &vm) && Near(vx, 427.0),
                          [NSString stringWithFormat:@"KeyboardPillRule 382f: a view that leaves no room before the dots' zone: to the zone's other side (got %.1f, want 427.0)", vx]);
                    Check(!MSBDKeyboardPill16BarLayoutClear(642.0, 600.0, 1.25, 24.0, 16.0, false, 0, NULL, NULL, 1, farLo, farHi, &vx, &vm)
                          && !MSBDKeyboardPill16BarLayoutClear(0.0, 322.0, 1.25, 24.0, 16.0, false, 0, NULL, NULL, 0, NULL, NULL, &vx, &vm),
                          @"KeyboardPillRule 382f: no place when the titles end less than a gap before it, or the icons' start is not known");
                    double manyLo[40], manyHi[40];
                    for (int i = 0; i < 40; i++) { manyLo[i] = 400.0 + i; manyHi[i] = 402.0 + i; }
                    double nx = 0, nm = 0;
                    Check(MSBDKeyboardPill16BarLayoutClear(642.0, 322.0, 1.25, 24.0, 16.0, false, 0, NULL, NULL, 40, manyLo, manyHi, &vx, &vm) && Near(vx, 608.0)
                          && MSBDKeyboardPill16BarLayoutClear(642.0, 322.0, 1.25, 24.0, 16.0, false, -3, NULL, NULL, 5, NULL, NULL, &vx, &vm) && Near(vx, 608.0)
                          && MSBDKeyboardPill16BarLayoutNotched(426.0, 247.0, 1.25, 16.0, 16.0, true, 1, (double[]){ 330.5 }, (double[]){ 437.5 }, &nx, &nm)
                          && MSBDKeyboardPill16BarLayoutClear(426.0, 247.0, 1.25, 16.0, 16.0, true, 1, (double[]){ 330.5 }, (double[]){ 437.5 }, 0, NULL, NULL, &vx, &vm)
                          && Near(nx, vx) && Near(nm, vm) && Near(vx, 283.5),
                          @"KeyboardPillRule 382f: more views than the rule looks at, missing lists and the dots-only form all place safely (768 pt: 283.5)");
                }
#else
                Check(NO, @"KeyboardPillRule 382f: MSBDKeyboardPill16BarLayoutClear (the buttons beside the icons) is present");
#endif
            }

            // End-to-end across iPadOS 16, 17, 18 (real cut MacAppBridge + MacStatusBarCore functions)
            for (long major = 16; major <= 18; major++) {
                TReset();
                gOSMajor = major;
                CGFloat asstH = (major == 18) ? 69.0 : 55.0;
                gMainScreen.bounds = CGRectMake(0, 0, 1194, 834);

                TSwitch(YES);

                // Build client app scene + UITextEffectsWindow + UIInputSetHostView matching measured iPadOS 16-18 client hierarchy
                UIWindowScene *ws = [UIWindowScene new];
                ws.activationState = 0;   // UISceneActivationStateForegroundActive
                [gApp.mutScenes addObject:ws];

                UIWindow *appMainWin = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 799, 750)];
                appMainWin.windowScene = ws;
                [ws.mutWindows addObject:appMainWin];
                UITextEffectsWindow *tew = [[UITextEffectsWindow alloc] initWithFrame:CGRectMake(0, 0, 799, 750)];
                tew.windowScene = ws;
                [ws.mutWindows addObject:tew];
                Check(![ws.windows containsObject:tew] && [[ws _allWindows] containsObject:tew],
                      [NSString stringWithFormat:@"iPadOS %ld: mock UIWindowScene omits internal UITextEffectsWindow from public .windows (matching UIKit)", major]);
                UIInputSetContainerView *cont = [[UIInputSetContainerView alloc] initWithFrame:CGRectMake(0, 0, 799, 750)];
                [tew addSubview:cont];
                UIInputSetHostView *host = [[UIInputSetHostView alloc] initWithFrame:CGRectMake(0, 750.0 - asstH, 799, asstH + 340.0)];
                [cont addSubview:host];

                UIKBInputBackdropView *asstBackdrop = [[UIKBInputBackdropView alloc] initWithFrame:CGRectMake(0, 0, 799, asstH)];
                TUIInputAssistantHostView *tuiHost = [[TUIInputAssistantHostView alloc] initWithFrame:CGRectMake(0, 0, 799, asstH + 340.0)];
                UIView *tuiCapsule = [[UIView alloc] initWithFrame:CGRectMake(666, 2.5, 117, 50)];
                _UIVisualEffectBackdropView *tuiBackdropView = [[_UIVisualEffectBackdropView alloc] initWithFrame:CGRectMake(0, 0, 117, 50)];
                UICABackdropLayer *tuiBackdropLayer = (UICABackdropLayer *)tuiBackdropView.layer;
                [tuiCapsule addSubview:tuiBackdropView];
                [tuiHost addSubview:tuiCapsule];

                // Off-bottom minimized keyboard view (alpha 0, below window bottom, just like real UIKit)
                _UIKBCompatInputView *offKB = [[_UIKBCompatInputView alloc] initWithFrame:CGRectMake(0, asstH, 799, 340)];
                offKB.alpha = 0.0;

                TUISystemInputAssistantView *asst = [[TUISystemInputAssistantView alloc] initWithFrame:CGRectMake(0, 0, 799, asstH)];
                // Embedded Pinyin candidate view + UICollectionView to prove zero geometry mutation (GitHub #28)
                TUICandidateView *candView = [[TUICandidateView alloc] initWithFrame:CGRectMake(80, 4, 520, 44)];
                candView.hidden = YES;
                UICollectionView *candCV = [[UICollectionView alloc] initWithFrame:CGRectMake(0, 0, 520, 44)];
                [candView addSubview:candCV];
                asst.centerView = candView;
                [asst addSubview:candView];

                _UIButtonBarButton *kbBtn = [[_UIButtonBarButton alloc] initWithFrame:CGRectMake(680, 4, 42, 42)];
                kbBtn.accessibilityIdentifier = @"Keyboard";
                _UIButtonBarButton *micBtn = [[_UIButtonBarButton alloc] initWithFrame:CGRectMake(728, 4, 42, 42)];
                micBtn.accessibilityIdentifier = @"assistantDictation";
                [asst addSubview:kbBtn];
                [asst addSubview:micBtn];

                [host addSubview:asstBackdrop];
                [host addSubview:tuiHost];
                [host addSubview:offKB];
                [host addSubview:asst];

                CGRect origAsstFrame = asst.frame, origAsstBounds = asst.bounds;
                CGRect origCVFrame = candCV.frame, origCVBounds = candCV.bounds;

                // 14a. HWKB attached (isMinimized=YES, isInHWMode=YES): suppresses layer.opacity to 0 and disables UICABackdropLayer across
                //      repeated sync passes (matching real UIKit where -[UIView alpha] reads self.layer.opacity), zero geometry change, publishes kbpill16
                gTKBIsMinimized = YES; gTKBInHWMode = YES; gTKBShowingCandidates = NO;
                MABPill16Sync();
                MABPill16Sync();
                MABPill16Sync();
                Check(asst.layer.opacity == 0.0f && tuiHost.layer.opacity == 0.0f && asstBackdrop.layer.opacity == 0.0f && !tuiBackdropLayer.isEnabled,
                      [NSString stringWithFormat:@"iPadOS %ld (HWKB): assistant bar, capsule host, backdrop layer, and UICABackdropLayer remain suppressed across repeated syncs", major]);
                Check(CGRectEqualToRect(asst.frame, origAsstFrame) && CGRectEqualToRect(asst.bounds, origAsstBounds)
                      && !asst.hidden && Near(MABPill16EffectiveAlpha(asst), 1.0)
                      && CGRectEqualToRect(candCV.frame, origCVFrame) && CGRectEqualToRect(candCV.bounds, origCVBounds) && !candCV.hidden && Near(candCV.alpha, 1.0),
                      [NSString stringWithFormat:@"iPadOS %ld (GH #28 guarantee): assistant view & child UICollectionView frame/bounds/hidden/opacity 100%% untouched", major]);
                // UIKit animation calling setAlpha:1.0 while suppressed must NOT flash layer.opacity back to 1.0
                asst.alpha = 1.0;
                MABPill16ApplyAlphaAfterOrig(asst, 1.0);
                Check(asst.layer.opacity == 0.0f && Near(MABPill16EffectiveAlpha(asst), 1.0),
                      [NSString stringWithFormat:@"iPadOS %ld: UIKit setAlpha:1.0 during animation keeps layer.opacity=0 while preserving saved effective alpha 1.0", major]);
                // Hit-test passthrough: touch on suppressed bottom-right pill (whether UIKit returns host or kbBtn) returns nil (passes through to app below)
                UIView *rawHit = [host hitTest:CGPointMake(700, 20) withEvent:nil];
                Check(MABPill16FilterHostHit(host, rawHit) == nil && MABPill16FilterHostHit(host, kbBtn) == nil,
                      [NSString stringWithFormat:@"iPadOS %ld: hitTest on suppressed bottom-right pill passes straight through to app content", major]);

                // 14b. Custom inputAccessoryView inside UIInputSetHostView stays visible & interactive!
                _UIKBCompatInputView *customAcc = [[_UIKBCompatInputView alloc] initWithFrame:CGRectMake(0, 0, 400, 44)];
                UIButton *sendBtn = [[UIButton alloc] initWithFrame:CGRectMake(340, 4, 50, 36)];
                [customAcc addSubview:sendBtn];
                [host addSubview:customAcc];
                MABPill16Sync();
                UIView *accHit = [host hitTest:CGPointMake(360, 20) withEvent:nil];
                Check(customAcc.layer.opacity == 1.0f && MABPill16FilterHostHit(host, accHit) == sendBtn,
                      [NSString stringWithFormat:@"iPadOS %ld: custom inputAccessoryView inside UIInputSetHostView stays visible and interactive", major]);
                [customAcc removeFromSuperview];

                // 14c. SpringBoard reads kbpill16 and lays out kbIcon + micIcon in _UIStatusBarForegroundView with 0.000 pt 5-pass drift
                DMPill16SyncState();
                Check(gPill16Active && gPill16Pid == (int)getpid() && gPill16HasMic,
                      [NSString stringWithFormat:@"iPadOS %ld: SpringBoard receives active kbpill16 state (pid=%d, hasMic=1)", major, gPill16Pid]);

                UIStatusBarWindow *sbw = [[UIStatusBarWindow alloc] initWithFrame:CGRectMake(0, 0, 1194, 30)];
                _UIStatusBarForegroundView *fg = [[_UIStatusBarForegroundView alloc] initWithFrame:CGRectMake(0, 0, 1194, 30)];
                [sbw addSubview:fg];
                UIImageView *sshIcon = [[UIImageView alloc] initWithFrame:CGRectMake(798.5, 8.0, 20.0, 15.0)];
                [fg addSubview:sshIcon];
                IthilOrbView *orb = [[IthilOrbView alloc] initWithFrame:CGRectMake(764.0, 5.0, 20.0, 20.0)];
                [fg addSubview:orb];
                gStatusBarWin = sbw;
                [gCopies addObject:fg];

                DMPill16LayoutBar(fg, NO, NO, NO, 30.0, 15.0, 13.0, 1.125, 798.5, 303.5, YES);
                UIView *sbKB = objc_getAssociatedObject(fg, kPill16KBIconKey);
                UIView *sbMic = objc_getAssociatedObject(fg, kPill16MicIconKey);
                CGRect kbF1 = sbKB.frame, micF1 = sbMic.frame;
                Check(sbKB && !sbKB.hidden && sbMic && !sbMic.hidden
                      && Near(CGRectGetMaxX(micF1), 764.0 - 9.0) && Near(CGRectGetMaxX(kbF1), CGRectGetMinX(micF1) - 9.0)
                      && CGRectGetMinX(kbF1) >= 303.5 + 9.0,
                      [NSString stringWithFormat:@"iPadOS %ld: SpringBoard places kb & mic 8*k (9.0 pt) left of companion orb at 764.0", major]);
                for (int pass = 0; pass < 5; pass++) DMPill16LayoutBar(fg, NO, NO, NO, 30.0, 15.0, 13.0, 1.125, 798.5, 303.5, YES);
                Check(CGRectEqualToRect(sbKB.frame, kbF1) && CGRectEqualToRect(sbMic.frame, micF1),
                      [NSString stringWithFormat:@"iPadOS %ld: 5-pass bar layout idempotency (0.000 pt drift)", major]);

                // 14d. Cramped menu titles (leftEnd=745 leaves < 8*k room): SpringBoard hides bar icons and names nobody -> the app un-fades its own!
                DMPill16LayoutBar(fg, NO, NO, NO, 30.0, 15.0, 13.0, 1.125, 798.5, 745.0, YES);
                TSettle();
                Check(sbKB.hidden && sbMic.hidden && asst.layer.opacity == 1.0f && gPill16Active,
                      [NSString stringWithFormat:@"iPadOS %ld: cramped menu titles hide bar icons with zero overlap and un-fade stock app pill", major]);
                // Room returns (leftEnd=303.5): SpringBoard shows bar icons and names the app -> it re-fades its own!
                DMPill16LayoutBar(fg, NO, NO, NO, 30.0, 15.0, 13.0, 1.125, 798.5, 303.5, YES);
                MABPill16Sync();
                Check(!sbKB.hidden && !sbMic.hidden && asst.layer.opacity == 0.0f,
                      [NSString stringWithFormat:@"iPadOS %ld: when bar room returns, bar icons show and stock app pill re-fades", major]);

                // 14e. Simplified Chinese Pinyin active candidates: un-fades assistant bar for candidate selection while keeping status-bar button steady!
                gTKBShowingCandidates = YES; candView.hidden = NO;
                MABPill16Sync();
                DMPill16SyncState();
                Check(asst.layer.opacity == 1.0f && MABPill16FilterHostHit(host, [host hitTest:CGPointMake(200, 20) withEvent:nil]) != nil
                      && gPill16Active && CGRectEqualToRect(candCV.bounds, origCVBounds),
                      [NSString stringWithFormat:@"iPadOS %ld (Pinyin candidates): candidate bar visible & tappable with zero UICollectionView resize and steady bar button", major]);
                gTKBShowingCandidates = NO; candView.hidden = YES;
                MABPill16Sync();
                Check(asst.layer.opacity == 0.0f,
                      [NSString stringWithFormat:@"iPadOS %ld (Pinyin commit): pill re-fades cleanly after candidate commit", major]);

                // 14f. Minimized software keyboard (HWKB detached, isMinimized=YES): stays moved into status bar!
                gTKBInHWMode = NO; gTKBIsMinimized = YES;
                MABPill16Sync();
                DMPill16SyncState();
                Check(asst.layer.opacity == 0.0f && gPill16Active,
                      [NSString stringWithFormat:@"iPadOS %ld (minimized SWKB): minimized software keyboard pill moves into status bar", major]);

                // 14g. Full on-screen software keyboard (isMinimized=NO or transient isMinimized=YES while 340 pt keyboard view is onscreen):
                //      untouched (layer.opacity=1.0, kbpill16 cleared)!
                gTKBIsMinimized = NO; offKB.alpha = 1.0; host.frame = CGRectMake(0, 750.0 - asstH - 340.0, 799, asstH + 340.0);
                MABPill16Sync();
                DMPill16SyncState();
                DMPill16LayoutBar(fg, NO, NO, NO, 30.0, 15.0, 13.0, 1.125, 798.5, 303.5, YES);
                Check(asst.layer.opacity == 1.0f && tuiHost.layer.opacity == 1.0f && !gPill16Active && sbKB.hidden && sbMic.hidden,
                      [NSString stringWithFormat:@"iPadOS %ld (full SWKB): full on-screen keyboard and its prediction bar left 100%% untouched", major]);
                gTKBIsMinimized = YES;   // transient slide frame where isMinimized flipped early while 340 pt keyboard view is still visible onscreen
                MABPill16Sync();
                DMPill16SyncState();
                Check(asst.layer.opacity == 1.0f && tuiHost.layer.opacity == 1.0f && !gPill16Active,
                      [NSString stringWithFormat:@"iPadOS %ld (full SWKB visKBH guard): onscreen >=110 pt keyboard view blocks suppression even if isMinimized flips early", major]);

                // Back to minimized pill, then test TapMic dispatch & Switch-OFF-Teardown & dead-PID self-heal
                gTKBIsMinimized = YES; offKB.alpha = 0.0; host.frame = CGRectMake(0, 750.0 - asstH, 799, asstH + 340.0);
                MABPill16Sync();
                Check(MABPill16TapMicInScene(ws) && micBtn.sentTouchUpInsideCount == 1,
                      [NSString stringWithFormat:@"iPadOS %ld: status-bar mic tap triggers assistantDictation button action", major]);

                // Non-matching active app (e.g. Home Screen or non-typing window in front) hides status-bar icons immediately
                DMPill16SyncState();
                DMPill16LayoutBar(fg, NO, NO, NO, 30.0, 15.0, 13.0, 1.125, 798.5, 303.5, NO);
                Check(sbKB.hidden && sbMic.hidden,
                      [NSString stringWithFormat:@"iPadOS %ld: switching focus to non-typing app or Home Screen hides status-bar keyboard icons", major]);

                // 14i. The app being typed in is not the one the bar names (the other half of Split View, a Slide Over window, another display): the bar
                //      draws nothing for it, so its own button must come back -- after a short wait, since at an app switch the typing app is known
                //      a moment before the bar's front app is -- and fade again once the bar names it.
                MABPill16Sync();
                Check(asst.layer.opacity == 0.0f && sbKB.hidden && gPill16Active,
                      [NSString stringWithFormat:@"iPadOS %ld (another app's bar): an app switch alone does not flash the app's own button", major]);
                gTClock += 0.6;
                CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.7, false);   // (nothing else happens: the app looks again by itself)
                Check(asst.layer.opacity == 1.0f && tuiHost.layer.opacity == 1.0f && sbKB.hidden && sbMic.hidden && gPill16Active,
                      [NSString stringWithFormat:@"iPadOS %ld (another app's bar): the bar draws no button for the app being typed in, so its own comes back by itself", major]);
                for (int pass = 0; pass < 5; pass++) { DMPill16SyncState(); DMPill16LayoutBar(fg, NO, NO, NO, 30.0, 15.0, 13.0, 1.125, 798.5, 303.5, NO); MABPill16Sync(); }
                Check(asst.layer.opacity == 1.0f && gPill16Active,
                      [NSString stringWithFormat:@"iPadOS %ld (another app's bar): five more layouts change nothing", major]);
                DMPill16SyncState();
                DMPill16LayoutBar(fg, NO, NO, NO, 30.0, 15.0, 13.0, 1.125, 798.5, 303.5, YES);
                MABPill16Sync();
                Check(asst.layer.opacity == 0.0f && !sbKB.hidden && !sbMic.hidden,
                      [NSString stringWithFormat:@"iPadOS %ld (another app's bar): once the bar names the app, the buttons are in the bar and its own fades", major]);
                gTClock += 30.0;
                DMPill16LayoutBar(fg, NO, NO, NO, 30.0, 15.0, 13.0, 1.125, 798.5, 303.5, NO);
                MABPill16Sync();
                Check(asst.layer.opacity == 0.0f && sbKB.hidden,
                      [NSString stringWithFormat:@"iPadOS %ld (another app's bar): the wait starts anew after the bar named the app", major]);

                // Switch-OFF-Teardown live: SpringBoard publishes switchOn=NO -> app immediately restores layer.opacity=1.0, UICABackdropLayer.enabled=YES, and clears kbpill16
                TSwitch(NO);
                MABPill16Sync();
                DMPill16SyncState();
                Check(asst.layer.opacity == 1.0f && tuiHost.layer.opacity == 1.0f && asstBackdrop.layer.opacity == 1.0f && tuiBackdropLayer.isEnabled && !gPill16Active,
                      [NSString stringWithFormat:@"iPadOS %ld (Switch-OFF-Teardown): turning switch OFF immediately restores stock bottom pill and backdrop blur", major]);

                // Dead-PID self-heal in SpringBoard
                gNotifyByName[@(kMSBDKeyboardPill16StateNotify)] = @(MSBDKeyboardPill16Pack(true, 999999, 123u, true, false));
                DMPill16SyncState();
                Check(!gPill16Active && [gNotifyByName[@(kMSBDKeyboardPill16StateNotify)] unsignedLongLongValue] == 0ULL,
                      [NSString stringWithFormat:@"iPadOS %ld: dead client PID in kbpill16 is self-healed to 0", major]);

                // 14h. Full Screen mode (Medusa remote keyboard scene): UITextEffectsWindow in ws._allWindows holds only
                //      _UIRemoteKeyboardPlaceholderView, while the real TUISystemInputAssistantView + TUIInputAssistantHostView live inside
                //      UIRemoteKeyboardWindow (+remoteKeyboardWindowForScreen:create:NO, hosted on an internal _UIScreenBasedWindowScene).
                TSwitch(YES);
                [cont.mutSubviews removeAllObjects];
                UIInputSetHostView *placeholderHost = [[UIInputSetHostView alloc] initWithFrame:CGRectMake(0, 750.0 - asstH, 799, asstH)];
                _UIRemoteKeyboardPlaceholderView *ph = [[_UIRemoteKeyboardPlaceholderView alloc] initWithFrame:CGRectMake(0, 0, 799, asstH)];
                ph.alpha = 0.0;
                [placeholderHost addSubview:ph];
                [cont addSubview:placeholderHost];

                UIRemoteKeyboardWindow *rkw = [[UIRemoteKeyboardWindow alloc] initWithFrame:CGRectMake(0, 0, 1194, 834)];
                rkw.screen = gMainScreen;
                rkw.windowScene = nil;   // internal _UIScreenBasedWindowScene, never equal to ws
                UIInputSetContainerView *rCont = [[UIInputSetContainerView alloc] initWithFrame:CGRectMake(0, 0, 1194, 834)];
                [rkw addSubview:rCont];
                host.frame = CGRectMake(0, 834.0 - asstH, 1194, asstH + 340.0);
                [rCont addSubview:host];
                gTRemoteKBWin = rkw;
                gTKBIsMinimized = YES; gTKBInHWMode = YES; gTKBShowingCandidates = NO;

                MABPill16Sync();
                MABPill16Sync();
                DMPill16SyncState();
                int beforeMicCount = micBtn.sentTouchUpInsideCount;
                Check(asst.layer.opacity == 0.0f && tuiHost.layer.opacity == 0.0f && asstBackdrop.layer.opacity == 0.0f
                      && !tuiBackdropLayer.isEnabled && gPill16Active
                      && MABPill16TapMicInScene(ws) && micBtn.sentTouchUpInsideCount == beforeMicCount + 1,
                      [NSString stringWithFormat:@"iPadOS %ld (Full Screen UIRemoteKeyboardWindow): assistant bar suppressed, kbpill16 active, and mic tap forwarded", major]);

                // Background / inactive scene must NOT claim the screen's shared UIRemoteKeyboardWindow
                ws.activationState = 1;
                MABPill16Sync();
                DMPill16SyncState();
                Check(asst.layer.opacity == 1.0f && tuiHost.layer.opacity == 1.0f && tuiBackdropLayer.isEnabled && !gPill16Active,
                      [NSString stringWithFormat:@"iPadOS %ld (Full Screen inactive scene): inactive scene releases UIRemoteKeyboardWindow suppression", major]);
                gTRemoteKBWin = nil;

                // 14i. Narrow 9.7" 768 pt portrait Full Screen with visible top-affordance multitasking dots:
                //      status-bar keyboard and mic buttons step left of the dots touch zone [330.5, 437.5] so taps never open the dots menu.
                ws.activationState = 0;
                [cont.mutSubviews removeAllObjects];
                host.frame = CGRectMake(0, 750.0 - asstH, 799, asstH + 340.0);
                [cont addSubview:host];
                MABPill16Sync();
                DMPill16SyncState();
                fg.frame = CGRectMake(0, 0, 768, 24);
                sshIcon.frame = CGRectMake(426.0, 5.0, 18.0, 14.0);
                orb.hidden = YES;
                double nLo[1] = { 330.5 }, nHi[1] = { 437.5 };
                DMPill16SetNotches(1, nLo, nHi);
                DMPill16LayoutBar(fg, NO, NO, NO, 24.0, 12.0, 12.0, 1.25, 426.0, 247.0, YES);
                UIButton *sbKBBtn = objc_getAssociatedObject(fg, kPill16KBButtonKey);
                UIButton *sbMicBtn = objc_getAssociatedObject(fg, kPill16MicButtonKey);
                Check(!sbKB.hidden && !sbMic.hidden && sbKBBtn && !sbKBBtn.hidden && sbMicBtn && !sbMicBtn.hidden
                      && CGRectGetMaxX(sbMicBtn.frame) <= 330.5 + 0.01 && CGRectGetMaxX(sbKBBtn.frame) <= 330.5 + 0.01
                      && CGRectGetMinX(sbKB.frame) >= 247.0 + 10.0 - 0.01,
                      [NSString stringWithFormat:@"iPadOS %ld (768 pt portrait Full Screen dots notch): keyboard & mic buttons step left of top-affordance dots touch zone", major]);
                DMPill16LayoutBar(fg, NO, NO, NO, 24.0, 12.0, 12.0, 1.25, 426.0, 280.0, YES);
                TSettle();
                Check(sbKB.hidden && sbMic.hidden && asst.layer.opacity == 1.0f,
                      [NSString stringWithFormat:@"iPadOS %ld (768 pt portrait cramped left of dots notch): hides bar buttons and un-fades bottom pill", major]);
                DMPill16SetNotches(0, NULL, NULL);
                orb.hidden = NO;

                // 14j (382f). Beside the icons: the bars as the debug view dumps showed them on the devices. iPadOS 17 and 18 keep three 16 pt
                //      brightness probes in the status bar (x 6, the middle, the end); the layout took the middle one for the buttons' neighbour.
                {
                    gTSymbolSize = CGSizeMake(24.0, 16.0);   // (the keyboard symbol at this Menu Bar Size, k 1.25: gap 10)
                    gPill16Active = YES; gPill16HasMic = NO; gPill16Dictating = NO; gPill16Pid = (int)getpid(); gPill16SceneHash = 1u;
                    [gCopies removeAllObjects];
                    UIStatusBarWindow *w17 = [[UIStatusBarWindow alloc] initWithFrame:CGRectMake(0, 0, 1024, 37)];
                    _UIStatusBarForegroundView *bar = [[_UIStatusBarForegroundView alloc] initWithFrame:CGRectMake(0, 0, 1024, 37)];
                    [w17 addSubview:bar];
                    [gCopies addObject:bar];
                    for (NSNumber *px in @[@6.0, @504.0, @1003.0]) [bar addSubview:[[_UILumaTrackingBackdropView alloc] initWithFrame:CGRectMake(px.doubleValue, 10.5, 16.0, 16.0)]];
                    UIImageView *ssh17 = [[UIImageView alloc] initWithFrame:CGRectMake(642.0, 9.5, 22.0, 18.0)];
                    [bar addSubview:ssh17];
                    [bar addSubview:[[UIImageView alloc] initWithFrame:CGRectMake(674.0, 12.0, 19.0, 13.0)]];
                    UIView *region = [[UIView alloc] initWithFrame:CGRectMake(294.0, 13.5, 499.0, 10.5)];   // (a status bar region: a plain container with the stock items)
                    [region addSubview:[[UIImageView alloc] initWithFrame:CGRectMake(409.0, -2.0, 15.5, 14.5)]];
                    [region addSubview:[[UILabel alloc] initWithFrame:CGRectMake(428.5, -4.0, 35.5, 18.0)]];
                    [bar addSubview:region];
                    UIView *kb17 = nil; UIButton *kbBtn17 = nil; UIView *mic17 = nil;
                    #define T382F_LAYOUT(RTL, ICONS, TITLES) do { DMPill16LayoutBar(bar, RTL, NO, NO, 37.0, 18.5, 13.0, 1.25, ICONS, TITLES, YES); \
                        kb17 = objc_getAssociatedObject(bar, kPill16KBIconKey); kbBtn17 = objc_getAssociatedObject(bar, kPill16KBButtonKey); \
                        mic17 = objc_getAssociatedObject(bar, kPill16MicIconKey); } while (0)

                    // SAW 1: 17.5.1 in a window, 1024 pt. Seen: the keyboard icon at 470..494, the icons from 642 (a 150 pt hole).
                    T382F_LAYOUT(NO, 642.0, 322.0);
                    Check(kb17 && !kb17.hidden && Near(CGRectGetMinX(kb17.frame), 608.0) && Near(CGRectGetMaxX(kb17.frame), 642.0 - 10.0) && TNamed(),
                          [NSString stringWithFormat:@"iPadOS %ld 382f SAW 1 (1024 pt, in a window): the keyboard icon is one gap left of the leftmost status icon at 642 (got %.1f..%.1f, want 608.0..632.0)",
                           major, CGRectGetMinX(kb17.frame), CGRectGetMaxX(kb17.frame)]);
                    // SAW 2: 17.5.1 full screen, the dots' zone 456..568. Seen: 427..451, left of the dots, with room between the dots and the icons.
                    double z17Lo[1] = { 456.0 }, z17Hi[1] = { 568.0 };
                    DMPill16SetNotches(1, z17Lo, z17Hi);
                    T382F_LAYOUT(NO, 642.0, 302.0);
                    Check(kb17 && !kb17.hidden && Near(CGRectGetMinX(kb17.frame), 608.0) && CGRectGetMinX(kbBtn17.frame) >= 568.0 && CGRectGetMaxX(kbBtn17.frame) <= 642.0,
                          [NSString stringWithFormat:@"iPadOS %ld 382f SAW 2 (1024 pt, full screen): between the dots' zone and the icons, beside the icons (got %.1f..%.1f, want 608.0..632.0)",
                           major, CGRectGetMinX(kb17.frame), CGRectGetMaxX(kb17.frame)]);
                    DMPill16SetNotches(0, NULL, NULL);
                    // SAW 3: 18.5 full screen, 1366 pt, the dots' zone 627..739, the icons from about 1008. Seen: 598..622, left of the dots.
                    {
                        UIStatusBarWindow *w18 = [[UIStatusBarWindow alloc] initWithFrame:CGRectMake(0, 0, 1366, 37)];
                        _UIStatusBarForegroundView *bar18 = [[_UIStatusBarForegroundView alloc] initWithFrame:CGRectMake(0, 0, 1366, 37)];
                        [w18 addSubview:bar18];
                        for (NSNumber *px in @[@6.0, @675.0, @1344.0]) [bar18 addSubview:[[_UILumaTrackingBackdropView alloc] initWithFrame:CGRectMake(px.doubleValue, 10.5, 16.0, 16.0)]];
                        [bar18 addSubview:[[UIImageView alloc] initWithFrame:CGRectMake(1008.0, 9.5, 22.0, 18.0)]];
                        double z18Lo[1] = { 627.0 }, z18Hi[1] = { 739.0 };
                        DMPill16SetNotches(1, z18Lo, z18Hi);
                        DMPill16LayoutBar(bar18, NO, NO, NO, 37.0, 18.5, 13.0, 1.25, 1008.0, 310.0, YES);
                        UIView *kb18 = objc_getAssociatedObject(bar18, kPill16KBIconKey);
                        Check(kb18 && !kb18.hidden && Near(CGRectGetMinX(kb18.frame), 974.0) && Near(CGRectGetMaxX(kb18.frame), 1008.0 - 10.0),
                              [NSString stringWithFormat:@"iPadOS %ld 382f SAW 3 (1366 pt, full screen): beside the icons at 1008, right of the dots (got %.1f..%.1f, want 974.0..998.0)",
                               major, CGRectGetMinX(kb18.frame), CGRectGetMaxX(kb18.frame)]);
                        DMPill16SetNotches(0, NULL, NULL);
                    }

                    // Icons that come and go: the button keeps its place one gap before them, at once, with no memory of where it was.
                    BOOL follows = YES;
                    for (NSNumber *start in @[@610.0, @578.5, @626.0, @642.0]) {
                        ssh17.frame = CGRectMake(start.doubleValue, 9.5, 22.0, 18.0);
                        T382F_LAYOUT(NO, start.doubleValue, 322.0);
                        follows = follows && !kb17.hidden && Near(CGRectGetMaxX(kb17.frame), start.doubleValue - 10.0) && CGRectGetMaxX(kbBtn17.frame) <= start.doubleValue;
                    }
                    CGRect kbHome = kb17.frame;
                    for (int pass = 0; pass < 5; pass++) T382F_LAYOUT(NO, 642.0, 322.0);
                    Check(follows && CGRectEqualToRect(kb17.frame, kbHome) && Near(CGRectGetMinX(kbHome), 608.0),
                          [NSString stringWithFormat:@"iPadOS %ld 382f: as status icons come and go (their start 610, 578.5, 626, 642) the keyboard button stays one gap before them, never over one, and 5 more passes do not move it", major]);
                    // With the dictation button: the mic one gap before the icons, the keyboard one gap before the mic.
                    gPill16HasMic = YES;
                    T382F_LAYOUT(NO, 642.0, 322.0);
                    Check(!kb17.hidden && !mic17.hidden && Near(CGRectGetMaxX(mic17.frame), 632.0) && Near(CGRectGetMaxX(kb17.frame), CGRectGetMinX(mic17.frame) - 10.0)
                          && Near(CGRectGetMinX(kb17.frame), 574.0),
                          [NSString stringWithFormat:@"iPadOS %ld 382f: with the dictation button both sit beside the icons (got kb %.1f mic %.1f..%.1f, want 574.0 / 608.0..632.0)",
                           major, CGRectGetMinX(kb17.frame), CGRectGetMinX(mic17.frame), CGRectGetMaxX(mic17.frame)]);
                    gPill16HasMic = NO;
                    // A drawn item in the button's place (a companion item right before the icons): one gap left of it, never over it.
                    UIImageView *comp = [[UIImageView alloc] initWithFrame:CGRectMake(600.0, 9.0, 20.0, 19.0)];
                    [bar addSubview:comp];
                    T382F_LAYOUT(NO, 642.0, 322.0);
                    Check(!kb17.hidden && Near(CGRectGetMaxX(kb17.frame), 600.0 - 10.0) && CGRectGetMaxX(kbBtn17.frame) <= 600.0,
                          [NSString stringWithFormat:@"iPadOS %ld 382f: a drawn item at 600..620, where the button would go, moves it one gap left of that item (got %.1f..%.1f, want 566.0..590.0)",
                           major, CGRectGetMinX(kb17.frame), CGRectGetMaxX(kb17.frame)]);
                    // A drawn item anywhere else changes nothing (the leftmost live view is no longer the neighbour).
                    comp.frame = CGRectMake(420.0, 9.0, 20.0, 19.0);
                    T382F_LAYOUT(NO, 642.0, 322.0);
                    Check(!kb17.hidden && Near(CGRectGetMinX(kb17.frame), 608.0),
                          [NSString stringWithFormat:@"iPadOS %ld 382f: a drawn item at 420..440, away from the button's place, leaves it beside the icons (got %.1f, want 608.0)", major, CGRectGetMinX(kb17.frame)]);
                    comp.hidden = YES;
                    // A brightness probe right in the button's place (more icons: their start at 560, the probe at 504..520): it draws nothing, no move.
                    ssh17.frame = CGRectMake(560.0, 9.5, 22.0, 18.0);
                    T382F_LAYOUT(NO, 560.0, 322.0);
                    Check(!kb17.hidden && Near(CGRectGetMinX(kb17.frame), 526.0),
                          [NSString stringWithFormat:@"iPadOS %ld 382f: a brightness probe in the button's own place does not move it (got %.1f, want 526.0)", major, CGRectGetMinX(kb17.frame)]);
                    // No room left of the icons: no button in the bar, nobody is named, and the app keeps its own.
                    ssh17.frame = CGRectMake(642.0, 9.5, 22.0, 18.0);
                    T382F_LAYOUT(NO, 642.0, 600.0);
                    Check(kb17.hidden && kbBtn17.hidden && !TNamed(),
                          [NSString stringWithFormat:@"iPadOS %ld 382f: titles up to 600 leave no place before the icons at 642: no bar button, the app is told there is no room", major]);
                    T382F_LAYOUT(NO, 642.0, 322.0);
                    Check(!kb17.hidden && TNamed() && Near(CGRectGetMinX(kb17.frame), 608.0),
                          [NSString stringWithFormat:@"iPadOS %ld 382f: room again: the button is back beside the icons", major]);

                    // Right-to-left: the bar mirrored. The icons at the left (642..664 from the leading end = 360..382 on screen), the button one gap after them.
                    {
                        UIStatusBarWindow *wR = [[UIStatusBarWindow alloc] initWithFrame:CGRectMake(0, 0, 1024, 37)];
                        _UIStatusBarForegroundView *barR = [[_UIStatusBarForegroundView alloc] initWithFrame:CGRectMake(0, 0, 1024, 37)];
                        [wR addSubview:barR];
                        [gCopies removeAllObjects]; [gCopies addObject:barR];
                        for (NSNumber *px in @[@6.0, @504.0, @1003.0]) [barR addSubview:[[_UILumaTrackingBackdropView alloc] initWithFrame:CGRectMake(px.doubleValue, 10.5, 16.0, 16.0)]];
                        [barR addSubview:[[UIImageView alloc] initWithFrame:CGRectMake(360.0, 9.5, 22.0, 18.0)]];
                        DMPill16LayoutBar(barR, YES, NO, NO, 37.0, 18.5, 13.0, 1.25, 642.0, 322.0, YES);
                        UIView *kbR = objc_getAssociatedObject(barR, kPill16KBIconKey);
                        UIButton *kbBtnR = objc_getAssociatedObject(barR, kPill16KBButtonKey);
                        BOOL shownR = kbR && !kbR.hidden && kbBtnR && !kbBtnR.hidden;
                        Check((shownR && Near(CGRectGetMinX(kbR.frame), 382.0 + 10.0) && Near(CGRectGetMaxX(kbR.frame), 416.0) && CGRectGetMinX(kbBtnR.frame) >= 382.0 && TNamed())
                              || (!shownR && !TNamed()),
                              [NSString stringWithFormat:@"iPadOS %ld 382f right-to-left: the button is drawn one gap after the icons (392..416 on screen), or the app keeps its own button; never neither (shown %d at %.1f..%.1f, bar has room %d)",
                               major, shownR, CGRectGetMinX(kbR.frame), CGRectGetMaxX(kbR.frame), TNamed()]);
                        Check(shownR && Near(CGRectGetMinX(kbR.frame), 392.0),
                              [NSString stringWithFormat:@"iPadOS %ld 382f right-to-left: mirrored, beside the icons (got %.1f, want 392.0)", major, CGRectGetMinX(kbR.frame)]);
                        gPill16HasMic = YES;
                        DMPill16LayoutBar(barR, YES, NO, NO, 37.0, 18.5, 13.0, 1.25, 642.0, 322.0, YES);
                        UIView *micR = objc_getAssociatedObject(barR, kPill16MicIconKey);
                        Check(shownR && micR && !micR.hidden && Near(CGRectGetMinX(micR.frame), 392.0) && Near(CGRectGetMinX(kbR.frame), CGRectGetMaxX(micR.frame) + 10.0),
                              [NSString stringWithFormat:@"iPadOS %ld 382f right-to-left with the dictation button: the mic next to the icons, the keyboard one gap after it", major]);
                        gPill16HasMic = NO;
                        DMPill16LayoutBar(barR, YES, NO, NO, 37.0, 18.5, 13.0, 1.25, 642.0, 600.0, YES);
                        Check(kbR.hidden && !TNamed(),
                              [NSString stringWithFormat:@"iPadOS %ld 382f right-to-left without room: no bar button, the app keeps its own", major]);
                    }
                    #undef T382F_LAYOUT
                    gTSymbolSize = CGSizeMake(16.0, 14.0);
                }

                // 14k. Exactly one button: from every row to every other, the bars laid out in either order.
                {
                    int bad = 0, none = 0, late = 0, pairs = 0;
                    ws.activationState = 0;
                    for (int from = 0; from < kTBarRowCount; from++) for (int to = 0; to < kTBarRowCount; to++) for (int back = 0; back < 2; back++) @autoreleasepool {
                        for (int leg = 0; leg < 2; leg++) {
                            const TBarRow *r = &kTBarRows[leg ? to : from];
                            TRowBegin(r);
                            double emptyFor = 0.0, longest = 0.0;
                            NSString *what = nil;
                            for (int round = 0; round < 9; round++) {
                                TRowRound(r, back, round);
                                int n = TRowButtons(r, asst, &what);
                                emptyFor = n == 0 ? emptyFor + 0.1 : 0.0;
                                if (emptyFor > longest) longest = emptyFor;
                            }
                            int n = TRowButtons(r, asst, &what);
                            if (longest > 0.65) late++;
                            if (n != 1) {
                                bad++; if (n == 0) none++;
                                if (from == to && !back && !leg) printf("FAIL  iPadOS %ld exactly one button: \"%s\": %d (%s)\n", major, r->name, n, what.UTF8String);
                            }
                        }
                        pairs++;
                    }
                    Check(bad == 0, [NSString stringWithFormat:@"iPadOS %ld exactly one button: %d of %d legs end with none or two (%d with none)", major, bad, pairs * 2, none]);
                    Check(late == 0, [NSString stringWithFormat:@"iPadOS %ld exactly one button: %d of %d legs had no button for longer than 0.6 s", major, late, pairs * 2]);
                    gTRowBars = nil; [gCopies removeAllObjects]; [gWindows removeAllObjects];
                    gTidyKeyboardPill = YES; gStockBar = NO;
                }
            }
#else
            Check(NO, @"iPadOS 16-18 app-side & status-bar pill move functions present in KeyboardPillRule.h, AppBridge.x, and MSBDBarLayout.x");
#endif
        }

        printf("test-kbpill: %d passed, %d failed\n", passes, fails);
    }
    return fails ? 1 : 0;
}
