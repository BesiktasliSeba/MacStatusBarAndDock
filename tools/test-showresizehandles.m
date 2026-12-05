// test-showresizehandles.m -- Mac Catalyst UIKit test for Settings > Windows & Multitasking > Show Resize Handles (1.8.9.5).
// Slices the real statusbar/ShowResizeHandles.h and StatusBar.x grip/grabber functions and exercises:
//  - Always, Front Window Only, Never across Aerial 3.0, Aerial 5.x, Zetsu, MilkyWay4, Stage Manager (Mac handles & Stage Manager corner arcs),
//    and built-in Mac windows (DMNativeWindow);
//  - Front-window transitions: tap/raise another window, Mac Switcher pick, front window closing, desktop switch (kMSWAwayKey), Keep Covered
//    Windows in Front, Pin Window, native window taking front, full-screen / Home Screen (!DMWindowsOwnStatusBar), dual-display Stage Manager
//    (iPad + external TV each keeping its own front window), and respring reload;
//  - Corner touch boxes & hit-testing (DMA5GripBox, _handleBL/_handleBR, DMZetsuGripBox, sizeChanger, _gripL/_gripR) NEVER hidden when handles hide;
//  - Light/Dark & Tint Resize Handles updates applied immediately when a hidden handle becomes visible again.
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>

#define MSB_DOMAIN CFSTR("com.besiktasliseba.test.showresizehandles")
#define DM_FEATURE_MARK(name) do { gFeatureMarks++; } while (0)
static int gFeatureMarks = 0;
static BOOL gStockBar = NO;
static BOOL DMTestFlag(const char *p) { (void)p; return YES; }
static NSMutableArray<NSString *> *gLogs;
static void DMLog(NSString *s) { if (!gLogs) gLogs = [NSMutableArray array]; [gLogs addObject:s]; }

typedef enum { DMEngineNone = 0, DMEngineMilkyWay, DMEngineAerial, DMEngineZetsu } DMEngine;
static DMEngine gCurEngine = DMEngineAerial;
static BOOL gCurSMEngine = NO;
static DMEngine DMActiveEngine(void) { return gCurSMEngine ? DMEngineNone : gCurEngine; }
static BOOL DMSMEngine(void) { return gCurSMEngine; }
static BOOL DMWindowWorkNeeded(void) { return YES; }
static BOOL DMNewOS(void) { return NO; }
static UIUserInterfaceStyle gSysStyle = UIUserInterfaceStyleLight;
static UIUserInterfaceStyle DMSystemInterfaceStyle(void) { return gSysStyle; }

static BOOL gOwnBar = YES;
static BOOL DMWindowsOwnStatusBar(void) { return gOwnBar; }

@interface SBApplication : NSObject
@property (nonatomic, copy) NSString *bundleIdentifier;
@end
@implementation SBApplication
@end

// Stand-in window classes matching SpringBoard / engine runtime names
@interface SBMainSwitcherWindow : UIWindow
@property (nonatomic, strong) UIScreen *fakeExternalScreen;
@end
@implementation SBMainSwitcherWindow
@end

@interface AXWindowView : UIView
@property (nonatomic, copy) NSString *bundleIdentifier;
@property (nonatomic, strong) UIView *sizeChanger;
@end
@implementation AXWindowView
@end

@interface ZetsuWindow : UIWindow
@property (nonatomic, copy) NSString *zbundle;
@end
@implementation ZetsuWindow
@end

@interface DMA5GripBox : UIView
@property (nonatomic, weak) UIView *handle;
@end
@implementation DMA5GripBox
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *h = self.handle;
    if (self.hidden || !h || h.hidden || !h.userInteractionEnabled || ![self pointInside:point withEvent:event]) return nil;
    return h;
}
@end

@interface DMZetsuGripBox : UIView
@property (nonatomic, weak) UIWindow *zwindow;
@property (nonatomic) BOOL left;
@end
@implementation DMZetsuGripBox
@end

@interface DMNativeWindow : UIView {
@public
    UIView *_gripL, *_gripR;
}
@end
@implementation DMNativeWindow
@end

@interface SBAppResizeGrabberView : UIView
@end
@interface MTLumaDodgePillView : UIView
@end
@implementation MTLumaDodgePillView
@end

@interface KSMCard : UIView
@property (nonatomic, copy) NSString *cardBundle;
@property (nonatomic, copy) NSString *cardKey;
@property (nonatomic, strong) UIView *pageView;
@property (nonatomic) BOOL fullSize;
@end
@implementation KSMCard
@end

@interface DMSMTitleBar : UIView
@property (nonatomic, weak) UIView *card;
@property (nonatomic, copy) NSString *bundle;
@property (nonatomic, copy) NSString *key;
- (void)dm_updateLights;
@end
@implementation DMSMTitleBar
- (void)dm_updateLights {}
@end

// Associations & globals matching StatusBar.x
static const void *kStageClosingKey = &kStageClosingKey;
static const void *kStageEnteringKey = &kStageEnteringKey;
static const void *kMSWAwayKey = &kMSWAwayKey;
static const void *kSMBarKey = &kSMBarKey;
static const CGFloat kMilkyWayCorner = 12.0;

static NSMutableArray<UIView *> *gStages;
static NSMutableArray<DMNativeWindow *> *gNativeWindows;
static UIWindow *gNativeLayer;
static BOOL gNativeAway = NO;
static DMNativeWindow *gActiveNative = nil;
static DMNativeWindow *DMNativeActiveApp(void) { return gActiveNative; }

static NSMapTable<UIView *, NSNumber *> *gMinimizedMap;
static BOOL DMStageMinimized(UIView *w) { return [[gMinimizedMap objectForKey:w] boolValue]; }

static const void *kBundleAssoc = &kBundleAssoc;
static NSString *DMStageBundle(UIView *w) {
    if ([w isKindOfClass:[AXWindowView class]]) return ((AXWindowView *)w).bundleIdentifier;
    if ([w isKindOfClass:[ZetsuWindow class]]) return ((ZetsuWindow *)w).zbundle;
    return objc_getAssociatedObject(w, kBundleAssoc);
}
static NSString *DMZetsuWindowBundle(UIWindow *w) { return [w isKindOfClass:[ZetsuWindow class]] ? ((ZetsuWindow *)w).zbundle : nil; }

static id DMStageValue(UIView *stage, NSArray<NSString *> *keys) {
    for (NSString *k in keys) {
        id v = objc_getAssociatedObject(stage, (__bridge const void *)k);
        if (v) return v;
    }
    return nil;
}

static NSArray<UIView *> *DMAerialStagesAll(void) { return gStages ?: @[]; }
static NSArray<UIView *> *DMAerialStages(void) {
    NSMutableArray<UIView *> *out = [NSMutableArray array];
    for (UIView *w in DMAerialStagesAll()) if (![objc_getAssociatedObject(w, kMSWAwayKey) boolValue]) [out addObject:w];
    return out;
}
static UIView *DMTopStage(void) {
    UIView *top = nil;
    for (UIView *s in DMAerialStages()) {
        if (!s.hidden && s.alpha > 0.05 && !DMStageMinimized(s) && DMStageBundle(s).length && ![objc_getAssociatedObject(s, kStageClosingKey) boolValue]) top = s;
    }
    return top;
}
static UIView *DMTopWindow(void) {
    UIView *top = nil;
    for (UIView *v in DMAerialStages()) {
        if ([v isKindOfClass:[AXWindowView class]] && !DMStageMinimized(v) && !v.hidden) top = v;
    }
    return top;
}

static UIView *gKeepCoveredOverride = nil;
static UIView *gPinOverride = nil;
static UIView *DMKeepCoveredActive(UIView *top) { return gKeepCoveredOverride ?: top; }
static UIView *DMWindowPinActiveStage(UIView *top) { return gPinOverride ?: top; }

// Stage Manager stand-ins (single and multi-display)
static NSString *gSMFrontKey = nil;
static BOOL gSMFrontFull = NO;
static UIScreen *gFakeTVScreen = nil;
static NSString *gTVFrontKey = nil;
static int gTVBarWay = 1;   // 1 = kMSBDBarFrontShown, 0 = kMSBDBarFrontActive, -1 = kMSBDBarFrontNone
#define kMSBDBarFrontNone   (-1)
#define kMSBDBarFrontActive 0
#define kMSBDBarFrontShown  1

static NSString *DMSMFrontWindowKey(void) { return gSMFrontKey; }
static BOOL DMSMFrontIsFullScreen(void) { return gSMFrontFull; }
static UIScreen *DMBarFrontTV(void) { return gFakeTVScreen; }
static BOOL DMBarFrontSkipped(void) { return NO; }
static UIScreen *DMExternalScreenOf(UIView *v) {
    UIWindow *w = [v isKindOfClass:[UIWindow class]] ? (UIWindow *)v : v.window;
    return [w isKindOfClass:[SBMainSwitcherWindow class]] ? ((SBMainSwitcherWindow *)w).fakeExternalScreen : nil;
}
static int DMBarFrontOn(UIScreen *tv, SBApplication **app, NSString **key, BOOL *noLights, BOOL *native) {
    *app = nil; *key = nil; *noLights = NO; *native = (gActiveNative != nil && !tv);
    if (*native) return kMSBDBarFrontActive;
    if (tv) {
        if (!gTVFrontKey.length || gTVBarWay == kMSBDBarFrontNone) return kMSBDBarFrontNone;
        *key = gTVFrontKey;
        SBApplication *a = [SBApplication new]; a.bundleIdentifier = gTVFrontKey; *app = a;
        return gTVBarWay;
    }
    // Main iPad display when TV is connected: matches real DMBarFrontToday leaving *key = nil when kMSBDBarFrontActive!
    return kMSBDBarFrontActive;
}

static UIView *DMSMCardOfView(UIView *v) {
    for (UIView *x = v; x; x = x.superview) if ([x isKindOfClass:[KSMCard class]]) return x;
    return nil;
}
static NSString *DMSMCardBundle(UIView *card) { return [card isKindOfClass:[KSMCard class]] ? ((KSMCard *)card).cardBundle : nil; }
static NSString *DMSMCardKey(UIView *card) { return [card isKindOfClass:[KSMCard class]] ? ((KSMCard *)card).cardKey : nil; }
static UIView *DMSMPageViewOf(UIView *card) { return [card isKindOfClass:[KSMCard class]] ? ((KSMCard *)card).pageView : nil; }
static BOOL DMSMCardIsFullSize(UIView *card) { return [card isKindOfClass:[KSMCard class]] && ((KSMCard *)card).fullSize; }

static NSHashTable *gSMBars;
static void DMSMReapplyGrabbers(UIView *card);
static UIColor *gAppTintColor = nil;
static UIColor *DMResizeGripColor(BOOL dark);
static UIColor *DMResizeGripColorFor(NSString *bundleID, BOOL dark);

#include "srh-real.inc"

static UIColor *DMResizeGripColorFor(NSString *bundleID, BOOL dark) {
    if (!gTintGrips || !bundleID.length || !gAppTintColor) return DMResizeGripColor(dark);
    return [gAppTintColor colorWithAlphaComponent:(dark ? 0.62 : 0.55)];
}
static BOOL DMShowResizeHandlesTickNeeded(void);
static void DMShowResizeHandlesFollow(void);
static void DMShowResizeHandlesSyncSMCards(void);
static void DMSMRefreshBars(void) {
    if (DMShowResizeHandlesTickNeeded()) DMShowResizeHandlesFollow();
    for (DMSMTitleBar *b in gSMBars.allObjects) { [b dm_updateLights]; [b.card setNeedsLayout]; if (b.card) DMSMReapplyGrabbers(b.card); }
    DMShowResizeHandlesSyncSMCards();
}

#include "statusbar/ShowResizeHandles.h"

static int gFails = 0, gChecks = 0;
static void Check(BOOL ok, NSString *what) {
    gChecks++;
    if (!ok) {
        gFails++;
        printf("FAIL  %s\n", what.UTF8String);
    }
}

static void SetStoredMode(NSString *val) {
    CFPreferencesSetValue(CFSTR(MSBD_SHOW_RESIZE_HANDLES_KEY), (__bridge CFPropertyListRef)val, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    DMShowResizeHandlesLoadPref();
    // Run queued main-queue block synchronously in headless Catalyst CLI
    [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
}

static void ResetEnv(void) {
    gStockBar = NO; gCurSMEngine = NO; gCurEngine = DMEngineAerial; gSMAppleHandles = NO;
    gTintGrips = NO; gAppTintColor = nil; gSysStyle = UIUserInterfaceStyleLight;
    gOwnBar = YES; gActiveNative = nil; gNativeAway = NO;
    gKeepCoveredOverride = nil; gPinOverride = nil;
    gSMFrontKey = nil; gSMFrontFull = NO; gFakeTVScreen = nil; gTVFrontKey = nil; gTVBarWay = kMSBDBarFrontShown;
    gStages = [NSMutableArray array];
    gNativeWindows = [NSMutableArray array];
    gMinimizedMap = [NSMapTable weakToStrongObjectsMapTable];
    gSMCards = [NSHashTable weakObjectsHashTable];
    gSMBars = [NSHashTable weakObjectsHashTable];
    SetStoredMode(nil);
}

static UIView *MakeAerial5Stage(UIWindow *host, NSString *bundle, CGRect f) {
    UIView *st = [[UIView alloc] initWithFrame:f];
    objc_setAssociatedObject(st, kBundleAssoc, bundle, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [host addSubview:st];
    BOOL dark = gSysStyle == UIUserInterfaceStyleDark;
    for (int side = 0; side < 2; side++) {
        NSString *hk = side == 0 ? @"_handleBL" : @"_handleBR";
        UIView *h = [[UIView alloc] initWithFrame:CGRectMake(side == 0 ? 0 : f.size.width - 32, f.size.height - 32, 32, 32)];
        h.alpha = 0.011;
        [st addSubview:h];
        objc_setAssociatedObject(st, (__bridge const void *)hk, h, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMA5GripBox *box = [[DMA5GripBox alloc] initWithFrame:h.frame];
        box.handle = h;
        UIView *g = DMMakeResizeGrip();
        g.backgroundColor = DMResizeGripColorFor(bundle, dark);
        g.hidden = !DMShowResizeHandlesForStage(st);
        [box addSubview:g];
        [st addSubview:box];
        objc_setAssociatedObject(st, side == 0 ? kA5GripBLKey : kA5GripBRKey, box, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    [gStages addObject:st];
    return st;
}

static UIView *MakeAerial3Stage(UIWindow *host, NSString *bundle, CGRect f) {
    UIView *st = [[UIView alloc] initWithFrame:f];
    objc_setAssociatedObject(st, kBundleAssoc, bundle, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [host addSubview:st];
    BOOL dark = gSysStyle == UIUserInterfaceStyleDark;
    for (int side = 0; side < 2; side++) {
        NSString *hk = side == 0 ? @"_handleBL" : @"_handleBR";
        UIView *h = [[UIView alloc] initWithFrame:CGRectMake(side == 0 ? 0 : f.size.width - 32, f.size.height - 32, 32, 32)];
        h.alpha = 0.011;
        [st addSubview:h];
        objc_setAssociatedObject(st, (__bridge const void *)hk, h, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        UIView *g = DMMakeResizeGrip();
        g.backgroundColor = DMResizeGripColorFor(bundle, dark);
        g.hidden = !DMShowResizeHandlesForStage(st);
        [st addSubview:g];
        objc_setAssociatedObject(st, side == 0 ? kStageGripBLKey : kStageGripBRKey, g, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    [gStages addObject:st];
    return st;
}

static ZetsuWindow *MakeZetsuWin(NSString *bundle, CGRect f) {
    ZetsuWindow *w = [[ZetsuWindow alloc] initWithFrame:f];
    w.zbundle = bundle; w.hidden = NO;
    BOOL dark = gSysStyle == UIUserInterfaceStyleDark;
    for (int side = 0; side < 2; side++) {
        DMZetsuGripBox *box = [[DMZetsuGripBox alloc] initWithFrame:CGRectMake(side == 0 ? 0 : f.size.width - 32, f.size.height - 32, 32, 32)];
        box.zwindow = w; box.left = side == 0;
        UIView *g = DMMakeResizeGrip();
        g.backgroundColor = DMResizeGripColorFor(bundle, dark);
        g.hidden = !DMShowResizeHandlesForStage(w);
        [box addSubview:g];
        [w addSubview:box];
        objc_setAssociatedObject(w, side == 0 ? kZetsuGripLKey : kZetsuGripRKey, box, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    [gStages addObject:w];
    return w;
}

static AXWindowView *MakeMilkyWayWin(UIWindow *host, NSString *bundle, CGRect f) {
    AXWindowView *w = [[AXWindowView alloc] initWithFrame:f];
    w.bundleIdentifier = bundle;
    UIView *sc = [[UIView alloc] initWithFrame:CGRectMake(f.size.width - 32, f.size.height - 32, 32, 32)];
    w.sizeChanger = sc;
    [w addSubview:sc];
    UIView *g = DMMakeResizeGrip();
    g.backgroundColor = DMResizeGripColorFor(bundle, gSysStyle == UIUserInterfaceStyleDark);
    g.hidden = !DMShowResizeHandlesForStage(w);
    [sc addSubview:g];
    objc_setAssociatedObject(sc, kMWGripKey, g, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [host addSubview:w];
    [gStages addObject:w];
    return w;
}

static KSMCard *MakeSMCard(SBMainSwitcherWindow *win, NSString *bundle, NSString *key, CGRect f) {
    KSMCard *c = [[KSMCard alloc] initWithFrame:f];
    c.cardBundle = bundle; c.cardKey = key;
    [win addSubview:c];
    UIView *page = [[UIView alloc] initWithFrame:c.bounds];
    c.pageView = page;
    [c addSubview:page];
    SBAppResizeGrabberView *gbL = [[SBAppResizeGrabberView alloc] initWithFrame:CGRectMake(0, f.size.height - 20, 20, 20)];
    SBAppResizeGrabberView *gbR = [[SBAppResizeGrabberView alloc] initWithFrame:CGRectMake(f.size.width - 20, f.size.height - 20, 20, 20)];
    SBAppResizeGrabberView *gbTop = [[SBAppResizeGrabberView alloc] initWithFrame:CGRectMake(0, 0, 20, 20)];
    [page addSubview:gbL]; [page addSubview:gbR]; [page addSubview:gbTop];
    for (UIView *gb in @[gbL, gbR, gbTop]) [gb addSubview:[[MTLumaDodgePillView alloc] initWithFrame:gb.bounds]];
    // Apple keeps bottom grabbers at 1.0 and top grabbers at 0.0 until hovered
    gCurSMEngine = NO;
    gbL.alpha = 1.0; gbR.alpha = 1.0; gbTop.alpha = 0.0;
    gCurSMEngine = YES;
    DMSMTitleBar *bar = [[DMSMTitleBar alloc] initWithFrame:CGRectMake(0, -24, f.size.width, 24)];
    bar.card = c; bar.bundle = bundle; bar.key = key;
    [c addSubview:bar];
    objc_setAssociatedObject(c, kSMBarKey, bar, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [gSMCards addObject:c]; [gSMBars addObject:bar];
    DMSMReapplyGrabbers(c);
    DMSMPlaceGrips(c, bundle, YES);
    DMSMChromeOnTop(c, bar);
    return c;
}

static BOOL A5GripsShown(UIView *st) {
    DMA5GripBox *bl = objc_getAssociatedObject(st, kA5GripBLKey), *br = objc_getAssociatedObject(st, kA5GripBRKey);
    return bl && br && !bl.subviews.firstObject.hidden && !br.subviews.firstObject.hidden;
}
static BOOL A5GripsHiddenButTouchable(UIView *st) {
    DMA5GripBox *bl = objc_getAssociatedObject(st, kA5GripBLKey), *br = objc_getAssociatedObject(st, kA5GripBRKey);
    UIView *hL = DMStageValue(st, @[@"_handleBL"]), *hR = DMStageValue(st, @[@"_handleBR"]);
    return bl && br && !bl.hidden && !br.hidden && bl.subviews.firstObject.hidden && br.subviews.firstObject.hidden
        && [bl hitTest:CGPointMake(16, 16) withEvent:nil] == hL && [br hitTest:CGPointMake(16, 16) withEvent:nil] == hR
        && fabs(hL.alpha - 0.011) < 0.001 && !hL.hidden;
}
static BOOL SMCardMacGripsShown(KSMCard *c) {
    UIView *gl = objc_getAssociatedObject(c, &kSMGripLKey), *gr = objc_getAssociatedObject(c, &kSMGripRKey);
    return gl && gr && !gl.hidden && !gr.hidden;
}
static BOOL SMCardMacGripsHidden(KSMCard *c) {
    UIView *gl = objc_getAssociatedObject(c, &kSMGripLKey), *gr = objc_getAssociatedObject(c, &kSMGripRKey);
    return (!gl || gl.hidden) && (!gr || gr.hidden);
}

int main(void) {
    @autoreleasepool {
        UIWindow *host = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 1366, 1024)];
        host.hidden = NO;

        // 1. Aerial 5.x: Always (default) -> Front Window Only -> tap/raise -> close -> desktop switch -> Never -> Always + touchability + tint/dark on unhide
        ResetEnv();
        gCurEngine = DMEngineAerial;
        UIView *a5A = MakeAerial5Stage(host, @"com.apple.mobilenotes", CGRectMake(40, 40, 500, 400));
        UIView *a5B = MakeAerial5Stage(host, @"com.apple.mobilesafari", CGRectMake(300, 120, 500, 400));
        DMShowResizeHandlesFollow();
        Check(A5GripsShown(a5A) && A5GripsShown(a5B), @"Aerial 5 (default Always): both front and background windows show grips");
        Check(!DMShowResizeHandlesTickNeeded(), @"Aerial 5 (Always, clean): watcher tick skipped at rest");

        SetStoredMode(@"front");
        Check(A5GripsHiddenButTouchable(a5A) && A5GripsShown(a5B), @"Aerial 5 (Front Window Only): back window hides mark ONLY (box still hit-tests to _handle), front window shows grips");
        Check(DMShowResizeHandlesTickNeeded(), @"Aerial 5 (Front Window Only): watcher tick active");

        // Tap/raise a5A to front (z-order swap)
        [gStages removeObject:a5A]; [gStages addObject:a5A];
        DMShowResizeHandlesFollow();
        Check(A5GripsShown(a5A) && A5GripsHiddenButTouchable(a5B), @"Aerial 5 (Front Window Only): raising Notes moves handles from Safari to Notes at once");

        // Keep Covered Windows in Front: small kept window a5A is above big active window a5B -> a5B is active!
        gKeepCoveredOverride = a5B;
        DMShowResizeHandlesFollow();
        Check(A5GripsHiddenButTouchable(a5A) && A5GripsShown(a5B), @"Aerial 5 (Keep Covered): handles follow the active window under a kept small window");
        gKeepCoveredOverride = nil;

        // Pin Window override: pinned window on top while unpinned window underneath is active
        gPinOverride = a5B;
        DMShowResizeHandlesFollow();
        Check(A5GripsHiddenButTouchable(a5A) && A5GripsShown(a5B), @"Aerial 5 (Pin Window): handles follow DMWindowPinActiveStage");
        gPinOverride = nil;

        // Desktop switch (Mac Switcher kMSWAwayKey marks a5A as on another desktop -> a5B becomes front on current desktop)
        objc_setAssociatedObject(a5A, kMSWAwayKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMShowResizeHandlesFollow();
        Check(A5GripsHiddenButTouchable(a5A) && A5GripsShown(a5B), @"Aerial 5 (desktop switch): away window hides grips, current desktop's front window shows grips");
        objc_setAssociatedObject(a5A, kMSWAwayKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

        // Front window closing -> next window becomes front immediately
        objc_setAssociatedObject(a5A, kStageClosingKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMShowResizeHandlesFollow();
        Check(A5GripsShown(a5B), @"Aerial 5 (front window closing): remaining window gets grips immediately");
        objc_setAssociatedObject(a5A, kStageClosingKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

        // Full-screen app / Home Screen (!DMWindowsOwnStatusBar) -> no window is front
        gOwnBar = NO;
        DMShowResizeHandlesFollow();
        Check(A5GripsHiddenButTouchable(a5A) && A5GripsHiddenButTouchable(a5B), @"Aerial 5 (full-screen app in front): no floating window shows grips in Front Window Only");
        gOwnBar = YES;

        // Never mode + Dark Mode & Tint changed while hidden -> unhide applies fresh colour on first frame
        SetStoredMode(@"never");
        Check(A5GripsHiddenButTouchable(a5A) && A5GripsHiddenButTouchable(a5B), @"Aerial 5 (Never): all grips hidden, both windows' corner boxes remain touchable");
        gSysStyle = UIUserInterfaceStyleDark;
        gTintGrips = YES;
        gAppTintColor = [UIColor colorWithRed:0.9 green:0.7 blue:0.1 alpha:1.0];
        DMWindowedGripsFollow();   // skips hidden grips
        SetStoredMode(@"front");   // a5A is front -> unhides and must immediately get dark tinted colour!
        UIView *a5AGripL = ((DMA5GripBox *)objc_getAssociatedObject(a5A, kA5GripBLKey)).subviews.firstObject;
        Check(A5GripsShown(a5A) && [a5AGripL.backgroundColor isEqual:[gAppTintColor colorWithAlphaComponent:0.62]],
              @"Aerial 5: unhiding after Dark Mode + Tint change applies the new colour immediately");

        SetStoredMode(@"always");
        Check(A5GripsShown(a5A) && A5GripsShown(a5B), @"Aerial 5 (back to Always): all windows show grips at once without respring");

        // 2. Aerial 3.0
        ResetEnv();
        gCurEngine = DMEngineAerial;
        UIView *a3A = MakeAerial3Stage(host, @"com.apple.Music", CGRectMake(20, 20, 480, 360));
        UIView *a3B = MakeAerial3Stage(host, @"com.apple.Preferences", CGRectMake(200, 80, 480, 360));
        SetStoredMode(@"front");
        UIView *a3AL = objc_getAssociatedObject(a3A, kStageGripBLKey), *a3BL = objc_getAssociatedObject(a3B, kStageGripBLKey);
        UIView *a3H = DMStageValue(a3A, @[@"_handleBL"]);
        Check(a3AL.hidden && !a3BL.hidden && !a3H.hidden && fabs(a3H.alpha - 0.011) < 0.001,
              @"Aerial 3.0 (Front Window Only): back grip hidden while Aerial's alpha-0.011 _handleBL stays live; front grip shown");
        SetStoredMode(@"never");
        Check(a3AL.hidden && a3BL.hidden && !a3H.hidden && fabs(a3H.alpha - 0.011) < 0.001,
              @"Aerial 3.0 (Never): all grips hidden, Aerial's _handleBL stays live at 0.011");

        // 3. Zetsu
        ResetEnv();
        gCurEngine = DMEngineZetsu;
        ZetsuWindow *zA = MakeZetsuWin(@"com.apple.calculator", CGRectMake(50, 50, 400, 500));
        ZetsuWindow *zB = MakeZetsuWin(@"com.apple.weather", CGRectMake(300, 100, 400, 500));
        DMZetsuGripBox *zBoxA = objc_getAssociatedObject(zA, kZetsuGripLKey), *zBoxB = objc_getAssociatedObject(zB, kZetsuGripLKey);
        SetStoredMode(@"front");
        Check(!zBoxA.hidden && zBoxA.subviews.firstObject.hidden && !zBoxB.hidden && !zBoxB.subviews.firstObject.hidden,
              @"Zetsu (Front Window Only): back DMZetsuGripBox stays unhidden while its mark hides; front window mark shown");
        [gStages removeObject:zA]; [gStages addObject:zA];
        DMShowResizeHandlesFollow();
        Check(!zBoxA.subviews.firstObject.hidden && zBoxB.subviews.firstObject.hidden,
              @"Zetsu (Front Window Only): raising Calculator swaps handle visibility at once");
        SetStoredMode(@"never");
        Check(!zBoxA.hidden && zBoxA.subviews.firstObject.hidden && !zBoxB.hidden && zBoxB.subviews.firstObject.hidden,
              @"Zetsu (Never): both marks hidden, both DMZetsuGripBoxes stay unhidden");

        // 4. MilkyWay4 + Built-in DMNativeWindow (Finder/TextEdit) interaction
        ResetEnv();
        gCurEngine = DMEngineMilkyWay;
        AXWindowView *mwA = MakeMilkyWayWin(host, @"com.apple.AppStore", CGRectMake(40, 40, 500, 400));
        AXWindowView *mwB = MakeMilkyWayWin(host, @"com.apple.Files", CGRectMake(260, 100, 500, 400));
        UIView *mwGripA = objc_getAssociatedObject(mwA.sizeChanger, kMWGripKey), *mwGripB = objc_getAssociatedObject(mwB.sizeChanger, kMWGripKey);
        gNativeLayer = [[UIWindow alloc] initWithFrame:host.bounds]; gNativeLayer.hidden = NO;
        DMNativeWindow *nw = [[DMNativeWindow alloc] initWithFrame:CGRectMake(100, 100, 460, 340)];
        nw->_gripL = [[UIView alloc] initWithFrame:CGRectMake(0, 312, 28, 28)]; [nw->_gripL addSubview:DMMakeResizeGrip()]; [nw addSubview:nw->_gripL];
        nw->_gripR = [[UIView alloc] initWithFrame:CGRectMake(432, 312, 28, 28)]; [nw->_gripR addSubview:DMMakeResizeGrip()]; [nw addSubview:nw->_gripR];
        [gNativeLayer addSubview:nw];
        [gNativeWindows addObject:nw];

        SetStoredMode(@"front");
        Check(mwGripA.hidden && !mwA.sizeChanger.hidden && !mwGripB.hidden && !mwB.sizeChanger.hidden && nw->_gripL.subviews.firstObject.hidden && !nw->_gripL.hidden,
              @"MilkyWay4 + inactive Finder (Front Window Only): only front MilkyWay window shows grip; sizeChanger and Finder _gripL stay unhidden");
        gActiveNative = nw;
        DMShowResizeHandlesFollow();
        Check(mwGripA.hidden && mwGripB.hidden && !nw->_gripL.subviews.firstObject.hidden && !nw->_gripR.subviews.firstObject.hidden,
              @"MilkyWay4 + active Finder (Front Window Only): Finder gets handles and MilkyWay windows hide theirs");
        SetStoredMode(@"never");
        Check(mwGripA.hidden && mwGripB.hidden && nw->_gripL.subviews.firstObject.hidden && !nw->_gripL.hidden && !mwB.sizeChanger.hidden,
              @"MilkyWay4 + Finder (Never): every visual mark hidden, sizeChanger and _gripL hotboxes stay unhidden");
        // No working engine -> effective mode falls back to Always for Finder/TextEdit
        gCurEngine = DMEngineNone;
        DMShowResizeHandlesFollow();
        Check(!nw->_gripL.subviews.firstObject.hidden && !nw->_gripR.subviews.firstObject.hidden,
              @"No working engine: built-in Finder window keeps handles visible (Settings row hidden)");

        // 5. Stage Manager -- Mac handles & Stage Manager's own corner grabbers + Dual-Display (iPad + External TV)
        ResetEnv();
        gCurSMEngine = YES;
        SBMainSwitcherWindow *smMain = [[SBMainSwitcherWindow alloc] initWithFrame:CGRectMake(0, 0, 1366, 1024)]; smMain.hidden = NO;
        KSMCard *smA = MakeSMCard(smMain, @"com.apple.mobilenotes", @"scene:notes-1", CGRectMake(60, 60, 600, 500));
        KSMCard *smB = MakeSMCard(smMain, @"com.apple.mobilenotes", @"scene:notes-2", CGRectMake(400, 120, 600, 500));
        gSMFrontKey = @"scene:notes-2";
        DMSMRefreshBars();
        Check(SMCardMacGripsShown(smA) && SMCardMacGripsShown(smB), @"Stage Manager Mac handles (Always): both windows of same app show grips");

        SetStoredMode(@"front");
        Check(SMCardMacGripsHidden(smA) && SMCardMacGripsShown(smB),
              @"Stage Manager Mac handles (Front Window Only): distinguishes two windows of same app by cardKey (only front scene:notes-2 shows grips)");
        gSMFrontKey = @"scene:notes-1";
        DMSMRefreshBars();
        Check(SMCardMacGripsShown(smA) && SMCardMacGripsHidden(smB),
              @"Stage Manager Mac handles (Front Window Only): tapping scene:notes-1 swaps grips immediately even with unchanged card bounds/look");

        // Switch Resize Handles = Stage Manager while Front Window Only is active!
        SBAppResizeGrabberView *aGrabL = smA.pageView.subviews[0], *aGrabTop = smA.pageView.subviews[2];
        SBAppResizeGrabberView *bGrabL = smB.pageView.subviews[0];
        gSMAppleHandles = YES;
        DMSMRefreshBars();
        Check(SMCardMacGripsHidden(smA) && SMCardMacGripsHidden(smB), @"Stage Manager handles: our Mac grips hide on all cards");
        Check(fabs(aGrabL.alpha - 1.0) < 0.001 && fabs(aGrabTop.alpha - 0.0) < 0.001 && fabs(bGrabL.alpha - 0.0) < 0.001,
              @"Stage Manager handles (Front Window Only): front card's bottom grabbers restore Apple's 1.0 (top stays 0.0), back card's grabbers hide to 0.0");

        // Apple updates back card's grabber alpha to 0.45 while hidden -> preserved, not lost, and stays 0 on screen until front!
        [bGrabL setAlpha:0.45];
        Check(fabs(bGrabL.alpha - 0.0) < 0.001, @"Stage Manager handles: Apple setAlpha:0.45 on back card stays hidden at 0.0");
        gSMFrontKey = @"scene:notes-2";
        DMSMRefreshBars();
        Check(fabs(aGrabL.alpha - 0.0) < 0.001 && fabs(bGrabL.alpha - 0.45) < 0.001,
              @"Stage Manager handles: when back card comes to front, Apple's saved 0.45 alpha is restored and old front card hides to 0.0");

        SetStoredMode(@"never");
        Check(fabs(aGrabL.alpha - 0.0) < 0.001 && fabs(bGrabL.alpha - 0.0) < 0.001,
              @"Stage Manager handles (Never): every card's Stage Manager grabbers hide to 0.0");
        SetStoredMode(@"always");
        Check(fabs(aGrabL.alpha - 1.0) < 0.001 && fabs(bGrabL.alpha - 0.45) < 0.001 && fabs(aGrabTop.alpha - 0.0) < 0.001,
              @"Stage Manager handles (Always): every card restores Apple's exact requested alpha (1.0, 0.45, and 0.0 for top)");

        // Dual-display Stage Manager (iPad + External TV): each desktop keeps its own front window in Front Window Only
        gSMAppleHandles = NO;
        gFakeTVScreen = [UIScreen mainScreen];   // stand-in TV screen token
        SBMainSwitcherWindow *smTV = [[SBMainSwitcherWindow alloc] initWithFrame:CGRectMake(0, 0, 1920, 1080)];
        smTV.fakeExternalScreen = gFakeTVScreen; smTV.hidden = NO;
        KSMCard *tvFront = MakeSMCard(smTV, @"com.apple.Safari", @"scene:tv-safari", CGRectMake(100, 100, 900, 700));
        KSMCard *tvBack = MakeSMCard(smTV, @"com.apple.Music", @"scene:tv-music", CGRectMake(300, 160, 900, 700));
        gSMFrontKey = @"scene:notes-1";
        gTVFrontKey = @"scene:tv-safari";
        SetStoredMode(@"front");
        Check(SMCardMacGripsShown(smA) && SMCardMacGripsHidden(smB) && SMCardMacGripsShown(tvFront) && SMCardMacGripsHidden(tvBack),
              @"Dual-display Stage Manager (Front Window Only): iPad front card AND TV front card each show handles on their own desktop; back cards hide");

        CFPreferencesSetValue(CFSTR(MSBD_SHOW_RESIZE_HANDLES_KEY), NULL, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        printf("test-showresizehandles (Catalyst): %d/%d passed (marks=%d)\n", gChecks - gFails, gChecks, gFeatureMarks);
    }
    return gFails ? 1 : 0;
}
