// DockHomeBar.m -- Settings > Mac Settings > Home Bar on: a working home bar under our Dock (1.9.3, KT 18 Dec: "Can we not make it so that when home bar
// is toggled on, it always appears under the dock?"). The places are common/DockHomeBarRule.h's; the switch and iPadOS's own bars are
// macsettings/HomeBar.x's.
//
// Why ours is needed at all: SpringBoard makes a home bar only for a full-screen app or window (its switcher keeps one per app layout). The Home Screen
// and a desktop of windows have none on 15 to 18, on any window engine.
// What it is: SpringBoard's own bar view (SBHomeGrabberView, 15 to 18: its look, its colour over light and dark, its pointer shape, its answer to a
// finger), held in the Dock's own view. So it comes, goes and turns with the Dock: auto-hide, the keyboard, the App Library, every engine.
// What it does: a click on it is the user's Home, SpringBoard's own single press of the Home button (MacStatusBar's MSBDDockHomeBarHome). Everything that
// hangs on going Home hears it there as it hears a real press: Home Minimizes Windows, Adapt to Trackpad & Mouse, Stage Manager's Home rule, the Mac
// Switcher, pinned windows. Nothing of those is made again here. (SpringBoard's switcher answers a click only for bars it made itself, so a bar held here
// without a receiver of its own would do nothing.) The swipe up from the bottom edge is SpringBoard's own gesture at the edge: it needs no bar.
// Where iPadOS shows its own bar (a full-screen app or window) ours is away and the Dock keeps its own gap.
// With the switch off there is no view, no hook and no timer: this part only listens for the switch.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <dlfcn.h>
#import <notify.h>
#import <unistd.h>
#import "DMLog.h"
#include "../common/DockHomeBarRule.h"
#include "../common/PixelGrid.h"
#include "../common/ReduceMotion.h"
#define DM_FEATURE_MARK(name) do { static const char *const dmFeatureMark = "msbd-feature:" name; __asm__ volatile("" :: "r"(dmFeatureMark)); } while (0)   // (release-build feature marker, see statusbar/StatusBar.x)

#define kDMHomeBarDomain CFSTR("com.besiktasliseba.machomebar")
#define kDMHomeBarChanged "com.besiktasliseba.machomebar/changed"
#define kDMHomeBarPill "com.besiktasliseba.machomebar.pill"                    // (state 1: this iPad has no home bar, 2: it has one -- HomeBar.x)
#define kDMHomeBarPillChanged "com.besiktasliseba.machomebar.pill.changed"
#define kDMHomeBarPadBarNote @"MSBDPadHomeBar"                                   // (HomeBar.x, in SpringBoard: a bar of iPadOS's own came, went or changed)

// ---- the bar's view and the two views around it ----
// The Dock (or, with the Dock at a side, the Dock's root view) holds an MSBDDockHomeBarView, which holds SpringBoard's bar view and says how much of the
// screen's edge is the bar's. No touch stops at it.
@interface MSBDDockHomeBarView : UIView
@property (nonatomic, strong) UIView *bar;
@property (nonatomic) CGFloat stripTop, stripBottom;   // (in the bar view's coordinates: the Dock's lower edge and the screen's)
@property (nonatomic) CGFloat travel;                  // (from its place to below the screen's edge)
@property (nonatomic) BOOL shown;
@end
@implementation MSBDDockHomeBarView
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *v = [super hitTest:point withEvent:event];
    return v == self ? nil : v;
}
@end
static MSBDDockHomeBarView *DMHomeBarHostOf(id bar) {
    UIView *h = [bar isKindOfClass:[UIView class]] ? ((UIView *)bar).superview : nil;
    return [h isKindOfClass:[MSBDDockHomeBarView class]] ? (MSBDDockHomeBarView *)h : nil;
}
// SpringBoard's bar view with a click area that stays in the strip under the Dock: MSBDDockHomeGrabber, a subclass made here at run time (SBHomeGrabberView
// is SpringBoard's). Each iPadOS asks another method for the area; the ones this SpringBoard has, in exactly the shape read, are narrowed.
// The answer is narrowed, never an area that is there already: SpringBoard lays the bar out again after every change of its area (iPadOS 18).
static Class gHomeBarBase = Nil;
static int gHomeBarAsked = 0;            // (SpringBoard's questions for the area in this turn of the main thread)
static bool gHomeBarSilent = false;      // (it asked without end: no area any more, until the switch is changed or a new bar is made)
static BOOL DMHomeBarStrip(id bar, CGFloat *top, CGFloat *bottom) {   // (NO: not under our Dock, SpringBoard's own area)
    MSBDDockHomeBarView *h = DMHomeBarHostOf(bar);
    if (!h) return NO;
    static bool counting = false;
    if (!counting) { counting = true; dispatch_async(dispatch_get_main_queue(), ^{ counting = false; gHomeBarAsked = 0; }); }
    BOOL was = gHomeBarSilent, may = MSBDDockHomeBarMayAnswer(&gHomeBarAsked, &gHomeBarSilent);
    if (gHomeBarSilent && !was) DMLog(@"[dockhomebar] SpringBoard asked for the bar's click area without end: no click area for this bar");
    *top = may ? h.stripTop : 0.0;
    *bottom = may ? h.stripBottom : 0.0;
    return YES;
}
static CGRect DMHomeBarHitRect(id self, SEL _cmd) {   // (-_pointerInteractionHitTestRect 15 to 18, -_calculateGrabberHitTestRect 17)
    struct objc_super up = { self, gHomeBarBase };
    CGRect r = ((CGRect (*)(struct objc_super *, SEL))objc_msgSendSuper)(&up, _cmd);
    CGFloat top, bottom;
    return DMHomeBarStrip(self, &top, &bottom) ? MSBDDockHomeBarHitIn(r, top, bottom) : r;
}
static BOOL DMHomeBarHitTest(id self, SEL _cmd, CGPoint p) {   // (-_bounceHitTest: 15 and 16, -_grabberHitTest: 17: the system gesture's own look for the bar under a click)
    CGFloat top, bottom;
    if (DMHomeBarStrip(self, &top, &bottom) && (!(bottom > top) || !MSBDDockHomeBarHitsAt(p.y, top, bottom))) return NO;
    struct objc_super up = { self, gHomeBarBase };
    return ((BOOL (*)(struct objc_super *, SEL, CGPoint))objc_msgSendSuper)(&up, _cmd, p);
}
#define DM_MARGINS "standardHomeAffordanceHitTestRectOutsetsForHomeAffordanceInteraction:"
#define DM_BARFRAME "homeAffordanceFrameForHomeAffordanceInteraction:"
#define DM_TAKESCLICKS "setHomeAffordanceInteractionEnabled:"
// (18: SpringBoard's interaction keeps the area itself and asks its bar for the margins; also for the wider ones while it waits for a second tap, which its
// own bar does not answer: the same strip)
static UIEdgeInsets DMHomeBarMargins(id self, SEL _cmd, id interaction) {
    struct objc_super up = { self, gHomeBarBase };
    UIEdgeInsets m = ((UIEdgeInsets (*)(struct objc_super *, SEL, id))objc_msgSendSuper)(&up, sel_registerName(DM_MARGINS), interaction);
    CGFloat stripTop, stripBottom;
    if (!DMHomeBarStrip(self, &stripTop, &stripBottom)) return m;
    CGRect bar = ((CGRect (*)(id, SEL, id))objc_msgSend)(self, sel_registerName(DM_BARFRAME), interaction);
    double top = m.top, bottom = m.bottom;
    MSBDDockHomeBarMargins(bar, stripTop, stripBottom, &top, &bottom);
    return UIEdgeInsetsMake(top, m.left, bottom, m.right);
}
static BOOL DMHomeBarShape(Class c, const char *sel, const char *enc) {
    Method m = c ? class_getInstanceMethod(c, sel_registerName(sel)) : NULL;
    const char *e = m ? method_getTypeEncoding(m) : NULL;
    if (e && strcmp(e, enc)) DMLog([NSString stringWithFormat:@"[dockhomebar] -%s is here as %s, not as %s", sel, e, enc]);
    return e && !strcmp(e, enc);
}
#define DM_RECT "{CGRect={CGPoint=dd}{CGSize=dd}}"
static Class DMHomeBarClass(void) {   // (Nil: SpringBoard's bar is not as read here -- no bar of ours, the Dock as without the switch)
    static Class made = Nil;
    static BOOL tried = NO;
    if (tried) return made;
    tried = YES;
    Class base = objc_getClass("SBHomeGrabberView");
    if (!base || ![base isSubclassOfClass:[UIView class]] || !DMHomeBarShape(base, "suggestedSizeForContentWidth:", "{CGSize=dd}24@0:8d16")
        || !DMHomeBarShape(base, "suggestedEdgeSpacing", "d16@0:8") || !DMHomeBarShape(base, "setPointerClickDelegate:", "v24@0:8@16")) {
        DMLog(@"[dockhomebar] SpringBoard's home bar view is not as expected here: no bar under the Dock");
        return Nil;
    }
    gHomeBarBase = base;
    Class c = objc_allocateClassPair(base, kMSBDDockHomeBarClass, 0);
    if (!c) return Nil;
    NSMutableString *in = [NSMutableString string];
    const struct { const char *sel, *enc; IMP imp; } narrow[] = {
        { "_pointerInteractionHitTestRect", DM_RECT "16@0:8", (IMP)DMHomeBarHitRect },
        { "_calculateGrabberHitTestRect", DM_RECT "16@0:8", (IMP)DMHomeBarHitRect },
        { "_bounceHitTest:", "B32@0:8{CGPoint=dd}16", (IMP)DMHomeBarHitTest },
        { "_grabberHitTest:", "B32@0:8{CGPoint=dd}16", (IMP)DMHomeBarHitTest },
    };
    for (size_t i = 0; i < sizeof narrow / sizeof narrow[0]; i++) {
        if (!DMHomeBarShape(base, narrow[i].sel, narrow[i].enc)) continue;
        class_addMethod(c, sel_registerName(narrow[i].sel), narrow[i].imp, narrow[i].enc);
        [in appendFormat:@" %s", narrow[i].sel];
    }
    const char *margins = "{UIEdgeInsets=dddd}24@0:8@16";
    if (DMHomeBarShape(base, DM_MARGINS, margins) && DMHomeBarShape(base, DM_BARFRAME, DM_RECT "24@0:8@16")) {
        class_addMethod(c, sel_registerName(DM_MARGINS), (IMP)DMHomeBarMargins, margins);
        class_addMethod(c, sel_registerName("expandedHomeAffordanceHitTestRectOutsetsForHomeAffordanceInteraction:"), (IMP)DMHomeBarMargins, margins);
        [in appendString:@" " DM_MARGINS];
    }
    objc_registerClassPair(c);
    DMLog([NSString stringWithFormat:@"[dockhomebar] the bar's click area is narrowed in:%@", in.length ? in : @" nothing"]);
    made = c;
    return made;
}

// ---- a click on it: Home ----
@interface MSBDDockHomeBarClicks : NSObject
@end
@implementation MSBDDockHomeBarClicks
// (SpringBoard's own message to a bar's pointerClickDelegate, 15 to 18)
- (void)homeGrabberViewDidReceiveClick:(UIView *)bar {
    MSBDDockHomeBarView *h = DMHomeBarHostOf(bar);
    if (!h.shown) return;
    static CFTimeInterval last = -100;
    CFTimeInterval now = CACurrentMediaTime();
    if (now - last < 0.3) return;   // (one click, however many of its gestures end)
    last = now;
    DM_FEATURE_MARK("dock-home-bar-click");
    // (the press itself is MacStatusBar's: Guided Access asked, never marked as our own Home; found with dlsym, that part may load after the Dock)
    int (*home)(void) = (int (*)(void))dlsym(RTLD_DEFAULT, "MSBDDockHomeBarHome");
    int did = home ? home() : -1;
    DMLog([NSString stringWithFormat:@"[dockhomebar] a click on the bar: Home (%d)", did]);
    if (did >= 0) return;
    // (without that part: SpringBoard's own simulated press, as it is there on this iPadOS)
    id sb = [UIApplication sharedApplication];
    SEL plain = sel_registerName("_simulateHomeButtonPress"), with = sel_registerName("_simulateHomeButtonPressWithCompletion:");
    if ([sb respondsToSelector:plain]) ((void (*)(id, SEL))objc_msgSend)(sb, plain);
    else if ([sb respondsToSelector:with]) ((void (*)(id, SEL, id))objc_msgSend)(sb, with, ^{});
}
@end

// ---- whether there is one ----
static int gHomeBarOn = 0;                  // the switch (0 off; read at the start and at each change)
static BOOL gHomeBarHasPill = NO;           // this iPad has a home bar at all (never one on an iPad with a Home button)
static BOOL gHomeBarUp = NO;                // SpringBoard is up: its bar view may be made
static BOOL gHomeBarBroken = NO;            // it could not be made here
static BOOL gHomeBarPadBar = NO;            // iPadOS shows its own at the bottom now
static int gHomeBarEnv = 0;                 // where SpringBoard was at the last look
static double gHomeBarSince = 0;            // (how often iPadOS's bar came and went since the last step between Home, the App Switcher and an app)
static int gHomeBarChanges = 0;
static BOOL gHomeBarHeld = NO;              // (too often: ours stays away until the next step)
static NSHashTable<UIView *> *gHomeBarPadBars = nil;   // iPadOS's own bars, as HomeBar.x told of them
static __weak MSBDDockHomeBarView *gHomeBarHost = nil;
static CGFloat gHomeBarHeight = 0, gHomeBarEdge = -1;   // SpringBoard's own numbers, once its view was made
extern void DMDockHomeBarRelayoutDock(void);   // (Dock.x: every Dock laid out now)
extern BOOL DMDockHomeBarDockOut(void);        // (Dock.x: the iPad's Dock is on the screen)

static BOOL DMHomeBarReadSwitch(void) {
    CFPreferencesSynchronize(kDMHomeBarDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("showHomeBar"), kDMHomeBarDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL on = v && CFGetTypeID(v) == CFBooleanGetTypeID() && CFBooleanGetValue(v);
    if (v) CFRelease(v);
    return on;
}
static BOOL DMHomeBarReadPill(void) {
    static int token = 0;
    if (!token && notify_register_check(kDMHomeBarPill, &token) != NOTIFY_STATUS_OK) { token = 0; return NO; }
    uint64_t v = 0;
    notify_get_state(token, &v);
    return v == 2;
}
static int DMHomeBarEnvironment(void) {   // (WindowAPIRule.h: 1 Home, 2 App Switcher, 3 app, -1 not known, -2 locked)
    static int (*env)(void) = NULL;
    static int tries = 0;
    if (!env && tries < 40) { tries++; env = (int (*)(void))dlsym(RTLD_DEFAULT, "MSBDKeyPilotHomeEnvironmentV1"); }
    return env ? env() : -1;
}
// iPadOS's own bar on the iPad's bottom edge now. On the Home Screen there is none: a bar still there is on its way out with its app.
static BOOL DMHomeBarPadBarNow(int env) {
    if (env == 1) return NO;
    if (env == -2) return gHomeBarPadBar;   // (locked: the Dock is not to be seen; as it was)
    for (UIView *bar in gHomeBarPadBars) {
        UIWindow *w = bar.window;
        UIScreen *s = w.windowScene.screen ?: w.screen;
        if (!w || s != [UIScreen mainScreen]) continue;
        CGFloat alpha = 1.0;
        for (UIView *u = bar; u && alpha >= 0.05; u = u.superview) alpha = u.hidden ? 0.0 : alpha * u.alpha;
        if (MSBDDockHomeBarIsPadBar([bar convertRect:bar.bounds toCoordinateSpace:s.coordinateSpace], alpha, s.bounds.size)) return YES;
    }
    return NO;
}
static int DMHomeBarSmallGap(void) {   // (a small Gap to Screen Edge: the Dock makes the room the bar needs. Debug builds can show the other way, for the pictures)
#if DEBUG
    if (access("/tmp/msb-homebar-overlap", F_OK) == 0) return MSBDDockHomeBarOverlap;
#endif
    return MSBDDockHomeBarFloorGap;
}
static MSBDDockHomeBarPlace DMHomeBarPlaceFor(int side, BOOL otherDisplay, CGFloat gap, CGSize screen, CGFloat width) {
    MSBDDockHomeBarFacts f = { .homeBarOn = gHomeBarOn == 1, .deviceHasHomeBar = gHomeBarHasPill && gHomeBarUp && !gHomeBarBroken, .ourDockOn = true, .ipadOwnBar = gHomeBarPadBar,
        .otherDisplay = otherDisplay, .dockPosition = side, .dockBottomGap = gap, .screen = screen, .barWidth = width, .barHeight = gHomeBarHeight, .smallGap = DMHomeBarSmallGap() };
    return MSBDDockHomeBarPlacement(f);
}
// The gap this Dock is laid out with (Dock.x, where Gap to Screen Edge is applied): the setting, or the room the bar needs when that is more. side: the
// Dock's side (common/DockSide.h), 0 the bottom.
CGFloat DMDockHomeBarGap(CGFloat gap, int side, BOOL otherDisplay) {
    if (gHomeBarOn != 1 || side || otherDisplay) return gap;
    CGSize s = [UIScreen mainScreen].bounds.size;
    return DMHomeBarPlaceFor(0, NO, gap, s, 1.0).dockGap;   // (the gap does not depend on the bar's width)
}

// ---- its view: made, placed, brought and taken away ----
static MSBDDockHomeBarView *DMHomeBarMake(void) {
    static MSBDDockHomeBarClicks *clicks = nil;
    Class c = DMHomeBarClass();
    if (!c) { gHomeBarBroken = YES; return nil; }
    UIView *bar = nil;
    gHomeBarSilent = false;
    @try {
        bar = ((UIView *(*)(id, SEL, CGRect))objc_msgSend)([c alloc], @selector(initWithFrame:), CGRectZero);
        if (!clicks) clicks = [MSBDDockHomeBarClicks new];
        if (bar) ((void (*)(id, SEL, id))objc_msgSend)(bar, sel_registerName("setPointerClickDelegate:"), clicks);
        // (18: a bar takes no click until its owner says so; SpringBoard's switcher says it only to its own bars. Before 18 there is no such switch)
        if (bar && DMHomeBarShape(gHomeBarBase, DM_TAKESCLICKS, "v20@0:8B16")) ((void (*)(id, SEL, BOOL))objc_msgSend)(bar, sel_registerName(DM_TAKESCLICKS), YES);
        gHomeBarEdge = bar ? ((CGFloat (*)(id, SEL))objc_msgSend)(bar, sel_registerName("suggestedEdgeSpacing")) : -1.0;
    } @catch (NSException *e) {
        DMLog([NSString stringWithFormat:@"[dockhomebar] SpringBoard's bar view could not be made: %@", e.reason]);
        bar = nil;
    }
    if (![bar isKindOfClass:[UIView class]] || !isfinite(gHomeBarEdge) || gHomeBarEdge < 0.0 || gHomeBarEdge > 40.0) { gHomeBarBroken = YES; return nil; }
    MSBDDockHomeBarView *h = [[MSBDDockHomeBarView alloc] initWithFrame:CGRectZero];
    h.accessibilityIdentifier = @"MSBDDockHomeBar";
    h.bar = bar;
    [h addSubview:bar];
    DM_FEATURE_MARK("dock-home-bar");
    return h;
}
static CGSize DMHomeBarSize(UIView *bar, CGFloat width) {
    return ((CGSize (*)(id, SEL, CGFloat))objc_msgSend)(bar, sel_registerName("suggestedSizeForContentWidth:"), width);
}
static void DMHomeBarTakeAway(MSBDDockHomeBarView *h) {
    if (!h || !h.shown) return;
    h.shown = NO;
    __weak MSBDDockHomeBarView *weak = h;
    void (^gone)(BOOL) = ^(BOOL done) {   // (away: the view goes with it, SpringBoard's own bars do the same)
        MSBDDockHomeBarView *x = weak;
        if (!x || x.shown) return;
        [x removeFromSuperview];
        if (gHomeBarHost == x) gHomeBarHost = nil;
    };
    if (!h.window) { gone(YES); return; }
    CGFloat down = h.travel;
    MSBAnimate(kMSBDLeaveTime, 0, 0, UIViewAnimationOptionCurveEaseIn | UIViewAnimationOptionBeginFromCurrentState, ^{ h.transform = CGAffineTransformMakeTranslation(0, down); }, gone);
}
// A Dock has laid out (Dock.x, the iPad's own only): the bar under it. dock: the Dock's view (its lower edge is the screen's); root: the Dock's root view,
// upright and as large as the screen, for a Dock at a side; gap: Gap to Screen Edge as set, below 0 with the Dock part switched off.
void DMDockHomeBarLaidOut(UIView *dock, UIView *root, int side, CGFloat gap) {
    MSBDDockHomeBarView *h = gHomeBarHost;
    if (gHomeBarOn != 1 && !h) return;
    UIView *in = side ? root : dock;
    if (!(gap >= 0.0) || !in.window || (side && !DMDockHomeBarDockOut())) { DMHomeBarTakeAway(h); return; }
    CGSize now = [UIScreen mainScreen].bounds.size;
    CGFloat width = in.bounds.size.width, scale = MSBDLayoutScaleForScreen([UIScreen mainScreen]);
    // (during a turn the Dock is laid out for its new width while the screen still reports the old side: the Dock's width says which side is up)
    CGFloat longSide = MAX(now.width, now.height), shortSide = MIN(now.width, now.height);
    CGSize screen = fabs(width - longSide) < 1.0 ? CGSizeMake(longSide, shortSide) : fabs(width - shortSide) < 1.0 ? CGSizeMake(shortSide, longSide) : now;
    if (CGRectIsNull(DMHomeBarPlaceFor(side, NO, gap, screen, width / 4.0).bar)) { DMHomeBarTakeAway(h); return; }
    BOOL comes = !h || !h.shown;
    if (!h) h = DMHomeBarMake();
    CGSize size = h ? DMHomeBarSize(h.bar, width) : CGSizeZero;
    if (!(size.width > 0.0) || !(size.height > 0.0)) {   // (not here: the Dock, laid out for a bar a moment ago, takes its own gap again)
        gHomeBarBroken = YES;
        DMHomeBarTakeAway(gHomeBarHost);
        dispatch_async(dispatch_get_main_queue(), ^{ DMDockHomeBarRelayoutDock(); });
        return;
    }
    BOOL first = gHomeBarHeight <= 0.0 && fabs(size.height - kMSBDDockHomeBarHeight) > 0.01;
    gHomeBarHeight = size.height;
    MSBDDockHomeBarPlace p = DMHomeBarPlaceFor(side, NO, gap, screen, size.width);
    if (CGRectIsNull(p.bar)) { DMHomeBarTakeAway(h); return; }
    CGFloat bottom = CGRectGetMaxY(in.bounds);
    CGRect bar = CGRectMake(CGRectGetMinX(in.bounds) + p.bar.origin.x, MSBDPixelRound(p.bar.origin.y - screen.height + bottom, scale), p.bar.size.width, p.bar.size.height);
    CGRect f = MSBDDockHomeBarViewFrame(bar, width, gHomeBarEdge);
    if (CGRectIsNull(f)) return;
    BOOL fresh = h.superview != in;
    CGFloat stripTop = side ? -CGFLOAT_MAX : bottom - p.dockGap - f.origin.y, stripBottom = side ? CGFLOAT_MAX : bottom - f.origin.y + 1.0;   // (at a side no Dock is over it: SpringBoard's own area)
    if (stripTop != h.stripTop || stripBottom != h.stripBottom) [h.bar setNeedsLayout];   // (18 asks for the area only in the bar's layout)
    h.stripTop = stripTop;
    h.stripBottom = stripBottom;
    h.travel = bottom - f.origin.y + 2.0;
    gHomeBarHost = h;
    void (^place)(void) = ^{
        h.bounds = CGRectMake(0, 0, f.size.width, f.size.height);
        h.center = CGPointMake(CGRectGetMidX(f), CGRectGetMidY(f));
        h.bar.frame = h.bounds;
    };
    if (fresh) {   // (new here: it stands below the screen's edge first; one on its way out turns round where it is)
        CGFloat down = h.travel;
        [UIView performWithoutAnimation:^{ [in addSubview:h]; place(); h.transform = comes ? CGAffineTransformMakeTranslation(0, down) : CGAffineTransformIdentity; [h.bar setNeedsLayout]; [h.bar layoutIfNeeded]; }];
    } else place();   // (with the Dock, in the same animation: a slider moves both at once, the switch and iPadOS's own bar with the spring)
    if (comes) {
        h.shown = YES;
        MSBAnimateSpring(kMSBDSpringCalm, 0, UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, ^{ h.transform = CGAffineTransformIdentity; }, nil);
        DMLog([NSString stringWithFormat:@"[dockhomebar] the bar comes: %@ in %@ (gap set %.1f, laid out %.1f, side %d, edge spacing %.1f)", NSStringFromCGRect(bar), NSStringFromClass([in class]), gap, p.dockGap, side, gHomeBarEdge]);
    }
    if (first) dispatch_async(dispatch_get_main_queue(), ^{ DMDockHomeBarRelayoutDock(); });   // (this SpringBoard's bar has another height than the one the Dock was just laid out for)
}

// ---- when it changes ----
static void DMHomeBarRelayout(BOOL animated) {
    if (!animated) { DMDockHomeBarRelayoutDock(); return; }
    MSBAnimateSpring(kMSBDSpringCalm, 0, UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, ^{ DMDockHomeBarRelayoutDock(); }, nil);
}
static void DMHomeBarStep(int env) { gHomeBarEnv = env; gHomeBarChanges = 0; gHomeBarHeld = NO; }
static void DMHomeBarLook(NSString *why) {
    int env = DMHomeBarEnvironment();
    if (env != gHomeBarEnv) DMHomeBarStep(env);
    if (gHomeBarHeld) return;
    BOOL pad = gHomeBarOn == 1 && DMHomeBarPadBarNow(env);
    if (pad == gHomeBarPadBar) return;
    gHomeBarPadBar = pad;
    if (MSBDDockHomeBarRestless(CACurrentMediaTime(), &gHomeBarSince, &gHomeBarChanges)) {
        gHomeBarHeld = gHomeBarPadBar = YES;
        DMLog(@"[dockhomebar] iPadOS's own bar came and went too often: ours stays away until the next step");
    }
    DMLog([NSString stringWithFormat:@"[dockhomebar] %@: iPadOS's own bar is %@ (environment %d)", why, pad ? @"there, ours goes" : @"away, ours comes", env]);
    DMHomeBarRelayout(DMDockHomeBarDockOut());
}
// (a bar of iPadOS's own changed: looked at once it has settled. Its coming waits a moment longer -- an app that opens sends the Dock away by itself, and a
//  Dock that let itself down first would be seen to jump)
static void DMHomeBarLookSoon(void) {
    static BOOL waiting = NO;
    if (waiting) return;
    waiting = YES;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (gHomeBarPadBar) DMHomeBarLook(@"iPadOS's bar changed");
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.45 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ waiting = NO; DMHomeBarLook(@"iPadOS's bar settled"); });
    });
}
// The status bar's tick (4 times a second while the screen is on, Dock.x DMDockReassertLevel): only a change of place is looked at, for a bar that went
// without a word.
BOOL DMDockHomeBarOn(void) { return gHomeBarOn == 1 && gHomeBarHasPill && gHomeBarUp; }
void DMDockHomeBarTick(void) {
    if (gHomeBarOn != 1 || !gHomeBarHasPill) return;
    int env = DMHomeBarEnvironment();
    if (env != gHomeBarEnv) { DMHomeBarStep(env); DMHomeBarLookSoon(); }
}
static void DMHomeBarSwitched(void) {
    int on = DMHomeBarReadSwitch() ? 1 : 0;
    BOOL pill = DMHomeBarReadPill();
    if (on == gHomeBarOn && pill == gHomeBarHasPill) return;
    gHomeBarOn = on; gHomeBarHasPill = pill;
    gHomeBarSilent = false; gHomeBarChanges = 0; gHomeBarHeld = NO;
    if (!gHomeBarUp) return;
    gHomeBarPadBar = on && DMHomeBarPadBarNow(DMHomeBarEnvironment());
    DMLog([NSString stringWithFormat:@"[dockhomebar] Home Bar %@, this iPad %@ one", on ? @"on" : @"off", pill ? @"has" : @"does not have"]);
    DMHomeBarRelayout(DMDockHomeBarDockOut());
}
// Called once from the Dock part's constructor. The bar's view is made only when SpringBoard is up (its bar asks SpringBoard's pointer, attention and system
// gesture managers, which are not there before): 3 s after the start, as HomeBar.x reads whether the iPad has a bar.
void DMDockHomeBarStart(void) {
    gHomeBarOn = DMHomeBarReadSwitch() ? 1 : 0;
    gHomeBarPadBars = [NSHashTable weakObjectsHashTable];
    [[NSNotificationCenter defaultCenter] addObserverForName:kDMHomeBarPadBarNote object:nil queue:nil usingBlock:^(NSNotification *n) {
        if (![n.object isKindOfClass:[UIView class]] || ![NSThread isMainThread]) return;
        if (gHomeBarHost && [(UIView *)n.object isDescendantOfView:gHomeBarHost]) return;   // (never our own bar)
        [gHomeBarPadBars addObject:n.object];   // (kept with the switch still off here: switched on, HomeBar.x may tell of them before this part has read it)
        if (gHomeBarOn == 1 && gHomeBarUp && gHomeBarHasPill) DMHomeBarLookSoon();
    }];
    int token = 0;
    notify_register_dispatch(kDMHomeBarPillChanged, &token, dispatch_get_main_queue(), ^(int t) { DMHomeBarSwitched(); });
    notify_register_dispatch(kDMHomeBarChanged, &token, dispatch_get_main_queue(), ^(int t) { DMHomeBarSwitched(); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        gHomeBarUp = YES;
        gHomeBarHasPill = DMHomeBarReadPill();
        gHomeBarOn = DMHomeBarReadSwitch() ? 1 : 0;
        if (gHomeBarOn != 1 || !gHomeBarHasPill) return;
        gHomeBarEnv = DMHomeBarEnvironment();
        gHomeBarPadBar = DMHomeBarPadBarNow(gHomeBarEnv);
        DMHomeBarRelayout(DMDockHomeBarDockOut());
    });
}
