// test-whosescreen.m -- with another display connected, a question about the iPad is answered by the iPad's own windows (1.9.5.3; the real functions, cut
// out by test-whosescreen.sh, Foundation only). SpringBoard keeps a Dock, a status bar, a keyboard window and a menu bar of ours for each display; which
// one stands first in a list is chance, so every row runs with both orders.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <math.h>

@class UIWindow, UIView;
@protocol UICoordinateSpace @property (nonatomic, readonly) CGRect bounds; @end
@interface UIScreen : NSObject <UICoordinateSpace>
@property (nonatomic) CGRect bounds;
+ (UIScreen *)mainScreen;
- (id<UICoordinateSpace>)coordinateSpace;
@end
@implementation UIScreen
+ (UIScreen *)mainScreen { static UIScreen *s; if (!s) { s = [UIScreen new]; s.bounds = CGRectMake(0, 0, 1180, 820); } return s; }
- (id<UICoordinateSpace>)coordinateSpace { return self; }
@end
@interface UIViewController : NSObject @property (nonatomic, strong) UIView *view; @end @implementation UIViewController @end
@interface UIView : NSObject <UICoordinateSpace>
@property (nonatomic) CGRect frame;
@property (nonatomic) BOOL hidden, userInteractionEnabled;
@property (nonatomic) CGFloat alpha;
@property (nonatomic) CGAffineTransform transform;
@property (nonatomic, weak) UIView *superview;
@property (nonatomic, strong) NSMutableArray<UIView *> *subviews;
- (UIWindow *)window;
- (CGRect)bounds;
- (void)addSubview:(UIView *)v;
@end
@interface UIWindow : UIView
@property (nonatomic, strong) UIScreen *screen;
@property (nonatomic) CGFloat windowLevel;
@property (nonatomic, getter=isKeyWindow) BOOL keyWindow;
@property (nonatomic, strong) UIViewController *rootViewController;
@end
@interface UIScene : NSObject @end @implementation UIScene @end
@interface UIWindowScene : UIScene @property (nonatomic, strong) UIScreen *screen; @property (nonatomic, strong) NSArray<UIWindow *> *windows; @property (nonatomic, strong) id floatingDockController; @end @implementation UIWindowScene @end
@interface UIApplication : NSObject @property (nonatomic, strong) id connectedScenes; + (UIApplication *)sharedApplication; @end
@implementation UIApplication + (UIApplication *)sharedApplication { static UIApplication *a; if (!a) a = [UIApplication new]; return a; } @end
@implementation UIView
- (instancetype)init { if ((self = [super init])) { _alpha = 1; _userInteractionEnabled = YES; _transform = CGAffineTransformIdentity; _subviews = [NSMutableArray array]; } return self; }
- (UIWindow *)window { UIView *v = self; while (v.superview) v = v.superview; return [v isKindOfClass:[UIWindow class]] ? (UIWindow *)v : nil; }
- (CGRect)bounds { return CGRectMake(0, 0, self.frame.size.width, self.frame.size.height); }
- (void)addSubview:(UIView *)v { [self.subviews addObject:v]; v.superview = self; }
- (CGPoint)origin { CGPoint o = CGPointZero; for (UIView *v = self; v; v = v.superview) { o.x += v.frame.origin.x; o.y += v.frame.origin.y; } return o; }
- (CGRect)convertRect:(CGRect)r toView:(UIView *)w { (void)w; CGPoint o = [self origin]; return CGRectOffset(r, o.x, o.y); }
// (a display's numbers in another screen's: only right as they are in its own; the iPad stands upright, so its space is the display's turned)
static CGPoint In(UIView *v, CGPoint p, id s) { UIScreen *own = v.window.screen; return !own || s == own ? p : CGPointMake(p.y, own.bounds.size.width - p.x); }
- (CGRect)convertRect:(CGRect)r toCoordinateSpace:(id)s { r = [self convertRect:r toView:nil]; CGPoint a = In(self, r.origin, s), b = In(self, CGPointMake(CGRectGetMaxX(r), CGRectGetMaxY(r)), s); return CGRectStandardize(CGRectMake(a.x, a.y, b.x - a.x, b.y - a.y)); }
- (CGPoint)convertPoint:(CGPoint)p fromCoordinateSpace:(id)s { (void)s; CGPoint o = [self origin]; return CGPointMake(p.x - o.x, p.y - o.y); }
- (UIView *)hitTest:(CGPoint)p withEvent:(id)e {
    if (self.hidden || self.alpha < 0.01 || !CGRectContainsPoint(self.bounds, p)) return nil;
    for (UIView *v in self.subviews.reverseObjectEnumerator) { UIView *h = [v hitTest:CGPointMake(p.x - v.frame.origin.x, p.y - v.frame.origin.y) withEvent:e]; if (h) return h; }
    return self;
}
- (CGPoint)convertPoint:(CGPoint)p toCoordinateSpace:(id)s { CGPoint o = [self origin]; return In(self, CGPointMake(p.x + o.x, p.y + o.y), s); }
@end
@implementation UIWindow @end
@interface UIButton : UIView @end @implementation UIButton @end
#define V(n) @interface n : UIView @end @implementation n @end
#define WI(n) @interface n : UIWindow @end @implementation n @end
static CGFloat DMMenuBarHeight(void) { return 24; } static CGFloat DMTVBarHeight(void) { return 30; }
WI(SBFloatingDockWindow) WI(UIStatusBarWindow) WI(UITextEffectsWindow) WI(TOther)
@interface SBFloatingDockController : NSObject @property (nonatomic) double floatingDockHeight; @end @implementation SBFloatingDockController @end
@interface TDockRoot : UIViewController @property (nonatomic, strong) id delegate; @end @implementation TDockRoot @end
V(SBFloatingDockPlatterView) V(UIInputSetHostView) V(SBTopAffordanceDotsView) V(TAffordance) V(TBar)

// ---- the rest of the tweak at that moment
static NSArray<UIWindow *> *gWindows; static NSArray<UIWindow *> *DMAllWindows(void) { return gWindows; }
static UIScreen *DMExternalScreenOf(UIView *v) { UIWindow *w = [v isKindOfClass:[UIWindow class]] ? (UIWindow *)v : v.window; UIScreen *s = w.screen; return s && s != [UIScreen mainScreen] ? s : nil; }
static BOOL DMSBIs(NSString *c, const char *n) { return [c isEqualToString:@(n)]; }
static BOOL DMTestFlag(const char *f) { (void)f; return NO; }
static void DMLog(NSString *s) { (void)s; }
static NSString *NSStringFromCGRect(CGRect r) { return [NSString stringWithFormat:@"{%.0f %.0f %.0f %.0f}", r.origin.x, r.origin.y, r.size.width, r.size.height]; }
static CGFloat gPillTransientFloor;
static BOOL DMKeyboardHostIsWholeScreen(UIView *v) { (void)v; return NO; }
static double MSBDKeyboardHostShownHeight(CGRect on, double h, BOOL whole, BOOL hid, double a, BOOL whid) { return whole || hid || a < 0.01 || whid || CGRectIsNull(on) ? 0 : MIN(on.size.height, h); }
static BOOL gHideMultitaskingDots; static NSHashTable *gDotsViews; static UIView *gDotsAffordance;
static BOOL DMDotsNo(NSString *why) { (void)why; return NO; }
static NSHashTable<UIView *> *gCopies; static const void *kWiFiButtonKey = &kWiFiButtonKey, *kLogoKey = &kLogoKey;
static UIView *DMHostFor(UIView *fg) { return fg.window; }
static UIWindow *gNativeLayer; static CGRect gOwnKeyboardFrame;
static BOOL DMSBIsBarWindowName(NSString *c) { return [c isEqualToString:@"UIStatusBarWindow"]; }
static UIView *DMKeyboardWindowHit(UIWindow *w, CGPoint p) { (void)w; (void)p; return nil; }
static BOOL DMKeyboardHostIsContainer(UIView *v) { (void)v; return NO; }
static BOOL MSBDKeyboardRectDocked(CGRect r, CGSize s) { return r.size.width >= s.width - 1 && CGRectGetMaxY(r) >= s.height - 1 && r.size.height > 150; }
static NSMutableSet *gDockUnderReasons; static __weak UIWindow *gDockLowered; static CGFloat gDockLevelWas, gDockLevelLow;
static double MSBDDockUnderLowest(const double *l, int n) { double m = l[0]; for (int i = 1; i < n; i++) m = MIN(m, l[i]); return m; }
static void *NoSym(void *h, const char *n) { (void)h; (void)n; return NULL; }
#define dlsym NoSym
#ifndef RTLD_DEFAULT
#define RTLD_DEFAULT ((void *)0)
#endif
static id DMCall(id o, NSString *s) { SEL x = NSSelectorFromString(s); return [o respondsToSelector:x] ? ((id (*)(id, SEL))objc_msgSend)(o, x) : nil; }
#include "whose-real.inc"

static int fails = 0, checks = 0;
static void Check(BOOL ok, NSString *what) { checks++; if (!ok) fails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); }
static UIScreen *gTV;
static UIWindow *Win(Class c, UIScreen *s) { UIWindow *w = [c new]; w.screen = s; w.frame = s.bounds; return w; }
static UIWindow *Dock(UIScreen *s, CGRect platter) { UIWindow *w = Win([SBFloatingDockWindow class], s); UIView *p = [SBFloatingDockPlatterView new]; p.frame = platter; [w addSubview:p]; return w; }
static void Both(NSString *what, UIWindow *ipad, UIWindow *tv, BOOL (^ok)(void)) {
    gWindows = @[ipad, tv]; BOOL a = ok(); gWindows = @[tv, ipad]; BOOL b = ok();
    Check(a && b, [NSString stringWithFormat:@"%@%@", what, a && b ? @"" : a ? @" (not with the display's first)" : b ? @" (not with the iPad's first)" : @" (with neither order)"]);
}
static UIView *Bar(UIScreen *s, BOOL wifi) {   // (a menu bar of ours in its status bar window)
    UIWindow *w = Win([UIStatusBarWindow class], s); UIView *fg = [TBar new]; fg.frame = CGRectMake(0, 0, s.bounds.size.width, 24); [w addSubview:fg];
    UIButton *b = [UIButton new]; b.hidden = !wifi; objc_setAssociatedObject(fg, kWiFiButtonKey, b, OBJC_ASSOCIATION_RETAIN_NONATOMIC); objc_setAssociatedObject(fg, kLogoKey, b, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(fg, "w", w, OBJC_ASSOCIATION_RETAIN_NONATOMIC); return fg;
}
static UIView *Dots(UIScreen *s, CGFloat x, CGFloat y) {   // (a window's three dots, in SpringBoard's switcher window)
    UIWindow *w = Win([TOther class], s); UIView *a = [TAffordance new], *d = [SBTopAffordanceDotsView new]; a.frame = CGRectMake(x - 40, y, 80, 20); d.frame = CGRectMake(20, 6, 40, 8);
    [a addSubview:d]; [w addSubview:a]; objc_setAssociatedObject(a, "w", w, OBJC_ASSOCIATION_RETAIN_NONATOMIC); return a;
}

int main(void) {
    @autoreleasepool {
        UIScreen *ipad = [UIScreen mainScreen]; gTV = [UIScreen new]; gTV.bounds = CGRectMake(0, 0, 1920, 1080);
        // ---- the Dock
        UIWindow *di = Dock(ipad, CGRectMake(290, 740, 600, 70)), *dt = Dock(gTV, CGRectMake(560, 980, 800, 80));
        Both(@"the middle of the iPad's Dock (its keyboard's bar stands over it)", di, dt, ^BOOL { return fabs(DMDockCenterX() - 590) < 0.5; });
        Both(@"the iPad's Dock is on its screen", di, dt, ^BOOL { return DMDockOnScreen(); });
        di.subviews[0].frame = CGRectMake(290, 830, 600, 70); UIScreen *same = [UIScreen new]; same.bounds = ipad.bounds; UIWindow *ds = Dock(same, CGRectMake(290, 740, 600, 70));
        Both(@"  ... behind a full-screen app it is not, also with a display of the iPad's size whose Dock is out", di, ds, ^BOOL { return !DMDockOnScreen(); });
        // ---- the status bar's window: covers, the App Library, the App Switcher go by it
        UIWindow *si = Win([UIStatusBarWindow class], ipad), *st = Win([UIStatusBarWindow class], gTV);
        Both(@"the status bar's window is the iPad's", si, st, ^BOOL { return DMStatusBarWindow() == si; });
        si.hidden = YES; Both(@"  ... hidden there: none, never the display's", si, st, ^BOOL { return DMStatusBarWindow() == nil; });
        // ---- the on-screen keyboard
        UIWindow *ki = Win([UITextEffectsWindow class], ipad), *kt = Win([UITextEffectsWindow class], gTV);
        UIView *hi = [UIInputSetHostView new], *ht = [UIInputSetHostView new]; hi.frame = CGRectMake(0, 820, 1180, 380); ht.frame = CGRectMake(0, 460, 1180, 360); [ki addSubview:hi]; [kt addSubview:ht];
        Both(@"a keyboard on the display covers nothing of the iPad (its Dock and its windows stay)", ki, kt, ^BOOL { return DMMeasureKeyboardHosts(NULL, NULL, NULL, NULL, NULL) == 0; });
        hi.frame = CGRectMake(0, 440, 1180, 380);
        Both(@"  ... the iPad's own does", ki, kt, ^BOOL { return fabs(DMMeasureKeyboardHosts(NULL, NULL, NULL, NULL, NULL) - 380) < 0.5; });
        // ---- the three dots in the bar
        UIView *bi = Bar(ipad, YES), *bt = Bar(gTV, YES); BOOL (^on)(UIView *, CGFloat) = ^BOOL(UIView *bar, CGFloat x) { return DMPointOnMultitaskingDots(bar, CGPointMake(x, 10)); };
        UIView *top = Dots(ipad, 590, 0), *slide = Dots(ipad, 900, 24), *low = Dots(ipad, 300, 380), *tvd = Dots(gTV, 960, 0);
        gDotsViews = [NSHashTable weakObjectsHashTable]; for (UIView *v in @[top, slide, low, tvd]) [gDotsViews addObject:v];
        Check(on(bi, 590) && on(bi, 560) && !on(bi, 500), @"a touch on the dots in the iPad's bar is theirs, beside them it is the bar's (as before)");
        BOOL (^at_)(UIView *, CGFloat, CGFloat) = ^BOOL(UIView *bar, CGFloat x, CGFloat y) { return DMPointOnMultitaskingDots(bar, CGPointMake(x, y)); };
        Check(at_(bi, 900, 26) && at_(bi, 900, 34), @"  ... Slide Over's dots, a little below the bar: theirs too (as before)");
        { UIView *half = Dots(ipad, 1050, 14); [gDotsViews addObject:half]; Check(!at_(bi, 1050, 3) && at_(bi, 1050, 12), @"  ... dots half in the bar: they have 17 pt above their middle, no more"); [gDotsViews removeObject:half]; }
        Check(!at_(bi, 900, 20) && !at_(bi, 900, 23.5) && at_(bi, 590, 23), @"  ... the whole height of the bar above them, its lower half too (698)");
        Check(!on(bi, 900) && !on(bi, 880), @"  ... the bar's title drawn above those is the bar's (680: a click on it did nothing)");
        Check(on(bt, 960) && on(bt, 990) && !on(bt, 1000) && at_(bt, 960, 30), @"  ... a display's dots are where they are, whichever way the iPad stands (680)");
        Check(!on(bi, 300), @"  ... over a window that stands lower down: the bar's (nothing happened there)");
        Check(!on(bi, 960) && on(bt, 960) && !on(bt, 590), @"  ... each display's bar asks its own dots only");
        // ---- the Wi-Fi password sheet
        for (int order = 0; order < 2; order++) {
            NSString *o = order ? @"the display's bar first" : @"the iPad's bar first";
            gCopies = (id)[NSMutableArray array]; [(id)gCopies addObjectsFromArray:order ? @[bt, bi] : @[bi, bt]];
            Check(DMWiFiSheetHost() == bi.window, [@"the Wi-Fi password is asked for on the iPad, " stringByAppendingString:o]);
            ((UIView *)objc_getAssociatedObject(bi, kWiFiButtonKey)).hidden = YES;
            Check(DMWiFiSheetHost() == bi.window, [@"  ... also while only the display's bar shows the Wi-Fi icon, " stringByAppendingString:o]);
            ((UIView *)objc_getAssociatedObject(bi, kWiFiButtonKey)).hidden = NO; bi.window.hidden = YES;
            Check(DMWiFiSheetHost() == nil, [@"  ... no bar on the iPad's screen: none (Settings opens), " stringByAppendingString:o]);
            bi.window.hidden = NO;
        }
        // ---- a point of the iPad: is the Finder window there uncovered (a click, a scroll), is it on our keyboard
        gNativeLayer = Win([TOther class], ipad); gNativeLayer.windowLevel = -1; UIWindow *ai = Win([TOther class], ipad), *at = Win([TOther class], gTV); ai.windowLevel = at.windowLevel = 5;
        UIView *ci = [TBar new], *ct = [TBar new]; ci.frame = CGRectMake(600, 100, 300, 300); ct.frame = CGRectMake(100, 100, 300, 300); [ai addSubview:ci]; [at addSubview:ct];
        Both(@"an app of the iPad covers what lies behind it (as before)", ai, at, ^BOOL { return DMNativeWindowTaking(CGPointMake(700, 200), -1) == ai; });
        Both(@"  ... an app of the display at the same numbers does not: a click or a scroll reaches the Finder window", ai, at, ^BOOL { return DMNativeWindowTaking(CGPointMake(200, 200), -1) == nil; });
        gOwnKeyboardFrame = CGRectMake(0, 440, 1180, 380); hi.frame = CGRectMake(0, 440, 1180, 380); ht.frame = CGRectMake(0, 100, 1180, 300);
        Both(@"a key of our keyboard on the iPad is a key (as before)", ki, kt, ^BOOL { return DMPointOnOwnKeyboard(CGPointMake(300, 600)); });
        Both(@"  ... a point where only the display has a keyboard is not", ki, kt, ^BOOL { return !DMPointOnOwnKeyboard(CGPointMake(300, 200)); });
        Both(@"asked for the display (a reply in a banner there): its own keyboard, never the iPad's (706)", ki, kt, ^BOOL { return DMPointOnKeyboardOf(CGPointMake(300, 200), gTV) && !DMPointOnKeyboardOf(CGPointMake(300, 600), gTV); });
        gOwnKeyboardFrame = CGRectZero; Both(@"  ... also while the iPad has none", ki, kt, ^BOOL { return DMPointOnKeyboardOf(CGPointMake(300, 200), gTV) && !DMPointOnOwnKeyboard(CGPointMake(300, 600)); });
        ht.frame = CGRectMake(0, 100, 1180, 55); Both(@"  ... and a hardware keyboard's bar there is no key", ki, kt, ^BOOL { return !DMPointOnKeyboardOf(CGPointMake(300, 120), gTV); });
        gOwnKeyboardFrame = CGRectMake(0, 440, 1180, 380);
        hi.frame = CGRectMake(0, 820, 1180, 380); ht.frame = CGRectMake(0, 460, 1180, 360);
        Both(@"the docked keyboard our Dock steps aside for is the iPad's", ki, kt, ^BOOL { return CGRectIsEmpty(DMDockedKeyboardShown(NULL)); });
        // ---- our keyboard or a desktop menu is up: the iPad's Dock goes under it
        di.windowLevel = dt.windowLevel = 25;
        Both(@"the iPad's Dock goes under our keyboard, the display's stays", di, dt, ^BOOL { DMDesktopDockUnder(@"keyboard", YES, 6); BOOL ok = di.windowLevel == 6 && dt.windowLevel == 25; DMDesktopDockUnder(@"keyboard", NO, 6); return ok && di.windowLevel == 25 && dt.windowLevel == 25; });
        dt.keyWindow = YES; Both(@"a search typed in the display's Dock is not one in the iPad's: that one still goes under our keyboard (681)", di, dt, ^BOOL { return !DMKeyboardForTheDock(); });
        di.keyWindow = YES; Both(@"  ... one in the iPad's Dock is, as before", di, dt, ^BOOL { return DMKeyboardForTheDock(); }); di.keyWindow = dt.keyWindow = NO;
        // ---- a Dock folder in the iPad's Finder menu
        UIWindowScene *sci = [UIWindowScene new], *sct = [UIWindowScene new]; sci.screen = ipad; sci.windows = @[di]; sci.floatingDockController = @"iPad"; sct.screen = gTV; sct.windows = @[dt]; sct.floatingDockController = @"display";
        BOOL all = YES; for (NSArray *l in @[@[sci, sct], @[sct, sci]]) { UIApplication.sharedApplication.connectedScenes = l; all &= [DMFFFloatingDockController() isEqual:@"iPad"]; }
        Check(all, @"a Dock folder opened from the iPad's menu belongs to the iPad's Dock");
        // ---- 680: the height of the iPad's Dock while it cannot be measured, and Activity Monitor dragged about in it
        SBFloatingDockController *fi = [SBFloatingDockController new], *ft = [SBFloatingDockController new]; fi.floatingDockHeight = 90; ft.floatingDockHeight = 130;
        TDockRoot *ri = [TDockRoot new], *rt = [TDockRoot new]; ri.delegate = fi; rt.delegate = ft; di.rootViewController = ri; dt.rootViewController = rt;
        gWindows = @[dt]; Check(DMSpringBoardDockHeight() == 0, @"the iPad's Dock not there yet: no height, never the display's");
        Both(@"the height of the iPad's Dock, asked when it is out of sight", di, dt, ^BOOL { return DMSpringBoardDockHeight() == 90; });
        Both(@"Activity Monitor dragged inside the iPad's Dock: it is that Dock it is let go in", di, dt, ^BOOL { return DMAMDockPlatter() == di.subviews[0]; });
        printf("test-whosescreen: %d checks, %d fail\n", checks, fails);
    }
    return fails ? 1 : 0;
}
@interface NSMutableArray (All) @end
@implementation NSMutableArray (All) - (NSArray *)allObjects { return self; } @end
