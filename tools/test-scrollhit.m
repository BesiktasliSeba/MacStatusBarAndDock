// test-scrollhit.m -- Direct-linked Mac Catalyst test of scroll routing layer-first decision (Wave 1 M11 MSBDNativeWindowFinder.o).
#import "MSBDNativeTestStubs.h"
#import <objc/runtime.h>
#import <objc/message.h>
#include <os/lock.h>

#define gNativeLayer (*MSBDNativeLayerPtr())
#define gNativeRotator (*MSBDNativeRotatorPtr())
#define gNativeWindows (*MSBDNativeWindowsPtr())
#define gNativeAway (*MSBDNativeAwayPtr())
#define gOverlay gMSBDStubOverlayView

static NSMutableArray<NSString *> *gHits;
static int gBuilds, gDecisions;
static const CGFloat kScreenW = 1366, kScreenH = 1024, kBarH = 24;

static NSMutableArray<UIWindow *> *gWindows;
static NSArray<UIWindow *> *KAllWindows(void) { gBuilds++; return [gWindows copy]; }
static NSMutableArray<NSString *> *gLog;
static void KLog(NSString *s) { [gLog addObject:s ?: @""]; }

static BOOL DMScrollOldPath(void) { return NO; }
static BOOL DMScrollNone(void) { return NO; }
#undef DMLog
#define DMLog(...) KLog(__VA_ARGS__)
#undef DMTestFlag
#define DMTestFlag(p) NO
#undef DM_FEATURE_MARK
#define DM_FEATURE_MARK(name)

static inline id DMNativeLayerHitTest(UIWindow *self, SEL _cmd, CGPoint p, UIEvent *e) { return MSBDNativeLayerHitTest(self, _cmd, p, e); }
static inline UIWindow *DMNativeWindowTaking(CGPoint p, CGFloat aboveLevel) { return MSBDNativeWindowTaking(p, aboveLevel); }

@interface KScrollEvent : UIEvent
@property (nonatomic, strong) UIWindow *tNamed;
@property (nonatomic) BOOL tAlsoToLayer;
@property (nonatomic) CGPoint tPoint;
@property (nonatomic) double tTime;
@property (nonatomic) int tAsks;
- (id)_windowServerHitTestWindow;
- (void *)_hidEvent;
- (CGPoint)locationInView:(UIView *)v;
@end
@implementation KScrollEvent {
    char _hid;
}
- (NSTimeInterval)timestamp { return _tTime; }
- (id)_windowServerHitTestWindow { _tAsks++; return _tNamed; }
- (void *)_hidEvent { return &_hid; }
- (CGPoint)locationInView:(UIView *)v { (void)[self _windowServerHitTestWindow]; return v ? [v convertPoint:_tPoint fromView:nil] : _tPoint; }
@end

static BOOL DMScrollAlsoToLayer(UIEvent *event, UIWindow *layer) { (void)layer; gDecisions++; return ((KScrollEvent *)event).tAlsoToLayer; }

#include "scrollhit-sbx.inc"

static UIView *(*gOrigWinHitTest)(UIWindow *, SEL, CGPoint, UIEvent *);
static UIView *KSwizWinHitTest(UIWindow *self, SEL _cmd, CGPoint p, UIEvent *e) {
    if ([self isKindOfClass:[UIWindow class]] && self != gNativeLayer && self != *MSBDNativePinnedLayerPtr()) {
        [gHits addObject:NSStringFromClass([self class])];
    }
    return gOrigWinHitTest(self, _cmd, p, e);
}

static BOOL KSimpleTakesPoint(DMNativeWindow *self, SEL _cmd, CGPoint q) {
    (void)_cmd;
    return CGRectContainsPoint(self.bounds, q);
}

static NSMutableDictionary<NSString *, Class> *gClasses;
static Class KClass(NSString *name, Class base) {
    NSString *safeName = [@"KTest_" stringByAppendingString:name];
    Class c = gClasses[name];
    if (!c) {
        c = objc_getClass(name.UTF8String);
        if (!c || [name isEqualToString:@"UIView"] || [name isEqualToString:@"UIControl"] || [name isEqualToString:@"UITableView"]) {
            if ([name isEqualToString:@"UIView"] || [name isEqualToString:@"UIControl"] || [name isEqualToString:@"UITableView"]) c = NSClassFromString(name) ?: base;
            else {
                c = objc_allocateClassPair(base, name.UTF8String, 0) ?: objc_allocateClassPair(base, safeName.UTF8String, 0);
                if (c) objc_registerClassPair(c);
                else c = base;
            }
        }
        gClasses[name] = c;
    }
    return c;
}

static UIWindow *KWindow(NSString *cls, CGFloat level) {
    UIWindow *w = [[KClass(cls, [UIWindow class]) alloc] initWithFrame:CGRectMake(0, 0, kScreenW, kScreenH)];
    w.windowLevel = level;
    w.hidden = NO;
    w.rootViewController = [UIViewController new];
    w.rootViewController.view = [[UIView alloc] initWithFrame:w.bounds];
    [w addSubview:w.rootViewController.view];
    [gWindows addObject:w];
    return w;
}

static CGRect KLocalRect(UIView *in, CGRect screenRect) {
    CGPoint origin = CGPointZero;
    for (UIView *p = in; p && ![p isKindOfClass:[UIWindow class]]; p = p.superview) {
        origin.x += p.frame.origin.x;
        origin.y += p.frame.origin.y;
    }
    return CGRectOffset(screenRect, -origin.x, -origin.y);
}

static UIView *KView(UIView *in, NSString *cls, CGRect screenRect) {
    UIView *v = [[KClass(cls, [UIView class]) alloc] initWithFrame:KLocalRect(in, screenRect)];
    v.userInteractionEnabled = YES;
    [in addSubview:v];
    return v;
}

static UIWindow *gSysGesture, *gSwitcher, *gDock, *gMenuWin, *gCC;
static UIView *gPlatter, *gDockRoot;
static void KReset(void) {
    gHits = [NSMutableArray array]; gLog = [NSMutableArray array]; gWindows = [NSMutableArray array]; gNativeWindows = [NSMutableArray array];
    gBuilds = gDecisions = 0; gOverlay = nil; gNativeAway = NO; gNativeLayer = nil; gNativeRotator = nil;
    *MSBDNativePinnedLayerPtr() = nil; *MSBDNativePinnedRotatorPtr() = nil;
}

static DMNativeWindow *gFinder;
static UIView *gList;
static void KWorld(BOOL finderActive) {
    KReset();
    KWindow(@"SBHomeScreenWindow", 1);
    gSwitcher = KWindow(@"SBMainSwitcherWindow", 3);
    gSwitcher.rootViewController.view = KView(gSwitcher, @"SBFluidSwitcherContentView", gSwitcher.frame);
    gNativeLayer = KWindow(@"MSBNativeLayer", finderActive ? 1034 : 2);
    gNativeLayer.rootViewController = [UIViewController new];
    gNativeRotator = KView(gNativeLayer, @"UIView", gNativeLayer.frame);
    gFinder = [[DMNativeWindow alloc] initWithFrame:CGRectMake(200, 100, 600, 500)];
    [gNativeRotator addSubview:gFinder]; [gNativeWindows addObject:gFinder];
    gList = KView(gFinder, @"UITableView", CGRectMake(200, 130, 600, 470));
    gDock = KWindow(@"SBFloatingDockWindow", 1035);
    gDockRoot = gDock.rootViewController.view;
    gPlatter = KView(gDockRoot, @"SBFloatingDockPlatterView", CGRectMake(383, 924, 600, 90));
    KView(KWindow(@"UIStatusBarWindow", 1036).rootViewController.view, @"UIStatusBar", CGRectMake(0, 0, kScreenW, kScreenH));
    KView(KWindow(@"UITextEffectsWindow", 1040).rootViewController.view, @"UIInputSetHostView", CGRectMake(0, 0, kScreenW, kScreenH));
    gMenuWin = KWindow(@"MSBMenuWindow", 1050);
    gCC = KWindow(@"SBControlCenterWindow", 1100); gCC.hidden = YES;
    gSysGesture = KWindow(@"_UISystemGestureWindow", 2000);
    KView(gSysGesture.rootViewController.view, @"UIView", CGRectMake(0, 0, kScreenW, kScreenH));
}

static double gTime = 100.0;
static KScrollEvent *KScroll(CGPoint p, UIWindow *named, BOOL alsoToLayer) {
    KScrollEvent *e = [KScrollEvent new];
    e.tPoint = p; e.tNamed = named; e.tAlsoToLayer = alsoToLayer; e.tTime = (gTime += 1.0 / 120.0);
    return e;
}
static UIWindow *KRoute(KScrollEvent *e) {
    UIWindow *w = nil;
    for (int i = 0; i < 3; i++) { UIWindow *a = [e _windowServerHitTestWindow]; if (i && a != w) return (UIWindow *)[NSNull null]; w = a; }
    return w;
}
static void KInstall(void) {
    static BOOL done; if (done) return; done = YES;
    gMSBDStubAllWindowsHook = KAllWindows;
    gMSBDStubLogHook = KLog;
    gMSBDStubUsableArea = CGRectMake(0, kBarH, kScreenW, kScreenH - kBarH);
    Method wh = class_getInstanceMethod([UIWindow class], @selector(hitTest:withEvent:));
    gOrigWinHitTest = (void *)method_setImplementation(wh, (IMP)KSwizWinHitTest);
    method_setImplementation(class_getInstanceMethod([DMNativeWindow class], @selector(dm_takesPoint:)), (IMP)KSimpleTakesPoint);
    method_setImplementation(class_getInstanceMethod([DMNativeWindow class], @selector(pointInside:withEvent:)), (IMP)KSimpleTakesPoint);
    Method m = class_getInstanceMethod([KScrollEvent class], @selector(_windowServerHitTestWindow));
    o_DMScrollWS = (id (*)(id, SEL))method_setImplementation(m, (IMP)DMScrollWSWindow);
}

static int gFails;
static void CHECK(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) gFails++; }
static NSString *KCost(void) { return [NSString stringWithFormat:@"%d window list(s), %lu window hit test(s)%@", gBuilds, (unsigned long)gHits.count, gHits.count ? [NSString stringWithFormat:@" (%@)", [gHits componentsJoinedByString:@" "]] : @""]; }
static void KZero(void) { gBuilds = gDecisions = 0; [gHits removeAllObjects]; }
static UIWindow *KOne(CGPoint p, UIWindow *named, BOOL also) { KZero(); return KRoute(KScroll(p, named, also)); }

static void ScenarioOverApp(void) {
    KWorld(YES);
    UIWindow *to = KOne(CGPointMake(1100, 500), gSysGesture, NO);
    CHECK(to == gSysGesture, @"a scroll over an app beside an active Finder window is left to the system gesture window");
    CHECK(gDecisions == 1 && gBuilds == 0 && gHits.count == 0, [NSString stringWithFormat:@"  ... decided once with no window walk: %d decision(s), %@", gDecisions, KCost()]);
    KWorld(NO);
    to = KOne(CGPointMake(1100, 500), gSysGesture, NO);
    CHECK(to == gSysGesture && gBuilds == 0 && gHits.count == 0, [NSString stringWithFormat:@"  ... the same with Finder inactive behind the apps: %@", KCost()]);
}
static void ScenarioOverApp120(void) {
    KWorld(YES);
    int left = 0, asks = 0;
    KZero();
    for (int i = 0; i < 120; i++) { KScrollEvent *e = KScroll(CGPointMake(900 + i, 300 + i), gSysGesture, NO); if (KRoute(e) == gSysGesture) left++; asks += e.tAsks; }
    CHECK(left == 120 && gDecisions == 120, [NSString stringWithFormat:@"a second of scrolling over an app at 120 Hz with Finder open: 120 scrolls left to the system gesture window, %d decision(s) for %d asks", gDecisions, asks]);
    CHECK(gBuilds == 0 && gHits.count == 0, [NSString stringWithFormat:@"  ... no window walked: %d window list(s), %lu window hit test(s)", gBuilds, (unsigned long)gHits.count]);
}
static void ScenarioMenuBar(void) {
    KWorld(YES);
    UIWindow *to = KOne(CGPointMake(300, 10), gSysGesture, NO);
    CHECK(to == gSysGesture && gBuilds == 0 && gHits.count == 0, [NSString stringWithFormat:@"a scroll on the menu bar above Finder's window is not Finder's, with no window walk: %@", KCost()]);
}
static void ScenarioOverList(void) {
    KWorld(YES);
    UIWindow *to = KOne(CGPointMake(500, 400), gSysGesture, NO);
    CHECK(to == gNativeLayer, @"a scroll over Finder's list, nothing above it there: named for our layer");
    CHECK(gBuilds == 1 && [[gHits componentsJoinedByString:@" "] isEqualToString:@"SBFloatingDockWindow MSBMenuWindow"], [NSString stringWithFormat:@"  ... the windows above the layer asked once: %@", KCost()]);
    KZero(); int ours = 0, asks = 0;
    for (int i = 0; i < 120; i++) { KScrollEvent *e = KScroll(CGPointMake(400 + i, 300), gSysGesture, NO); if (KRoute(e) == gNativeLayer) ours++; asks += e.tAsks; }
    CHECK(ours == 120 && gDecisions == 120 && gBuilds == 120, [NSString stringWithFormat:@"  ... 120 scrolls over the list: %d to the layer, %d decisions, %d window lists for %d asks", ours, gDecisions, gBuilds, asks]);
    to = KOne(CGPointMake(500, 400), nil, NO);
    CHECK(to == gNativeLayer, @"  ... named for no window: ours as well");
}
static void ScenarioInactive(void) {
    KWorld(NO);
    UIView *app = KView(gSwitcher.rootViewController.view, @"SBSceneLayoutView", CGRectMake(600, 50, 700, 900));
    UIWindow *to = KOne(CGPointMake(700, 400), gSysGesture, NO);
    CHECK(to == gSysGesture && gBuilds == 1 && [gHits containsObject:@"SBMainSwitcherWindow"], [NSString stringWithFormat:@"Finder inactive behind an app window that covers it: the app's: %@", KCost()]);
    to = KOne(CGPointMake(300, 400), gSysGesture, NO);
    CHECK(to == gNativeLayer, @"  ... on Finder's part that no app window covers: ours");
    app.hidden = YES;
    to = KOne(CGPointMake(700, 400), gSysGesture, NO);
    CHECK(to == gNativeLayer, @"  ... the app window gone: ours");
}
static void ScenarioDock(void) {
    KWorld(YES);
    gFinder.frame = CGRectMake(200, 100, 600, 880); gList.frame = CGRectMake(0, 30, 600, 850);
    UIWindow *to = KOne(CGPointMake(500, 950), gSysGesture, NO);
    CHECK(to == gSysGesture && gBuilds == 1, [NSString stringWithFormat:@"Finder's window under the Dock's platter, pointer on platter: the Dock's: %@", KCost()]);
    to = KOne(CGPointMake(500, 910), gSysGesture, NO);
    CHECK(to == gNativeLayer, @"  ... just above the platter: Finder's");
}
static void ScenarioMenus(void) {
    KWorld(YES);
    KView(gMenuWin.rootViewController.view, @"UIControl", CGRectMake(250, 24, 220, 300));
    UIWindow *to = KOne(CGPointMake(300, 200), gSysGesture, NO);
    CHECK(to == gSysGesture && [gHits containsObject:@"MSBMenuWindow"], [NSString stringWithFormat:@"a menu bar menu over Finder at the pointer: the menu's: %@", KCost()]);
    to = KOne(CGPointMake(600, 400), gSysGesture, NO);
    CHECK(to == gNativeLayer, @"  ... over Finder beside the menu: Finder's");
}
static void ScenarioItemMenu(void) {
    KWorld(YES);
    gOverlay = KView(gNativeLayer, @"UIView", gNativeLayer.frame);
    UIWindow *to = KOne(CGPointMake(1100, 500), gSysGesture, NO);
    CHECK(to == gNativeLayer && gBuilds == 1, [NSString stringWithFormat:@"a Finder item menu open: a scroll over the app area is the menu's (ours): %@", KCost()]);
    gOverlay = KView(gMenuWin.rootViewController.view, @"UIControl", CGRectMake(250, 24, 220, 300));
    to = KOne(CGPointMake(1100, 500), gSysGesture, NO);
    CHECK(to == gSysGesture && gBuilds == 0, [NSString stringWithFormat:@"  ... a menu bar menu open elsewhere: a scroll over the app is the app's, no window walk: %@", KCost()]);
}
static void ScenarioSheet(void) {
    KWorld(YES);
    UIViewController *pvc = [UIViewController new];
    pvc.view = KView(gNativeLayer, @"UIDimmingView", gNativeLayer.frame);
    Method m = class_getInstanceMethod([UIViewController class], @selector(presentedViewController));
    IMP old = method_setImplementation(m, imp_implementationWithBlock(^id(UIViewController *vc) {
        return vc == gNativeLayer.rootViewController ? pvc : nil;
    }));
    UIWindow *to = KOne(CGPointMake(1100, 500), gSysGesture, NO);
    method_setImplementation(m, old);
    CHECK(to == gNativeLayer && gBuilds == 1, [NSString stringWithFormat:@"a sheet presented over the native windows: a scroll anywhere below the bar is the sheet's (ours): %@", KCost()]);
}
static void ScenarioCatchAlls(void) {
    KWorld(YES);
    KView(KWindow(@"SBSwitcherPassThroughWindow", 1040).rootViewController.view, @"SBFPassThroughView", CGRectMake(0, 0, kScreenW, kScreenH));
    UIWindow *to = KOne(CGPointMake(500, 400), gSysGesture, NO);
    CHECK(to == gNativeLayer, [NSString stringWithFormat:@"windows that answer every hit test do not take a scroll over Finder: %@", KCost()]);
    to = KOne(CGPointMake(1100, 500), gSysGesture, NO);
    CHECK(to == gSysGesture && gBuilds == 0 && gHits.count == 0, [NSString stringWithFormat:@"  ... and over the app none of them is asked: %@", KCost()]);
}
static void ScenarioEarly(void) {
    struct { NSString *what; void (^set)(void); UIWindow *(^named)(void); BOOL also; } cases[] = {
        { @"the layer hidden", ^{ gNativeLayer.hidden = YES; }, ^{ return gSysGesture; }, NO },
        { @"the native windows faded out of the way", ^{ gNativeAway = YES; }, ^{ return gSysGesture; }, NO },
        { @"the windows' touches off", ^{ gNativeRotator.userInteractionEnabled = NO; }, ^{ return gSysGesture; }, NO },
        { @"named for our layer", ^{}, ^{ return gNativeLayer; }, NO },
        { @"named for Control Center's window", ^{ gCC.hidden = NO; }, ^{ return gCC; }, NO },
        { @"the window server sends the layer its own copy", ^{}, ^{ return gSysGesture; }, YES },
    };
    for (size_t i = 0; i < sizeof cases / sizeof cases[0]; i++) {
        KWorld(YES); cases[i].set();
        UIWindow *named = cases[i].named();
        UIWindow *to = KOne(CGPointMake(500, 400), named, cases[i].also);
        CHECK(to == named && gBuilds == 0 && gHits.count == 0, [NSString stringWithFormat:@"%@: over Finder's list, the window it was named for, no window walk: %@", cases[i].what, KCost()]);
    }
}
static void ScenarioPinnedLayer(void) {
    KWorld(NO);
    UIWindow *pinnedLayer = KWindow(@"MSBNativeLayer", 1037);
    UIView *pinnedRot = KView(pinnedLayer, @"UIView", pinnedLayer.frame);
    *MSBDNativePinnedLayerPtr() = pinnedLayer;
    *MSBDNativePinnedRotatorPtr() = pinnedRot;
    UIView *leak = DMNativeLayerHitTest(pinnedLayer, @selector(hitTest:withEvent:), CGPointMake(500, 400), nil);
    CHECK(leak == nil, @"Pin Window: gNativePinnedLayer does not hit-test an unpinned native window that lives in gNativeLayer");
    [pinnedRot addSubview:gFinder];
    UIView *pinnedHit = DMNativeLayerHitTest(pinnedLayer, @selector(hitTest:withEvent:), CGPointMake(500, 400), nil);
    UIView *unpinnedHit = DMNativeLayerHitTest(gNativeLayer, @selector(hitTest:withEvent:), CGPointMake(500, 400), nil);
    CHECK(pinnedHit == gList && unpinnedHit == nil, @"Pin Window: once moved into gNativePinnedLayer, gNativePinnedLayer hits it and gNativeLayer returns nil");
}

static double R(void) { return drand48(); }
static CGRect RRect(void) { CGFloat x = R() * kScreenW, y = R() * kScreenH; return CGRectMake(x - 100, y - 100, 80 + R() * 700, 60 + R() * 600); }
static void RandomWorld(UIViewController **outPVC) {
    *outPVC = nil;
    KWorld(R() < 0.6);
    if (R() < 0.1) gNativeLayer.hidden = YES;
    if (R() < 0.05) gNativeLayer.alpha = 0.0;
    if (R() < 0.1) gNativeAway = YES;
    if (R() < 0.05) gNativeRotator.alpha = 0.0;
    if (R() < 0.05) gNativeRotator.userInteractionEnabled = NO;
    gFinder.frame = RRect(); gList.frame = CGRectMake(0, 15, gFinder.frame.size.width, MAX(0, gFinder.frame.size.height - 30));
    if (R() < 0.15) gFinder.hidden = YES;
    for (int i = 0, n = (int)(R() * 3); i < n; i++) {
        DMNativeWindow *w = [[DMNativeWindow alloc] initWithFrame:RRect()];
        [gNativeRotator addSubview:w]; [gNativeWindows addObject:w];
        if (R() < 0.5) KView(w, @"UITableView", CGRectInset(w.frame, 0, 15));
        if (R() < 0.15) w.hidden = YES;
    }
    double o = R();
    if (o < 0.15) gOverlay = KView(gNativeLayer, @"UIView", gNativeLayer.frame);
    else if (o < 0.3) gOverlay = KView(gMenuWin.rootViewController.view, @"UIControl", RRect());
    if (R() < 0.1) {
        UIViewController *pvc = [UIViewController new];
        pvc.view = KView(gNativeLayer, @"UIDimmingView", R() < 0.7 ? gNativeLayer.frame : RRect());
        *outPVC = pvc;
    }
    if (R() < 0.3) gPlatter.hidden = YES;
    gDock.windowLevel = R() < 0.5 ? 1035 : 25;
    if (R() < 0.2) gCC.hidden = NO;
    NSArray *apps = @[@"SBSceneLayoutView", @"SBAppWindowView", @"SBFPassThroughView", @"SBFluidSwitcherContentView"];
    for (int i = 0, n = (int)(R() * 4); i < n; i++) KView(gSwitcher.rootViewController.view, apps[(int)(R() * apps.count)], RRect());
    if (R() < 0.3) gSwitcher.windowLevel = 1040;
    if (R() < 0.3) KView(gCC.rootViewController.view, @"CCUIModuleView", RRect());
    NSArray *extra = @[@"SBBannerWindow", @"SBSystemApertureWindow", @"SBSwitcherPassThroughWindow", @"UIRemoteKeyboardWindow", @"SBRecordingIndicatorWindow"];
    for (int i = 0, n = (int)(R() * 3); i < n; i++) {
        UIWindow *w = KWindow(extra[(int)(R() * extra.count)], R() < 0.7 ? 1010 + R() * 80 : R() * 10);
        if (R() < 0.6) KView(w.rootViewController.view, R() < 0.3 ? @"SBFPassThroughView" : @"UIView", RRect());
        if (R() < 0.2) w.alpha = 0.0;
        if (R() < 0.1) w.rootViewController = nil;
    }
    for (NSUInteger i = gWindows.count - 1; i > 0; i--) [gWindows exchangeObjectAtIndex:i withObjectAtIndex:(NSUInteger)(R() * (i + 1))];
}
static UIViewController *gTracePVC;
static void Trace(long seed, int n) {
    srand48(seed);
    KInstall();
    Method m = class_getInstanceMethod([UIViewController class], @selector(presentedViewController));
    IMP old = method_setImplementation(m, imp_implementationWithBlock(^id(UIViewController *vc) {
        return (gNativeLayer && vc == gNativeLayer.rootViewController) ? gTracePVC : nil;
    }));
    int line = 0;
    for (int world = 0; world < n; world++) {
        @autoreleasepool {
            UIViewController *pvc = nil;
            RandomWorld(&pvc);
            gTracePVC = pvc;
            for (int k = 0; k < 20; k++) {
                CGPoint p = CGPointMake(R() * kScreenW, R() * kScreenH);
                double q = R();
                UIWindow *named = q < 0.75 ? gSysGesture : q < 0.85 ? nil : q < 0.92 ? gNativeLayer : gCC;
                BOOL also = R() < 0.15;
                UIWindow *to = KOne(p, named, also);
                int builds = gBuilds, decisions = gDecisions; NSString *hits = [gHits componentsJoinedByString:@"+"];
                BOOL layerHit = DMNativeLayerHitTest(gNativeLayer, @selector(hitTest:withEvent:), p, nil) != nil;
                printf("s%d w%d %s decided %d layer %d lists %d hits %s\n", line++, world, to == gNativeLayer ? "ours" : to == (UIWindow *)[NSNull null] ? "MIXED" : "theirs", decisions, layerHit, builds, hits.length ? hits.UTF8String : "-");
            }
        }
    }
    method_setImplementation(m, old);
}

int main(int argc, char **argv) {
    @autoreleasepool {
        gClasses = [NSMutableDictionary dictionary];
        if (argc >= 4 && !strcmp(argv[1], "trace")) { Trace(atol(argv[2]), atoi(argv[3])); return 0; }
        NSDictionary<NSString *, void (^)(void)> *all = @{
            @"overapp": ^{ ScenarioOverApp(); }, @"overapp120": ^{ ScenarioOverApp120(); }, @"menubar": ^{ ScenarioMenuBar(); },
            @"overlist": ^{ ScenarioOverList(); }, @"inactive": ^{ ScenarioInactive(); }, @"dock": ^{ ScenarioDock(); }, @"menus": ^{ ScenarioMenus(); },
            @"itemmenu": ^{ ScenarioItemMenu(); }, @"sheet": ^{ ScenarioSheet(); }, @"catchalls": ^{ ScenarioCatchAlls(); }, @"early": ^{ ScenarioEarly(); },
            @"pinned": ^{ ScenarioPinnedLayer(); },
        };
        if (argc < 2 || !strcmp(argv[1], "list")) { for (NSString *k in [all.allKeys sortedArrayUsingSelector:@selector(compare:)]) printf("%s\n", k.UTF8String); return 0; }
        void (^s)(void) = all[@(argv[1])];
        if (!s) { printf("FAIL  no scenario %s\n", argv[1]); return 1; }
        KInstall();
        s();
        return gFails;
    }
}
