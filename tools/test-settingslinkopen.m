// Mac runtime test of SpringBoard's DMOpenSettingsLinkAs (cut verbatim from statusbar/MSBDCoreInit.x against common/SettingsRoot.h) and
// Settings' -[MSBRootListController msb_webAppsPageOnTopTakes] (cut verbatim from statusbar/macstatusbarprefs/MSBRootListController.m against
// statusbar/macstatusbarprefs/MSBSettingsStack.h).
#import <Foundation/Foundation.h>
#import <objc/message.h>
#import <objc/runtime.h>
#include "SettingsRoot.h"

static int gFails = 0, gChecks = 0;
static void Expect(BOOL ok, const char *what) {
    gChecks++;
    if (!ok) { gFails++; printf("FAIL  %s\n", what); }
    else printf("PASS  %s\n", what);
}

// ---- UIKit stand-ins for MSBSettingsStack.h and MSBRootListController -msb_webAppsPageOnTopTakes ----
@class UINavigationController;
@interface UIViewController : NSObject {
    NSMutableArray<UIViewController *> *_children;
}
@property (nonatomic, weak) UIViewController *parentViewController;
@property (nonatomic, weak) UINavigationController *navigationController;
@property (nonatomic, readonly) NSArray<UIViewController *> *childViewControllers;
- (void)addChildViewController:(UIViewController *)child;
@end
@implementation UIViewController
- (instancetype)init {
    if ((self = [super init])) _children = [NSMutableArray array];
    return self;
}
- (NSArray<UIViewController *> *)childViewControllers { return _children; }
- (void)addChildViewController:(UIViewController *)child {
    [_children addObject:child];
    child.parentViewController = self;
}
- (UINavigationController *)navigationController {
    if (_navigationController) return _navigationController;
    return self.parentViewController.navigationController;
}
@end

@interface UINavigationController : UIViewController {
    NSMutableArray<UIViewController *> *_stack;
}
@property (nonatomic, readonly) NSArray<UIViewController *> *viewControllers;
@property (nonatomic, readonly) UIViewController *topViewController;
@property (nonatomic) int popCalls;
@property (nonatomic) BOOL lastPopAnimated;
- (void)setStack:(NSArray<UIViewController *> *)entries;
- (NSArray<UIViewController *> *)popToViewController:(UIViewController *)vc animated:(BOOL)animated;
@end
@implementation UINavigationController
- (void)setStack:(NSArray<UIViewController *> *)entries {
    _stack = [entries mutableCopy];
    for (UIViewController *e in _stack) { e.parentViewController = self; e.navigationController = self; }
}
- (NSArray<UIViewController *> *)viewControllers { return _stack; }
- (UIViewController *)topViewController { return _stack.lastObject; }
- (NSArray<UIViewController *> *)popToViewController:(UIViewController *)vc animated:(BOOL)animated {
    _popCalls++;
    _lastPopAnimated = animated;
    NSUInteger idx = [_stack indexOfObjectIdenticalTo:vc];
    if (idx == NSNotFound) return @[];
    NSRange r = NSMakeRange(idx + 1, _stack.count - (idx + 1));
    NSArray *popped = [_stack subarrayWithRange:r];
    [_stack removeObjectsInRange:r];
    return popped;
}
@end

#import "MSBSettingsStack.h"

@interface MSBWebAppsController : UIViewController
@property (nonatomic) int takeAgainCalls;
- (void)msb_takeAgain;
@end
@implementation MSBWebAppsController
- (void)msb_takeAgain { _takeAgainCalls++; }
@end

@interface MSBWebAppDetailController : UIViewController
@end
@implementation MSBWebAppDetailController
@end

static void MSBURLLog(NSString *s) { (void)s; }

@interface MSBRootListController : UIViewController
- (BOOL)msb_webAppsPageOnTopTakes;
@end
@implementation MSBRootListController
#include "rootlist-ontop-gen.inc"
@end

static UIViewController *WrapHosted(UIViewController *page, BOOL twoDeep) {
    UIViewController *outer = [UIViewController new];
    if (twoDeep) {
        UIViewController *mid = [UIViewController new];
        [outer addChildViewController:mid];
        [mid addChildViewController:page];
    } else {
        [outer addChildViewController:page];
    }
    return outer;
}

// ---- SpringBoard stand-ins for DMOpenSettingsLinkAs ----
typedef enum { DMEngineNone = 0, DMEngineMilkyWay, DMEngineAerial, DMEngineZetsu } DMEngine;
@interface FakeSBApp : NSObject
@property (nonatomic, copy) NSString *bundleIdentifier;
@end
@implementation FakeSBApp
@end

static BOOL gSMEngine;
static DMEngine gActiveEngine;
static NSString *gFrontBundle;
static BOOL gHasAerialOrZetsuStage, gHasMilkyWayWin, gPrefsProcessLive;
static NSString *gSMFrontKey;
static BOOL gSMItemExists, gSMFullScreen, gSMBusy;
static double gSimNow;
static NSMutableArray<NSString *> *gOpenURLCalls, *gOpenURLTags;
static NSMutableArray<NSNumber *> *gOpenURLTimes;
static int gOpenFullScreenCalls, gOpenFullScreenThenCalls;
static void (^gPendingFullScreenThen)(void);
static NSMutableArray<NSDictionary *> *gTimers;

static BOOL DMSMEngine(void) { return gSMEngine; }
static DMEngine DMActiveEngine(void) { return gActiveEngine; }
static FakeSBApp *DMFrontApp(void) {
    if (!gFrontBundle) return nil;
    FakeSBApp *a = [FakeSBApp new];
    a.bundleIdentifier = gFrontBundle;
    return a;
}
static id DMStageForBundle(NSString *b) { return (gHasAerialOrZetsuStage && [b isEqualToString:@"com.apple.Preferences"]) ? [NSObject new] : nil; }
static id DMFindMilkyWayWindow(NSString *b) { return (gHasMilkyWayWin && [b isEqualToString:@"com.apple.Preferences"]) ? [NSObject new] : nil; }
static NSSet<NSString *> *DMLiveRunningBundleIDs(void) { return gPrefsProcessLive ? [NSSet setWithObject:@"com.apple.Preferences"] : [NSSet set]; }
static NSString *DMSMFrontWindowKey(void) { return gSMFrontKey; }
static NSString *DMSMKeyBundle(NSString *k) {
    if (!k) return nil;
    NSRange bar = [k rangeOfString:@"|"];
    return bar.location == NSNotFound ? k : [k substringToIndex:bar.location];
}
static id DMSMStageOf(NSString *k) { return (gSMItemExists && k.length) ? @"stage" : nil; }
static id DMSMItemFor(id stage, NSString *k, id *attrsOut) {
    if (!stage || !gSMItemExists || !k.length) return nil;
    if (attrsOut) *attrsOut = gSMFullScreen ? @"full" : @"tile";
    return @"item";
}
static BOOL DMSMAttrsFullScreen(id attrs) { return [attrs isEqual:@"full"]; }
static BOOL DMSMWorkspaceBusy(void) { return gSMBusy; }
static void DMLog(NSString *s) { (void)s; }
static void DMOpenURL(NSString *url, NSString *tag) {
    [gOpenURLCalls addObject:url ?: @""];
    [gOpenURLTags addObject:tag ?: @""];
    [gOpenURLTimes addObject:@(gSimNow)];
}
static void DMOpenAppFullScreen(NSString *b) { (void)b; gOpenFullScreenCalls++; }
static void DMOpenAppFullScreenThen(NSString *b, void (^then)(void)) {
    (void)b;
    gOpenFullScreenThenCalls++;
    gPendingFullScreenThen = [then copy];
}

#define dispatch_after(when, queue, block) do { \
    (void)(when); (void)(queue); \
    void (^_b)(void) = (block); \
    [gTimers addObject:@{@"at": @(gSimNow + 0.15), @"block": [_b copy]}]; \
} while (0)

#include "settingslinkopen-gen.inc"

#undef dispatch_after

static void ResetSim(void) {
    gSMEngine = NO;
    gActiveEngine = DMEngineNone;
    gFrontBundle = nil;
    gHasAerialOrZetsuStage = NO;
    gHasMilkyWayWin = NO;
    gPrefsProcessLive = NO;
    gSMFrontKey = nil;
    gSMItemExists = NO;
    gSMFullScreen = NO;
    gSMBusy = NO;
    gSimNow = 0.0;
    gOpenURLCalls = [NSMutableArray array];
    gOpenURLTags = [NSMutableArray array];
    gOpenURLTimes = [NSMutableArray array];
    gOpenFullScreenCalls = 0;
    gOpenFullScreenThenCalls = 0;
    gPendingFullScreenThen = nil;
    gTimers = [NSMutableArray array];
}

static void RunOneTimerTick(void) {
    if (!gTimers.count) return;
    NSDictionary *entry = gTimers.firstObject;
    [gTimers removeObjectAtIndex:0];
    gSimNow = [entry[@"at"] doubleValue];
    void (^b)(void) = entry[@"block"];
    b();
}

static void DrainTimers(int maxSteps) {
    int n = 0;
    while (gTimers.count && n++ < maxSteps) RunOneTimerTick();
}

int main(void) {
    @autoreleasepool {
        NSString *dockLink = @"prefs:root=MAC_STATUS_BAR&path=WEB_APPS/DOCK-dGVzdA";

        // 1. Stage Manager, Open Apps as Windows ON, browser is role 1 (DMFrontApp != Preferences), Settings warm in role 2 or another stage:
        //    MUST send DMOpenURL ONCE at t=0 and schedule ZERO 0.15 s retries (no +4.5 s second send tearing down the sheet).
        ResetSim();
        gSMEngine = YES;
        gFrontBundle = @"com.minh-ton.Reynard";
        gPrefsProcessLive = YES;
        DMOpenSettingsLinkAs(dockLink, YES, 0);
        DrainTimers(40);
        Expect(gOpenURLCalls.count == 1 && gTimers.count == 0 && fabs(gOpenURLTimes[0].doubleValue) < 0.001,
               "Stage Manager windowed (browser front, Settings warm in stage): single DMOpenURL at 0 s, no +4.5 s second send");

        // 2. Stage Manager, Open Apps as Windows ON, Settings completely cold (no scenes, not running):
        //    still sends DMOpenURL ONCE at t=0 (SpringBoard's workspace open request delivers the URL payload natively).
        ResetSim();
        gSMEngine = YES;
        gFrontBundle = @"com.apple.mobilesafari";
        gPrefsProcessLive = NO;
        DMOpenSettingsLinkAs(dockLink, YES, 0);
        DrainTimers(40);
        Expect(gOpenURLCalls.count == 1 && gTimers.count == 0,
               "Stage Manager windowed (Settings cold): single DMOpenURL at 0 s, zero polling retries");

        // 3. Third-party engine (Zetsu / Aerial), Open Apps as Windows ON, Settings ALREADY running in a live window while browser is in front:
        //    sends DMOpenURL ONCE at t=0 (Settings in front 1), no +0.15 s duplicate send.
        ResetSim();
        gActiveEngine = DMEngineZetsu;
        gHasAerialOrZetsuStage = YES;
        gPrefsProcessLive = YES;
        DMOpenSettingsLinkAs(dockLink, YES, 0);
        DrainTimers(40);
        Expect(gOpenURLCalls.count == 1 && [gOpenURLTags[0] containsString:@"(Settings in front 1)"],
               "Third-party window engine (warm running Settings window): single DMOpenURL at 0 s");

        // 4. Third-party engine (MilkyWay), Open Apps as Windows ON, warm running window: single DMOpenURL at 0 s.
        ResetSim();
        gActiveEngine = DMEngineMilkyWay;
        gHasMilkyWayWin = YES;
        gPrefsProcessLive = YES;
        DMOpenSettingsLinkAs(dockLink, YES, 0);
        DrainTimers(40);
        Expect(gOpenURLCalls.count == 1 && [gOpenURLTags[0] containsString:@"(Settings in front 1)"],
               "MilkyWay window engine (warm running Settings window): single DMOpenURL at 0 s");

        // 5. Third-party engine (Aerial), Open Apps as Windows ON, Settings COLD (no window at t=0; window appears after 3 ticks = +0.45 s):
        //    sends launch-as-window at t=0, polls until window appears at +0.45 s, sends second DMOpenURL once, then stops.
        ResetSim();
        gActiveEngine = DMEngineAerial;
        DMOpenSettingsLinkAs(dockLink, YES, 0);
        Expect(gOpenURLCalls.count == 1 && [gOpenURLTags[0] containsString:@"(launch as a window)"] && gTimers.count == 1,
               "Third-party window engine (cold): launches as window at 0 s and queues wait");
        RunOneTimerTick();
        RunOneTimerTick();
        Expect(gOpenURLCalls.count == 1 && gTimers.count == 1, "  ... still waiting at +0.30 s before window exists");
        gHasAerialOrZetsuStage = YES;
        RunOneTimerTick();
        DrainTimers(40);
        Expect(gOpenURLCalls.count == 2 && fabs(gOpenURLTimes[1].doubleValue - 0.45) < 0.01 && [gOpenURLTags[1] containsString:@"(Settings in front 1)"],
               "  ... sends second DMOpenURL as soon as window appears at +0.45 s and stops");

        // 6. Third-party engine, dormant restored window frame at t=0 (hasWin YES, process NOT live yet):
        //    must NOT treat dormant frame as already running at attempt 0; launches first, then sends once window stays up.
        ResetSim();
        gActiveEngine = DMEngineZetsu;
        gHasAerialOrZetsuStage = YES;
        gPrefsProcessLive = NO;
        DMOpenSettingsLinkAs(dockLink, YES, 0);
        Expect(gOpenURLCalls.count == 1 && [gOpenURLTags[0] containsString:@"(launch as a window)"] && gTimers.count == 1,
               "Third-party window engine (dormant unlaunched window frame): launches first instead of assuming warm");
        DrainTimers(5);
        Expect(gOpenURLCalls.count == 2, "  ... sends follow-up once launched");

        // 7. Stage Manager, Open Apps as Windows OFF, Settings currently a WINDOW TILE in role 1 (DMFrontApp == Preferences, smFull == NO):
        //    must zoom full screen first via DMOpenAppFullScreenThen, then send DMOpenURL ONCE when settled.
        ResetSim();
        gSMEngine = YES;
        gFrontBundle = @"com.apple.Preferences";
        gSMFrontKey = @"com.apple.Preferences|sceneID:com.apple.Preferences-default";
        gSMItemExists = YES;
        gSMFullScreen = NO;
        DMOpenSettingsLinkAs(dockLink, NO, 0);
        DrainTimers(40);
        Expect(gOpenFullScreenThenCalls == 1 && gOpenURLCalls.count == 0 && gTimers.count == 0 && gPendingFullScreenThen != nil,
               "Stage Manager full-screen mode (Settings currently a window tile): zooms full screen first before sending link");
        if (gPendingFullScreenThen) gPendingFullScreenThen();
        Expect(gOpenURLCalls.count == 1, "  ... sends DMOpenURL once after Stage Manager full-screen zoom settles");

        // 8. Stage Manager, Open Apps as Windows OFF, Settings ALREADY full screen in front and workspace idle:
        //    sends DMOpenURL immediately once without re-zooming.
        ResetSim();
        gSMEngine = YES;
        gSMFrontKey = @"com.apple.Preferences|sceneID:com.apple.Preferences-default";
        gSMItemExists = YES;
        gSMFullScreen = YES;
        gSMBusy = NO;
        DMOpenSettingsLinkAs(dockLink, NO, 0);
        DrainTimers(40);
        Expect(gOpenFullScreenThenCalls == 0 && gOpenFullScreenCalls == 0 && gOpenURLCalls.count == 1 && [gOpenURLTags[0] containsString:@"(Settings in front 1)"],
               "Stage Manager full-screen mode (already full screen and settled): opens immediately in one step");

        // 9. Stage Manager, Open Apps as Windows OFF, full-screen attribute set while workspace is still busy transitioning:
        //    waits through DMOpenAppFullScreenThen rather than firing mid-transition.
        ResetSim();
        gSMEngine = YES;
        gSMFrontKey = @"com.apple.Preferences|sceneID:com.apple.Preferences-default";
        gSMItemExists = YES;
        gSMFullScreen = YES;
        gSMBusy = YES;
        DMOpenSettingsLinkAs(dockLink, NO, 0);
        Expect(gOpenFullScreenThenCalls == 1 && gOpenURLCalls.count == 0,
               "Stage Manager full-screen mode (workspace busy): waits for transition settle via DMOpenAppFullScreenThen");

        // 10. Non-Stage-Manager, Open Apps as Windows OFF, Settings not in front -> opens full screen, waits for front, sends link once.
        ResetSim();
        gActiveEngine = DMEngineZetsu;
        gFrontBundle = @"com.apple.mobilesafari";
        DMOpenSettingsLinkAs(dockLink, NO, 0);
        Expect(gOpenFullScreenCalls == 1 && gOpenURLCalls.count == 0 && gTimers.count == 1,
               "Non-SM full-screen mode (Settings not front): calls DMOpenAppFullScreen and waits");
        RunOneTimerTick();
        gFrontBundle = @"com.apple.Preferences";
        RunOneTimerTick();
        DrainTimers(40);
        Expect(gOpenURLCalls.count == 1 && [gOpenURLTags[0] containsString:@"(Settings in front 1)"],
               "  ... sends DMOpenURL once when Settings becomes front app");

        // 11. Settings stack: -[MSBRootListController msb_webAppsPageOnTopTakes] on plain (15-17) and hosted (18) stacks,
        //     both when MSBWebAppsController is on top AND when a detail sub-page is pushed above it.
        for (int shape = 0; shape < 3; shape++) {
            BOOL hosted = shape > 0, twoDeep = shape == 2;
            UINavigationController *nav = [UINavigationController new];
            MSBRootListController *root = [MSBRootListController new];
            MSBWebAppsController *wa = [MSBWebAppsController new];
            MSBWebAppDetailController *detail = [MSBWebAppDetailController new];
            UIViewController *eGen = hosted ? WrapHosted([UIViewController new], twoDeep) : [UIViewController new];
            UIViewController *eRoot = hosted ? WrapHosted(root, twoDeep) : root;
            UIViewController *eWA = hosted ? WrapHosted(wa, twoDeep) : wa;
            UIViewController *eDetail = hosted ? WrapHosted(detail, twoDeep) : detail;

            // (a) Web Apps on top: takes directly without popping
            [nav setStack:@[eGen, eRoot, eWA]];
            BOOL okTop = [root msb_webAppsPageOnTopTakes];
            Expect(okTop && wa.takeAgainCalls == 1 && nav.popCalls == 0 && nav.topViewController == eWA,
                   hosted ? (twoDeep ? "18 hosted 2-deep: Web Apps on top takes directly" : "18 hosted: Web Apps on top takes directly")
                          : "15-17 plain: Web Apps on top takes directly");

            // (b) Detail sub-page pushed above Web Apps: pops back to Web Apps (animated:NO) and takes the link place
            [nav setStack:@[eGen, eRoot, eWA, eDetail]];
            BOOL okSub = [root msb_webAppsPageOnTopTakes];
            Expect(okSub && wa.takeAgainCalls == 2 && nav.popCalls == 1 && !nav.lastPopAnimated && nav.topViewController == eWA,
                   hosted ? (twoDeep ? "18 hosted 2-deep: detail above Web Apps pops to Web Apps and takes" : "18 hosted: detail above Web Apps pops to Web Apps and takes")
                          : "15-17 plain: detail above Web Apps pops to Web Apps and takes");

            // (c) Status Bar on top (no Web Apps above it): returns NO without popping
            [nav setStack:@[eGen, eRoot]];
            BOOL okNone = [root msb_webAppsPageOnTopTakes];
            Expect(!okNone && wa.takeAgainCalls == 2 && nav.popCalls == 1,
                   hosted ? (twoDeep ? "18 hosted 2-deep: no Web Apps above root returns NO" : "18 hosted: no Web Apps above root returns NO")
                          : "15-17 plain: no Web Apps above root returns NO");
        }

        printf("test-settingslinkopen: %d checks, %d failed\n", gChecks, gFails);
        return gFails ? 1 : 0;
    }
}
